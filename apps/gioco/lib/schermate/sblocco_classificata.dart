import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/sonoro_sblocco.dart';
import '../tema.dart';
import '../widget/orbi.dart';
import '../widget/sigillo_stellare.dart';

const _durata = Duration(seconds: 15);
const _giro = 2 * math.pi;
const _colori = [kOroChiaro, kViola, Color(0xFFFF9ACD)];

double faseOrbita(double t, double inizio, double fine) {
  final u = ((t - inizio) / (fine - inizio)).clamp(0.0, 1.0);
  return u * u * (3 - 2 * u);
}

// Il pozzo successivo lascia l'orbita solo dopo l'accensione del precedente.
double _partenza(int g) => 6.85 + 1.55 * g;
double _rinascita(double t, int g) => faseOrbita(t, _partenza(g) + .89, _partenza(g) + 1.52);

/// L'orologio appartiene alla Home. Nessuna rotta intermedia né fotogramma video.
class SbloccoClassificata extends StatefulWidget {
  final String? percorso;
  final ValueChanged<String> concludi;
  final Widget Function(BuildContext, double?, VoidCallback) builder;
  const SbloccoClassificata(
      {super.key, required this.percorso, required this.concludi, required this.builder});
  @override
  State<SbloccoClassificata> createState() => _StatoClassificata();
}

class _StatoClassificata extends State<SbloccoClassificata>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _tempo = AnimationController(vsync: this, duration: _durata)..addStatusListener(_stato);
  late final _sonoro = SonoroSblocco(_tempo, 'orbite_classificata.mp3');
  bool _iniziata = false, _visibile = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final stato = WidgetsBinding.instance.lifecycleState;
    _visibile = stato == null || stato == AppLifecycleState.resumed;
  }

  void _stato(AnimationStatus stato) {
    final percorso = widget.percorso;
    if (stato != AnimationStatus.completed || percorso == null) return;
    _sonoro.termina();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.percorso == percorso) widget.concludi(percorso);
    });
  }

  void _allinea() {
    if (widget.percorso == null || _tempo.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context) || MediaQuery.accessibleNavigationOf(context)) {
      _tempo.value = 1;
      return;
    }
    final attiva = _visibile && TickerMode.of(context) && ModalRoute.isCurrentOf(context) != false;
    if (attiva && !_tempo.isAnimating) {
      _tempo.forward();
      if (!_iniziata) {
        _iniziata = true;
        unawaited(_sonoro.avvia());
      } else {
        _sonoro.primoPiano(true);
      }
    } else if (!attiva && _tempo.isAnimating) {
      _tempo.stop();
      _sonoro.primoPiano(false);
    }
  }

  @override
  void didUpdateWidget(SbloccoClassificata old) {
    super.didUpdateWidget(old);
    if (old.percorso != widget.percorso) {
      _sonoro.termina();
      _tempo.reset();
      _iniziata = false;
      _allinea();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _allinea();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visibile = state == AppLifecycleState.resumed;
    _allinea();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sonoro.termina();
    _tempo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _tempo,
      builder: (context, _) => widget.builder(context,
          widget.percorso == null ? null : _tempo.value * _durata.inSeconds, () => _tempo.value = 1));
}

class OrbeInFormazione extends StatelessWidget {
  final double? tempo;
  final int gruppo;
  final bool evoluta;
  final String scena;
  final Emblema segno;
  final Color colore;
  const OrbeInFormazione(
      {super.key,
      required this.tempo,
      required this.gruppo,
      required this.evoluta,
      required this.scena,
      required this.segno,
      required this.colore});

  @override
  Widget build(BuildContext context) {
    final t = tempo;
    final nuova = t == null ? (evoluta ? 1.0 : 0.0) : _rinascita(t, gruppo);
    if (nuova > 0) {
      return Transform.scale(
          scale: nuova,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: OrbGioca(
                  dimensione: 68,
                  onTap: null,
                  soloSfera: true,
                  simbolo: segno,
                  colore: colore,
                  trama: kImgArte(scena))));
    }
    final globo = MedaglioneHome(lato: 76, scena: scena, segno: segno, colore: colore);
    if (t == null) return Center(child: globo);
    final locale = t - gruppo * .13;
    if (locale < 1.25) {
      final battito = math.sin(math.max(0, locale) / .64 * math.pi);
      return Transform.scale(scale: 1 + .14 * battito * battito, child: Center(child: globo));
    }
    final u = faseOrbita(locale, 1.25, 2.67);
    if (u == 1) return const SizedBox.shrink();
    return Center(
        child: SizedBox.square(
            dimension: 76,
            child: Stack(clipBehavior: Clip.none, children: [
              for (var i = 0; i < 6; i++)
                Transform.translate(
                    offset: Offset.fromDirection(_angolo(i), u * (31 + i % 3 * 6)),
                    child: Transform.rotate(
                        angle: u * (i.isEven ? .39 : -.45),
                        child: Opacity(
                            opacity: 1 - faseOrbita(u, .52, 1),
                            child: ClipPath(clipper: _Spicchio(i), child: globo)))),
            ])));
  }
}

