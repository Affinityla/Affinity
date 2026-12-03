import 'package:flutter/material.dart';
import '../servizi/effetti.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import 'partita.dart';

/// Idea 18: prova di grado. Tre enigmi un po' sopra il livello onesto, uno dopo l'altro:
/// risolverli tutti fa salire di grado (+100 monete); se uno sfugge si riprova domani.
class SchermataProva extends StatefulWidget {
  final Gioco gioco;

  /// Solo per le foto di prova: esiti già decisi.
  final List<bool?>? esitiProva;
  const SchermataProva({super.key, required this.gioco, this.esitiProva});

  static const premio = 100;

  @override
  State<SchermataProva> createState() => _SchermataProvaState();
}

class _SchermataProvaState extends State<SchermataProva> {
  Gioco get g => widget.gioco;
  late final List<Enigma> _enigmi = g.enigmiProva();
  late final List<bool?> _esiti = widget.esitiProva ?? List<bool?>.filled(3, null);
  late final String _da = g.progressi.grado, _a = g.progressi.prossimoGrado ?? g.progressi.grado;
  bool _chiusa = false;

  int get _prossimo => _esiti.indexWhere((x) => x == null);
  bool get _fallita => _esiti.contains(false);
  bool get _superata => !_esiti.contains(null) && !_fallita;

  Future<void> _gioca() async {
    final i = _prossimo;
    if (i < 0 || i >= _enigmi.length) return;
    final e = _enigmi[i];
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'PROVA ${i + 1}/3'),
    ));
    if (!mounted) return;
    setState(() => _esiti[i] = g.progressi.risolti.contains(e.id));
    if (_fallita || _superata) await _chiudi();
  }

  Future<void> _chiudi() async {
    if (_chiusa) return;
    _chiusa = true;
    final pr = g.progressi;
    if (_superata) {
      pr.gradoIndice++;
      pr.provaRitento = null;
      await pr.aggiungiMonete(SchermataProva.premio, 'prova');
      Effetti.vibra(3);
    } else {
      pr.provaRitento = Progressi.giorno(DateTime.now().add(const Duration(days: 1)));
      await pr.salva();
    }
    g.feedback.aggiungi({'tipo': 'prova_grado', 'grado': _a, 'superata': _superata, 'elo': pr.livelloOnesto});
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final finita = _superata || _fallita;
    return Scaffold(
      body: Cosmo(scena: 'anfiteatro', 
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            TestataScena(arte: 'anfiteatro', child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
              Expanded(child: Text('Prova di grado', style: serif(24))),
            ])),
            const SizedBox(height: 8),
            Pannello(
              raggio: 20,
              child: Column(children: [
                LayoutBuilder(builder: (context, spazio) {
                  final verticale = spazio.maxWidth < MediaQuery.textScalerOf(context).scale(240);
                  final prima = _Grado(_da, attivo: !_superata);
                  final dopo = _Grado(_a, attivo: _superata);
                  if (verticale) return Column(children: [
                    prima, const Icon(Icons.arrow_downward, color: kOro), dopo,
                  ]);
                  return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(child: prima),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Icon(Icons.arrow_forward, color: kOro)),
                    Flexible(child: dopo),
                  ]);
                }),
                const SizedBox(height: 12),
                Text(
                  'Tre enigmi scelti un po\' sopra il tuo livello onesto (${g.progressi.livelloOnesto}). '
                  'Risolvili tutti e tre per diventare $_a. Se uno ti sfugge, riprovi domani.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kSmorto, fontSize: 13.5, height: 1.35),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: const Color(0xFF1B1738),
                  border: Border.all(
                      color: switch (_esiti[i]) {
                    true => const Color(0xFF7BE0A0),
                    false => const Color(0xFFFF8A8A),
                    null => i == _prossimo && !finita ? kOro : const Color(0xFF3F3578),
                  }),
                ),
                child: Row(children: [
                  Icon(
                    switch (_esiti[i]) {
                      true => Icons.check_circle,
                      false => Icons.cancel,
                      null => Icons.lock_outline,
                    },
                    color: switch (_esiti[i]) {
                      true => const Color(0xFF7BE0A0),
                      false => const Color(0xFFFF8A8A),
                      null => kSmorto,
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                        _esiti[i] == null
                            ? 'Enigma ${i + 1}${i < _enigmi.length ? ' · ${Enigma.nomiDifficolta[g.difficoltaDi(_enigmi[i])] ?? ''}' : ''}'
                            : '«${i < _enigmi.length ? _enigmi[i].parola : '?'}» ${_esiti[i]! ? 'trovata' : 'sfuggita'}',
                        style: const TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            const SizedBox(height: 8),
            if (_superata)
              Pannello(
                child: Column(children: [
                  Text('Ora sei $_a!', style: serif(24)),
                  const SizedBox(height: 6),
                  const Monete(SchermataProva.premio, dimensione: 22),
                ]),
              )
            else if (_fallita)
              const Pannello(
                child: Text('Prova non superata. Domani puoi riprovare con tre enigmi nuovi.',
                    textAlign: TextAlign.center, style: TextStyle(color: kOroChiaro, fontSize: 15)),
              )
            else if (_enigmi.length < 3)
              const Text('Non ci sono abbastanza enigmi nuovi per la prova.', textAlign: TextAlign.center, style: TextStyle(color: kSmorto))
            else
              PulsanteOro(_prossimo == 0 ? 'Inizia la prova' : 'Enigma ${_prossimo + 1} di 3', onTap: _gioca),
          ]),
        ),
      ),
    );
  }
}

class _Grado extends StatelessWidget {
  final String nome;
  final bool attivo;
  const _Grado(this.nome, {required this.attivo});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: attivo ? const Color(0x33E9C88D) : const Color(0xFF15122C),
          border: Border.all(color: attivo ? kOro : const Color(0xFF3F3578)),
        ),
        child: Text(nome, textAlign: TextAlign.center, style: TextStyle(color: attivo ? kOroChiaro : kSmorto, fontSize: 15, fontWeight: FontWeight.w700)),
      );
}
