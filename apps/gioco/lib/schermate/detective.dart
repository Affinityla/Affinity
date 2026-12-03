import '../servizi/segnalibro_storie.dart';
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/creazioni.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/tastiera.dart';

/// Detective, versione giallo (2/12/2026): SUREKSI scrive un caso con sospettati e capitoli.
/// In ogni capitolo si trova la parola nascosta, che sblocca gli indizi: per ognuno si decide
/// se tenerlo o scartarlo, e intanto si possono scartare i sospettati. Alla fine gli indizi
/// tenuti si uniscono nel grande indizio (solo se sono quelli giusti) e si accusa il colpevole,
/// poi si sceglie il movente.
class SchermataDetective extends StatefulWidget {
  final Gioco gioco;

  /// Solo per le foto di prova: un caso già pronto.
  final Caso? casoProva;
  const SchermataDetective({super.key, required this.gioco, this.casoProva});
  @override
  State<SchermataDetective> createState() => _SchermataDetectiveState();
}

enum _Fase { lettura, grandeIndizio, accusa, movente, esito }

class _SchermataDetectiveState extends State<SchermataDetective> {
  Gioco get g => widget.gioco;
  Caso? _caso;
  bool _carica = false;
  String? _avviso;
  _Fase _fase = _Fase.lettura;
  int _capitolo = 0;
  bool _trovata = false;
  String _scritto = '';
  final List<(String, double)> _tentativi = [];
  final List<bool> _aiutato = [];
  bool _indizio = false, _iniziale = false, _premiato = false, _nessunoPronto = false;

  /// Scelta su ogni indizio, chiave "capitolo-indice": true = tenuto, false = scartato.
  final Map<String, bool> _scelte = {};
  final Set<String> _scartati = {};
  String? _accusato, _moventeScelto;
  List<String> _moventi = const [];

  static const _temi = ['Un museo di notte', 'Un treno per Venezia', 'Una villa sul lago', 'Un circo', 'Una nave da crociera', 'Un castello in montagna'];

  @override
  void initState() {
    super.initState();
    if (widget.casoProva != null) { _inizia(widget.casoProva!); } else { _ripristina(); }
  }

  void _ripristina() {
    final j = SegnalibroStorie.leggi(g, 'indagine');
    if (j['caso'] is! Map) return;
    try {
      final c = Caso.daJson(j['caso'], g.sasd.conosce);
      if (c == null) return;
      final capitolo = j['capitolo'] as int, fase = _Fase.values.byName(j['fase']);
      if (capitolo < 0 || capitolo >= c.capitoli.length || fase == _Fase.esito) return;
      _capitolo = capitolo; _fase = fase; _trovata = j['trovata'] == true;
      _iniziale = j['iniziale'] == true; _indizio = j['indizio'] == true;
      _scelte.addAll(Map<String,bool>.from(j['scelte'])); _scartati.addAll(List<String>.from(j['scartati']));
      _aiutato.addAll(List<bool>.from(j['aiutato'])); _accusato = j['accusato'];
      _moventi = List<String>.from(j['moventi']);
      for (final t in j['tentativi'] as List) { _tentativi.add((t[0] as String,(t[1] as num).toDouble())); }
      _caso = c;
    } catch (_) { _caso = null; }
  }

  void _aggiornaCaso(VoidCallback cambia) {
    setState(cambia);
    if (widget.casoProva != null) return;
    final c = _caso;
    if (c == null || _fase == _Fase.esito) {
      g.prefs.remove(SegnalibroStorie.chiave(g, 'indagine')); return;
    }
    SegnalibroStorie.tocca(g, 'detective');
    SegnalibroStorie.scrivi(g, 'indagine', {'caso': c.toJson(), 'capitolo': _capitolo, 'fase': _fase.name,
      'trovata': _trovata, 'iniziale': _iniziale, 'indizio': _indizio, 'scelte': _scelte,
      'scartati': _scartati.toList(), 'aiutato': _aiutato, 'accusato': _accusato, 'moventi': _moventi,
      'tentativi': [for (final t in _tentativi) [t.$1,t.$2]]});
  }

  Future<void> _nuovo(String tema) async {
    _aggiornaCaso(() {
      _carica = true;
      _avviso = null;
    });
    final c = await Creazioni.caso(g, tema);
    if (!mounted) return;
    _aggiornaCaso(() {
      _carica = false;
      if (c == null) {
        _avviso = g.aehtra.ultimoStato == 503 || g.aehtra.ultimoStato == 0
            ? 'SUREKSI si sta svegliando: riprova tra un minuto.'
            : 'SUREKSI non è riuscita a scrivere un giallo convincente. Riprova.';
      } else {
        _inizia(c);
      }
    });
  }

