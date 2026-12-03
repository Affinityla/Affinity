import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';

import '../tema.dart';
import '../servizi/qualita_vfx.dart';

/// Cielo dei tentativi dietro all'orbe. I nuovi tentativi occupano le posizioni libere.
class RiquadroAffinita extends StatelessWidget {
  final double diametro;
  final List<Tentativo> tentativi;
  final Widget orbe;
  final int? impulso;
  final bool risolta;
  final Key? ancoraRecord;

  const RiquadroAffinita({super.key, required this.diametro, required this.tentativi, required this.orbe, this.impulso, this.ancoraRecord, this.risolta = false});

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
            final archivio = tentativi.where((t) => !posti.containsKey(t)).toList();
            final stelleArchivio = [
              for (final t in archivio)
                Offset(
                  t.ordine.isEven
                    ? fascia * (.2 + .65 * t.percentuale / 100)
                    : larghezza - fascia * (.2 + .65 * t.percentuale / 100),
                  altezza * (.1 + .75 * ((t.ordine * .61803398875) % 1)),
                ),
            ];
            final indiceRecord = recenti.indexWhere((t) => t.ordine == impulso);
            return Stack(alignment: Alignment.center, children: [
              if (fascia > 24 && archivio.isNotEmpty)
                Positioned.fill(
                  child: IgnorePointer(child: RepaintBoundary(
                    child: CustomPaint(painter: _ArchivioStellare(
                      stelleArchivio,
                      [for (final t in archivio) coloreAffinita(t.percentuale)],
                      risolta,
                    )),
                  )),
                ),
              if (fascia > 24 && recenti.isNotEmpty) ...[
                Positioned.fill(
                  child: RepaintBoundary(child: CustomPaint(painter: _StelleTentativi(
                    punti, [for (final t in recenti) coloreAffinita(t.percentuale)], centro,
                    kViola, risolta, migliore: recenti.indexOf(migliore!),
                  ))),
                ),
                if (ancoraRecord != null && indiceRecord >= 0 && !risolta)
                  Positioned(left: punti[indiceRecord].dx - 1, top: punti[indiceRecord].dy - 1,
                    child: SizedBox.square(key: ancoraRecord, dimension: 2)),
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
                if (impulso != null && risolta)
                  Positioned.fill(child: _ImpulsoCostellazione(
                    key: ValueKey(impulso),
                    punti: punti,
                    centro: centro,
                    risolta: risolta,
                  )),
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

class _ArchivioStellare extends CustomPainter {
  final List<Offset> punti;
  final List<Color> colori;
  final bool risolta;
  const _ArchivioStellare(this.punti, this.colori, this.risolta);

  @override
  void paint(Canvas canvas, Size size) {
    final pennello = Paint();
    for (var i = 0; i < punti.length; i++) {
      pennello.color = risolta ? kOroChiaro.withValues(alpha: .6) : colori[i].withValues(alpha: .28);
      canvas.drawCircle(punti[i], risolta ? 1.8 : 1.2, pennello);
    }
  }

  @override
  bool shouldRepaint(covariant _ArchivioStellare prima) =>
      risolta != prima.risolta || !listEquals(punti, prima.punti) || !listEquals(colori, prima.colori);
}

class _ImpulsoCostellazione extends StatelessWidget {
  final List<Offset> punti;
  final Offset centro;
  final bool risolta;
  const _ImpulsoCostellazione({super.key, required this.punti, required this.centro, required this.risolta});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: GraficaVfx.qualita,
    builder: (context, qualita, _) {
      if (qualita == QualitaVfx.eco || MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
      return IgnorePointer(child: RepaintBoundary(child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: risolta ? 760 : 530),
        builder: (_, fase, __) => CustomPaint(painter: _ScintilleCostellazione(punti, centro, fase, risolta)),
      )));
    },
  );
}

class _ScintilleCostellazione extends CustomPainter {
  final List<Offset> punti;
  final Offset centro;
  final double fase;
  final bool risolta;
  const _ScintilleCostellazione(this.punti, this.centro, this.fase, this.risolta);

  @override
  void paint(Canvas canvas, Size size) {
    if (fase >= 1) return;
    final tratta = Curves.easeOutCubic.transform((fase / .7).clamp(0, 1));
    final colore = risolta ? kOroChiaro : kCiano;
    final luce = (1 - fase) * .9;
    final pennello = Paint()..strokeWidth = (risolta ? 2 : 1.4)..strokeCap = StrokeCap.round;
    for (final punto in punti) {
      final scintilla = Offset.lerp(centro, punto, tratta)!;
      final coda = Offset.lerp(centro, punto, (tratta - .25).clamp(0, 1))!;
      canvas.drawLine(coda, scintilla, pennello..color = colore.withValues(alpha: luce * .55));
      canvas.drawCircle(scintilla, risolta ? 3.2 : 2.5, pennello..color = colore.withValues(alpha: luce));
    }
  }

  @override
  bool shouldRepaint(covariant _ScintilleCostellazione prima) =>
      fase != prima.fase || centro != prima.centro || risolta != prima.risolta || !listEquals(punti, prima.punti);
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
      final colore = rivelata ? kOroChiaro : colori[i];
      canvas.drawLine(punti[i], destinazione, Paint()..color = colore.withValues(alpha: .6)..strokeWidth = 1.2);
      _stella(canvas, punti[i], colore, 3.2);
      if (i == migliore) {
        final p = punti[i];
        canvas.drawCircle(p, 12, Paint()..shader = RadialGradient(
          colors: [kOroChiaro.withValues(alpha: .8), kOro.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: p, radius: 12)));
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

/// I nodi seguono l'ordine delle parole realmente inviate dal giocatore.
class CostellazioneFinale extends StatelessWidget {
  final List<Tentativo> tentativi;
  final String? Function(String parola)? spiega;
  const CostellazioneFinale({super.key, required this.tentativi, this.spiega});

  @override
  Widget build(BuildContext context) {
    final tappe = tappeCostellazione(tentativi);
    if (tappe.isEmpty) return const SizedBox.shrink();
    final migliore = tentativi.where((t) => t.percentuale < 100).fold<Tentativo?>(null,
      (a, t) => a == null || t.percentuale > a.percentuale ? t : a);
    final frase = migliore == null ? null : spiega?.call(migliore.parola);
    if (frase != null && migliore != null && !tappe.any((x) => x.tentativo == migliore)) {
      tappe.add((titolo:'Pista migliore', tentativo:migliore, salto:0));
      tappe.sort((a,b) => a.tentativo.ordine.compareTo(b.tentativo.ordine));
    }
    void apriLegame() => showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text('La pista di «${migliore!.parola}»'), content: Text(frase!),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi'))]));
    final svolta = tappe.where((t) => t.salto > 0).firstOrNull;
    final animato = !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) && GraficaVfx.qualita.value != QualitaVfx.eco;
    return Column(children: [
      Text('La tua costellazione', style: serif(19, color: kOroChiaro)),
      const SizedBox(height: 8),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: animato ? 0 : 1, end: 1),
        duration: animato ? Duration(milliseconds: 360 * tappe.length) : Duration.zero,
        builder: (_, fase, __) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < tappe.length; i++) Expanded(child: Builder(builder: (_) {
            final t = tappe[i].tentativo;
            final luce = (fase * tappe.length - i).clamp(0.0, 1.0);
            final decisiva = tappe[i].salto > 0 || tappe.length == 1 && t.percentuale == 100;
            final colore = Color.lerp(kSmorto, decisiva || i == tappe.length - 1 ? kOroChiaro : kCiano, luce)!;
            final apribile = frase != null && migliore == t;
            return Semantics(button: apribile, label: '${tappe[i].titolo}, ${t.parola}, ${formattaPct(t.percentuale)}',
              excludeSemantics: true, onTap: apribile ? apriLegame : null,
              child: InkWell(onTap: apribile ? apriLegame : null, child: Column(children: [
                Row(children: [
                  Expanded(child: Divider(color: i == 0 ? Colors.transparent : colore, thickness: 1)),
                  Icon(decisiva ? Icons.star_rounded : Icons.auto_awesome,
                    size: decisiva ? 30 : 22, color: colore,
                    shadows: decisiva ? [Shadow(color: kOro.withValues(alpha: .75 * luce), blurRadius: 9)] : null),
                  Expanded(child: Divider(color: i == tappe.length - 1 ? Colors.transparent : colore, thickness: 1)),
                ]),
                Text(tappe[i].titolo, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: kSmorto)),
                Text(t.parola, textAlign: TextAlign.center, style: TextStyle(color: colore, fontWeight: FontWeight.bold)),
                Text(formattaPct(t.percentuale), style: const TextStyle(fontSize: 12, color: kTesto)),
              ])));
          })),
        ]),
      ),
      if (frase != null)
        TextButton.icon(onPressed: apriLegame, icon: const Icon(Icons.star, color:kOroChiaro),
          label: Text('Il legame di «${migliore!.parola}»')),
      if (svolta != null)
        Padding(padding: const EdgeInsets.only(top: 8),
          child: Text('La svolta è stata «${svolta.tentativo.parola}» · +${svolta.salto.toStringAsFixed(2).replaceAll(".", ",")} punti',
            textAlign: TextAlign.center, style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700))),
    ]);
  }
}
