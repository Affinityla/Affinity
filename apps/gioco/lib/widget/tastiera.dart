import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tastiera interna di AFFINITY nello stile del gioco web: tasti con bordo,
/// riga delle vocali accentate, «spazio» e «Invia» viola. Si adatta alla larghezza.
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
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 7, 6, 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF3A3170)),
        color: const Color(0xCC171331),
      ),
      child: LayoutBuilder(builder: (c, box) {
        final u = box.maxWidth / 10;
        final h = (u * 1.02).clamp(34.0, 46.0);
        Widget tasto(String t, VoidCallback f, {double flex = 1, IconData? icona, Gradient? sfondo}) => SizedBox(
              width: u * flex,
              height: h,
              child: Padding(
                padding: const EdgeInsets.all(2.5),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: attiva
                        ? () {
                            HapticFeedback.selectionClick();
                            f();
                          }
                        : null,
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        color: sfondo == null ? const Color(0xFF221C45) : null,
                        gradient: sfondo,
                        border: Border.all(color: sfondo == null ? const Color(0xFF3F3578) : Colors.transparent),
                      ),
                      child: Center(
                        child: icona != null
                            ? Icon(icona, color: Colors.white, size: h * .45)
                            : Text(t, style: TextStyle(fontSize: h * .46, fontWeight: FontWeight.w500, color: Colors.white)),
                      ),
                    ),
                  ),
                ),
              ),
            );
        Widget riga(List<Widget> t) => Row(mainAxisAlignment: MainAxisAlignment.center, children: t);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          riga([for (final a in _accenti) tasto(a, () => onLettera(a), flex: 10 / 7)]),
          riga([for (final l in _righe[0].split('')) tasto(l, () => onLettera(l))]),
          riga([for (final l in _righe[1].split('')) tasto(l, () => onLettera(l), flex: 10 / 9)]),
          riga([
            for (final l in _righe[2].split('')) tasto(l, () => onLettera(l), flex: 1.08),
            tasto('', onCancella, flex: 10 - 7 * 1.08, icona: Icons.backspace_outlined),
          ]),
          riga([
            tasto('spazio', () => onLettera(' '), flex: 6.2),
            tasto('Invia', onInvio, flex: 3.8, sfondo: const LinearGradient(colors: [Color(0xFF8A5CFF), Color(0xFFB04DFF)])),
          ]),
        ]);
      }),
    );
  }
}
