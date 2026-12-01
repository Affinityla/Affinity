import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Lo stemma componibile dei club: forma (6), simbolo (16) e due colori (12).
const coloriStemma = [
  Color(0xFFE9C88D), Color(0xFF8B5CF6), Color(0xFF71E1F4), Color(0xFFE0245E), Color(0xFF4ADE80), Color(0xFF3763D4),
  Color(0xFFFFAC54), Color(0xFFF47FA5), Color(0xFF1B1738), Color(0xFFEAEDFF), Color(0xFF0F766E), Color(0xFF9F1239),
];
const simboliStemma = [
  Icons.auto_awesome, Icons.star, Icons.local_fire_department, Icons.bolt, Icons.shield_moon, Icons.diamond, Icons.psychology, Icons.emoji_nature,
  // dal livello 5 del club
  Icons.rocket_launch, Icons.pets, Icons.castle, Icons.anchor, Icons.spa, Icons.music_note, Icons.public, Icons.workspace_premium,
];
const nomiForme = ['Scudo', 'Cerchio', 'Esagono', 'Stella', 'Diamante', 'Stendardo'];

class Stemma extends StatefulWidget {
  final Map? dati;
  final double dimensione;
  final bool animato;
  const Stemma({super.key, required this.dati, this.dimensione = 48, this.animato = false});
  @override
  State<Stemma> createState() => _StemmaState();
}

class _StemmaState extends State<Stemma> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final fermo = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.animato && !fermo && !_a.isAnimating) _a.repeat();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dati ?? const {};
    int v(String k) => (d[k] as num? ?? 0).toInt();
    final f = v('f').clamp(0, 5), s = v('s').clamp(0, simboliStemma.length - 1);
    final c1 = coloriStemma[v('c1') % 12], c2 = coloriStemma[(d['c2'] == null ? 5 : v('c2')) % 12];
    final dim = widget.dimensione;
    Widget corpo(double t) => SizedBox(
          width: dim,
          height: dim,
          child: CustomPaint(
            painter: _PittoreStemma(f, c1, c2, widget.animato ? t : -1),
            child: Center(child: Icon(simboliStemma[s], color: c2, size: dim * .42)),
          ),
        );
    if (!widget.animato) return corpo(0);
    return AnimatedBuilder(animation: _a, builder: (_, __) => corpo(_a.value));
  }
}

Path formaStemma(int f, Size z) {
  final w = z.width, h = z.height, c = Offset(w / 2, h / 2), r = w / 2 * .92;
  Path poligono(int n, double ruota, [double interno = 1]) {
    final p = Path();
    final passi = interno < 1 ? n * 2 : n;
    for (var i = 0; i < passi; i++) {
      final a = ruota + i * 2 * math.pi / passi, rr = interno < 1 && i.isOdd ? r * interno : r;
      final q = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    return p..close();
  }

  switch (f) {
    case 1:
      return Path()..addOval(Rect.fromCircle(center: c, radius: r));
    case 2:
      return poligono(6, -math.pi / 2);
    case 3:
      return poligono(5, -math.pi / 2, .62);
    case 4:
      return poligono(4, -math.pi / 2);
    case 5:
      return Path()
        ..moveTo(w * .1, h * .04)
        ..lineTo(w * .9, h * .04)
        ..lineTo(w * .9, h * .96)
        ..lineTo(w * .5, h * .76)
        ..lineTo(w * .1, h * .96)
        ..close();
    default:
      return Path()
        ..moveTo(w * .08, h * .06)
        ..lineTo(w * .92, h * .06)
        ..lineTo(w * .92, h * .5)
        ..quadraticBezierTo(w * .9, h * .85, w * .5, h * .97)
        ..quadraticBezierTo(w * .1, h * .85, w * .08, h * .5)
        ..close();
  }
}

class _PittoreStemma extends CustomPainter {
  final int f;
  final Color c1, c2;
  final double t;
  _PittoreStemma(this.f, this.c1, this.c2, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final p = formaStemma(f, size);
    if (t >= 0) {
      canvas.drawPath(p, Paint()
        ..color = c2.withValues(alpha: .35 + .25 * math.sin(t * math.pi * 2))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    }
    canvas.drawPath(p, Paint()..color = c1);
    canvas.drawPath(p, Paint()..color = Colors.black.withValues(alpha: .18)..style = PaintingStyle.stroke..strokeWidth = size.width * .1);
    canvas.drawPath(p, Paint()..color = c2..style = PaintingStyle.stroke..strokeWidth = math.max(1.5, size.width * .05));
  }

  @override
  bool shouldRepaint(covariant _PittoreStemma o) => o.t != t || o.f != f || o.c1 != c1 || o.c2 != c2;
}
