import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import '../widget/regali.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/missioni.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/orbi.dart';
import 'admin.dart';
import 'filo.dart';
import 'mappa.dart';
import 'negozio.dart';
import 'partita.dart';
import 'profilo.dart';
import 'prova.dart';
import 'amici.dart';
import 'detective.dart';
import 'diario.dart';
import 'infinito.dart';
import 'lega.dart';
import 'modalita.dart';
import 'online.dart';
import 'stagione.dart';
import 'party.dart';
import 'ruota.dart';
import 'minigiochi.dart';
import 'avventura.dart';
import 'stanze.dart';
import 'tutorial.dart';
import '../servizi/stagioni.dart';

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

  /// Link affinity://amico/AFF-… (QR del profilo) e affinity://enigma/<id> (enigmi condivisi).
  StreamSubscription<Uri>? _link;
  String? _ultimoLink;

  Future<void> _apriLink(Uri u) async {
    final testo = u.toString();
    if (testo == _ultimoLink || !mounted) return;
    _ultimoLink = testo;
    final valore = Uri.decodeComponent(u.pathSegments.isNotEmpty ? u.pathSegments.first : '');
    if (u.host == 'amico' && valore.isNotEmpty) {
      if (!g.account.registrato) {
        _avvisa('Crea un account dal profilo per aggiungere amici.');
        return;
      }
      if (valore == g.account.codice) return;
      final (_, e) = await g.account.acc('amico-aggiungi', {'codice': valore});
      _avvisa(e ?? 'Amicizia fatta! Lo trovi in Amici.');
      _contaSfide();
    } else if (u.host == 'enigma' && valore.isNotEmpty) {
      final e = g.catalogo.perId(valore);
      if (e == null) {
        _avvisa('Non trovo questo enigma: aggiorna il gioco.');
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'ENIGMA CONDIVISO'),
      ));
      if (mounted) setState(() {});
    }
  }

  void _avvisa(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: const Color(0xFF241C3A)));
  }

  @override
  void dispose() {
    _link?.cancel();
    super.dispose();
  }
  int _nuoviArrivati = 0;
  int _daApprovare = 0, _inRevisione = 0;

  /// Solo per l'admin: quanti enigmi di Aehtra aspettano una decisione.
  Future<void> _contaRevisione() async {
    if (!g.account.admin) return;
    final (j, e) = await g.account.gestione('enigmi?filtro=nuovi');
    if (e != null || j == null || !mounted) return;
    final c = j['conta'] as Map? ?? const {};
    setState(() {
      _daApprovare = (c['nuovo'] as num? ?? 0).toInt();
      _inRevisione = (c['revisione'] as num? ?? 0).toInt();
    });
  }

  int _sfideDaGiocare = 0;

  Future<void> _contaSfide() async {
    if (!g.account.registrato) return;
    final (j, e) = await g.account.acc('sfide');
    if (e != null || j == null || !mounted) return;
    setState(() => _sfideDaGiocare = (j['sfide'] as List? ?? const []).where((x) => x is Map && x['mio'] == null).length);
  }

  /// Idea 92: calendario di 7 giorni con premi crescenti, forziere al 7°.
  /// Idea 18: il lunedì (o alla prima apertura della settimana) il riassunto della settimana passata.
  Future<void> _riepilogo() async {
    final oggi = DateTime.now();
    final lunedi = DateTime(oggi.year, oggi.month, oggi.day).subtract(Duration(days: oggi.weekday - 1));
    final chiave = Progressi.giorno(lunedi);
    if (g.prefs.getString('affinity-riepilogo') == chiave) return;
    final inizio = lunedi.subtract(const Duration(days: 7));
    final sett = [
      for (final x in g.progressi.storico)
        if (DateTime.tryParse('${x['q']}') case final d? when !d.isBefore(inizio) && d.isBefore(lunedi)) x
    ];
    await g.prefs.setString('affinity-riepilogo', chiave);
    if (sett.length < 3 || !mounted) return;
    final vinte = sett.where((x) => x['r'] == true).toList();
    final veloce = vinte.isEmpty ? null : (vinte..sort((a, b) => (a['s'] as num).compareTo(b['s'] as num))).first;
    final indizi = vinte.isEmpty ? 0.0 : vinte.map((x) => (x['i'] as num).toDouble()).reduce((a, b) => a + b) / vinte.length;
    final giorni = {for (final x in sett) '${x['q']}'.substring(0, 10)}.length;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        title: Text('La tua settimana', style: serif(23)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('🎮 ${sett.length} partite in $giorni giorni', style: const TextStyle(color: kTesto, height: 1.7)),
          Text('🏆 ${vinte.length} parole trovate (${(100 * vinte.length / sett.length).round()}%)', style: const TextStyle(color: kTesto, height: 1.7)),
          if (vinte.isNotEmpty) Text('💡 ${indizi.toStringAsFixed(1).replaceAll('.', ',')} indizi in media', style: const TextStyle(color: kTesto, height: 1.7)),
          if (veloce != null) Text('⚡ La più veloce: «${veloce['p']}» in ${veloce['s']} s', style: const TextStyle(color: kTesto, height: 1.7)),
          const SizedBox(height: 8),
          Text(
              vinte.length >= sett.length * .7
                  ? 'Aehtra: «Settimana da campione. Questa la metto nel diario.»'
                  : vinte.length >= sett.length * .4
                      ? 'Aehtra: «Buon ritmo. Questa settimana proviamo a salire.»'
                      : 'Aehtra: «Le parole difficili ti stanno allenando. Si vede.»',
              style: const TextStyle(color: kCiano, fontStyle: FontStyle.italic)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Avanti!', style: TextStyle(color: kOroChiaro)))],
      ),
    );
  }

  Future<void> _premioAccesso() async {
    final giorno = Obiettivi.accessoDiOggi(g.progressi);
    if (giorno == null || !mounted) return;
    final (monete, oggetto) = await Obiettivi.ritiraAccesso(g.progressi, giorno);
    if (!mounted) return;
    setState(() {});
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        child: Pannello(
          raggio: 22,
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(giorno == 7 ? 'Il forziere!' : 'Bentornato!', style: serif(24)),
            const SizedBox(height: 4),
            Text('Giorno $giorno di 7 · torna domani per il premio dopo', style: const TextStyle(color: kSmorto, fontSize: 13)),
            const SizedBox(height: 14),
            Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
              for (var i = 1; i <= 7; i++)
                Container(
                  width: 52,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: i == giorno ? const Color(0x33E9C88D) : (i < giorno ? const Color(0x2266E9AE) : const Color(0xFF1B1738)),
                    border: Border.all(color: i == giorno ? kOro : (i < giorno ? const Color(0x997BE0A0) : const Color(0xFF3F3578))),
                  ),
                  child: Column(children: [
                    Text(i == 7 ? '🎁' : '$i', style: serif(16, spacing: 0)),
                    const SizedBox(height: 2),
                    Text('${Obiettivi.premiAccesso[i - 1]}', style: const TextStyle(color: kOroChiaro, fontSize: 11)),
                    if (i < giorno) const Icon(Icons.check, color: Color(0xFF7BE0A0), size: 13),
                  ]),
                ),
            ]),
            const SizedBox(height: 14),
            Monete(monete, dimensione: 24),
            if (oggetto != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('+ $oggetto', style: const TextStyle(color: kCiano, fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 16),
            PulsanteOro('Ritira', altezza: 46, dimensione: 16, onTap: () => Navigator.pop(c)),
          ]),
        ),
      ),
    );
  }

  Future<void> _ritiraMissione(String id) async {
    final n = await Obiettivi.ritira(g.progressi, id);
    if (!mounted || n == 0) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: const Color(0xFF1E3A2C), content: Text('Missione completata: +$n monete')));
  }

  Future<void> _rivincita(Enigma e) async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'RIVINCITA'),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _sfidaLoki(Enigma e) async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'SFIDA DI LOKI'),
    ));
    if (!mounted) return;
    final vinta = await g.chiudiSfidaLoki(e);
    if (!mounted) return;
    setState(() {});
    if (vinta) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: const Color(0xFF1E3A2C),
        content: Text('LOKI: «Va bene, stavolta hai vinto tu.» +${Gioco.premioLoki} monete'),
      ));
    }
  }

  Future<void> _apriAdmin() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataAdmin(gioco: g)));
    if (!mounted) return;
    setState(() {});
    _contaRevisione();
    g.scaricaEnigmiAehtra().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void initState() {
    super.initState();
    g.feedback.invia();
    g.pubblicita.avvia();
    g.scaricaEnigmiAehtra().then((n) {
      if (mounted) setState(() => _nuoviArrivati = n);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!Platform.environment.containsKey('FLUTTER_TEST') && SchermataTutorial.daMostrare(g)) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataTutorial(gioco: g)));
        if (mounted) setState(() {});
      }
      await _premioAccesso();
      if (!Platform.environment.containsKey('FLUTTER_TEST')) await _riepilogo();
    });
    g.scaricaDifficolta();
    g.scaricaModificheCatalogo();
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      try {
        _link = AppLinks().uriLinkStream.listen(_apriLink, onError: (_) {});
      } catch (_) {}
    }
    g.scaricaEvento().then((_) {
      if (mounted) setState(() {});
    });
    _contaSfide();
    g.dailyDiOggi().then((_) {
      if (mounted) setState(() {});
    });
    g.account.aggiorna().then((_) => g.account.ritiraRegali()).then((l) {
      if (!mounted) return;
      setState(() {});
      _contaRevisione();
      if (l.isNotEmpty) mostraRegali(context, l);
    });
  }

  Future<void> _gioca(Modo modo) async {
    var prossimo = true;
    while (prossimo && mounted) {
      final Enigma? e = switch (modo) {
        Modo.daily => await g.dailyDiOggi(),
        Modo.aehtra => g.catalogo.nuovoAehtra(g.progressi.risolti),
        Modo.classic || Modo.filo => g.enigmaPerTe(),
      };
      if (e == null) break;
      final r = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: modo),
      ));
      prossimo = r == true && modo != Modo.daily;
      if (mounted) setState(() {});
    }
  }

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
              ['Filo tematico', '5 enigmi legati da un tema nascosto', true],
              ['Detective', 'Un caso, 5 parole da scoprire', true],
              ['Enigma infinito', 'Scegli un tema, gli enigmi nascono al momento', true],
              ['Mappa universale', 'Le parole sbloccate da tutti i giocatori', true],
              ['Lampo', '90 secondi per enigma, bonus per la velocità', true],
              ['Al contrario', 'Scrivi tu gli indizi, Aehtra indovina', true],
              ['Duello dal vivo', 'Stesso enigma, nello stesso momento', true],
              ['Allenamento', 'Il tema in cui vai peggio', true],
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

  Future<void> _apri(Widget pagina) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => pagina));
    if (!mounted) return;
    setState(() {});
    _contaSfide();
  }

  void _profilo() => _apri(SchermataProfilo(gioco: g));
  void _negozio() => _apri(SchermataNegozio(gioco: g));

  @override
  Widget build(BuildContext context) {
    final pr = g.progressi;
    final dailyFatta = pr.dailyFatta(g.oggiDaily);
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
                  GestureDetector(
                    onTap: _negozio,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Monete(pr.monete, dimensione: 15),
                      const SizedBox(height: 2),
                      Text('LV ${pr.livello} · ${pr.punti} PUNTI',
                          style: const TextStyle(color: Color(0xFFB9B2DF), fontSize: 10, letterSpacing: 1.2)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  _Quadrato(icona: Icons.menu, onTap: _profilo),
                ]),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  if (g.account.admin && (_daApprovare > 0 || _inRevisione > 0)) ...[
                    GestureDetector(
                      onTap: _apriAdmin,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: const LinearGradient(colors: [Color(0xFF3B2A78), Color(0xFF241C4A)]),
                          border: Border.all(color: kViola),
                        ),
                        child: Row(children: [
                          const Text('🧩', style: TextStyle(fontSize: 26)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_daApprovare > 0 ? '$_daApprovare enigmi da approvare' : 'Nessun enigma da approvare',
                                  style: const TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700)),
                              Text(
                                  _inRevisione > 0
                                      ? '$_inRevisione rimandati ad Aehtra · ai giocatori vanno solo quelli approvati'
                                      : 'Ai giocatori vanno solo quelli che approvi',
                                  style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                            ]),
                          ),
                          const Icon(Icons.chevron_right, color: kOroChiaro),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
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
                  if (g.sfidaLoki() case final loki?) ...[
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () => _sfidaLoki(loki),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: const LinearGradient(colors: [Color(0xFF3A1430), Color(0xFF1B1738)]),
                          border: Border.all(color: const Color(0xFFE0245E)),
                        ),
                        child: Row(children: [
                          ClipOval(child: Image.asset(kImgPersonaggio('loki', 'base'), width: 58, height: 58, fit: BoxFit.cover)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('LOKI TI SFIDA', style: serif(16, color: const Color(0xFFFF8FB1), spacing: .12)),
                              Text(
                                  g.temaDebole != null
                                      ? '«Ho scelto una parola dove inciampi spesso. Scommetto che non la trovi.»'
                                      : '«Una parola difficile, solo per te. Vediamo.»',
                                  style: const TextStyle(color: kTesto, fontSize: 13, fontStyle: FontStyle.italic, height: 1.3)),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          Column(children: [
                            Monete(Gioco.premioLoki, dimensione: 14),
                            const Text('questa settimana', style: TextStyle(color: kSmorto, fontSize: 10)),
                          ]),
                        ]),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (pr.provaDisponibile) ...[
                    _SchedaProva(
                      grado: pr.prossimoGrado!,
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataProva(gioco: g)));
                        if (mounted) setState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (g.evento != null) ...[
                    _Avviso(
                        icona: g.evento!['tipo'] == 'punti' ? '✨' : '🪙',
                        titolo: g.evento!['titolo'].toString(),
                        testo: 'Fino a ${_finoA(g.evento!['fino'].toString())}: ogni partita vale il doppio di ${g.evento!['tipo'] == 'punti' ? 'punti' : 'monete'}!'),
                    const SizedBox(height: 10),
                  ],
                  if (Gioco.festa() case final f?)
                    if (g.enigmiFesta().isNotEmpty) ...[
                      GestureDetector(
                        onTap: () async {
                          final l = g.enigmiFesta();
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => SchermataPartita(gioco: g, enigma: l.first, modo: Modo.aehtra, titolo: 'SPECIALE ${f.$2.toUpperCase()}')));
                          if (mounted) setState(() {});
                        },
                        child: _Avviso(icona: '🎉', titolo: 'Speciale ${f.$2}', testo: '${g.enigmiFesta().length} enigmi a tema scritti da Aehtra: tocca per giocare'),
                      ),
                      const SizedBox(height: 10),
                    ],
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.05,
                    children: [
                      _Tessera(icona: Icons.celebration_outlined, titolo: 'Party', testo: 'fino a 6 amici', evidenza: true, onTap: () => _apri(SchermataParty(gioco: g))),
                      _Tessera(
                          icona: Icons.person_pin_circle_outlined,
                          titolo: 'Per te',
                          testo: (pr.personale ?? '').endsWith('fatto') && (pr.personale ?? '').startsWith(Progressi.giorno(DateTime.now())) ? 'fatto, a domani' : 'enigma di oggi +40',
                          onTap: () async {
                            await giocaPersonale(context, g);
                            if (mounted) setState(() {});
                          }),
                      _Tessera(
                          icona: Icons.star_outline_rounded,
                          titolo: 'Della settimana',
                          testo: 'l\'enigma dei giocatori',
                          onTap: () async {
                            final e = await g.enigmaSettimana();
                            if (!context.mounted) return;
                            if (e == null) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(const SnackBar(content: Text('Questa settimana ancora nessun enigma dei giocatori: creane uno tu!')));
                              return;
                            }
                            await _apri(SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'ENIGMA DELLA SETTIMANA · DI @${e.autore}'));
                          }),
                      _Tessera(icona: Icons.map_outlined, titolo: 'Avventura', testo: 'mondi e stelle', onTap: () => _apri(SchermataAvventura(gioco: g))),
                      _Tessera(icona: Icons.meeting_room_outlined, titolo: 'Stanze', testo: '2 contro 2, battaglia', onTap: () => _apri(SchermataStanze(gioco: g))),
                      _Tessera(icona: Icons.auto_awesome_outlined, titolo: 'Costellazioni', testo: 'i tuoi temi', onTap: () => _apri(SchermataCostellazioni(gioco: g))),
                      _Tessera(icona: Icons.extension_outlined, titolo: 'Minigiochi', testo: 'Catena, Intruso, Ponte…', onTap: () => _apri(SchermataMinigiochi(gioco: g))),
                      _Tessera(
                          icona: Icons.casino_outlined,
                          titolo: 'Ruota',
                          testo: pr.ruotaGiorno == Progressi.giorno(DateTime.now()) ? 'domani di nuovo' : 'giro gratis!',
                          evidenza: pr.ruotaGiorno != Progressi.giorno(DateTime.now()),
                          onTap: () => _apri(SchermataRuota(gioco: g))),
                      _Tessera(
                          icona: Icons.auto_stories_outlined,
                          titolo: 'Stagione ${Stagioni.numero()}',
                          testo: 'pass livello ${Stagioni.livello(pr.stagioneN == Stagioni.numero() ? pr.stagionePS : 0)}',
                          onTap: () => _apri(SchermataStagione(gioco: g))),
                      _Tessera(icona: Icons.emoji_events_outlined, titolo: 'Lega', testo: 'della settimana', onTap: () => _apri(SchermataLega(gioco: g))),
                      _Tessera(
                          icona: Icons.people_alt_outlined,
                          titolo: 'Amici',
                          testo: _sfideDaGiocare > 0 ? '$_sfideDaGiocare sfide per te' : 'e sfide',
                          evidenza: _sfideDaGiocare > 0,
                          onTap: () => _apri(SchermataAmici(gioco: g))),
                      _Tessera(icona: Icons.search, titolo: 'Detective', testo: 'un caso di Aehtra', onTap: () => _apri(SchermataDetective(gioco: g))),
                      _Tessera(icona: Icons.all_inclusive, titolo: 'Infinito', testo: 'il tema lo scegli tu', onTap: () => _apri(SchermataInfinito(gioco: g))),
                      _Tessera(icona: Icons.menu_book_outlined, titolo: 'Diario', testo: 'di Aehtra', onTap: () => _apri(SchermataDiario(gioco: g))),
                      _Tessera(
                          icona: Icons.emoji_events,
                          titolo: 'Torneo',
                          testo: [DateTime.saturday, DateTime.sunday].contains(DateTime.now().weekday) ? 'aperto ora!' : 'del weekend',
                          evidenza: [DateTime.saturday, DateTime.sunday].contains(DateTime.now().weekday),
                          onTap: () => _apri(SchermataTorneo(gioco: g))),
                      _Tessera(icona: Icons.leaderboard_outlined, titolo: 'Classifica', testo: 'globale e amici', onTap: () => _apri(SchermataClassifica(gioco: g))),
                      _Tessera(icona: Icons.bolt, titolo: 'Lampo', testo: '90 secondi, bonus', onTap: () async {
                        await giocaLampo(context, g);
                        if (mounted) setState(() {});
                      }),
                      _Tessera(
                          icona: Icons.swap_horiz_rounded,
                          titolo: 'Al contrario',
                          testo: 'indovina Aehtra',
                          onTap: () => _apri(SchermataContrario(gioco: g))),
                      _Tessera(icona: Icons.sports_kabaddi_outlined, titolo: 'Duello', testo: 'dal vivo', onTap: () => _apri(SchermataDuello(gioco: g))),
                      _Tessera(icona: Icons.fitness_center, titolo: 'Allenamento', testo: g.temaDebole ?? 'punti deboli', onTap: () async {
                        await giocaAllenamento(context, g);
                        if (mounted) setState(() {});
                      }),
                      _Tessera(icona: Icons.edit_note_rounded, titolo: 'Crea', testo: 'un tuo enigma', onTap: () => _apri(SchermataCreaEnigma(gioco: g))),
                      _Tessera(icona: Icons.collections_bookmark_outlined, titolo: 'Parole', testo: 'la tua collezione', onTap: () => _apri(SchermataParole(gioco: g))),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _MissioniDelGiorno(lista: Obiettivi.oggi(g.progressi), onRitira: _ritiraMissione),
                  if (Obiettivi.ripasso(g) case final rip?) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => _rivincita(rip),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xFF1B1738),
                          border: Border.all(color: kCiano.withValues(alpha: .6)),
                        ),
                        child: Row(children: [
                          const Icon(Icons.replay_circle_filled_outlined, color: kCiano, size: 30),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('Rivincita', style: TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700)),
                              Text('Una parola che ti era sfuggita · ${rip.parola.length} lettere, indizi in un altro ordine',
                                  style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                            ]),
                          ),
                          const Icon(Icons.chevron_right, color: kOroChiaro),
                        ]),
                      ),
                    ),
                  ],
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
                  _SchedaArte(
                    arte: 'trofei',
                    titolo: 'FILO TEMATICO',
                    testo: '5 parole, un tema nascosto: scoprilo prima della fine',
                    bordo: kViola,
                    altezza: 112,
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataFilo(gioco: g)));
                      if (mounted) setState(() {});
                    },
                  ),
                  const SizedBox(height: 11),
                  _SchedaArte(
                    arte: 'passaporto',
                    titolo: 'MAPPA UNIVERSALE',
                    testo: 'Le parole che tutti i giocatori accendono insieme',
                    bordo: kOro,
                    altezza: 112,
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataMappa(gioco: g)));
                      if (mounted) setState(() {});
                    },
                  ),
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
              onShop: _negozio,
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

