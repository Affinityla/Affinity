import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import '../widget/regali.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/account.dart' show Regalo;
import '../servizi/missioni.dart';
import '../tema.dart';
import '../versione.dart';
import '../widget/avatar.dart';
import '../widget/orbi.dart';
import '../widget/vfx_cosmici.dart' show ApparizioneCosmica;
import 'admin.dart';
import 'filo.dart';
import 'mappa.dart';
import 'costellazione_personale.dart';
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
import 'bacheca.dart';
import 'club.dart';
import 'categorie.dart';
import 'parla_aethra.dart';
import 'posta.dart';
import 'impostazioni.dart';
import '../servizi/posta.dart';
import '../widget/ritratto_vivo.dart';
import '../servizi/premi.dart' show premiBacheca;
import '../servizi/stagioni.dart';
import '../servizi/beta.dart';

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
    _inviti?.cancel();
    super.dispose();
  }

  /// Inviti a un duello dal vivo: si controllano ogni 8 secondi mentre la Home è aperta.
  Timer? _inviti;
  final _invitiVisti = <String>{};
  bool _invitoAperto = false;

  Future<void> _controllaInviti() async {
    if (!g.account.registrato || _invitoAperto || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    // con l'app in sottofondo o lo schermo spento non si chiede niente al server
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final (j, _) = await g.account.acc('duello-inviti');
    if (!mounted || j == null) return;
    for (final x in (j['inviti'] as List? ?? const [])) {
      final codice = (x as Map)['codice'].toString(), da = x['da'].toString();
      if (!_invitiVisti.add(codice)) continue;
      _invitoAperto = true;
      final si = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1C1838),
          title: Text('Duello dal vivo', style: serif(22)),
          content: Text('@$da ti sfida a un duello: stesso enigma, vince chi trova prima la parola.',
              style: const TextStyle(color: kTesto, height: 1.4)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Rifiuta', style: TextStyle(color: kSmorto))),
            SizedBox(width: 120, child: PulsanteOro('Accetta', altezza: 42, dimensione: 15, onTap: () => Navigator.pop(c, true))),
          ],
        ),
      );
      _invitoAperto = false;
      if (!mounted) return;
      if (si == true) {
        await _apri(SchermataDuello(gioco: g, codiceInvito: codice));
      } else {
        g.account.acc('duello-rifiuta', {'codice': codice});
      }
      return;
    }
  }
  int _nuoviArrivati = 0;
  Map<String, dynamic>? _versioneNuova;
  int _daApprovare = 0, _inRevisione = 0;

  /// Solo per l'admin: quanti enigmi di Aethra aspettano una decisione.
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
    final frase = vinte.length >= sett.length * .7
        ? 'Settimana da campione. Questa la metto nel diario.'
        : vinte.length >= sett.length * .4
            ? 'Buon ritmo. Questa settimana proviamo a salire.'
            : 'Le parole difficili ti stanno allenando. Si vede.';
    await Posta.aggiungi(
        g.prefs,
        Lettera(
          id: 'settimana-$chiave',
          tipo: 'settimana',
          titolo: 'La tua settimana',
          testo: [
            '🎮 ${sett.length} partite in $giorni giorni',
            '🏆 ${vinte.length} parole trovate (${(100 * vinte.length / sett.length).round()}%)',
            if (vinte.isNotEmpty) '💡 ${indizi.toStringAsFixed(1).replaceAll('.', ',')} indizi in media',
            if (veloce != null) '⚡ La più veloce: «${veloce['p']}» in ${veloce['s']} s',
            'Aethra: «$frase»',
          ].join('\n'),
        ));
    if (mounted) setState(() {});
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
    Beta.versioneNuova().then((v) {
      if (mounted && v != null) setState(() => _versioneNuova = v);
    });
    g.pubblicita.avvia();
    g.scaricaEnigmiAehtra().then((n) {
      if (mounted) setState(() => _nuoviArrivati = n);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!Platform.environment.containsKey('FLUTTER_TEST') && SchermataTutorial.daMostrare(g)) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataTutorial(gioco: g)));
        if (mounted) setState(() {});
      }
      if (!Platform.environment.containsKey('FLUTTER_TEST')) await _riepilogo();
    });
    g.scaricaDifficolta();
    g.aggiornaCategorie();
    g.aggiornaEquivalenze();
    g.inviaSconosciute();
    g.scaricaModificheCatalogo();
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      _inviti = Timer.periodic(const Duration(seconds: 15), (_) => _controllaInviti());
    }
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
    g.account.aggiorna().then((_) => _prendiRegali()).then((_) {
      if (mounted) _contaRevisione();
    });
  }

  Future<void> _gioca(Modo modo) async {
    Beta.usa(modo.name);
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

  /// Una sola cosa in evidenza, la più importante del momento.
  List<Widget> _inEvidenza(Enigma? nuovo) {
    final pr = g.progressi;
    Widget? w;
    if (pr.provaDisponibile) {
      w = _SchedaProva(
        grado: pr.prossimoGrado!,
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataProva(gioco: g)));
          if (mounted) setState(() {});
        },
      );
    } else if (g.evento != null) {
      w = _Avviso(
          icona: g.evento!['tipo'] == 'punti' ? '✨' : '🪙',
          titolo: g.evento!['titolo'].toString(),
          testo: 'Fino a ${_finoA(g.evento!['fino'].toString())}: ogni partita vale il doppio di ${g.evento!['tipo'] == 'punti' ? 'punti' : 'monete'}!');
    } else if (Gioco.festa() != null && g.enigmiFesta().isNotEmpty) {
      final f = Gioco.festa()!;
      w = GestureDetector(
        onTap: () async {
          final l = g.enigmiFesta();
          await Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => SchermataPartita(gioco: g, enigma: l.first, modo: Modo.aehtra, titolo: 'SPECIALE ${f.$2.toUpperCase()}')));
          if (mounted) setState(() {});
        },
        child: _Avviso(icona: '🎉', titolo: 'Speciale ${f.$2}', testo: '${g.enigmiFesta().length} enigmi a tema scritti da Aethra: tocca per giocare'),
      );
    } else if ([DateTime.saturday, DateTime.sunday].contains(DateTime.now().weekday)) {
      w = GestureDetector(
        onTap: () => _apri(SchermataTorneo(gioco: g)),
        child: const _Avviso(icona: '🏆', titolo: 'Torneo del weekend', testo: '5 enigmi uguali per tutti: i primi 3 vincono la coppa. Tocca per giocare'),
      );
    } else if (g.sfidaLoki() case final loki?) {
      w = GestureDetector(
        onTap: () => _sfidaLoki(loki),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFF3A1430), Color(0xFF1B1738)]),
            border: Border.all(color: const Color(0xFFE0245E)),
          ),
          child: Row(children: [
            ClipOval(child: Image.asset(kImgPersonaggio('loki', 'base'), width: 52, height: 52, fit: BoxFit.cover)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('LOKI TI SFIDA', style: serif(16, color: const Color(0xFFFF8FB1), spacing: .12)),
                const Text('«Una parola difficile, solo per te. Vediamo.»',
                    style: TextStyle(color: kTesto, fontSize: 13, fontStyle: FontStyle.italic, height: 1.3)),
              ]),
            ),
            Monete(Gioco.premioLoki, dimensione: 14),
          ]),
        ),
      );
    } else if (nuovo != null && _nuoviArrivati > 0) {
      w = GestureDetector(
        onTap: () => _gioca(Modo.aehtra),
        child: _Avviso(icona: '🧩', titolo: 'Nuovi enigmi', testo: '$_nuoviArrivati enigmi appena creati da Aethra: tocca per giocare'),
      );
    }
    return w == null ? const [] : [w, const SizedBox(height: 10)];
  }

  Future<void> _apri(Widget pagina) async {
    Beta.usa(pagina.runtimeType.toString().replaceFirst('Schermata', ''));
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => pagina));
    if (!mounted) return;
    setState(() {});
    _contaSfide();
    if (pagina is! SchermataPosta) _prendiRegali();
  }

  /// Regali e premi arrivati dal server: accreditati in silenzio e messi nella Posta (niente finestre).
  Future<void> _prendiRegali() async {
    if (!g.account.registrato) return;
    final l = await g.account.ritiraRegali();
    final premi = <Regalo>[];
    for (final r in l) {
      if (r.monete > 0 || r.gettoni > 0 || r.scudi > 0 || r.punti > 0 || r.oggetto.isNotEmpty) {
        premi.add(r);
      } else {
        await Posta.aggiungi(g.prefs, letteraDaRegalo(r));
      }
    }
    if (mounted) setState(() {});
    if (premi.isNotEmpty && mounted && ModalRoute.of(context)?.isCurrent == true) {
      await mostraRegali(context, premi);
    }
  }

  void _profilo() => _apri(SchermataProfilo(gioco: g));

  void _voceMenu(String v) => switch (v) {
        'posta' => _apri(SchermataPosta(gioco: g)),
        'profilo' => _profilo(),
        'classifica' => _apri(SchermataClassifica(gioco: g)),
        'amici' => _apri(SchermataAmici(gioco: g)),
        'impostazioni' => _apri(SchermataImpostazioni(gioco: g)),
        'admin' => _apriAdmin(),
        _ => null,
      };
  void _negozio() => _apri(SchermataNegozio(gioco: g));

  @override
  Widget build(BuildContext context) {
    final pr = g.progressi;
    final dailyFatta = pr.dailyFatta(g.oggiDaily);
    final nuovo = g.catalogo.nuovoAehtra(pr.risolti);
    final rip = Obiettivi.ripasso(g);
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(
        intensitaNebulosa: .36,
        accento: kViola,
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
                  Container(
                    width: 48, height: 48,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4A3278), Color(0xFF171632)]), border: Border.all(color: kOroChiaro, width: 1.2), boxShadow: const [BoxShadow(color: Color(0x776F54BA), blurRadius: 13)]),
                    child: Stack(alignment: Alignment.center, children: [
                      ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/grafica/icona.png', width: 45, height: 45, fit: BoxFit.cover)),
                      Positioned(bottom: 1, right: 2, child: Icon(Icons.auto_awesome, size: 12, color: kOroChiaro, shadows: [Shadow(color: kOro, blurRadius: 6)])),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('AFFINITY', maxLines: 1, overflow: TextOverflow.ellipsis, style: serif(22, color: kOroChiaro, spacing: .2).copyWith(fontWeight: FontWeight.w900, shadows: const [Shadow(color: Color(0x99D7A7FF), blurRadius: 13)])),
                        const Text('L’UNIVERSO DELLE PAROLE', maxLines: 1, style: TextStyle(color: kCiano, fontSize: 8, letterSpacing: 1.6, fontWeight: FontWeight.w800)),
                        if (numeroAnteprima.isNotEmpty)
                          const Text(etichettaAnteprima, style: TextStyle(color: kCiano, fontSize: 10, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _negozio,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Monete(pr.monete, dimensione: 15),
                      const SizedBox(height: 2),
                      Text('LV ${pr.livello} · ${pr.punti} XP',
                          style: const TextStyle(color: Color(0xFFB9B2DF), fontSize: 10, letterSpacing: 1.2)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  _Menu(
                    posta: Posta.nonLette(g.prefs) + (Obiettivi.accessoDiOggi(pr) != null ? 1 : 0),
                    admin: g.account.admin,
                    onScelta: _voceMenu,
                  ),
                ]),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  if (_versioneNuova != null) ...[
                    _Avviso(
                        icona: '⬆️',
                        titolo: 'Versione ${_versioneNuova!['nome']} disponibile',
                        testo: (_versioneNuova!['note'] ?? '').toString().isEmpty
                            ? 'Installa la nuova versione per avere le ultime correzioni.'
                            : 'Novità: ${_versioneNuova!['note']}'),
                    const SizedBox(height: 12),
                  ],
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
                                      ? '$_inRevisione rimandati ad Aethra · ai giocatori vanno solo quelli approvati'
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
                  ApparizioneCosmica(
                    child: _Hero(
                      onClassificata: () => _apri(SchermataDuello(gioco: g, cercaSubito: true)),
                      onClassica: () => _apri(SchermataDuello(gioco: g, cercaSubito: true, classificata: false)),
                      onSolo: () => _gioca(Modo.classic),
                      onTornei: () => _apri(SchermataTorneo(gioco: g)),
                      onParty: () => _apri(SchermataParty(gioco: g)),
                      onRuota: () => _apri(SchermataRuota(gioco: g)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    key: const PageStorageKey('home-altre-modalita'),
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                    collapsedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0x995B4E9A))),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xCC9C79E8))),
                    backgroundColor: const Color(0xCC1B1738),
                    collapsedBackgroundColor: const Color(0xDD241D4B),
                    leading: const Icon(Icons.auto_awesome_motion_rounded, color: kCiano),
                    title: Text('Altre modalità', style: serif(19, color: kOroTitolo)),
                    subtitle: const Text('Daily, collezione, minigiochi e progressi', style: TextStyle(color: kSmorto, fontSize: 12)),
                    children: [
                  _SchedaArte(
                    arte: 'avventura',
                    titolo: 'DAILY',
                    testo: dailyFatta ? 'Fatto! Serie di ${pr.serieDaily} giorni' : 'La connessione del giorno, uguale per tutti',
                    bordo: dailyFatta ? const Color(0xFF4E4392) : kOro,
                    altezza: 96,
                    onTap: dailyFatta ? null : () => _gioca(Modo.daily),
                  ),
                  const SizedBox(height: 10),
                  if (_inEvidenza(nuovo).isNotEmpty)
                    ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 6),
                      title: Text('Novità', style: serif(19, color: kOroTitolo)),
                      children: _inEvidenza(nuovo),
                    ),
                  Row(children: [
                    Expanded(
                        child: _Rapido(
                            icona: Icons.person_pin_circle_outlined,
                            titolo: 'Per te',
                            acceso: !((pr.personale ?? '').endsWith('fatto') && (pr.personale ?? '').startsWith(Progressi.giorno(DateTime.now()))),
                            onTap: () async {
                              await giocaPersonale(context, g);
                              if (mounted) setState(() {});
                            })),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _Rapido(
                            icona: Icons.casino_outlined,
                            titolo: 'Ruota',
                            acceso: pr.ruotaGiorno != Progressi.giorno(DateTime.now()),
                            onTap: () => _apri(SchermataRuota(gioco: g)))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: rip != null
                            ? _Rapido(icona: Icons.replay_circle_filled_outlined, titolo: 'Rivincita', acceso: true, onTap: () => _rivincita(rip))
                            : _Rapido(
                                icona: Icons.people_alt_outlined,
                                titolo: _sfideDaGiocare > 0 ? 'Sfide · $_sfideDaGiocare' : 'Amici',
                                acceso: _sfideDaGiocare > 0,
                                onTap: () => _apri(SchermataAmici(gioco: g)))),
                  ]),
                  const SizedBox(height: 12),
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 6),
                    title: Text('Missioni di oggi', style: serif(19, color: kOroTitolo)),
                    subtitle: const Text('Apri per vedere obiettivi e premi', style: TextStyle(color: kSmorto, fontSize: 12)),
                    children: [_MissioniDelGiorno(lista: Obiettivi.oggi(g.progressi), onRitira: _ritiraMissione)],
                  ),
                  // LE MODALITÀ, divise per gruppi
                  _Sezione(titolo: 'Da solo', tessere: [
                    _Tessera(icona: Icons.style_outlined, titolo: 'Classica', banner: 'classica', testo: '${g.catalogo.totale} enigmi', onTap: () => _gioca(Modo.classic)),
                    _Tessera(icona: Icons.category_outlined, titolo: 'Categorie', testo: '${g.categorie.tassonomia.length} argomenti', onTap: () => _apri(SchermataCategorie(gioco: g))),
                    if (nuovo != null)
                      _Tessera(
                          icona: Icons.fiber_new_outlined,
                          titolo: 'Nuovi',
                          testo: _nuoviArrivati > 0 ? '$_nuoviArrivati di Aethra' : 'di Aethra',
                          evidenza: _nuoviArrivati > 0,
                          onTap: () => _gioca(Modo.aehtra)),
                    _Tessera(icona: Icons.map_outlined, titolo: 'Avventura', testo: 'mondi e stelle', onTap: () => _apri(SchermataAvventura(gioco: g))),
                    _Tessera(icona: Icons.bolt, titolo: 'Lampo', testo: '90 secondi', onTap: () async {
                      await giocaLampo(context, g);
                      if (mounted) setState(() {});
                    }),
                    _Tessera(
                        icona: Icons.linear_scale,
                        titolo: 'Filo',
                        testo: 'tema nascosto',
                        onTap: () => _apri(SchermataFilo(gioco: g))),
                    _Tessera(icona: Icons.fitness_center, titolo: 'Allenamento', testo: g.temaDebole ?? 'punti deboli', onTap: () async {
                      await giocaAllenamento(context, g);
                      if (mounted) setState(() {});
                    }),
                    _Tessera(
                        icona: Icons.star_outline_rounded,
                        titolo: 'Settimana',
                        testo: 'dei giocatori',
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
                    _Tessera(icona: Icons.all_inclusive, titolo: 'Infinito', banner: 'infinity', testo: 'scegli il tema', onTap: () => _apri(SchermataInfinito(gioco: g))),
                    _Tessera(icona: Icons.search, titolo: 'Detective', banner: 'impostore', testo: 'un caso', onTap: () => _apri(SchermataDetective(gioco: g))),
                    _Tessera(icona: Icons.swap_horiz_rounded, titolo: 'Al contrario', banner: 'telepatia', testo: 'indovina Aethra', onTap: () => _apri(SchermataContrario(gioco: g))),
                    _Tessera(icona: Icons.public, titolo: 'Mappa', testo: 'di tutti', onTap: () => _apri(SchermataMappa(gioco: g))),
                    _Tessera(icona: Icons.auto_awesome, titolo: 'Costellazione', testo: 'il tuo universo', onTap: () => _apri(CostellazionePersonale(gioco: g))),
                  ]),
                  _Sezione(titolo: 'Con gli amici', tessere: [
                    _Tessera(icona: Icons.celebration_outlined, titolo: 'Party', banner: 'party', testo: 'stesso telefono', onTap: () => _apri(SchermataParty(gioco: g))),
                    _Tessera(icona: Icons.meeting_room_outlined, titolo: 'Stanze', banner: 'caos', testo: '2v2 e battaglia', onTap: () => _apri(SchermataStanze(gioco: g))),
                    _Tessera(icona: Icons.sports_kabaddi_outlined, titolo: 'Duello', banner: 'finale', testo: 'dal vivo', onTap: () => _apri(SchermataDuello(gioco: g))),
                    _Tessera(
                        icona: Icons.people_alt_outlined,
                        titolo: 'Amici',
                        testo: _sfideDaGiocare > 0 ? '$_sfideDaGiocare sfide' : 'sfide e club',
                        evidenza: _sfideDaGiocare > 0,
                        onTap: () => _apri(SchermataAmici(gioco: g))),
                    _Tessera(icona: Icons.shield_outlined, titolo: 'Club', testo: clubSalvato(g)?['nome']?.toString() ?? 'fonda o entra', onTap: () => _apri(SchermataClub(gioco: g))),
                    _Tessera(icona: Icons.edit_note_rounded, titolo: 'Crea', testo: 'un tuo enigma', onTap: () => _apri(SchermataCreaEnigma(gioco: g))),
                  ]),
                  _Sezione(titolo: 'Competizioni', tessere: [
                    _Tessera(icona: Icons.emoji_events_outlined, titolo: 'Lega', testo: 'della settimana', onTap: () => _apri(SchermataLega(gioco: g))),
                    _Tessera(
                        icona: Icons.emoji_events,
                        titolo: 'Torneo',
                        testo: [DateTime.saturday, DateTime.sunday].contains(DateTime.now().weekday) ? 'aperto ora!' : 'del weekend',
                        evidenza: [DateTime.saturday, DateTime.sunday].contains(DateTime.now().weekday),
                        onTap: () => _apri(SchermataTorneo(gioco: g))),
                    _Tessera(icona: Icons.leaderboard_outlined, titolo: 'Classifica', testo: 'globale', onTap: () => _apri(SchermataClassifica(gioco: g))),
                    _Tessera(
                        icona: Icons.auto_stories_outlined,
                        titolo: 'Stagione ${Stagioni.numero()}',
                        testo: 'livello ${Stagioni.livello(pr.stagioneN == Stagioni.numero() ? pr.stagionePS : 0)}',
                        onTap: () => _apri(SchermataStagione(gioco: g))),
                  ]),
                  _Sezione(titolo: 'Minigiochi', tessere: [
                    _Tessera(icona: Icons.link, titolo: 'Catena', testo: '60 secondi', onTap: () => _apri(SchermataCatena(gioco: g))),
                    _Tessera(icona: Icons.person_search_outlined, titolo: 'Intruso', testo: 'chi non c\'entra', onTap: () => _apri(SchermataIntruso(gioco: g))),
                    _Tessera(icona: Icons.alt_route, titolo: 'Ponte', testo: 'tra due parole', onTap: () => _apri(SchermataPonte(gioco: g))),
                    _Tessera(icona: Icons.format_list_numbered, titolo: 'Ordina', testo: 'per vicinanza', onTap: () => _apri(SchermataOrdina(gioco: g))),
                    _Tessera(icona: Icons.grid_view_rounded, titolo: 'Svela', testo: 'l\'immagine', onTap: () => _apri(SchermataSvela(gioco: g))),
                  ]),
                  _Sezione(titolo: 'La tua collezione', tessere: [
                    _Tessera(
                        icona: Icons.workspace_premium_outlined,
                        titolo: 'Bacheca',
                        testo: '${premiBacheca.where((x) => x.vinto(g.progressi)).length}/${premiBacheca.length} premi',
                        onTap: () => _apri(SchermataBacheca(gioco: g))),
                    _Tessera(icona: Icons.collections_bookmark_outlined, titolo: 'Parole', testo: 'trovate', onTap: () => _apri(SchermataParole(gioco: g))),
                    _Tessera(icona: Icons.auto_awesome_outlined, titolo: 'Costellazioni', testo: 'i tuoi temi', onTap: () => _apri(SchermataCostellazioni(gioco: g))),
                    _Tessera(icona: Icons.menu_book_outlined, titolo: 'Diario', testo: 'di Aethra', onTap: () => _apri(SchermataDiario(gioco: g))),
                  ]),
                    ],
                  ),

                ],
              ),
            ),
            _Dock(
              onHome: () {},
              onShop: _negozio,
              onClub: () => _apri(SchermataClub(gioco: g)),
              onAethra: () => _apri(SchermataParlaAethra(gioco: g)),
              onProfilo: _profilo,
            ),
          ]),
        ),
      ),
    );
  }
}

