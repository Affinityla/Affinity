import 'online.dart' show SchermataTorneo;
import '../widget/scena_destinazione.dart';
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
        _SceltaParty(titolo: 'Un telefono sul tavolo', dettaglio: 'Scegli giocatori e round',
          scena: 'lanterne', icona: Icons.groups_rounded, tinta: const Color(0xFFFF9ACD),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataParty(gioco: gioco)))),
        const SizedBox(height: 12),
        _SceltaParty(titolo: 'Ognuno dal suo telefono', dettaglio: 'Crea stanza o entra con codice',
          scena: 'osservatorio', icona: Icons.public_rounded, tinta: kCiano,
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataStanze(gioco: gioco)))),
        const SizedBox(height: 16),
        CartaDestinazione(titolo: 'Sfida tra amici', descrizione: 'Un enigma in diretta, uno contro uno.',
          arte: 'assets/studio/banner/finale.webp', icona: Icons.sports_kabaddi_rounded,
          azione: 'Crea la sfida',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataDuello(gioco: gioco, amichevole: true)))),
        const SizedBox(height: 12),
        CartaDestinazione(titolo: 'Torneo tra amici', descrizione: 'Un torneo privato con codice, a punteggio o a eliminazione. Ingresso gratuito, senza montepremi.',
          arte: kImgArte('anfiteatro'), icona: Icons.emoji_events_outlined,
          azione: 'Apri i tornei Party',
          onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => SchermataTorneo(gioco: gioco, soloParty: true)))),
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

class _SceltaParty extends StatelessWidget {
  final String titolo, dettaglio, scena;
  final IconData icona;
  final Color tinta;
  final VoidCallback onTap;
  const _SceltaParty({required this.titolo, required this.dettaglio, required this.scena,
    required this.icona, required this.tinta, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    clipBehavior: Clip.antiAlias, borderRadius: BorderRadius.circular(20), child: Ink(
      decoration: BoxDecoration(border: Border.all(color: tinta.withValues(alpha: .7)),
        borderRadius: BorderRadius.circular(20),
        image: DecorationImage(image: AssetImage(kImgArte(scena)), fit: BoxFit.cover)),
      child: InkWell(onTap: onTap, child: Container(
        constraints: const BoxConstraints(minHeight: 128),
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.bottomLeft, end: Alignment.topRight,
          colors: [Color(0xFF171629), Color(0xDA211D36), Color(0x4425243B)])),
        child: Row(children: [
          Icon(icona, color: tinta, size: 31), const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titolo, style: serif(23, color: kOroChiaro)),
            const SizedBox(height: 4), Text(dettaglio, style: const TextStyle(color: kTesto)),
          ])), Icon(Icons.chevron_right, color: tinta),
        ])))));
}
