import 'dart:async';
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../tema.dart';

/// Il personaggio che spunta in alto a sinistra o a destra (a caso), muove la bocca
/// mentre parla e mostra la frase come parlato, senza riquadro.
class PersonaggioCheParla extends StatefulWidget {
  final Commento commento;
  final bool destra;

  /// Versione bassa (sopra l'orbe): ritratto piccolo e testo su 2 righe al massimo.
  final bool compatto;
  const PersonaggioCheParla({super.key, required this.commento, required this.destra, this.compatto = false});
  @override
  State<PersonaggioCheParla> createState() => _PersonaggioCheParlaState();
}

class _PersonaggioCheParlaState extends State<PersonaggioCheParla> {
  bool _bocca = false;
  Timer? _t;
  int _giri = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 170), (t) {
      if (!mounted) return;
      setState(() => _bocca = !_bocca && _giri < 10);
      if (++_giri > 11) t.cancel();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.commento.chi.id;
    final c = widget.compatto;
    final img = SizedBox(
      width: c ? 50 : 84,
      height: c ? 58 : 96,
      child: Stack(fit: StackFit.expand, children: [
        Image.asset(kImgPersonaggio(id, 'base'), fit: BoxFit.contain, gaplessPlayback: true),
        if (_bocca) Image.asset(kImgPersonaggio(id, 'parla'), fit: BoxFit.contain, gaplessPlayback: true),
      ]),
    );
    final testo = Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: widget.destra ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(widget.commento.chi.nome,
              style: const TextStyle(fontSize: 11, letterSpacing: 2, color: kOro, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('«${widget.commento.frase}»',
              textAlign: widget.destra ? TextAlign.right : TextAlign.left,
              maxLines: c ? 2 : null,
              overflow: c ? TextOverflow.ellipsis : null,
              style: TextStyle(
                fontSize: c ? 13.5 : 15,
                fontStyle: FontStyle.italic,
                height: 1.3,
                shadows: const [Shadow(color: Colors.black, blurRadius: 8)],
              )),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: widget.destra ? [testo, const SizedBox(width: 6), img] : [img, const SizedBox(width: 6), testo],
    );
  }
}
