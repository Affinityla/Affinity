import '../widget/sigillo_stellare.dart';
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
  int? _vinto;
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
    if (_gira || (gratis ? !_gratisOggi : _p.monete < 50)) return;
    setState(() { _gira = true; _errore = false; _esito = null; _vinto = null; });
    final account = widget.gioco.account;
    Map<String, dynamic>? server;
    if (gratis) {
      // il video può non essere pronto: mai restare muti, dillo e lascia riprovare
      var visto = false;
      try {
        visto = await widget.gioco.guardaVideoPremio();
      } catch (_) {}
      if (!visto) {
        if (mounted) setState(() { _gira = false; _errore = true; _esito = 'Video non disponibile ora. Riprova tra poco.'; });
        return;
      }
      if (!mounted) return;
    }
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
    final compensazione = i == 7 ? (server == null
        ? (_p.posseduti.contains('galassia') ? 500 : 0)
        : (server['monete'] as num? ?? 0).toInt()) : 0;
    final descrizione = compensazione > 0 ? '$compensazione monete · cornice già posseduta' : premio.nome;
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
      _esito = descrizione;
      _vinto = i;
    });
    if (premio.raro) PremioLaterale.mostra(context, titolo: 'Premio raro!', testo: descrizione, icona: Icons.auto_awesome);
  }

  @override
  Widget build(BuildContext context) => PopScope(canPop: !_gira, child: Scaffold(
        backgroundColor: const Color(0xFF09071C),
        body: Cosmo(scena: 'affinity_universo',
          intensitaNebulosa: .58,
          accento: const Color(0xFF9B64E9),
          child: SafeArea(
            child: LayoutBuilder(builder: (context, constraints) {
              final lato = math.min(constraints.maxWidth - 28, constraints.maxHeight * .53).clamp(280.0, 390.0).toDouble();
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 16, 0),
                  child: Row(children: [
                    IconButton(onPressed: _gira ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
                    const Spacer(),
                    Monete(_p.monete, dimensione: 16),
                  ]),
                ),
                Text('Ruota delle stelle', textAlign: TextAlign.center, style: serif(38, spacing: .015)),
                Text(_gratisOggi ? 'Giro con video disponibile' : 'Prossimo giro con video domani',
                  textAlign: TextAlign.center, style: const TextStyle(color: kCiano, fontSize: 13)),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: lato + 20, height: lato + 38,
                      child: Stack(alignment: Alignment.topCenter, children: [
                        Positioned(
                          top: 20,
                          child: AnimatedBuilder(
                            animation: _c,
                            child: Image.asset('assets/grafica/arte/ruota_astrale.webp', width:lato,height:lato),
                            builder: (_, child) {
                              final angolo = _da + (_a-_da)*Curves.easeOutCubic.transform(_c.value);
                              return CustomPaint(foregroundPainter:_Ruota(_vinto,angolo),
                                child:Transform.rotate(angle:angolo,child:child));
                            },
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
                        AnimatedBuilder(animation: _c,
                          child: const CustomPaint(size: Size(40, 50), painter: _PuntaRuota()),
                          builder: (context, child) {
                            final angolo = _da + (_a - _da) * Curves.easeOutCubic.transform(_c.value);
                            final scatto = _gira && !MediaQuery.disableAnimationsOf(context)
                                ? math.sin(angolo * premiRuota.length) * .19 * (1 - _c.value) : 0.0;
                            return Transform.rotate(angle: scatto, alignment: const Alignment(0, -.62), child: child);
                          }),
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
                        child: Text(_gira ? 'Ruota in movimento…' : 'Scegli come girare la ruota',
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
      ));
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
      color: evidenza ? const Color(0xFF49386F) : const Color(0xFF242139),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 68, padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: evidenza ? const [Color(0xFF55428D), Color(0xFF2A2455), Color(0xFF352249)] : const [Color(0xFF303049), Color(0xFF202037)]),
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

class _PuntaRuota extends CustomPainter {
  const _PuntaRuota();
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2, y = size.height;
    final gemma = Path()..moveTo(x, 2)..lineTo(size.width-5, y * .32)
      ..lineTo(x, y-2)..lineTo(5, y * .32)..close();
    canvas.drawShadow(gemma, const Color(0xFF07051B), 5, false);
    canvas.drawPath(gemma, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Colors.white, kCiano, Color(0xFF7141BE), Color(0xFFFFCD91)]).createShader(Offset.zero & size));
    canvas.drawPath(gemma, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = kOroChiaro);
    canvas.drawPath(Path()..moveTo(x, 4)..lineTo(x-3, y*.34)..lineTo(x, y-5)..lineTo(x+4, y*.34)..close(),
      Paint()..color = const Color(0xCCFFF4D1));
  }
  @override
  bool shouldRepaint(_PuntaRuota old) => false;
}

class _Ruota extends CustomPainter {
  final int? vinto;
  final double rotazione;
  const _Ruota(this.vinto,this.rotazione);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    final n = premiRuota.length, sp = 2 * math.pi / n;
    final rim = Paint()..style = PaintingStyle.stroke..strokeWidth = r * .013
      ..shader = const SweepGradient(colors: [kOro, Colors.white, kCiano, kViola, kOro])
          .createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r * .94, rim);
    for (var i = 0; i < n; i++) {
      final edge = i * sp + rotazione;
      final ray = Offset(math.sin(edge), -math.cos(edge));
      canvas.drawLine(c + ray * (r * .26), c + ray * (r * .94),
          Paint()..color = kOro.withValues(alpha: .8)..strokeWidth = 1.2);
      canvas.drawCircle(c + ray * (r * .94), r * .017, Paint()..color = kOroChiaro);
      final angle = (i + .5) * sp + rotazione;
      if (vinto == i) {
        final arco = Rect.fromCircle(center: c, radius: r * .93);
        final fetta = Path()..moveTo(c.dx,c.dy)..arcTo(arco,i*sp-math.pi/2+rotazione,sp,false)..close();
        canvas.drawPath(fetta, Paint()..color = const Color(0x55FFD663));
        canvas.drawPath(fetta, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = kOroChiaro);
      }
      final centro = c + Offset(math.sin(angle), -math.cos(angle)) * (r * .54);
      final lato = r * .30;
      canvas.save();
      canvas.translate(centro.dx - lato / 2, centro.dy - lato / 2);
      final sigillo = switch (i) {
        1 || 5 => const Incisione(Emblema.biglietto, kCiano),
        3 => const Incisione(Emblema.scudo, Color(0xFF80E4BF)),
        7 => const Incisione(Emblema.cornice, Color(0xFFE2A7FF)),
        _ => null,
      };
      if (sigillo == null) {
        const MonetaCosmica().paint(canvas, Size.square(lato));
      } else {
        sigillo.paint(canvas, Size.square(lato));
      }
      canvas.restore();
      canvas.save();
      final casella = c + Offset(math.sin(angle),-math.cos(angle))*(r*.79);
      canvas.translate(casella.dx,casella.dy);
      final label = TextPainter(
        textDirection: TextDirection.ltr, textAlign: TextAlign.center, maxLines: 2,
        text: TextSpan(text: i == 7 ? '★' : premiRuota[i].nome.split(' ').first, style: TextStyle(
          fontFamily: 'AffinitySerif', fontWeight: FontWeight.bold, fontSize: r * .13,
          color: kOroChiaro, shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
      )..layout(maxWidth: r * .53);
      final rect = Rect.fromCenter(center: Offset.zero, width: label.width + 10, height: label.height + 4);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        Paint()..color = const Color(0xCA140D25));
      label.paint(canvas, Offset(-label.width / 2, -label.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Ruota old) => old.vinto != vinto || old.rotazione != rotazione;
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
