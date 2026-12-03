import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';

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

Widget _ritratto(Map p, double raggio) {
  final nome = _ritratti[p['rivale'] ?? p['id']];
  return CircleAvatar(
      radius: raggio,
      backgroundColor: kBordoOro,
      backgroundImage: nome == null ? null : AssetImage('assets/grafica/avatar/avatar_$nome.webp'));
}

Future<void> mostraProfiloRivale(BuildContext context, Map p) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        backgroundColor: const Color(0xFF201B38),
        title: Text(p['nome'], style: serif(24)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          _ritratto(p, 40),
          const SizedBox(height: 12),
          Text('@${p['nick']}', style: const TextStyle(color: kOroChiaro)),
          const Text('Rivale simulato di AFFINITY', style: TextStyle(color: kSmorto)),
          const SizedBox(height: 12),
          Text(p['bio'], textAlign: TextAlign.center, style: const TextStyle(color: kTesto)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Chiudi'))],
      ),
    );

class RivaliClassica extends StatefulWidget {
  final Gioco gioco;
  final bool admin;
  const RivaliClassica({super.key, required this.gioco, this.admin = false});
  @override
  State<RivaliClassica> createState() => _RivaliClassicaState();
}

class _RivaliClassicaState extends State<RivaliClassica> {
  Map<String, dynamic>? dati;
  String? errore;
  String ricerca = '';

  @override
  void initState() {
    super.initState();
    carica();
  }

  Future<void> carica() async {
    final (j, e) = await widget.gioco.account.acc(widget.admin ? 'rivali-calibra' : 'rivali-circuito');
    if (mounted)
      setState(() {
        dati = j;
        errore = e;
      });
  }

  Future<void> modifica(Map p) async {
    final aggiornati = await showDialog<Map<String, dynamic>>(
        context: context, builder: (c) => _Taratura(gioco: widget.gioco, profilo: p));
    if (!mounted) return;
    if (aggiornati != null) {
      setState(() => dati = aggiornati);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profilo aggiornato per le prossime partite.')));
    } else {
      await carica();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (errore != null)
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(errore!, textAlign: TextAlign.center),
        TextButton(onPressed: carica, child: const Text('Riprova'))
      ]));
    if (dati == null) return const Center(child: CircularProgressIndicator());
    final rivali = (dati!['rivali'] as List).whereType<Map>();
    final visibili = rivali.where((p) => "${p['nome']} ${p['nick']}".toLowerCase().contains(ricerca));
    final recenti = (dati!['recenti'] as List).whereType<Map>();
    return RefreshIndicator(
        onRefresh: carica,
        child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text('Circuito dei rivali', style: serif(23, color: kOroChiaro)),
              const SizedBox(height: 6),
              Text('${rivali.length} rivali simulati. Una vittoria nel circuito vale 3 punti, un pareggio 1.',
                  style: const TextStyle(color: kSmorto)),
              if (widget.admin && rivali.length > 10)
                TextField(decoration: const InputDecoration(labelText: 'Cerca per nome o nickname', prefixIcon: Icon(Icons.search)),
                  onChanged: (v) => setState(() => ricerca = v.trim().toLowerCase())),
              if (visibili.isEmpty && ricerca.isNotEmpty) const Text('Nessun rivale trovato.'),
              const SizedBox(height: 12),
              for (final p in visibili)
                Pannello(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: _ritratto(p, 22),
                        title: Text('@${p['nick']}',
                            style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                        subtitle: Text(
                            "${p['punti']} pt · ${p['partite']} sfide · ${p['vinte']} vinte\n${widget.admin ? "Contro giocatori: ${p['umani']['vinte']} vinte su ${p['umani']['partite']}" : p['nome']}",
                            style: const TextStyle(color: kSmorto)),
                        onTap: () => mostraProfiloRivale(context, p),
                        trailing: widget.admin
                            ? IconButton(
                                tooltip: 'Calibra ${p['nome']}',
                                icon: const Icon(Icons.tune_rounded, color: kCiano),
                                onPressed: () => modifica(p))
                            : null)),
              const SizedBox(height: 12),
              Text('Ultime sfide', style: serif(19)),
              if (recenti.isEmpty)
                const Text('Il primo risultato apparirà al termine della prossima sfida.',
                    style: TextStyle(color: kSmorto)),
              for (final m in recenti)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text("${m['a']} · ${m['b']}", style: const TextStyle(color: kTesto)),
                    subtitle: Text(
                        "${m['vincitore'] == null ? 'Pareggio' : "Vince ${m['vincitore']}"} · Tentativi ${m['tentativiA']}–${m['tentativiB']}",
                        style: const TextStyle(color: kSmorto))),
            ]));
  }
}

