import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/tastiera.dart';
import 'partita.dart';
import 'avventura.dart' show SchermataSvela;
import 'negozio.dart' show Intestazione;

/// Parole del catalogo adatte ai minigiochi (una sola parola, conosciuta dal SASD), con il loro tema.
List<(String, String)> _parole(Gioco g) => [
      for (final e in g.catalogo.liberi)
        if (!e.parola.contains(' ') && g.sasd.percentuali!.contiene(e.parola)) (e.parola, g.temaDi(e) ?? 'Varie'),
    ];

/// Somiglianza 0..100 come la vede il giocatore (stessa scala delle percentuali del gioco).
double _sim(Gioco g, String a, String b) => g.sasd.valuta(g.perParola(a), b).percentuale ?? 0;

String _pct(double p) => formattaPct(p);

/// Salva il record del minigioco; restituisce true se è nuovo.
Future<bool> _salvaRecord(Gioco g, String gioco, int punti) async {
  final r = g.progressi.recordMini[gioco] ?? 0;
  if (punti > r) g.progressi.recordMini[gioco] = punti;
  await g.progressi.guadagna('minigioco', math.min(60, punti ~/ 10));
  return punti > r;
}

class _Fine extends StatelessWidget {
  final String titolo, testo;
  final int punti;
  final bool record;
  final VoidCallback onAncora;
  const _Fine({required this.titolo, required this.testo, required this.punti, required this.record, required this.onAncora});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Pannello(
            raggio: 22,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(titolo, style: serif(26)),
              const SizedBox(height: 8),
              Text('$punti punti', style: serif(34, color: kOro)),
              if (record) const Text('Nuovo record!', style: TextStyle(color: kCiano, fontWeight: FontWeight.w800)),
              Text('+${math.min(60, punti ~/ 10)} monete', style: const TextStyle(color: kOroChiaro)),
              const SizedBox(height: 10),
              Text(testo, textAlign: TextAlign.center, style: const TextStyle(color: kTesto, height: 1.4)),
              const SizedBox(height: 16),
              PulsanteOro('Ancora', onTap: onAncora),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Basta così', style: TextStyle(color: kSmorto))),
            ]),
          ),
        ),
      );
}

class _Scrivi extends StatefulWidget {
  final String suggerimento;
  final void Function(String) onInvio;
  const _Scrivi({required this.suggerimento, required this.onInvio});
  @override
  State<_Scrivi> createState() => _ScriviState();
}

class _ScriviState extends State<_Scrivi> {
  String _t = '';
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          height: 50,
          width: double.infinity,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
              color: const Color(0xFF110E26), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF8A7049))),
          child: Text(_t.isEmpty ? widget.suggerimento : _t, style: TextStyle(color: _t.isEmpty ? const Color(0xFF8D86AB) : kTesto, fontSize: 18)),
        ),
        const SizedBox(height: 8),
        Tastiera(
          onLettera: (l) => setState(() {
            if (_t.length < 24) _t += l;
          }),
          onCancella: () => setState(() {
            if (_t.isNotEmpty) _t = _t.substring(0, _t.length - 1);
          }),
          onInvio: () {
            final w = _t.trim();
            if (w.isEmpty) return;
            setState(() => _t = '');
            widget.onInvio(w);
          },
        ),
      ]);
}

// ================================================================ idea 21: Catena

/// Catena: 60 secondi per costruire la catena più lunga; ogni parola deve essere vicina almeno al 35% alla precedente.
class SchermataCatena extends StatefulWidget {
  final Gioco gioco;
  const SchermataCatena({super.key, required this.gioco});
  @override
  State<SchermataCatena> createState() => _SchermataCatenaState();
}