/// Il menu a tendina in alto: Posta (col pallino delle novità), Profilo, Classifica, Amici, Impostazioni.
class _Menu extends StatelessWidget {
  final int posta;
  final bool admin;
  final void Function(String) onScelta;
  const _Menu({required this.posta, required this.admin, required this.onScelta});
  @override
  Widget build(BuildContext context) {
    PopupMenuItem<String> voce(String v, IconData i, String t, {int badge = 0}) => PopupMenuItem(
          value: v,
          child: Row(children: [
            Icon(i, color: kOro, size: 22),
            const SizedBox(width: 12),
            Expanded(child: Text(t, style: const TextStyle(color: kTesto, fontSize: 15.5))),
            if (badge > 0) _Pallino(badge),
          ]),
        );
    return PopupMenuButton<String>(
      key: const ValueKey('menu-home'),
      tooltip: 'Menu',
      color: const Color(0xFF1C1838),
      offset: const Offset(0, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF6E5DB0))),
      onSelected: onScelta,
      itemBuilder: (_) => [
        voce('posta', Icons.mail_outline, 'Posta', badge: posta),
        voce('profilo', Icons.person_outline, 'Profilo'),
        voce('classifica', Icons.leaderboard_outlined, 'Classifica'),
        voce('amici', Icons.group_outlined, 'Amici'),
        voce('impostazioni', Icons.settings_outlined, 'Impostazioni'),
        if (admin) voce('admin', Icons.admin_panel_settings_outlined, 'Admin'),
      ],
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 52,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: const Color(0xFF3A2E6E),
            border: Border.all(color: const Color(0xFF6E5DB0)),
          ),
          child: const Icon(Icons.menu, color: kOro),
        ),
        if (posta > 0) Positioned(top: -5, right: -5, child: _Pallino(posta)),
      ]),
    );
  }
}

