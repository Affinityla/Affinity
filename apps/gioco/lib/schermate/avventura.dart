import '../servizi/segnalibro_storie.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/tastiera.dart';
import 'negozio.dart' show Intestazione;
import 'partita.dart';

// ================================================================ idea 27: avventura a mondi

/// Un mondo = un tema del catalogo, 10 livelli dal più facile al più difficile.
class Mondo {
  final String tema;
  final List<Enigma> livelli;
  const Mondo(this.tema, this.livelli);
}

List<Mondo> mondiAvventura(Gioco g) {
  final per = <String, List<Enigma>>{};
  for (final e in g.catalogo.liberi) {
    final t = g.temaDi(e);
    if (t == null || t == 'Varie' || e.parola.contains(' ')) continue;
    per.putIfAbsent(t, () => []).add(e);
  }
  final temi = per.keys.where((t) => per[t]!.length >= 10).toList()..sort((a, b) => per[b]!.length.compareTo(per[a]!.length));
  return [
    for (final t in temi.take(8))
      Mondo(
          t,
          (per[t]!..sort((a, b) {
                final d = Progressi.valoreDifficolta(g.difficoltaDi(a)).compareTo(Progressi.valoreDifficolta(g.difficoltaDi(b)));
                return d != 0 ? d : a.id.compareTo(b.id);
              }))
              .take(10)
              .toList()),
  ];
}

/// Stelle di un livello: 3 se trovata con al massimo 2 indizi, 2 con 3-4, 1 altrimenti.
int stelleDa(Partita p) => !p.risolta ? 0 : p.indiziUsati <= 2 ? 3 : p.indiziUsati <= 4 ? 2 : 1;

class SchermataAvventura extends StatefulWidget {
  final Gioco gioco;
  final bool riprendi;
  const SchermataAvventura({super.key, required this.gioco, this.riprendi = false});
  @override
  State<SchermataAvventura> createState() => _SchermataAvventuraState();
}

class _SchermataAvventuraState extends State<SchermataAvventura> {
  late final List<Mondo> _mondi = mondiAvventura(widget.gioco);
  int _aperto = 0;

  Map<String, int> get _stelle => widget.gioco.progressi.avventura;
  int _stelleMondo(Mondo m) => m.livelli.fold(0, (t, e) => t + (_stelle[e.id] ?? 0));
  bool _sbloccato(int i) => i == 0 || _stelleMondo(_mondi[i - 1]) >= 15;

