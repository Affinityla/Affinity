import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../servizi/dati.dart';
import '../servizi/sonoro_sblocco.dart';
import '../widget/sigillo_stellare.dart';
import '../tema.dart';
import '../widget/orbi.dart';

Future<void> mostraSbloccoClassificata(BuildContext context, Gioco gioco) async {
  final percorso = gioco.scenaClassificataInAttesa;
  if (percorso == null || ModalRoute.of(context)?.isCurrent != true) return;
  // push rende subito non corrente la rotta chiamante, anche con due sync simultanee.
  final vista = await Navigator.of(context).push<bool>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => const SbloccoClassificata(),
  ));
  if (vista == true) await gioco.concludiScenaClassificata(percorso);
}

const _colori = [kOroChiaro, kViola, Color(0xFFFF9ACD)];
const _icone = [Emblema.arena, Emblema.atlante, Emblema.festa];
const _trame = ['anfiteatro', 'atlante', 'lanterne'];
const _durata = Duration(seconds: 15);
const _giro = math.pi * 2;

double _fase(double t, double a, double b) {
  final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

class SbloccoClassificata extends StatefulWidget {
  const SbloccoClassificata({super.key});
  @override
  State<SbloccoClassificata> createState() => _StatoClassificata();
}

class _StatoClassificata extends State<SbloccoClassificata>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _tempo = AnimationController(vsync: this, duration: _durata)
    ..addStatusListener((stato) {
      if (stato == AnimationStatus.completed) _sonoro.termina();
    });
  bool _avviata = false;
  late final SonoroSblocco _sonoro = SonoroSblocco(_tempo, 'orbite_classificata.mp3');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || MediaQuery.accessibleNavigationOf(context)) {
      _tempo.value = 1;
    } else if (!_avviata && !_tempo.isCompleted) {
      _avviata = true;
      _tempo.forward();
      unawaited(_sonoro.avvia());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_tempo.isCompleted) return;
    if (state == AppLifecycleState.resumed) {
      _tempo.forward();
    } else {
      _tempo.stop();
    }
    _sonoro.primoPiano(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sonoro.termina();
    _tempo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: kInchiostro,
        body: Stack(fit: StackFit.expand, children: [
          Image.asset(kImgNebulosa, fit: BoxFit.cover),
          const DecoratedBox(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xA8040718), Color(0x92090B22), Color(0xE8080919)]))),
          SafeArea(child: LayoutBuilder(builder: (context, limiti) {
            final size = limiti.biggest;
            final centro = Offset(size.width / 2, size.height * .36);
            final sedi = [
              for (final x in [.17, .50, .83]) Offset(size.width * x, size.height * .67)
            ];
            final d = math.min(size.width * .224, size.height * .16);
            Widget sfera(Offset p, double diametro, int? gruppo, {bool iniziale = false}) {
              if (iniziale && gruppo != null)
                return Positioned(
                    left: p.dx - diametro / 2,
                    top: p.dy - diametro / 2,
                    child: MedaglioneHome(
                        lato: diametro,
                        scena: _trame[gruppo],
                        segno: _icone[gruppo],
                        colore: _colori[gruppo]));
              return Positioned(
                  left: p.dx - diametro * .75,
                  top: p.dy - diametro * .56,
                  child: IgnorePointer(
                      child: ExcludeSemantics(
                          child: OrbGioca(
                    dimensione: diametro,
                    onTap: null,
                    soloSfera: true,
                    colore: gruppo == null ? null : _colori[gruppo],
                    simbolo: gruppo == null ? null : _icone[gruppo],
                    trama: gruppo == null && Aspetto.orbe != kImgSfondo
                        ? Aspetto.orbe
                        : kImgArte(gruppo == null ? 'osservatorio' : _trame[gruppo]),
                  ))));
            }

            return AnimatedBuilder(
                animation: _tempo,
                builder: (context, _) {
                  final t = _tempo.value * _durata.inSeconds;
                  final fine = _tempo.isCompleted;
                  return Stack(fit: StackFit.expand, children: [
                    sfera(
                        centro,
                        d * (1.45 - .45 * _fase(t, 7.5, 10.8) + .09 * math.sin(math.pi * _fase(t, 5.8, 8.3))),
                        null),
                    for (var g = 0; g < 3; g++) ...[
                      if (t < 2.25)
                        sfera(
                            sedi[g],
                            d *
                                .78 *
                                (1 - _fase(t, 1.64, 2.25)) *
                                (1 + .21 * math.pow(math.sin(math.pi * t / .82), 2)),
                            g,
                            iniziale: true),
                      if (t > 8.05 + g * .92) sfera(sedi[g], d * _fase(t, 8.05 + g * .92, 9.15 + g * .92), g),
                    ],
                    IgnorePointer(child: CustomPaint(painter: _StelleClassificate(t, centro, sedi, d))),
                    if (!fine)
                      Positioned(
                          top: 6,
                          right: 12,
                          child: TextButton(
                              onPressed: () => _tempo.value = 1,
                              child: const Text('Salta', style: TextStyle(color: kTesto)))),
                    if (fine) ...[
                      Align(
                          alignment: const Alignment(0, -.77),
                          child: Text('Classificata 1v1', textAlign: TextAlign.center, style: serif(32))),
                      Align(
                          alignment: const Alignment(0, .87),
                          child: PulsanteOro('Continua', onTap: () {
                            if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context, true);
                          })),
                    ],
                  ]);
                });
          })),
        ]),
      ));
}

