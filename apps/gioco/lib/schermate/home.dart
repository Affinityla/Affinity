import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'partita.dart';

/// Home con un solo grande GIOCA (idea 40); sotto Daily e gli enigmi nuovi di Aehtra,
/// le modalità rare nel cassetto «Altre modalità» (idea 42).
class SchermataHome extends StatefulWidget {
  final Gioco gioco;
  const SchermataHome({super.key, required this.gioco});
  @override
  State<SchermataHome> createState() => _SchermataHomeState();
}

class _SchermataHomeState extends State<SchermataHome> {
  Gioco get g => widget.gioco;
  int _nuoviArrivati = 0;

  @override
  void initState() {
    super.initState();
    g.feedback.invia();
    g.scaricaEnigmiAehtra().then((n) {
      if (mounted) setState(() => _nuoviArrivati = n);
    });
  }

  Future<void> _gioca(Modo modo) async {
    var prossimo = true;
    while (prossimo && mounted) {
      final Enigma? e = switch (modo) {
        Modo.daily => g.catalogo.daily(DateTime.now()),
        Modo.aehtra => g.catalogo.nuovoAehtra(g.progressi.risolti),
        Modo.classic => g.catalogo.classic(g.progressi.risolti, livello: g.progressi.livello),
      };
      if (e == null) break;
      final r = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: modo),
      ));
      prossimo = r == true && modo != Modo.daily;
      if (mounted) setState(() {});
    }
  }

  void _altre() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kNotte2,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Altre modalità', style: TextStyle(fontSize: 18, color: kOro, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            for (final m in const [
              ['Filo tematico', '5 enigmi legati da un tema nascosto', Icons.timeline],
              ['Detective', 'Un caso, 5 parole da scoprire', Icons.search],
              ['Enigma infinito', 'Scegli un tema, Aehtra crea gli enigmi', Icons.all_inclusive],
              ['Mappa universale', 'Le parole sbloccate da tutti i giocatori', Icons.public],
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(m[2] as IconData, color: kAzzurro),
                title: Text(m[0] as String),
                subtitle: Text(m[1] as String, style: const TextStyle(color: Colors.white54)),
                trailing: const Text('in arrivo', style: TextStyle(color: kArancio, fontSize: 12)),
              ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pr = g.progressi;
    final dailyFatta = pr.dailyFatta(DateTime.now());
    final nuovo = g.catalogo.nuovoAehtra(pr.risolti);
    return Scaffold(
      body: Cosmo(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(children: [
              const SizedBox(height: 18),
              Row(children: [
                _Chip(Icons.military_tech_outlined, 'Liv. ${pr.livello} · ${pr.grado}'),
                const Spacer(),
                _Chip(Icons.auto_awesome, '${pr.punti} punti'),
              ]),
              const Spacer(flex: 2),
              const Text('AFFINITY',
                  style: TextStyle(fontSize: 44, letterSpacing: 10, color: kOro, fontWeight: FontWeight.w300)),
              const SizedBox(height: 6),
              Text('${pr.risolti.length} parole trovate', style: const TextStyle(color: Colors.white60)),
              const Spacer(flex: 2),
              // il grande GIOCA
              GestureDetector(
                onTap: () => _gioca(Modo.classic),
                child: Container(
                  width: 210,
                  height: 210,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(colors: [Color(0xFFFFB86B), kArancio, Color(0xFFB85A1A)]),
                    boxShadow: [BoxShadow(color: kArancio.withValues(alpha: .55), blurRadius: 50, spreadRadius: 4)],
                  ),
                  child: const Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.play_arrow_rounded, size: 72, color: kNotte),
                      Text('GIOCA', style: TextStyle(fontSize: 26, letterSpacing: 6, color: kNotte, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
              ),
              const Spacer(flex: 2),
              _Scheda(
                icona: Icons.today,
                titolo: 'Daily',
                testo: dailyFatta ? 'Fatta! Torna domani · serie ${pr.serieDaily}' : 'L\'enigma di oggi, uguale per tutti',
                colore: kAzzurro,
                onTap: dailyFatta ? null : () => _gioca(Modo.daily),
              ),
              const SizedBox(height: 10),
              _Scheda(
                icona: Icons.bolt,
                titolo: 'Nuovi enigmi',
                testo: nuovo == null
                    ? 'In arrivo: i nuovi enigmi compaiono qui'
                    : '${g.catalogo.aehtra.length} enigmi nuovi${_nuoviArrivati > 0 ? ' · $_nuoviArrivati appena arrivati' : ''}',
                colore: kViola,
                onTap: nuovo == null ? null : () => _gioca(Modo.aehtra),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _altre,
                icon: const Icon(Icons.expand_less, color: Colors.white54),
                label: const Text('Altre modalità', style: TextStyle(color: Colors.white70)),
              ),
              const SizedBox(height: 6),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icona;
  final String testo;
  const _Chip(this.icona, this.testo);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: kVela, borderRadius: BorderRadius.circular(99), border: Border.all(color: kBordo)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icona, size: 16, color: kOro),
          const SizedBox(width: 6),
          Text(testo, style: const TextStyle(fontSize: 13)),
        ]),
      );
}

class _Scheda extends StatelessWidget {
  final IconData icona;
  final String titolo, testo;
  final Color colore;
  final VoidCallback? onTap;
  const _Scheda({required this.icona, required this.titolo, required this.testo, required this.colore, this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: kVela,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16), border: Border.all(color: colore.withValues(alpha: onTap == null ? .2 : .6))),
            child: Row(children: [
              Icon(icona, color: onTap == null ? Colors.white30 : colore),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titolo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(testo, style: const TextStyle(fontSize: 13, color: Colors.white60)),
                ]),
              ),
              if (onTap != null) const Icon(Icons.chevron_right, color: Colors.white54),
            ]),
          ),
        ),
      );
}
