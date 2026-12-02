import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/premi.dart' show Cosmetico;

/// Effetto di vittoria (pacchetto Studio 4): un'esplosione di scintille del colore scelto,
/// una volta sola. Con «riduci movimento» attivo non si vede.
class EffettoVittoriaAnimato extends StatefulWidget {
  final Color colore;

  /// Motivo (0 scintille, 1 anelli, 2 stelle, 3 spirale, 4 pioggia) e velocità (Studio 6).
  final int motivo;
  final double velocita;

  /// Altezza del centro dell'esplosione (0 in alto, 1 in basso).
  final double centroY;
  const EffettoVittoriaAnimato({super.key, required this.colore, this.motivo = 0, this.velocita = 1, this.centroY = .16});
  EffettoVittoriaAnimato.di(Cosmetico c, {super.key, this.centroY = .16})
      : colore = c.colore,
        motivo = c.motivo,
        velocita = c.velocita;
  @override
  State<EffettoVittoriaAnimato> createState() => _EffettoVittoriaAnimatoState();
}

class _EffettoVittoriaAnimatoState extends State<EffettoVittoriaAnimato> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: Duration(milliseconds: (1900 / widget.velocita.clamp(.5, 2)).round()));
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
        builder: (_, __) => CustomPaint(painter: _Pittore(_s, _a.value, widget.colore, widget.motivo, widget.centroY), size: Size.infinite),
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
  final int motivo;
  final double centroY;
  _Pittore(this.s, this.t, this.colore, this.motivo, this.centroY);

  void _stella(Canvas canvas, Offset c, double r, Paint p) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 - math.pi / 2, rr = i.isEven ? r * 2.2 : r * .6;
      final q = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      if (i == 0) {
        path.moveTo(q.dx, q.dy);
      } else {
        path.lineTo(q.dx, q.dy);
      }
    }
    canvas.drawPath(path..close(), p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final centro = Offset(size.width / 2, size.height * centroY);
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
    if (motivo == 1) {
      // anelli che si allargano
      for (var k = 0; k < 3; k++) {
        final tt = ((t - k * .12) / (1 - k * .12)).clamp(0, 1).toDouble();
        if (tt <= 0) continue;
        canvas.drawCircle(
          centro,
          portata * .7 * Curves.easeOut.transform(tt),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * (1 - tt) + .5
            ..color = (k == 1 ? Colors.white : colore).withValues(alpha: (1 - tt) * .9),
        );
      }
    }
    for (var i = 0; i < s.length; i++) {
      final x = s[i];
      Offset p;
      switch (motivo) {
        case 3: // spirale
          final a = x.angolo + e * 4;
          final d = portata * x.velocita * e * .85;
          p = centro + Offset(math.cos(a) * d, math.sin(a) * d);
        case 4: // pioggia dall'alto
          final xx = (i / s.length) * size.width + math.sin(x.angolo * 3) * 20;
          p = Offset(xx, -20 + (size.height * .55) * e * (.6 + x.velocita * .6));
        default:
          final d = portata * x.velocita * e;
          p = centro + Offset(math.cos(x.angolo) * d, math.sin(x.angolo) * d + 40 * t * t);
      }
      final c = (x.bianca ? Colors.white : colore).withValues(alpha: dissolvi);
      final r = x.raggio * (1 - .4 * t);
      if (motivo == 2) {
        _stella(canvas, p, r, Paint()..color = c);
      } else {
        canvas.drawCircle(p, r, Paint()..color = c);
      }
      canvas.drawCircle(p, r * 2.6, Paint()..color = c.withValues(alpha: .18 * dissolvi));
    }
  }

  @override
  bool shouldRepaint(covariant _Pittore o) => o.t != t;
}