/// Idea 91: le 3 missioni del giorno con il pulsante per ritirare il premio.
class _MissioniDelGiorno extends StatelessWidget {
  final List<Map<String, dynamic>> lista;
  final void Function(String id) onRitira;
  const _MissioniDelGiorno({required this.lista, required this.onRitira});
  @override
  Widget build(BuildContext context) => Pannello(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.flag_circle_outlined, color: kOro, size: 22),
            const SizedBox(width: 8),
            Text('Missioni del giorno', style: serif(17)),
            const Spacer(),
            Text('${lista.where((x) => x['ritirata'] == true).length}/${lista.length}', style: const TextStyle(color: kSmorto, fontSize: 13)),
          ]),
          const SizedBox(height: 6),
          for (final x in lista)
            Builder(builder: (_) {
              final m = Missione.per(x['id'] as String);
              final prog = x['prog'] as int;
              final fatta = prog >= m.obiettivo, ritirata = x['ritirata'] == true;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Icon(ritirata ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: ritirata ? const Color(0xFF7BE0A0) : (fatta ? kOro : kSmorto), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.testo,
                          style: TextStyle(
                              color: ritirata ? kSmorto : kTesto,
                              fontSize: 14,
                              decoration: ritirata ? TextDecoration.lineThrough : null)),
                      if (m.obiettivo > 1 && !ritirata)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                                value: prog / m.obiettivo, minHeight: 5, color: kCiano, backgroundColor: const Color(0x22FFFFFF)),
                          ),
                        ),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  if (fatta && !ritirata)
                    SizedBox(width: 92, child: PulsanteOro('Ritira ${m.premio}', altezza: 34, dimensione: 13, onTap: () => onRitira(m.id)))
                  else
                    Opacity(opacity: ritirata ? .4 : 1, child: Monete(m.premio, dimensione: 13)),
                ]),
              );
            }),
        ]),
      );
}

