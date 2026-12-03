import 'dart:math' as math;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import '../tema.dart';
import '../servizi/qualita_vfx.dart';

/// Una mappa deterministica per ciascun album. Un nodo corrisponde a un enigma o a un giorno.
class FiguraAtlante extends StatelessWidget {
  final String identita;
  final List<bool> accese;
  final double altezza;
  final int? prossima;
  final List<String>? etichette;
  final ValueChanged<int>? toccaStella;
  final bool chiusa, animaChiusura;
  const FiguraAtlante(
      {super.key,
      required this.identita,
      required this.accese,
      this.prossima, this.etichette, this.toccaStella, this.chiusa = false, this.animaChiusura = false,
      this.altezza = 110});
  static int seme(String s) =>
      s.codeUnits.fold(7, (n, c) => (n * 31 + c) & 0x7fffffff);
  @override
  Widget build(BuildContext context) {
    final random = math.Random(seme(identita)), n = accese.length;
    final colonne = math.max(1, math.sqrt(n * 2).ceil());
    final righe = math.max(1, (n / colonne).ceil());
    final punti = List.generate(n, (i) {
      final r = i ~/ colonne, c = r.isEven ? i % colonne : colonne - 1 - i % colonne;
      return Offset((c + .25 + random.nextDouble() * .5) / colonne,
          (r + .23 + random.nextDouble() * .54) / righe);
    });
    final indice = prossima;
    final attiva = indice != null && indice >= 0 && indice < n && !accese[indice];
    final animata = !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) && GraficaVfx.qualita.value != QualitaVfx.eco;
    return Semantics(label: '${accese.where((v) => v).length} stelle accese su $n',
      child: SizedBox(width: double.infinity, height: altezza,
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(child: CustomPaint(painter: _Figura(punti, accese))),
          if (chiusa && punti.isNotEmpty)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: animaChiusura && animata ? 0 : 1, end: 1),
              duration: const Duration(milliseconds: 720),
              builder: (_, v, __) => CustomPaint(painter: _Chiusura(punti, v))),
          if (toccaStella != null && etichette != null)
            for (var i = 0; i < punti.length && i < etichette!.length; i++)
              CustomSingleChildLayout(delegate: _PosizioneNodo(punti[i], lato: 36),
                child: IconButton(tooltip: etichette![i], padding: EdgeInsets.zero,
                  onPressed: () => toccaStella!(i), icon: const SizedBox.shrink())),
          if (attiva)
            CustomSingleChildLayout(delegate: _PosizioneNodo(punti[indice]),
              child: TweenAnimationBuilder<double>(
                key: ValueKey((identita, indice)), tween: Tween(begin: animata ? 0 : 1, end: 1),
                duration: animata ? const Duration(milliseconds: 2200) : Duration.zero,
                builder: (_, v, __) {
                  final onda = math.sin(v * 2 * math.pi) * math.sin(v * 2 * math.pi);
                  return Transform.scale(scale: 1 + onda * .45, child: DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle,
                      border: Border.all(color: kCiano, width: 1.4)),
                  ));
                })),
        ])));
  }
}

class _PosizioneNodo extends SingleChildLayoutDelegate {
  final Offset punto;
  final double lato;
  const _PosizioneNodo(this.punto, {this.lato = 11});
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: lato, height: lato);
  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(punto.dx * size.width - childSize.width / 2, punto.dy * size.height - childSize.height / 2);
  @override
  bool shouldRelayout(_PosizioneNodo old) => punto != old.punto || lato != old.lato;
}

class _Chiusura extends CustomPainter {
  final List<Offset> punti;
  final double fase;
  const _Chiusura(this.punti, this.fase);
  @override
  void paint(Canvas canvas, Size size) {
    Offset scala(Offset p) => Offset(size.width * p.dx, size.height * p.dy);
    final fine = Offset.lerp(scala(punti.last), scala(punti.first), fase)!;
    final penna = Paint()..color = kOroChiaro..strokeWidth = 1.6;
    canvas.drawLine(scala(punti.last), fine, penna);
    if (fase < 1) canvas.drawCircle(fine, 4 + 3 * math.sin(fase * math.pi), penna);
  }
  @override
  bool shouldRepaint(_Chiusura old) => fase != old.fase || !listEquals(punti, old.punti);
}

class _Figura extends CustomPainter {
  final List<Offset> punti;
  final List<bool> accese;
  const _Figura(this.punti, this.accese);
  @override
  void paint(Canvas canvas, Size size) {
    Offset? prima;
    for (var i = 0; i < punti.length; i++) {
      final p = Offset(punti[i].dx * size.width, punti[i].dy * size.height);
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
  bool shouldRepaint(_Figura old) => !listEquals(old.punti, punti) || !listEquals(old.accese, accese);
}
