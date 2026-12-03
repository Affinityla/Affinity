import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/ritmo.dart';
import '../servizi/premi.dart';
import '../tema.dart';
import 'ritratto_vivo.dart';

/// Decorazione disegnata sopra l'anello della cornice.
enum Decoro { nessuno, scintille, gemme, petali, orbita, corona }

/// Una cornice per l'avatar (estetica, nessun vantaggio di gioco).
class Cornice {
  final String id, nome;
  final List<Color> colori;
  final int prezzo;
  final Decoro decoro;
  final bool animata;
  final String rarita;
  /// Cornice disegnata (pacchetto Studio): un anello in immagine sopra il ritratto.
  final String? immagine;
  const Cornice(this.id, this.nome, this.colori, this.prezzo,
      {this.decoro = Decoro.nessuno, this.animata = false, this.rarita = 'Comune', this.immagine});

  /// Le 30 cornici Studio (si sbloccano col livello o in negozio).
  static final studio = [
    for (final x in premiCornici)
      Cornice(x.id, x.nome, [x.colore, x.colore], prezzoStudio(x.rarita) ?? 0, rarita: x.rarita, immagine: x.immagine)
  ];

  static const tutte = [
    Cornice('nessuna', 'Classica', [Color(0xFFFFF0C7), Color(0xFFC69755), Color(0xFFFFF0C7)], 0),
    Cornice('aurora', 'Aurora', [Color(0xFF71E1F4), Color(0xFFA28BFF), Color(0xFF71E1F4)], 150),
    Cornice('brace', 'Brace', [Color(0xFFFFC46B), Color(0xFFFF7A2F), Color(0xFFE2463B)], 150),
    Cornice('nebulosa', 'Nebulosa', [Color(0xFFB04DFF), Color(0xFFFF6FD8), Color(0xFF6A5CFF)], 250, animata: true, rarita: 'Rara'),
    Cornice('smeraldo', 'Smeraldo', [Color(0xFFB8FFD9), Color(0xFF34D399), Color(0xFF0E7A57)], 250, decoro: Decoro.gemme, rarita: 'Rara'),
    Cornice('ghiaccio', 'Cristallo', [Color(0xFFF2FDFF), Color(0xFF9BE7FF), Color(0xFF4FA8FF)], 300, decoro: Decoro.gemme, rarita: 'Rara'),
    Cornice('sakura', 'Sakura', [Color(0xFFFFE3EF), Color(0xFFFF8FC2), Color(0xFFFFC2DC)], 300, decoro: Decoro.petali, rarita: 'Rara'),
    Cornice('lava', 'Magma', [Color(0xFFFFE08A), Color(0xFFFF6A2B), Color(0xFFB3121A)], 400, decoro: Decoro.scintille, animata: true, rarita: 'Epica'),
    Cornice('zaffiro', 'Zaffiro', [Color(0xFFCFE0FF), Color(0xFF3B6BFF), Color(0xFF0B1F8F)], 400, decoro: Decoro.gemme, rarita: 'Epica'),
    Cornice('tempesta', 'Tempesta', [Color(0xFFE9F7FF), Color(0xFF7A5CFF), Color(0xFF00E0FF)], 500, decoro: Decoro.scintille, animata: true, rarita: 'Epica'),
    Cornice('stella', 'Stella d\'oro', [Color(0xFFFFF6DA), Color(0xFFE0A955), Color(0xFFFFF0C7)], 500, decoro: Decoro.scintille, rarita: 'Epica'),
    Cornice('prisma', 'Prisma', [Color(0xFFFF6B6B), Color(0xFFFFD93D), Color(0xFF6BCB77), Color(0xFF4D96FF), Color(0xFFB46BFF)], 650, animata: true, rarita: 'Epica'),
    Cornice('eclissi', 'Eclissi', [Color(0xFF1A1A2E), Color(0xFFFFB347), Color(0xFFFFF1C9), Color(0xFF1A1A2E)], 700, decoro: Decoro.orbita, animata: true, rarita: 'Leggendaria'),
    Cornice('galassia', 'Galassia', [Color(0xFF00D4FF), Color(0xFF7B2FF7), Color(0xFFF107A3), Color(0xFF00D4FF)], 800, decoro: Decoro.scintille, animata: true, rarita: 'Leggendaria'),
    Cornice('cosmo', 'Mente cosmica', [Color(0xFF71E1F4), Color(0xFFB04DFF), Color(0xFFFF9E40)], 900, decoro: Decoro.orbita, animata: true, rarita: 'Leggendaria'),
    Cornice('corona', 'Corona reale', [Color(0xFFFFF4C2), Color(0xFFE1B04A), Color(0xFF9C6B22), Color(0xFFFFE08A)], 1200, decoro: Decoro.corona, animata: true, rarita: 'Leggendaria'),
  ];