  @override
  void initState() {
    super.initState();
    final b = SegnalibroStorie.leggi(widget.gioco, 'mondo');
    final i = _mondi.indexWhere((m) => m.tema == b['tema']);
    if (i < 0 || !_sbloccato(i)) return;
    _aperto = i;
    final m = _mondi[i], k = m.livelli.indexWhere((e) => e.id == b['enigma']);
    if (widget.riprendi && k >= 0 && (k == 0 || (_stelle[m.livelli[k-1].id] ?? 0) > 0)) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _gioca(m, k); });
    }
  }
  void _segna(Mondo m, int k) {
    SegnalibroStorie.tocca(widget.gioco, 'mondi');
    SegnalibroStorie.scrivi(widget.gioco, 'mondo', {'tema': m.tema, 'livello': k, 'totale': m.livelli.length, 'enigma': m.livelli[k].id});
  }
  Future<void> _gioca(Mondo m, int k) async {
    final g = widget.gioco, e = m.livelli[k];
    _segna(m, k);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(
        gioco: g,
        enigma: e,
        modo: Modo.classic,
        titolo: '${m.tema.toUpperCase()} · LIVELLO ${k + 1}',
        onFine: (p) {
          final s = stelleDa(p);
          if (s > (_stelle[e.id] ?? 0)) {
            final prima = _stelle[e.id] ?? 0;
            _stelle[e.id] = s;
            g.progressi.guadagna('avventura', (s - prima) * 5);
            g.progressi.salva();
          }
          if (s > 0) {
            final prossimo = m.livelli.indexWhere((e) => (_stelle[e.id] ?? 0) == 0);
            if (prossimo >= 0) { _segna(m, prossimo); }
            else {
              final indice = _mondi.indexOf(m) + 1;
              if (indice < _mondi.length && _sbloccato(indice)) { _segna(_mondi[indice], 0); }
              else { g.prefs.remove(SegnalibroStorie.chiave(g, 'mondo')); }
            }
          }
        },
      ),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_mondi.isEmpty) {
      return Scaffold(body: Cosmo(scena: 'avventura', intensitaNebulosa: .43, accento: kCiano,child: SafeArea(child: Column(children: [Intestazione(gioco: widget.gioco, titolo: 'Avventura')]))));
    }
    final m = _mondi[_aperto];
    final apertoOk = _sbloccato(_aperto);
    return Scaffold(
      body: Cosmo(scena: 'avventura', intensitaNebulosa: .43, accento: kCiano,
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: widget.gioco, titolo: 'Avventura'),
            SizedBox(
              height: 30 + MediaQuery.textScalerOf(context).scale(62),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _mondi.length,
                itemBuilder: (_, i) {
                  final ok = _sbloccato(i);
                  return GestureDetector(
                    onTap: () => setState(() => _aperto = i),
                    child: Container(
                      width: 108,
                      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: i == _aperto ? const Color(0x44E9C88D) : const Color(0xFF1B1738),
                        border: Border.all(color: i == _aperto ? kOro : const Color(0xFF3F3578)),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('Mondo ${i + 1}', style: const TextStyle(color: kSmorto, fontSize: 11)),
                        Text(_mondi[i].tema, maxLines: 1, overflow: TextOverflow.ellipsis, style: serif(14)),
                        Text(ok ? '★ ${_stelleMondo(_mondi[i])}/30' : '🔒', style: const TextStyle(color: kOro, fontSize: 12.5)),
                      ]),
                    ),
                  );
                },
              ),
            ),
            if (!apertoOk)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Serve almeno 15 stelle nel mondo «${_mondi[_aperto - 1].tema}» per entrare qui.',
                    textAlign: TextAlign.center, style: const TextStyle(color: kSmorto)),
              ),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                const passo = 86.0;
                final w = box.maxWidth;
                return SingleChildScrollView(
                  reverse: true,
                  child: SizedBox(
                    height: passo * m.livelli.length + 40,
                    child: Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: _Sentiero(m.livelli.length, passo))),
                      for (var k = 0; k < m.livelli.length; k++)
                        Positioned(
                          // il sentiero sale a zig-zag dal basso
                          left: w / 2 + math.sin(k * 1.1) * (w * .28) - 32,
                          top: passo * (m.livelli.length - 1 - k) + 10,
                          child: _Nodo(
                            numero: k + 1,
                            stelle: _stelle[m.livelli[k].id] ?? 0,
                            aperto: apertoOk && (k == 0 || (_stelle[m.livelli[k - 1].id] ?? 0) > 0),
                            onTap: () => _gioca(m, k),
                          ),
                        ),
                    ]),
                  ),
                );
              }),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text('★★★ con 1-2 indizi · ★★ con 3-4 · ★ con 5. Ogni stella nuova vale 5 monete.',
                  textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 12)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Sentiero extends CustomPainter {
  final int n;
  final double passo;
  _Sentiero(this.n, this.passo);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    for (var k = 0; k < n; k++) {
      final o = Offset(size.width / 2 + math.sin(k * 1.1) * (size.width * .28), passo * (n - 1 - k) + 42);
      k == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x66E9C88D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_Sentiero old) => old.n != n;
}

class _Nodo extends StatelessWidget {
  final int numero, stelle;
  final bool aperto;
  final VoidCallback onTap;
  const _Nodo({required this.numero, required this.stelle, required this.aperto, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: aperto ? onTap : null,
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: aperto
                  ? const RadialGradient(colors: [Color(0xFFFFF0C7), Color(0xFFC69755)])
                  : const RadialGradient(colors: [Color(0xFF3F3578), Color(0xFF1B1738)]),
              boxShadow: aperto ? const [BoxShadow(color: Color(0x66E9C88D), blurRadius: 14)] : null,
            ),
            child: aperto
                ? Text('$numero', style: const TextStyle(color: Color(0xFF21132A), fontSize: 22, fontWeight: FontWeight.w800))
                : const Icon(Icons.lock_outline, color: kSmorto),
          ),
          Text(List.generate(3, (i) => i < stelle ? '★' : '☆').join(), style: const TextStyle(color: kOro, fontSize: 13)),
        ]),
      );
}