class _Taratura extends StatefulWidget {
  final Gioco gioco;
  final Map profilo;
  const _Taratura({required this.gioco, required this.profilo});
  @override
  State<_Taratura> createState() => _TaraturaState();
}

class _TaraturaState extends State<_Taratura> {
  static const campi = [
    ('ritmo', 'Tempo medio tra le mosse', 4, 30, ' s'),
    ('pazienza', 'Tentativi prima del prossimo indizio', 1, 5, ''),
    ('precisione', 'Preferenza per le ipotesi più pertinenti', 0, 100, '%'),
    ('curiosita', 'Probabilità di esplorare una pista alternativa', 0, 100, '%'),
  ];
  late final valori = <String, int>{for (final c in campi) c.$1: widget.profilo[c.$1] as int};
  late String nome = widget.profilo['nome'] as String;
  late String nick = widget.profilo['nick'] as String;
  bool salva = false;
  String? errore;

  Future<void> conferma() async {
    setState(() {
      salva = true;
      errore = null;
    });
    final (j, e) = await widget.gioco.account.acc('rivali-calibra',
        {'id': widget.profilo['id'], 'nome': nome.trim(), 'nick': nick.trim().toLowerCase(), 'revisione': widget.profilo['revisione'] ?? 0, ...valori});
    if (!mounted) return;
    if (j != null && e == null) {
      final confermato = (j['rivali'] as List?)?.whereType<Map>().any((p) =>
          p['id'] == widget.profilo['id'] && p['nome'] == nome.trim() && p['nick'] == nick.trim().toLowerCase());
      if (confermato != true) {
        setState(() { salva = false; errore = 'Il server non ha confermato il nuovo nome.'; });
        return;
      }
      Navigator.pop(context, j);
      return;
    }
    setState(() {
      salva = false;
      errore = e ?? 'Salvataggio non riuscito.';
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          scrollable: true,
          backgroundColor: const Color(0xFF201B38),
          title: Text('Calibra ${widget.profilo['nome']}', style: serif(21)),
          content: SizedBox(
              width: 350,
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(initialValue: nome, enabled: !salva, maxLength: 24,
                        decoration: const InputDecoration(labelText: 'Nome del profilo'),
                        onChanged: (v) => nome = v),
                    TextFormField(initialValue: nick, enabled: !salva, maxLength: 16,
                        autocorrect: false, decoration: const InputDecoration(labelText: 'Nickname pubblico', prefixText: '@'),
                        onChanged: (v) => nick = v),
                    for (final c in campi) ...[
                      Text('${c.$2} · ${valori[c.$1]}${c.$5}', style: const TextStyle(color: kTesto)),
                      Slider(
                          value: valori[c.$1]!.toDouble(),
                          min: c.$3.toDouble(),
                          max: c.$4.toDouble(),
                          divisions: c.$4 - c.$3,
                          semanticFormatterCallback: (v) => '${c.$2} ${v.round()}${c.$5}',
                          onChanged: salva ? null : (v) => setState(() => valori[c.$1] = v.round())),
                    ],
                    if (errore != null) Text(errore!, style: const TextStyle(color: kOroChiaro)),
                  ])),
          actions: [
            TextButton(onPressed: salva ? null : () => Navigator.pop(context), child: const Text('Chiudi')),
            FilledButton(onPressed: salva ? null : conferma, child: const Text('Salva'))
          ]);
}
