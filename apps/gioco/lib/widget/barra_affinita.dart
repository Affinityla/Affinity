import 'package:flutter/material.dart';
import '../tema.dart';

/// Barra di affinità animata (idea 44): si riempie e si scalda con la vicinanza (idea 45).
class BarraAffinita extends StatelessWidget {
  final double percentuale;
  final String? parola;
  const BarraAffinita({super.key, required this.percentuale, this.parola});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: percentuale),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (c, v, _) {
        final col = coloreAffinita(v);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Text(parola == null ? 'Affinità' : parola!.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, letterSpacing: 1.2, color: parola == null ? Colors.white60 : Colors.white)),
            ),
            Text(parola == null ? '—' : formattaPct(v),
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: col, height: 1)),
          ]),
          const SizedBox(height: 8),
          Container(
            height: 14,
            decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(99)),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (v / 100).clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  gradient: LinearGradient(colors: [kAzzurro, col]),
                  boxShadow: [BoxShadow(color: col.withValues(alpha: .6), blurRadius: 12)],
                ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// Riga di un tentativo nella classifica.
class RigaTentativo extends StatelessWidget {
  final String parola;
  final double percentuale;
  final int ordine;
  final bool ultimo;
  const RigaTentativo({super.key, required this.parola, required this.percentuale, required this.ordine, this.ultimo = false});

  @override
  Widget build(BuildContext context) {
    final col = coloreAffinita(percentuale);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2.5),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ultimo ? const Color(0x332B2160) : const Color(0x22000000),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ultimo ? col.withValues(alpha: .7) : kBordo),
      ),
      child: Row(children: [
        SizedBox(width: 26, child: Text('$ordine', style: const TextStyle(color: Colors.white38, fontSize: 12))),
        Expanded(child: Text(parola, style: const TextStyle(fontSize: 16))),
        SizedBox(
          width: 60,
          height: 6,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: LinearProgressIndicator(value: percentuale / 100, color: col, backgroundColor: const Color(0x22FFFFFF)),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 70,
          child: Text(formattaPct(percentuale),
              textAlign: TextAlign.right, style: TextStyle(color: col, fontWeight: FontWeight.w700, fontSize: 15)),
        ),
      ]),
    );
  }
}
