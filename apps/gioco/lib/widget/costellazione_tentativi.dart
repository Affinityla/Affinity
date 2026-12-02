import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';

import '../tema.dart';
import '../servizi/qualita_vfx.dart';
import 'vfx_cosmici.dart' show ApparizioneCosmica;

/// Cielo dei tentativi dietro all'orbe. I nuovi tentativi occupano le posizioni libere.
class RiquadroAffinita extends StatefulWidget {
  final double diametro;
  final List<Tentativo> tentativi;
  final Widget orbe;

  const RiquadroAffinita({super.key, required this.diametro, required this.tentativi, required this.orbe});

  @override
  State<RiquadroAffinita> createState() => _RiquadroAffinitaState();
}

class _RiquadroAffinitaState extends State<RiquadroAffinita> with AutomaticKeepAliveClientMixin<RiquadroAffinita> {
  final _posti = <int, int>{};

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tentativi = widget.tentativi;
    final migliore = tentativi.isEmpty ? null : tentativi.reduce((a, b) => a.percentuale >= b.percentuale ? a : b);
    final recenti = [
      if (migliore != null) migliore,
      ...tentativi.reversed.where((t) => t != migliore).take(3),
    ];
    _posti.removeWhere((ordine, _) => !recenti.any((t) => t.ordine == ordine));
    for (final t in recenti.reversed) {
      _posti.putIfAbsent(t.ordine, () => [0, 1, 2, 3].firstWhere((i) => !_posti.containsValue(i)));
    }
    final altezza = widget.diametro * 1.05 + 8;
    return SizedBox(
      height: altezza,
      width: double.infinity,
      child: LayoutBuilder(builder: (context, box) {
            final larghezza = box.maxWidth;
            final fascia = (larghezza - widget.diametro * 1.5) / 2;
            final centro = Offset(larghezza / 2, altezza / 2);
            final punti = [
              for (final t in recenti) _posizione(_posti[t.ordine]!, t.percentuale, larghezza, fascia, altezza),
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
                      kViola, false, migliore: 0,
                    ),
                  ),
                ),
                for (var i = 0; i < recenti.length; i++)
                  Positioned(
                    left: _posti[recenti[i].ordine]!.isEven ? 4 : larghezza - fascia + 4,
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
              widget.orbe,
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
            image: AssetImage(kImgNebulosa),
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

              return ApparizioneCosmica(
                key: ValueKey(Object.hash(soluzione, Object.hashAll(tentativi.map((t) => Object.hash(t.parola, t.percentuale))))),
                child: Stack(children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StelleTentativi(punti, colori, destinazione, coloreDestinazione, soluzione != null),
                  ),
                ),
                for (var i = 0; i < tentativi.length; i++)
                  parola('${tentativi[i].parola} · ${tentativi[i].percentuale.round()}%', punti[i], kTesto),
                parola(soluzione ?? '?', destinazione, soluzione == null ? kTesto : kOroChiaro),
                ]),
              );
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
  final int? migliore;

  const _StelleTentativi(this.punti, this.colori, this.destinazione, this.coloreDestinazione, this.rivelata, {this.migliore});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < punti.length; i++) {
      final colore = colori[i];
      canvas.drawLine(punti[i], destinazione, Paint()..color = colore.withValues(alpha: .6)..strokeWidth = 1.2);
      _stella(canvas, punti[i], colore, 3.2);
      if (i == migliore) {
        canvas.drawCircle(punti[i], 6, Paint()..color = kOroChiaro..style = PaintingStyle.stroke..strokeWidth = 1.2);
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