// Punti di luce del titolo. Le stesse stelle partono dagli orbi e vi rientrano.
const _glifi = {
  'C': ['0111', '1000', '1000', '1000', '0111'],
  'L': ['100', '100', '100', '100', '111'],
  'A': ['0110', '1001', '1111', '1001', '1001'],
  'S': ['0111', '1000', '0110', '0001', '1110'],
  'I': ['111', '010', '010', '010', '111'],
  'F': ['1111', '1000', '1110', '1000', '1000'],
  'T': ['11111', '00100', '00100', '00100', '00100'],
  '1': ['010', '110', '010', '010', '111'],
  'V': ['10001', '10001', '01010', '01010', '00100'],
};

List<Offset> _lettere(String scritta, double y) {
  final punti = <Offset>[];
  var x = 0;
  for (final c in scritta.split('')) {
    final righe = _glifi[c]!;
    for (var r = 0; r < righe.length; r++) {
      for (var i = 0; i < righe[r].length; i++) {
        if (righe[r][i] == '1') punti.add(Offset((x + i).toDouble(), y + r));
      }
    }
    x += righe.first.length + 1;
  }
  return [for (final p in punti) p - Offset((x - 2) / 2, 0)];
}

final _titolo = [..._lettere('CLASSIFICATA', 0), ..._lettere('1V1', 7)];

class _StelleClassificate extends CustomPainter {
  final double t, d;
  final Offset centro;
  final List<Offset> sedi;
  _StelleClassificate(this.t, this.centro, this.sedi, this.d);

  Offset _orbita(double tempo, int i) {
    final dt = math.max(0.0, tempo - 3.65);
    final angolo = i * 2.39996 + .68 * dt + .35 * dt * dt * dt;
    final r = d * (.77 + .36 * ((i * 17) % 31) / 31);
    final chiudi = 1 - _fase(tempo, 6 + (i ~/ 2) * .083, 6.62 + (i ~/ 2) * .083);
    return centro +
        Offset(r * math.cos(angolo),
                r * (.40 + (i % 5) * .038) * math.sin(angolo) - .21 * r * math.cos(angolo)) *
            chiudi;
  }

  Offset _scheggia(double tempo, int i) {
    final sede = sedi[i % 3];
    final a = i * 2.39996;
    final frammento = sede + Offset.fromDirection(a, d * (.28 + i % 7 * .09)) * _fase(tempo, 2.18, 2.78);
    final v = _fase(tempo, 2.72 + (i % 5) * .06, 4.12 + (i % 5) * .06);
    return Offset.lerp(frammento, _orbita(tempo, i), v)! +
        Offset(math.sin(math.pi * v) * math.cos(a) * d * .66, 0);
  }

