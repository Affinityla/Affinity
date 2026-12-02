import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/portale_affinity.dart';
import 'amici.dart';
import 'club.dart';
import 'modalita.dart' show SchermataDuello;
import 'party.dart';
import 'stanze.dart';

class SchermataPartyHub extends StatelessWidget {
  final Gioco gioco;
  const SchermataPartyHub({super.key, required this.gioco});

  double _larghezza(BuildContext context) => (MediaQuery.sizeOf(context).width - 54).clamp(128, 210).toDouble();

  @override
  Widget build(BuildContext context) {
    final w = _larghezza(context);
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'avatar', child: SafeArea(child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
          Text('Party Mode', style: serif(23, color: kOroTitolo)),
        ]),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const TestataPortale(titolo: 'Gioca insieme', sottotitolo: 'Una serata, una stanza o una sfida tra amici: scegli il tuo modo di stare in partita.', icona: Icons.groups_rounded),
          SezionePortale(titolo: 'Scegli il formato', descrizione: 'Modalità locali e online raccolte nello stesso posto.', figli: [
            CartaPortale(titolo: 'Party sul telefono', descrizione: 'Passate il dispositivo e scegliete i round', icona: Icons.celebration_rounded,
              accento: const Color(0xFFFF83C7), larghezza: w, immagine: 'assets/studio/banner/party.webp',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataParty(gioco: gioco)))),
            CartaPortale(titolo: 'Stanze online', descrizione: 'Battaglie e modalità di gruppo', icona: Icons.meeting_room_rounded,
              accento: kCiano, larghezza: w, immagine: 'assets/studio/banner/caos.webp',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataStanze(gioco: gioco)))),
            CartaPortale(titolo: 'Amici e inviti', descrizione: 'Trova persone e manda una sfida', icona: Icons.person_add_alt_1_rounded,
              accento: const Color(0xFFBCA8FF), larghezza: w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataAmici(gioco: gioco)))),
            CartaPortale(titolo: 'Duello amichevole', descrizione: 'Una partita online senza rating', icona: Icons.sports_kabaddi_rounded,
              accento: const Color(0xFFFFD978), larghezza: w, immagine: 'assets/studio/banner/finale.webp',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataDuello(gioco: gioco, amichevole: true)))),
            CartaPortale(titolo: 'Club', descrizione: 'Organizza la tua community', icona: Icons.shield_moon_rounded,
              accento: const Color(0xFF8FE5BE), larghezza: w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataClub(gioco: gioco)))),
          ]),
        ])),
      ]))),
    );
  }
}