  /// Prima scelta: un caso preparato da SUREKSI e approvato, non ancora giocato.
  Future<void> _pronto() async {
    _aggiornaCaso(() {
      _carica = true;
      _avviso = null;
    });
    final c = await Creazioni.casoPronto(g);
    if (!mounted) return;
    _aggiornaCaso(() {
      _carica = false;
      if (c == null) {
        _nessunoPronto = true;
      } else {
        _inizia(c);
      }
    });
  }

  void _inizia(Caso c) {
    Creazioni.segnaGiocato(g, c.id);
    _caso = c;
    _fase = _Fase.lettura;
    _capitolo = 0;
    _aiutato.clear();
    _scelte.clear();
    _scartati.clear();
    _accusato = null;
    _moventeScelto = null;
    _premiato = false;
    _moventi = c.movente.isEmpty || c.moventiFalsi.isEmpty ? const [] : ([c.movente, ...c.moventiFalsi]..shuffle());
    _resetParola();
  }

  void _resetParola() {
    _tentativi.clear();
    _indizio = false;
    _iniziale = false;
    _scritto = '';
    _trovata = _caso != null && _capitolo < _caso!.capitoli.length && _c.parola == null;
  }

  CapitoloCaso get _c => _caso!.capitoli[_capitolo];
  bool get _ultimo => _capitolo == _caso!.capitoli.length - 1;
  bool get _tastiera => _caso != null && _fase == _Fase.lettura && !_trovata;

  bool _valutando = false;
  Future<void> _prova() async {
    final t = _scritto.trim();
    if (_valutando || t.isEmpty || _trovata || _c.parola == null) return;
    final e = Enigma(id: 'det-$_capitolo', parola: _c.parola!, indizi: [_c.aiuto], forme: [_c.parola!]);
    _valutando = true;
    final a = await g.valutaEnigma(e, t);
    _valutando = false;
    if (!mounted || _trovata || _c.parola != e.parola) return;
    if (a.datiMancanti) { setState(() => _avviso = 'Percentuali non disponibili. Riprova tra poco.'); return; }
    setState(() => _scritto = '');
    if (a.esatta) {
      Effetti.vibra(3);
      Effetti.suono('trovata');
      _sblocca(aiutato: _indizio || _iniziale);
      return;
    }
    if (a.percentuale == null) {
      _aggiornaCaso(() => _avviso = 'Non conosco «$t»: prova un\'altra parola');
      return;
    }
    Effetti.vibra(a.percentuale! >= 70 ? 2 : 1);
    Effetti.suono(a.percentuale! >= 60 ? 'vicino' : 'freddo');
    _aggiornaCaso(() {
      _avviso = null;
      _tentativi.removeWhere((x) => x.$1 == a.parola);
      _tentativi.add((a.parola, a.percentuale!));
      _tentativi.sort((x, y) => y.$2.compareTo(x.$2));
    });
  }

  void _sblocca({required bool aiutato}) => _aggiornaCaso(() {
        _aiutato.add(aiutato);
        _trovata = true;
        _avviso = null;
      });

  bool get _capitoloDeciso => [for (var i = 0; i < _c.indizi.length; i++) _scelte.containsKey('$_capitolo-$i')].every((x) => x);

  void _prossimo() => _aggiornaCaso(() {
        if (_ultimo) {
          _fase = _Fase.grandeIndizio;
        } else {
          _capitolo++;
          _resetParola();
        }
      });

  Iterable<(IndizioGiallo, bool?)> get _tuttiConScelta sync* {
    for (var c = 0; c < _caso!.capitoli.length; c++) {
      final ind = _caso!.capitoli[c].indizi;
      for (var i = 0; i < ind.length; i++) {
        yield (ind[i], _scelte['$c-$i']);
      }
    }
  }

  List<IndizioGiallo> get _tenuti => [for (final (i, s) in _tuttiConScelta) if (s == true) i];
  bool get _perfetto => _tenuti.length == _caso!.indiziVeri && _tenuti.every((i) => i.vero);
  int get _scelteGiuste => _tuttiConScelta.where((x) => x.$2 == x.$1.vero).length;
  bool get _colpevoleGiusto => _accusato == _caso!.colpevole;
  bool get _moventeGiusto => _moventeScelto != null && _moventeScelto == _caso!.movente;

