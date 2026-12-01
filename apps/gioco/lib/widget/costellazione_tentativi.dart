import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';

import '../tema.dart';

/// I due tentativi più affini, dal più vicino al più lontano.
class CostellazioneTentativi extends StatelessWidget {
  final List<Tentativo> migliori;
  final String? soluzione;

  const CostellazioneTentativi({super.key, required this.migliori, this.soluzione});

  @override
  Widget build(BuildContext context) {
    final tentativi = migliori.where((t) => t.parola != soluzione).take(2).toList();
    final descrizione = [
      for (final t in tentativi) '${t.parola}, ${formattaPct(t.percentuale)}',
      soluzione == null ? 'Parola nascosta' : 'Soluzione: $soluzione',
    ].join('. ');
    final altezzaRiga = MediaQuery.textScalerOf(context).scale(12) * 1.4 + 19;
    final altezza = altezzaRiga * 2 + 12;

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: 'Costellazione dei tentativi. $descrizione',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kViola.withValues(alpha: .55)),
          image: const DecorationImage(
            image: AssetImage('assets/grafica/sfondi/sfondo_nebulosa.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(colors: [Color(0xBE201944), Color(0xA1231E52)]),
          ),
          child: SizedBox(
            height: altezza,
            child: LayoutBuilder(builder: (context, box) {
              final larghezza = box.maxWidth;
              final larghezzaParola = larghezza * .35;
              final destinazione = Offset(larghezza * .78, (altezza - altezzaRiga / 2) / 2);
              final punti = [
                for (var i = 0; i < tentativi.length; i++)
                  Offset(
                    larghezza * (.18 + .34 * (tentativi[i].percentuale / 100).clamp(0, 1)),
                    12 + i * altezzaRiga,
                  ),
              ];
              final colori = [for (final t in tentativi) coloreAffinita(t.percentuale)];
              final coloreDestinazione = soluzione == null ? kViola : kOroChiaro;

              Widget parola(String testo, Offset punto, Color colore) => Positioned(
                    left: (punto.dx - larghezzaParola / 2)
                        .clamp(0.0, larghezza - larghezzaParola)
                        .toDouble(),
                    width: larghezzaParola,
                    top: punto.dy + 6,
                    child: Text(
                      testo,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colore,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        shadows: const [Shadow(color: kInchiostro, blurRadius: 4)],
                      ),
                    ),
                  );

              return Stack(children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StelleTentativi(punti, colori, destinazione, coloreDestinazione, soluzione != null),
                  ),
                ),
                for (var i = 0; i < tentativi.length; i++)
                  parola('${tentativi[i].parola} · ${tentativi[i].percentuale.round()}%', punti[i], kTesto),
                parola(soluzione ?? '?', destinazione, soluzione == null ? kTesto : kOroChiaro),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

class _StelleTentativi extends CustomPainter {
  final List<Offset> punti;
  final List<Color> colori;
  final Offset destinazione;
  final Color coloreDestinazione;
  final bool rivelata;

  const _StelleTentativi(this.punti, this.colori, this.destinazione, this.coloreDestinazione, this.rivelata);

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < punti.length; i++) {
      final colore = colori[i];
      canvas.drawLine(punti[i], destinazione, Paint()..color = colore.withValues(alpha: .6)..strokeWidth = 1.2);
      _stella(canvas, punti[i], colore, 3.2);
    }
    if (rivelata) {
      _stella(canvas, destinazione, coloreDestinazione, 4.5);
    } else {
      canvas.drawCircle(
        destinazione,
        4,
        Paint()..color = coloreDestinazione..style = PaintingStyle.stroke..strokeWidth = 1.4,
      );
    }
  }

  void _stella(Canvas canvas, Offset punto, Color colore, double raggio) {
    canvas.drawCircle(
      punto,
      raggio + 2,
      Paint()..color = colore.withValues(alpha: .6)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(punto, raggio, Paint()..color = colore);
  }

  @override
  bool shouldRepaint(covariant _StelleTentativi oldDelegate) =>
      !listEquals(punti, oldDelegate.punti) ||
      !listEquals(colori, oldDelegate.colori) ||
      destinazione != oldDelegate.destinazione ||
      coloreDestinazione != oldDelegate.coloreDestinazione ||
      rivelata != oldDelegate.rivelata;
}
