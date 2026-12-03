import 'package:flutter/material.dart';
import '../tema.dart';
import 'vfx_cosmici.dart' show ApparizioneCosmica;

/// Illustrazione e contenuto hanno spazi distinti, per mantenere leggibili i comandi.
class ScenaDestinazione extends StatelessWidget {
  final String arte;
  final Widget child;
  final Color accento;
  final Widget? simbolo;
  final double altezzaArte;
  const ScenaDestinazione({
    super.key,
    required this.arte,
    required this.child,
    this.accento = kOro,
    this.simbolo,
    this.altezzaArte = 132,
  });

  @override
  Widget build(BuildContext context) => ApparizioneCosmica(child: Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: accento.withValues(alpha: .65)),
      color: const Color(0xFF13192E),
      boxShadow: [BoxShadow(color: accento.withValues(alpha: .12),
        blurRadius: 28, offset: const Offset(0, 8))],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(height: altezzaArte, child: Stack(fit: StackFit.expand, children: [
        Image.asset(arte, fit: BoxFit.cover, alignment: const Alignment(0, -.2)),
        const DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0x0013192E), Color(0x2013192E), Color(0xFF13192E)],
            stops: [0, .45, 1]))),
        if (simbolo != null) Align(alignment: Alignment.bottomCenter,
          child: Container(padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(shape: BoxShape.circle,
              color: const Color(0xE613192E),
              border: Border.all(color: accento.withValues(alpha: .8)),
              boxShadow: [BoxShadow(color: accento.withValues(alpha: .25), blurRadius: 25)]),
            child: simbolo)),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 20), child: child),
    ]),
  ));
}

/// Una destinazione giocabile, con illustrazione e azione esplicita.
class CartaDestinazione extends StatelessWidget {
  final String titolo, descrizione, arte, azione;
  final IconData icona;
  final Color accento;
  final VoidCallback? onTap;
  final bool principale;
  final Widget? sigillo;
  const CartaDestinazione({
    super.key, required this.titolo, required this.descrizione, required this.arte,
    required this.icona, required this.onTap, this.azione = 'Apri',
    this.accento = kOro, this.principale = false, this.sigillo,
  });

  @override
  Widget build(BuildContext context) {
    final contenuto = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!principale) ...[
          Icon(icona, color: accento, size: 23),
          const SizedBox(width: 10),
        ],
        Expanded(child: Text(titolo, style: serif(principale ? 27 : 21, spacing: .01))),
      ]),
      const SizedBox(height: 8),
      Text(descrizione, style: const TextStyle(color: kSmorto, height: 1.4, fontSize: 13)),
      const SizedBox(height: 15),
      if (principale)
        PulsanteOro(azione, onTap: onTap, dimensione: 15)
      else
        Align(alignment: Alignment.centerRight, child: TextButton.icon(
          onPressed: onTap, label: Text(azione),
          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
          style: TextButton.styleFrom(foregroundColor: accento))),
    ]);
    if (principale) {
      return ScenaDestinazione(arte: arte, accento: accento, altezzaArte: 140,
        simbolo: sigillo ?? Icon(icona, color: accento, size: 30),
        child: contenuto);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(21),
        border: Border.all(color: accento.withValues(alpha: .4)),
        color: const Color(0xFF161C32)),
      child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(15, 16, 8, 8), child: contenuto)),
        SizedBox(width: 82, child: Stack(fit: StackFit.expand, children: [
          Image.asset(arte, fit: BoxFit.cover),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            colors: [Color(0xFF161C32), Color(0x00161C32)]))),
        ])),
      ])),
    );
  }
}