class _SchermataCatenaState extends State<SchermataCatena> {
  static const _soglia = 35.0, _secondi = 60;
  final _rnd = math.Random();
  late List<(String, double)> _catena;
  int _resta = _secondi, _punti = 0;
  Timer? _t;
  String? _msg;
  bool _fine = false, _record = false;

  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    _nuova();
  }

  void _nuova() {
    final p = _parole(g);
    _catena = [(p[_rnd.nextInt(p.length)].$1, 100)];
    _resta = _secondi;
    _punti = 0;
    _fine = false;
    _msg = null;
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted) return;
      setState(() => _resta--);
      if (_resta <= 0) {
        t.cancel();
        final r = await _salvaRecord(g, 'catena', _punti);
        if (mounted) setState(() {
          _fine = true;
          _record = r;
        });
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  bool _valutando = false;
  Future<void> _invia(String w) async {
    if (_fine || _valutando) return;
    final p = normalizza(w);
    if (!g.sasd.conosce(p)) return setState(() => _msg = 'Non conosco «$p»');
    if (_catena.any((x) => x.$1 == p)) return setState(() => _msg = '«$p» è già nella catena');
    _valutando = true;
    final a = await g.valutaEnigma(g.perParola(_catena.last.$1), p);
    _valutando = false;
    if (!mounted || _fine || _resta <= 0) return;
    if (a.percentuale == null) { setState(() => _msg = 'Percentuale non disponibile. Riprova.'); return; }
    final s = a.percentuale!;
    if (s < _soglia) {
      Effetti.vibra(1);
      return setState(() => _msg = '«$p» è al ${_pct(s)} da «${_catena.last.$1}»: serve almeno ${_pct(_soglia)}');
    }
    Effetti.suono('vicino');
    setState(() {
      _catena.add((p, s));
      _punti += 10 + (s ~/ 10) + _catena.length;
      _resta = math.min(_secondi, _resta + 3);
      _msg = '+${10 + (s ~/ 10) + _catena.length} · +3 secondi';
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'lanterne', 
          child: SafeArea(
            child: _fine
                ? _Fine(
                    titolo: 'Catena di ${_catena.length - 1}',
                    testo: _catena.map((x) => x.$1).join(' → '),
                    punti: _punti,
                    record: _record,
                    onAncora: () => setState(_nuova))
                : Column(children: [
                    Intestazione(gioco: g, titolo: 'Catena'),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        Text('⏱ $_resta s', style: TextStyle(color: _resta <= 10 ? const Color(0xFFFF7A7A) : kOroChiaro, fontWeight: FontWeight.w800, fontSize: 18)),
                        const Spacer(),
                        Text('$_punti punti', style: serif(18, color: kOro)),
                      ]),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Text('Scrivi una parola legata all\'ultima (almeno 35%). Ogni anello dà +3 secondi.',
                          style: TextStyle(color: kSmorto, fontSize: 13)),
                    ),
                    Expanded(
                      child: ListView(reverse: true, padding: const EdgeInsets.all(16), children: [
                        if (_msg != null) Text(_msg!, style: const TextStyle(color: kCiano, fontWeight: FontWeight.w700)),
                        for (final (i, x) in _catena.indexed.toList().reversed)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(children: [
                              Text(i == 0 ? '◆ ' : '↳ ', style: const TextStyle(color: kOro)),
                              Text(x.$1, style: TextStyle(color: i == _catena.length - 1 ? kOroTitolo : kTesto, fontSize: i == _catena.length - 1 ? 22 : 16)),
                              const Spacer(),
                              if (i > 0) Text(_pct(x.$2), style: const TextStyle(color: kSmorto)),
                            ]),
                          ),
                      ]),
                    ),
                    Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 8), child: _Scrivi(suggerimento: 'Parola legata…', onInvio: _invia)),
                  ]),
          ),
        ),
      );
}

// ================================================================ idea 22: Intruso

/// Intruso: 5 parole, 4 dello stesso tema e una no. 10 manche, più sei veloce più punti.
class SchermataIntruso extends StatefulWidget {
  final Gioco gioco;
  const SchermataIntruso({super.key, required this.gioco});
  @override
  State<SchermataIntruso> createState() => _SchermataIntrusoState();
}

