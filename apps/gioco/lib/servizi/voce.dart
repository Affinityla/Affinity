import 'dart:async';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../tema.dart';

/// Dettatura: il riconoscimento vocale di iOS (sul telefono quando possibile) trasforma
/// la voce in testo. Il gioco tiene solo la prima parola, in minuscolo.
class Voce {
  static final SpeechToText _stt = SpeechToText();
  static bool? _pronta;

  static Future<bool> prepara() async {
    if (_pronta == true) return true;
    try {
      _pronta = await _stt.initialize(onError: (_) {}, onStatus: (_) {});
    } catch (_) {
      _pronta = false;
    }
    return _pronta!;
  }

  /// Prima parola utile del testo dettato («La candela.» → «candela»), senza articoli.
  static String? primaParola(String testo) {
    const articoli = {'il', 'lo', 'la', 'i', 'gli', 'le', 'un', 'uno', 'una', "l'", "un'"};
    final parole = testo
        .toLowerCase()
        .replaceAll(RegExp(r"[^a-zàèéìòóù' ]"), ' ')
        .replaceAll("l'", "l' ")
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !articoli.contains(w))
        .toList();
    return parole.isEmpty ? null : parole.first.replaceAll("'", '');
  }

  static Future<void> ascolta(void Function(String testo, bool finito) onTesto) async {
    await _stt.listen(
      onResult: (SpeechRecognitionResult r) => onTesto(r.recognizedWords, r.finalResult),
      localeId: 'it_IT',
      listenFor: const Duration(seconds: 8),
      pauseFor: const Duration(seconds: 2),
      listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: true),
    );
  }

  static Future<void> ferma() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }
}

/// Apre il pannello «Ti ascolto…» e restituisce la parola detta (o null).
Future<String?> dettaParola(BuildContext context) async {
  if (!await Voce.prepara()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Per dettare le parole consenti microfono e riconoscimento vocale ad AFFINITY in Impostazioni › AFFINITY.')));
    }
    return null;
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: const Color(0xFF1C1838),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => const _Ascolto(),
  );
}

class _Ascolto extends StatefulWidget {
  const _Ascolto();
  @override
  State<_Ascolto> createState() => _AscoltoState();
}

class _AscoltoState extends State<_Ascolto> {
  String _testo = '';
  bool _chiuso = false;

  @override
  void initState() {
    super.initState();
    Voce.ascolta((t, finito) {
      if (!mounted || _chiuso) return;
      setState(() => _testo = t);
      if (finito) _chiudi();
    });
  }

  void _chiudi() {
    if (_chiuso) return;
    _chiuso = true;
    Voce.ferma();
    Navigator.of(context).pop(Voce.primaParola(_testo));
  }

  @override
  void dispose() {
    Voce.ferma();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.mic, color: kOro, size: 48),
            const SizedBox(height: 8),
            Text(_testo.isEmpty ? 'Ti ascolto… dì una parola' : _testo, textAlign: TextAlign.center, style: serif(22)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                  child: TextButton(
                      onPressed: () {
                        _chiuso = true;
                        Voce.ferma();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Annulla', style: TextStyle(color: kSmorto)))),
              Expanded(child: PulsanteOro('Usa', altezza: 44, dimensione: 15, onTap: _chiudi)),
            ]),
          ]),
        ),
      );
}
