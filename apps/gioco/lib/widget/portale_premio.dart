import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/qualita_vfx.dart';

/// Rivelazione diversa per rarità, confinata dietro alla ricompensa.
class PortalePremio extends StatelessWidget {
  final String rarita;
  final Color colore;
  const PortalePremio({super.key, required this.rarita, required this.colore});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<QualitaVfx>(
    valueListenable: GraficaVfx.qualita,
    builder: (context, q, _) => q == QualitaVfx.eco || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? const SizedBox.shrink()
      : IgnorePointer(child: RepaintBoundary(child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 2600),
        builder: (_, t, __) => CustomPaint(size: Size.infinite, painter: _Portale(t, rarita, colore, GraficaVfx.particelle(q))),
      ))),
  );
}
class _Portale extends CustomPainter {
  final double t;
  final String rarita;
  final Color col;
  final int n;
  _Portale(this.t, this.rarita, this.col, this.n);
  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1 || size.isEmpty) return;
    final c = size.center(Offset.zero).translate(0, -30);
    final radius = size.shortestSide * .42;
    final f = math.sin(t * math.pi).clamp(0, 1).toDouble();
    final paint = Paint()..color = col.withValues(alpha: .65 * f)..strokeWidth = 1.4..style = PaintingStyle.stroke;
    final tipo = switch (rarita) {'Epica' => 0, 'Leggendaria' => 1, 'Mitica' => 2, 'Infinity' => 3, _ => 0};
    for (var k = 0; k < tipo + 2; k++) {
      final rr = radius * (.53 + k * .12 + .09 * t);
      if (tipo == 0) {
        final path = Path();
        for (var j = 0; j < 6; j++) {
          final p = c + Offset.fromDirection(j * math.pi / 3 + t * (k.isEven ? 1 : -1), rr);
          if (j == 0) { path.moveTo(p.dx, p.dy); } else { path.lineTo(p.dx, p.dy); }
        }
        canvas.drawPath(path..close(), paint);
      } else {
        canvas.drawArc(Rect.fromCircle(center: c, radius: rr), t * math.pi * (k.isEven ? 3 : -3) + k, math.pi * 1.5, false, paint);
      }
    }
    final r = math.Random(92 + tipo);
    paint.style = PaintingStyle.fill;
    for (var i = 0; i < n; i++) {
      final a = r.nextDouble() * math.pi * 2 + t * (tipo == 2 ? 5 : 1.4);
      final d = radius * (.4 + r.nextDouble() * .75) * (tipo == 2 ? 1.5 - t : .6 + t * .6);
      final p = c + Offset.fromDirection(a, d);
      paint.color = (tipo == 3 ? HSVColor.fromAHSV(1, (i * 43.0 + t * 170) % 360, .48, 1).toColor() : col).withValues(alpha: .8 * f);
      if (tipo == 0) {
        final path = Path()..moveTo(p.dx, p.dy - 3)..lineTo(p.dx + 2, p.dy)..lineTo(p.dx, p.dy + 3)..lineTo(p.dx - 2, p.dy)..close();
        canvas.drawPath(path, paint);
      } else {
        canvas.drawCircle(p, 1 + r.nextDouble() * 1.8, paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _Portale o) => o.t != t || o.rarita != rarita || o.col != col || o.n != n;
}
