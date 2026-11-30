import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Effetto di vittoria (pacchetto Studio 4): un'esplosione di scintille del colore scelto,
/// una volta sola. Con «riduci movimento» attivo non si vede.
class EffettoVittoriaAnimato extends StatefulWidget {
  final Color colore;
  const EffettoVittoriaAnimato({super.key, required this.colore});
  @override
  State<EffettoVittoriaAnimato> createState() => _EffettoVittoriaAnimatoState();
}

class _EffettoVittoriaAnimatoState extends State<EffettoVittoriaAnimato> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  late final List<_Scintilla> _s;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _s = [
      for (var i = 0; i < 46; i++)
        _Scintilla(
          angolo: r.nextDouble() * math.pi * 2,
          velocita: .35 + r.nextDouble() * .65,
          raggio: 1.6 + r.nextDouble() * 3,
          bianca: r.nextDouble() < .3,
        ),
    ];
    _a.forward();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, __) => CustomPaint(painter: _Pittore(_s, _a.value, widget.colore), size: Size.infinite),
      ),
    );
  }
}

class _Scintilla {
  final double angolo, velocita, raggio;
  final bool bianca;
  const _Scintilla({required this.angolo, required this.velocita, required this.raggio, required this.bianca});
}

class _Pittore extends CustomPainter {
  final List<_Scintilla> s;
  final double t;
  final Color colore;
  _Pittore(this.s, this.t, this.colore);

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final centro = Offset(size.width / 2, size.height * .16);
    final portata = size.shortestSide * .75;
    final e = Curves.easeOutCubic.transform(t);
    final dissolvi = (1 - t).clamp(0, 1).toDouble();
    // alone
    canvas.drawCircle(
      centro,
      portata * .35 * e,
      Paint()
        ..shader = RadialGradient(colors: [colore.withValues(alpha: .45 * dissolvi), colore.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: centro, radius: math.max(1, portata * .35 * e))),
    );
    for (final x in s) {
      final d = portata * x.velocita * e;
      final p = centro + Offset(math.cos(x.angolo) * d, math.sin(x.angolo) * d + 40 * t * t);
      final c = (x.bianca ? Colors.white : colore).withValues(alpha: dissolvi);
      canvas.drawCircle(p, x.raggio * (1 - .4 * t), Paint()..color = c);
      canvas.drawCircle(p, x.raggio * 2.6 * (1 - .4 * t), Paint()..color = c.withValues(alpha: .18 * dissolvi));
    }
  }

  @override
  bool shouldRepaint(covariant _Pittore o) => o.t != t;
}
