import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';

/// «Ti è piaciuto questo enigma?» con 👍 e 👎: si usa a fine partita e quando si esce.
class VotoEnigma extends StatefulWidget {
  final Gioco gioco;
  final Enigma enigma;

  /// Chiamato dopo il voto (per chiudere la finestra di uscita).
  final ValueChanged<int>? onVotato;
  const VotoEnigma({super.key, required this.gioco, required this.enigma, this.onVotato});
  @override
  State<VotoEnigma> createState() => _VotoEnigmaState();
}

class _VotoEnigmaState extends State<VotoEnigma> {
  late int? _voto = widget.gioco.progressi.votiEnigmi[widget.enigma.id];

  Future<void> _vota(int v) async {
    setState(() => _voto = v);
    await widget.gioco.votaEnigma(widget.enigma, v);
    widget.onVotato?.call(v);
  }

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
          child: Text(_voto == null ? 'Ti è piaciuto questo enigma?' : 'Grazie del voto!',
              style: const TextStyle(color: kSmorto, fontSize: 14)),
        ),
        const SizedBox(width: 10),
        _Pollice(icona: Icons.thumb_up_alt_outlined, attivo: _voto == 1, colore: const Color(0xFF66E9AE), onTap: () => _vota(1)),
        const SizedBox(width: 8),
        _Pollice(icona: Icons.thumb_down_alt_outlined, attivo: _voto == -1, colore: const Color(0xFFFF7A7A), onTap: () => _vota(-1)),
      ]);
}

class _Pollice extends StatelessWidget {
  final IconData icona;
  final bool attivo;
  final Color colore;
  final VoidCallback onTap;
  const _Pollice({required this.icona, required this.attivo, required this.colore, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Ink(
            width: 50,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: attivo ? colore.withValues(alpha: .22) : const Color(0xFF1B1738),
              border: Border.all(color: attivo ? colore : const Color(0xFF4E4392), width: 1.3),
            ),
            child: Icon(icona, color: attivo ? colore : kOroChiaro, size: 22),
          ),
        ),
      );
}

/// Quando si esce da un enigma non finito (Indietro o Salta): chiede il voto, senza obbligare.
/// Restituisce false se il giocatore ha annullato l'uscita.
Future<bool> chiediVotoUscita(BuildContext context, Gioco g, Enigma e, {String esci = 'Esci'}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, 10 + MediaQuery.of(c).padding.bottom),
      child: Pannello(
        raggio: 22,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Prima di uscire', textAlign: TextAlign.center, style: serif(21)),
          const SizedBox(height: 12),
          VotoEnigma(gioco: g, enigma: e, onVotato: (_) => Future<void>.delayed(const Duration(milliseconds: 350), () {
            if (c.mounted) Navigator.pop(c, true);
          })),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Resta', style: TextStyle(color: kSmorto, fontSize: 15)),
              ),
            ),
            Expanded(
              child: TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text('$esci senza votare', style: const TextStyle(color: kOroChiaro, fontSize: 15)),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
  return r ?? false;
}