  static Cornice per(String id) =>
      tutte.firstWhere((c) => c.id == id, orElse: () => studio.firstWhere((c) => c.id == id, orElse: () => tutte.first));

  Color get coloreRarita => switch (rarita) {
        'Rara' => const Color(0xFF71E1F4),
        'Epica' => const Color(0xFFB98BFF),
        'Leggendaria' => const Color(0xFFFFC857),
        _ => coloreDiRarita(rarita),
      };
}

/// Un titolo da mostrare sotto il nome.
class Titolo {
  final String id, testo;
  final int prezzo;
  const Titolo(this.id, this.testo, this.prezzo);
  static const tutti = [
    Titolo('cacciatore', 'Cacciatore di parole', 120),
    Titolo('brillante', 'Mente brillante', 200),
    Titolo('poeta', 'Poeta delle parole', 250),
    Titolo('cosmico', 'Esploratore cosmico', 300),
    Titolo('stratega', 'Stratega del lessico', 350),
    Titolo('connessioni', 'Re delle connessioni', 450),
    Titolo('oracolo', 'Oracolo', 600),
    Titolo('leggenda', 'Leggenda di Allusive', 800),
  ];

  /// Titoli che non si comprano: si vincono a fine stagione (classifica del mese).
  static const premi = [
    Titolo('stagione_campione', 'Campione di stagione', 0),
    Titolo('stagione_elite', 'Élite di stagione', 0),
    Titolo('stagione_stella', 'Stella di stagione', 0),
  ];
}

/// Un ritratto da usare come avatar (i personaggi del gioco).
const _ritratti = {
  'nora': 'bibliotecaria',
  'milo': 'pilota',
  'bea': 'astronoma',
  'teo': 'cartografo',
  'lia': 'viaggiatrice',
  'nico': 'alchimista',
  'ada': 'astronoma', 'elia': 'pilota', 'iris': 'bibliotecaria',
  'leo': 'viaggiatrice', 'gine': 'gufo', 'ario': 'monaco',
  'maia': 'sirena', 'remo': 'cartografo', 'clea': 'volpe',
  'enzo': 'alchimista', 'zita': 'drago', 'aldo': 'cartografo',
  'ines': 'sirena', 'noe': 'robot', 'dina': 'drago',
  'ivan': 'pilota', 'vera': 'viaggiatrice', 'ugo': 'gufo',
};

String ritrattoRivale(String id) =>
    'avatar_${_ritratti[id] ?? _ritratti.values.elementAt(id.codeUnits.fold<int>(0,(somma,c) => somma+c) % _ritratti.length)}';

class Ritratto {
  final String id, nome, immagine;
  final int prezzo;
  const Ritratto(this.id, this.nome, this.immagine, this.prezzo);
  static final tutti = [
    Ritratto('avatar', 'Viaggiatrice', kImgArte('avatar'), 0),
    Ritratto('ritratto_nova', 'NOVA', kImgPersonaggio('nova', 'base'), 300),
    Ritratto('ritratto_atlas', 'ATLAS', kImgPersonaggio('atlas', 'base'), 300),
    Ritratto('ritratto_loki', 'LOKI', kImgPersonaggio('loki', 'base'), 350),
    Ritratto('ritratto_nyx', 'NYX', kImgPersonaggio('nyx', 'base'), 450),
    Ritratto('ritratto_echo', 'ECHO', kImgPersonaggio('echo', 'base'), 450),
    Ritratto('avatar_viaggiatrice', 'Viaggiatrice del tempo', 'assets/grafica/avatar/avatar_viaggiatrice.webp', 200),
    Ritratto('avatar_volpe', 'Volpe stellare', 'assets/grafica/avatar/avatar_volpe.webp', 200),
    Ritratto('avatar_gufo', 'Gufo saggio', 'assets/grafica/avatar/avatar_gufo.webp', 250),
    Ritratto('avatar_astronoma', 'Astronoma', 'assets/grafica/avatar/avatar_astronoma.webp', 250),
    Ritratto('avatar_bibliotecaria', 'Bibliotecaria', 'assets/grafica/avatar/avatar_bibliotecaria.webp', 250),
    Ritratto('avatar_cartografo', 'Cartografo', 'assets/grafica/avatar/avatar_cartografo.webp', 300),
    Ritratto('avatar_alchimista', 'Alchimista', 'assets/grafica/avatar/avatar_alchimista.webp', 300),
    Ritratto('avatar_monaco', 'Monaco cosmico', 'assets/grafica/avatar/avatar_monaco.webp', 300),
    Ritratto('avatar_pilota', 'Pilota', 'assets/grafica/avatar/avatar_pilota.webp', 350),
    Ritratto('avatar_robot', 'Robot', 'assets/grafica/avatar/avatar_robot.webp', 350),
    Ritratto('avatar_sirena', 'Sirena delle stelle', 'assets/grafica/avatar/avatar_sirena.webp', 400),
    Ritratto('avatar_drago', 'Draghetto', 'assets/grafica/avatar/avatar_drago.webp', 450),
  ];
  /// I 30 ritratti Studio dei personaggi (si sbloccano col livello o in negozio).
  static final studio = [for (final x in premiRitratti) Ritratto(x.id, x.nome, x.immagine, prezzoStudio(x.rarita) ?? 0)];
  static Ritratto per(String id) =>
      tutti.firstWhere((r) => r.id == id, orElse: () => studio.firstWhere((r) => r.id == id, orElse: () => tutti.first));
}

