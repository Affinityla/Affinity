import 'dart:math' as math;
import 'dart:ui' as ui;
import '../servizi/ritmo.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../servizi/qualita_vfx.dart';

/// Cosa sta facendo il personaggio (pacchetto Studio 5 Motion).
enum StatoVivo { riposo, parla, felice, pensa, errore }

/// I punti del volto di ogni ritratto (occhi, bocca, centro della testa, luce) e quanto si muovono i capelli.
class _Profilo {
  final List<double> occhi;
  final double bx, by, fx, fy, ex, ey, capelli;
  final Color colore;
  final int w, h;
  const _Profilo(this.occhi, this.bx, this.by, this.fx, this.fy, this.ex, this.ey, this.colore, this.capelli, this.w, this.h);
}

const _profili = {
  'aehtra': _Profilo([.547, .217, .730, .213], .648, .336, .64, .24, .64, .76, Color(0xFFFFC67E), 1, 519, 504),
  'atlas': _Profilo([.563, .163, .669, .153], .614, .255, .60, .19, .79, .72, Color(0xFF76CAFF), .26, 519, 519),
  'echo': _Profilo([.477, .174, .645, .174], .554, .269, .55, .23, .55, .60, Color(0xFFFFDC9C), .75, 519, 600),
  'loki': _Profilo([.454, .174, .567, .134], .537, .253, .51, .21, .81, .68, Color(0xFFF9A35A), .48, 498, 519),
  'nyx': _Profilo([.638, .165, .756, .166], .704, .278, .70, .24, .83, .72, Color(0xFF93B7FF), 1, 519, 600),
  'nova': _Profilo([.591, .187, .736, .176], .680, .317, .65, .24, .65, .77, Color(0xFFFFCA77), .65, 504, 504),
};

/// I personaggi che hanno il ritratto vivo.
const personaggiVivi = ['aehtra', 'nyx', 'atlas', 'nova', 'echo', 'loki'];

/// Il ritratto Studio di questo personaggio (statico, per quando il movimento è spento).
String immagineViva(String id) => 'assets/studio/vivo/$id.webp';

/// Il personaggio che respira, sbatte le palpebre, muove i capelli e la bocca quando parla,
/// sorride se va bene e si rabbuia se va male. Uno shader deforma l'illustrazione: niente video.
/// Con «riduci movimento» attivo (o se lo shader non parte) resta l'immagine ferma.
class RitrattoVivo extends StatefulWidget {
  final String id;
  final StatoVivo stato;

  /// Nel cerchio (avatar): ingrandisce sulla testa.
  final double? cerchio;

  /// Quanto dura il parlato prima di tornare a riposo (secondi).
  final double parlaPer;

  /// Cambia (ed è diverso da 0) quando il personaggio dice una nuova battuta: parla per [parlaPer] secondi.
  final int battuta;
  const RitrattoVivo({super.key, required this.id, this.stato = StatoVivo.riposo, this.cerchio, this.parlaPer = 3.2, this.battuta = 0});

  /// Il rapporto larghezza/altezza dell'illustrazione.
  static double proporzione(String id) {
    final p = _profili[id] ?? _profili['aehtra']!;
    return p.w / p.h;
  }

  @override
  State<RitrattoVivo> createState() => _RitrattoVivoState();
}

class _RitrattoVivoState extends State<RitrattoVivo> {
  static Future<ui.FragmentProgram>? _programma;
  static final _immagini = <String, Future<ui.Image>>{};

  // batte col Ritmo comune (30 fps), non a ogni fotogramma dello schermo
  bool _attivo = false;
  ValueListenable<bool>? _visibile;
  void _suRitmo() {
    if (_visibile != null && !_visibile!.value) return; // pagina coperta da un'altra: niente lavoro
    _passo(Duration(microseconds: (Ritmo.secondi * 1e6).round()));
  }
  final _rnd = math.Random();
  ui.FragmentShader? _shader;
  ui.Image? _img;
  bool _fallito = false, _riduci = false;
  int _richiesta = 0;
  double _ultimoElapsed = 0;
  double _t = 0, _prossimoBattito = 2.5, _battito = -1;
  double _inizio = 0;
  double _talk = 0, _emozione = 0, _luce = .35, _lx = 0, _ly = 0;

  _Profilo get _p => _profili[widget.id] ?? _profili['aehtra']!;

  static Future<ui.Image> _carica(String id) async {
    final dati = await rootBundle.load(immagineViva(id));
    final codec = await ui.instantiateImageCodec(dati.buffer.asUint8List());
    try { return (await codec.getNextFrame()).image; } finally { codec.dispose(); }
  }

  @override
  void initState() {
    super.initState();
    GraficaVfx.qualita.addListener(_cambiaQualita);
    _prepara();
  }

  bool get _fermo => _riduci || GraficaVfx.qualita.value == QualitaVfx.eco;

  void _cambiaQualita() {
    if (!mounted) return;
    _sincronizzaTicker();
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _riduci = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _visibile = TickerMode.getNotifier(context);
    _sincronizzaTicker();
  }

  void _sincronizzaTicker() {
    if (_fermo || _shader == null || _img == null) {
      if (_attivo) {
        Ritmo.togli(_suRitmo);
        _attivo = false;
      }
    } else if (!_attivo) {
      _ultimoElapsed = Ritmo.secondi;
      Ritmo.aggiungi(_suRitmo);
      _attivo = true;
    }
  }

