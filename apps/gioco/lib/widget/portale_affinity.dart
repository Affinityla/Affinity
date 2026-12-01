import 'package:flutter/material.dart';
import '../tema.dart';

/// Card ricca e riutilizzabile per tutti gli hub di AFFINITY.
class CartaPortale extends StatelessWidget {
  final String titolo, descrizione;
  final IconData icona;
  final VoidCallback onTap;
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
    this.altezza = 146,
    this.accento = kOroChiaro,
    this.immagine,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: larghezza,
    height: altezza,
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accento.withValues(alpha: .72), width: 1.1),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [accento.withValues(alpha: .32), const Color(0xF32A214D), const Color(0xF010102A)]),
            image: immagine == null ? null : DecorationImage(
              image: AssetImage(immagine!), fit: BoxFit.cover,
              colorFilter: const ColorFilter.mode(Color(0x990A0920), BlendMode.darken),
            ),
            boxShadow: [BoxShadow(color: accento.withValues(alpha: .14), blurRadius: 18, offset: const Offset(0, 7))],
          ),
          child: Stack(children: [
            Positioned(top: -25, right: -24, child: Container(width: 92, height: 92,
              decoration: BoxDecoration(shape: BoxShape.circle, color: accento.withValues(alpha: .13)))),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 42, height: 42,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [accento.withValues(alpha: .95), accento.withValues(alpha: .12)]),
                    border: Border.all(color: accento.withValues(alpha: .9))),
                  child: Icon(icona, color: Colors.white, size: 23)),
                const Spacer(),
                Text(titolo, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: serif(15, color: kOroTitolo, spacing: .01).copyWith(fontWeight: FontWeight.w800)),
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
  );
}

class TestataPortale extends StatelessWidget {
  final String titolo, sottotitolo;
  final IconData icona;
  const TestataPortale({super.key, required this.titolo, required this.sottotitolo, required this.icona});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
    child: Pannello(
      raggio: 22,
      padding: const EdgeInsets.fromLTRB(15, 13, 14, 14),
      child: Row(children: [
        Container(width: 48, height: 48,
          decoration: BoxDecoration(shape: BoxShape.circle,
            gradient: const RadialGradient(colors: [Color(0xFFFFE6A3), Color(0xFF754EBD), Color(0xFF211941)]),
            border: Border.all(color: kOroChiaro),
            boxShadow: const [BoxShadow(color: Color(0x667B5BD1), blurRadius: 16)]),
          child: Icon(icona, color: Colors.white, size: 25)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titolo, style: serif(22, color: kOroTitolo)),
          const SizedBox(height: 2),
          Text(sottotitolo, style: const TextStyle(color: kSmorto, height: 1.25, fontSize: 12.5)),
        ])),
      ]),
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
      Text(titolo, style: serif(19, color: kOroTitolo)),
      if (descrizione != null) ...[
        const SizedBox(height: 3),
        Text(descrizione!, style: const TextStyle(color: kSmorto, fontSize: 12)),
      ],
      const SizedBox(height: 9),
      Wrap(spacing: 10, runSpacing: 10, children: figli),
    ]),
  );
}
