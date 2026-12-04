import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/animation.dart';
import 'effetti.dart';

/// La traccia segue la posizione della scena anche dopo il ritorno in primo piano.
class SonoroSblocco {
  final AnimationController tempo;
  final String asset;
  AudioPlayer? _audio;
  bool _pronto = false, _inPrimoPiano = true, _avviato = false;
  SonoroSblocco(this.tempo, this.asset);

  Future<void> avvia() async {
    if (_avviato) return;
    _avviato = true;
    unawaited(Effetti.primoPianoSblocco(true));
    if (!Effetti.suoni || (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST'))) return;
    final audio = _audio = AudioPlayer();
    try {
      await audio.setSource(AssetSource('suoni/$asset'));
      if (audio != _audio) return;
      _pronto = true;
      await _allinea();
    } catch (_) {
      // La scena prosegue anche se il dispositivo non ha un'uscita audio.
    }
  }

  void primoPiano(bool attivo) {
    _inPrimoPiano = attivo;
    unawaited(_allinea());
  }

  Future<void> _allinea() async {
    final audio = _audio;
    if (audio == null || !_pronto) return;
    try {
      if (!_inPrimoPiano || tempo.isCompleted) {
        await audio.pause();
        return;
      }
      await audio.seek(tempo.duration! * tempo.value);
      if (audio == _audio && _inPrimoPiano && !tempo.isCompleted) await audio.resume();
    } catch (_) {}
  }

  void termina() {
    if (!_avviato) return;
    _avviato = false;
    final audio = _audio;
    _audio = null;
    _pronto = false;
    if (audio != null) unawaited(audio.dispose());
    unawaited(Effetti.primoPianoSblocco(false));
  }
}
