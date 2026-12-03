import '../widget/scena_destinazione.dart';
import '../widget/sigillo_stellare.dart';
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'amici.dart';
import 'club.dart';
import 'modalita.dart' show SchermataDuello;
import 'party.dart';
import 'stanze.dart';

class SchermataPartyHub extends StatelessWidget {
  final Gioco gioco;
  const SchermataPartyHub({super.key, required this.gioco});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: kInchiostro,
    body: Cosmo(scena: 'lanterne', lettura: true, child: SafeArea(child: Column(children: [
      TestataScena(arte: 'lanterne', child: Row(children: [
        IconButton(onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded)),
        Expanded(child: Text('Party Mode', style: serif(23))),
      ])),
      Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [
        CartaDestinazione(titolo: 'La vostra serata', principale: true,
          sigillo: const SigilloStellare(Emblema.festa, Color(0xFFFF9ACD), 42),
          descrizione: 'Un telefono, fino a 6 giocatori. Scegliete i round e passatevi il dispositivo.',
          arte: kImgArte('lanterne'), icona: Icons.celebration_rounded,
          accento: const Color(0xFFFF9ACD), azione: 'Prepara il Party',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataParty(gioco: gioco)))),
        const SizedBox(height: 14),
        CartaDestinazione(titolo: 'Stanze online', descrizione: 'Ognuno dal proprio dispositivo. Entrate nella stessa stanza e giocate insieme.',
          arte: 'assets/studio/banner/caos.webp', icona: Icons.meeting_room_rounded,
          accento: kCiano, azione: 'Trova una stanza',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataStanze(gioco: gioco)))),
        const SizedBox(height: 14),
        CartaDestinazione(titolo: 'Sfida tra amici', descrizione: 'Un enigma in diretta, uno contro uno.',
          arte: 'assets/studio/banner/finale.webp', icona: Icons.sports_kabaddi_rounded,
          azione: 'Crea la sfida',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataDuello(gioco: gioco, amichevole: true)))),
        const SizedBox(height: 18),
        Wrap(spacing: 10, runSpacing: 10, children: [
          OutlinedButton.icon(icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Amici e inviti'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => SchermataAmici(gioco: gioco)))),
          OutlinedButton.icon(icon: const Icon(Icons.shield_moon_rounded),
            label: const Text('Il tuo club'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => SchermataClub(gioco: gioco)))),
        ]),
      ])),
    ]))),
  );
}
