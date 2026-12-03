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
  static const durata = Duration(milliseconds: 10600);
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
  static const durata = SbloccoClassica.durata;
  late final _tempo = AnimationController(vsync: this, duration: durata)
    ..addStatusListener(_stato);
  late final _cielo = CieloSblocco(widget.parole, GraficaVfx.qualita.value);
  // L'implosione ha spazio per le fratture. Dal ritorno della luce,
  // il disco e il titolo riprendono il ritmo della sequenza originale.
  late final _cosmo = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: .277), weight: 4.12),
    TweenSequenceItem(tween: Tween(begin: .277, end: .352), weight: .50),
    TweenSequenceItem(tween: Tween(begin: .352, end: .39), weight: .86),
    TweenSequenceItem(tween: Tween(begin: .39, end: 1), weight: 5.12),
  ]).animate(_tempo);
  late final _trama =
      CurvedAnimation(parent: _cosmo, curve: const Interval(.65, .86));
  AudioPlayer? _audio;
  bool _musicaAbbassata = false;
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
      _musicaAbbassata = true;
      unawaited(Effetti.primoPianoSblocco(true));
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
      _ripristinaMusica();
      setState(() {});
    }
  }

  void _ripristinaMusica() {
    if (!_musicaAbbassata) return;
    _musicaAbbassata = false;
    unawaited(Effetti.primoPianoSblocco(false));
  }

  void _salta() {
    if (!_tempo.isCompleted) _tempo.value = 1;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ripristinaMusica();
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
      body: LayoutBuilder(builder: (context, box) {
        final bordo = MediaQuery.paddingOf(context);
        final h = box.maxHeight - bordo.vertical;
        final r = math.min((box.maxWidth - bordo.horizontal) * .28, h * .215);
        final centro = Offset(
            bordo.left + (box.maxWidth - bordo.horizontal) / 2,
            bordo.top + h * .43);
        return Stack(fit: StackFit.expand, children: [
          AnimatedBuilder(
            animation: _tempo,
            child: Stack(fit: StackFit.expand, children: [
              ExcludeSemantics(
                  child: Image.asset(kImgNebulosa, fit: BoxFit.cover)),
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
                      painter: NascitaOrbe(_cosmo, _cielo, centro, r))),
            ]),
            builder: (_, child) {
              final sec = _tempo.value * durata.inMilliseconds / 1000;
              double fase(double inizio, double fine) => Curves.easeInOut
                  .transform(((sec - inizio) / (fine - inizio)).clamp(0, 1));
              final spinta = fase(.32, 4.12) * (1 - fase(4.12, 5.04));
              final urto = fase(3.35, 4.12) * (1 - fase(4.12, 4.64));
              final tremore = 4.6 * urto;
              final buio = .42 * fase(4.62, 4.95) * (1 - fase(5.05, 5.53));
              return Stack(fit: StackFit.expand, children: [
                Transform.translate(
                    offset: Offset(tremore * math.sin(sec * 61),
                        tremore * .68 * math.sin(sec * 83)),
                    child: Transform.scale(
                        scale: 1 + .38 * spinta,
                        alignment: const Alignment(0, -.14),
                        child: child)),
                if (buio > 0) ...[
                  ColoredBox(color: Colors.black.withValues(alpha: buio)),
                  Positioned.fromRect(
                    rect: Rect.fromCircle(center: centro, radius: 3.8),
                    child: Opacity(opacity: buio, child: const DecoratedBox(
                      key: ValueKey('luce-al-centro'),
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(
                        colors: [Color(0xB6F1DFBE), Color(0x639FA7B2), Color(0x207B8CA1), Color(0x007B8CA1)],
                        stops: [0, .18, .42, 1],
                      )),
                    )),
                  ),
                ],
              ]);
            },
          ),
          if (!finita)
            Positioned(
                top: bordo.top + 8,
                right: bordo.right + 12,
                child: TextButton(
                    onPressed: _salta,
                    child: const Text('Salta animazione',
                        style: TextStyle(color: kTesto)))),
          if (finita)
            Positioned(
                left: bordo.left + 14,
                right: bordo.right + 14,
                top: centro.dy + r * 1.18,
                bottom: bordo.bottom + 4,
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
      }),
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
