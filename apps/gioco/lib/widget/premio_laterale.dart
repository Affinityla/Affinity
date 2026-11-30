import 'package:flutter/material.dart';
import '../tema.dart';

/// Premi che entrano di lato: un banner dorato scivola da destra, resta 3 secondi e se ne va.
class PremioLaterale {
  static void mostra(BuildContext context, {required String titolo, required String testo, IconData icona = Icons.emoji_events, String? immagine}) {
    final ov = Overlay.maybeOf(context, rootOverlay: true);
    if (ov == null) return;
    late OverlayEntry e;
    e = OverlayEntry(builder: (_) => _Banner(titolo: titolo, testo: testo, icona: icona, immagine: immagine, onFine: () => e.remove()));
    ov.insert(e);
  }
}

class _Banner extends StatefulWidget {
  final String titolo, testo;
  final IconData icona;
  final String? immagine;
  final VoidCallback onFine;
  const _Banner({required this.titolo, required this.testo, required this.icona, required this.onFine, this.immagine});
  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  @override
  void initState() {
    super.initState();
    () async {
      await _c.forward();
      await Future<void>.delayed(const Duration(milliseconds: 3000));
      if (!mounted) return;
      await _c.reverse();
      widget.onFine();
    }();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
        top: MediaQuery.paddingOf(context).top + 70,
        right: 0,
        child: SlideTransition(
          position: Tween(begin: const Offset(1.1, 0), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 290),
              padding: const EdgeInsets.fromLTRB(12, 10, 18, 10),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(18)),
                gradient: const LinearGradient(colors: [Color(0xF02B2152), Color(0xF0473468)]),
                border: Border.all(color: kOro),
                boxShadow: const [BoxShadow(color: Color(0x66E9C88D), blurRadius: 16)],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (widget.immagine != null)
                  Image.asset(widget.immagine!, width: 44, height: 44, errorBuilder: (c, e, s) => Icon(widget.icona, color: kOro, size: 34))
                else
                  Icon(widget.icona, color: kOro, size: 34),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(widget.titolo, style: serif(16, color: kOro)),
                    Text(widget.testo, style: const TextStyle(color: kTesto, fontSize: 13.5)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}
