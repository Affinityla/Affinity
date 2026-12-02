import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../tema.dart';

/// La posizione orizzontale è l'ordine del tentativo, quella verticale la sua affinità.
class MappaTentativi extends CustomPainter {
  final List<double> valori;
  const MappaTentativi(this.valori);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final bordo =
        RRect.fromRectAndRadius(area, Radius.circular(size.height * .09));
    canvas.save();
    canvas.clipRRect(bordo);
    canvas.drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF393561), Color(0xFF11213C), Color(0xFF151126)],
          ).createShader(area));
    final r = math.min(size.height / 43, size.width / 80);
    for (var i = 0; i < 72; i++) {
      final p = Offset(((i * 73 + 29) % 157) / 157 * size.width,
          ((i * 113 + 18) % 163) / 163 * size.height);
      canvas.drawCircle(p, r * (i % 6 == 0 ? .45 : .23),
          Paint()..color = const Color(0x88BAD7FF));
    }
    final margine = r * 5;
    Offset punto(int i) => Offset(
        valori.length == 1
            ? size.width / 2
            : margine + (size.width - 2 * margine) * i / (valori.length - 1),
        size.height -
            margine -
            (size.height - 2 * margine) * valori[i].clamp(0, 100) / 100);
    final linea = Path();
    for (var i = 0; i < valori.length; i++) {
      final p = punto(i);
      if (i == 0) {
        linea.moveTo(p.dx, p.dy);
      } else {
        linea.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
        linea,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 1.8
          ..color = const Color(0x6689E6FF)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r));
    canvas.drawPath(
        linea,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .55
          ..shader = const LinearGradient(colors: [kCiano, kOroChiaro])
              .createShader(area));
    for (var i = 0; i < valori.length; i++) {
      final p = punto(i);
      canvas.drawCircle(p, r, Paint()..color = kCiano);
      if (i == valori.length - 1) {
        canvas.drawCircle(
            p,
            4 * r,
            Paint()
              ..color = const Color(0x88FFCD7E)
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * r));
        final stella = Path();
        for (var j = 0; j < 8; j++) {
          final a = math.pi * j / 4, d = (j.isEven ? 4 : 1.25) * r;
          final x = p.dx + math.cos(a) * d, y = p.dy + math.sin(a) * d;
          if (j == 0) {
            stella.moveTo(x, y);
          } else {
            stella.lineTo(x, y);
          }
        }
        canvas.drawPath(stella..close(), Paint()..color = kOroChiaro);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MappaTentativi old) => valori != old.valori;
}

/// La cartolina riceve solo dati numerici. Nessuna risposta può finire nei pixel.
Future<Uint8List> cartolinaPartita(
    List<double> valori, int indizi, bool risolta) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const area = Rect.fromLTWH(0, 0, 960, 720);
  canvas.drawRect(
      area,
      Paint()
        ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF31234D), Color(0xFF080C24)]).createShader(area));
  void riga(String testo, double y, double corpo, Color colore) {
    final p = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
            text: testo,
            style: TextStyle(
                fontFamily: 'AffinitySerif', fontSize: corpo, color: colore)))
      ..layout(maxWidth: 850);
    p.paint(canvas, Offset(52, y));
    p.dispose();
  }

  riga('A F F I N I T Y', 40, 30, kOroChiaro);
  riga('La mia costellazione', 100, 54, Colors.white);
  canvas.save();
  canvas.translate(52, 205);
  MappaTentativi(valori).paint(canvas, const Size(856, 310));
  canvas.restore();
  riga(risolta ? 'Parola trovata' : 'Percorso esplorato', 552, 39, kOroChiaro);
  riga('${valori.length} tentativi  ·  $indizi indizi', 620, 29, Colors.white);
  final picture = recorder.endRecording();
  final image = await picture.toImage(960, 720);
  try {
    final dati = await image.toByteData(format: ui.ImageByteFormat.png);
    return dati!.buffer.asUint8List(dati.offsetInBytes, dati.lengthInBytes);
  } finally {
    image.dispose();
    picture.dispose();
  }
}