class _Pallino extends StatelessWidget {
  final int n;
  const _Pallino(this.n);
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 20),
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: const Color(0xFFE0245E), borderRadius: BorderRadius.circular(10)),
        child: Text(n > 9 ? '9+' : '$n', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
      );
}

/// Hub principale: una sola grande orbe online, con accessi rapidi alle attività.
class _Hero extends StatefulWidget {
  final VoidCallback onClassificata, onClassica, onSolo, onTornei, onParty, onRuota;
  const _Hero({
    required this.onClassificata,
    required this.onClassica,
    required this.onSolo,
    required this.onTornei,
    required this.onParty,
    required this.onRuota,
  });
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  bool _classificata = true;
  int _battuta = 1;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Container(
          height: 572,
          decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage(kImgSfondo), fit: BoxFit.cover),
          ),
          child: Stack(fit: StackFit.expand, children: [
            DecoratedBox(decoration: BoxDecoration(image: immagineNebulosa(tinta: const Color(0x663B2875)))),
            const DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Color(0xA9090B23), Color(0x231A1250), Color(0xE0100A2B)],
                stops: [0, .52, 1]),
            )),
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _PolvereCosmicaHome()))),
            Positioned(
              top: 8, right: 8,
              child: _PulsanteRuotaHome(onTap: widget.onRuota),
            ),
            Positioned(
              top: 37, left: 0, right: 0,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('SCEGLI LA TUA SFIDA', style: serif(12, color: kOroChiaro, spacing: 2.2)),
                const SizedBox(height: 1),
                OrbGioca(
                  dimensione: 160,
                  titolo: _classificata ? 'CLASSIFICATA' : 'CLASSICA',
                  sotto: 'ONLINE · 1 CONTRO 1',
                  trama: 'assets/grafica/orbe.webp',
                  onTap: _classificata ? widget.onClassificata : widget.onClassica,
                ),
              ]),
            ),
            Positioned(
              top: 246, left: 12, right: 12,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    color: const Color(0xEE100D2B),
                    border: Border.all(color: const Color(0xCCF2D28E), width: 1.2),
                    boxShadow: const [BoxShadow(color: Color(0x995E45CE), blurRadius: 22, spreadRadius: 1)],
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _ModalitaHomeChip(testo: 'Classificata', icona: Icons.emoji_events_rounded,
                      selezionata: _classificata, onTap: () => setState(() => _classificata = true)),
                    _ModalitaHomeChip(testo: 'Classica', icona: Icons.public_rounded,
                      selezionata: !_classificata, onTap: () => setState(() => _classificata = false)),
                  ]),
                ),
              ),
            ),
            Positioned(
              top: 314, left: 10, right: 10, height: 91,
              child: Column(children: [
                Text('AETHRA', style: serif(14, color: kOroChiaro, spacing: 2.8)
                    .copyWith(shadows: const [Shadow(color: Color(0xFFFFC969), blurRadius: 14)])),
                const SizedBox(height: 3),
                Text('«Ogni indizio è un filo. Vediamo dove ti porta.»',
                  textAlign: TextAlign.center, maxLines: 2,
                  style: const TextStyle(color: Color(0xFFF2E9FF), fontSize: 13.5, fontStyle: FontStyle.italic,
                    shadows: [Shadow(color: Color(0xDD09071D), blurRadius: 8)])),
              ]),
            ),
            Positioned(
              top: 366, left: 0, right: 0, height: 154,
              child: IgnorePointer(
                child: Center(
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Colors.white, Colors.white, Colors.transparent], stops: [0, .75, 1]).createShader(r),
                    child: RitrattoVivo(id: 'aehtra', battuta: _battuta, parlaPer: 3.2),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 6, bottom: 8,
              child: _OrbeAccessoHome(
                titolo: 'TORNEI', sotto: 'ARENA LIVE', icona: Icons.emoji_events_rounded,
                colore: const Color(0xFFFFD978), onTap: widget.onTornei,
              ),
            ),
            Positioned(
              right: 6, bottom: 8,
              child: _OrbeAccessoHome(
                titolo: 'PARTY', sotto: 'CON GLI AMICI', icona: Icons.groups_rounded,
                colore: const Color(0xFF9FEAFF), onTap: widget.onParty,
              ),
            ),
            Positioned(
              left: 0, right: 0, bottom: 17,
              child: Center(
                child: TextButton.icon(
                  onPressed: widget.onSolo,
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  label: const Text('Modalità Solo'),
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFE2D9FF),
                    backgroundColor: const Color(0xAA17132F), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                ),
              ),
            ),
          ]),
        ),
      );
}