/// Avatar rotondo con la cornice scelta: anello con bagliore e riflesso,
/// decorazioni (gemme, scintille, petali, orbita, corona) e animazione per le più rare.
class AvatarCornice extends StatefulWidget {
  final String cornice;
  final String ritratto;
  final double dimensione;
  /// Pacchetto Studio 5: i ritratti «Origine» dei personaggi respirano e sbattono le palpebre.
  final bool vivo;
  const AvatarCornice({super.key, required this.cornice, this.ritratto = 'avatar', this.dimensione = 64, this.vivo = false});
  @override
  State<AvatarCornice> createState() => _AvatarCorniceState();
}

class _AvatarCorniceState extends State<AvatarCornice> {
  late final CicloRitmo _a = CicloRitmo(8);

  Cornice get _c => Cornice.per(widget.cornice);

  /// Il personaggio vivo di questo ritratto (solo i 6 «Origine»), se richiesto.
  String? get _vivo {
    if (!widget.vivo || !widget.ritratto.startsWith('ritratto_studio_')) return null;
    final n = int.tryParse(widget.ritratto.substring('ritratto_studio_'.length)) ?? 0;
    return n >= 1 && n <= personaggiVivi.length ? personaggiVivi[n - 1] : null;
  }

  Widget _ritratto(double lato) {
    final v = _vivo;
    if (v != null) return RitrattoVivo(id: v, cerchio: lato);
    return Image.asset(Ritratto.per(widget.ritratto).immagine, fit: BoxFit.cover);
  }
  bool get _muove => _c.immagine == null && _c.animata || _c.decoro == Decoro.scintille || _c.decoro == Decoro.orbita;

  @override
  void initState() {
    super.initState();
    if (_muove) _a.repeat();
  }

  @override
  void didUpdateWidget(covariant AvatarCornice old) {
    super.didUpdateWidget(old);
    if (_muove && !_a.isAnimating) _a.repeat();
    if (!_muove && _a.isAnimating) _a.stop();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dimensione, c = _c;
    if (c.immagine != null) {
      // l'anello disegnato occupa l'87% dell'immagine: lo allarghiamo un po' perché combaci col bordo
      return SizedBox(
        width: d,
        height: d,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          ClipOval(
            child: SizedBox(
              width: d * .8,
              height: d * .8,
              child: _ritratto(d * .8),
            ),
          ),
          OverflowBox(
            maxWidth: d * 1.14,
            maxHeight: d * 1.14,
            child: Image.asset(c.immagine!, width: d * 1.14, height: d * 1.14, fit: BoxFit.contain),
          ),
        ]),
      );
    }
    final spessore = switch (c.rarita) { 'Leggendaria' => .085, 'Epica' => .075, 'Rara' => .065, _ => .055 };
    final dentro = d * (1 - 2 * spessore) - d * .025;
    return SizedBox(
      width: d,
      height: d,
      child: AnimatedBuilder(
        animation: TickerMode.of(context) ? _a : kAlwaysDismissedAnimation,
        builder: (_, figlio) => CustomPaint(
          painter: _PittoreCornice(c, _a.value, spessore),
          child: figlio,
        ),
        child: Center(
          child: ClipOval(
            child: SizedBox(
              width: dentro,
              height: dentro,
              child: _ritratto(dentro),
            ),
          ),
        ),
      ),
    );
  }
}

