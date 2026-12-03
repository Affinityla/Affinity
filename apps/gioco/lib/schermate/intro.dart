import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'allenamento.dart';
import 'modalita.dart';
import 'partita.dart';
import 'tutorial.dart';

class SchermataIntro extends StatefulWidget {
  final Gioco gioco;
  final Widget dopo;
  const SchermataIntro({super.key, required this.gioco, required this.dopo});
  static bool daMostrare(Gioco g) => g.prefs.getBool('affinity-intro') != true;
  @override
  State<SchermataIntro> createState() => _SchermataIntroState();
}

class _SchermataIntroState extends State<SchermataIntro> {
  bool uscita = false;
  Future<void> chiudi([String? scelta]) async {
    if (uscita) return;
    uscita = true;
    final g = widget.gioco;
    await g.prefs.setBool('affinity-intro', true);
    if (SchermataTutorial.daMostrare(g)) {
      await SchermataTutorial.fatto(g);
      await g.progressi.guadagna('tutorial', 20);
    }
    if (scelta == 'duello' && !g.account.registrato)
      await g.prefs.setBool('affinity-prima-sfida', true);
    if (!mounted) return;
    final nav = Navigator.of(context);
    nav.pushReplacement(MaterialPageRoute<void>(builder: (_) => widget.dopo));
    if (scelta == 'solo') {
      nav.push(MaterialPageRoute(
          builder: (_) => SchermataPartita(
              gioco: g, enigma: g.enigmaPerTe(), modo: Modo.classic, classica: true)));
    } else if (scelta == 'duello' && g.account.registrato) {
      nav.push(MaterialPageRoute(
          builder: (_) => SchermataDuello(
              gioco: g, classificata: false, cercaSubito: true)));
    }
  }

  @override
  Widget build(BuildContext context) => Allenamento(
      gioco: widget.gioco,
      enigma: primoEnigma,
      titolo: 'La prima parola',
      esci: chiudi,
      azioni: (_) => Column(mainAxisSize: MainAxisSize.min, children: [
            PulsanteOro('Ancora un enigma', onTap: () => chiudi('solo')),
            TextButton(
                onPressed: () => chiudi('duello'),
                child: const Text('Sfida qualcuno')),
          ]));
}
