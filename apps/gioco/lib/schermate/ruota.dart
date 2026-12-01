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
  bool _errore = false;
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
      // il video può non essere pronto: mai restare muti, dillo e lascia riprovare
      var visto = false;
      try {
        visto = await widget.gioco.pubblicita.guarda();
      } catch (_) {}
      if (!visto) {
        if (mounted) setState(() { _errore = true; _esito = 'Video non disponibile ora. Riprova tra poco.'; });
        return;
      }
      if (!mounted) return;
    } else if (_p.monete < 50) {
      return;
    }
    setState(() {
      _gira = true;
      _errore = false;
      _esito = null;
    });
    if (account.economiaAttiva) {
      // economia sul server: costo e premio li decide il server (lo stesso giro inviato due volte vale una volta)
      Map<String, dynamic>? j;
      String? e;
      try {
        (j, e) = await account.acc('ruota-gira', {
          'gratis': gratis,
          'chiave': Account.nuovaChiave(),
          'possiede': [if (_p.posseduti.contains('galassia')) 'galassia'],
        });
      } catch (_) {
        e = 'Ruota non raggiungibile. Riprova.';
      }
      if (j == null) {
        if (mounted) setState(() { _gira = false; _errore = true; _esito = e ?? 'Ruota non disponibile.'; });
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
    // «Riduci movimento» del telefono: un solo giro breve invece di cinque
    final riduci = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _c.duration = riduci ? const Duration(milliseconds: 700) : const Duration(milliseconds: 4200);
    setState(() {
      _gira = true;
      _esito = null;
      _da = _a;
      _a = _a + delta + (riduci ? 0 : 5) * 2 * math.pi;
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
        backgroundColor: const Color(0xFF09071C),
        body: Cosmo(
          intensitaNebulosa: .58,
          accento: const Color(0xFF9B64E9),
          child: SafeArea(
            child: LayoutBuilder(builder: (context, constraints) {
              final lato = math.min(constraints.maxWidth - 28, constraints.maxHeight * .53).clamp(280.0, 390.0).toDouble();
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 16, 0),
                  child: Row(children: [
                    IconButton(onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('RUOTA DELLE STELLE', style: serif(20, color: kOroChiaro, spacing: .5)),
                      const Text('Un giro. Un destino. Un premio.', style: TextStyle(color: kCiano, fontSize: 11.5)),
                    ])),
                    Monete(_p.monete, dimensione: 16),
                  ]),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: lato + 20, height: lato + 38,
                      child: Stack(alignment: Alignment.topCenter, children: [
                        Positioned(
                          top: 20,
                          child: AnimatedBuilder(
                            animation: _c,
                            builder: (context, child) => Transform.rotate(
                              angle: _da + (_a - _da) * Curves.easeOutCubic.transform(_c.value),
                              child: SizedBox(width: lato, height: lato, child: const CustomPaint(painter: _Ruota())),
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
                        const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFFFFF1BE), size: 46,
                          shadows: [Shadow(color: Color(0xFFFFC45B), blurRadius: 22), Shadow(color: Color(0xFFB36CFF), blurRadius: 30)]),
                      ]),
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  child: _esito == null
                    ? Container(
                        key: const ValueKey('invito'),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        child: const Text('La fortuna ama chi osa girare.',
                          style: TextStyle(color: Color(0xFFC9BDEB), fontSize: 14, fontStyle: FontStyle.italic)),
                      )
                    : Container(
                        key: ValueKey(_esito),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
                          color: const Color(0xCC2B2049), border: Border.all(color: kOroChiaro),
                          boxShadow: const [BoxShadow(color: Color(0x77FFC95D), blurRadius: 20)]),
                        child: Text(_errore ? '$_esito' : 'HAI VINTO  $_esito', textAlign: TextAlign.center, style: serif(_errore ? 15 : 19, color: const Color(0xFFFFE7A8))),
                      ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    Expanded(child: _AzioneRuota(
                      icona: Icons.play_circle_fill_rounded,
                      titolo: _gratisOggi ? 'GIRO GRATUITO' : 'GIÀ USATO',
                      dettaglio: _gratisOggi ? 'Guarda un breve video' : 'Torna domani',
                      evidenza: _gratisOggi,
                      onTap: _gratisOggi && !_gira ? () => _giro(gratis: true) : null,
                    )),
                    const SizedBox(width: 12),
                    Expanded(child: _AzioneRuota(
                      icona: Icons.auto_awesome_rounded,
                      titolo: '50 MONETE',
                      dettaglio: _p.monete >= 50 ? 'Gira ancora' : 'Monete insufficienti',
                      evidenza: true,
                      onTap: !_gira && _p.monete >= 50 ? () => _giro(gratis: false) : null,
                    )),
                  ]),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Text('Premi rari: 300 monete e la cornice Galassia.',
                    textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 11.5)),
                ),
              ]);
            }),
          ),
        ),
      );
}

