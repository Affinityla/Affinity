import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../servizi/stagioni.dart';
import '../tema.dart';
import 'diario.dart';

Color _colore(String hex) => Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));

/// Idea 16 e 61: la stagione in corso con la storia di SUREKSI (un capitolo a settimana)
/// e il pass a 20 livelli. Dall'alto si apre l'archivio delle stagioni passate (idea 32).
class SchermataStagione extends StatefulWidget {
  final Gioco gioco;
  const SchermataStagione({super.key, required this.gioco});
  @override
  State<SchermataStagione> createState() => _SchermataStagioneState();
}

class _SchermataStagioneState extends State<SchermataStagione> {
  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    Stagioni.assicura(g.progressi);
  }

  Future<void> _ritira(int liv) async {
    final t = await Stagioni.ritira(g.progressi, liv);
    if (t == null || !mounted) return;
    Effetti.suono('moneta');
    Effetti.vibra(2);
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: const Color(0xFF1E3A2C), content: Text('Livello $liv: $t')));
  }

  @override
  Widget build(BuildContext context) {
    final pr = g.progressi, n = Stagioni.numero(), s = Stagioni.storia(n), sett = Stagioni.settimana();
    final liv = Stagioni.livello(pr.stagionePS), colore = _colore(s?.colore ?? '#E9C88D');
    return Scaffold(
      body: Cosmo(scena: 'trofei',
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
            TestataScena(arte: 'anfiteatro', child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
              Expanded(child: Text('Stagione $n', style: serif(24))),
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataArchivio(gioco: g))),
                icon: const Icon(Icons.inventory_2_outlined, color: kOroChiaro, size: 18),
                label: const Text('Archivio', style: TextStyle(color: kOroChiaro)),
              ),
            ])),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(colors: [colore.withValues(alpha: .28), const Color(0xFF1B1738)]),
                border: Border.all(color: colore),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s?.titolo ?? 'Una storia nuova', style: serif(22, color: colore)),
                const SizedBox(height: 4),
                Text('Settimana $sett di 4 · finisce tra ${Stagioni.giorniRimasti()} giorni', style: const TextStyle(color: kSmorto, fontSize: 13)),
              ]),
            ),
            const SizedBox(height: 14),
            Text('Il mistero di SUREKSI', style: serif(18)),
            const SizedBox(height: 8),
            for (var i = 0; i < (s?.capitoli.length ?? 0); i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1738),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: i < sett ? colore.withValues(alpha: .7) : const Color(0xFF3F3578)),
                ),
                child: i < sett
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Capitolo ${i + 1} · ${s!.capitoli[i].titolo}', style: TextStyle(color: colore, fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(s.capitoli[i].testo, style: const TextStyle(color: kTesto, fontSize: 15, height: 1.45)),
                      ])
                    : Row(children: [
                        const Icon(Icons.lock_outline, color: kSmorto),
                        const SizedBox(width: 10),
                        Expanded(child: Text(
                            i == sett
                                ? 'Capitolo ${i + 1}: si svela tra ${Stagioni.giorniAlCapitolo()} ${Stagioni.giorniAlCapitolo() == 1 ? 'giorno' : 'giorni'}'
                                : 'Capitolo ${i + 1}: settimana ${i + 1}',
                            style: const TextStyle(color: kSmorto))),
                      ]),
              ),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text('Pass di stagione', style: serif(18))),
              Text('Livello $liv/20 · ${pr.stagionePS} punti', style: const TextStyle(color: kOroChiaro, fontSize: 13)),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: liv >= 20 ? 1 : (pr.stagionePS % Stagioni.puntiPerLivello) / Stagioni.puntiPerLivello,
                minHeight: 8,
                color: colore,
                backgroundColor: const Color(0x22FFFFFF),
              ),
            ),
            const SizedBox(height: 4),
            const Text('Ogni partita dà punti stagione: trovata con pochi indizi fino a 22, Daily +10. Medaglia di bronzo al livello 5, argento al 12, oro al 20.',
                style: TextStyle(color: kSmorto, fontSize: 12)),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: MediaQuery.sizeOf(context).width / MediaQuery.textScalerOf(context).scale(1) < 280 ? 3 : 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: 42 + MediaQuery.textScalerOf(context).scale(48),
              children: [
                for (var l = 1; l <= Stagioni.livelliPass; l++)
                  GestureDetector(
                    onTap: l <= liv && !pr.stagioneRitirati.contains(l) ? () => _ritira(l) : null,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: pr.stagioneRitirati.contains(l)
                            ? const Color(0x2266E9AE)
                            : l <= liv
                                ? const Color(0x44E9C88D)
                                : const Color(0xFF15122C),
                        border: Border.all(
                            color: l <= liv && !pr.stagioneRitirati.contains(l)
                                ? kOro
                                : (l % 5 == 0 ? colore.withValues(alpha: .6) : const Color(0xFF3F3578))),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('$l', style: serif(16, spacing: 0)),
                        const SizedBox(height: 2),
                        Icon(
                            pr.stagioneRitirati.contains(l)
                                ? Icons.check
                                : l % 5 == 0
                                    ? Icons.card_giftcard
                                    : Icons.toll_outlined,
                            size: 16,
                            color: pr.stagioneRitirati.contains(l) ? const Color(0xFF7BE0A0) : kOroChiaro),
                        Text(Stagioni.descrizionePremio(l),
                            textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: kSmorto, fontSize: 10)),
                      ]),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: kOroChiaro,
                side: const BorderSide(color: Color(0xFF8A7049)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataDiario(gioco: g))),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Il diario di SUREKSI'),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Idea 32 e 31: le stagioni passate con la medaglia e la storia completa.
class SchermataArchivio extends StatelessWidget {
  final Gioco gioco;
  const SchermataArchivio({super.key, required this.gioco});

  @override
  Widget build(BuildContext context) {
    final l = gioco.progressi.archivioStagioni;
    return Scaffold(
      body: Cosmo(scena: 'trofei',
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
            TestataScena(arte: 'anfiteatro', child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
              Expanded(child: Text('Archivio delle stagioni', style: serif(22))),
            ])),
            if (l.isEmpty)
              const MessaggioScena(icona: Icons.history, child: Text('A fine stagione ritroverai qui la tua medaglia e tutti i capitoli della storia.', style: TextStyle(color: kTesto))),
            for (final x in l)
              Builder(builder: (context) {
                final n = (x['n'] as num).toInt(), s = Stagioni.storia(n), med = x['medaglia'] as String?;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                  color: const Color(0xFF1B1738),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF3F3578))),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    iconColor: kOroChiaro,
                    collapsedIconColor: kOroChiaro,
                    leading: Icon(Icons.military_tech,
                        size: 34,
                        color: switch (med) {
                          'oro' => const Color(0xFFFFD86B),
                          'argento' => const Color(0xFFD8DDE8),
                          'bronzo' => const Color(0xFFD08A4E),
                          _ => const Color(0xFF3F3578),
                        }),
                    title: Text('Stagione $n · ${s?.titolo ?? ''}', style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                    subtitle: Text('Pass livello ${x['livello']}/20${med == null ? '' : ' · medaglia d\'$med'}',
                        style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    children: [
                      for (final c in s?.capitoli ?? const <Capitolo>[]) ...[
                        Align(alignment: Alignment.centerLeft, child: Text(c.titolo, style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700))),
                        const SizedBox(height: 4),
                        Text(c.testo, style: const TextStyle(color: kTesto, height: 1.4)),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                  ),
                );
              }),
          ]),
        ),
      ),
    );
  }
}