class _PulsanteRuotaHome extends StatelessWidget {
  final VoidCallback onTap;
  const _PulsanteRuotaHome({required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true, label: 'Apri la ruota luminosa',
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 68, height: 68,
        decoration: BoxDecoration(shape: BoxShape.circle,
          gradient: const RadialGradient(colors: [Color(0xFFFFE9A3), Color(0xFFD58D42), Color(0xFF56296F)]),
          border: Border.all(color: const Color(0xFFFFE7A8), width: 2),
          boxShadow: const [BoxShadow(color: Color(0xFFFFC750), blurRadius: 23, spreadRadius: 2),
            BoxShadow(color: Color(0xFF7E4BDA), blurRadius: 34, spreadRadius: 3)],
        ),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.casino_rounded, color: Color(0xFF301343), size: 30),
          Text('RUOTA', style: TextStyle(color: Color(0xFF301343), fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
        ]),
      ),
    ),
  );
}

class _OrbeAccessoHome extends StatelessWidget {
  final String titolo, sotto;
  final IconData icona;
  final Color colore;
  final VoidCallback onTap;
  const _OrbeAccessoHome({required this.titolo, required this.sotto, required this.icona, required this.colore, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: SizedBox(width: 124, height: 124, child: Stack(alignment: Alignment.center, children: [
      Container(width: 92, height: 92, decoration: BoxDecoration(shape: BoxShape.circle,
        gradient: RadialGradient(colors: [colore.withValues(alpha: .75), const Color(0xFF342051), const Color(0xFF120E2B)]),
        border: Border.all(color: colore, width: 1.5),
        boxShadow: [BoxShadow(color: colore.withValues(alpha: .55), blurRadius: 24, spreadRadius: 1)])),
      Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icona, color: colore, size: 27),
        const SizedBox(height: 2),
        Text(titolo, style: serif(13, color: Colors.white).copyWith(fontWeight: FontWeight.w900), maxLines: 1),
        Text(sotto, style: TextStyle(color: colore, fontSize: 7.5, letterSpacing: .6, fontWeight: FontWeight.w800), maxLines: 1),
      ]),
    ])),
  );
}

