import 'package:flutter/material.dart';
import '../tema.dart';
import '../servizi/qualita_vfx.dart';
import 'sigillo_stellare.dart';

/// I due cursori avanzano verso lo stesso traguardo mantenendo riservate le parole.
class PistaDuello extends StatefulWidget {
  final double mio;
  final double? altro;
  final String rivale;
  final int? vinteIo, vinteRivale;
  const PistaDuello(
      {super.key,
      required this.mio,
      required this.altro,
      required this.rivale, this.vinteIo, this.vinteRivale});

  @override
  State<PistaDuello> createState() => _PistaDuelloState();
}

class _PistaDuelloState extends State<PistaDuello> {
  int ultimoLeader = 0, sorpassi = 0;
  bool mostraScia = false;
  int posizione(PistaDuello w) => w.altro == null ? 0 : w.mio.compareTo(w.altro!);

  @override
  void initState() {
    super.initState();
    ultimoLeader = posizione(widget);
  }

  @override
  void didUpdateWidget(PistaDuello old) {
    super.didUpdateWidget(old);
    final nuovo = posizione(widget);
    if (widget.altro == null || widget.rivale != old.rivale) {
      ultimoLeader = nuovo;
      mostraScia = false;
    } else if (nuovo != 0) {
      if (ultimoLeader != 0 && nuovo != ultimoLeader) {
        sorpassi++;
        mostraScia = true;
      }
      ultimoLeader = nuovo;
    } else {
      mostraScia = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final leader = posizione(widget);
    final animato = !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) && GraficaVfx.qualita.value != QualitaVfx.eco;
    final stato = widget.altro == null ? 'In attesa del rivale' :
        leader == 0 ? 'In parità' : leader > 0 ? 'Sei in vantaggio' : 'Rivale in vantaggio';
    return Column(children: [
      Stack(alignment: Alignment.center, children: [
        Row(children: [
          _Stemma(attivo: leader > 0, tinta: kOroChiaro, vittorie: widget.vinteIo),
          const SizedBox(width: 6),
          Expanded(child: _Corsia('Tu', widget.mio, kOroChiaro, false)),
          const SizedBox(width: 12),
          Expanded(child: _Corsia(widget.rivale, widget.altro, kCiano, true)),
          const SizedBox(width: 6),
          _Stemma(attivo: leader < 0, tinta: kCiano, vittorie: widget.vinteRivale),
        ]),
        if (mostraScia && animato)
          Positioned.fill(child: IgnorePointer(child: TweenAnimationBuilder<double>(
            key: ValueKey(sorpassi), tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 540),
            builder: (_, v, __) => v == 1 ? const SizedBox.shrink() : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(alignment: Alignment((leader > 0 ? -1 : 1) * (2 * v - 1), .65),
                child: Container(width: 29, height: 2, decoration: BoxDecoration(
                  gradient: LinearGradient(colors: leader > 0
                    ? [kOroChiaro, Colors.transparent] : [Colors.transparent, kOroChiaro]),
                  boxShadow: const [BoxShadow(color: kOro, blurRadius: 5)],
                )))),
          ))),
      ]),
      Semantics(liveRegion: true, child: Text(stato,
        style: TextStyle(color: leader == 0 ? kSmorto : kOroChiaro, fontSize: 12))),
    ]);
  }
}

class _Stemma extends StatelessWidget {
  final bool attivo;
  final Color tinta;
  final int? vittorie;
  const _Stemma({required this.attivo, required this.tinta, this.vittorie});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [DecoratedBox(
    decoration: BoxDecoration(shape: BoxShape.circle,
      border: Border.all(color: attivo ? kOroChiaro : tinta.withValues(alpha: .3),
        width: attivo ? 2 : 1)),
    child: Padding(padding: const EdgeInsets.all(4), child: SigilloStellare(Emblema.scudo, tinta, 23)),
  ), if (vittorie != null) Semantics(label: '$vittorie vittorie nella serie',
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(vittorie! > 0 ? Icons.star_rounded : Icons.star_outline_rounded, size: 14,
        color: vittorie! > 0 ? kOroChiaro : kSmorto),
      if (vittorie! > 1) Text('$vittorie', style: const TextStyle(fontSize: 12)),
    ]))]);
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
        : formattaPct(valore);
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