  Future<void> _prepara() async {
    final richiesta = ++_richiesta;
    final id = widget.id;
    try {
      _programma ??= ui.FragmentProgram.fromAsset('shaders/ritratto_vivo.frag');
      final prog = await _programma!;
      final img = await (_immagini[id] ??= _carica(id));
      if (!mounted || richiesta != _richiesta) return;
      setState(() {
        _shader?.dispose();
        _shader = prog.fragmentShader();
        _fallito = false;
        _img = img;
      });
      _sincronizzaTicker();
    } catch (_) {
      if (mounted && richiesta == _richiesta) setState(() => _fallito = true);
    }
  }

  @override
  void didUpdateWidget(covariant RitrattoVivo old) {
    super.didUpdateWidget(old);
    if (old.stato != widget.stato || old.battuta != widget.battuta) _inizio = _t;
    if (old.id != widget.id) {
      if (_attivo) {
        Ritmo.togli(_suRitmo);
        _attivo = false;
      }
      _img = null;
      _t = 0;
      _inizio = 0;
      _battito = -1;
      _prossimoBattito = 2.5;
      _talk = 0;
      _prepara();
    }
  }

  void _passo(Duration d) {
    final ora = d.inMicroseconds / 1e6;
    final dt = (ora - _ultimoElapsed).clamp(0, .1).toDouble();
    _ultimoElapsed = ora;
    _t += dt;
    // palpebre: un battito ogni 2-5 secondi, dura 0,16 s
    if (_battito < 0 && _t >= _prossimoBattito) _battito = 0;
    if (_battito >= 0) {
      _battito += dt;
      if (_battito > .16) {
        _battito = -1;
        _prossimoBattito = _t + 2 + _rnd.nextDouble() * 3;
      }
    }
    // parla per qualche secondo quando lo stato è «parla» o quando arriva una nuova battuta;
    // intanto l'espressione (contento, rabbuiato, pensieroso) resta quella dello stato
    final s = widget.stato;
    final parlando = (s == StatoVivo.parla || widget.battuta != 0) && _t - _inizio <= widget.parlaPer;
    final cadenza = switch (widget.id) {
      'aehtra' => 11.5, 'loki' => 18.0, 'nova' => 16.0, 'nyx' => 10.0, 'atlas' => 12.0, _ => 14.0,
    };
    final parla = parlando ? ((.5 + .5 * math.sin((_t - _inizio) * cadenza)) * (.55 + .45 * math.sin(_t * 5.3).abs())) : 0.0;
    final emozione = switch (s) { StatoVivo.felice => 1.0, StatoVivo.errore => -1.0, _ => 0.0 };
    final luce = switch (s) { StatoVivo.felice => 1.0, StatoVivo.errore => .15, _ => parlando ? .6 : .35 };
    final (gx, gy) = s == StatoVivo.pensa ? (-.6, -.7) : (math.sin(_t * .31) * .35, math.sin(_t * .23) * .2);
    final k = (dt * 6).clamp(0, 1).toDouble();
    _talk += (parla - _talk) * (parlando ? .7 : k);
    _emozione += (emozione - _emozione) * k;
    _luce += (luce - _luce) * k;
    _lx += (gx - _lx) * k;
    _ly += (gy - _ly) * k;
    setState(() {});
  }

  @override
  void dispose() {
    GraficaVfx.qualita.removeListener(_cambiaQualita);
    if (_attivo) Ritmo.togli(_suRitmo);
    _shader?.dispose();
    super.dispose();
  }

  Widget _quadro() {
    final fermo = _fallito || _shader == null || _img == null || _fermo;
    final Widget dentro = fermo
        ? Image.asset(immagineViva(widget.id), fit: BoxFit.fill, gaplessPlayback: true)
        : RepaintBoundary(child: CustomPaint(
            painter: _Pittore(
              shader: _shader!,
              img: _img!,
              p: _p,
              t: _t,
              blink: _battito < 0 ? 0 : math.sin(_battito / .16 * math.pi),
              talk: _talk,
              emozione: _emozione,
              luce: _luce,
              lx: _lx,
              ly: _ly,
            ),
          ));
    return AspectRatio(aspectRatio: _p.w / _p.h, child: dentro);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.cerchio;
    if (d == null) return _quadro();
    // nel cerchio: ingrandisce 1,7 volte e mette la testa al centro
    final p = _p, w = d * 1.7, h = w * p.h / p.w;
    final sx = (d / 2 - p.fx * w).clamp(d - w, 0).toDouble();
    final sy = (d / 2 - (p.fy + .06) * h).clamp(d - h, 0).toDouble();
    return SizedBox(
      width: d,
      height: d,
      child: ClipOval(
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(left: sx, top: sy, width: w, height: h, child: _quadro()),
        ]),
      ),
    );
  }
}

class _Pittore extends CustomPainter {
  final ui.FragmentShader shader;
  final ui.Image img;
  final _Profilo p;
  final double t, blink, talk, emozione, luce, lx, ly;
  _Pittore({
    required this.shader,
    required this.img,
    required this.p,
    required this.t,
    required this.blink,
    required this.talk,
    required this.emozione,
    required this.luce,
    required this.lx,
    required this.ly,
  });

  @override
  void paint(Canvas canvas, Size size) {
    var i = 0;
    void f(double v) => shader.setFloat(i++, v);
    f(size.width);
    f(size.height);
    for (final v in p.occhi) {
      f(v);
    }
    f(p.bx);
    f(p.by);
    f(p.fx);
    f(p.fy);
    f(p.ex);
    f(p.ey);
    f(lx);
    f(ly);
    f(t);
    f(blink);
    f(talk);
    f(emozione);
    f(p.capelli);
    f(luce);
    f(p.colore.r);
    f(p.colore.g);
    f(p.colore.b);
    shader.setImageSampler(0, img);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _Pittore o) => true;
}
