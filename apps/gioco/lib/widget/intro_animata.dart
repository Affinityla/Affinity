import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../tema.dart';

/// Introduzione animata: punti sparsi che si collegano e formano la «A»,
/// poi compare AFFINITY e «100% Affinity».
class IntroAnimata extends StatefulWidget {
  const IntroAnimata({super.key});
  @override
  State<IntroAnimata> createState() => _IntroAnimataState();
}

class _IntroAnimataState extends State<IntroAnimata> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final testo = Curves.easeOut.transform(((t - .55) / .3).clamp(0, 1).toDouble());
          final cento = Curves.easeOut.transform(((t - .78) / .22).clamp(0, 1).toDouble());
          return Column(mainAxisSize: MainAxisSize.min, children: [
            // i punti formano la «A», poi la «A» del logo nuovo la sostituisce in dissolvenza
            SizedBox(
              width: 170,
              height: 170,
              child: Stack(fit: StackFit.expand, children: [
                Opacity(opacity: 1 - testo, child: CustomPaint(painter: _NodiA(t))),
                Opacity(opacity: testo, child: Transform.scale(scale: 1.25, child: Image.asset('assets/grafica/sigillo_affinity.png'))),
              ]),
            ),
            const SizedBox(height: 18),
            Opacity(
              opacity: testo,
              child: Transform.translate(
                offset: Offset(0, 12 * (1 - testo)),
                child: Text('AFFINITY', style: TextStyle(fontSize: 40, letterSpacing: 4 + 6 * testo, color: kOro, fontFamily: 'Georgia', fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            Opacity(
              opacity: cento,
              child: Text('${(100 * cento).round()}% Affinity', style: const TextStyle(color: kCiano, fontSize: 16, letterSpacing: 2)),
            ),
          ]);
        },
      );
}

class _NodiA extends CustomPainter {
  final double t;
  _NodiA(this.t);

  // vertici della «A» (coordinate 0..1) e collegamenti
  static const _a = [
    Offset(.5, .06), Offset(.33, .5), Offset(.67, .5), Offset(.14, .94), Offset(.86, .94), Offset(.41, .27), Offset(.59, .27),
  ];
  static const _lati = [(0, 5), (5, 1), (1, 3), (0, 6), (6, 2), (2, 4), (1, 2)];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final arrivo = Curves.easeInOutCubic.transform((t / .5).clamp(0, 1).toDouble());
    final linee = Curves.easeOut.transform(((t - .35) / .3).clamp(0, 1).toDouble());
    final p = <Offset>[];
    for (final v in _a) {
      final da = Offset(rnd.nextDouble() * 1.4 - .2, rnd.nextDouble() * 1.4 - .2);
      final x = Offset.lerp(da, v, arrivo)!;
      p.add(Offset(x.dx * size.width, x.dy * size.height));
    }
    final penna = Paint()
      ..color = kOro.withValues(alpha: .85 * linee)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final (i, j) in _lati) {
      canvas.drawLine(p[i], Offset.lerp(p[i], p[j], linee)!, penna);
    }
    // polvere di stelle che svanisce mentre la A si forma
    final polvere = Paint()..color = kCiano.withValues(alpha: .5 * (1 - arrivo));
    for (var k = 0; k < 18; k++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height), 1.4, polvere);
    }
    final alone = Paint()
      ..color = kCiano.withValues(alpha: .35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final nodo = Paint()..color = const Color(0xFFFFF4D6);
    for (final x in p) {
      canvas.drawCircle(x, 9, alone);
      canvas.drawCircle(x, 4.2, nodo);
    }
  }

  @override
  bool shouldRepaint(_NodiA old) => old.t != t;
}
