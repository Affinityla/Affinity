import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:math' as math;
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
  static final bool _prova = !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  static final _voci = List<AudioPlayer?>.filled(2, null);
  static int _voce = 0;
  static final _varianti = <String, int>{};
  static final _casuale = math.Random();
  static AudioPlayer? _calma, _calda;
  static Future<void> _operazioneMusica = Future.value();
  static double _mix = 0, _obiettivo = 0;
  static int _transizione = 0;
  static bool _visibile = true;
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
      var file = nome;
      if (const {'freddo', 'vicino', 'tocco'}.contains(nome)) {
        final precedente = _varianti[nome];
        final indice = precedente == null ? 0 : (precedente + 1 + _casuale.nextInt(2)) % 3;
        _varianti[nome] = indice;
        if (indice != 0) file = '${nome}_${indice + 1}';
      }
      final i = _voce++ % _voci.length;
      final player = _voci[i] ??= AudioPlayer();
      await player.stop();
      if (suoni) await player.play(AssetSource('suoni/$file.mp3'), volume: .7);
    } catch (_) {}
  }

  static Future<void> avviaMusica() {
    if (!musica || _prova) return Future.value();
    return _operazioneMusica = _operazioneMusica.then((_) async {
      if (!musica || _musicaAccesa) return;
      final calma = _calma ??= AudioPlayer(), calda = _calda ??= AudioPlayer();
      try {
        _ciclo ??= AppLifecycleListener(
          onHide: () => _visibilita(false),
          onShow: () => _visibilita(true),
        );
        await Future.wait([calma.setReleaseMode(ReleaseMode.loop), calda.setReleaseMode(ReleaseMode.loop)]);
        await Future.wait([
          calma.setSource(AssetSource('suoni/musica_calma.mp3')),
          calda.setSource(AssetSource('suoni/musica_calda.mp3')),
        ]);
        if (!musica) return;
        _mix = _obiettivo;
        await _volumi();
        _musicaAccesa = true;
        if (_visibile) await Future.wait([calma.resume(), calda.resume()]);
      } catch (_) {
        _musicaAccesa = false;
        try { await Future.wait([calma.stop(), calda.stop()]); } catch (_) {}
      }
    });
  }

  static void _visibilita(bool visibile) {
    _visibile = visibile;
    _operazioneMusica = _operazioneMusica.then((_) async {
      if (!_musicaAccesa) return;
      try {
        for (final player in [_calma!, _calda!]) {
          if (_visibile && musica) { await player.resume(); } else { await player.pause(); }
        }
      } catch (_) {}
    });
  }

  static Future<void> fermaMusica() {
    ++_transizione;
    return _operazioneMusica = _operazioneMusica.then((_) async {
      _musicaAccesa = false;
      try { await _calma?.stop(); await _calda?.stop(); } catch (_) {}
    });
  }

  static Future<void> _volumi() => Future.wait([
    _calma!.setVolume(_sbloccoInPrimoPiano ? 0 : .58 * (1 - .20 * _mix)),
    _calda!.setVolume(_sbloccoInPrimoPiano ? 0 : .49 * _mix),
  ]);

  static Future<void> primoPianoSblocco(bool attivo) async {
    _sbloccoInPrimoPiano = attivo;
    if (_musicaAccesa) {
      try { await _volumi(); } catch (_) {}
    }
  }

  static Future<void> vicinanza(double pct) async {
    final caldo = ((pct - 20) / 70).clamp(0.0, 1.0);
    if (_obiettivo == caldo) return;
    _obiettivo = caldo;
    final id = ++_transizione;
    if (!_musicaAccesa) return;
    final prima = _mix;
    try {
      for (var passo = 1; passo <= 12; passo++) {
        if (id != _transizione || !_musicaAccesa || !musica) return;
        final t = passo / 12;
        _mix = prima + (caldo - prima) * t * t * (3 - 2 * t);
        await _volumi();
        if (passo < 12) await Future<void>.delayed(const Duration(milliseconds: 60));
      }
    } catch (_) {}
  }
}