class _PolvereCosmicaHome extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 68; i++) {
      final x = ((i * 97 + 31) % 997) / 997 * size.width;
      final y = ((i * 193 + 17) % 991) / 991 * size.height;
      final radius = i % 11 == 0 ? 1.5 : .65;
      final color = i % 5 == 0 ? const Color(0xFFFFD894) : const Color(0xFFB9DFFF);
      canvas.drawCircle(Offset(x, y), radius, Paint()..color = color.withValues(alpha: i % 3 == 0 ? .8 : .38));
    }
  }
  @override
  bool shouldRepaint(_PolvereCosmicaHome old) => false;
}

class _ModalitaHomeChip extends StatelessWidget {
  final String testo;
  final IconData icona;
  final bool selezionata;
  final VoidCallback onTap;
  const _ModalitaHomeChip({required this.testo, required this.icona, required this.selezionata, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true, selected: selezionata, label: testo,
        child: Material(
          color: selezionata ? const Color(0xFFE9C88D) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20), onTap: onTap,
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icona, size: 15, color: selezionata ? const Color(0xFF28183C) : kCiano),
              const SizedBox(width: 5),
              Text(testo, style: TextStyle(color: selezionata ? const Color(0xFF28183C) : kTesto, fontSize: 12, fontWeight: FontWeight.w800)),
            ])),
          ),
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
  final Color? bordo;
  final double altezza;
  final VoidCallback? onTap;
  const _SchedaArte(
      {required this.arte, required this.titolo, required this.testo, this.bordo, this.altezza = 128, this.onTap});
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
                ]),
                const SizedBox(height: 3),
                Text(testo, style: const TextStyle(fontSize: 13.5, color: Color(0xFFDDD4EF), fontWeight: FontWeight.w500)),
              ]),
            ),
          ),
        ),
      );
}