class _PittoreCornice extends CustomPainter {
  final Cornice c;
  final double t;
  final double spessore;
  _PittoreCornice(this.c, this.t, this.spessore);

  @override
  void paint(Canvas canvas, Size s) {
    final centro = s.center(Offset.zero);
    final r = s.width / 2;
    final w = s.width * spessore;
    final rr = r - w / 2;
    final giro = c.animata ? t * 2 * math.pi : 0.0;
    final colori = [...c.colori, c.colori.first];
    final cerchio = Rect.fromCircle(center: centro, radius: rr);

    // bagliore esterno
    canvas.drawCircle(
        centro,
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 1.6
          ..color = c.colori[c.colori.length > 1 ? 1 : 0].withValues(alpha: c.rarita == 'Comune' ? .28 : .45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .12));
    // anello
    canvas.drawCircle(
        centro,
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..shader = SweepGradient(colors: colori, transform: GradientRotation(giro)).createShader(cerchio));
    // riflesso in alto a sinistra e bordo interno scuro
    canvas.drawArc(
        Rect.fromCircle(center: centro, radius: rr + w * .18),
        math.pi * 1.05,
        math.pi * .55,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * .28
          ..color = Colors.white.withValues(alpha: .55));
    canvas.drawCircle(
        centro,
        rr - w / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .03
          ..color = const Color(0xCC09091A));

    switch (c.decoro) {
      case Decoro.gemme:
        for (var i = 0; i < 4; i++) {
          _gemma(canvas, centro + Offset.fromDirection(-math.pi / 2 + i * math.pi / 2, rr), w * .95, c.colori[1]);
        }
      case Decoro.scintille:
        for (var i = 0; i < 6; i++) {
          final ang = i * math.pi / 3 + t * math.pi * .5;
          final p = centro + Offset.fromDirection(ang, rr + w * (.2 + .3 * math.sin(i * 1.7)));
          final m = (.55 + .45 * math.sin(t * 2 * math.pi * 3 + i * 1.3)).clamp(0.15, 1.0);
          _stella(canvas, p, w * (.55 + .4 * m), Colors.white.withValues(alpha: m));
        }
      case Decoro.petali:
        for (var i = 0; i < 8; i++) {
          final ang = i * math.pi / 4 + math.pi / 8;
          final p = centro + Offset.fromDirection(ang, rr);
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(ang + math.pi / 2);
          for (var k = 0; k < 5; k++) {
            canvas.save();
            canvas.rotate(k * 2 * math.pi / 5);
            canvas.drawOval(Rect.fromCenter(center: Offset(0, -w * .32), width: w * .42, height: w * .62),
                Paint()..color = const Color(0xFFFFB7D5));
            canvas.restore();
          }
          canvas.drawCircle(Offset.zero, w * .14, Paint()..color = const Color(0xFFFFE27A));
          canvas.restore();
        }
      case Decoro.orbita:
        {
        canvas.save();
        canvas.translate(centro.dx, centro.dy);
        canvas.rotate(-.45);
        final ell = Rect.fromCenter(center: Offset.zero, width: r * 2.36, height: r * .62);
        final pOrb = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .035
          ..color = c.colori.last == const Color(0xFF1A1A2E) ? const Color(0xFFFFD58A) : c.colori.first;
        canvas.drawArc(ell, 0, math.pi, false, pOrb);
        final a = t * 2 * math.pi;
        final pianeta = Offset(math.cos(a) * ell.width / 2, math.sin(a) * ell.height / 2);
        if (math.sin(a) > 0) {
          canvas.drawCircle(pianeta, r * .09,
              Paint()..color = Colors.white.withValues(alpha: .5)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .06));
          canvas.drawCircle(pianeta, r * .055, Paint()..color = Colors.white);
        }
        canvas.restore();
        }
      case Decoro.corona:
        _corona(canvas, centro.translate(0, -rr - w * .2), r * .95, t);
      case Decoro.nessuno:
        break;
    }
  }

  void _gemma(Canvas canvas, Offset p, double l, Color colore) {
    final path = Path()
      ..moveTo(p.dx, p.dy - l * .62)
      ..lineTo(p.dx + l * .42, p.dy)
      ..lineTo(p.dx, p.dy + l * .62)
      ..lineTo(p.dx - l * .42, p.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = colore.withValues(alpha: .7)..maskFilter = MaskFilter.blur(BlurStyle.normal, l * .25));
    canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, colore, Color.lerp(colore, Colors.black, .35)!])
              .createShader(path.getBounds()));
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = l * .06..color = const Color(0xAA09091A));
  }

  void _stella(Canvas canvas, Offset p, double l, Color colore) {
    final path = Path()
      ..moveTo(p.dx, p.dy - l)
      ..quadraticBezierTo(p.dx + l * .12, p.dy - l * .12, p.dx + l, p.dy)
      ..quadraticBezierTo(p.dx + l * .12, p.dy + l * .12, p.dx, p.dy + l)
      ..quadraticBezierTo(p.dx - l * .12, p.dy + l * .12, p.dx - l, p.dy)
      ..quadraticBezierTo(p.dx - l * .12, p.dy - l * .12, p.dx, p.dy - l)
      ..close();
    canvas.drawPath(path, Paint()..color = colore);
  }

  void _corona(Canvas canvas, Offset base, double larg, double t) {
    final h = larg * .42, l = larg / 2;
    final path = Path()
      ..moveTo(base.dx - l * .62, base.dy)
      ..lineTo(base.dx - l * .72, base.dy - h * .78)
      ..lineTo(base.dx - l * .34, base.dy - h * .38)
      ..lineTo(base.dx, base.dy - h)
      ..lineTo(base.dx + l * .34, base.dy - h * .38)
      ..lineTo(base.dx + l * .72, base.dy - h * .78)
      ..lineTo(base.dx + l * .62, base.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0x99FFC857)..maskFilter = MaskFilter.blur(BlurStyle.normal, larg * .06));
    canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF6D5), Color(0xFFF2C25C), Color(0xFFA8731F)])
              .createShader(path.getBounds()));
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = larg * .018..color = const Color(0xFF6B4515));
    final punte = [Offset(base.dx - l * .72, base.dy - h * .78), Offset(base.dx, base.dy - h), Offset(base.dx + l * .72, base.dy - h * .78)];
    for (final p in punte) {
      canvas.drawCircle(p, larg * .045, Paint()..color = const Color(0xFFFFF6D5));
    }
    _gemma(canvas, Offset(base.dx, base.dy - h * .32), larg * .16, const Color(0xFFE0245E));
    _gemma(canvas, Offset(base.dx - l * .4, base.dy - h * .18), larg * .1, const Color(0xFF3B6BFF));
    _gemma(canvas, Offset(base.dx + l * .4, base.dy - h * .18), larg * .1, const Color(0xFF34D399));
    final m = (.5 + .5 * math.sin(t * 2 * math.pi * 2)).clamp(0.0, 1.0);
    _stella(canvas, Offset(base.dx + l * .2, base.dy - h * .62), larg * .07 * (.5 + m), Colors.white.withValues(alpha: m));
  }

  @override
  bool shouldRepaint(covariant _PittoreCornice o) => o.t != t || o.c.id != c.id;
}

