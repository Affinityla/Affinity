import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../servizi/premi.dart';
import 'effetto_vittoria.dart';

/// La scelta del giocatore per una categoria di personalizzazione (null = nessuna).
Cosmetico? sceltaCosmetica(Progressi p, String categoria) {
  final id = p.cosmetiche[categoria];
  if (id == null) return null;
  for (final x in cosmetici[categoria]!) {
    if (x.id == id) return x;
  }
  return null;
}

bool _fermo(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

/// Aura (Studio 6): un alone animato attorno all'avatar. Motivo 0 anello che respira, 1 doppio anello,
/// 2 lucciole in orbita, 3 cometa che gira, 4 onde che si allargano.
class AuraCosmetica extends StatefulWidget {
  final Cosmetico? aura;
  final double dimensione;
  final Widget child;
  const AuraCosmetica({super.key, required this.aura, required this.dimensione, required this.child});
  @override
  State<AuraCosmetica> createState() => _AuraCosmeticaState();
}

class _AuraCosmeticaState extends State<AuraCosmetica> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.aura != null && !_fermo(context)) {
      _a.duration = Duration(milliseconds: (4000 / widget.aura!.velocita).round());
      if (!_a.isAnimating) _a.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AuraCosmetica o) {
    super.didUpdateWidget(o);
    if (widget.aura != null && !_a.isAnimating && !_fermo(context)) _a.repeat();
    if (widget.aura == null) _a.stop();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.aura;
    if (a == null) return widget.child;
    final d = widget.dimensione * 1.5;
    return SizedBox(
      width: d,
      height: d,
      child: Stack(alignment: Alignment.center, children: [
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _a,
            builder: (_, __) => CustomPaint(size: Size(d, d), painter: _PittoreAura(a, _a.value, widget.dimensione / 2)),
          ),
        ),
        widget.child,
      ]),
    );
  }
}

class _PittoreAura extends CustomPainter {
  final Cosmetico a;
  final double t, r;
  _PittoreAura(this.a, this.t, this.r);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), col = a.colore, giro = t * math.pi * 2;
    final respiro = .5 + .5 * math.sin(giro);
    canvas.drawCircle(
        c,
        r * 1.42,
        Paint()
          ..shader = RadialGradient(colors: [col.withValues(alpha: .38 + .2 * respiro), col.withValues(alpha: 0)], stops: const [.62, 1])
              .createShader(Rect.fromCircle(center: c, radius: r * 1.42)));
    final anello = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = col.withValues(alpha: .75);
    switch (a.motivo) {
      case 0:
        canvas.drawCircle(c, r * (1.1 + .05 * respiro), anello);
      case 1:
        canvas.drawCircle(c, r * 1.1, anello);
        canvas.drawCircle(c, r * (1.22 + .04 * respiro), anello..color = Colors.white.withValues(alpha: .45));
      case 2:
        for (var i = 0; i < 7; i++) {
          final ang = giro * (i.isEven ? 1 : -.7) + i * math.pi * 2 / 7;
          final rr = r * (1.16 + .08 * math.sin(giro * 2 + i));
          final p = c + Offset(math.cos(ang) * rr, math.sin(ang) * rr);
          canvas.drawCircle(p, 4.5, Paint()..color = col.withValues(alpha: .25));
          canvas.drawCircle(p, 2, Paint()..color = Colors.white.withValues(alpha: .9));
        }
      case 3:
        final rect = Rect.fromCircle(center: c, radius: r * 1.14);
        canvas.drawArc(
            rect,
            giro,
            math.pi * 1.2,
            false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.4
              ..strokeCap = StrokeCap.round
              ..shader = SweepGradient(
                colors: [col.withValues(alpha: 0), col, Colors.white],
                stops: const [0, .85, 1],
                transform: GradientRotation(giro),
              ).createShader(rect));
      default:
        for (var k = 0; k < 3; k++) {
          final tt = (t + k / 3) % 1;
          canvas.drawCircle(
              c,
              r * (1.05 + .4 * tt),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = col.withValues(alpha: (1 - tt) * .7));
        }
    }
  }

  @override
  bool shouldRepaint(covariant _PittoreAura o) => o.t != t || o.a != a;
}

