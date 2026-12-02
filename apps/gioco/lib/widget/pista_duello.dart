import 'package:flutter/material.dart';
import '../tema.dart';
import 'sigillo_stellare.dart';

/// I due cursori avanzano verso lo stesso traguardo mantenendo riservate le parole.
class PistaDuello extends StatelessWidget {
  final double mio;
  final double? altro;
  final String rivale;
  const PistaDuello(
      {super.key,
      required this.mio,
      required this.altro,
      required this.rivale});

  @override
  Widget build(BuildContext context) =>
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: _Corsia('Tu', mio, kOroChiaro, false)),
        const Padding(
            padding: EdgeInsets.symmetric(horizontal: 5),
            child: SigilloStellare(Emblema.arena, kOroChiaro, 34)),
        Expanded(child: _Corsia(rivale, altro, kCiano, true)),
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
