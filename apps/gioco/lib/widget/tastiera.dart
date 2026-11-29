import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../tema.dart';

/// Tastiera interna di AFFINITY, con le vocali accentate. Si adatta alla larghezza
/// dell'iPhone: niente da scorrere.
class Tastiera extends StatelessWidget {
  final void Function(String lettera) onLettera;
  final VoidCallback onCancella;
  final VoidCallback onInvio;
  final bool attiva;
  const Tastiera({super.key, required this.onLettera, required this.onCancella, required this.onInvio, this.attiva = true});

  static const _righe = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _accenti = ['à', 'è', 'é', 'ì', 'ò', 'ù', "'"];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, box) {
      final w = (box.maxWidth - 6) / 10;
      final h = w * 1.12;
      Widget tasto(String etichetta, VoidCallback f, {double larghezza = 1, Color? colore, Color? testo, IconData? icona}) => SizedBox(
            width: w * larghezza,
            height: h,
            child: Padding(
              padding: const EdgeInsets.all(2.5),
              child: Material(
                color: colore ?? const Color(0xFF221B4A),
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: attiva
                      ? () {
                          HapticFeedback.selectionClick();
                          f();
                        }
                      : null,
                  child: Center(
                    child: icona != null
                        ? Icon(icona, color: testo ?? Colors.white, size: h * .42)
                        : Text(etichetta,
                            style: TextStyle(fontSize: h * .4, fontWeight: FontWeight.w600, color: testo ?? Colors.white)),
                  ),
                ),
              ),
            ),
          );
      Widget riga(List<Widget> t) => Row(mainAxisAlignment: MainAxisAlignment.center, children: t);
      return Container(
        padding: const EdgeInsets.fromLTRB(3, 6, 3, 4),
        color: const Color(0xE60B0A1C),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          riga([for (final a in _accenti) tasto(a.toUpperCase(), () => onLettera(a), colore: const Color(0xFF2B2160), testo: kOro)]),
          for (final r in _righe.take(2)) riga([for (final l in r.split('')) tasto(l.toUpperCase(), () => onLettera(l))]),
          riga([
            for (final l in _righe[2].split('')) tasto(l.toUpperCase(), () => onLettera(l)),
            tasto('', onCancella, larghezza: 1.5, icona: Icons.backspace_outlined, colore: const Color(0xFF2B2160)),
          ]),
          riga([
            tasto('SPAZIO', () => onLettera(' '), larghezza: 4, colore: const Color(0xFF1A1540), testo: Colors.white54),
            tasto('PROVA', onInvio, larghezza: 5, colore: kArancio, testo: kNotte),
          ]),
        ]),
      );
    });
  }
}
