import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/portale_affinity.dart';
import '../servizi/stagioni.dart';
import 'lega.dart';
import 'online.dart' show SchermataClassifica, SchermataTorneo;
import 'stagione.dart';

class SchermataCompetizioni extends StatelessWidget {
  final Gioco gioco;
  const SchermataCompetizioni({super.key, required this.gioco});

  double _larghezza(BuildContext context) => (MediaQuery.sizeOf(context).width - 54).clamp(128, 210).toDouble();

  @override
  Widget build(BuildContext context) {
    final w = _larghezza(context);
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'arena', child: SafeArea(child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
          Text('Competizioni', style: serif(23, color: kOroTitolo)),
        ]),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const TestataPortale(titolo: 'La tua prossima sfida', sottotitolo: 'Tornei, leghe e classifiche: tutto quello che misura i tuoi progressi.', icona: Icons.emoji_events_rounded),
          SezionePortale(titolo: 'Arena', descrizione: 'Entra in gara, segui i risultati e sali di livello.', figli: [
            CartaPortale(titolo: 'Tornei', descrizione: 'Torneo del weekend e arena online', icona: Icons.emoji_events_rounded,
              accento: const Color(0xFFFFD978), larghezza: w, immagine: 'assets/grafica/coppe/coppa_torneo.webp',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataTorneo(gioco: gioco)))),
            CartaPortale(titolo: 'Lega', descrizione: 'La competizione della settimana', icona: Icons.military_tech_rounded,
              accento: const Color(0xFF9FEAFF), larghezza: w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataLega(gioco: gioco)))),
            CartaPortale(titolo: 'Classifiche', descrizione: 'Confronta rating e risultati', icona: Icons.leaderboard_rounded,
              accento: const Color(0xFFC9AEFF), larghezza: w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataClassifica(gioco: gioco)))),
            CartaPortale(titolo: 'Stagione ${Stagioni.numero()}', descrizione: 'Ricompense e progressi stagionali', icona: Icons.auto_stories_rounded,
              accento: const Color(0xFFFFA86A), larghezza: w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataStagione(gioco: gioco)))),
          ]),
        ])),
      ]))),
    );
  }
}
