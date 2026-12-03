import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../servizi/effetti.dart';
import '../servizi/qualita_vfx.dart';
import '../tema.dart';
import '../widget/nascita_orbe.dart';

/// La partita mostra questa scena dopo aver registrato la decima soluzione.
class SbloccoClassica extends StatefulWidget {
  final List<String> parole;
  final VoidCallback onCerca, onHome, onRiepilogo;

  const SbloccoClassica(
      {super.key,
      required this.parole,
      required this.onCerca,
      required this.onHome,
      required this.onRiepilogo});

  @override
  State<SbloccoClassica> createState() => _SbloccoClassicaState();
}

class _SbloccoClassicaState extends State<SbloccoClassica>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const durata = Duration(milliseconds: 8400);
  late final _tempo = AnimationController(vsync: this, duration: durata)
    ..addStatusListener(_stato);
  late final _cielo = CieloSblocco(widget.parole, GraficaVfx.qualita.value);
  late final _trama =
      CurvedAnimation(parent: _tempo, curve: const Interval(.65, .86));
  AudioPlayer? _audio;
  bool _pronta = false, _avviata = false, _attiva = true, _ridotta = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ridotta = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    if (_ridotta) {
      _salta();
    } else if (!_avviata && !_tempo.isCompleted) {
      _avviata = true;
      _tempo.forward();
      if (Effetti.suoni && !Platform.environment.containsKey('FLUTTER_TEST')) {
        unawaited(_preparaAudio());
      }
    }
  }

  Future<void> _preparaAudio() async {
    final audio = _audio = AudioPlayer();
    try {
      await audio.setSource(AssetSource('suoni/nascita_orbe.mp3'));
      if (!mounted || _tempo.isCompleted) return;
      _pronta = true;
      await _sincronizzaAudio();
    } catch (_) {
      // La timeline visiva procede anche su dispositivi privi di audio.
    }
  }

  Future<void> _sincronizzaAudio() async {
    final audio = _audio;
    if (audio == null || !_pronta) return;
    try {
      if (!_attiva || _tempo.isCompleted) {
        await audio.pause();
        return;
      }
      await audio.seek(durata * _tempo.value);
      if (mounted && _attiva && !_tempo.isCompleted) await audio.resume();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _attiva = state == AppLifecycleState.resumed;
    if (_tempo.isCompleted) return;
    if (_attiva) {
      _tempo.forward();
    } else {
      _tempo.stop();
    }
    unawaited(_sincronizzaAudio());
  }

  void _stato(AnimationStatus stato) {
    if (stato == AnimationStatus.completed) {
      unawaited(_sincronizzaAudio());
      setState(() {});
    }
  }

  void _salta() {
    if (!_tempo.isCompleted) _tempo.value = 1;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _trama.dispose();
    _tempo.dispose();
    _audio?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final finita = _tempo.isCompleted;
    final scena = Scaffold(
      backgroundColor: kInchiostro,
      body: Stack(fit: StackFit.expand, children: [
        ExcludeSemantics(child: Image.asset(kImgNebulosa, fit: BoxFit.cover)),
        const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
              Color(0xB207081A),
              Color(0x79100D27),
              Color(0xED060916)
            ]))),
        SafeArea(child: LayoutBuilder(builder: (context, box) {
          final r = math.min(box.maxWidth * .28, box.maxHeight * .215);
          final centro = Offset(box.maxWidth / 2, box.maxHeight * .43);
          return Stack(fit: StackFit.expand, children: [
            Positioned.fromRect(
                rect: Rect.fromCircle(center: centro, radius: r),
                child: FadeTransition(
                    opacity: _trama,
                    child: ClipOval(
                        child: Image.asset(
                            Aspetto.orbe == kImgSfondo
                                ? kImgArte('osservatorio')
                                : Aspetto.orbe,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true)))),
            RepaintBoundary(
                child: CustomPaint(
                    painter: NascitaOrbe(_tempo, _cielo, centro, r))),
            if (!finita)
              Positioned(
                  top: 8,
                  right: 12,
                  child: TextButton(
                      onPressed: _salta,
                      child: const Text('Salta animazione',
                          style: TextStyle(color: kTesto)))),
            if (finita)
              Positioned(
                  left: 14,
                  right: 14,
                  top: centro.dy + r * 1.18,
                  bottom: 4,
                  child: SingleChildScrollView(
                      child: Column(children: [
                    Semantics(
                        header: true,
                        liveRegion: true,
                        label: 'Classica 1v1 sbloccata',
                        child: ExcludeSemantics(
                            child: Text('Duelli online sbloccati',
                                textAlign: TextAlign.center,
                                style: serif(25, spacing: 0)))),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: PulsanteOro('Cerca un avversario',
                            onTap: widget.onCerca)),
                    Wrap(alignment: WrapAlignment.center, children: [
                      TextButton(
                          onPressed: widget.onRiepilogo,
                          child: const Text('Riepilogo partita')),
                      TextButton(
                          onPressed: widget.onHome,
                          child: const Text('Torna alla Home')),
                    ]),
                  ]))),
          ]);
        })),
      ]),
    );
    if (!_ridotta) return scena;
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 180),
      tween: Tween(begin: 0, end: 1),
      child: scena,
      builder: (_, opacita, child) => Opacity(opacity: opacita, child: child),
    );
  }
}
