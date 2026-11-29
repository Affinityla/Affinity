import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/orbi.dart';
import 'partita.dart';

/// Home nello stile del gioco web: intestazione con monete e livello, hero con il
/// castello e la rete, il grande GIOCA, le schede illustrate e la barra in basso.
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

  void _avviso(String t) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t), backgroundColor: const Color(0xFF241C3A), behavior: SnackBarBehavior.floating));

  void _tutte() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 22,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tutte le modalità', style: serif(22)),
            const SizedBox(height: 8),
            for (final m in const [
              ['Classica', 'Enigmi del catalogo, difficoltà adatta a te', true],
              ['Daily', 'La connessione del giorno, uguale per tutti', true],
              ['Nuovi enigmi', 'Gli enigmi appena creati', true],
              ['Filo tematico', '5 enigmi legati da un tema nascosto', false],
              ['Detective', 'Un caso, 5 parole da scoprire', false],
              ['Enigma infinito', 'Scegli un tema, gli enigmi nascono al momento', false],
              ['Mappa universale', 'Le parole sbloccate da tutti i giocatori', false],
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m[0] as String, style: const TextStyle(fontSize: 16, color: kTesto, fontWeight: FontWeight.w600)),
                      Text(m[1] as String, style: const TextStyle(fontSize: 13, color: kSmorto)),
                    ]),
                  ),
                  Text((m[2] as bool) ? 'disponibile' : 'in arrivo',
                      style: TextStyle(fontSize: 12, color: (m[2] as bool) ? kCiano : kOro)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  void _profilo() {
    final pr = g.progressi;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 22,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('IL TUO SPAZIO', style: TextStyle(letterSpacing: 3, fontSize: 12, color: Color(0xFFD9C5ED))),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: kOro, width: 1.5),
                  image: DecorationImage(image: AssetImage(kImgArte('avatar')), fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: 14),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(pr.grado, style: serif(22)),
                Text('Livello ${pr.livello} · ${pr.punti} punti', style: const TextStyle(color: kSmorto)),
              ]),
            ]),
            const SizedBox(height: 14),
            for (final r in [
              ['Parole trovate', '${pr.risolti.length}'],
              ['Partite giocate', '${pr.partite}'],
              ['Serie Daily', '${pr.serieDaily} (record ${pr.recordSerie})'],
            ])
              Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1738),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF3F3578)),
                ),
                child: Row(children: [
                  Text(r[0], style: const TextStyle(fontSize: 16, color: kTesto)),
                  const Spacer(),
                  Text(r[1], style: const TextStyle(fontSize: 16, color: kOro, fontWeight: FontWeight.w700)),
                ]),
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
      backgroundColor: kInchiostro,
      body: Cosmo(
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            // intestazione: logo, monete e livello, menu
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Container(
                padding: const EdgeInsets.only(bottom: 8),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x45D5AF6A)))),
                child: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/grafica/icona.png', width: 42, height: 42)),
                  const SizedBox(width: 10),
                  Text('AFFINITY', style: serif(18, spacing: .18)),
                  const Spacer(),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${pr.punti} punti', style: const TextStyle(color: kOro, fontWeight: FontWeight.w700, fontSize: 15)),
                    Text('LV ${pr.livello} · ${pr.risolti.length} PAROLE',
                        style: const TextStyle(color: Color(0xFFB9B2DF), fontSize: 10, letterSpacing: 1.2)),
                  ]),
                  const SizedBox(width: 10),
                  _Quadrato(icona: Icons.menu, onTap: _profilo),
                ]),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  _Hero(onGioca: () => _gioca(Modo.classic)),
                  const SizedBox(height: 14),
                  _SchedaArte(
                    arte: 'carte',
                    titolo: 'NUOVI ENIGMI',
                    conteggio: g.catalogo.aehtra.length,
                    testo: nuovo == null
                        ? 'Qui compaiono gli enigmi appena creati'
                        : 'Prova gli enigmi appena creati${_nuoviArrivati > 0 ? ' · $_nuoviArrivati nuovi' : ''}',
                    bordo: kCiano,
                    altezza: 118,
                    onTap: nuovo == null ? null : () => _gioca(Modo.aehtra),
                  ),
                  const SizedBox(height: 18),
                  Text('Gioca a modo tuo', style: serif(26, color: kOroTitolo, spacing: .04)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: _SchedaArte(
                        arte: 'avventura',
                        titolo: 'DAILY',
                        testo: dailyFatta ? 'Fatta! Serie ${pr.serieDaily}' : 'La connessione del giorno',
                        onTap: dailyFatta ? null : () => _gioca(Modo.daily),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: _SchedaArte(
                        arte: 'arena',
                        titolo: 'CLASSICA',
                        testo: '${g.catalogo.totale} enigmi',
                        onTap: () => _gioca(Modo.classic),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 11),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _tutte,
                      child: Ink(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xCC231D46),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: kBordoOro),
                        ),
                        child: const Row(children: [
                          Text('Tutte le modalità', style: TextStyle(color: kOro, fontSize: 18, fontWeight: FontWeight.w600)),
                          Spacer(),
                          Text('7 giochi ›', style: TextStyle(color: kViola, fontSize: 14, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _Dock(
              onHome: () {},
              onGioca: () => _gioca(Modo.classic),
              onShop: () => _avviso('Il negozio arriva presto'),
              onProfilo: _profilo,
            ),
          ]),
        ),
      ),
    );
  }
}