/// Accessi principali della Home.
class _Dock extends StatelessWidget {
  final VoidCallback onHome, onShop, onClub, onAethra, onProfilo;
  const _Dock({required this.onHome, required this.onShop, required this.onClub, required this.onAethra, required this.onProfilo});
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
        voce(Icons.shield_outlined, 'Club', onClub),
        // Aethra al centro, ben visibile
        Expanded(
          child: Semantics(
            button: true,
            label: 'Parla con Aethra',
            child: GestureDetector(
              onTap: onAethra,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Transform.translate(
                  offset: const Offset(0, -10),
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(colors: [Color(0xFF8FF3FF), Color(0xFF6B4BD8), Color(0xFF241A55)], stops: [0, .55, 1]),
                      border: Border.all(color: const Color(0xFFF3DFA6), width: 1.6),
                      boxShadow: const [BoxShadow(color: Color(0x9971E1F4), blurRadius: 18, spreadRadius: 1)],
                    ),
                    child: const Icon(Icons.auto_awesome, color: Colors.white, size: 28),
                  ),
                ),
                Transform.translate(
                  offset: const Offset(0, -8),
                  child: const Text('Aethra', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF9FEAFF))),
                ),
              ]),
            ),
          ),
        ),
        voce(Icons.shopping_bag_outlined, 'Shop', onShop),
        voce(Icons.person_outline_rounded, 'Profilo', onProfilo),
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
  /// Banner del pacchetto Studio dietro alla tessera (classica, party, infinity, …).
  final String? banner;
  const _Tessera({required this.icona, required this.titolo, required this.testo, required this.onTap, this.evidenza = false, this.banner});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4A357E), Color(0xFF241A49)]),
            image: banner == null
                ? null
                : DecorationImage(image: AssetImage('assets/studio/banner/$banner.webp'), fit: BoxFit.cover, alignment: const Alignment(.7, 0)),
            border: Border.all(color: evidenza ? kCiano : const Color(0xFF4E4392)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icona, color: evidenza ? kCiano : kOro, size: 28),
            const SizedBox(height: 6),
            Text(titolo, style: serif(15, spacing: .02), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(testo,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: evidenza ? kCiano : kSmorto, fontSize: 11.5, fontWeight: evidenza ? FontWeight.w700 : FontWeight.w400)),
          ]),
        ),
      );
}



