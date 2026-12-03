import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';

import '../tema.dart';
import 'orbi.dart';
import '../servizi/qualita_vfx.dart';

/// Cielo dei tentativi dietro all'orbe. I nuovi tentativi occupano le posizioni libere.
class RiquadroAffinita extends StatelessWidget {
  final double diametro;
  final List<Tentativo> tentativi;
  final Widget orbe;

  const RiquadroAffinita({super.key, required this.diametro, required this.tentativi, required this.orbe});

  @override
  Widget build(BuildContext context) {
    // Ricostruibile anche a partita finita. Ogni parola prende il primo posto
    // libero o quello della più vecchia, preservando la migliore della partita.
    final posti = <Tentativo, int>{};
    Tentativo? migliore;
    for (final t in tentativi) {
      if (migliore == null || t.percentuale > migliore.percentuale) migliore = t;
      final posto = posti.length < 4
          ? posti.length
          : posti.remove(posti.keys.firstWhere((vecchio) => vecchio != migliore))!;
      posti[t] = posto;
    }
    final recenti = posti.keys.toList();
    final altezza = diametro * 1.05 + 8;
    return SizedBox(
      height: altezza,
      width: double.infinity,
      child: LayoutBuilder(builder: (context, box) {
            final larghezza = box.maxWidth;
            final fascia = (larghezza - diametro * 1.5) / 2;
            final centro = Offset(larghezza / 2, altezza / 2);
            final punti = [
              for (final t in recenti) _posizione(posti[t]!, t.percentuale, larghezza, fascia, altezza),
            ];
            final archivio = tentativi.where((t) => !recenti.contains(t)).toList();
            final stelleArchivio = [
              for (final t in archivio)
                Offset(
                  t.ordine.isEven
                    ? fascia * (.2 + .65 * t.percentuale / 100)
                    : larghezza - fascia * (.2 + .65 * t.percentuale / 100),
                  altezza * (.1 + .75 * ((t.ordine * .61803398875) % 1)),
                ),
            ];
            return Stack(alignment: Alignment.center, children: [
              if (fascia > 24 && archivio.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: Opacity(
                        opacity: .22,
                        child: CustomPaint(painter: _StelleTentativi(
                          stelleArchivio,
                          [for (final t in archivio) coloreAffinita(t.percentuale)],
                          centro, kViola, false)),
                      ),
                    ),
                  ),
                ),
              if (fascia > 24 && recenti.isNotEmpty) ...[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StelleTentativi(
                      punti, [for (final t in recenti) coloreAffinita(t.percentuale)], centro,
                      kViola, false, migliore: recenti.indexWhere((t) => t == migliore),
                    ),
                  ),
                ),
                for (var i = 0; i < recenti.length; i++)
                  Positioned(
                    left: posti[recenti[i]]!.isEven ? 4 : larghezza - fascia + 4,
                    top: punti[i].dy + 5,
                    width: fascia - 8,
                    height: altezza * .34,
                    child: KeyedSubtree(
                      key: ValueKey(recenti[i].ordine),
                      child: Text(
                        recenti[i].parola,
                        textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: recenti[i] == migliore ? kOroChiaro : kTesto,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          shadows: const [Shadow(color: kInchiostro, blurRadius: 4)],
                        ),
                      ),
                    ),
                  ),
                if (tentativi.isNotEmpty)
                  for (var i = 0; i < recenti.length; i++)
                    if (recenti[i].ordine == tentativi.last.ordine)
                      Positioned(
                        left: punti[i].dx - 10, top: punti[i].dy - 10,
                        child: _ImpulsoStella(key: ValueKey(tentativi.last.ordine)),
                      ),
              ],
              orbe,
            ]);
      }),
    );
  }

  Offset _posizione(int indice, double percentuale, double larghezza, double fascia, double altezza) {
    final vicinanza = (percentuale / 100).clamp(0, 1);
    final x = fascia * (.3 + .4 * vicinanza);
    return Offset(indice.isEven ? x : larghezza - x, altezza * (indice < 2 ? .14 : .55));
  }
}

class CostellazioneFinale extends StatelessWidget {
  final List<Tentativo> tentativi;
  const CostellazioneFinale({super.key, required this.tentativi});

  @override
  Widget build(BuildContext context) {
    if (tentativi.isEmpty) return const SizedBox.shrink();
    final ultimo = tentativi.last;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text('La tua costellazione', style: serif(19, color: kOroChiaro)),
      Semantics(
        container: true,
        excludeSemantics: true,
        label: tentativi.map((t) => '${t.parola}, ${formattaPct(t.percentuale)}').join('. '),
        child: RiquadroAffinita(
          diametro: 82,
          tentativi: tentativi,
          orbe: OrbAffinita(dimensione: 82, percentuale: ultimo.percentuale, parola: ultimo.parola),
        ),
      ),
    ]);
  }
}

class _ImpulsoStella extends StatelessWidget {
  const _ImpulsoStella({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<QualitaVfx>(
        valueListenable: GraficaVfx.qualita,
        builder: (context, qualita, _) {
          if (qualita == QualitaVfx.eco || MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 430),
            builder: (context, fase, figlio) => Opacity(
              opacity: 1 - fase,
              child: Transform.scale(scale: .45 + fase * .55, child: figlio),
            ),
            child: Container(width: 20, height: 20, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kCiano))),
          );
        },
      );
}

class _StelleTentativi extends CustomPainter {
  final List<Offset> punti;
  final List<Color> colori;
  final Offset destinazione;
  final Color coloreDestinazione;
  final bool rivelata;
  final int? migliore;

  const _StelleTentativi(this.punti, this.colori, this.destinazione, this.coloreDestinazione, this.rivelata, {this.migliore});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < punti.length; i++) {
      final colore = colori[i];
      canvas.drawLine(punti[i], destinazione, Paint()..color = colore.withValues(alpha: .6)..strokeWidth = 1.2);
      _stella(canvas, punti[i], colore, 3.2);
      if (i == migliore) {
        final p = punti[i];
        final raggi = Path()
          ..moveTo(p.dx - 8, p.dy)..lineTo(p.dx + 8, p.dy)
          ..moveTo(p.dx, p.dy - 8)..lineTo(p.dx, p.dy + 8);
        canvas.drawPath(raggi, Paint()..color = kOroChiaro..style = PaintingStyle.stroke);
        canvas.drawCircle(p, 6, Paint()..color = kOroChiaro..style = PaintingStyle.stroke..strokeWidth = 1.2);
      }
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
      rivelata != oldDelegate.rivelata || migliore != oldDelegate.migliore;
}
