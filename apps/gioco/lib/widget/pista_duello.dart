import 'package:flutter/material.dart';
import '../tema.dart';
import 'sigillo_stellare.dart';

/// I due cursori avanzano verso lo stesso traguardo mantenendo riservate le parole.
class PistaDuello extends StatefulWidget {
  final double mio;
  final double? altro;
  final String rivale;
  const PistaDuello(
      {super.key,
      required this.mio,
      required this.altro,
      required this.rivale});

  @override
  State<PistaDuello> createState() => _PistaDuelloState();
}

class _PistaDuelloState extends State<PistaDuello> {
  int leader = 0, impulso = 0;
  int posizione(PistaDuello w) =>
      w.altro == null ? 0 : w.mio.compareTo(w.altro!);
  @override
  void initState() {
    super.initState();
    leader = posizione(widget);
  }

  @override
  void didUpdateWidget(PistaDuello old) {
    super.didUpdateWidget(old);
    final nuovo = posizione(widget);
    if (nuovo == 0) return;
    if (leader != 0 && nuovo != leader) impulso++;
    leader = nuovo;
  }

  @override
  Widget build(BuildContext context) =>
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: _Corsia('Tu', widget.mio, kOroChiaro, false)),
        TweenAnimationBuilder<double>(
            key: ValueKey(impulso),
            tween: Tween(begin: impulso == 0 ? 0.0 : 1.0, end: 0.0),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 700),
            builder: (_, v, child) => Container(
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                  if (v > 0)
                    BoxShadow(
                        color: (leader > 0 ? kOroChiaro : kCiano)
                            .withValues(alpha: .8 * v),
                        blurRadius: 18 * v,
                        spreadRadius: 4 * v)
                ]),
                child: child),
            child: Semantics(
                label: leader == 0
                    ? 'In parità'
                    : leader > 0
                        ? 'Sei in testa'
                        : 'Avversario in testa',
                child: SigilloStellare(
                    Emblema.arena, leader < 0 ? kCiano : kOroChiaro, 34))),
        Expanded(child: _Corsia(widget.rivale, widget.altro, kCiano, true)),
      ]);
}

class _Corsia extends StatelessWidget {
  final String nome;
  final double? percentuale;
  final Color colore;
  final bool inversa;
  const _Corsia(this.nome, this.percentuale, this.colore, this.inversa);

  @override
  Widget build(BuildContext context) {
    final valore = percentuale;
    final testo = valore == null
        ? '—'
        : '${valore.toStringAsFixed(1).replaceAll(".", ",")}%';
    return Column(
        crossAxisAlignment:
            inversa ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(nome,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colore, fontWeight: FontWeight.w700)),
          Text(testo, style: const TextStyle(color: kTesto, fontSize: 13)),
          SizedBox(
              height: 12,
              child: LayoutBuilder(
                  builder: (_, box) => TweenAnimationBuilder<double>(
                      tween: Tween(end: (valore ?? 0).clamp(0, 100) / 100),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 480),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => Stack(
                              alignment: inversa
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              children: [
                                Container(
                                    height: 2,
                                    color: colore.withValues(alpha: .24)),
                                Container(
                                    height: 3,
                                    width: box.maxWidth * v,
                                    color: colore),
                                if (valore != null)
                                  Align(
                                      alignment: Alignment(
                                          (inversa ? -1 : 1) * (2 * v - 1), 0),
                                      child: DecoratedBox(
                                          decoration: BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                    color: colore,
                                                    blurRadius: 6,
                                                    spreadRadius: 1)
                                              ]),
                                          child: const SizedBox.square(
                                              dimension: 5))),
                              ])))),
        ]);
  }
}
