import '../servizi/disponibilita_aethra.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';

/// Idea 75: il diario pubblico di Surrexi. Ogni settimana racconta cosa ha imparato dai giocatori.
class SchermataDiario extends StatefulWidget {
  final Gioco gioco;
  final List<Map<String, dynamic>>? prova;
  const SchermataDiario({super.key, required this.gioco, this.prova});
  @override
  State<SchermataDiario> createState() => _SchermataDiarioState();
}

class _SchermataDiarioState extends State<SchermataDiario> {
  List<Map<String, dynamic>>? _pagine;
  bool _errore = false;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    if (widget.prova != null) {
      setState(() => _pagine = widget.prova);
      return;
    }
    if (_errore) setState(() => _errore = false);
    try {
      final r = await widget.gioco.server.get('/api/diario', attesa: const Duration(seconds: 15));
      if (r.statusCode != 200) throw const FormatException();
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _pagine = [for (final x in j['pagine'] as List? ?? const []) Map<String, dynamic>.from(x as Map)]);
    } catch (_) {
      if (mounted) setState(() => _errore = true);
    }
  }

  static const _mesi = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
  String _data(String? iso) {
    final d = DateTime.tryParse(iso ?? '');
    return d == null ? '' : '${d.day} ${_mesi[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'passaporto',
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
              TestataScena(arte: 'atlante', child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                Expanded(child: Text('Il diario di Surrexi', style: serif(24))),
              ])),
              Center(child: Image.asset(kImgPersonaggio('aehtra', 'posa2'), height: 150)),
              const SizedBox(height: 8),
              if (_pagine == null)
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: _errore
                      ? ErroreCaricamento('Il diario di Surrexi non è disponibile.', riprova: _carica)
                      : const Center(child: CircularProgressIndicator(color: kOro)),
                )
              else if (_pagine!.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text('Surrexi scriverà la prima pagina questa settimana, la prossima volta che si sveglia.',
                      textAlign: TextAlign.center, style: TextStyle(color: kSmorto)),
                ),
              for (final p in _pagine ?? const <Map<String, dynamic>>[])
                Pannello(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_data(p['quando'] as String?).toUpperCase(), style: const TextStyle(color: kSmorto, fontSize: 11, letterSpacing: 2)),
                    if ('${p['titolo'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(testoDellaGuida(p['titolo'].toString()), style: serif(19)),
                    ],
                    const SizedBox(height: 8),
                    Text(testoDellaGuida(p['testo'].toString()), style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.5, fontStyle: FontStyle.italic)),
                  ]),
                ),
            ]),
          ),
        ),
      );
}
