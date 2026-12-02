import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show TickerCanceled;
import '../servizi/qualita_vfx.dart';
import '../tema.dart';

/// Premi che entrano di lato: un banner dorato scivola da un lato casuale, resta 3 secondi e se ne va.
class PremioLaterale {
  static void mostra(BuildContext context, {required String titolo, required String testo, IconData icona = Icons.emoji_events, String? immagine}) {
    final ov = Overlay.maybeOf(context, rootOverlay: true);
    if (ov == null) return;
    final destra = math.Random().nextBool();
    late OverlayEntry e;
    e = OverlayEntry(builder: (_) => _Banner(destra: destra, titolo: titolo, testo: testo, icona: icona, immagine: immagine, onFine: () => e.remove()));
    ov.insert(e);
  }
}

class _Banner extends StatefulWidget {
  final bool destra;
  final String titolo, testo;
  final IconData icona;
  final String? immagine;
  final VoidCallback onFine;
  const _Banner({required this.destra, required this.titolo, required this.testo, required this.icona, required this.onFine, this.immagine});
  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  Timer? _timer;
  bool _avviato = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_avviato) return;
    _avviato = true;
    final fermo = (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || GraficaVfx.qualita.value == QualitaVfx.eco;
    if (fermo) {
      _c.value = 1;
    } else {
      _c.forward();
    }
    _timer = Timer(Duration(milliseconds: fermo ? 3000 : 3450), () async {
      if (!mounted) return;
      if (!fermo) {
        try { await _c.reverse().orCancel; } on TickerCanceled { return; }
      }
      if (mounted) widget.onFine();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
        top: MediaQuery.paddingOf(context).top + 70,
        right: widget.destra ? 0 : null,
        left: widget.destra ? null : 0,
        child: SlideTransition(
          position: Tween(begin: Offset(widget.destra ? 1.1 : -1.1, 0), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 290),
              padding: const EdgeInsets.fromLTRB(12, 10, 18, 10),
              decoration: BoxDecoration(
                borderRadius: widget.destra ? const BorderRadius.horizontal(left: Radius.circular(18)) : const BorderRadius.horizontal(right: Radius.circular(18)),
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