double _angolo(int i) => (i + .5) * _giro / 6 - math.pi / 2;

class _Spicchio extends CustomClipper<Path> {
  final int i;
  const _Spicchio(this.i);
  @override
  Path getClip(Size size) {
    final c = size.center(Offset.zero);
    return Path()
      ..moveTo(c.dx, c.dy)
      ..arcTo(Rect.fromCircle(center: c, radius: size.width), _angolo(i) - _giro / 12, _giro / 6, false)
      ..close();
  }

  @override
  bool shouldReclip(_Spicchio old) => i != old.i;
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

// Posizioni lette al paint dopo il layout. Font grandi, chip su due righe e
// dispositivi stretti spostano insieme sia i pulsanti sia le loro orbite.
class OrbiteClassificate extends CustomPainter {
  final double t;
  final GlobalKey campo, orbe;
  final List<GlobalKey> sedi;
  OrbiteClassificate(this.t, this.campo, this.orbe, this.sedi);

  Offset _orbita(Offset c, double d, double tempo, double fase, double raggio) {
    final a = fase + tempo;
    return c + Offset(math.cos(a), .50 * math.sin(a) - .22 * math.cos(a)) * (d * raggio);
  }

  Offset _buco(Offset c, Offset sede, double d, double tempo, int g) {
    final eta = math.max(0.0, tempo - 4.65 - g * .23);
    final r = .55 * faseOrbita(eta, 0, .85);
    final satellite = _orbita(c, d, eta * 2.35, g * _giro / 3, r);
    final posa = faseOrbita(tempo, _partenza(g), _partenza(g) + .68);
    return Offset.lerp(satellite, sede, posa)! + Offset(math.sin(math.pi * posa) * (g - 1) * d * .14, 0);
  }

  Offset _stella(Offset c, Offset sede, double d, double tempo, int i) {
    final g = i % 3;
    final j = i ~/ 3;
    final inizio = 1.25 + .13 * g;
    final a = _angolo(j % 6) + math.sin(j * 3.2) * .28;
    final scheggia =
        sede + Offset.fromDirection(a, 21 + (26 + j % 4 * 4) * faseOrbita(tempo, inizio, inizio + 1.35));
    final levita = faseOrbita(tempo, inizio + .60 + j % 4 * .07, 3.85 + j % 5 * .09);
    final dt = math.max(0.0, tempo - 3.6);
    final giro = .6 * dt + .72 * dt * dt;
    final r = .48 + (i % 7) * .013;
    // Tre piani inclinati: i flussi scavalcano il nucleo a profondità diverse.
    final theta = i * 2.39996 + giro * (.85 + .15 * g);
    final inclinazione = const [-.52, -.16, .43][g];
    final x = r * d * math.cos(theta), y = r * d * (.38 + g * .065) * math.sin(theta);
    final anello = c +
        Offset(x * math.cos(inclinazione) - y * math.sin(inclinazione),
            x * math.sin(inclinazione) + y * math.cos(inclinazione));
    final lancio = _partenza(g) + .67 + (j ~/ 2) * .021;
    final richiamo = faseOrbita(tempo, lancio, lancio + .45);
    final arrivo = sede + Offset.fromDirection(a + _giro * richiamo, 25 * (1 - richiamo));
    final p = Offset.lerp(scheggia, anello, levita)! +
        Offset(d * .22 * math.sin(levita * math.pi) * math.cos(a), 0);
    return Offset.lerp(p, arrivo, richiamo)! +
        Offset(math.sin(a + richiamo * 3.5) * d * .16, -d * .12) * math.sin(math.pi * richiamo);
  }

