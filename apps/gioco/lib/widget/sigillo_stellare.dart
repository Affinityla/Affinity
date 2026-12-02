import 'package:flutter/material.dart';

enum Emblema { arena, atlante, festa, scudo, biglietto, cornice }

/// Smalto, incisioni e stelle usano le stesse proporzioni sulle carte e sulla ruota.
class SigilloStellare extends StatelessWidget {
  final Emblema emblema;
  final Color colore;
  final double lato;
  const SigilloStellare(this.emblema, this.colore, this.lato, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: lato, child: CustomPaint(painter: Incisione(emblema, colore)));
}

class Incisione extends CustomPainter {
  final Emblema emblema;
  final Color colore;
  const Incisione(this.emblema, this.colore);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 64, size.height / 64);
    final forma = Path();
    final tratto = Path();
    List<Offset> stelle;
    switch (emblema) {
      case Emblema.arena:
        forma.moveTo(6, 21);
        forma.lineTo(19, 30);
        forma.lineTo(32, 12);
        forma.lineTo(45, 30);
        forma.lineTo(58, 21);
        forma.lineTo(51, 49);
        forma.lineTo(13, 49);
        forma.close();
        tratto.moveTo(14, 43);
        tratto.lineTo(50, 43);
        stelle = [
          const Offset(17, 33),
          const Offset(32, 23),
          const Offset(47, 33)
        ];
      case Emblema.atlante:
        forma.moveTo(32, 17);
        forma.quadraticBezierTo(19, 9, 6, 14);
        forma.lineTo(6, 45);
        forma.quadraticBezierTo(19, 41, 32, 51);
        forma.quadraticBezierTo(45, 41, 58, 45);
        forma.lineTo(58, 14);
        forma.quadraticBezierTo(45, 9, 32, 17);
        forma.close();
        tratto.moveTo(32, 18);
        tratto.lineTo(32, 48);
        stelle = [
          const Offset(12, 31),
          const Offset(19, 22),
          const Offset(25, 30)
        ];
      case Emblema.festa:
        forma.moveTo(5, 23);
        forma.quadraticBezierTo(30, 34, 58, 15);
        forma.quadraticBezierTo(59, 49, 39, 43);
        forma.lineTo(32, 38);
        forma.quadraticBezierTo(9, 60, 5, 23);
        forma.close();
        tratto.moveTo(12, 33);
        tratto.quadraticBezierTo(18, 30, 24, 34);
        tratto.moveTo(39, 31);
        tratto.quadraticBezierTo(45, 24, 51, 26);
        stelle = [
          const Offset(26, 19),
          const Offset(34, 11),
          const Offset(42, 16)
        ];
      case Emblema.scudo:
        forma.moveTo(32, 5);
        forma.lineTo(54, 15);
        forma.lineTo(51, 36);
        forma.quadraticBezierTo(48, 47, 32, 58);
        forma.quadraticBezierTo(12, 46, 12, 34);
        forma.lineTo(10, 15);
        forma.close();
        stelle = [
          const Offset(32, 21),
          const Offset(24, 33),
          const Offset(38, 38)
        ];
      case Emblema.biglietto:
        forma.moveTo(7, 16);
        forma.lineTo(57, 16);
        forma.lineTo(57, 26);
        forma.quadraticBezierTo(46, 32, 57, 38);
        forma.lineTo(57, 48);
        forma.lineTo(7, 48);
        forma.lineTo(7, 38);
        forma.quadraticBezierTo(18, 32, 7, 26);
        forma.close();
        stelle = [
          const Offset(23, 35),
          const Offset(31, 24),
          const Offset(39, 34)
        ];
      case Emblema.cornice:
        forma.addRRect(RRect.fromLTRBR(9, 9, 55, 55, const Radius.circular(9)));
        tratto.addRRect(
            RRect.fromLTRBR(15, 15, 49, 49, const Radius.circular(5)));
        stelle = [
          const Offset(22, 38),
          const Offset(30, 24),
          const Offset(42, 29)
        ];
    }
    const rect = Rect.fromLTWH(0, 0, 64, 64);
    canvas.drawShadow(forma, Colors.black, 3, false);
    canvas.drawPath(
        forma,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(colore, Colors.white, .4)!,
                Color.lerp(colore, const Color(0xff15132d), .54)!,
                const Color(0xff181830)
              ]).createShader(rect));
    final bordo = Paint()
      ..color = const Color(0xffffe8b3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(forma, bordo);
    canvas.drawPath(tratto, bordo..strokeWidth = 1.5);
    canvas.drawPath(Path()..addPolygon(stelle, false), bordo..strokeWidth = 1);
    for (final p in stelle) {
      canvas.drawPath(
          Path()
            ..moveTo(p.dx, p.dy - 4)
            ..lineTo(p.dx + 2.6, p.dy)
            ..lineTo(p.dx, p.dy + 4)
            ..lineTo(p.dx - 2.6, p.dy)
            ..close(),
          Paint()..color = const Color(0xfffff3d9));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(Incisione old) =>
      old.emblema != emblema || old.colore != colore;
}
