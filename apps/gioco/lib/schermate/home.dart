import 'sblocco_classificata.dart';
import 'tornei_online.dart' show SchermataTorneoOnline;
import '../servizi/disponibilita_aethra.dart';
import '../servizi/effetti.dart';
import 'espansioni.dart' show SchermataStorie;
import '../widget/sigillo_stellare.dart';
import '../widget/marchio.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:math' as math;
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import '../widget/regali.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/account.dart' show Regalo;
import '../servizi/missioni.dart';
import '../tema.dart';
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
import 'benvenuto.dart' show rottaBenvenuto;
import 'online.dart';
import 'stagione.dart';
import 'party.dart';
import 'ruota.dart';
import 'minigiochi.dart';
import 'avventura.dart';
import 'stanze.dart';
import 'tutorial.dart';
import 'bacheca.dart';
import 'modalita_hub.dart';
import 'altre_modalita.dart';
import 'party_hub.dart';
import 'competizioni_hub.dart';
import 'club.dart';
import 'categorie.dart';
import 'parla_aethra.dart';
import 'posta.dart';
import 'impostazioni.dart';
import '../servizi/posta.dart';
import '../widget/ritratto_vivo.dart';
import '../servizi/premi.dart' show premiBacheca;
import '../servizi/stagioni.dart';
import '../servizi/diagnostica.dart';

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
  final _elenco = ScrollController();
  String? _percorsoInScena;

  void _sbloccaInHome() {
    final percorso = g.scenaClassificataInAttesa;
    if (!mounted || percorso == null || percorso == _percorsoInScena || ModalRoute.of(context)?.isCurrent != true) return;
    if (_elenco.hasClients) _elenco.jumpTo(0);
    setState(() => _percorsoInScena = percorso);
  }

  Future<void> _concludiSblocco(String percorso) async {
    await g.concludiScenaClassificata(percorso);
    if (mounted && _percorsoInScena == percorso) setState(() => _percorsoInScena = null);
  }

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
      if (g.prossimoSolo != null) { _avvisa('Completa prima i dieci enigmi in Solo.'); return; }
      final e = g.catalogo.perId(valore);
      if (e == null || !g.catalogo.liberi.any((x) => x.id == e.id)) {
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
    _elenco.dispose();
    _link?.cancel();
    _inviti?.cancel();
    super.dispose();
  }

  /// Inviti a un duello dal vivo: si controllano ogni 8 secondi mentre la Home è aperta.
  Timer? _inviti;
  final _invitiVisti = <String>{};
  bool _invitoAperto = false;

  Future<void> _controllaInviti() async {
    if (_percorsoInScena != null || g.prossimoSolo != null || !g.account.registrato || _invitoAperto || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    // con l'app in sottofondo o lo schermo spento non si chiede niente al server
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final (j, _) = await g.account.acc('duello-inviti');
    if (!mounted || j == null || _percorsoInScena != null || ModalRoute.of(context)?.isCurrent != true) return;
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

  /// Solo per l'admin: quanti enigmi di Surrexi aspettano una decisione.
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
            'Surrexi: «$frase»',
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

  Map? _torneoDaRiprendere;

  Future<void> _aggiornaTorneo() async {
    if (!g.account.registrato || g.prossimoSolo != null) return;
    final (j, _) = await g.account.acc('tornei');
    if (!mounted || j == null) return;
    final t = (j['tornei'] as List? ?? const []).whereType<Map>()
      .where((t) => t['stato'] == 'in_corso' && t['iscritto'] == true &&
        (t['formato'] == 'eliminazione'
          ? ((t['tabellone']?['sfide'] as List?)?.lastOrNull as List? ?? const []).whereType<Map>()
              .any((s) => s['vincitore'] == null && s['mia'] is Map)
          : (t['mio'] is Map && t['mio']['uscito'] != true &&
            ((t['mio']['enigmi'] as List?) ?? const []).whereType<Map>()
              .any((e) => e['stato'] == 'in_corso' || e['stato'] == 'da_aprire')))).firstOrNull;
    if (_torneoDaRiprendere?['id'] != t?['id']) setState(() => _torneoDaRiprendere = t);
  }

  Widget? _riprendiSolo() {
    final dati = g.prefs.getStringList(g.chiaveRivincitaSolo);
    if (dati == null || dati.length != 4) return null;
    final enigma = g.catalogo.perId(dati[0]);
    final da = DateTime.tryParse(dati[3]);
    final pct = double.tryParse(dati[2]);
    if (enigma == null || da == null || pct == null) return null;
    return Padding(padding:const EdgeInsets.only(bottom:10),child:Pannello(child:ListTile(
      leading:const Icon(Icons.star_border, color:kOroChiaro),
      title: Text(DateTime.now().isBefore(da) ? 'Rivincita pronta domani' : 'Riprendi il tuo enigma'),
      subtitle: Text('Da superare · ${dati[1]} · ${formattaPct(pct)}'),
      onTap: DateTime.now().isBefore(da) ? null : () async {
        await Navigator.of(context).push(MaterialPageRoute<bool>(
          builder: (_) => SchermataPartita(gioco:g,enigma:enigma,modo:Modo.classic,
            titolo:'ALLENAMENTO',pistaAllenamento:Tentativo(dati[1],pct,0)),
        ));
        if (mounted) setState(() {});
      },
    )));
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
    final sincronizzato = g.sincronizzaPercorso().then((_) { if (mounted) setState(() {}); });
    g.feedback.invia();
    Diagnostica.versioneNuova().then((v) {
      if (mounted && v != null) setState(() => _versioneNuova = v);
    });
    g.pubblicita.avvia();
    unawaited(g.aggiornaAffinitaPrivata());
    Effetti.avviaMusica();
    g.scaricaEnigmiAehtra().then((n) {
      if (mounted) setState(() => _nuoviArrivati = n);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (g.account.registrato && g.prefs.getBool('affinity-prima-sfida') == true) {
        await sincronizzato;
        if (!mounted) return;
        await g.prefs.remove('affinity-prima-sfida');
        if (!mounted) return;
        if (g.prossimoSolo == null) await _apri(SchermataDuello(gioco: g, classificata: false, cercaSubito: true));
        if (!mounted) return;
      }
      if ((kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) && SchermataTutorial.daMostrare(g)) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataTutorial(gioco: g)));
        if (mounted) setState(() {});
      }
      if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) await _riepilogo();
      await sincronizzato;
      if (mounted) _sbloccaInHome();
    });
    g.scaricaDifficolta();
    g.aggiornaCategorie();
    g.aggiornaEquivalenze();
    g.inviaSconosciute();
    g.scaricaModificheCatalogo();
    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
      unawaited(_aggiornaTorneo());
      _inviti = Timer.periodic(const Duration(seconds: 15), (_) {
        _controllaInviti();
        if (mounted && ModalRoute.of(context)?.isCurrent == true) unawaited(_aggiornaTorneo());
      });
    }
    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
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
    Diagnostica.usa(modo.name);
    var prossimo = true;
    while (prossimo && mounted) {
      final Enigma? e = switch (modo) {
        Modo.daily => await g.dailyDiOggi(),
        Modo.aehtra => g.catalogo.nuovoAehtra(g.progressi.risolti),
        Modo.classic => g.enigmaDuello(),
        Modo.filo => g.enigmaPerTe(),
      };
      if (e == null) break;
      final r = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: modo, classica: modo == Modo.classic),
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
        child: _Avviso(icona: '🎉', titolo: 'Speciale ${f.$2}', testo: '${g.enigmiFesta().length} enigmi a tema scritti da Surrexi: tocca per giocare'),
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
        child: _Avviso(icona: '🧩', titolo: 'Nuovi enigmi', testo: '$_nuoviArrivati enigmi appena creati da Surrexi: tocca per giocare'),
      );
    }
    return w == null ? const [] : [w, const SizedBox(height: 10)];
  }

  Future<void> _soloIniziale() async {
    while (mounted && g.prossimoSolo != null) {
      final e = g.prossimoSolo!;
      final numero = g.soloRisolti + 1;
      final altro = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, classica: true,
          percorsoSolo: true, titolo: 'SOLO · $numero/10')));
      if (!mounted) return;
      setState(() {});
      if (altro != true) break;
      if (g.prossimoSolo == null && e.id == g.catalogo.solo.last) {
        if (g.account.registrato) {
          await _apri(SchermataDuello(gioco: g, classificata: false, cercaSubito: true));
        } else {
          await g.prefs.setBool('affinity-prima-sfida', true);
          if (!mounted) return;
          await Navigator.of(context).pushAndRemoveUntil(rottaBenvenuto(g), (_) => false);
        }
        return;
      }
    }
    await g.sincronizzaPercorso();
    if (mounted) setState(() {});
  }

  Future<void> _apri(Widget pagina) async {
    Diagnostica.usa(pagina.runtimeType.toString().replaceFirst('Schermata', ''));
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => pagina));
    if (!mounted) return;
    _sbloccaInHome();
    setState(() {});
    await g.sincronizzaPercorso();
    if (!mounted) return;
    _sbloccaInHome();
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
    final nuovo = g.catalogo.nuovoAehtra(pr.risolti);
    final iniziale = g.prossimoSolo != null;
    final riprendiSolo = _riprendiSolo();
    final evidenza = iniziale ? const <Widget>[] : _inEvidenza(nuovo);
    return Scaffold(
      backgroundColor: kInchiostro,
      bottomNavigationBar: _Dock(
        onHome: () {},
        onModes: () => _apri(SchermataAltreModalita(gioco: g)),
        onShop: _negozio,
        onClub: () => _apri(SchermataClub(gioco: g)),
        onAethra: () => _apri(SchermataParlaAethra(gioco: g)),
      ),
      body: Cosmo(scena: 'osservatorio', 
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
                  const MarchioAffinity(altezza: 43),
                  const SizedBox(width: 10),
                  const Expanded(child: Align(alignment: Alignment.centerLeft,
                    child: MarchioAffinity(altezza: 29, scritta: true))),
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
                controller: _elenco,
                physics: _percorsoInScena == null ? null : const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                children: [
                  if (SchermataDuello.salvato(g) case final duello?)
                    Pannello(child:ListTile(leading:const Icon(Icons.bolt,color:kOroChiaro),
                      title:const Text('Rientra nel duello'),
                      subtitle:Text(duello['classificata'] == true ? 'Classificata 1v1' : 'Classica 1v1'),
                      onTap:() => _apri(SchermataDuello(gioco:g,riprendi:true,
                        classificata:duello['classificata'] == true,amichevole:duello['amichevole'] == true)))),
                  if (_torneoDaRiprendere case final torneo?)
                    Padding(padding:const EdgeInsets.only(bottom:10),child:Pannello(child:ListTile(
                      leading:const Icon(Icons.emoji_events,color:kOroChiaro), title:const Text('Rientra nel torneo'),
                      subtitle:Text(torneo['mondiale'] == true ? 'Torneo mondiale' : 'Sfida in corso'),
                      onTap:() => _apri(SchermataTorneoOnline(gioco:g,id:torneo['id'].toString())),
                    ))),
                  if (riprendiSolo != null) riprendiSolo,
                  ApparizioneCosmica(
                    child: _Hero(
                      vittorie: g.vittorieClassiche,
                      percorso: _percorsoInScena == g.scenaClassificataInAttesa ? _percorsoInScena : null,
                      inAttesa: g.scenaClassificataInAttesa != null,
                      concludi: _concludiSblocco,
                      enigmiSoloRisolti: iniziale ? g.soloRisolti : null,
                      totaleSolo: g.catalogo.solo.length,
                      onBloccato: () => _avvisa(Gioco.avvisoPercorsoSolo),
                      onClassificata: () => _apri(SchermataDuello(gioco: g, cercaSubito: true)),
                      onClassica: () => _apri(SchermataDuello(gioco: g, cercaSubito: true, classificata: false)),
                      onStorie: () => _apri(SchermataStorie(gioco: g)),
                      onSolo: iniziale ? _soloIniziale : () => _apri(SchermataModalita(gioco: g, soloFocus: true)),
                      onTornei: () => _apri(SchermataCompetizioni(gioco: g)),
                      onParty: () => _apri(SchermataPartyHub(gioco: g)),
                      onRuota: () => _apri(SchermataRuota(gioco: g)),
                    ),
                  ),
                  if (iniziale && !g.account.registrato)
                    TextButton(
                      onPressed: () => Navigator.of(context)
                          .pushAndRemoveUntil(rottaBenvenuto(g), (_) => false),
                      child: const Text('Accedi al tuo account'),
                    ),
                  const SizedBox(height: 14),
                  if (_versioneNuova != null) ...[
                    _Avviso(
                      icona: '⬆️',
                      titolo: 'Versione ${_versioneNuova!['nome']} disponibile',
                      testo: (_versioneNuova!['note'] ?? '').toString().isEmpty
                          ? 'Installa la nuova versione per avere le ultime correzioni.'
                          : 'Novità: ${_versioneNuova!['note']}',
                    ),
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
                              Text(_inRevisione > 0
                                  ? '$_inRevisione da rivedere · tocca per aprire il pannello'
                                  : 'Revisioni e contenuti approvati',
                                  style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                            ]),
                          ),
                          const Icon(Icons.chevron_right, color: kOroChiaro),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (evidenza.isNotEmpty) ...[
                    Row(children: [
                      const Icon(Icons.auto_awesome, color: kOroChiaro, size: 20),
                      const SizedBox(width: 8),
                      Text('Dal cielo di oggi', style: serif(18, color: kOroTitolo)),
                    ]),
                    const SizedBox(height: 8),
                    ...evidenza,
                  ],
                ],
              ),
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
  final VoidCallback onClassificata, onClassica, onSolo, onTornei, onParty, onRuota, onStorie;
  final int vittorie, totaleSolo;
  final String? percorso;
  final bool inAttesa;
  final ValueChanged<String> concludi;
  final int? enigmiSoloRisolti;
  final VoidCallback onBloccato;
  const _Hero({
    required this.vittorie, required this.percorso, required this.inAttesa, required this.concludi,
    required this.enigmiSoloRisolti,
    required this.totaleSolo,
    required this.onBloccato,
    required this.onClassificata,
    required this.onClassica,
    required this.onSolo,
    required this.onTornei,
    required this.onParty, required this.onStorie,
    required this.onRuota,
  });
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  bool _preferisceClassificata = true;
  final _campo = GlobalKey(), _centro = GlobalKey(), _titoloOrbe = GlobalKey();
  final _sedi = List.generate(3, (_) => GlobalKey());
  @override
  void didUpdateWidget(_Hero old) {
    super.didUpdateWidget(old);
    if (widget.percorso != null && widget.percorso != old.percorso) _preferisceClassificata = true;
  }
  bool get _classificata => _preferisceClassificata && widget.vittorie >= 10;
  bool get _iniziale => widget.enigmiSoloRisolti != null;
  @override
  // Nessuno sfondo proprio: orbe e accessi stanno direttamente sul cielo della home,
  // senza il riquadro con immagine che stonava col resto.
  Widget build(BuildContext context) => SbloccoClassificata(percorso: widget.percorso,
    concludi: widget.concludi, builder: (context, tempo, completa) {
      final evoluta = widget.vittorie >= 10 && (!widget.inAttesa || tempo != null);
      final trasformando = tempo != null;
      final t = tempo ?? 15;
      final classificata = _classificata && evoluta && t >= 11.4;
      return Stack(key: _campo, children: [
        Padding(padding: const EdgeInsets.fromLTRB(6, 48, 6, 16), child: Column(children: [
          LayoutBuilder(builder: (_, bounds) => OrbGioca(key: _centro,
            dimensione: math.min(bounds.maxWidth * .82, math.min(308, MediaQuery.sizeOf(context).height * .38)),
            opacitaTitolo: trasformando ? 1 - faseOrbita(t, .35, 1.4) + faseOrbita(t, 13.78, 14.87) : 1,
            ombraNucleo: trasformando ? faseOrbita(t, 11.42, 12.19) * (1 - faseOrbita(t, 13.64, 14.86)) : 0,
            chiaveTitolo: _titoloOrbe,
            rivelazioneTitolo: trasformando && classificata ? fuocoSulTitolo(t) : null,
            titolo: _iniziale ? 'SOLO' : classificata ? 'CLASSIFICATA' : 'CLASSICA',
            sotto: _iniziale ? 'ENIGMA ${widget.enigmiSoloRisolti! + 1} DI ${widget.totaleSolo}' : classificata ? '1V1' : 'ONLINE · 1 CONTRO 1',
            trama: Aspetto.orbe == kImgSfondo ? kImgArte(!_iniziale && classificata && !trasformando ? 'anfiteatro' : 'osservatorio') : Aspetto.orbe,
            secondaTrama: trasformando && Aspetto.orbe == kImgSfondo ? kImgArte('anfiteatro') : null,
            fusione: faseOrbita(t, 6.85, 13.65),
            carica: faseOrbita(t, 1.4, 5.2) * (1 - faseOrbita(t, 10.9, 14.7)),
            onTap: trasformando ? completa : _iniziale ? widget.onSolo : classificata ? widget.onClassificata : widget.onClassica)),
          if (_iniziale) ...[
            Text('La tua prima costellazione', textAlign: TextAlign.center, style: serif(22, color: kOroTitolo)),
            const SizedBox(height: 4),
            Text('${widget.enigmiSoloRisolti}/${widget.totaleSolo} risolti · Sblocca la Classica 1v1',
              textAlign: TextAlign.center, style: const TextStyle(color: kTesto)),
            const SizedBox(height: 10),
          ],
          IgnorePointer(ignoring: trasformando, child: Opacity(opacity: 1 - .93 * faseOrbita(t, 0, 1.1) * (1 - faseOrbita(t, 13, 14.7)), child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(
            color: const Color(0xEB110D25), borderRadius: BorderRadius.circular(28),
            border: Border.all(color: kBordoOro)),
            child: Wrap(alignment: WrapAlignment.center, children: [
              _ModalitaHomeChip(testo: _iniziale || widget.vittorie >= 10 ? 'Classificata' : 'Classificata · ${widget.vittorie}/10',
                icona: !_iniziale && widget.vittorie >= 10 ? Icons.emoji_events_rounded : Icons.lock_outline,
                selezionata: !_iniziale && classificata, onTap: () {
                  if (_iniziale) return widget.onBloccato();
                  if (widget.vittorie >= 10) { setState(() => _preferisceClassificata = true); return; }
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vinci 10 partite in Classica 1v1 per sbloccare la Classificata.')));
                }),
              _ModalitaHomeChip(testo: 'Classica', icona: _iniziale ? Icons.lock_outline : Icons.public_rounded,
                selezionata: !_iniziale && !classificata, onTap: _iniziale ? widget.onBloccato
                  : () => setState(() => _preferisceClassificata = false)),
            ])))),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _OrbeAccessoHome(sede: _sedi[0], gruppo: 0, tempo: tempo, evoluta: evoluta, titolo: 'Competizioni', sotto: 'Tornei e leghe',
              icona: Icons.emoji_events_rounded, colore: kOroChiaro, bloccata: _iniziale,
              onTap: _iniziale ? widget.onBloccato : widget.onTornei)),
            Expanded(child: _OrbeAccessoHome(sede: _sedi[1], gruppo: 1, tempo: tempo, evoluta: evoluta, titolo: 'Solo Mode', sotto: 'In singolo',
              icona: Icons.person_rounded, colore: kViola, onTap: widget.onSolo)),
            Expanded(child: _OrbeAccessoHome(sede: _sedi[2], gruppo: 2, tempo: tempo, evoluta: evoluta, titolo: 'Party Mode', sotto: 'Con gli amici',
              icona: Icons.groups_rounded, colore: const Color(0xFFFF9ACD), bloccata: _iniziale,
              onTap: _iniziale ? widget.onBloccato : widget.onParty)),
          ]),
        ])),
        if (trasformando) Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(
          painter: OrbiteClassificate(t, _campo, _centro, _sedi, _titoloOrbe))))),
        Positioned(top: 4, left: 4, child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(backgroundColor: const Color(0xE321183C),
            foregroundColor: kOroChiaro, side: const BorderSide(color: kBordoOro),
            minimumSize: const Size(88, 44)),
          icon: const Icon(Icons.auto_stories_rounded, size: 20), label: Text('Storie', style: serif(19)),
          onPressed: widget.onStorie)),
        Positioned(top: 5, right: 6, child: _PulsanteRuotaHome(onTap: widget.onRuota)),
      ]);
    });
}