  void _luce(Canvas canvas, Offset p, Color col, double r, double alfa) {
    if (alfa <= 0) return;
    final brush = Paint()..color = col.withValues(alpha: .18 * alfa);
    canvas.drawCircle(p, r * 2.7, brush);
    canvas.drawCircle(p, r * 1.25, brush..color = col.withValues(alpha: .84 * alfa));
    canvas.drawCircle(p, r * .60, brush..color = Colors.white.withValues(alpha: alfa));
  }

  void _pozzo(Canvas c, Offset centro, Offset sede, double d, int g) {
    final inizio = 4.65 + .23 * g;
    final vita = faseOrbita(t, inizio, inizio + .55) * (1 - _rinascita(t, g));
    if (vita <= 0) return;
    final p = _buco(centro, sede, d, t, g);
    final col = _colori[g];
    final r = d * .057 * vita;
    final cerchio = Rect.fromCircle(center: p, radius: 1.64 * r);
    c.drawOval(
        cerchio,
        Paint()
          ..shader = RadialGradient(
              colors: [const Color(0xFF030313), Colors.black, col, col.withValues(alpha: 0)],
              stops: const [0, .55, .63, 1]).createShader(cerchio));
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(-.43 + .26 * math.sin(t * 3 + g));
    c.scale(1, .34);
    for (var k = 0; k < 5; k++) {
      final anello = Rect.fromCircle(center: Offset.zero, radius: r * (1.23 + k * .20));
      c.drawArc(
          anello,
          t * (2.8 + k * .15) + k * 2,
          4.4,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 * vita
            ..color = Color.lerp(col, Colors.white, .5)!.withValues(alpha: .9 - k * .13));
    }
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final area = campo.currentContext?.findRenderObject() as RenderBox?;
    final centrale = orbe.currentContext?.findRenderObject() as RenderBox?;
    if (area == null || centrale == null || !centrale.hasSize) return;
    Offset centroDi(RenderBox b) => b.localToGlobal(b.size.center(Offset.zero), ancestor: area);
    final c = centroDi(centrale);
    final d = centrale.size.height / 1.12;
    final posizioni = <Offset>[];
    for (final k in sedi) {
      final b = k.currentContext?.findRenderObject() as RenderBox?;
      if (b == null || !b.hasSize) return;
      posizioni.add(centroDi(b));
    }
    final penna = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 96; i++) {
      final g = i % 3, j = i ~/ 3;
      final sede = posizioni[g], col = _colori[g];
      final start = 1.71 + g * .13 + j % 4 * .045;
      final fine = _partenza(g) + 1.12 + (j ~/ 2) * .021;
      final luce = faseOrbita(t, start, start + .4) * (1 - faseOrbita(t, fine - .13, fine));
      if (luce <= 0) continue;
      final p = _stella(c, sede, d, t, i);
      final scia = Path()..moveTo(p.dx, p.dy);
      for (var h = 1; h <= 5; h++) {
        final q = _stella(c, sede, d, t - h * .014, i);
        scia.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(
          scia,
          penna
            ..strokeWidth = .9 + j % 3 * .32
            ..color = col.withValues(alpha: luce * .55));
      _luce(canvas, p, col, 1.05 + j % 4 * .45, luce);
    }
    for (var g = 0; g < 3; g++) {
      _pozzo(canvas, c, posizioni[g], d, g);
    }
    // La scritta occupa il 76% del diametro e rimane nel disco a qualsiasi risoluzione.
    if (t >= 11.4 && t < 14.8) {
      for (var i = 0; i < _titolo.length; i++) {
        final g = i % 3, ritardo = i % 11 * .019;
        final sede = posizioni[g] + Offset.fromDirection(i * 2.39996, 27);
        final s = faseOrbita(t, 11.4 + ritardo, 12.52 + ritardo);
        final ritorno = faseOrbita(t, 13.42 + ritardo, 14.55 + ritardo);
        final parola = s * (1 - ritorno);
        final punto = c + (_titolo[i] - const Offset(0, 5.5)) * (d * .0135);
        final p =
            Offset.lerp(sede, punto, parola)! + Offset(d * .16 * math.sin(i), 0) * math.sin(math.pi * parola);
        _luce(canvas, p, Color.lerp(_colori[g], kOroChiaro, parola)!, d * .006,
            faseOrbita(t, 11.4 + ritardo, 11.75 + ritardo) * (1 - ritorno));
      }
    }
  }

  @override
  bool shouldRepaint(OrbiteClassificate old) => t != old.t || old.campo != campo;
}
