import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/account.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/premio_laterale.dart';

/// Un premio della ruota: peso = probabilità relativa.
class PremioRuota {
  final String nome;
  final int peso;
  final Color colore;
  final void Function(Progressi p) dai;
  final bool raro;
  const PremioRuota(this.nome, this.peso, this.colore, this.dai, {this.raro = false});
}

final premiRuota = <PremioRuota>[
  PremioRuota('20 monete', 30, const Color(0xFF3B3470), (p) => p.monete += 20),
  PremioRuota('1 gettone', 18, const Color(0xFF2A5470), (p) => p.gettoni += 1),
  PremioRuota('50 monete', 18, const Color(0xFF4B3A7A), (p) => p.monete += 50),
  PremioRuota('1 scudo', 12, const Color(0xFF2F6050), (p) => p.scudi += 1),
  PremioRuota('100 monete', 10, const Color(0xFF6A3E6E), (p) => p.monete += 100),
  PremioRuota('3 gettoni', 7, const Color(0xFF2A4C80), (p) => p.gettoni += 3),
  PremioRuota('300 monete', 4, const Color(0xFF8A5A2A), (p) => p.monete += 300, raro: true),
  PremioRuota('Cornice Galassia', 1, const Color(0xFFB0306E), (p) {
    if (!p.posseduti.add('galassia')) p.monete += 500;
  }, raro: true),
];

/// Ruota della fortuna: un giro gratis al giorno guardando un video, oppure 50 monete.
class SchermataRuota extends StatefulWidget {
  final Gioco gioco;
  const SchermataRuota({super.key, required this.gioco});
  @override
  State<SchermataRuota> createState() => _SchermataRuotaState();
}

class _SchermataRuotaState extends State<SchermataRuota> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200));
  double _da = 0, _a = 0;
  bool _gira = false;
  String? _esito;
  final _rnd = math.Random();

  Progressi get _p => widget.gioco.progressi;
  bool get _gratisOggi => _p.ruotaGiorno != Progressi.giorno(DateTime.now());

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  int _estrai() {
    final tot = premiRuota.fold<int>(0, (s, x) => s + x.peso);
    var r = _rnd.nextInt(tot);
    for (var i = 0; i < premiRuota.length; i++) {
      r -= premiRuota[i].peso;
      if (r < 0) return i;
    }
    return 0;
  }

  Future<void> _giro({required bool gratis}) async {
    if (_gira) return;
    final account = widget.gioco.account;
    Map<String, dynamic>? server;
    if (gratis) {
      if (!await widget.gioco.pubblicita.guarda()) return;
    } else if (_p.monete < 50) {
      return;
    }
    if (account.economiaAttiva) {
      // economia sul server: costo e premio li decide il server (lo stesso giro inviato due volte vale una volta)
      final (j, e) = await account.acc('ruota-gira', {
        'gratis': gratis,
        'chiave': Account.nuovaChiave(),
        'possiede': [if (_p.posseduti.contains('galassia')) 'galassia'],
      });
      if (j == null) {
        if (mounted) setState(() => _esito = e ?? 'Ruota non disponibile.');
        return;
      }
      server = j;
    }
    if (gratis) {
      _p.ruotaGiorno = Progressi.giorno(DateTime.now());
    } else if (server == null) {
      _p.monete -= 50;
    }
    final i = server != null ? (server['indice'] as num).toInt().clamp(0, premiRuota.length - 1) : _estrai();
    final spicchio = 2 * math.pi / premiRuota.length;
    // la freccia è in alto: porta il centro dello spicchio i sotto la freccia, più 5 giri
    final base = _a % (2 * math.pi);
    final meta = -(i * spicchio + spicchio / 2);
    var delta = meta - base;
    while (delta < 0) {
      delta += 2 * math.pi;
    }
    setState(() {
      _gira = true;
      _esito = null;
      _da = _a;
      _a = _a + delta + 5 * 2 * math.pi;
    });
    Effetti.vibra(1);
    await _c.forward(from: 0);
    final premio = premiRuota[i];
    if (server == null) {
      premio.dai(_p);
    } else {
      _p.gettoni += (server['gettoni'] as num? ?? 0).toInt();
      _p.scudi = (_p.scudi + (server['scudi'] as num? ?? 0).toInt()).clamp(0, Progressi.maxScudi);
      final oggetto = (server['oggetto'] ?? '').toString();
      if (oggetto.isNotEmpty) _p.posseduti.add(oggetto);
      account.applicaSaldo(server['saldo']);
    }
    await _p.salva();
    Effetti.suono(premio.raro ? 'trovata' : 'moneta');
    Effetti.vibra(premio.raro ? 3 : 2);
    if (!mounted) return;
    setState(() {
      _gira = false;
      _esito = premio.nome;
    });
    if (premio.raro) PremioLaterale.mostra(context, titolo: 'Premio raro!', testo: premio.nome, icona: Icons.auto_awesome);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                Expanded(child: Text('Ruota della fortuna', style: serif(23))),
                Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Monete(_p.monete, dimensione: 16),
                ),
              ]),
              const Spacer(),
              SizedBox(
                width: 330,
                height: 350,
                child: Stack(alignment: Alignment.topCenter, children: [
                  Positioned(
                    top: 22,
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (context, child) => Transform.rotate(
                        angle: _da + (_a - _da) * Curves.easeOutCubic.transform(_c.value),
                        child: const SizedBox(width: 302, height: 302, child: CustomPaint(painter: _Ruota())),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (_, __) => CustomPaint(painter: _ScintilleRuota(_gira ? _c.value : 0)),
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down_rounded, color: kOroChiaro, size: 58,
                      shadows: [Shadow(color: kOro, blurRadius: 16)]),
                ]),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: _esito == null
                    ? null
                    : Text('Hai vinto: $_esito!', style: serif(22, color: kOro)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: PulsanteOro(_gratisOggi ? '▶ Giro gratis (guarda un video)' : 'Giro gratis già usato oggi',
                    onTap: _gratisOggi && !_gira ? () => _giro(gratis: true) : null),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: PulsanteOro('Gira per 50 monete', altezza: 44, dimensione: 15, onTap: !_gira && _p.monete >= 50 ? () => _giro(gratis: false) : null),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Text('Premi rari: 300 monete e la cornice Galassia.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
              ),
            ]),
          ),
        ),
      );
}

