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

// Il fuoco si posa sulla parola alla nota di arpa della partitura.
double fuocoSulTitolo(double t) => faseOrbita(t, 12.39, 13.64);

// Posizioni lette al paint dopo il layout. Font grandi, chip su due righe e
// dispositivi stretti spostano insieme sia i pulsanti sia le loro orbite.
class OrbiteClassificate extends CustomPainter {
  final double t;
  final GlobalKey campo, orbe, titolo;
  final List<GlobalKey> sedi;
  OrbiteClassificate(this.t, this.campo, this.orbe, this.sedi, this.titolo);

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
    if (t < 11.4 || t >= 14.8) return;
    final testo = titolo.currentContext?.findRenderObject() as RenderBox?;
    if (testo == null || !testo.hasSize) return;
    final nucleo = centroDi(testo);
    for (var g = 0; g < 3; g++) {
      final sede = posizioni[g] + Offset.fromDirection(-math.pi / 2 + .31 * (g - 1), 27);
      Offset traiettoria(double tempo) {
        final salita = faseOrbita(tempo, 11.4 + .045 * g, 12.13 + .025 * g);
        final ritorno = faseOrbita(tempo, 13.72 + .08 * g, 14.50 + .08 * g);
        final volo = salita * (1 - ritorno);
        return Offset.lerp(sede, nucleo, volo)! + Offset.fromDirection(
          (g - 1) * 2.12 + 2.1 * volo, d * .20 * math.sin(math.pi * volo));
      }
      final p = traiettoria(t);
      final scia = Path()..moveTo(p.dx, p.dy);
      for (var h = 1; h <= 6; h++) {
        final q = traiettoria(t - h * .017);
        scia.lineTo(q.dx, q.dy);
      }
      final salita = faseOrbita(t, 11.4 + .045 * g, 11.85 + .045 * g);
      final luce = salita * (1 - faseOrbita(t, 12.12, 12.27) + faseOrbita(t, 13.74, 13.94)) *
          (1 - faseOrbita(t, 14.32 + .06 * g, 14.63 + .06 * g));
      canvas.drawPath(scia, penna..strokeWidth = 1.6..color = _colori[g].withValues(alpha: .64 * luce));
      _luce(canvas, p, _colori[g], 2.25, luce);
    }
    // Dentro il disco: contrazione, un punto fermo, poi l'onda supera il testo.
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: d * .49)));
    final contrazione = faseOrbita(t, 11.66, 12.18);
    final rilascio = faseOrbita(t, 12.36, 13.32);
    final fuoco = fuocoSulTitolo(t);
    final intensita = contrazione * (1 - faseOrbita(t, 12.55, 13.35));
    if (intensita > 0) {
      final impulso = math.sin(math.pi * rilascio);
      final r = d * (.013 + .13 * impulso);
      final alone = Rect.fromCircle(center: nucleo, radius: r);
      canvas.drawOval(alone, Paint()..shader = RadialGradient(colors: [
        Colors.white.withValues(alpha: .87 * intensita),
        kOroChiaro.withValues(alpha: .53 * intensita),
        const Color(0x00FFAA58),
      ], stops: const [0, .16, 1]).createShader(alone));
      if (impulso > 0) {
        final bagliore = Rect.fromCenter(center: nucleo, width: d * .90 * impulso, height: d * .019);
        canvas.drawOval(bagliore, Paint()..shader = RadialGradient(colors: [
          Colors.white.withValues(alpha: .85 * intensita), const Color(0x00FFE4A9),
        ]).createShader(Rect.fromCircle(center: nucleo, radius: bagliore.width / 2)));
      }
    }
    final onda = faseOrbita(t, 12.37, 13.51);
    if (onda > 0 && onda < 1) {
      final r = d * (.018 + .54 * math.sqrt(onda));
      final anello = Rect.fromCircle(center: nucleo, radius: r);
      canvas.drawCircle(nucleo, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.1 + 1.4 * (1 - onda)
        ..shader = SweepGradient(colors: [kOroChiaro, kViola, kOroChiaro]
          .map((col) => col.withValues(alpha: .53 * (1 - onda))).toList()).createShader(anello));
      for (var i = 0; i < 32; i++) {
        final a = i * 2.39996;
        final distanza = d * (.03 + (.29 + i % 7 * .036) * math.sqrt(onda));
        final punto = nucleo + Offset.fromDirection(a, distanza);
        final coda = punto - Offset.fromDirection(a, (1 - onda) * (2 + i % 5));
        canvas.drawLine(coda, punto, penna..strokeWidth = .7 + i % 3 * .28
          ..color = kOroChiaro.withValues(alpha: (1 - fuoco) * .75));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OrbiteClassificate old) => t != old.t || old.campo != campo;
}