  void _astro(Canvas c, Offset p, Color colore, double r, double luce) {
    if (luce <= 0 || r <= 0) return;
    final pennello = Paint()..color = colore.withValues(alpha: .16 * luce);
    c.drawCircle(p, r * 2.9, pennello);
    c.drawCircle(p, r * 1.25, pennello..color = colore.withValues(alpha: .85 * luce));
    c.drawCircle(p, r * .63, pennello..color = Colors.white.withValues(alpha: luce));
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (var g = 0; g < 3; g++) {
      final sede = sedi[g];
      final arrivo = 7.85 + .92 * g;
      final r = d * .27 * _fase(t, 2.28, 4.0) * (1 - _fase(t, arrivo + .20, arrivo + .98));
      if (r > .5) {
        final bagliore = Rect.fromCircle(center: sede, radius: r * 1.75);
        canvas.drawOval(
            bagliore,
            Paint()
              ..shader = RadialGradient(colors: [
                Colors.black,
                const Color(0xFF03030D),
                _colori[g],
                _colori[g].withValues(alpha: .0)
              ], stops: const [
                0,
                .49,
                .56,
                1
              ]).createShader(bagliore));
        canvas.save();
        canvas.translate(sede.dx, sede.dy);
        canvas.rotate(-.27);
        canvas.scale(1, .32);
        canvas.drawCircle(
            Offset.zero,
            r * 1.56,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = _colori[g].withValues(alpha: .85));
        for (var filo = 0; filo < 5; filo++) {
          final anello = r * (1.07 + filo * .16);
          canvas.drawArc(
              Rect.fromCircle(center: Offset.zero, radius: anello),
              t * (1.5 + filo * .13) + filo * 2.4,
              1.8 + .17 * filo,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.2
                ..color = Color.lerp(_colori[g], Colors.white, .48)!.withValues(alpha: .8 - .1 * filo));
        }
        canvas.restore();
      }
      final esplosione = _fase(t, 2.19, 2.89);
      if (esplosione > 0 && esplosione < 1) {
        canvas.drawCircle(
            sede,
            d * .75 * esplosione,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2 * (1 - esplosione)
              ..color = _colori[g].withValues(alpha: 1 - esplosione));
      }
    }
    if (t >= 2.18 && t < 8.0) {
      for (var i = 0; i < 36; i++) {
        final p = _scheggia(t, i);
        final luce = 1 - _fase(t, 6.49 + (i ~/ 2) * .083, 6.62 + (i ~/ 2) * .083);
        final colore = _colori[i % 3];
        final scia = Path()..moveTo(p.dx, p.dy);
        for (var j = 1; j <= 5; j++) {
          final q = _scheggia(math.max(2.18, t - j * .019), i);
          scia.lineTo(q.dx, q.dy);
        }
        canvas.drawPath(
            scia,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = colore.withValues(alpha: luce * .77));
        _astro(canvas, p, colore, d * (.019 + i % 4 * .005), luce);
      }
    }
    for (var i = 0; i < _titolo.length; i++) {
      final g = i % 3;
      final sede = sedi[g];
      final a = i * 2.39996;
      final bordo = sede + Offset.fromDirection(a + t * .23, d * (.37 + (i % 4) * .032));
      final ritardo = (i % 17) / 17 * .27;
      final via = 8.06 + .92 * g + ritardo;
      if (t < via) continue;
      final viaggio = _fase(t, via, via + .70);
      final punto = _titolo[i] * math.min(size.width * .0154, size.height * .018) +
          Offset(size.width / 2, size.height * .42);
      final parola =
          _fase(t, 11.02 + ritardo, 12.22 + ritardo) * (1 - _fase(t, 13.65 + ritardo, 14.66 + ritardo));
      final p = Offset.lerp(Offset.lerp(centro, bordo, viaggio)!, punto, parola)! +
          Offset.fromDirection(a + viaggio * _giro, d * .39 * math.sin(math.pi * viaggio)) +
          Offset.fromDirection(a, d * .22 * math.sin(parola * math.pi));
      final luce = (1 - viaggio) * _fase(t, via, via + .10) + viaggio * (.22 + .78 * parola);
      _astro(canvas, p, Color.lerp(_colori[g], kOroChiaro, parola * .81)!, d * (.010 + .008 * parola), luce);
    }
  }

  @override
  bool shouldRepaint(_StelleClassificate old) => old.t != t || old.centro != centro || old.d != d;
}
