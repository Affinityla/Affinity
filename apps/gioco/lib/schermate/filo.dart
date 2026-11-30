import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/missioni.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import 'negozio.dart' show Intestazione;
import 'partita.dart';

/// Filo tematico: 5 parole legate da un tema nascosto. Dopo la 2ª si può tentare di
/// indovinare il tema (una volta sola, 4 scelte): prima lo indovini, più monete prendi.
class SchermataFilo extends StatefulWidget {
  final Gioco gioco;
  final Filo? filo;
  const SchermataFilo({super.key, required this.gioco, this.filo});
  @override
  State<SchermataFilo> createState() => _SchermataFiloState();
}

class _SchermataFiloState extends State<SchermataFilo> {
  Gioco get g => widget.gioco;
  late Filo? _f = widget.filo ?? _nuovo();
  bool _premiato = false;

  Filo? _nuovo() => Filo.crea(g.catalogo.tutti, g.temaDi, g.progressi.risolti);

  Future<void> _gioca() async {
    final f = _f;
    final e = f?.prossimo;
    if (f == null || e == null) return;
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.filo, titolo: 'FILO · ${f.fatti + 1}/${f.enigmi.length}'),
    ));
    if (!mounted) return;
    setState(() => f.registra(g.progressi.risolti.contains(e.id)));
    if (f.finito) await _premia();
  }

  Future<void> _premia() async {
    final f = _f;
    if (f == null || _premiato) return;
    _premiato = true;
    if (f.bonus > 0) {
      await g.progressi.aggiungiMonete(f.bonus);
      HapticFeedback.mediumImpact();
    }
    await Obiettivi.evento(g.progressi, 'filo');
    g.feedback.aggiungi({'tipo': 'filo', 'tema': f.tema, 'trovate': f.trovate, 'ipotesi': f.ipotesi, 'dopo': f.ipotesiDopo});
    if (mounted) setState(() {});
  }

  Future<void> _indovina() async {
    final f = _f;
    if (f == null || !f.puoIndovinare) return;
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 22,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Qual è il filo?', style: serif(22)),
            const SizedBox(height: 4),
            Text('Una sola possibilità · se è giusto: +${Filo.bonusIpotesi[f.fatti] ?? 0} monete',
                style: const TextStyle(color: kSmorto, fontSize: 13)),
            const SizedBox(height: 12),
            for (final s in f.scelte)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(c, s),
                    child: Ink(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: const Color(0xFF2A2260),
                        border: Border.all(color: const Color(0xFF4E4392)),
                      ),
                      child: Text(s, style: const TextStyle(color: kTesto, fontSize: 16, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
    if (scelta == null || !mounted) return;
    final giusto = f.indovina(scelta);
    giusto ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: giusto ? const Color(0xFF1E3A2C) : const Color(0xFF3A2440),
      content: Text(giusto
          ? 'Esatto! Il filo è «${f.tema}»: +${Filo.bonusIpotesi[f.ipotesiDopo] ?? 0} monete a fine filo.'
          : 'Non è quello. Scoprirai il filo alla fine.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Filo tematico'),
            Expanded(
              child: f == null
                  ? const Center(child: Text('Non ci sono abbastanza enigmi per un filo.', style: TextStyle(color: kSmorto)))
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                      Pannello(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(f.finito ? 'Il filo era' : 'Un filo nascosto', style: const TextStyle(color: kSmorto, fontSize: 13, letterSpacing: 1)),
                          const SizedBox(height: 4),
                          Text(f.finito || f.indovinato ? f.tema : '? ? ?', style: serif(26)),
                          const SizedBox(height: 6),
                          Text(
                              f.finito
                                  ? 'Hai trovato ${f.trovate} parole su ${f.enigmi.length}.'
                                  : '5 parole legate da un tema segreto. Dalla 2ª puoi provare a indovinarlo: prima ci arrivi, più monete prendi.',
                              style: const TextStyle(color: kTesto, fontSize: 14, height: 1.4)),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      for (var i = 0; i < f.enigmi.length; i++) _Perla(i: i, f: f),
                      const SizedBox(height: 14),
                      if (f.finito) ...[
                        if (f.bonus > 0)
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(99),
                                color: const Color(0x33E9C88D),
                                border: Border.all(color: kBordoOro),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Monete(f.bonus, dimensione: 17),
                                const Text('  bonus del filo', style: TextStyle(color: kOroChiaro, fontSize: 13)),
                              ]),
                            ),
                          ),
                        const SizedBox(height: 14),
                        PulsanteOro('Nuovo filo', onTap: () => setState(() {
                              _f = _nuovo();
                              _premiato = false;
                            })),
                      ] else ...[
                        PulsanteOro(f.fatti == 0 ? 'Inizia il filo' : 'Parola ${f.fatti + 1} di ${f.enigmi.length}', onTap: _gioca),
                        const SizedBox(height: 10),
                        if (f.puoIndovinare)
                          PulsanteScuro(icona: Icons.psychology_alt_outlined, testo: 'Indovina il filo', evidenziato: true, onTap: _indovina)
                        else if (f.ipotesi != null)
                          Center(
                            child: Text(f.indovinato ? '✓ Filo indovinato' : 'Ipotesi usata: «${f.ipotesi}»',
                                style: TextStyle(color: f.indovinato ? const Color(0xFF7BE0A0) : kSmorto, fontSize: 14)),
                          )
                        else
                          const Center(
                              child: Text('Potrai indovinare il filo dopo la 2ª parola', style: TextStyle(color: kSmorto, fontSize: 13))),
                      ],
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Perla extends StatelessWidget {
  final int i;
  final Filo f;
  const _Perla({required this.i, required this.f});
  @override
  Widget build(BuildContext context) {
    final fatto = i < f.fatti;
    final ok = fatto && f.esiti[i];
    final e = f.enigmi[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1738),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: i == f.fatti && !f.finito ? kOro : (ok ? const Color(0x997BE0A0) : const Color(0xFF3F3578))),
      ),
      child: Row(children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? const Color(0x337BE0A0) : const Color(0x22FFFFFF)),
          child: Text('${i + 1}', style: serif(15, color: ok ? const Color(0xFF7BE0A0) : kOro, spacing: 0)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            fatto || f.finito ? e.parola.toUpperCase() : List.filled(e.parola.length, '_').join(' '),
            style: serif(17, color: fatto ? (ok ? kOroTitolo : kSmorto) : const Color(0xFF7D76A0), spacing: .08),
          ),
        ),
        if (fatto) Icon(ok ? Icons.check_circle : Icons.cancel_outlined, color: ok ? const Color(0xFF7BE0A0) : const Color(0xFFFF9B9B)),
      ]),
    );
  }
}
