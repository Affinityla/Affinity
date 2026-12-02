import 'dart:async';
import 'package:flutter/widgets.dart';
import 'qualita_vfx.dart';

/// Un solo orologio per tutte le animazioni d'ambiente (cielo, orbe, ritratti vivi, cornici, aure, stemmi).
///
/// Prima ognuna aveva il suo AnimationController e si ridisegnava a ogni fotogramma dello schermo:
/// sugli iPhone ProMotion sono 120 volte al secondo, e il telefono scaldava. Adesso battono tutte insieme
/// a 30 fotogrammi al secondo (60 con grafica Ultra o Cinematic), e si fermano del tutto quando l'app
/// non è in primo piano.
class Ritmo with WidgetsBindingObserver {
  Ritmo._();
  static final _io = Ritmo._();
  static final _ascoltatori = <VoidCallback>[];
  static final _orologio = Stopwatch()..start();
  static Timer? _timer;
  static int _fpsAttivi = 0;
  static bool _inPrimoPiano = true, _pronto = false;

  static double get secondi => _orologio.elapsedMicroseconds / 1e6;

  static int get fps => switch (GraficaVfx.qualita.value) { QualitaVfx.ultra || QualitaVfx.cinematic => 60, _ => 30 };

  static void aggiungi(VoidCallback f) {
    _ascoltatori.add(f);
    _aggiorna();
  }

  static void togli(VoidCallback f) {
    _ascoltatori.remove(f);
    _aggiorna();
  }

  static void _aggiorna() {
    if (!_pronto) {
      _pronto = true;
      WidgetsBinding.instance.addObserver(_io);
      GraficaVfx.qualita.addListener(_aggiorna);
    }
    final serve = _ascoltatori.isNotEmpty && _inPrimoPiano;
    if (!serve || _fpsAttivi != fps) {
      _timer?.cancel();
      _timer = null;
    }
    if (serve && _timer == null) {
      _fpsAttivi = fps;
      _timer = Timer.periodic(Duration(microseconds: 1000000 ~/ _fpsAttivi), (_) {
        for (final f in List.of(_ascoltatori)) {
          f();
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState stato) {
    _inPrimoPiano = stato == AppLifecycleState.resumed;
    _aggiorna();
  }
}

/// Un'animazione ciclica che batte col [Ritmo]. Si usa al posto di un AnimationController che gira
/// all'infinito: ha gli stessi metodi usati qui (repeat, stop, dispose, isAnimating, duration).
class CicloRitmo extends Animation<double> {
  double _durata;
  bool _avantiIndietro = false, _fermo = false, _registrato = false;
  double _valoreFermo = 0;
  final _miei = <VoidCallback>[];

  CicloRitmo(double secondi) : _durata = secondi;

  set duration(Duration? d) {
    if (d != null && d.inMicroseconds > 0) _durata = d.inMicroseconds / 1e6;
  }

  bool get isAnimating => !_fermo;

  void repeat({bool reverse = false}) {
    _avantiIndietro = reverse;
    _fermo = false;
    _sincronizza();
  }

  void stop() {
    _valoreFermo = value;
    _fermo = true;
    _sincronizza();
  }

  void dispose() {
    _miei.clear();
    _sincronizza();
  }

  @override
  double get value {
    if (_fermo) return _valoreFermo;
    // con avanti e indietro un ciclo completo dura il doppio, come AnimationController.repeat(reverse: true)
    final giro = _avantiIndietro ? _durata * 2 : _durata;
    final v = (Ritmo.secondi / giro) % 1;
    return _avantiIndietro ? 1 - (2 * v - 1).abs() : v;
  }

  @override
  AnimationStatus get status => AnimationStatus.forward;

  void _batti() {
    for (final f in List.of(_miei)) {
      f();
    }
  }

  void _sincronizza() {
    final serve = _miei.isNotEmpty && !_fermo;
    if (serve && !_registrato) {
      Ritmo.aggiungi(_batti);
      _registrato = true;
    } else if (!serve && _registrato) {
      Ritmo.togli(_batti);
      _registrato = false;
    }
  }

  @override
  void addListener(VoidCallback listener) {
    _miei.add(listener);
    _sincronizza();
  }

  @override
  void removeListener(VoidCallback listener) {
    _miei.remove(listener);
    _sincronizza();
  }

  @override
  void addStatusListener(AnimationStatusListener listener) {}

  @override
  void removeStatusListener(AnimationStatusListener listener) {}
}
