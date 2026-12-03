import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Idea 96 e 76: suoni, vibrazioni e musica ambient, ognuno disattivabile dal profilo.
/// La musica ha due strati (calmo e caldo): più ti avvicini alla parola, più si sente quello caldo.
class Effetti {
  static SharedPreferences? _p;
  static bool suoni = true, vibrazioni = true, musica = false;

  /// Nelle prove automatiche non c'è audio.
  static final bool _prova = Platform.environment.containsKey('FLUTTER_TEST');

  static AudioPlayer? _sfx, _calma, _calda;
  static bool _musicaAccesa = false, _sbloccoInPrimoPiano = false;
  static AppLifecycleListener? _ciclo;

  static void carica(SharedPreferences p) {
    _p = p;
    suoni = p.getBool('affinity-suoni') ?? true;
    vibrazioni = p.getBool('affinity-vibrazioni') ?? true;
    musica = p.getBool('affinity-musica') ?? false;
  }

  static Future<void> imposta({bool? suoni, bool? vibrazioni, bool? musica}) async {
    if (suoni != null) Effetti.suoni = suoni;
    if (vibrazioni != null) Effetti.vibrazioni = vibrazioni;
    if (musica != null) {
      Effetti.musica = musica;
      musica ? await avviaMusica() : await fermaMusica();
    }
    await _p?.setBool('affinity-suoni', Effetti.suoni);
    await _p?.setBool('affinity-vibrazioni', Effetti.vibrazioni);
    await _p?.setBool('affinity-musica', Effetti.musica);
  }

  /// forza: 0 selezione, 1 leggera, 2 media, 3 forte.
  static void vibra([int forza = 2]) {
    if (!vibrazioni) return;
    switch (forza) {
      case 0:
        HapticFeedback.selectionClick();
      case 1:
        HapticFeedback.lightImpact();
      case 3:
        HapticFeedback.heavyImpact();
      default:
        HapticFeedback.mediumImpact();
    }
  }

  /// Nomi: tocco, freddo, vicino, trovata, moneta, persa.
  static Future<void> suono(String nome) async {
    if (!suoni || _prova) return;
    try {
      _sfx ??= AudioPlayer()..setReleaseMode(ReleaseMode.stop);
      await _sfx!.stop();
      await _sfx!.play(AssetSource('suoni/$nome.mp3'), volume: .7);
    } catch (_) {}
  }

  static Future<void> avviaMusica() async {
    if (!musica || _prova || _musicaAccesa) return;
    try {
      _calma ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      _calda ??= AudioPlayer()..setReleaseMode(ReleaseMode.loop);
      await _calma!.play(AssetSource('suoni/musica_calma.mp3'), volume: _sbloccoInPrimoPiano ? 0 : .35);
      await _calda!.play(AssetSource('suoni/musica_calda.mp3'), volume: 0);
      _musicaAccesa = true;
      // fuori dall'app la musica si ferma, al ritorno riparte
      _ciclo ??= AppLifecycleListener(
        onHide: () {
          _calma?.pause();
          _calda?.pause();
        },
        onShow: () {
          if (_musicaAccesa) {
            _calma?.resume();
            _calda?.resume();
          }
        },
      );
    } catch (_) {}
  }

  static Future<void> fermaMusica() async {
    _musicaAccesa = false;
    try {
      await _calma?.stop();
      await _calda?.stop();
    } catch (_) {}
  }

  /// Il silenzio tra impatto e buco nero fa parte della colonna sonora.
  static Future<void> primoPianoSblocco(bool attivo) async {
    _sbloccoInPrimoPiano = attivo;
    await vicinanza(0);
  }

  /// Da chiamare dopo ogni tentativo con la percentuale migliore (0-100).
  static Future<void> vicinanza(double pct) async {
    if (!_musicaAccesa) return;
    final caldo = ((pct - 20) / 70).clamp(0.0, 1.0);
    try {
      await _calma!.setVolume(_sbloccoInPrimoPiano ? 0 : .35 * (1 - caldo * .7));
      await _calda!.setVolume(_sbloccoInPrimoPiano ? 0 : .4 * caldo);
    } catch (_) {}
  }
}