class _SchermataIntrusoState extends State<SchermataIntruso> {
  final _rnd = math.Random();
  late Map<String, List<String>> _perTema;
  int _manche = 0, _punti = 0, _giuste = 0;
  late List<String> _scelte;
  late String _intruso, _tema;
  DateTime _inizio = DateTime.now();
  String? _scelta;
  bool _fine = false, _record = false;

  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    _perTema = {};
    for (final (p, t) in _parole(g)) {
      _perTema.putIfAbsent(t, () => []).add(p);
    }
    _perTema.removeWhere((k, v) => v.length < 4 || k == 'Varie');
    _prossima();
  }

  void _prossima() {
    final temi = _perTema.keys.toList();
    // il tema giusto e l'intruso: si sceglie l'intruso più lontano dal gruppo tra alcuni candidati
    _tema = temi[_rnd.nextInt(temi.length)];
    final gruppo = ([..._perTema[_tema]!]..shuffle(_rnd)).take(4).toList();
    String? migliore;
    var lontano = 999.0;
    for (var k = 0; k < 6; k++) {
      final altro = temi[_rnd.nextInt(temi.length)];
      if (altro == _tema) continue;
      final c = _perTema[altro]![_rnd.nextInt(_perTema[altro]!.length)];
      final m = gruppo.map((x) => _sim(g, x, c)).reduce((a, b) => a + b) / 4;
      if (m < lontano) {
        lontano = m;
        migliore = c;
      }
    }
    _intruso = migliore ?? _perTema[temi.firstWhere((t) => t != _tema)]!.first;
    _scelte = [...gruppo, _intruso]..shuffle(_rnd);
    _scelta = null;
    _inizio = DateTime.now();
  }

  Future<void> _scegli(String w) async {
    if (_scelta != null) return;
    final giusto = w == _intruso;
    final sec = DateTime.now().difference(_inizio).inMilliseconds / 1000;
    setState(() {
      _scelta = w;
      if (giusto) {
        _giuste++;
        _punti += 20 + math.max(0, (30 - sec * 3).round());
      }
    });
    Effetti.suono(giusto ? 'trovata' : 'freddo');
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    if (!mounted) return;
    if (++_manche >= 10) {
      final r = await _salvaRecord(g, 'intruso', _punti);
      if (mounted) setState(() {
          _fine = true;
          _record = r;
        });
      return;
    }
    setState(_prossima);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'lanterne', 
          child: SafeArea(
            child: _fine
                ? _Fine(
                    titolo: 'Intruso',
                    testo: '$_giuste intrusi scovati su 10.',
                    punti: _punti,
                    record: _record,
                    onAncora: () => setState(() {
                          _manche = _punti = _giuste = 0;
                          _fine = false;
                          _prossima();
                        }))
                : Column(children: [
                    Intestazione(gioco: g, titolo: 'Intruso'),
                    Text('Manche ${_manche + 1} di 10 · $_punti punti', style: const TextStyle(color: kOroChiaro)),
                    const SizedBox(height: 6),
                    const Text('Quale parola non c\'entra con le altre?', style: TextStyle(color: kSmorto)),
                    const SizedBox(height: 16),
                    for (final w in _scelte)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                        child: Material(
                          color: _scelta == null
                              ? const Color(0xFF1B1738)
                              : w == _intruso
                                  ? const Color(0xFF1F5A3A)
                                  : w == _scelta
                                      ? const Color(0xFF5A1F2A)
                                      : const Color(0xFF1B1738),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kBordoOro)),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _scegli(w),
                            child: SizedBox(height: 58, child: Center(child: Text(w, style: serif(21, color: kOroTitolo)))),
                          ),
                        ),
                      ),
                    if (_scelta != null) Text('Le altre erano di «$_tema»', style: const TextStyle(color: kCiano)),
                  ]),
          ),
        ),
      );
}

// ================================================================ idea 23: Ponte

/// Ponte: due parole lontane; trova una parola vicina a tutte e due. 5 manche.
class SchermataPonte extends StatefulWidget {
  final Gioco gioco;
  const SchermataPonte({super.key, required this.gioco});
  @override
  State<SchermataPonte> createState() => _SchermataPonteState();
}

