import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../tema.dart';

/// Una mappa deterministica per ciascun album. Un nodo corrisponde a un enigma o a un giorno.
class FiguraAtlante extends StatelessWidget {
  final String identita;
  final List<bool> accese;
  final double altezza;
  const FiguraAtlante(
      {super.key,
      required this.identita,
      required this.accese,
      this.altezza = 110});
  static int seme(String s) =>
      s.codeUnits.fold(7, (n, c) => (n * 31 + c) & 0x7fffffff);
  @override
  Widget build(BuildContext context) => Semantics(
      label:
          '${accese.where((v) => v).length} stelle accese su ${accese.length}',
      child: SizedBox(
          width: double.infinity,
          height: altezza,
          child: CustomPaint(painter: _Figura(seme(identita), accese))));
}

class _Figura extends CustomPainter {
  final int seme;
  final List<bool> accese;
  const _Figura(this.seme, this.accese);
  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(seme), n = accese.length;
    final colonne = math.max(1, (math.sqrt(n * 2)).ceil()),
        righe = math.max(1, (n / colonne).ceil());
    Offset? prima;
    for (var i = 0; i < n; i++) {
      final r = i ~/ colonne,
          c = r.isEven ? i % colonne : colonne - 1 - i % colonne;
      final p = Offset(
          (c + .25 + random.nextDouble() * .5) * size.width / colonne,
          (r + .23 + random.nextDouble() * .54) * size.height / righe);
      final colore = accese[i] ? kOroChiaro : kSmorto;
      if (prima != null)
        canvas.drawLine(
            prima,
            p,
            Paint()
              ..color = colore.withValues(alpha: .65)
              ..strokeWidth = 1.5);
      if (accese[i])
        canvas.drawCircle(
            p,
            7,
            Paint()
              ..color = kOro.withValues(alpha: .75)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      final stella = Path()
        ..moveTo(p.dx, p.dy - 6)
        ..lineTo(p.dx + 2, p.dy - 1.6)
        ..lineTo(p.dx + 5, p.dy)
        ..lineTo(p.dx + 2, p.dy + 1.6)
        ..lineTo(p.dx, p.dy + 6)
        ..lineTo(p.dx - 2, p.dy + 1.6)
        ..lineTo(p.dx - 5, p.dy)
        ..lineTo(p.dx - 2, p.dy - 1.6)
        ..close();
      canvas.drawPath(
          stella,
          Paint()
            ..color = colore
            ..style = accese[i] ? PaintingStyle.fill : PaintingStyle.stroke);
      prima = p;
    }
  }

  @override
  bool shouldRepaint(_Figura old) => old.seme != seme || old.accese != accese;
}