// ================================================================ idea 28: costellazioni

/// Ogni tema è una costellazione: una stella per parola, accesa quando la trovi.
class SchermataCostellazioni extends StatelessWidget {
  final Gioco gioco;
  const SchermataCostellazioni({super.key, required this.gioco});
  @override
  Widget build(BuildContext context) {
    final per = <String, List<Enigma>>{};
    for (final e in gioco.catalogo.tutti) {
      per.putIfAbsent(gioco.temaDi(e) ?? 'Varie', () => []).add(e);
    }
    final temi = per.keys.toList()..sort();
    final ris = gioco.progressi.risolti;
    final accese = temi.where((t) => per[t]!.every((e) => ris.contains(e.id))).length;
    return Scaffold(
      body: Cosmo(scena: 'avventura', intensitaNebulosa: .43, accento: kCiano,
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: gioco, titolo: 'Costellazioni'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('$accese costellazioni complete su ${temi.length}. Ogni parola trovata accende una stella.',
                  style: const TextStyle(color: kSmorto)),
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                padding: const EdgeInsets.all(12),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  for (final t in temi)
                    GestureDetector(
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (c) => AlertDialog(
                          backgroundColor: const Color(0xFF14102C),
                          title: Text(t, style: serif(20)),
                          content: Column(mainAxisSize: MainAxisSize.min, children: [
                            SizedBox(height: 220, width: 260, child: CustomPaint(painter: _Costellazione(t, per[t]!, ris, grande: true))),
                            Text('${per[t]!.where((e) => ris.contains(e.id)).length} stelle accese su ${per[t]!.length}',
                                style: const TextStyle(color: kOroChiaro)),
                          ]),
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xCC0D0A22),
                          border: Border.all(color: per[t]!.every((e) => ris.contains(e.id)) ? kOro : const Color(0xFF3F3578)),
                        ),
                        child: Column(children: [
                          Expanded(child: CustomPaint(size: Size.infinite, painter: _Costellazione(t, per[t]!, ris))),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text('$t · ${per[t]!.where((e) => ris.contains(e.id)).length}/${per[t]!.length}',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kOroChiaro, fontSize: 12.5)),
                          ),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Costellazione extends CustomPainter {
  final String tema;
  final List<Enigma> enigmi;
  final Set<String> risolti;
  final bool grande;
  _Costellazione(this.tema, this.enigmi, this.risolti, {this.grande = false});

  @override
  void paint(Canvas canvas, Size size) {
    // posizioni fisse per tema (seme dal nome), stelle ordinate da sinistra a destra
    final rnd = math.Random(tema.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff));
    final n = math.min(enigmi.length, grande ? 40 : 24);
    final pt = [
      for (var i = 0; i < n; i++) Offset(12 + rnd.nextDouble() * (size.width - 24), 12 + rnd.nextDouble() * (size.height - 24)),
    ]..sort((a, b) => a.dx.compareTo(b.dx));
    final accese = [for (var i = 0; i < n; i++) risolti.contains(enigmi[i].id)];
    final linea = Paint()
      ..color = const Color(0x99E9C88D)
      ..strokeWidth = 1;
    Offset? prima;
    for (var i = 0; i < n; i++) {
      if (!accese[i]) continue;
      if (prima != null) canvas.drawLine(prima, pt[i], linea);
      prima = pt[i];
    }
    for (var i = 0; i < n; i++) {
      if (accese[i]) {
        canvas.drawCircle(pt[i], grande ? 7 : 5, Paint()..color = const Color(0x55FFE9B0));
        canvas.drawCircle(pt[i], grande ? 3 : 2.2, Paint()..color = const Color(0xFFFFF4D6));
      } else {
        canvas.drawCircle(pt[i], 1.4, Paint()..color = const Color(0x66C0BBDA));
      }
    }
  }

  @override
  bool shouldRepaint(_Costellazione old) => old.risolti.length != risolti.length;
}

// ================================================================ idea 25: l'immagine che si svela

/// Parole che hanno già un'immagine nel gioco (si allargheranno con la grafica fatta su Colab).
const immaginiSvela = {
  'arena': 'assets/grafica/arte/arena.webp',
  'castello': 'assets/grafica/arte/castello.webp',
  'carte': 'assets/grafica/arte/carte.webp',
  'passaporto': 'assets/grafica/arte/passaporto.webp',
  'orizzonte': 'assets/grafica/arte/orizzonte.webp',
  'alchimista': 'assets/grafica/avatar/avatar_alchimista.webp',
  'astronoma': 'assets/grafica/avatar/avatar_astronoma.webp',
  'bibliotecaria': 'assets/grafica/avatar/avatar_bibliotecaria.webp',
  'cartografo': 'assets/grafica/avatar/avatar_cartografo.webp',
  'drago': 'assets/grafica/avatar/avatar_drago.webp',
  'gufo': 'assets/grafica/avatar/avatar_gufo.webp',
  'monaco': 'assets/grafica/avatar/avatar_monaco.webp',
  'pilota': 'assets/grafica/avatar/avatar_pilota.webp',
  'robot': 'assets/grafica/avatar/avatar_robot.webp',
  'sirena': 'assets/grafica/avatar/avatar_sirena.webp',
  'volpe': 'assets/grafica/avatar/avatar_volpe.webp',
  'viaggiatrice': 'assets/grafica/avatar/avatar_viaggiatrice.webp',
  'aurora': 'assets/grafica/sfondi/sfondo_aurora.jpg',
  'nebulosa': 'assets/grafica/sfondi/sfondo_nebulosa.jpg',
  'galassia': 'assets/grafica/skin/orbe_galassia.webp',
  'ghiaccio': 'assets/grafica/skin/orbe_ghiaccio.webp',
  'sole': 'assets/grafica/skin/orbe_sole.webp',
  'coppa': 'assets/grafica/coppe/coppa_torneo.webp',
};

class SchermataSvela extends StatefulWidget {
  final Gioco gioco;
  const SchermataSvela({super.key, required this.gioco});
  @override
  State<SchermataSvela> createState() => _SchermataSvelaState();
}

class _SchermataSvelaState extends State<SchermataSvela> {
  static const _lato = 6, _maxTentativi = 12;
  final _rnd = math.Random();
  late List<String> _parole;
  int _indice = 0, _punti = 0, _tentativi = 0;
  late Set<int> _aperte;
  String _scritto = '';
  String? _msg;
  bool _risolta = false;
  final List<(String, double)> _provate = [];

  Gioco get g => widget.gioco;
  String get _parola => _parole[_indice];

  @override
  void initState() {
    super.initState();
    _parole = immaginiSvela.keys.where((w) => g.sasd.conosce(w)).toList()..shuffle(_rnd);
    _parole = _parole.take(5).toList();
    _nuova();
  }

  void _nuova() {
    _aperte = {};
    _apri(3);
    _tentativi = 0;
    _risolta = false;
    _provate.clear();
    _msg = null;
  }

  void _apri(int n) {
    final chiuse = [for (var i = 0; i < _lato * _lato; i++) if (!_aperte.contains(i)) i]..shuffle(_rnd);
    _aperte.addAll(chiuse.take(n));
  }

  bool _valutando = false;
  Future<void> _prova() async {
    final w = normalizza(_scritto.trim());
    if (w.isEmpty || _risolta || _valutando) return;
    _valutando = true;
    final a = await g.valutaEnigma(g.perParola(_parola), w);
    _valutando = false;
    if (!mounted || _risolta) return;
    if (a.datiMancanti) { setState(() => _msg = 'Percentuali non disponibili. Riprova tra poco.'); return; }
    setState(() {
      _scritto = '';
      if (a.percentuale == null) {
        _msg = 'Non conosco «$w»';
        return;
      }
      _tentativi++;
      if (a.esatta) {
        _risolta = true;
        final bonus = 20 + (_lato * _lato - _aperte.length) * 3;
        _punti += bonus;
        _aperte = {for (var i = 0; i < _lato * _lato; i++) i};
        _msg = 'Era «$_parola»! +$bonus';
        Effetti.suono('trovata');
        return;
      }
      final pct = a.percentuale!;
      _provate.insert(0, (w, pct));
      // più sei vicino, più tessere si aprono
      _apri(1 + (pct / 15).floor());
      _msg = '«$w» ${formattaPct(pct)}';
      Effetti.suono(pct >= 60 ? 'vicino' : 'freddo');
      if (_tentativi >= _maxTentativi) {
        _risolta = true;
        _aperte = {for (var i = 0; i < _lato * _lato; i++) i};
        _msg = 'Era «$_parola»';
      }
    });
  }

  Future<void> _avanti() async {
    if (_indice + 1 >= _parole.length) {
      g.progressi.guadagna('minigioco', math.min(60, _punti ~/ 10));
      if (_punti > (g.progressi.recordMini['svela'] ?? 0)) g.progressi.recordMini['svela'] = _punti;
      await g.progressi.salva();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1C1838),
          title: Text('$_punti punti', style: serif(24, color: kOro)),
          content: Text('+${math.min(60, _punti ~/ 10)} monete', style: const TextStyle(color: kTesto)),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Chiudi', style: TextStyle(color: kOroChiaro)))],
        ),
      );
      if (mounted) Navigator.pop(context);
      return;
    }
    setState(() {
      _indice++;
      _nuova();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'avventura', intensitaNebulosa: .43, accento: kCiano,
          child: SafeArea(
            child: Column(children: [
              Intestazione(gioco: g, titolo: 'Svela'),
              Text('Immagine ${_indice + 1} di ${_parole.length} · $_punti punti · tentativi ${_tentativi}/$_maxTentativi',
                  style: const TextStyle(color: kOroChiaro)),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AspectRatio(
                  aspectRatio: 1.35,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(fit: StackFit.expand, children: [
                      Image.asset(immaginiSvela[_parola]!, fit: BoxFit.cover),
                      GridView.count(
                        crossAxisCount: _lato,
                        childAspectRatio: 1.35,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          for (var i = 0; i < _lato * _lato; i++)
                            AnimatedOpacity(
                              duration: const Duration(milliseconds: 400),
                              opacity: _aperte.contains(i) ? 0 : 1,
                              child: Container(
                                  decoration: BoxDecoration(
                                      color: const Color(0xFF221C45), border: Border.all(color: const Color(0xFF3F3578), width: .5))),
                            ),
                        ],
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              if (_msg != null) Text(_msg!, style: const TextStyle(color: kCiano, fontWeight: FontWeight.w700, fontSize: 16)),
              Expanded(
                child: ListView(padding: const EdgeInsets.symmetric(horizontal: 24), children: [
                  for (final (w, p) in _provate.take(4))
                    Text('$w · ${p.toStringAsFixed(0)}%', textAlign: TextAlign.center, style: const TextStyle(color: kSmorto)),
                ]),
              ),
              if (_risolta)
                Padding(padding: const EdgeInsets.all(16), child: PulsanteOro(_indice + 1 >= _parole.length ? 'Fine' : 'Prossima immagine', onTap: _avanti))
              else ...[
                Container(
                  height: 48,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                      color: const Color(0xFF110E26), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF8A7049))),
                  child: Text(_scritto.isEmpty ? 'Cosa c\'è nell\'immagine?' : _scritto,
                      style: TextStyle(color: _scritto.isEmpty ? const Color(0xFF8D86AB) : kTesto, fontSize: 18)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                  child: Tastiera(
                    onLettera: (l) => setState(() => _scritto += l),
                    onCancella: () => setState(() {
                      if (_scritto.isNotEmpty) _scritto = _scritto.substring(0, _scritto.length - 1);
                    }),
                    onInvio: _prova,
                  ),
                ),
              ],
            ]),
          ),
        ),
      );
}