class _SchermataPonteState extends State<SchermataPonte> {
  final _rnd = math.Random();
  int _manche = 0, _punti = 0, _tentativi = 0;
  late String _a, _b;
  String? _msg, _aehtra;
  double _migliore = 0;
  bool _fine = false, _record = false, _chiusa = false;
  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    _prossima();
  }

  void _prossima() {
    final p = _parole(g);
    do {
      _a = p[_rnd.nextInt(p.length)].$1;
      _b = p[_rnd.nextInt(p.length)].$1;
    } while (_a == _b || _sim(g, _a, _b) > 40);
    _tentativi = 0;
    _migliore = 0;
    _msg = _aehtra = null;
    _chiusa = false;
  }

  void _invia(String w) {
    if (_chiusa) return;
    final p = normalizza(w);
    if (!g.sasd.conosce(p)) return setState(() => _msg = 'Non conosco «$p»');
    if (p == _a || p == _b) return setState(() => _msg = 'Non vale usare le due parole!');
    final sa = _sim(g, _a, p), sb = _sim(g, _b, p), v = math.min(sa, sb);
    _tentativi++;
    if (v > _migliore) _migliore = v;
    setState(() => _msg = '«$p»: ${_pct(sa)} con $_a, ${_pct(sb)} con $_b → ponte ${_pct(v)}');
    if (_tentativi >= 3) _chiudi();
  }

  Future<void> _chiudi() async {
    setState(() {
      _chiusa = true;
      _punti += (_migliore * 1.5).round();
      _aehtra = g.sasd.ponte(_a, _b);
    });
    await Future<void>.delayed(const Duration(milliseconds: 2600));
    if (!mounted) return;
    if (++_manche >= 5) {
      final r = await _salvaRecord(g, 'ponte', _punti);
      if (mounted) setState(() {
          _fine = true;
          _record = r;
        });
      return;
    }
    setState(_prossima);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'lanterne', 
          child: SafeArea(
            child: _fine
                ? _Fine(
                    titolo: 'Ponte',
                    testo: 'Cinque ponti costruiti.',
                    punti: _punti,
                    record: _record,
                    onAncora: () => setState(() {
                          _manche = _punti = 0;
                          _fine = false;
                          _prossima();
                        }))
                : Column(children: [
                    Intestazione(gioco: g, titolo: 'Ponte'),
                    Text('Ponte ${_manche + 1} di 5 · $_punti punti · tentativo ${math.min(3, _tentativi + 1)}/3',
                        style: const TextStyle(color: kOroChiaro)),
                    const SizedBox(height: 18),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(_a, style: serif(24, color: kOroTitolo)),
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('⟷', style: TextStyle(color: kOro, fontSize: 26))),
                      Text(_b, style: serif(24, color: kOroTitolo)),
                    ]),
                    const SizedBox(height: 8),
                    const Text('Trova una parola vicina a tutte e due: vale la più bassa delle due percentuali.',
                        textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 13)),
                    const SizedBox(height: 14),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Column(children: [
                          if (_msg != null) Text(_msg!, textAlign: TextAlign.center, style: const TextStyle(color: kCiano, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          if (_migliore > 0) Text('Il tuo ponte migliore: ${_pct(_migliore)}', style: const TextStyle(color: kOro)),
                          if (_chiusa && _aehtra != null)
                            Text('SUREKSI avrebbe detto «$_aehtra»', style: const TextStyle(color: kSmorto, fontStyle: FontStyle.italic)),
                        ]),
                      ),
                    ),
                    if (!_chiusa && _tentativi > 0)
                      TextButton(onPressed: _chiudi, child: const Text('Mi basta questo ponte', style: TextStyle(color: kOroChiaro))),
                    Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 8), child: _Scrivi(suggerimento: 'La parola ponte…', onInvio: _invia)),
                  ]),
          ),
        ),
      );
}

// ================================================================ idea 24: Ordina

/// Ordina: metti 5 parole in ordine di vicinanza alla parola segreta (che si vede).
class SchermataOrdina extends StatefulWidget {
  final Gioco gioco;
  const SchermataOrdina({super.key, required this.gioco});
  @override
  State<SchermataOrdina> createState() => _SchermataOrdinaState();
}