  int get _monete =>
      _aiutato.where((x) => !x).length * 4 + _aiutato.where((x) => x).length * 2 + _scelteGiuste * 2 +
      (_colpevoleGiusto ? 20 : 0) + (_moventeGiusto ? 10 : 0);

  void _accusa(String nome) => _aggiornaCaso(() {
        _accusato = nome;
        if (_moventi.isEmpty) {
          _chiudi();
        } else {
          _fase = _Fase.movente;
        }
      });

  void _scegliMovente(String m) => _aggiornaCaso(() {
        _moventeScelto = m;
        _chiudi();
      });

  void _chiudi() {
    _fase = _Fase.esito;
    if (_colpevoleGiusto) {
      Effetti.vibra(3);
      Effetti.suono('trovata');
    }
    _premia();
  }

  Future<void> _premia() async {
    if (_premiato) return;
    _premiato = true;
    await g.progressi.aggiungiMonete(_monete, 'detective');
    g.feedback.aggiungi({
      'tipo': 'detective',
      'titolo': _caso!.titolo,
      'senza_aiuti': _aiutato.where((x) => !x).length,
      'capitoli': _caso!.capitoli.length,
      'indizi_giusti': _scelteGiuste,
      'indizi': _tuttiConScelta.length,
      'grande_indizio': _perfetto,
      'colpevole': _colpevoleGiusto,
      'movente': _moventeGiusto,
    });
    if (mounted) _aggiornaCaso(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(
          scena: 'cittadella',
          accento: const Color(0xFFDC385E),
          child: SafeArea(
            child: Column(children: [
              TestataScena(
                  arte: 'cittadella',
                  child: Row(children: [
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                    Expanded(child: Text(_caso?.titolo ?? 'Detective', style: serif(22), overflow: TextOverflow.ellipsis)),
                    if (_caso != null && _fase == _Fase.lettura) Text('${_capitolo + 1}/${_caso!.capitoli.length}  ', style: const TextStyle(color: kSmorto)),
                  ])),
              Expanded(
                  child: _caso == null
                      ? _scelta()
                      : switch (_fase) {
                          _Fase.lettura => _lettura(),
                          _Fase.grandeIndizio => _grandeIndizio(),
                          _Fase.accusa => _accusaVista(),
                          _Fase.movente => _moventeVista(),
                          _Fase.esito => _esito(),
                        }),
              if (_tastiera) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: Container(
                    height: 48,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF15122C),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF4E4392)),
                    ),
                    child: Text(_scritto.isEmpty ? 'La parola nascosta…' : _scritto, style: TextStyle(color: _scritto.isEmpty ? kSmorto : kTesto, fontSize: 18)),
                  ),
                ),
                Tastiera(
                  onLettera: (l) => setState(() => _scritto += l),
                  onCancella: () => setState(() => _scritto = _scritto.isEmpty ? '' : _scritto.substring(0, _scritto.length - 1)),
                  onInvio: _prova,
                ),
              ],
            ]),
          ),
        ),
      );

  Widget _scelta() => ListView(padding: const EdgeInsets.all(16), children: [
        Pannello(
          raggio: 20,
          child: Row(children: [
            Image.asset(kImgPersonaggio('nyx', 'base'), height: 96),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                  'SUREKSI scrive un giallo a capitoli. In ogni capitolo trova la parola nascosta per sbloccare gli indizi, '
                  'poi decidi quali tenere e quali sono piste false. Alla fine accusa il colpevole.',
                  style: TextStyle(color: kTesto, fontSize: 15, height: 1.4)),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        if (!_carica) ...[
          PulsanteOro('Apri un nuovo caso', onTap: _pronto),
          const SizedBox(height: 8),
          Text(
              _nessunoPronto
                  ? 'Hai già giocato tutti i casi pronti. SUREKSI ne prepara di nuovi ogni giorno: intanto puoi fargliene scrivere uno adesso.'
                  : 'I casi pronti sono scritti da SUREKSI e controllati prima di arrivare a te.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _nessunoPronto ? kOroChiaro : kSmorto, fontSize: 13)),
          const SizedBox(height: 18),
        ],
        Text('Oppure fai scrivere a SUREKSI un caso adesso', style: serif(17)),
        const SizedBox(height: 4),
        const Text('Scegli dove si svolge: ci vuole qualche minuto.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
        const SizedBox(height: 10),
        if (_carica)
          const Column(children: [
            SizedBox(height: 20),
            CircularProgressIndicator(color: kOro),
            SizedBox(height: 10),
            Text('SUREKSI sta preparando il caso…', textAlign: TextAlign.center, style: TextStyle(color: kSmorto)),
          ])
        else
          for (final t in _temi)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                tileColor: const Color(0xFF1B1738),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFF3F3578))),
                leading: const Icon(Icons.search, color: kOro),
                title: Text(t, style: const TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
                trailing: const Icon(Icons.chevron_right, color: kOroChiaro),
                onTap: () => _nuovo(t),
              ),
            ),
        if (_avviso != null) Text(_avviso!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF9B9B))),
      ]);

  /// I sospettati: toccarli li scarta (o li riporta tra le ipotesi).
  Widget _sospettati({bool tocco = true}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Sospettati', style: serif(16, color: kOroTitolo)),
          const SizedBox(width: 8),
          if (tocco) const Expanded(child: Text('tocca per scartare un\'ipotesi', style: TextStyle(color: kSmorto, fontSize: 11.5))),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in _caso!.sospettati)
            GestureDetector(
              onTap: tocco ? () => _aggiornaCaso(() => _scartati.contains(s.nome) ? _scartati.remove(s.nome) : _scartati.add(s.nome)) : null,
              child: Opacity(
                opacity: _scartati.contains(s.nome) ? .45 : 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1738),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _scartati.contains(s.nome) ? const Color(0xFF4A4370) : kOro.withValues(alpha: .6)),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(s.nome,
                        style: TextStyle(
                            color: kTesto,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            decoration: _scartati.contains(s.nome) ? TextDecoration.lineThrough : null,
                            decorationColor: const Color(0xFFFF9B9B))),
                    if (s.ruolo.isNotEmpty) Text(s.ruolo, style: const TextStyle(color: kSmorto, fontSize: 11.5)),
                  ]),
                ),
              ),
            ),
        ]),
      ]);

  Widget _lettura() => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: [
        Text(_caso!.intro, style: const TextStyle(color: kSmorto, fontSize: 14.5, fontStyle: FontStyle.italic, height: 1.4)),
        const SizedBox(height: 12),
        if (_caso!.sospettati.isNotEmpty) ...[_sospettati(), const SizedBox(height: 14)],
        for (var i = 0; i < _capitolo; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_caso!.capitoli[i].svelato, style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.45)),
          ),
        if (!_trovata) ..._parolaNascosta() else ..._indiziCapitolo(),
      ]);

  List<Widget> _parolaNascosta() => [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFF1B1738),
            border: Border.all(color: kOro.withValues(alpha: .7)),
          ),
          // lo spazio della parola nascosta: una riga dorata (i quadratini ▢ sembravano un carattere rotto)
          child: Text.rich(
            TextSpan(style: const TextStyle(color: kTesto, fontSize: 16, height: 1.45), children: [
              for (final (i, pezzo) in _c.testo.split('___').indexed) ...[
                if (i > 0)
                  const TextSpan(
                      text: '      ',
                      style: TextStyle(decoration: TextDecoration.underline, decorationColor: kOro, decorationThickness: 2.5)),
                TextSpan(text: pezzo),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 6),
        const Text('Trova la parola nascosta per sbloccare gli indizi del capitolo.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final t in _tentativi.take(6))
            Chip(
              label: Text('${t.$1} · ${t.$2.toStringAsFixed(0)}%'),
              backgroundColor: Color.lerp(const Color(0xFF1B1738), const Color(0xFF5A3A12), (t.$2 / 100).clamp(0.0, 1.0)),
              labelStyle: const TextStyle(color: kTesto),
              side: BorderSide.none,
            ),
        ]),
        if (_avviso != null) Text(_avviso!, style: const TextStyle(color: kOroChiaro, fontSize: 13)),
        // l'indizio va a capo invece di uscire dallo schermo
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _indizio ? null : () => _aggiornaCaso(() => _indizio = true),
            icon: const Icon(Icons.lightbulb_outline, color: kCiano, size: 18),
            label: Text(_indizio ? _c.aiuto : 'Aiuto', softWrap: true, style: const TextStyle(color: kCiano)),
          ),
        ),
        Row(children: [
          TextButton(
            onPressed: _iniziale ? null : () => _aggiornaCaso(() => _iniziale = true),
            child: Text(_iniziale ? 'Inizia con «${_c.parola![0].toUpperCase()}», ${_c.parola!.length} lettere' : 'Iniziale',
                style: const TextStyle(color: kSmorto)),
          ),
          const Spacer(),
          TextButton(onPressed: () => _sblocca(aiutato: true), child: const Text('Svela', style: TextStyle(color: kSmorto))),
        ]),
      ];

  List<Widget> _indiziCapitolo() => [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFF1B1738),
            border: Border.all(color: kOro.withValues(alpha: .7)),
          ),
          child: Text(_c.svelato, style: const TextStyle(color: kTesto, fontSize: 16, height: 1.45)),
        ),
        const SizedBox(height: 14),
        if (_c.indizi.isNotEmpty) ...[
          Row(children: [
            const Icon(Icons.search_rounded, color: kOroChiaro, size: 18),
            const SizedBox(width: 6),
            Text('Indizi del capitolo', style: serif(17, color: kOroTitolo)),
          ]),
          const Text('Tieni quelli che portano al colpevole, scarta le piste false.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
          const SizedBox(height: 8),
          for (var i = 0; i < _c.indizi.length; i++) _cartaIndizio(i),
        ],
        const SizedBox(height: 8),
        PulsanteOro(_ultimo ? 'Unisci gli indizi' : 'Capitolo successivo', onTap: _capitoloDeciso ? _prossimo : null),
      ];

  Widget _cartaIndizio(int i) {
    final k = '$_capitolo-$i';
    final scelta = _scelte[k];
    Widget bottone(String testo, bool valore, IconData icona, Color colore) => Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _aggiornaCaso(() => _scelte[k] = valore),
            icon: Icon(icona, size: 17, color: scelta == valore ? kInchiostro : colore),
            label: Text(testo, style: TextStyle(color: scelta == valore ? kInchiostro : colore, fontWeight: FontWeight.w700)),
            style: OutlinedButton.styleFrom(
              backgroundColor: scelta == valore ? colore : Colors.transparent,
              side: BorderSide(color: colore.withValues(alpha: .7)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xE6141029),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scelta == null ? const Color(0xFF4E4392) : (scelta ? const Color(0xFF8EE6B0) : const Color(0xFF6A5A7A))),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_c.indizi[i].testo,
            style: TextStyle(
                color: scelta == false ? kSmorto : kTesto,
                fontSize: 15,
                height: 1.4,
                decoration: scelta == false ? TextDecoration.lineThrough : null)),
        const SizedBox(height: 10),
        Row(children: [
          bottone('Tieni', true, Icons.push_pin_rounded, const Color(0xFF8EE6B0)),
          const SizedBox(width: 10),
          bottone('Scarta', false, Icons.close_rounded, const Color(0xFFFF9B9B)),
        ]),
      ]),
    );
  }

  Widget _grandeIndizio() => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
        Text('Gli indizi che hai tenuto', style: serif(19, color: kOroTitolo)),
        const SizedBox(height: 8),
        if (_tenuti.isEmpty)
          const Text('Non hai tenuto nessun indizio.', style: TextStyle(color: kSmorto))
        else
          for (final i in _tenuti)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.push_pin_rounded, size: 15, color: Color(0xFF8EE6B0))),
                const SizedBox(width: 8),
                Expanded(child: Text(i.testo, style: const TextStyle(color: kTesto, fontSize: 14.5, height: 1.4))),
              ]),
            ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: const Color(0xFF1B1738),
            border: Border.all(color: _perfetto ? kOroChiaro : const Color(0xFF6A5A7A), width: _perfetto ? 1.6 : 1),
            boxShadow: _perfetto ? const [BoxShadow(color: Color(0x66E4C57A), blurRadius: 22)] : null,
          ),
          child: Column(children: [
            Icon(_perfetto ? Icons.auto_awesome_rounded : Icons.blur_on_rounded, color: _perfetto ? kOroChiaro : kSmorto, size: 30),
            const SizedBox(height: 6),
            Text(_perfetto ? 'Il grande indizio' : 'Gli indizi non combaciano', style: serif(21, color: _perfetto ? kOroTitolo : kTesto)),
            const SizedBox(height: 8),
            Text(
              _perfetto
                  ? _caso!.indizioFinale
                  : 'Qualcosa non torna: tra quelli che hai tenuto c\'è una pista falsa, oppure hai scartato un indizio vero. Il quadro resta sfocato: dovrai fidarti del tuo intuito.',
              textAlign: TextAlign.center,
              style: TextStyle(color: kTesto, fontSize: 15.5, height: 1.45, fontStyle: _perfetto ? FontStyle.italic : null),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        PulsanteOro('Accusa il colpevole', onTap: () => _aggiornaCaso(() => _fase = _Fase.accusa)),
      ]);

  Widget _accusaVista() => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
        Text('Chi è il colpevole?', style: serif(22, color: kOroTitolo)),
        const SizedBox(height: 4),
        const Text('Hai una sola accusa.', style: TextStyle(color: kSmorto)),
        const SizedBox(height: 12),
        for (final s in _caso!.sospettati)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Opacity(
              opacity: _scartati.contains(s.nome) ? .5 : 1,
              child: ListTile(
                tileColor: const Color(0xFF1B1738),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: kOro.withValues(alpha: .5))),
                leading: const Icon(Icons.person_rounded, color: kOroChiaro),
                title: Text(s.nome, style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                subtitle: Text(_scartati.contains(s.nome) ? '${s.ruolo} · scartato' : s.ruolo, style: const TextStyle(color: kSmorto)),
                trailing: const Icon(Icons.gavel_rounded, color: Color(0xFFFF9B9B)),
                onTap: () => _accusa(s.nome),
              ),
            ),
          ),
        TextButton(onPressed: () => _aggiornaCaso(() => _fase = _Fase.grandeIndizio), child: const Text('Rivedi gli indizi', style: TextStyle(color: kSmorto))),
      ]);

  Widget _moventeVista() => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
        Text('Perché l\'ha fatto?', style: serif(22, color: kOroTitolo)),
        const SizedBox(height: 4),
        Text('Hai accusato $_accusato. Ora scegli il movente.', style: const TextStyle(color: kSmorto)),
        const SizedBox(height: 12),
        for (final m in _moventi)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              tileColor: const Color(0xFF1B1738),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFF3F3578))),
              title: Text(m, style: const TextStyle(color: kTesto, height: 1.35)),
              trailing: const Icon(Icons.chevron_right, color: kOroChiaro),
              onTap: () => _scegliMovente(m),
            ),
          ),
      ]);

  Widget _esito() => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
        Pannello(
          child: Column(children: [
            Icon(_colpevoleGiusto ? Icons.verified_rounded : Icons.help_outline_rounded,
                color: _colpevoleGiusto ? const Color(0xFF8EE6B0) : const Color(0xFFFF9B9B), size: 40),
            const SizedBox(height: 6),
            Text(_colpevoleGiusto ? 'Caso risolto!' : 'Il colpevole è sfuggito', style: serif(24)),
            const SizedBox(height: 8),
            Text('Il colpevole era ${_caso!.colpevole}.', style: const TextStyle(color: kTesto, fontSize: 16, fontWeight: FontWeight.w700)),
            if (_caso!.movente.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Movente: ${_caso!.movente}', textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, height: 1.35)),
            ],
            if (_moventi.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(_moventeGiusto ? 'Hai indovinato anche il movente.' : 'Il movente che hai scelto non era quello giusto.',
                  style: TextStyle(color: _moventeGiusto ? const Color(0xFF8EE6B0) : kSmorto, fontSize: 13)),
            ],
            const SizedBox(height: 10),
            Text('Indizi giudicati bene: $_scelteGiuste su ${_tuttiConScelta.length}', style: const TextStyle(color: kSmorto)),
            const SizedBox(height: 8),
            Monete(_monete, dimensione: 22),
          ]),
        ),
        const SizedBox(height: 14),
        Text('Come stavano davvero le cose', style: serif(17, color: kOroTitolo)),
        const SizedBox(height: 8),
        for (final (i, s) in _tuttiConScelta)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(s == i.vero ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    size: 17, color: s == i.vero ? const Color(0xFF8EE6B0) : const Color(0xFFFF9B9B)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(TextSpan(style: const TextStyle(color: kTesto, fontSize: 14, height: 1.4), children: [
                  TextSpan(text: i.vero ? 'Vero · ' : 'Pista falsa · ', style: TextStyle(color: i.vero ? kOroChiaro : kSmorto, fontWeight: FontWeight.w700)),
                  TextSpan(text: i.testo),
                ])),
              ),
            ]),
          ),
        const SizedBox(height: 14),
        PulsanteOro('Un altro caso', onTap: () => _aggiornaCaso(() {
              _caso = null;
              _nessunoPronto = false;
            })),
      ]);
}
