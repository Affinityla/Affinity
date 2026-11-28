import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'contenuti.dart';
import 'memoria.dart';
import 'nlm.dart';
import 'server.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  runApp(const AehtraApp());
}

const kSfondo = Color(0xFF0D1020);
const kCarta = Color(0xFF161233);
const kViola = Color(0xFF9B7BFF);
const kOro = Color(0xFFE9CF93);

class AehtraApp extends StatelessWidget {
  const AehtraApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Aehtra',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: kSfondo,
          colorScheme: const ColorScheme.dark(primary: kViola, secondary: kOro),
          useMaterial3: true,
        ),
        home: const ChatPage(),
      );
}

class Msg {
  final bool io;
  final String testo;
  final String? nota;
  final bool pensa;
  Msg(this.io, this.testo, {this.nota, this.pensa = false});
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _msgs = <Msg>[];
  final _ctl = TextEditingController();
  final _scroll = ScrollController();
  Memoria? _mem;
  Nlm? _nlm;
  bool _occupata = false;
  bool _mostraSug = true;
  int _aggiornati = 0;

  static const _sug = [
    'Cos\'è una variabile in programmazione?',
    'Come funziona internet?',
    'Dammi un consiglio per giocare meglio',
    'Che cos\'è una rete neurale?',
    'Dimmi qualcosa',
  ];

  @override
  void initState() {
    super.initState();
    _msgs.add(Msg(false,
        'Ciao, sono Aehtra 👋\nSono la rete che impara con te. Se non so una cosa la chiedo al Maestro, la imparo e la volta dopo rispondo io.\n\nScrivi qui sotto oppure tocca un suggerimento.'));
    _avvia();
  }

  Future<void> _avvia() async {
    final m = await Memoria.apri();
    if (!mounted) return;
    setState(() => _mem = m);
    _scaricaLezioni();
    Nlm.apri().then((n) => _nlm = n);
    _caricaBase();
    Contenuti.aggiorna().then((n) async {
      if (n > 0) {
        _nlm = await Nlm.apri();
        await _caricaBase();
      }
      if (n > 0 && mounted) setState(() => _aggiornati += n);
    });
  }

  Future<void> _scaricaLezioni() async {
    final m = _mem;
    if (m == null) return;
    try {
      final r = await Server.lezioni(m.ultimaLezione);
      for (final l in r.lezioni) {
        final q = l['q'], a = l['a'];
        if (q is String && a is String) await m.impara(q, a);
      }
      if (r.lezioni.isNotEmpty) await m.salvaUltimaLezione(r.n);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _caricaBase() async {
    try {
      final f = await Contenuti.file('lezioni.json');
      final m = _mem;
      if (f == null || m == null) return;
      m.caricaBase(jsonDecode(utf8.decode(await f.readAsBytes())) as List);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  /// La rete compone una frase partendo da una parola della domanda.
  Future<String?> _parlaDaSola(String q) async {
    final n = _nlm;
    if (n == null) return null;
    final parole = RegExp(r"[a-zà-ÿ]{4,}").allMatches(q.toLowerCase()).map((m) => m[0]!).toList()
      ..remove('dimmi')
      ..remove('qualcosa');
    parole.shuffle();
    for (final w in [...parole.take(2), null]) {
      final f = await n.parla(w);
      if (f != null) return f;
    }
    return null;
  }

  void _giu() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _invia([String? testo]) async {
    final q = (testo ?? _ctl.text).trim();
    final m = _mem;
    if (q.isEmpty || m == null || _occupata) return;
    HapticFeedback.lightImpact();
    _ctl.clear();
    setState(() {
      _mostraSug = false;
      _occupata = true;
      _msgs.add(Msg(true, q));
    });
    _giu();
    final ricordo = m.ricorda(q);
    if (ricordo != null) {
      await m.segna('auto');
      setState(() {
        _msgs.add(Msg(false, ricordo.a));
        _occupata = false;
      });
      _giu();
      return;
    }
    setState(() => _msgs.add(Msg(false, 'Aehtra sta pensando…', pensa: true)));
    _giu();
    if (q.toLowerCase().startsWith('dimmi qualcosa')) {
      final f = await _parlaDaSola(q);
      setState(() {
        _msgs.removeWhere((x) => x.pensa);
        _msgs.add(Msg(false, f ?? 'Non ho ancora imparato abbastanza parole. Riprova tra poco.',
            nota: f == null ? null : '🧠 frase composta dalla mia rete'));
        _occupata = false;
      });
      _giu();
      return;
    }
    try {
      final a = await Server.chiediMaestro(q);
      await m.impara(q, a);
      await m.segna('maestro');
      HapticFeedback.selectionClick();
      setState(() {
        _msgs.removeWhere((x) => x.pensa);
        _msgs.add(Msg(false, a, nota: '🎓 appena imparato — la prossima volta rispondo io'));
      });
    } catch (e) {
      final f = await _parlaDaSola(q);
      setState(() {
        _msgs.removeWhere((x) => x.pensa);
        if (f != null) {
          _msgs.add(Msg(false, f, nota: '🧠 il Maestro non risponde: ti dico quel che so'));
        } else {
          _msgs.add(Msg(false, e is String ? e : 'Non riesco a collegarmi. Riprova tra poco.'));
        }
      });
    }
    setState(() => _occupata = false);
    _giu();
  }

  @override
  Widget build(BuildContext context) {
    final m = _mem;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1540),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Aehtra', style: TextStyle(color: kOro, fontWeight: FontWeight.w700)),
          Text(
            m == null
                ? 'Apro la memoria…'
                : 'Autonoma ${m.autonomia}% · ${m.quante} cose imparate${_aggiornati > 0 ? ' · $_aggiornati file aggiornati' : ''}',
            style: const TextStyle(fontSize: 12, color: Colors.white60),
          ),
        ]),
      ),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(14),
              children: [
                for (final x in _msgs) _bolla(x),
                if (_mostraSug)
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in _sug)
                      ActionChip(
                        label: Text(s),
                        backgroundColor: kCarta,
                        side: const BorderSide(color: kViola),
                        onPressed: () => _invia(s),
                      ),
                  ]),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: const BoxDecoration(
              color: Color(0xF20E0A20),
              border: Border(top: BorderSide(color: Color(0x22FFFFFF))),
            ),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _ctl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _invia(),
                  decoration: InputDecoration(
                    hintText: 'Scrivi ad Aehtra…',
                    filled: true,
                    fillColor: const Color(0xFF1A1540),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 23,
                backgroundColor: kOro,
                child: IconButton(
                  icon: const Icon(Icons.send_rounded, color: Color(0xFF10091F)),
                  onPressed: _occupata ? null : () => _invia(),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _bolla(Msg x) {
    final colore = x.io ? const Color(0xFF3B2F86) : kCarta;
    return Align(
      alignment: x.io ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .86),
        decoration: BoxDecoration(
          color: colore,
          borderRadius: BorderRadius.circular(18),
          border: x.io ? null : Border.all(color: const Color(0x33FFFFFF)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (x.nota != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(x.nota!, style: const TextStyle(fontSize: 11.5, color: kOro)),
            ),
          Text(x.testo,
              style: TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  fontStyle: x.pensa ? FontStyle.italic : FontStyle.normal,
                  color: x.pensa ? Colors.white60 : Colors.white)),
        ]),
      ),
    );
  }
}