class _SchermataOrdinaState extends State<SchermataOrdina> {
  final _rnd = math.Random();
  int _manche = 0, _punti = 0;
  late String _centro;
  late List<String> _parole5, _giusto;
  late Map<String, double> _vic;
  bool _controllato = false, _fine = false, _record = false;
  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    _prossima();
  }

  void _prossima() {
    final p = _parole(g);
    for (var tent = 0; tent < 30; tent++) {
      _centro = p[_rnd.nextInt(p.length)].$1;
      // 5 parole a distanze ben diverse: una vicina, alcune medie, una lontana
      final candidati = [for (var k = 0; k < 60; k++) p[_rnd.nextInt(p.length)].$1].toSet().where((w) => w != _centro).toList();
      _vic = {for (final w in candidati) w: _sim(g, _centro, w)};
      candidati.sort((a, b) => _vic[b]!.compareTo(_vic[a]!));
      final scelte = <String>[];
      for (final w in candidati) {
        if (scelte.every((x) => (_vic[x]! - _vic[w]!).abs() >= 6)) scelte.add(w);
        if (scelte.length == 5) break;
      }
      if (tent == 29 && scelte.length < 5) {
        for (final w in candidati) {
          if (!scelte.any((x) => _vic[x] == _vic[w])) scelte.add(w);
          if (scelte.length == 5) break;
        }
        for (final w in candidati) {
          if (scelte.length >= 5) break;
          if (!scelte.contains(w)) scelte.add(w);
        }
        scelte.sort((a,b) => _vic[b]!.compareTo(_vic[a]!));
      }
      if (scelte.length == 5 || tent == 29) {
        _giusto = scelte;
        _parole5 = [...scelte]..shuffle(_rnd);
        break;
      }
    }
    _controllato = false;
  }

  Future<void> _controlla() async {
    var giusti = 0;
    for (var i = 0; i < 5; i++) {
      if (_vic[_parole5[i]] == _vic[_giusto[i]]) giusti++;
    }
    setState(() {
      _controllato = true;
      _punti += giusti * 20 + (giusti == 5 ? 50 : 0);
    });
    Effetti.suono(giusti >= 4 ? 'trovata' : giusti >= 2 ? 'vicino' : 'freddo');
  }

  Future<void> _avanti() async {
    if (++_manche >= 5) {
      final r = await _salvaRecord(g, 'ordina', _punti);
      if (mounted) setState(() {
          _fine = true;
          _record = r;
        });
      return;
    }
    setState(_prossima);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'lanterne', 
          child: SafeArea(
            child: _fine
                ? _Fine(
                    titolo: 'Ordina',
                    testo: 'Cinque manche completate.',
                    punti: _punti,
                    record: _record,
                    onAncora: () => setState(() {
                          _manche = _punti = 0;
                          _fine = false;
                          _prossima();
                        }))
                : Column(children: [
                    Intestazione(gioco: g, titolo: 'Ordina'),
                    Text('Manche ${_manche + 1} di 5 · $_punti punti', style: const TextStyle(color: kOroChiaro)),
                    const SizedBox(height: 10),
                    Text(_centro.toUpperCase(), style: serif(30)),
                    const Text('Trascina: dalla più vicina (in alto) alla più lontana.', style: TextStyle(color: kSmorto, fontSize: 13)),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ReorderableListView(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        buildDefaultDragHandles: !_controllato,
                        onReorder: (a, b) => setState(() {
                          if (b > a) b--;
                          _parole5.insert(b, _parole5.removeAt(a));
                        }),
                        children: [
                          for (final (i, w) in _parole5.indexed)
                            Container(
                              key: ValueKey(w),
                              margin: const EdgeInsets.only(bottom: 8),
                              height: 56,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: !_controllato
                                    ? const Color(0xFF1B1738)
                                    : _giusto[i] == w
                                        ? const Color(0xFF1F5A3A)
                                        : const Color(0xFF5A1F2A),
                                border: Border.all(color: kBordoOro),
                              ),
                              child: Row(children: [
                                Text('${i + 1}.', style: const TextStyle(color: kOro, fontWeight: FontWeight.w800)),
                                const SizedBox(width: 10),
                                Expanded(child: Text(w, style: const TextStyle(color: kTesto, fontSize: 18))),
                                if (_controllato) Text(_pct(_vic[w]!), style: const TextStyle(color: kOroChiaro)),
                                if (!_controllato) const Icon(Icons.drag_handle, color: kSmorto),
                              ]),
                            ),
                        ],
                      ),
                    ),
                    if (_controllato) Text('Ordine giusto: ${_giusto.join(' › ')}', textAlign: TextAlign.center, style: const TextStyle(color: kCiano)),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: PulsanteOro(_controllato ? 'Avanti' : 'Controlla', onTap: _controllato ? _avanti : _controlla),
                    ),
                  ]),
          ),
        ),
      );
}

// ================================================================ idea 31: forziere del giorno