/// Monete con l'icona dorata.
class Monete extends StatelessWidget {
  final int quante;
  final double dimensione;
  const Monete(this.quante, {super.key, this.dimensione = 15});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: dimensione * 1.35,
          height: dimensione * 1.35,
          child: const CustomPaint(painter: MonetaCosmica()),
        ),
        SizedBox(width: dimensione * .35),
        Text('$quante', style: TextStyle(color: kOro, fontWeight: FontWeight.w800, fontSize: dimensione)),
      ]);
}

/// Conio Allusive: bordo dorato, nucleo di nebulosa e tre stelle collegate.
class MonetaCosmica extends CustomPainter {
  const MonetaCosmica();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final disco = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..shader = const RadialGradient(
      center: Alignment(-.35, -.35), colors: [Color(0xFFFFF5C9), Color(0xFFE9B65E), Color(0xFF8F552B)],
    ).createShader(disco));
    canvas.drawCircle(c, r * .78, Paint()..color = const Color(0xFF3B2463));
    canvas.drawCircle(c, r * .76, Paint()..color = const Color(0xFFFFD98A)..style = PaintingStyle.stroke..strokeWidth = r * .12);
    final a = Offset(c.dx - r * .43, c.dy + r * .15);
    final b = Offset(c.dx + r * .02, c.dy - r * .42);
    final d = Offset(c.dx + r * .43, c.dy + r * .2);
    canvas.drawPath(Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy)..lineTo(d.dx, d.dy),
        Paint()..color = const Color(0xFFBDEAFF)..style = PaintingStyle.stroke..strokeWidth = r * .12..strokeCap = StrokeCap.round);
    for (final (p, rr) in [(a, .15), (b, .21), (d, .16)]) {
      canvas.drawCircle(p, r * rr, Paint()..color = const Color(0xFFFFF5C5));
    }
  }
  @override
  bool shouldRepaint(MonetaCosmica old) => false;
}
