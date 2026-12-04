import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import '../servizi/effetti.dart';
import '../servizi/voce.dart';

/// Tastiera interna di Allusive nello stile del gioco web: tasti con bordo,
/// riga delle vocali accentate, «spazio» e «Invia» viola. Si adatta alla larghezza.
class Tastiera extends StatelessWidget {
  final void Function(String lettera) onLettera;
  final VoidCallback onCancella;
  final VoidCallback onInvio;
  final bool attiva;
  final bool ampia;
  /// Altezza massima di un tasto, decisa dalla partita in base allo spazio libero (null = solo in base alla larghezza).
  final double? altezzaTasto;

  /// Parola dettata con il microfono: la riceve e la invia; restituisce false per smettere di ascoltare.
  /// Se manca, la parola entra lettera per lettera con [onLettera] e parte [onInvio].
  final bool Function(String parola)? onDettata;
  const Tastiera({super.key, required this.onLettera, required this.onCancella, required this.onInvio, this.attiva = true, this.ampia = false, this.onDettata, this.altezzaTasto});

  static const _righe = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _accenti = ['à', 'è', 'é', 'ì', 'ò', 'ù', "'"];

  @override
  Widget build(BuildContext context) {
    final tastiera = Container(
      padding: EdgeInsets.fromLTRB(ampia ? 3 : 6, 7, ampia ? 3 : 6, 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xB8E3C47C), width: 1.15),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xF32D2458), Color(0xF3151430), Color(0xE80A0C22)]),
        boxShadow: const [BoxShadow(color: Color(0x553F83C8), blurRadius: 18, offset: Offset(0, 5))],
      ),
      child: LayoutBuilder(builder: (c, box) {
        final u = box.maxWidth / 10;
        final largo = (u * 1.02 + (ampia ? 2 : 0)).clamp(34.0, ampia ? 48.0 : 46.0);
        final h = altezzaTasto == null ? largo : math.min(largo, altezzaTasto!.clamp(30.0, 48.0));
        Widget tasto(String t, VoidCallback f, {double flex = 1, IconData? icona, Gradient? sfondo}) => SizedBox(
              width: u * flex,
              height: h,
              child: Padding(
                padding: const EdgeInsets.all(1.5),
                child: Semantics(button: true, enabled: attiva, excludeSemantics: true,
                  label: icona == Icons.backspace_outlined ? "Cancella" : icona == Icons.mic_none_rounded ? "Detta una parola" : t,
                  onTap: attiva ? f : null, child: _Tasto(
                  attiva: attiva,
                  ripeti: icona == Icons.backspace_outlined,
                  onPremi: f,
                  sfondo: sfondo ?? (icona != null ? const LinearGradient(colors: [Color(0xFF285B69), Color(0xFF1E354B)])
                      : _accenti.contains(t) ? const LinearGradient(colors: [Color(0xFF554269), Color(0xFF302540)]) : null),
                  luminosa: ampia,
                  child: icona != null
                      ? Icon(icona, color: Colors.white, size: h * .45)
                      : Text(t, style: TextStyle(fontSize: h * .46, fontWeight: FontWeight.w800, color: t == 'Invia' ? const Color(0xFF24163F) : Colors.white, shadows: t == 'Invia' ? null : const [Shadow(color: Color(0x99151931), blurRadius: 2)])),
                )),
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
            tasto('', () {
              dettaParole(context, (w) {
                if (!attiva) return false;
                if (onDettata != null) return onDettata!(w);
                for (final l in w.split('')) {
                  onLettera(l);
                }
                onInvio();
                return true;
              });
            }, flex: 1.3, icona: Icons.mic_none_rounded),
            tasto('spazio', () => onLettera(' '), flex: 4.9),
            tasto('Invia', onInvio, flex: 3.8, sfondo: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE9A8), Color(0xFFF0BC69), Color(0xFFD58AF3)])),
          ]),
        ]);
      }),
    );
    if (!kIsWeb) return tastiera;
    return Focus(autofocus: true, onKeyEvent: (_, evento) {
      if (!attiva || evento is KeyUpEvent || ModalRoute.of(context)?.isCurrent != true) return KeyEventResult.ignored;
      final hw = HardwareKeyboard.instance;
      if (hw.isControlPressed || hw.isMetaPressed || hw.isAltPressed) return KeyEventResult.ignored;
      if (evento.logicalKey == LogicalKeyboardKey.backspace) {
        onCancella();
      } else if (evento.logicalKey == LogicalKeyboardKey.enter || evento.logicalKey == LogicalKeyboardKey.numpadEnter) {
        if (evento is KeyDownEvent) onInvio();
      } else {
        final lettera = evento.character?.toLowerCase();
        if (lettera == null || !RegExp(r"^[a-zàèéìòù' ]$").hasMatch(lettera)) return KeyEventResult.ignored;
        onLettera(lettera);
      }
      return KeyEventResult.handled;
    }, child: tastiera);
  }
}