/// Il forziere del giorno: si apre dopo la prima vittoria della giornata.
Future<void> apriForziere(BuildContext context, Gioco g) async {
  final p = g.progressi, oggi = Progressi.giorno(DateTime.now());
  if (p.forziereGiorno == oggi) return;
  final rnd = math.Random();
  final premi = <(String, void Function())>[
    ('40 monete', () => p.monete += 40),
    ('80 monete', () => p.monete += 80),
    ('2 gettoni', () => p.gettoni += 2),
    ('1 scudo', () => p.scudi += 1),
    ('150 monete', () => p.monete += 150),
  ];
  final pesi = [40, 25, 18, 12, 5];
  var k = 0;
  if (g.account.economiaAttiva) {
    // economia sul server: il premio lo estrae il server, una volta al giorno
    final (j, _) = await g.account.acc('forziere-apri');
    if (j == null) return;
    k = (j['indice'] as num? ?? 0).toInt().clamp(0, premi.length - 1);
    p.gettoni += (j['gettoni'] as num? ?? 0).toInt();
    p.scudi = (p.scudi + (j['scudi'] as num? ?? 0).toInt()).clamp(0, Progressi.maxScudi);
    g.account.applicaSaldo(j['saldo']);
  } else {
    var r = rnd.nextInt(100);
    while (r >= pesi[k]) {
      r -= pesi[k];
      k++;
    }
    premi[k].$2();
  }
  p.forziereGiorno = oggi;
  await p.salva();
  if (!context.mounted) return;
  Effetti.suono('moneta');
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF1C1838),
      title: Text('Forziere del giorno', textAlign: TextAlign.center, style: serif(22)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🧰', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 6),
        Text(premi[k].$1, style: serif(26, color: kOro)),
        const SizedBox(height: 4),
        const Text('Torna domani: il forziere si riapre con la prima vittoria.', textAlign: TextAlign.center, style: TextStyle(color: kSmorto)),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Grazie!', style: TextStyle(color: kOroChiaro)))],
    ),
  );
}

// ================================================================ idea 17: l'enigma personale del giorno

/// Ogni giorno un enigma scelto per te (sul tuo livello e sul tema dove vai peggio): +40 monete se lo risolvi.
Future<void> giocaPersonale(BuildContext context, Gioco g) async {
  final p = g.progressi, oggi = Progressi.giorno(DateTime.now());
  final parti = (p.personale ?? '').split('|');
  Enigma? e;
  if (parti.length >= 2 && parti[0] == oggi) e = g.catalogo.liberi.where((x) => x.id == parti[1]).firstOrNull;
  if (parti.length == 3 && parti[0] == oggi && parti[2] == 'fatto') {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('L\'enigma di oggi è già risolto: domani ne arriva un altro.')));
    return;
  }
  if (e == null) {
    e = g.enigmaPerTe(rnd: math.Random(oggi.hashCode ^ g.account.codice.hashCode), tema: g.temaDebole);
    p.personale = '$oggi|${e.id}';
    await p.salva();
  }
  if (!context.mounted) return;
  await Navigator.of(context).push<bool>(MaterialPageRoute(
    builder: (_) => SchermataPartita(
      gioco: g,
      enigma: e!,
      modo: Modo.classic,
      titolo: 'IL TUO ENIGMA DI OGGI',
      onFine: (x) {
        if (!x.risolta) return;
        p.personale = '$oggi|${e!.id}|fatto';
        p.guadagna('enigma-personale', 40);
      },
    ),
  ));
}

// ================================================================ menu dei minigiochi

class SchermataMinigiochi extends StatelessWidget {
  final Gioco gioco;
  const SchermataMinigiochi({super.key, required this.gioco});
  @override
  Widget build(BuildContext context) {
    final r = gioco.progressi.recordMini;
    Widget voce(String id, String titolo, String testo, IconData icona, Widget pagina) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: const Color(0xFF1B1738),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF3F3578))),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              leading: Icon(icona, color: kOro, size: 32),
              title: Text(titolo, style: serif(19)),
              subtitle: Text('$testo${(r[id] ?? 0) > 0 ? '\nRecord: ${r[id]}' : ''}', style: const TextStyle(color: kSmorto, fontSize: 13, height: 1.3)),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => pagina));
                if (context.mounted) (context as Element).markNeedsBuild();
              },
            ),
          ),
        );
    return Scaffold(
      body: Cosmo(scena: 'lanterne', 
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: gioco, titolo: 'Minigiochi'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 20), children: [
                voce('catena', 'Catena', '60 secondi: ogni parola legata alla precedente.', Icons.link, SchermataCatena(gioco: gioco)),
                voce('intruso', 'Intruso', '5 parole, una non c\'entra. Più sei veloce, più punti.', Icons.person_search_outlined, SchermataIntruso(gioco: gioco)),
                voce('ponte', 'Ponte', 'Una parola vicina a due parole lontane.', Icons.alt_route, SchermataPonte(gioco: gioco)),
                voce('ordina', 'Ordina', 'Metti le parole in ordine di vicinanza.', Icons.format_list_numbered, SchermataOrdina(gioco: gioco)),
                voce('svela', 'Svela', 'Un\'immagine coperta: ogni parola vicina apre altre tessere.', Icons.grid_view_rounded, SchermataSvela(gioco: gioco)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