class _Quadrato extends StatelessWidget {
  final IconData icona;
  final VoidCallback onTap;
  const _Quadrato({required this.icona, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            width: 52,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: const Color(0xFF3A2E6E),
              border: Border.all(color: const Color(0xFF6E5DB0)),
            ),
            child: Icon(icona, color: kOro),
          ),
        ),
      );
}

/// Il riquadro grande con castello, rete neurale e il pulsante GIOCA.
class _Hero extends StatelessWidget {
  final VoidCallback onGioca;
  const _Hero({required this.onGioca});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 300,
          decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage(kImgSfondo), fit: BoxFit.cover),
            boxShadow: [BoxShadow(color: Color(0xAA090719), blurRadius: 45, offset: Offset(0, 12))],
          ),
          child: Stack(children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xA00B0D23), Color(0x90100D25), Color(0x300B0A1C)],
                  stops: [0, .65, 1],
                ),
              ),
            ),
            _Lato(arte: 'castello', sinistra: true),
            _Lato(arte: 'neurale', sinistra: false),
            Positioned.fill(
              child: Column(children: [
                const SizedBox(height: 14),
                Text('Ogni parola apre una nuova connessione.',
                    style: TextStyle(color: const Color(0xFFC9C0E0).withValues(alpha: .9), fontSize: 14)),
                const Spacer(),
                OrbGioca(dimensione: 158, onTap: onGioca),
                const Spacer(),
              ]),
            ),
          ]),
        ),
      );
}

class _Lato extends StatelessWidget {
  final String arte;
  final bool sinistra;
  const _Lato({required this.arte, required this.sinistra});
  @override
  Widget build(BuildContext context) => Positioned(
        top: 30,
        bottom: 12,
        left: sinistra ? 0 : null,
        right: sinistra ? null : 0,
        width: MediaQuery.of(context).size.width * .36,
        child: Opacity(
          opacity: .7,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => LinearGradient(
              begin: sinistra ? Alignment.centerLeft : Alignment.centerRight,
              end: sinistra ? Alignment.centerRight : Alignment.centerLeft,
              colors: const [Colors.white, Colors.transparent],
            ).createShader(r),
            child: Image.asset(kImgArte(arte), fit: BoxFit.cover),
          ),
        ),
      );
}

/// Scheda illustrata (modecard del web) con titolo in Georgia.
class _SchedaArte extends StatelessWidget {
  final String arte, titolo, testo;
  final int? conteggio;
  final Color? bordo;
  final double altezza;
  final VoidCallback? onTap;
  const _SchedaArte(
      {required this.arte, required this.titolo, required this.testo, this.conteggio, this.bordo, this.altezza = 128, this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? .65 : 1,
          child: Container(
            height: altezza,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: bordo ?? kBordoOro, width: bordo == null ? 1 : 1.4),
              image: DecorationImage(image: AssetImage(kImgArte(arte)), fit: BoxFit.cover),
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x000D0B20), Color(0xB80D0B20), Color(0xFF151027)],
                  stops: [0, .5, .95],
                ),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Flexible(
                    child: Text(titolo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: serif(21, color: const Color(0xFFFFF1CD), spacing: .04)
                            .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 5, offset: Offset(0, 2))])),
                  ),
                  if (conteggio != null) Text('  · $conteggio', style: serif(15, color: kOroTitolo, spacing: 0)),
                ]),
                const SizedBox(height: 3),
                Text(testo, style: const TextStyle(fontSize: 13.5, color: Color(0xFFDDD4EF), fontWeight: FontWeight.w500)),
              ]),
            ),
          ),
        ),
      );
}

/// La barra in basso del web: Home · Gioca · Shop · Profilo.
class _Dock extends StatelessWidget {
  final VoidCallback onHome, onGioca, onShop, onProfilo;
  const _Dock({required this.onHome, required this.onGioca, required this.onShop, required this.onProfilo});
  @override
  Widget build(BuildContext context) {
    Widget voce(IconData i, String t, VoidCallback f, {bool attiva = false}) => Expanded(
          child: InkWell(
            onTap: f,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
              if (attiva)
                Positioned(
                  top: -8,
                  child: Container(
                    width: 36,
                    height: 3,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF3DFA6),
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
                      boxShadow: [BoxShadow(color: Color(0xE6F3DFA6), blurRadius: 12)],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(i, size: 27, color: attiva ? const Color(0xFFF3DFA6) : const Color(0xFF9D95D4)),
                  const SizedBox(height: 3),
                  Text(t,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: attiva ? const Color(0xFFF3DFA6) : const Color(0xFF9D95D4))),
                ]),
              ),
            ]),
          ),
        );
    return Container(
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: Color(0xE00E0A24),
        border: Border(top: BorderSide(color: Color(0x52D9B46A))),
      ),
      child: Row(children: [
        voce(Icons.home_outlined, 'Home', onHome, attiva: true),
        voce(Icons.grid_view_rounded, 'Gioca', onGioca),
        voce(Icons.shopping_bag_outlined, 'Shop', onShop),
        voce(Icons.person_outline, 'Profilo', onProfilo),
      ]),
    );
  }
}