/// Un tasto che risponde appena il dito tocca lo schermo (non quando si alza),
/// con un lampo di colore immediato. La cancellazione si ripete tenendo premuto.
class _Tasto extends StatefulWidget {
  final bool attiva, ripeti, luminosa;
  final VoidCallback onPremi;
  final Gradient? sfondo;
  final Widget child;
  const _Tasto({required this.attiva, required this.ripeti, required this.luminosa, required this.onPremi, required this.child, this.sfondo});
  @override
  State<_Tasto> createState() => _TastoState();
}

class _TastoState extends State<_Tasto> {
  bool _giu = false;
  Timer? _attesa, _ripeti;

  void _premi() {
    if (!mounted || !widget.attiva) return;
    Effetti.vibra(0);
    widget.onPremi();
  }

  void _su() {
    _attesa?.cancel();
    _ripeti?.cancel();
    if (_giu && mounted) setState(() => _giu = false);
  }

  @override
  void didUpdateWidget(covariant _Tasto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attiva && !widget.attiva) {
      _attesa?.cancel();
      _ripeti?.cancel();
      _giu = false;
    }
  }

  @override
  void dispose() {
    _attesa?.cancel();
    _ripeti?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: widget.attiva
            ? (_) {
                setState(() => _giu = true);
                _premi();
                if (widget.ripeti) {
                  _attesa = Timer(const Duration(milliseconds: 400), () {
                    _ripeti = Timer.periodic(const Duration(milliseconds: 70), (_) => _premi());
                  });
                }
              }
            : null,
        onPointerUp: (_) => _su(),
        onPointerCancel: (_) => _su(),
        child: AnimatedScale(
        scale: _giu && !MediaQuery.disableAnimationsOf(context) ? .95 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutBack,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            color: widget.sfondo == null && !widget.luminosa
                ? (_giu ? const Color(0xFF59498D) : const Color(0xFF29354B))
                : null,
            gradient: widget.sfondo ?? (widget.luminosa
                ? LinearGradient(colors: _giu
                    ? const [Color(0xFFFFF0C7), Color(0xFFCB8AFF)]
                    : const [Color(0xFF445B7D), Color(0xFF282743)])
                : null),
            border: Border.all(color: widget.sfondo == null ? (_giu ? const Color(0xFFFFF0C7) : const Color(0x887D71B7)) : const Color(0xB8FFF0C7), width: _giu ? 1.4 : .8),
            boxShadow: [if (_giu) const BoxShadow(color: Color(0x99FFE9A8), blurRadius: 12, spreadRadius: 1), if (widget.luminosa) const BoxShadow(color: Color(0x88201931), blurRadius: 2, offset: Offset(0, 2))],
          ),
          foregroundDecoration: _giu && widget.sfondo != null
              ? BoxDecoration(borderRadius: BorderRadius.circular(11), color: const Color(0x33FFFFFF))
              : null,
          alignment: Alignment.center,
          child: widget.child,
        ),
        ),
      );
}
