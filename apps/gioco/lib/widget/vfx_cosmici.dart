import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../servizi/ritmo.dart';
import '../servizi/qualita_vfx.dart';

/// Accende un contenuto una volta quando entra nella schermata.
class ApparizioneCosmica extends StatelessWidget {
  final Widget child;
  const ApparizioneCosmica({super.key, required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<QualitaVfx>(
        valueListenable: GraficaVfx.qualita,
        child: child,
        builder: (context, qualita, contenuto) {
          if (qualita == QualitaVfx.eco || MediaQuery.disableAnimationsOf(context)) return contenuto!;
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: contenuto,
            builder: (context, fase, figlio) => Opacity(
              opacity: .6 + .4 * fase,
              child: Transform.translate(offset: Offset(0, 7 * (1 - fase)), child: figlio),
            ),
          );
        },
      );
}

/// Fondo animato dietro al contenuto. Nessuna intercettazione dei tocchi.
class NebulosaViva extends StatelessWidget {
  final Color? accento;
  const NebulosaViva({super.key, this.accento});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<QualitaVfx>(
    valueListenable: GraficaVfx.qualita,
    builder: (context, q, _) => q == QualitaVfx.eco || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? const SizedBox.shrink()
      : IgnorePointer(child: RepaintBoundary(child: _Nebulosa(qualita: q, accento: accento))),
  );
}
class _Nebulosa extends StatefulWidget {
  final QualitaVfx qualita;
  final Color? accento;
  const _Nebulosa({required this.qualita, this.accento});
  @override
  State<_Nebulosa> createState() => _NebulosaState();
}
class _NebulosaState extends State<_Nebulosa> {
  late final CicloRitmo _a = CicloRitmo(40)..repeat();
  @override
  void dispose() { _a.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _Cielo(TickerMode.of(context) ? _a : kAlwaysDismissedAnimation, widget.qualita, widget.accento), size: Size.infinite);
}
class _Cielo extends CustomPainter {
  final Animation<double> a;
  final QualitaVfx q;
  final Color? accento;
  _Cielo(this.a, this.q, this.accento): super(repaint: a);
  @override
  void paint(Canvas canvas, Size size) {
    final t = a.value * math.pi * 2;
    final r = math.Random(271);
    final p = Paint();
    for (var i = 0; i < 2; i++) {
      final c = Offset(size.width * (.5 + .31 * math.sin(t + i * 2.8)), size.height * (.36 + .23 * math.cos(t + i * 2.1)));
      final rad = size.shortestSide * .76;
      if (rad <= 0) return;
      p.shader = RadialGradient(colors: [accento?.withValues(alpha: i == 0 ? .19 : .10) ?? (i == 0 ? const Color(0x235F49D2) : const Color(0x229C45BB)), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: rad));
      canvas.drawCircle(c, rad, p);
    }
    p.shader = null;
    for (var i = 0; i < GraficaVfx.particelle(q); i++) {
      final x = r.nextDouble(), y = r.nextDouble(), phase = r.nextDouble() * 6.28;
      final center = Offset(size.width * (x + .009 * math.sin(t + phase)), size.height * (y + .012 * math.cos(t + phase)));
      p.color = const Color(0xFFCEDEFF).withValues(alpha: .12 + .30 * (.5 + .5 * math.sin(t * 3 + phase)));
      canvas.drawCircle(center, i % 7 == 0 ? 1.3 : .65, p);
    }
    // Due meteore brevi per ciclo, senza lampi a pieno schermo.
    final m = (a.value * 2) % 1;
    if (m < .075) {
      final u = m / .075;
      final pos = Offset(size.width * (.92 - .65 * u), size.height * (.08 + .23 * u));
      final end = pos + const Offset(45, -20);
      p..strokeWidth = 1.5..strokeCap = StrokeCap.round
       ..shader = LinearGradient(colors: [const Color(0xFFDCEBFF).withValues(alpha: .6 * math.sin(u * math.pi)), Colors.transparent]).createShader(Rect.fromPoints(pos, end));
      canvas.drawLine(pos, end, p);
    }
  }
  @override
  bool shouldRepaint(covariant _Cielo oldDelegate) => oldDelegate.q != q || oldDelegate.a != a || oldDelegate.accento != accento;
}

/// Anello energetico GPU (runtime shader Flutter) con fallback al disegno 2D.
class NucleoCosmico extends StatelessWidget {
  final Color colore;
  final double potenza;
  const NucleoCosmico({super.key, required this.colore, this.potenza = .4});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<QualitaVfx>(
    valueListenable: GraficaVfx.qualita,
    builder: (context, q, _) => q == QualitaVfx.eco || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? const SizedBox.shrink()
      // ClipOval: lo shader disegna un rettangolo pieno (drawRect) che sfuma verso i bordi,
      // ma ai device reali l'alpha residuo ai quattro angoli resta visibile come un riquadro
      // scuro dietro l'orbe. Tagliandolo a ellisse si eliminano quegli angoli.
      : IgnorePointer(child: ClipOval(child: RepaintBoundary(child: _Nucleo(colore: colore, potenza: potenza)))),
  );
}
class _Nucleo extends StatefulWidget {
  final Color colore;
  final double potenza;
  const _Nucleo({required this.colore, required this.potenza});
  @override
  State<_Nucleo> createState() => _NucleoState();
}
class _NucleoState extends State<_Nucleo> {
  static Future<ui.FragmentProgram>? _programma;
  ui.FragmentShader? _shader;
  late final CicloRitmo _a = CicloRitmo(60)..repeat();
  @override
  void initState() { super.initState(); _carica(); }
  Future<void> _carica() async {
    try {
      final p = await (_programma ??= ui.FragmentProgram.fromAsset('shaders/nucleo_cosmico.frag'));
      if (!mounted) return;
      setState(() => _shader = p.fragmentShader());
    } catch (_) { /* Il pittore di riserva resta attivo. */ }
  }
  @override
  void dispose() { _a.dispose(); _shader?.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _NucleoPainter(TickerMode.of(context) ? _a : kAlwaysDismissedAnimation, _shader, widget.colore, widget.potenza), size: Size.infinite);
}
class _NucleoPainter extends CustomPainter {
  final Animation<double> a;
  final ui.FragmentShader? shader;
  final Color col;
  final double power;
  _NucleoPainter(this.a, this.shader, this.col, this.power): super(repaint: a);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final s = shader;
    if (s != null) {
      s.setFloat(0, size.width); s.setFloat(1, size.height);
      s.setFloat(2, a.value * 60); s.setFloat(3, power.clamp(0, 1).toDouble());
      s.setFloat(4, col.r); s.setFloat(5, col.g); s.setFloat(6, col.b);
      canvas.drawRect(Offset.zero & size, Paint()..shader = s);
    } else {
      final c = size.center(Offset.zero);
      final radius = size.shortestSide * .39;
      final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 2..strokeCap = StrokeCap.round..color = col.withValues(alpha: .55);
      for (var i = 0; i < 4; i++) {
        canvas.drawArc(Rect.fromCircle(center: c, radius: radius), a.value * math.pi * 16 + i * math.pi / 2, .38, false, p);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _NucleoPainter o) => o.shader != shader || o.col != col || o.power != power || o.a != a;
}

enum EventoVfx { indizio, freddo, vicino, soluzione, perfetto }

/// Effetti discreti nel solo spazio dell'orbe: non coprono input o indizi.
class ImpulsoCosmico extends StatelessWidget {
  final EventoVfx evento;
  const ImpulsoCosmico({super.key, required this.evento});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<QualitaVfx>(
    valueListenable: GraficaVfx.qualita,
    builder: (context, q, _) => q == QualitaVfx.eco || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
      ? const SizedBox.shrink()
      : IgnorePointer(child: RepaintBoundary(child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 850),
        builder: (_, t, __) => CustomPaint(painter: _Impulso(t, evento, GraficaVfx.particelle(q)), size: Size.infinite),
      ))),
  );
}
class _Impulso extends CustomPainter {
  final double t;
  final EventoVfx e;
  final int n;
  _Impulso(this.t, this.e, this.n);
  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1 || size.isEmpty) return;
    final col = switch (e) {
      EventoVfx.indizio => const Color(0xFF81E9FF), EventoVfx.freddo => const Color(0xFF859ACD),
      EventoVfx.vicino => const Color(0xFFC09BFF), EventoVfx.soluzione => const Color(0xFF66E9AE),
      EventoVfx.perfetto => const Color(0xFFFFDA82),
    };
    final c = size.center(Offset.zero);
    final r = size.shortestSide * .48;
    final u = Curves.easeOutCubic.transform(t);
    final p = Paint()..color = col.withValues(alpha: (1-t) * .8)..style = PaintingStyle.stroke..strokeWidth = 1.5;
    canvas.drawCircle(c, r * (.58 + u * .36), p);
    if (e == EventoVfx.soluzione || e == EventoVfx.perfetto) canvas.drawCircle(c, r * (.42 + u * .5), p);
    final count = e == EventoVfx.freddo ? 8 : n;
    final random = math.Random(140 + e.index);
    for (var i = 0; i < count; i++) {
      final angle = random.nextDouble() * math.pi * 2;
      final d = e == EventoVfx.indizio ? r * (1 - .5 * u) : r * (.45 + .5 * u);
      final q = c + Offset.fromDirection(angle, d * (.75 + random.nextDouble() * .25));
      final tail = q - Offset.fromDirection(angle, 2 + 8 * (1-t));
      canvas.drawLine(tail, q, p);
      p.style = PaintingStyle.fill;
      canvas.drawCircle(q, 1.2, p);
      p.style = PaintingStyle.stroke;
    }
  }
  @override
  bool shouldRepaint(covariant _Impulso o) => o.t != t || o.e != e || o.n != n;
}
