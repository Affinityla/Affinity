import 'espansioni.dart' show SchermataStorie;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/scena_destinazione.dart';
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


  @override
  Widget build(BuildContext context) {
    final iniziale = g.prossimoSolo != null;
    final completata = g.progressi.dailyFatta(g.oggiDaily);
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'atlante', child: SafeArea(child: Column(children: [
        TestataScena(arte: 'atlante', child: Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
          Expanded(child: Text('Altre modalità', style: serif(23, color: kOroTitolo))),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [
          CartaDestinazione(titolo: 'Daily', principale: true,
            descrizione: iniziale ? Gioco.avvisoPercorsoSolo : completata ? 'La parola di oggi è completata. Un nuovo enigma ti aspetta domani.' : 'Una parola al giorno, lo stesso enigma per tutta la community.',
            arte: kImgArte('orizzonte'), icona: Icons.wb_twilight_rounded,
            azione: iniziale ? 'Dopo il Solo' : completata ? 'Completata' : 'Gioca il Daily',
            onTap: iniziale || completata ? null : _daily),
          const SizedBox(height: 16),
          CartaDestinazione(titolo: 'Storie', descrizione: 'Detective, Avventura e la tua biblioteca di espansioni.',
            arte: kImgArte('atlante'), icona: Icons.auto_stories_rounded, azione: 'Apri Storie',
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataStorie(gioco: g)))),
          const SizedBox(height: 16),
          CartaDestinazione(titolo: 'Minigiochi', descrizione: iniziale ? Gioco.avvisoPercorsoSolo : 'Catena, Intruso, Ponte, Ordina e Svela. Scegli la tua prossima sfida.',
            arte: kImgArte('neurale'), icona: Icons.sports_esports_rounded,
            accento: kCiano, azione: iniziale ? 'Dopo il Solo' : 'Scegli un minigioco',
            onTap: iniziale ? null : () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => SchermataMinigiochi(gioco: g)))),
        ])),
      ]))),
    );
  }
}
