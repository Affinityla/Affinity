import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';

/// Fine partita nello stile del gioco web: la parola, la definizione (resta leggibile
/// finché non si va avanti), stelle e punti. Restituisce true per il prossimo enigma.
Future<bool> mostraFineGioco(BuildContext context, Partita p, Gioco g, Ricompensa r) async {
  final esito = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (c) => _Fine(p: p, g: g, r: r),
  );
  return esito ?? false;
}

class _Fine extends StatelessWidget {
  final Partita p;
  final Gioco g;
  final Ricompensa r;
  const _Fine({required this.p, required this.g, required this.r});

  @override
  Widget build(BuildContext context) {
    final e = p.enigma;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, 10 + MediaQuery.of(context).padding.bottom),
      child: Pannello(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        raggio: 22,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(p.risolta ? 'CONNESSIONE TROVATA' : 'LA PAROLA ERA',
              style: const TextStyle(letterSpacing: 3, fontSize: 11, color: Color(0xFFD9C5ED))),
          const SizedBox(height: 6),
          Text(e.parola.toUpperCase(),
              style: serif(34).copyWith(shadows: const [Shadow(color: Color(0xFFBB7DFF), blurRadius: 18)])),
          if (p.risolta) ...[
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                Icon(i < p.stelle ? Icons.star_rounded : Icons.star_outline_rounded, color: kOro, size: 34),
            ]),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(colors: [Color(0xFF242047), Color(0xFF18152D)]),
              border: Border.all(color: kBordoTasto),
            ),
            child: Text(e.definizione, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.4, color: kTesto)),
          ),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _Dato('Tentativi', '${p.tentativi.length}'),
            _Dato('Indizi', '${p.indiziUsati}/${p.indiziTotali}'),
            _Dato('Punti', '+${p.punti}'),
            if (p.comboMassima >= 2) _Dato('Combo', '×${p.comboMassima + 1}'),
          ]),
          if (r.totale > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                color: const Color(0x33E9C88D),
                border: Border.all(color: kBordoOro),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Monete(r.totale, dimensione: 17),
                Text(
                    '  monete${r.bonusDaily > 0 ? ' · bonus Daily ${r.bonusDaily}' : ''}${r.bonusLivello > 0 ? ' · nuovo livello!' : ''}',
                    style: const TextStyle(color: kOroChiaro, fontSize: 13)),
              ]),
            ),
          ],
          const SizedBox(height: 8),
          Text('Livello ${g.progressi.livello} · ${g.progressi.grado} · ${g.progressi.monete} monete',
              style: const TextStyle(color: kSmorto, fontSize: 13)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: kOroChiaro,
                  side: const BorderSide(color: Color(0xFF8A7049)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Home', style: TextStyle(fontSize: 16)),
              ),
            ),
            if (p.modo != Modo.daily) ...[
              const SizedBox(width: 12),
              Expanded(flex: 2, child: PulsanteOro('Prossimo enigma', onTap: () => Navigator.pop(context, true), dimensione: 16)),
            ],
          ]),
        ]),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  final String etichetta, valore;
  const _Dato(this.etichetta, this.valore);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(valore, style: serif(21, color: kOroTitolo, spacing: 0)),
        Text(etichetta, style: const TextStyle(fontSize: 12, color: kSmorto)),
      ]);
}
