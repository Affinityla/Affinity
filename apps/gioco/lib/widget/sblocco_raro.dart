import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/premi.dart';
import '../tema.dart';
import 'effetto_vittoria.dart';
import 'portale_premio.dart';
import '../servizi/qualita_vfx.dart';

/// Pacchetto Studio 6: lo sblocco di un premio Epico o più raro si vede a schermo intero,
/// con raggi che girano, scintille del colore della rarità e il premio che entra in scena.
/// Si chiude toccando o da solo dopo qualche secondo.
Future<void> mostraSbloccoRaro(BuildContext context, PremioStudio x) async {
  final fermo = (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || GraficaVfx.qualita.value == QualitaVfx.eco;
  var aperto = true;
  final chiusura = Future<void>.delayed(const Duration(milliseconds: 4200), () {
    if (aperto && context.mounted) Navigator.of(context, rootNavigator: true).maybePop();
  });
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Chiudi',
    barrierColor: const Color(0xE6050611),
    transitionDuration: Duration(milliseconds: fermo ? 0 : 380),
    pageBuilder: (c, _, __) => _Sblocco(x: x, fermo: fermo),
    transitionBuilder: (_, a, __, figlio) => FadeTransition(opacity: a, child: figlio),
  );
  aperto = false;
  await chiusura;
}

String _intestazione(String r) => switch (r) {
      'Epica' => 'SBLOCCO EPICO',
      'Leggendaria' => 'SBLOCCO LEGGENDARIO',
      'Mitica' => 'SBLOCCO MITICO',
      'Infinity' => 'SBLOCCO INFINITY',
      _ => 'NUOVO PREMIO',
    };

class _Sblocco extends StatefulWidget {
  final PremioStudio x;
  final bool fermo;
  const _Sblocco({required this.x, required this.fermo});
  @override
  State<_Sblocco> createState() => _SbloccoState();
}

class _SbloccoState extends State<_Sblocco> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void initState() {
    super.initState();
    if (!widget.fermo) _a.repeat();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.x, col = x.colore;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).maybePop(),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(alignment: Alignment.center, children: [
          AnimatedBuilder(
            animation: _a,
            builder: (_, __) => CustomPaint(size: Size.infinite, painter: _Raggi(col, _a.value)),
          ),
          if (!widget.fermo) Positioned.fill(child: EffettoVittoriaAnimato(colore: col)),
          if (!widget.fermo) Positioned.fill(child: PortalePremio(rarita: x.rarita, colore: col)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_intestazione(x.rarita), style: TextStyle(color: col, letterSpacing: 4, fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: widget.fermo ? 1 : .2, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (_, s, figlio) => Transform.scale(scale: s, child: figlio),
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: col.withValues(alpha: .55), blurRadius: 60, spreadRadius: 6)]),
                child: x.categoria == 'avatar'
                    ? ClipOval(child: Image.asset(x.immagine, width: 190, height: 190, fit: BoxFit.cover))
                    : Image.asset(x.immagine, width: 220, height: 220),
              ),
            ),
            const SizedBox(height: 18),
            Text(x.nome, textAlign: TextAlign.center, style: serif(28)),
            const SizedBox(height: 6),
            Text(x.come, textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, fontSize: 14)),
            const SizedBox(height: 26),
            const Text('Tocca per continuare', style: TextStyle(color: kSmorto, fontSize: 12.5)),
          ]),
        ]),
      ),
    );
  }
}

/// Raggi di luce che girano lentamente dietro al premio.
class _Raggi extends CustomPainter {
  final Color col;
  final double t;
  _Raggi(this.col, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero).translate(0, -30);
    final r = size.longestSide * .7;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * math.pi * 2 / 3);
    final paint = Paint()
      ..shader = RadialGradient(colors: [col.withValues(alpha: .38), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = i * math.pi * 2 / n;
      final p = Path()
        ..moveTo(0, 0)
        ..lineTo(math.cos(a - .09) * r, math.sin(a - .09) * r)
        ..lineTo(math.cos(a + .09) * r, math.sin(a + .09) * r)
        ..close();
      canvas.drawPath(p, paint);
    }
    canvas.restore();
    canvas.drawCircle(c, 150, Paint()..shader = RadialGradient(colors: [col.withValues(alpha: .35), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: 150)));
  }

  @override
  bool shouldRepaint(covariant _Raggi o) => o.t != t;
}
