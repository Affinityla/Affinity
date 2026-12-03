import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'allenamento.dart';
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
  late final enigma = widget.gioco.prossimoSolo ?? primoEnigma;
  bool uscita = false;
  Future<void> chiudi() async {
    if (uscita) return;
    uscita = true;
    final g = widget.gioco;
    await g.prefs.setBool('affinity-intro', true);
    if (SchermataTutorial.daMostrare(g)) {
      await SchermataTutorial.fatto(g);
      await g.progressi.guadagna('tutorial', 20);
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => widget.dopo));
  }

  @override
  Widget build(BuildContext context) => Allenamento(
      gioco: widget.gioco,
      enigma: enigma,
      titolo: 'La prima parola',
      risolta: widget.gioco.risoltoInSolo,
      esci: chiudi,
      azioni: (_) => PulsanteOro('Continua', onTap: chiudi));
}