/// Una riga di modalità con il suo titolo, che scorre di lato.
class _Sezione extends StatefulWidget {
  final String titolo;
  final List<Widget> tessere;
  const _Sezione({required this.titolo, required this.tessere});
  @override
  State<_Sezione> createState() => _SezioneState();
}

class _SezioneState extends State<_Sezione> with TickerProviderStateMixin {
  bool _aperta = false;

  IconData get _icona => switch (widget.titolo) {
        'Da solo' => Icons.auto_awesome,
        'Con gli amici' => Icons.people_alt_outlined,
        'Competizioni' => Icons.emoji_events_outlined,
        'Minigiochi' => Icons.casino_outlined,
        _ => Icons.collections_bookmark_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final righe = (widget.tessere.length / 3).ceil();
    final altezza = righe * 104.0 + (righe - 1).clamp(0, 1000) * 9.0;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: const Color(0xDD1B1738),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF5F4BA0))),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          InkWell(
            onTap: () => setState(() => _aperta = !_aperta),
            child: Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 12), child: Row(children: [
              Icon(_icona, color: kCiano, size: 22),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.titolo, style: serif(18, color: kOroTitolo)),
                Text('${widget.tessere.length} attività', style: const TextStyle(color: kSmorto, fontSize: 12)),
              ])),
              AnimatedRotation(turns: _aperta ? .5 : 0, duration: const Duration(milliseconds: 220),
                child: const Icon(Icons.keyboard_arrow_down_rounded, color: kOroChiaro, size: 27)),
            ])),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260), curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _aperta
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                    child: SizedBox(
                      height: altezza,
                      child: GridView.builder(
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: widget.tessere.length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3, mainAxisExtent: 104, crossAxisSpacing: 8, mainAxisSpacing: 9,
                        ),
                        itemBuilder: (_, i) => widget.tessere[i],
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
      ),
    );
  }
}

/// Pulsante piccolo dei giri del giorno (Per te, Ruota, Rivincita/Amici): acceso quando c'è qualcosa da fare.
class _Rapido extends StatelessWidget {
  final IconData icona;
  final String titolo;
  final bool acceso;
  final VoidCallback onTap;
  const _Rapido({required this.icona, required this.titolo, required this.acceso, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: acceso ? const Color(0xFF254572) : const Color(0xFF35275F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: acceso ? kCiano : kViola.withValues(alpha: .7))),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icona, color: acceso ? kCiano : kSmorto, size: 20),
              const SizedBox(width: 6),
              Flexible(
                  child: Text(titolo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: acceso ? kTesto : kSmorto, fontWeight: FontWeight.w600, fontSize: 14))),
              if (acceso) ...[const SizedBox(width: 4), Container(width: 7, height: 7, decoration: const BoxDecoration(color: kCiano, shape: BoxShape.circle))],
            ]),
          ),
        ),
      );
}