/// Ingresso (Studio 6): quando inizia una partita, un'apertura del colore scelto al centro dello schermo.
class IngressoCosmetico extends StatelessWidget {
  final Cosmetico? ingresso;
  const IngressoCosmetico({super.key, required this.ingresso});
  @override
  Widget build(BuildContext context) =>
      ingresso == null ? const SizedBox.shrink() : Positioned.fill(child: EffettoVittoriaAnimato.di(ingresso!, centroY: .42));
}

/// Scia (Studio 6): dove passa il dito resta una scia luminosa che svanisce. Non blocca i tocchi.
class ScieDito extends StatefulWidget {
  final Cosmetico? scia;
  final Widget child;
  const ScieDito({super.key, required this.scia, required this.child});
  @override
  State<ScieDito> createState() => _ScieDitoState();
}

class _ScieDitoState extends State<ScieDito> with SingleTickerProviderStateMixin {
  final _punti = <(Offset, int)>[];
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 1));

  void _aggiungi(Offset p) {
    if (widget.scia == null || _fermo(context)) return;
    _punti.add((p, DateTime.now().millisecondsSinceEpoch));
    if (_punti.length > 60) _punti.removeAt(0);
    if (!_a.isAnimating) _a.repeat();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.scia == null) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _aggiungi(e.localPosition),
      onPointerMove: (e) => _aggiungi(e.localPosition),
      child: Stack(children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _a,
              builder: (_, __) {
                final ora = DateTime.now().millisecondsSinceEpoch;
                final vita = (650 / widget.scia!.velocita).round();
                _punti.removeWhere((x) => ora - x.$2 > vita);
                if (_punti.isEmpty && _a.isAnimating) WidgetsBinding.instance.addPostFrameCallback((_) => _a.stop());
                return CustomPaint(painter: _PittoreScia(List.of(_punti), ora, vita, widget.scia!));
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _PittoreScia extends CustomPainter {
  final List<(Offset, int)> punti;
  final int ora, vita;
  final Cosmetico s;
  _PittoreScia(this.punti, this.ora, this.vita, this.s);
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < punti.length; i++) {
      final (p, t) = punti[i];
      final f = (1 - (ora - t) / vita).clamp(0, 1).toDouble();
      final r = 2 + 7 * f;
      canvas.drawCircle(p, r * 2.4, Paint()..color = s.colore.withValues(alpha: .16 * f));
      if (s.motivo == 2 && i.isEven) {
        canvas.drawCircle(p + Offset(math.sin(t / 40) * 9, math.cos(t / 40) * 9), 1.8, Paint()..color = Colors.white.withValues(alpha: f));
      }
      canvas.drawCircle(p, r, Paint()..color = (s.motivo == 1 ? Colors.white : s.colore).withValues(alpha: .7 * f));
      if (i > 0 && s.motivo != 4) {
        canvas.drawLine(
            punti[i - 1].$1,
            p,
            Paint()
              ..strokeWidth = r * 1.2
              ..strokeCap = StrokeCap.round
              ..color = s.colore.withValues(alpha: .5 * f));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PittoreScia o) => true;
}

/// Vittoria (Studio 6): il titolo della vittoria brilla e pulsa del colore scelto.
class TitoloVittoria extends StatefulWidget {
  final String testo;
  final TextStyle stile;
  final Cosmetico? vittoria;
  const TitoloVittoria({super.key, required this.testo, required this.stile, required this.vittoria});
  @override
  State<TitoloVittoria> createState() => _TitoloVittoriaState();
}

class _TitoloVittoriaState extends State<TitoloVittoria> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.vittoria != null && !_fermo(context) && !_a.isAnimating) _a.repeat(reverse: true);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.vittoria;
    if (v == null) return Text(widget.testo, textAlign: TextAlign.center, style: widget.stile);
    return AnimatedBuilder(
      animation: _a,
      builder: (_, __) {
        final k = Curves.easeInOut.transform(_a.value);
        return Transform.scale(
          scale: 1 + .04 * k,
          child: ShaderMask(
            shaderCallback: (r) => LinearGradient(
              colors: [Colors.white, v.colore, Colors.white],
              stops: [0, .5 + .3 * (k - .5), 1],
            ).createShader(r),
            child: Text(widget.testo,
                textAlign: TextAlign.center,
                style: widget.stile.copyWith(color: Colors.white, shadows: [Shadow(color: v.colore, blurRadius: 14 + 14 * k)])),
          ),
        );
      },
    );
  }
}
