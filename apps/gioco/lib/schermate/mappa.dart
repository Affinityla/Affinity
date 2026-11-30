import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../servizi/missioni.dart';
import '../tema.dart';
import 'negozio.dart' show Intestazione;

/// Una stella della mappa: una parola degli enigmi, con il suo contatore mondiale.
class _Stella {
  final String parola;
  final Offset pos;
  int conta = 0;
  bool accesa = false;
  String chi = '';
  String? quando;
  _Stella(this.parola, this.pos);
}

/// Mappa universale: tutte le parole del gioco come stelle. Ogni parola si accende per tutti
/// dopo un certo numero di scoperte o usi nelle partite di tutti i giocatori; chi la accende
/// ne diventa lo Scopritore. Le parole spente restano nascoste per non rovinare gli enigmi.
class SchermataMappa extends StatefulWidget {
  final Gioco gioco;

  /// Solo per le foto di prova: dati del server già pronti.
  final Map<String, dynamic>? prova;
  const SchermataMappa({super.key, required this.gioco, this.prova});
  @override
  State<SchermataMappa> createState() => _SchermataMappaState();
}

class _SchermataMappaState extends State<SchermataMappa> with SingleTickerProviderStateMixin {
  static const lato = 1700.0;
  late final AnimationController _battito = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  final _vista = TransformationController();
  List<_Stella> _stelle = [];
  List<(Offset, Offset)> _linee = [];
  int _soglia = 5, _trovateSett = 0, _obiettivo = 100;
  bool _carica = true, _offline = false;

  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    if (widget.prova == null) Obiettivi.evento(g.progressi, 'mappa');
    _prepara();
  }

  @override
  void dispose() {
    _battito.dispose();
    _vista.dispose();
    super.dispose();
  }

  /// Posizione fissa di ogni parola: spirale «a girasole», ordinata con un hash stabile.
  static int _hash(String s) {
    var h = 2166136261;
    for (final c in s.codeUnits) {
      h = ((h ^ c) * 16777619) & 0x7fffffff;
    }
    return h;
  }

  Future<void> _prepara() async {
    final parole = {for (final e in g.catalogo.tutti) e.parola}.toList()..sort((a, b) => _hash(a).compareTo(_hash(b)));
    final passo = (lato / 2 - 60) / math.sqrt(parole.length + 1);
    _stelle = [
      for (var i = 0; i < parole.length; i++)
        _Stella(
          parole[i],
          Offset(lato / 2, lato / 2) +
              Offset.fromDirection(i * 2.399963, passo * math.sqrt(i + 1) + (_hash(parole[i]) % 17 - 8).toDouble()),
        ),
    ];
    final dati = widget.prova ?? await g.scaricaMappa();
    if (!mounted) return;
    if (dati == null) {
      setState(() {
        _carica = false;
        _offline = true;
      });
      return;
    }
    _soglia = (dati['soglia'] as num? ?? 5).toInt();
    final sett = dati['settimana'] as Map? ?? const {};
    _trovateSett = (sett['trovate'] as num? ?? 0).toInt();
    _obiettivo = (sett['obiettivo'] as num? ?? 100).toInt();
    final mondo = dati['parole'] as Map? ?? const {};
    for (final s in _stelle) {
      final x = mondo[s.parola];
      if (x is Map) {
        s.conta = (x['c'] as num? ?? 0).toInt();
        s.accesa = x['s'] == true;
        s.chi = (x['chi'] ?? '').toString();
        s.quando = x['quando']?.toString();
      }
    }
    // costellazioni: ogni stella accesa si collega alla stella accesa più vicina per significato
    final accese = _stelle.where((s) => s.accesa).toList();
    final linee = <(Offset, Offset)>[];
    for (final a in accese) {
      _Stella? migliore;
      var m = .25;
      for (final b in accese) {
        if (identical(a, b)) continue;
        final v = g.sasd.vicinanza(a.parola, b.parola) ?? 0;
        if (v > m) {
          m = v;
          migliore = b;
        }
      }
      if (migliore != null) linee.add((a.pos, migliore.pos));
    }
    setState(() {
      _linee = linee;
      _carica = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _centra());
  }

  void _centra() {
    if (!mounted) return;
    final schermo = MediaQuery.of(context).size;
    final scala = (schermo.width / lato) * 1.6;
    _vista.value = Matrix4.identity()
      ..translate(schermo.width / 2 - lato / 2 * scala, (schermo.height * .42) - lato / 2 * scala)
      ..scale(scala);
  }

  bool _calda(_Stella s) => !s.accesa && s.conta >= _soglia - 2 && s.conta > 0;

  void _tocca(Offset p) {
    _Stella? vicina;
    var d = 30.0;
    for (final s in _stelle) {
      final dd = (s.pos - p).distance;
      if (dd < d) {
        d = dd;
        vicina = s;
      }
    }
    if (vicina != null) _dettaglio(vicina);
  }

  Future<void> _dettaglio(_Stella s) async {
    final vicine = <(String, double)>[];
    if (s.accesa) {
      for (final o in _stelle) {
        if (o.parola == s.parola) continue;
        final v = g.sasd.vicinanza(s.parola, o.parola);
        if (v != null) vicine.add((o.accesa ? o.parola : '?' * o.parola.length, v));
      }
      vicine.sort((a, b) => b.$2.compareTo(a.$2));
    }
    final futuro = s.accesa && widget.prova == null ? g.parolaMappa(s.parola) : null;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 22,
          child: s.accesa ? _schedaAccesa(s, vicine.take(6).toList(), futuro) : _schedaSpenta(s),
        ),
      ),
    );
  }

  Widget _schedaSpenta(_Stella s) {
    final mancano = (_soglia - s.conta).clamp(0, _soglia);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(List.filled(s.parola.length, '_').join(' '), style: serif(24, spacing: .1)),
        const Spacer(),
        if (_calda(s))
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: const Color(0x33FF9E40), borderRadius: BorderRadius.circular(8)),
            child: const Text('PAROLA CALDA', style: TextStyle(color: Color(0xFFFFB566), fontSize: 11, fontWeight: FontWeight.w800)),
          ),
      ]),
      const SizedBox(height: 4),
      Text('Parola nascosta · ${s.parola.length} lettere', style: const TextStyle(color: kSmorto)),
      const SizedBox(height: 14),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: s.conta / _soglia, minHeight: 10, color: kCiano, backgroundColor: const Color(0x22FFFFFF)),
      ),
      const SizedBox(height: 8),
      Text('Scoperta ${s.conta} volte su $_soglia da tutti i giocatori',
          style: const TextStyle(color: kTesto, fontSize: 15, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      Text(
          mancano <= 1
              ? 'Manca una sola scoperta: chi la trova o la usa in una partita la accende per tutti e diventa il suo Scopritore.'
              : 'Mancano $mancano scoperte. Si accende quando i giocatori la trovano o la usano come tentativo nelle partite.',
          style: const TextStyle(color: kSmorto, fontSize: 13.5, height: 1.4)),
    ]);
  }

  Widget _schedaAccesa(_Stella s, List<(String, double)> vicine, Future<Map<String, dynamic>?>? futuro) {
    String quando(String? iso) {
      final d = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
      if (d == null) return '';
      return ' il ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    }

    Widget chip(String t, {bool oro = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: oro ? const Color(0x33E9C88D) : const Color(0xFF241C4A),
            border: Border.all(color: oro ? kBordoOro : const Color(0xFF4E4392)),
          ),
          child: Text(t, style: TextStyle(color: oro ? kOroChiaro : kTesto, fontSize: 14)),
        );

    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.auto_awesome, color: kOro, size: 26),
        const SizedBox(width: 10),
        Expanded(child: Text(s.parola.toUpperCase(), style: serif(28, spacing: .14))),
      ]),
      const SizedBox(height: 6),
      Text(
          s.chi.isNotEmpty ? 'Accesa da @${s.chi}${quando(s.quando)} · Scopritore' : 'Accesa${quando(s.quando)} da un giocatore anonimo',
          style: const TextStyle(color: kOro, fontSize: 14, fontWeight: FontWeight.w600)),
      Text('Scoperta o usata ${s.conta} volte', style: const TextStyle(color: kSmorto, fontSize: 13)),
      const SizedBox(height: 16),
      const Text('Parole al suo interno', style: TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700)),
      const Text('Quelle che i giocatori hanno provato per arrivarci', style: TextStyle(color: kSmorto, fontSize: 12.5)),
      const SizedBox(height: 8),
      FutureBuilder<Map<String, dynamic>?>(
        future: futuro,
        builder: (_, snap) {
          final dentro = [for (final x in (snap.data?['dentro'] as List? ?? const [])) (x as Map)['parola'].toString()];
          if (futuro != null && snap.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator(color: kOro));
          }
          if (dentro.isEmpty) return const Text('Ancora nessuna.', style: TextStyle(color: kSmorto));
          return Wrap(spacing: 8, runSpacing: 8, children: [for (final w in dentro.take(12)) chip(w)]);
        },
      ),
      if (vicine.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text('Stelle vicine', style: TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final v in vicine) chip(v.$1.startsWith('?') ? '${v.$1.length} lettere · nascosta' : v.$1, oro: !v.$1.startsWith('?')),
        ]),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final accese = _stelle.where((s) => s.accesa).length;
    final calde = _stelle.where(_calda).length;
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Mappa universale'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Pannello(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.public, color: kCiano, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                        child: Text('Obiettivo mondiale della settimana',
                            style: TextStyle(color: kTesto, fontSize: 14.5, fontWeight: FontWeight.w700))),
                    Text('$_trovateSett / $_obiettivo', style: serif(16, spacing: 0)),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                        value: (_trovateSett / _obiettivo).clamp(0, 1).toDouble(),
                        minHeight: 9,
                        color: kOro,
                        backgroundColor: const Color(0x22FFFFFF)),
                  ),
                  const SizedBox(height: 6),
                  Text('Parole trovate da tutti i giocatori insieme · ✦ $accese accese su ${_stelle.length} · $calde calde',
                      style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                ]),
              ),
            ),
            Expanded(
              child: _carica
                  ? const Center(child: CircularProgressIndicator(color: kOro))
                  : Stack(children: [
                      InteractiveViewer(
                        transformationController: _vista,
                        constrained: false,
                        minScale: .2,
                        maxScale: 3,
                        boundaryMargin: const EdgeInsets.all(400),
                        child: GestureDetector(
                          onTapUp: (d) => _tocca(d.localPosition),
                          child: AnimatedBuilder(
                            animation: _battito,
                            builder: (_, __) => CustomPaint(
                              size: const Size(lato, lato),
                              painter: _PittoreMappa(_stelle, _linee, _battito.value, _soglia),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xCC110E26),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF3F3578)),
                          ),
                          child: Text(
                            _offline
                                ? 'Senza connessione: la mappa mondiale si aggiorna quando torni online.'
                                : 'Tocca una stella · pizzica per zoomare · ogni parola si accende a $_soglia scoperte',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: kSmorto, fontSize: 12.5),
                          ),
                        ),
                      ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _PittoreMappa extends CustomPainter {
  final List<_Stella> stelle;
  final List<(Offset, Offset)> linee;
  final double t;
  final int soglia;
  _PittoreMappa(this.stelle, this.linee, this.t, this.soglia);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    // anelli guida leggeri
    for (var r = 200.0; r < size.width / 2; r += 200) {
      canvas.drawCircle(centro, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0x14A28BFF));
    }
    // costellazioni
    final pl = Paint()
      ..strokeWidth = 1.6
      ..color = const Color(0x88E9C88D);
    for (final (a, b) in linee) {
      canvas.drawLine(a, b, pl);
    }
    final testo = TextPainter(textDirection: TextDirection.ltr);
    for (final s in stelle) {
      if (s.accesa) {
        canvas.drawCircle(s.pos, 16, Paint()..color = const Color(0x55FFC857)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
        _stella(canvas, s.pos, 9, const Color(0xFFFFF0C7));
        testo.text = TextSpan(text: s.parola, style: const TextStyle(color: Color(0xFFFFEFC9), fontSize: 15, fontWeight: FontWeight.w600));
        testo.layout();
        testo.paint(canvas, s.pos + Offset(-testo.width / 2, 12));
        continue;
      }
      final frazione = (s.conta / soglia).clamp(0.0, 1.0);
      final calda = s.conta > 0 && s.conta >= soglia - 2;
      if (calda) {
        final pulsa = .5 + .5 * math.sin((t + (s.pos.dx % 1)) * 2 * math.pi);
        canvas.drawCircle(s.pos, 9 + 5 * pulsa,
            Paint()..color = Color.fromRGBO(255, 158, 64, .25 + .3 * pulsa)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      }
      canvas.drawCircle(s.pos, calda ? 4.5 : 3, Paint()..color = calda ? const Color(0xFFFFC46B) : const Color(0x99C0BBDA));
      if (frazione > 0) {
        canvas.drawArc(Rect.fromCircle(center: s.pos, radius: 8), -math.pi / 2, 2 * math.pi * frazione, false,
            Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = calda ? const Color(0xFFFFB566) : const Color(0xCC71E1F4));
      }
    }
  }

  void _stella(Canvas canvas, Offset p, double l, Color c) {
    final path = Path()
      ..moveTo(p.dx, p.dy - l)
      ..quadraticBezierTo(p.dx + l * .15, p.dy - l * .15, p.dx + l, p.dy)
      ..quadraticBezierTo(p.dx + l * .15, p.dy + l * .15, p.dx, p.dy + l)
      ..quadraticBezierTo(p.dx - l * .15, p.dy + l * .15, p.dx - l, p.dy)
      ..quadraticBezierTo(p.dx - l * .15, p.dy - l * .15, p.dx, p.dy - l)
      ..close();
    canvas.drawPath(path, Paint()..color = c);
  }

  @override
  bool shouldRepaint(covariant _PittoreMappa o) => true;
}
