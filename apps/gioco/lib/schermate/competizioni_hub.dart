import '../widget/scena_destinazione.dart';
import '../widget/sigillo_stellare.dart';
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../servizi/stagioni.dart';
import 'lega.dart';
import 'online.dart' show SchermataClassifica, SchermataTorneo;
import 'stagione.dart';

class SchermataCompetizioni extends StatelessWidget {
  final Gioco gioco;
  const SchermataCompetizioni({super.key, required this.gioco});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: kInchiostro,
    body: Cosmo(scena: 'anfiteatro', lettura: true, child: SafeArea(child: Column(children: [
      TestataScena(arte: 'anfiteatro', child: Row(children: [
        IconButton(onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded)),
        Expanded(child: Text('Competizioni', style: serif(23))),
      ])),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [
        CartaDestinazione(titolo: 'L’arena dei tornei', principale: true,
          sigillo: const SigilloStellare(Emblema.arena, kOroChiaro, 42),
          descrizione: 'Scegli una competizione, controlla le quote e scopri i premi prima di iscriverti.',
          arte: kImgArte('arena'), icona: Icons.emoji_events_rounded,
          azione: 'Esplora i tornei',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataTorneo(gioco: gioco)))),
        const SizedBox(height: 14),
        CartaDestinazione(titolo: 'Lega settimanale', descrizione: 'Ogni enigma contribuisce alla tua corsa verso il podio.',
          arte: kImgArte('trofei'), icona: Icons.military_tech_rounded,
          accento: kCiano, azione: 'La tua lega',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataLega(gioco: gioco)))),
        const SizedBox(height: 14),
        CartaDestinazione(titolo: 'Stagione ${Stagioni.numero()}', descrizione: 'Segui i tuoi progressi e ritira le ricompense sbloccate.',
          arte: kImgArte('avventura'), icona: Icons.auto_stories_rounded,
          accento: const Color(0xFFFFAD87), azione: 'Percorso stagionale',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataStagione(gioco: gioco)))),
        const SizedBox(height: 14),
        CartaDestinazione(titolo: 'Classifiche', descrizione: 'Rating dei duelli e risultati della community.',
          arte: kImgArte('anfiteatro'), icona: Icons.leaderboard_rounded,
          accento: kViola, azione: 'Guarda le posizioni',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataClassifica(gioco: gioco)))),
      ])),
    ]))),
  );
}