class _PulsanteRuotaHome extends StatelessWidget {
  final VoidCallback onTap;
  const _PulsanteRuotaHome({required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(button: true, label: 'Ruota della fortuna',
    child: InkWell(customBorder: const CircleBorder(), onTap: onTap,
      child: Image.asset('assets/grafica/arte/ruota_astrale.webp', width: 74, height: 74)));
}

class _OrbeAccessoHome extends StatelessWidget {
  final String titolo, sotto;
  final IconData icona;
  final Color colore;
  final VoidCallback onTap;
  final bool bloccata, evoluta;
  final Key sede;
  final int gruppo;
  final double? tempo;
  const _OrbeAccessoHome({required this.sede, required this.gruppo, required this.tempo, required this.titolo, required this.sotto, required this.icona, required this.colore,
    required this.onTap, this.evoluta = false, this.bloccata = false});
  @override
  Widget build(BuildContext context) {
    final (scena, segno) = switch (icona) {
      Icons.groups_rounded => ('lanterne', Emblema.festa),
      Icons.emoji_events_rounded => ('anfiteatro', Emblema.arena),
      _ => ('atlante', Emblema.atlante),
    };
    return Semantics(button: true, child: InkWell(onTap: tempo == null ? onTap : null,
      borderRadius: BorderRadius.circular(20),
      child: Column(children: [
        SizedBox(key: sede, height: 76, width: double.infinity,
          child: OrbeInFormazione(tempo: tempo, gruppo: gruppo, evoluta: evoluta,
            scena: scena, segno: segno, colore: colore)),
        const SizedBox(height: 7),
        FittedBox(fit: BoxFit.scaleDown, child: Text(titolo, style: serif(17, spacing: 0))),
        if (bloccata)
          const Text('Dopo il Solo', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: kOroChiaro))
        else
          Text(sotto, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: kTesto)),
      ])));
  }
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
  final VoidCallback onHome, onModes, onAethra, onShop, onClub;
  const _Dock({required this.onHome, required this.onModes, required this.onAethra, required this.onShop, required this.onClub});