/// Idea 18: quando il livello basta, il grado nuovo si conquista con una prova.
class _SchedaProva extends StatelessWidget {
  final String grado;
  final VoidCallback onTap;
  const _SchedaProva({required this.grado, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(colors: [Color(0xFF3A2A12), Color(0xFF1B1738)]),
            border: Border.all(color: kOro),
            boxShadow: const [BoxShadow(color: Color(0x40E9C88D), blurRadius: 14)],
          ),
          child: Row(children: [
            const Icon(Icons.workspace_premium_outlined, color: kOro, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Prova di grado: $grado', style: const TextStyle(color: kOroChiaro, fontSize: 15.5, fontWeight: FontWeight.w700)),
                const Text('3 enigmi un po\' sopra il tuo livello: risolvili tutti per salire', style: TextStyle(color: kSmorto, fontSize: 12.5)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: kOroChiaro),
          ]),
        ),
      );
}

String _finoA(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return 'presto';
  const giorni = ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'];
  return '${giorni[d.weekday - 1]} alle ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
}

/// Riquadro in evidenza in Home (eventi a tempo, speciali delle feste).
class _Avviso extends StatelessWidget {
  final String icona, titolo, testo;
  const _Avviso({required this.icona, required this.titolo, required this.testo});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [Color(0x55E9C88D), Color(0x22714BD8)]),
          border: Border.all(color: kOro),
        ),
        child: Row(children: [
          Text(icona, style: const TextStyle(fontSize: 30)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titolo.toUpperCase(), style: serif(17, spacing: .08)),
              Text(testo, style: const TextStyle(color: kTesto, fontSize: 13.5, height: 1.3)),
            ]),
          ),
        ]),
      );
}

class _Tessera extends StatelessWidget {
  final IconData icona;
  final String titolo, testo;
  final bool evidenza;
  final VoidCallback onTap;
  const _Tessera({required this.icona, required this.titolo, required this.testo, required this.onTap, this.evidenza = false});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A2152), Color(0xFF16122E)]),
            border: Border.all(color: evidenza ? kCiano : const Color(0xFF4E4392)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icona, color: evidenza ? kCiano : kOro, size: 28),
            const SizedBox(height: 6),
            Text(titolo, style: serif(15, spacing: .02), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(testo,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(color: evidenza ? kCiano : kSmorto, fontSize: 11.5, fontWeight: evidenza ? FontWeight.w700 : FontWeight.w400)),
          ]),
        ),
      );
}