class _AzioneRuota extends StatelessWidget {
  final IconData icona;
  final String titolo, dettaglio;
  final bool evidenza;
  final VoidCallback? onTap;
  const _AzioneRuota({required this.icona, required this.titolo, required this.dettaglio, required this.evidenza, this.onTap});
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? .5 : 1,
    child: Material(
      color: const Color(0xDD241939),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 68, padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
            border: Border.all(color: evidenza ? const Color(0xFFFFD978) : const Color(0xFF5C4E8B)),
            boxShadow: evidenza && onTap != null ? const [BoxShadow(color: Color(0x55FFC95D), blurRadius: 15)] : null),
          child: Row(children: [
            Icon(icona, color: evidenza ? const Color(0xFFFFDA83) : kCiano, size: 27),
            const SizedBox(width: 8),
            Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Text(titolo, maxLines: 1, style: const TextStyle(color: kTesto, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: .5))),
              const SizedBox(height: 2),
              Text(dettaglio, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kSmorto, fontSize: 10)),
            ])),
          ]),
        ),
      ),
    ),
  );
}

class _Ruota extends CustomPainter {
  const _Ruota();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    final n = premiRuota.length, sp = 2 * math.pi / n;
    final outer = Rect.fromCircle(center: c, radius: r - 2);

    // Halo diffuso e fondale profondo, come un astrolabio acceso nel vuoto.
    canvas.drawCircle(c, r - 1, Paint()
      ..color = const Color(0xFF8F56EE).withValues(alpha: .44)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30));
    canvas.drawCircle(c, r - 8, Paint()
      ..shader = const RadialGradient(colors: [Color(0xFF3B286A), Color(0xFF100B27), Color(0xFF08071B)])
        .createShader(Rect.fromCircle(center: c, radius: r)));

    // Corona metallica multistrato.
    for (final (inset, stroke, color) in <(double, double, Color)>[
      (2, 4, const Color(0xFFFFE9A8)),
      (8, 2, const Color(0xFFB875FF)),
      (13, 1, const Color(0xFF6FE8FF)),
    ]) {
      canvas.drawCircle(c, r - inset, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = stroke);
    }

    // Spicchi sfaccettati, ciascuno con nucleo luminoso e bordo inciso.
    for (var i = 0; i < n; i++) {
      final ini = -math.pi / 2 + i * sp;
      final path = Path()..moveTo(c.dx, c.dy)
        ..arcTo(outer.deflate(15), ini, sp, false)..close();
      final base = premiRuota[i].colore;
      canvas.drawPath(path, Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.18, -.2),
          radius: 1.08,
          colors: [Color.lerp(base, Colors.white, .34)!, base, Color.lerp(base, const Color(0xFF07071A), .66)!],
          stops: const [0, .56, 1],
        ).createShader(outer));
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = const Color(0xBFFFF0BD));
      // Riflesso sottile sul bordo esterno di ogni spicchio.
      final edge = Path()..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + (r - 18) * math.cos(ini), c.dy + (r - 18) * math.sin(ini));
      canvas.drawPath(edge, Paint()..color = const Color(0x4478E8FF)..strokeWidth = 1);

      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(ini + sp / 2 + math.pi / 2);
      final label = premiRuota[i].nome;
      final tp = TextPainter(
        text: TextSpan(text: label,
          style: TextStyle(
            color: premiRuota[i].raro ? const Color(0xFFFFF0A7) : const Color(0xFFF9F2FF),
            fontSize: label.length > 13 ? 9.2 : 10.3,
            fontWeight: FontWeight.w900,
            letterSpacing: .15,
            shadows: const [Shadow(color: Color(0xEE10091D), blurRadius: 5, offset: Offset(0, 1))],
          )),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        maxLines: 2,
      )..layout(maxWidth: r * .53);
      tp.paint(canvas, Offset(-tp.width / 2, -r * .73));
      canvas.restore();

      const iconePremi = <IconData>[
        Icons.monetization_on_rounded,
        Icons.confirmation_num_rounded,
        Icons.paid_rounded,
        Icons.shield_rounded,
        Icons.savings_rounded,
        Icons.stars_rounded,
        Icons.workspace_premium_rounded,
        Icons.auto_awesome_rounded,
      ];
      final metaIcona = ini + sp / 2;
      final centroIcona = Offset(
        c.dx + r * .48 * math.cos(metaIcona),
        c.dy + r * .48 * math.sin(metaIcona),
      );
      canvas.drawCircle(centroIcona, r * .073, Paint()
        ..color = const Color(0x995F4BA5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      final icona = iconePremi[i % iconePremi.length];
      final simbolo = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icona.codePoint),
          style: TextStyle(
            fontFamily: 'MaterialIcons',
            fontSize: r * .105,
            color: premiRuota[i].raro ? const Color(0xFFFFF0A7) : const Color(0xFFDCF8FF),
            shadows: const [Shadow(color: Color(0xAA8FEAFF), blurRadius: 8)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      simbolo.paint(canvas, Offset(centroIcona.dx - simbolo.width / 2, centroIcona.dy - simbolo.height / 2));

      final led = Offset(c.dx + (r - 11) * math.cos(ini + sp / 2), c.dy + (r - 11) * math.sin(ini + sp / 2));
      canvas.drawCircle(led, premiRuota[i].raro ? 6 : 4.1, Paint()
        ..color = (premiRuota[i].raro ? const Color(0xFFFFE790) : const Color(0xFF91EFFF))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawCircle(led, premiRuota[i].raro ? 3.4 : 2.4, Paint()
        ..color = premiRuota[i].raro ? const Color(0xFFFFF6C8) : const Color(0xFFECFCFF));
    }

    // Costellazione incisa in ogni spicchio: piccoli nodi luminosi e fili sottili.
    for (var i = 0; i < n; i++) {
      final mid = -math.pi / 2 + (i + .5) * sp;
      final p1 = Offset(c.dx + r * .34 * math.cos(mid - .13), c.dy + r * .34 * math.sin(mid - .13));
      final p2 = Offset(c.dx + r * .45 * math.cos(mid + .02), c.dy + r * .45 * math.sin(mid + .02));
      final p3 = Offset(c.dx + r * .56 * math.cos(mid - .07), c.dy + r * .56 * math.sin(mid - .07));
      final filo = Paint()..color = const Color(0x779BEAFF)..strokeWidth = 1;
      canvas.drawLine(p1, p2, filo);
      canvas.drawLine(p2, p3, filo);
      for (final (p, rad) in [(p1, 2.0), (p2, 3.2), (p3, 1.8)]) {
        canvas.drawCircle(p, rad * 2.5, Paint()..color = const Color(0x668DEAFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
        canvas.drawCircle(p, rad, Paint()..color = const Color(0xFFE9F9FF));
      }
    }

    // Anello di micro-luci: la ruota resta leggibile anche senza animazione.
    for (var i = 0; i < 48; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 48;
      final p = Offset(c.dx + (r - 18) * math.cos(a), c.dy + (r - 18) * math.sin(a));
      final luce = i % 6 == 0;
      canvas.drawCircle(p, luce ? 3.2 : 1.35, Paint()
        ..color = (luce ? const Color(0xFFFFE8A1) : const Color(0xFF9BEAFF)));
      if (luce) {
        canvas.drawCircle(p, 7, Paint()..color = const Color(0x66FFE08A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
      }
    }

    // Disco centrale a gemma, con doppio bordo e stella incisa.
    canvas.drawCircle(c, r * .205, Paint()..color = const Color(0xFF09071C)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13));
    canvas.drawCircle(c, r * .19, Paint()
      ..shader = const RadialGradient(colors: [Color(0xFFFFF5CC), Color(0xFFFFCF65), Color(0xFF9B4FC8), Color(0xFF281344)])
        .createShader(Rect.fromCircle(center: c, radius: r * .19)));
    canvas.drawCircle(c, r * .145, Paint()..color = const Color(0xFF261542)
      ..style = PaintingStyle.stroke..strokeWidth = 2);
    final stella = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r * .11 : r * .047;
      final q = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      if (i == 0) { stella.moveTo(q.dx, q.dy); } else { stella.lineTo(q.dx, q.dy); }
    }
    canvas.drawPath(stella..close(), Paint()..color = const Color(0xFFFFF0B4)
      ..style = PaintingStyle.fill);
    canvas.drawCircle(c, r * .027, Paint()..color = const Color(0xFF8B42B4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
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
