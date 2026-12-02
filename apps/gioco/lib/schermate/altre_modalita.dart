import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/portale_affinity.dart';
import 'minigiochi.dart';
import 'partita.dart';

/// Accesso pulito alle attività brevi: Daily e minigiochi.
class SchermataAltreModalita extends StatefulWidget {
  final Gioco gioco;
  const SchermataAltreModalita({super.key, required this.gioco});
  @override
  State<SchermataAltreModalita> createState() => _SchermataAltreModalitaState();
}

class _SchermataAltreModalitaState extends State<SchermataAltreModalita> {
  Gioco get g => widget.gioco;

  Future<void> _daily() async {
    final enigma = await g.dailyDiOggi();
    if (!mounted) return;
    if (enigma == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Daily non disponibile in questo momento. Riprova tra poco.')));
      return;
    }
    if (g.progressi.dailyFatta(g.oggiDaily)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La Daily di oggi è già completata.')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: enigma, modo: Modo.daily, titolo: 'DAILY'),
    ));
    if (mounted) setState(() {});
  }

  double _larghezza(BuildContext context) => (MediaQuery.sizeOf(context).width - 54).clamp(128, 210).toDouble();

  @override
  Widget build(BuildContext context) {
    final completata = g.progressi.dailyFatta(g.oggiDaily);
    final larghezza = _larghezza(context);
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'carte', child: SafeArea(child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
          Expanded(child: Text('Altre modalità', style: serif(23, color: kOroTitolo))),
        ]),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          const TestataPortale(
            titolo: 'Una sfida diversa ogni giorno',
            sottotitolo: 'Entra nella Daily oppure scegli un minigioco. Tutte le attività brevi sono raccolte qui.',
            icona: Icons.auto_awesome_motion_rounded,
          ),
          SezionePortale(titolo: 'Attività', descrizione: 'Due accessi chiari, pronti in qualsiasi momento.', figli: [
            CartaPortale(
              titolo: 'Daily',
              descrizione: completata ? 'Completata · torna domani' : 'La parola del giorno per tutta la community',
              icona: Icons.wb_twilight_rounded,
              accento: const Color(0xFFFFD978),
              larghezza: larghezza,
              immagine: 'assets/grafica/arte/avventura.webp',
              onTap: completata ? () {} : _daily,
            ),
            CartaPortale(
              titolo: 'Minigiochi',
              descrizione: 'Catena, Intruso, Ponte, Ordina e Svela',
              icona: Icons.sports_esports_rounded,
              accento: kCiano,
              larghezza: larghezza,
              immagine: 'assets/studio/banner/caos.webp',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SchermataMinigiochi(gioco: g),
              )),
            ),
          ]),
        ])),
      ]))),
    );
  }
}