class _Ruota extends CustomPainter {
  const _Ruota();
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final n = premiRuota.length, sp = 2 * math.pi / n;
    canvas.drawCircle(c, r - 1, Paint()
      ..color = const Color(0xFF160F32)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    for (var i = 0; i < n; i++) {
      final ini = -math.pi / 2 + i * sp;
      final rect = Rect.fromCircle(center: c, radius: r - 6);
      canvas.drawArc(rect, ini, sp, true, Paint()
        ..shader = RadialGradient(
          colors: [premiRuota[i].colore.withValues(alpha: .88), premiRuota[i].colore, const Color(0xFF110D30)],
          stops: const [0, .66, 1],
        ).createShader(rect));
      canvas.drawArc(
          rect,
          ini,
          sp,
          true,
          Paint()
            ..color = const Color(0xDDE9C88D)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(ini + sp / 2 + math.pi / 2);
      final tp = TextPainter(
        text: TextSpan(
            text: premiRuota[i].nome,
            style: TextStyle(color: premiRuota[i].raro ? const Color(0xFFFFE08A) : kTesto, fontSize: 12, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: 74);
      tp.paint(canvas, Offset(-tp.width / 2, -r + 22));
      canvas.restore();
      final gemma = Offset(c.dx + (r - 12) * math.cos(ini + sp / 2), c.dy + (r - 12) * math.sin(ini + sp / 2));
      canvas.drawCircle(gemma, 3.1, Paint()..color = premiRuota[i].raro ? const Color(0xFFFFEB9B) : const Color(0xFFC9A9FF));
    }
    canvas.drawCircle(
        c,
        r - 4,
        Paint()
          ..shader = const SweepGradient(colors: [Color(0xFF7A51BC), Color(0xFFFFE7AA), Color(0xFF9DEBFF), Color(0xFFFFE7AA), Color(0xFF7A51BC)])
              .createShader(Rect.fromCircle(center: c, radius: r))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8);
    canvas.drawCircle(c, 24, Paint()..color = const Color(0xFF28184D));
    canvas.drawCircle(c, 22, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFF3C2), Color(0xFFE6A850), Color(0xFF895A2D)])
        .createShader(Rect.fromCircle(center: c, radius: 22)));
    final stella = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? 14.0 : 6.0;
      final q = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      if (i == 0) { stella.moveTo(q.dx, q.dy); } else { stella.lineTo(q.dx, q.dy); }
    }
    canvas.drawPath(stella..close(), Paint()..color = const Color(0xFF55315B));
  }

  @override
  bool shouldRepaint(_Ruota old) => false;
}

/// Scintille che seguono il giro e si spengono all'atterraggio.
class _ScintilleRuota extends CustomPainter {
  final double t;
  const _ScintilleRuota(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final centro = size.center(Offset.zero);
    final intensita = math.sin(math.pi * t).clamp(0, 1).toDouble();
    for (var i = 0; i < 32; i++) {
      final angolo = i * 2.39996 + t * 9;
      final distanza = 137 + (i * 17 % 42) + 10 * math.sin(t * 18 + i);
      final p = Offset(centro.dx + distanza * math.cos(angolo), centro.dy + distanza * math.sin(angolo));
      final r = (i % 5 == 0 ? 3.4 : 1.7) * intensita;
      canvas.drawCircle(p, r * 2.5, Paint()..color = (i.isEven ? kOroChiaro : kCiano).withValues(alpha: .12 * intensita)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      canvas.drawCircle(p, r, Paint()..color = (i.isEven ? kOroChiaro : kCiano).withValues(alpha: .9 * intensita));
    }
  }
  @override
  bool shouldRepaint(_ScintilleRuota old) => old.t != t;
}
