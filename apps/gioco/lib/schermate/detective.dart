import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/creazioni.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/tastiera.dart';

/// Idea 13: Detective. Un caso scritto da Aethra in 5 pezzi: ogni pezzo nasconde una parola-chiave;
/// trovarla (con la percentuale di vicinanza del gioco) svela il pezzo dopo.
class SchermataDetective extends StatefulWidget {
  final Gioco gioco;

  /// Solo per le foto di prova: un caso già pronto.
  final Caso? casoProva;
  const SchermataDetective({super.key, required this.gioco, this.casoProva});
  @override
  State<SchermataDetective> createState() => _SchermataDetectiveState();
}

class _SchermataDetectiveState extends State<SchermataDetective> {
  Gioco get g => widget.gioco;
  Caso? _caso;
  bool _carica = false;
  String? _avviso;
  int _capitolo = 0;
  String _scritto = '';
  final List<(String, double)> _tentativi = [];
  final List<bool> _aiutato = [];
  bool _indizio = false, _iniziale = false, _premiato = false;

  static const _temi = ['Un museo di notte', 'Un treno per Venezia', 'Una villa sul lago', 'Un circo', 'Una nave da crociera', 'Un castello in montagna'];

  @override
  void initState() {
    super.initState();
    _caso = widget.casoProva;
  }

  Future<void> _nuovo(String tema) async {
    setState(() {
      _carica = true;
      _avviso = null;
    });
    final c = await Creazioni.caso(g, tema);
    if (!mounted) return;
    setState(() {
      _carica = false;
      if (c == null) {
        _avviso = g.aehtra.ultimoStato == 503 || g.aehtra.ultimoStato == 0
            ? 'Aethra si sta svegliando: riprova tra un minuto.'
            : 'Aethra non è riuscita a scrivere un caso convincente. Riprova.';
      } else {
        _caso = c;
        _capitolo = 0;
        _aiutato.clear();
        _premiato = false;
        _reset();
      }
    });
  }

  void _reset() {
    _tentativi.clear();
    _indizio = false;
    _iniziale = false;
    _scritto = '';
  }

  CapitoloCaso get _c => _caso!.capitoli[_capitolo];
  bool get _finito => _caso != null && _capitolo >= _caso!.capitoli.length;

  void _prova() {
    final t = _scritto.trim();
    if (t.isEmpty || _finito) return;
    final e = Enigma(id: 'det-$_capitolo', parola: _c.parola, indizi: [_c.indizio], forme: [_c.parola]);
    final a = g.sasd.valuta(e, t);
    setState(() => _scritto = '');
    if (a.esatta) {
      Effetti.vibra(3);
      Effetti.suono('trovata');
      _avanti(aiutato: _indizio || _iniziale);
      return;
    }
    if (a.percentuale == null) {
      setState(() => _avviso = 'Non conosco «$t»: prova un\'altra parola');
      return;
    }
    Effetti.vibra(a.percentuale! >= 70 ? 2 : 1);
    Effetti.suono(a.percentuale! >= 60 ? 'vicino' : 'freddo');
    setState(() {
      _avviso = null;
      _tentativi.removeWhere((x) => x.$1 == a.parola);
      _tentativi.add((a.parola, a.percentuale!));
      _tentativi.sort((x, y) => y.$2.compareTo(x.$2));
    });
  }

  void _avanti({required bool aiutato}) {
    setState(() {
      _aiutato.add(aiutato);
      _capitolo++;
      _reset();
    });
    if (_finito) _premia();
  }

  Future<void> _premia() async {
    if (_premiato) return;
    _premiato = true;
    final n = _aiutato.where((x) => !x).length * 8 + _aiutato.where((x) => x).length * 4;
    await g.progressi.aggiungiMonete(n, 'detective');
    g.feedback.aggiungi({'tipo': 'detective', 'titolo': _caso!.titolo, 'senza_aiuti': _aiutato.where((x) => !x).length, 'capitoli': _aiutato.length});
    if (mounted) setState(() {});
  }

  String _testoSvelato(int i) => _caso!.capitoli[i].testo.replaceAll('___', _caso!.capitoli[i].parola.toUpperCase());

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'cittadella', 
          accento: const Color(0xFFDC385E),
          child: SafeArea(
            child: Column(children: [
              TestataScena(arte: 'cittadella', child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                Expanded(child: Text(_caso?.titolo ?? 'Detective', style: serif(22), overflow: TextOverflow.ellipsis)),
                if (_caso != null && !_finito) Text('${_capitolo + 1}/${_caso!.capitoli.length}  ', style: const TextStyle(color: kSmorto)),
              ])),
              Expanded(child: _caso == null ? _scelta() : _lettura()),
              if (_caso != null && !_finito) ...[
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
                    child: Text(_scritto.isEmpty ? 'La parola nascosta…' : _scritto,
                        style: TextStyle(color: _scritto.isEmpty ? kSmorto : kTesto, fontSize: 18)),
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
              child: Text('Aethra scrive un piccolo giallo in 5 pezzi. In ogni pezzo manca una parola: trovala e la storia va avanti.',
                  style: TextStyle(color: kTesto, fontSize: 15, height: 1.4)),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Dove si svolge il caso?', style: serif(18)),
        const SizedBox(height: 10),
        if (_carica)
          const Column(children: [
            SizedBox(height: 20),
            CircularProgressIndicator(color: kOro),
            SizedBox(height: 10),
            Text('Aethra sta scrivendo il caso… (può volerci un minuto)', style: TextStyle(color: kSmorto)),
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

  Widget _lettura() => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: [
        Text(_caso!.intro, style: const TextStyle(color: kSmorto, fontSize: 14.5, fontStyle: FontStyle.italic, height: 1.4)),
        const SizedBox(height: 12),
        for (var i = 0; i < _capitolo && i < _caso!.capitoli.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_testoSvelato(i), style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.45)),
          ),
        if (!_finito) ...[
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
                        text: '\u2007\u2007\u2007\u2007\u2007\u2007',
                        style: TextStyle(decoration: TextDecoration.underline, decorationColor: kOro, decorationThickness: 2.5)),
                  TextSpan(text: pezzo),
                ],
              ]),
            ),
          ),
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
              onPressed: _indizio ? null : () => setState(() => _indizio = true),
              icon: const Icon(Icons.lightbulb_outline, color: kCiano, size: 18),
              label: Text(_indizio ? _c.indizio : 'Indizio', softWrap: true, style: const TextStyle(color: kCiano)),
            ),
          ),
          Row(children: [
            TextButton(
              onPressed: _iniziale ? null : () => setState(() => _iniziale = true),
              child: Text(_iniziale ? 'Inizia con «${_c.parola[0].toUpperCase()}», ${_c.parola.length} lettere' : 'Iniziale',
                  style: const TextStyle(color: kSmorto)),
            ),
            const Spacer(),
            TextButton(onPressed: () => _avanti(aiutato: true), child: const Text('Svela', style: TextStyle(color: kSmorto))),
          ]),
        ] else
          Pannello(
            child: Column(children: [
              Text('Caso risolto!', style: serif(24)),
              const SizedBox(height: 6),
              Text('${_aiutato.where((x) => !x).length} parole su ${_aiutato.length} trovate senza aiuti',
                  style: const TextStyle(color: kSmorto)),
              const SizedBox(height: 8),
              Monete(_aiutato.where((x) => !x).length * 8 + _aiutato.where((x) => x).length * 4, dimensione: 22),
              const SizedBox(height: 12),
              PulsanteOro('Un altro caso', onTap: () => setState(() => _caso = null)),
            ]),
          ),
      ]);
}
