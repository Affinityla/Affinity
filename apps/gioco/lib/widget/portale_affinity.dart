import 'package:flutter/material.dart';
import '../tema.dart';

/// Card ricca e riutilizzabile per tutti gli hub di AFFINITY.
class CartaPortale extends StatelessWidget {
  final String titolo, descrizione;
  final IconData icona;
  final VoidCallback? onTap;
  final double larghezza, altezza;
  final Color accento;
  final String? immagine;

  const CartaPortale({
    super.key,
    required this.titolo,
    required this.descrizione,
    required this.icona,
    required this.onTap,
    required this.larghezza,
    this.altezza = 156,
    this.accento = kOroChiaro,
    this.immagine,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .96, end: 1),
    duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : const Duration(milliseconds: 460),
    curve: Curves.easeOutBack,
    builder: (context, scala, child) => Transform.scale(scale: scala, child: child),
    child: SizedBox(
    width: larghezza,
    height: altezza + (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(0, double.infinity) * 4,
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accento.withValues(alpha: .88), width: 1.25),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [accento.withValues(alpha: .40), const Color(0xF32A214D), const Color(0xF010102A)]),
            image: DecorationImage(
              image: AssetImage(immagine ?? kImgArte(context.findAncestorWidgetOfExactType<Cosmo>()?.scena ?? 'atlante')), fit: BoxFit.cover,
            ),
            boxShadow: [
              BoxShadow(color: accento.withValues(alpha: .22), blurRadius: 20, spreadRadius: 1, offset: const Offset(0, 7)),
              const BoxShadow(color: Color(0x55000000), blurRadius: 16, offset: Offset(0, 6)),
            ],
          ),
          child: Stack(children: [
            Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Color(0x00101428), Color(0x25101428), Color(0xEA101B34), Color(0xFF101325)],
                stops: [0, .35, .72, 1])))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 35, height: 35,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [accento.withValues(alpha: .95), accento.withValues(alpha: .12)]),
                    border: Border.all(color: accento.withValues(alpha: .9))),
                  child: Icon(icona, color: Colors.white, size: 18)),
                const Spacer(),
                Text(titolo, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: serif(19, color: kOroTitolo, spacing: .01).copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Row(children: [
                  Expanded(child: Text(descrizione, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFD8D1F0), fontSize: 11.5, height: 1.2))),
                  Icon(Icons.arrow_forward_rounded, size: 17, color: accento),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    ),
    ),
  );
}

class SezionePortale extends StatelessWidget {
  final String titolo;
  final String? descrizione;
  final List<Widget> figli;
  const SezionePortale({super.key, required this.titolo, this.descrizione, required this.figli});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.auto_awesome_rounded, size: 15, color: kOro),
        const SizedBox(width: 6),
        Text(titolo, style: serif(19, color: kOroTitolo, spacing: .02).copyWith(
          shadows: const [Shadow(color: Color(0x7780BFFF), blurRadius: 10)])),
        const SizedBox(width: 10),
        const Expanded(child: SizedBox(height: 1, child: DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(
            colors: [Color(0x88E4C57A), Color(0x00E4C57A)]))))),
      ]),
      if (descrizione != null) ...[
        const SizedBox(height: 3),
        Text(descrizione!, style: const TextStyle(color: kSmorto, fontSize: 12)),
      ],
      const SizedBox(height: 9),
      Wrap(spacing: 10, runSpacing: 10, children: figli),
    ]),
  );
}