  @override
  Widget build(BuildContext context) {
    Widget voce(IconData icona, String titolo, VoidCallback onTap, {bool attiva = false}) => Expanded(
      child: Semantics(
        button: true, selected: attiva, label: titolo,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icona, size: 23, color: attiva ? kOroChiaro : const Color(0xFFB7A9E8)),
              const SizedBox(height: 3),
              Text(titolo, maxLines: 1, style: TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w700,
                color: attiva ? kOroChiaro : const Color(0xFFB7A9E8))),
            ]),
          ),
        ),
      ),
    );
    return Container(
      padding: EdgeInsets.fromLTRB(5, 6, 5, 5 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: Color(0xF20E0A24),
        border: Border(top: BorderSide(color: Color(0xA6D8AF70))),
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, -5))],
      ),
      child: Row(children: [
        voce(Icons.home_rounded, 'Home', onHome, attiva: true),
        voce(Icons.auto_awesome_motion_rounded, 'Modalità', onModes),
        Expanded(child: _AccessoAethra(onTap: onAethra)),
        voce(Icons.shopping_bag_rounded, 'Shop', onShop),
        voce(Icons.shield_moon_rounded, 'Club', onClub),
      ]),
    );
  }
}

/// Il ritratto a cammeo identifica l'ingresso alla conversazione.
class _AccessoAethra extends StatelessWidget {
  final VoidCallback onTap;
  const _AccessoAethra({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: aethraDisponibile ? 'Parla con Surrexi' : 'Surrexi è in viaggio',
    onTap: onTap,
    excludeSemantics: true,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(fit: BoxFit.scaleDown, child: SizedBox(
            width: 72, height: 55,
            child: Stack(alignment: Alignment.center, children: [
              Container(width: 46, height: 51, padding: const EdgeInsets.all(1.6),
                decoration: BoxDecoration(
                  borderRadius: _voltaAethra,
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [Color(0xFFFFF3CE), Color(0xFFA58762), Color(0xFFFFD98A), Color(0xFF986687)]),
                  boxShadow: const [BoxShadow(color: Color(0x665D499A), blurRadius: 12)],
                ),
                child: ClipRRect(borderRadius: _voltaAethra, child: ColoredBox(
                  color: const Color(0xFF302443),
                  child: Transform.scale(scale: 1.32, alignment: Alignment.topCenter,
                    child: Image.asset('assets/studio/vivo/aehtra.webp',
                      fit: BoxFit.cover, alignment: Alignment.topCenter)),
                ))),
              const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _FiligranaAethra()))),
            ]),
          )),
          Text('Surrexi', textAlign: TextAlign.center, style: serif(16, color: kOroChiaro, spacing: .02)
              .copyWith(height: 1, fontWeight: FontWeight.w700)),
        ]),
      ),
    ),
  );
}

const _voltaAethra = BorderRadius.vertical(top: Radius.circular(24), bottom: Radius.circular(12));

class _FiligranaAethra extends CustomPainter {
  const _FiligranaAethra();

  @override
  void paint(Canvas canvas, Size size) {
    final argento = Paint()..color = const Color(0xFFCAB8E6)..style = PaintingStyle.stroke..strokeWidth = 1;
    final oro = Paint()..color = kOroChiaro;
    for (final lato in [-1, 1]) {
      canvas.save();
      canvas.translate(size.width / 2, 0);
      canvas.scale(lato.toDouble(), 1);
      canvas.drawPath(Path()..moveTo(13, 51)..quadraticBezierTo(31, 44, 32, 24)
        ..quadraticBezierTo(27, 38, 22, 38), argento);
      canvas.drawCircle(const Offset(32, 22), 1.2, oro);
      canvas.restore();
    }
    final x = size.width / 2;
    canvas.drawPath(Path()..moveTo(x, 47)..lineTo(x + 3.5, 50.5)
      ..lineTo(x, 55)..lineTo(x - 3.5, 50.5)..close(), oro);
  }

  @override
  bool shouldRepaint(_FiligranaAethra oldDelegate) => false;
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
