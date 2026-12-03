import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../servizi/qualita_vfx.dart';
import '../tema.dart';

/// Collega il tentativo nella cronologia alla sua stella nel riquadro di gioco.
class SciaRecord extends StatelessWidget {
  final GlobalKey campo, parola, stella;

  const SciaRecord({
    super.key,
    required this.campo,
    required this.parola,
    required this.stella,
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ValueListenableBuilder<QualitaVfx>(
      valueListenable: GraficaVfx.qualita,
      builder: (context, qualita, _) {
        if (qualita == QualitaVfx.eco ||
            MediaQuery.disableAnimationsOf(context) ||
            MediaQuery.accessibleNavigationOf(context)) {
          return const SizedBox.shrink();
        }
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 720),
          builder: (_, fase, __) => fase == 1
              ? const SizedBox.shrink()
              : RepaintBoundary(child: CustomPaint(
                  painter: _Scia(campo, parola, stella, fase),
                )),
        );
      },
    ),
  );
}

class _Scia extends CustomPainter {
  final GlobalKey campo, parola, stella;
  final double fase;

  _Scia(this.campo, this.parola, this.stella, this.fase);

  // Le due ancore scorrono in liste diverse, anche durante il volo.
  Offset? _centroVisibile(GlobalKey ancora, RenderBox superficie) {
    final box = ancora.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final centro = box.size.center(Offset.zero);
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport != null &&
        !viewport.paintBounds.contains(box.localToGlobal(centro, ancestor: viewport))) {
      return null;
    }
    return box.localToGlobal(centro, ancestor: superficie);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final superficie = campo.currentContext?.findRenderObject();
    if (superficie is! RenderBox) return;
    final da = _centroVisibile(parola, superficie);
    final a = _centroVisibile(stella, superficie);
    if (da == null || a == null) return;

    final lato = a.dx < size.width / 2 ? 10.0 : size.width - 10;
    final percorso = Path()..moveTo(da.dx, da.dy)
      ..cubicTo(lato, da.dy - 30, lato, a.dy + 42, a.dx, a.dy);
    final curva = percorso.computeMetrics().first;
    final volo = Curves.easeInOutCubic.transform((fase / .75).clamp(0, 1));
    final testa = curva.length * volo;
    final coda = curva.length * (volo - .13).clamp(0, 1);
    final punto = curva.getTangentForOffset(testa)?.position ?? a;
    final arrivo = ((fase - .75) / .25).clamp(0.0, 1.0);
    final luce = 1 - arrivo;
    final penna = Paint()..strokeCap = StrokeCap.round;
    canvas.drawPath(curva.extractPath(coda, testa), penna
      ..style = PaintingStyle.stroke..strokeWidth = 2
      ..color = kOro.withValues(alpha: .75 * luce));
    canvas.drawCircle(punto, 5, penna..style = PaintingStyle.fill
      ..color = kOro.withValues(alpha: .25 * luce));
    canvas.drawCircle(punto, 2.4, penna..color = kOroChiaro.withValues(alpha: luce));
    if (arrivo > 0) {
      canvas.drawCircle(a, 5 + 9 * arrivo, penna..style = PaintingStyle.stroke
        ..strokeWidth = 1.3..color = kOroChiaro.withValues(alpha: luce));
    }
  }

  @override
  bool shouldRepaint(_Scia prima) => fase != prima.fase ||
      campo != prima.campo || parola != prima.parola || stella != prima.stella;
}
