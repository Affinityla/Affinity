import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';

/// Fine partita: la parola, la definizione (che resta leggibile finché non si va avanti),
/// stelle e punti. Restituisce true se il giocatore vuole il prossimo enigma.
Future<bool> mostraFine(BuildContext context, Partita p, Gioco g) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (c) => _Fine(p: p, g: g),
  );
  return r ?? false;
}

class _Fine extends StatelessWidget {
  final Partita p;
  final Gioco g;
  const _Fine({required this.p, required this.g});

  @override
  Widget build(BuildContext context) {
    final e = p.enigma;
    return Container(
      padding: EdgeInsets.fromLTRB(22, 20, 22, 18 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: const Color(0xF2121029),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: (p.risolta ? kOro : kArancio).withValues(alpha: .5)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(p.risolta ? 'TROVATA!' : 'LA PAROLA ERA',
            style: TextStyle(letterSpacing: 4, fontSize: 13, color: p.risolta ? kOro : kArancio, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(e.parola.toUpperCase(), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: 3)),
        if (p.risolta) ...[
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 3; i++)
              Icon(i < p.stelle ? Icons.star_rounded : Icons.star_outline_rounded, color: kOro, size: 34),
          ]),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: const Color(0x22FFFFFF), borderRadius: BorderRadius.circular(14)),
          child: Text(e.definizione, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.35)),
        ),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          _Dato('Tentativi', '${p.tentativi.length}'),
          _Dato('Indizi', '${p.indiziVisibili}/${p.indiziTotali}'),
          _Dato('Punti', '+${p.punti}'),
          if (p.comboMassima >= 2) _Dato('Combo', '×${p.comboMassima + 1}'),
        ]),
        const SizedBox(height: 8),
        Text('Livello ${g.progressi.livello} · ${g.progressi.grado}', style: const TextStyle(color: Colors.white54, fontSize: 13)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Home'),
            ),
          ),
          const SizedBox(width: 12),
          if (p.modo != Modo.daily)
            Expanded(
              flex: 2,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: kArancio, foregroundColor: kNotte, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Prossimo enigma', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _Dato extends StatelessWidget {
  final String etichetta, valore;
  const _Dato(this.etichetta, this.valore);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(valore, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        Text(etichetta, style: const TextStyle(fontSize: 12, color: Colors.white54)),
      ]);
}
