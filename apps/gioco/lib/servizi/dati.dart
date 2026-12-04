import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:aehtra_core/aehtra_core.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'acquisti.dart';
import 'acquisti_plus.dart';
import 'aehtra_gioco.dart';
import 'categorie.dart';
import 'missioni.dart';
import 'pubblicita.dart';
import 'effetti.dart';
import 'web_feedback.dart';
import 'qualita_vfx.dart';
import 'stagioni.dart';
import '../tema.dart';
import '../widget/collezione.dart';

/// Le chiamate web restano sullo stesso dominio dell'app per preservare
/// autorizzazioni e sessione senza esporre chiavi nel JavaScript.
Server serverGioco() => kIsWeb ? Server(base: Uri.base.origin) : Server();

/// Archivio sul telefono.
class ArchivioTelefono implements Archivio {
  final SharedPreferences _p;
  ArchivioTelefono(this._p);
  @override
  String? leggi(String chiave) => _p.getString(chiave);
  @override
  int? leggiInt(String chiave) => _p.getInt(chiave);
  @override
  Future<void> scrivi(String chiave, String valore) => _p.setString(chiave, valore);
  @override
  Future<void> scriviInt(String chiave, int valore) => _p.setInt(chiave, valore);
}

/// Ricompensa di una partita.
class Ricompensa {
  final int esperienza, monete, bonusDaily, bonusLivello, scudiUsati;
  final bool nuovoLivello;

  /// Quanto è cambiato il livello onesto con questa partita.
  final int deltaElo;

  /// Vero se con questa partita si è sbloccata una prova di grado.
  final bool provaSbloccata;
  const Ricompensa(
      {this.esperienza = 0, this.monete = 0,
      this.bonusDaily = 0,
      this.bonusLivello = 0,
      this.nuovoLivello = false,
      this.scudiUsati = 0,
      this.deltaElo = 0,
      this.provaSbloccata = false});
  int get totale => monete + bonusDaily + bonusLivello;
}

/// I progressi del giocatore: sul telefono e, per chi ha un account, anche sul server.
class Progressi {
  static const _k = 'affinity-progressi-v1';
  static const videoAlGiorno = 5;
  static const maxScudi = 3;
  final SharedPreferences _p;
  Set<String> risolti = {};

  /// Gli ultimi enigmi giocati (risolti o no): per un po' non tornano, così le partite cambiano sempre.
  List<String> recenti = [];

  /// Idea 12: evento a tempo deciso dall'admin (monete o punti doppi).
  static int moltMonete = 1, moltPunti = 1;

  /// 👍 (1) o 👎 (-1) dato dal giocatore a ogni enigma: si vota una volta sola.
  Map<String, int> votiEnigmi = {};

  /// Idea 7: storico delle ultime 150 partite (parola, risolta, indizi, tentativi, secondi, modo, quando).
  List<Map<String, dynamic>> storico = [];
  void segnaGiocato(String id) {
    recenti
      ..remove(id)
      ..add(id);
    if (recenti.length > 60) recenti = recenti.sublist(recenti.length - 60);
  }
  int punti = 0, partite = 0, vittorie = 0, tentativiTotali = 0, indiziTotali = 0, perfetti = 0, risoltiConPoco = 0;

  /// Skin dell'orbe e sfondo scelti nel negozio.
  String skin = 'classico', sfondo = 'classico';
  String? ruotaGiorno, forziereGiorno, personale;
  Map<String, int> recordMini = {};
  /// Idea 27: stelle dei livelli dell'avventura (id enigma → 1..3).
  Map<String, int> avventura = {};
  /// Trofei già annunciati (null = mai controllato: alla prima volta si segnano tutti senza banner).
  Set<String>? trofeiVisti;
  /// Premi della collezione Studio già sbloccati: id → giorno dello sblocco (ms).
  Map<String, int>? premiStudio;
  /// Effetto di vittoria scelto (pacchetto Studio 4).
  String effetto = 'e1';
  /// Sfondo del riquadro del profilo (pacchetto Studio 4).
  String sfondoProfilo = 'sp01';
  /// Personalizzazioni Studio 6 scelte: categoria (aure, vittorie, ingressi, scie, sfere, temi) → id.
  Map<String, String> cosmetiche = {};
  int serieDaily = 0, recordSerie = 0;
  int monete = 120;
  String? ultimaDaily;
  String nome = 'Giocatore';
  String cornice = 'nessuna';
  String titolo = '';
  String ritratto = 'avatar';
  int gettoni = 0, scudi = 0;
  Set<String> offerte = {};

  /// Per tema: [partite, vittorie, indizi usati] (per i punti deboli e la sfida di LOKI).
  Map<String, List<int>> perTema = {};

  /// Le ultime partite, per la memoria dei personaggi.
  List<Map<String, dynamic>> ricordi = [];

  /// Missioni del giorno, premio di accesso e parole da ripassare.
  Map<String, dynamic> missioni = {};
  String? accessoUltimo;
  int accessoSerie = 0;
  List<Map<String, dynamic>> ripasso = [];

  /// Idea 17: livello onesto, un numero di abilità reale come l'Elo degli scacchi (parte da 1000).
  double elo = 1000;
  int partiteElo = 0;

  /// Idea 18: grado raggiunto (indice in [gradi]); per salire si supera la prova di 3 enigmi.
  int gradoIndice = -1;
  String? provaRitento;

  /// Momento dell'ultimo salvataggio (ms): decide se vale la copia del telefono o quella dell'account.
  int aggiornato = 0;

  /// Stagione in corso: numero, punti del pass, livelli già ritirati; e l'archivio delle passate.
  int stagioneN = 0, stagionePS = 0;
  Set<int> stagioneRitirati = {};
  List<Map<String, dynamic>> archivioStagioni = [];

  /// Sfida settimanale di LOKI.
  String? lokiSettimana, lokiEnigma;
  bool lokiFatta = false;
  Set<String> posseduti = {'nessuna'};
  List<String> ultime = [];
  String? giornoVideo;
  int videoOggi = 0;

  /// Chiamato dopo ogni salvataggio (per mandare i progressi all'account).
  void Function()? dopoSalvataggio;

  /// Economia sul server (dicembre 2026): ogni movimento di monete passa di qui; lo collega l'account,
  /// che lo manda al server solo quando l'economia è attiva (altrimenti resta tutto sul telefono come prima).
  void Function(String voce, int monete, String? rif)? movimentoMonete;

  /// Guadagno di monete per una voce che il server conosce (fisso, a tetto o una volta: decide il server).
  Future<void> guadagna(String voce, int n, {String? rif}) async {
    if (n <= 0) return;
    monete += n;
    await salva();
    movimentoMonete?.call(voce, n, rif);
  }

  Progressi(this._p) {
    try {
      applica(jsonDecode(_p.getString(_k) ?? '{}') as Map<String, dynamic>);
    } catch (_) {}
  }

  /// Carica i progressi da un JSON (dal telefono o dall'account).
  void applica(Map<String, dynamic> j) {
    risolti = {for (final x in j['risolti'] as List? ?? const []) x.toString()};
    recenti = [for (final x in j['recenti'] as List? ?? const []) x.toString()];
    storico = [for (final x in j['storico'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    votiEnigmi = {for (final e in (j['votiEnigmi'] as Map? ?? const {}).entries) e.key.toString(): (e.value as num).toInt()};
    punti = (j['punti'] ?? 0) as int;
    partite = (j['partite'] ?? 0) as int;
    vittorie = (j['vittorie'] ?? risolti.length) as int;
    tentativiTotali = (j['tentativi'] ?? 0) as int;
    indiziTotali = (j['indizi'] ?? 0) as int;
    perfetti = (j['perfetti'] ?? 0) as int;
    risoltiConPoco = (j['risoltiConPoco'] as num? ?? 0).toInt();
    skin = (j['skin'] as String?) ?? 'classico';
    ruotaGiorno = j['ruota'] as String?;
    forziereGiorno = j['forziere'] as String?;
    personale = j['personale'] as String?;
    avventura = {for (final e in ((j['avventura'] as Map?) ?? {}).entries) e.key.toString(): (e.value as num).toInt()};
    recordMini = {for (final e in ((j['recordMini'] as Map?) ?? {}).entries) e.key.toString(): (e.value as num).toInt()};
    trofeiVisti = j['trofeiVisti'] == null ? null : {...(j['trofeiVisti'] as List).cast<String>()};
    premiStudio = j['premiStudio'] == null ? null : {for (final e in (j['premiStudio'] as Map).entries) e.key.toString(): (e.value as num).toInt()};
    effetto = (j['effetto'] as String?) ?? 'e1';
    sfondoProfilo = (j['sfondoProfilo'] as String?) ?? 'sp01';
    cosmetiche = {for (final e in ((j['cosmetiche'] as Map?) ?? {}).entries) e.key.toString(): e.value.toString()};
    sfondo = (j['sfondo'] as String?) ?? 'classico';
    serieDaily = (j['serie'] ?? 0) as int;
    recordSerie = (j['record'] ?? 0) as int;
    monete = (j['monete'] ?? 120) as int;
    ultimaDaily = j['ultimaDaily'] as String?;
    nome = (j['nome'] as String?) ?? 'Giocatore';
    cornice = (j['cornice'] as String?) ?? 'nessuna';
    titolo = (j['titolo'] as String?) ?? '';
    ritratto = (j['ritratto'] as String?) ?? 'avatar';
    gettoni = (j['gettoni'] ?? 0) as int;
    scudi = (j['scudi'] ?? 0) as int;
    offerte = {for (final x in j['offerte'] as List? ?? const []) x.toString()};
    perTema = {
      for (final e in (j['perTema'] as Map? ?? const {}).entries)
        e.key.toString(): [for (final n in e.value as List) (n as num).toInt()]
    };
    ricordi = [for (final r in j['ricordi'] as List? ?? const []) Map<String, dynamic>.from(r as Map)];
    lokiSettimana = j['lokiSett'] as String?;
    lokiEnigma = j['lokiEnigma'] as String?;
    lokiFatta = j['lokiFatta'] == true;
    missioni = Map<String, dynamic>.from(j['missioni'] as Map? ?? const {});
    accessoUltimo = j['accessoUltimo'] as String?;
    accessoSerie = (j['accessoSerie'] ?? 0) as int;
    ripasso = [for (final r in j['ripasso'] as List? ?? const []) Map<String, dynamic>.from(r as Map)];
    posseduti = {'nessuna', for (final x in j['posseduti'] as List? ?? const []) x.toString()};
    ultime = [for (final x in j['ultime'] as List? ?? const []) x.toString()];
    giornoVideo = j['giornoVideo'] as String?;
    videoOggi = (j['videoOggi'] ?? 0) as int;
    elo = (j['elo'] as num? ?? 1000).toDouble();
    partiteElo = (j['partiteElo'] ?? 0) as int;
    // chi aveva già un grado dalla versione prima lo tiene: niente retrocessioni
    gradoIndice = (j['gradoIndice'] ?? _gradoDalLivello) as int;
    provaRitento = j['provaRitento'] as String?;
    aggiornato = (j['aggiornato'] as num? ?? 0).toInt();
    stagioneN = (j['stagioneN'] ?? 0) as int;
    stagionePS = (j['stagionePS'] ?? 0) as int;
    stagioneRitirati = {for (final x in j['stagioneRitirati'] as List? ?? const []) (x as num).toInt()};
    archivioStagioni = [for (final x in j['archivioStagioni'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
  }

  /// Livello: 400 punti per livello, come una scala lenta.
  int get livello => 1 + (punti / 400).floor().clamp(0, 98);
  double get progressoLivello => (punti % 400) / 400;
  int get puntiAlProssimo => 400 - punti % 400;

  /// Gradi: il livello sblocca la prova, la prova fa salire di grado.
  static const gradi = <(int, String)>[
    (1, 'Recluta'), (3, 'Apprendista'), (6, 'Esploratore'), (10, 'Cercatore'), (15, 'Associatore'),
    (21, 'Stratega'), (28, 'Maestro'), (36, 'Gran Maestro'), (46, 'Mente Cosmica'), (60, 'Leggenda'),
    (80, 'INFINITY'),
  ];
  int get _gradoDalLivello {
    var i = 0;
    for (var k = 0; k < gradi.length; k++) {
      if (livello >= gradi[k].$1) i = k;
    }
    return i;
  }

  String get grado => gradi[gradoIndice.clamp(0, gradi.length - 1)].$2;
  String? get prossimoGrado => gradoIndice + 1 < gradi.length ? gradi[gradoIndice + 1].$2 : null;
  int? get livelloProssimoGrado => gradoIndice + 1 < gradi.length ? gradi[gradoIndice + 1].$1 : null;

  /// La prova per il grado successivo si può tentare (livello raggiunto e non in attesa dopo una prova fallita).
  bool get provaDisponibile =>
      gradoIndice + 1 < gradi.length && livello >= gradi[gradoIndice + 1].$1 && (provaRitento == null || provaRitento!.compareTo(giorno(DateTime.now())) <= 0);

  /// Il livello onesto arrotondato, come si mostra.
  int get livelloOnesto => elo.round();

  /// Valore di difficoltà di un enigma sulla stessa scala del livello onesto.
  static double valoreDifficolta(String d) => switch (d) {
        'easy' => 850,
        'normal' => 1000,
        'hard' => 1150,
        'expert' => 1300,
        'legendary' => 1450,
        'mythic' => 1600,
        'impossible' => 1750,
        _ => 1000,
      };

  /// Aggiorna il livello onesto: vincere un enigma difficile con pochi indizi fa salire molto,
  /// perdere un enigma facile fa scendere. Restituisce la variazione.
  int aggiornaElo(Partita p, String difficolta) {
    final rd = valoreDifficolta(difficolta);
    final atteso = 1 / (1 + math.pow(10, (rd - elo) / 400));
    final risultato = !p.risolta ? 0.0 : (1 - .1 * (p.indiziUsati - 1) - (p.extraSvelati > 0 ? .15 : 0)).clamp(.45, 1.0);
    final k = partiteElo < 20 ? 40 : 24;
    final prima = elo;
    elo = (elo + k * (risultato - atteso)).clamp(400, 2600).toDouble();
    partiteElo++;
    return (elo - prima).round();
  }

  int get percentualeVittorie => partite == 0 ? 0 : (100 * vittorie / partite).round();
  double get mediaTentativi => vittorie == 0 ? 0 : tentativiTotali / vittorie;

  static String giorno(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  bool dailyFatta(DateTime oggi) => ultimaDaily == giorno(oggi);

  int get videoRimasti => giornoVideo == giorno(DateTime.now()) ? (videoAlGiorno - videoOggi).clamp(0, videoAlGiorno) : videoAlGiorno;

  Future<void> contaVideo() async {
    final oggi = giorno(DateTime.now());
    if (giornoVideo != oggi) {
      giornoVideo = oggi;
      videoOggi = 0;
    }
    videoOggi++;
    await salva();
  }

  Future<void> aggiungiMonete(int n, String voce, {String? rif}) => guadagna(voce, n, rif: rif);

  /// Usa un gettone indizio, se ne hai.
  Future<bool> usaGettone() async {
    if (gettoni <= 0) return false;
    gettoni--;
    await salva();
    return true;
  }

  /// Spende monete se bastano (con l'economia attiva la spesa la conferma il server).
  Future<bool> spendi(int n, [String voce = 'varie']) async {
    if (monete < n) return false;
    monete -= n;
    await salva();
    if (n > 0) movimentoMonete?.call('spesa:$voce', n, null);
    return true;
  }

  Future<Ricompensa> registra(Partita p, {String? tema, String? difficolta, DateTime? oggiDaily, bool saldoServer = false}) async {
    partite++;
    var scudiUsati = 0;
    final provaPrima = provaDisponibile;
    final deltaElo = aggiornaElo(p, difficolta ?? p.enigma.difficolta);
    if (tema != null) {
      final x = perTema[tema] ?? [0, 0, 0];
      x[0]++;
      if (p.risolta) x[1]++;
      x[2] += p.indiziUsati;
      perTema[tema] = x;
    }
    // ripasso degli errori: le parole perse tornano dopo qualche giorno, quelle trovate escono
    ripasso.removeWhere((r) => r['id'] == p.enigma.id);
    if (!p.risolta && p.modo != Modo.daily) {
      ripasso = [...ripasso, {'id': p.enigma.id, 'giorno': giorno(DateTime.now())}].reversed.take(30).toList().reversed.toList();
    }
    ricordi = [
      {
        'parola': p.enigma.parola,
        'risolta': p.risolta,
        'tentativi': p.tentativi.length,
        'indizi': p.indiziUsati,
        'quando': giorno(DateTime.now()),
        if (p.tentativi.isNotEmpty) 'migliore': p.classifica.first.parola,
      },
      ...ricordi,
    ].take(12).toList();
    final livelloPrima = livello;
    var esperienza = 0, m = 0, daily = 0, bonusLiv = 0;
    if (p.risolta) {
      vittorie++;
      tentativiTotali += p.tentativi.length;
      indiziTotali += p.indiziUsati;
      if (p.tentativi.length == 1 && p.indiziUsati == 1) perfetti++;
      if (p.indiziUsati <= 2) risoltiConPoco++;
      if (!risolti.contains(p.enigma.id)) {
        esperienza = p.esperienza * (saldoServer ? 1 : moltPunti);
        punti += esperienza;
        m = p.monete * (saldoServer ? 1 : moltMonete);
      }
      risolti.add(p.enigma.id);
      ultime = [p.enigma.parola, ...ultime.where((x) => x != p.enigma.parola)].take(20).toList();
    }
    if (p.modo == Modo.daily && !dailyFatta(oggiDaily ?? DateTime.now())) {
      // il giorno del Daily lo dà il server: spostare l'orologio del telefono non serve (anti-trucchi)
      final oggi = oggiDaily ?? DateTime.now();
      final ieri = giorno(oggi.subtract(const Duration(days: 1)));
      // giorno di grazia: niente serie punitive; ogni scudo copre un giorno saltato
      if (ultimaDaily == ieri) {
        serieDaily++;
      } else {
        final ultima = ultimaDaily == null ? null : DateTime.tryParse(ultimaDaily!);
        final saltati = ultima == null ? 999 : DateTime(oggi.year, oggi.month, oggi.day).difference(ultima).inDays - 1;
        if (serieDaily > 0 && saltati >= 1 && saltati <= scudi) {
          scudi -= saltati;
          scudiUsati = saltati;
          serieDaily++;
        } else {
          serieDaily = 1;
        }
      }
      if (serieDaily > recordSerie) recordSerie = serieDaily;
      ultimaDaily = giorno(oggi);
      if (p.risolta) daily = 40;
    }
    for (var l = livelloPrima + 1; l <= livello; l++) {
      bonusLiv += 5 + (l % 10 == 0 ? 25 : 0);
    }
    monete += m + daily + bonusLiv;
    await salva();
    // con l'economia sul server: le monete della partita le calcola il server (partita-esito), queste due voci hanno un tetto
    if (daily > 0) movimentoMonete?.call('daily-bonus', daily, null);
    if (bonusLiv > 0) movimentoMonete?.call('livello', bonusLiv, '$livello');
    return Ricompensa(
        esperienza: esperienza, monete: m,
        bonusDaily: daily,
        bonusLivello: bonusLiv,
        nuovoLivello: livello > livelloPrima,
        scudiUsati: scudiUsati,
        deltaElo: deltaElo,
        provaSbloccata: !provaPrima && provaDisponibile);
  }

  Map<String, dynamic> toJson() => {
        'risolti': risolti.toList(),
        'recenti': recenti,
        'votiEnigmi': votiEnigmi,
        'storico': storico,
        'punti': punti,
        'partite': partite,
        'vittorie': vittorie,
        'tentativi': tentativiTotali,
        'indizi': indiziTotali,
        'perfetti': perfetti,
        'risoltiConPoco': risoltiConPoco,
        'skin': skin,
        'ruota': ruotaGiorno,
        'forziere': forziereGiorno,
        'personale': personale,
        'recordMini': recordMini,
        'avventura': avventura,
        if (trofeiVisti != null) 'trofeiVisti': [...trofeiVisti!],
        if (premiStudio != null) 'premiStudio': premiStudio,
        'effetto': effetto,
        'sfondoProfilo': sfondoProfilo,
        'cosmetiche': cosmetiche,
        'sfondo': sfondo,
        'serie': serieDaily,
        'record': recordSerie,
        'monete': monete,
        'ultimaDaily': ultimaDaily,
        'nome': nome,
        'cornice': cornice,
        'titolo': titolo,
        'ritratto': ritratto,
        'gettoni': gettoni,
        'scudi': scudi,
        'offerte': offerte.toList(),
        'perTema': perTema,
        'ricordi': ricordi,
        'lokiSett': lokiSettimana,
        'lokiEnigma': lokiEnigma,
        'lokiFatta': lokiFatta,
        'missioni': missioni,
        'accessoUltimo': accessoUltimo,
        'accessoSerie': accessoSerie,
        'ripasso': ripasso,
        'posseduti': posseduti.toList(),
        'ultime': ultime,
        'giornoVideo': giornoVideo,
        'videoOggi': videoOggi,
        'elo': (elo * 10).round() / 10,
        'partiteElo': partiteElo,
        'gradoIndice': gradoIndice,
        'provaRitento': provaRitento,
        'aggiornato': aggiornato,
        'stagioneN': stagioneN,
        'stagionePS': stagionePS,
        'stagioneRitirati': stagioneRitirati.toList(),
        'archivioStagioni': archivioStagioni,
      };

  Future<void> salva() async {
    aggiornato = DateTime.now().millisecondsSinceEpoch;
    await _p.setString(_k, jsonEncode(toJson()));
    dopoSalvataggio?.call();
  }
}

/// Tutto quello che serve per giocare, caricato all'avvio.
class Gioco {
  final Sasd sasd;
  final Catalogo catalogo;
  final Progressi progressi;
  final FeedbackGioco feedback;
  final Server server;
  final Directory? cartella;
  final SharedPreferences prefs;
  final Regista regista = Regista();
  bool affinitaPrivataAttiva = false;

  Future<void> aggiornaAffinitaPrivata() async {
    try {
      final r = await server.get('/api/affinita/disponibilita', attesa: const Duration(seconds: 5));
      if (r.statusCode == 200) affinitaPrivataAttiva = (jsonDecode(r.body) as Map)['privata'] == true;
    } catch (_) {}
  }

  String get chiaveRivincitaSolo => 'affinity-rivincita-solo:${account.nick.toLowerCase()}';
  final Pubblicita pubblicita = Pubblicita();
  Future<bool> guardaVideoPremio() async {
    if (account.registrato) {
      final (premio, _) = await account.acc('premio-circuito');
      final fino = premio?['senzaVideoFino'];
      if (fino is num && fino > DateTime.now().millisecondsSinceEpoch) return true;
    }
    return pubblicita.guarda();
  }
  final Acquisti acquisti = Acquisti();
  final Account account;
  late final AcquistiPlus acquistiPlus = AcquistiPlus(account);
  late final AehtraGioco aehtra = AehtraGioco(server);

  String get _chiavePercorso => 'affinity-percorso-${account.registrato ? account.codice : "ospite"}';
  static const _ospitePercorso = 'affinity-percorso-ospite';
  Map<String, String> _risposteSolo(String k) =>
      Map<String, String>.from(jsonDecode(prefs.getString('$k-risposte') ?? '{}') as Map);

  int get soloRisolti {
    final k = _chiavePercorso;
    var n = (prefs.getInt('$k-solo') ?? 0).clamp(0, catalogo.solo.length);
    final risposte = _risposteSolo(k);
    while (n < catalogo.solo.length && risposte.containsKey(catalogo.solo[n])) { n++; }
    return n;
  }

  int get vittorieClassiche => prefs.getInt('$_chiavePercorso-vittorie') ?? 0;
  String? get scenaClassificataInAttesa {
    final k = _chiavePercorso;
    return account.registrato && prefs.getBool('$k-scena-classificata') == true ? k : null;
  }

  Future<void> concludiScenaClassificata(String percorso) async {
    await prefs.setBool('$percorso-scena-classificata', false);
  }

  static const avvisoPercorsoSolo = 'Completa i dieci enigmi iniziali in Solo per giocare a questa modalità.';
  Enigma? get prossimoSolo => soloRisolti < catalogo.solo.length ? catalogo.perId(catalogo.solo[soloRisolti]) : null;

  List<String> get semiCostellazioniSolo => [
    for (final id in catalogo.solo)
      prefs.getString('$_chiavePercorso-cielo-$id') ?? catalogo.perId(id)?.parola ?? id,
  ];

  /// Restituisce true solo per la soluzione che apre la Classica.
  Future<bool> risoltoInSolo(Enigma e, String tentativo, {List<Tentativo> tentativi = const []}) async {
    if (prossimoSolo?.id != e.id || !sasd.formeEsatte(e).contains(normalizza(tentativo))) return false;
    final k = _chiavePercorso;
    final salvato = await prefs.setString('$k-risposte', jsonEncode({..._risposteSolo(k), e.id: tentativo}));
    if (salvato) {
      final parole = tappeCostellazione(tentativi).map((t) => t.tentativo.parola);
      await prefs.setString('$k-cielo-${e.id}', [e.id, ...parole, if (parole.isEmpty) tentativo].join('|'));
    }
    return salvato && e.id == catalogo.solo.last;
  }

  /// Si inviano le risposte realmente giocate. Il server riconosce i replay
  /// e restituisce anche i progressi accumulati su un altro telefono.
  Future<void> sincronizzaPercorso() async {
    if (!account.registrato) return;
    final k = _chiavePercorso;
    final risposte = {..._risposteSolo(_ospitePercorso), ..._risposteSolo(k)};
    final (j, _) = await account.acc('percorso', risposte.isEmpty ? null : {'soluzioni': risposte});
    if (j == null || k != _chiavePercorso || j['solo'] is! List || j['vittorie'] is! num) return;
    final confermati = List<String>.from(j['solo'] as List);
    await prefs.setInt('$k-solo', math.max(prefs.getInt('$k-solo') ?? 0, confermati.length));
    final precedenti = prefs.getInt('$k-vittorie');
    final vittorie = (j['vittorie'] as num).toInt();
    // Un profilo già sbloccato, importato su un nuovo telefono, conserva il risultato.
    if (vittorie >= 10 && precedenti != null && precedenti < 10 &&
        !prefs.containsKey('$k-scena-classificata')) {
      await prefs.setBool('$k-scena-classificata', true);
    }
    await prefs.setInt('$k-vittorie', math.max(prefs.getInt('$k-vittorie') ?? 0, vittorie));
    for (final origine in [k, _ospitePercorso]) {
      final locali = _risposteSolo(origine);
      if (locali.isEmpty) continue;
      if (origine == _ospitePercorso) {
        for (final id in locali.keys.where(confermati.contains)) {
          final seme = prefs.getString('$origine-cielo-$id');
          if (seme != null && !prefs.containsKey('$k-cielo-$id')) await prefs.setString('$k-cielo-$id', seme);
        }
      }
      locali.removeWhere((id, _) => confermati.contains(id));
      await prefs.setString('$origine-risposte', jsonEncode(locali));
    }
  }

  Enigma enigmaDuello({bool classificata = false}) {
    final ids = classificata ? catalogo.classificata : catalogo.classica;
    final possibili = ids.map(catalogo.perId).whereType<Enigma>().where((e) => !catalogoFermi.contains(e.id)).toList();
    final nuovi = possibili.where((e) => !progressi.risolti.contains(e.id) && !progressi.recenti.contains(e.id)).toList();
    return _sceltaPesata(nuovi.isEmpty ? possibili : nuovi, math.Random(), 0);
  }

  late final _perParola = {for (final e in [...catalogo.base, ...catalogo.extra]) e.parola: e};
  Enigma perParola(String parola) => _perParola[parola] ??
      Enigma(id: 'parola-$parola', parola: parola, indizi: const []);

  Future<Affinita> valutaEnigma(Enigma e, String t) async {
    final locale = sasd.valuta(e, t);
    if (!locale.datiMancanti || !await caricaPercentuali(e.parola)) return locale;
    return sasd.valuta(e, t);
  }

  final _caricamentiPercentuali = <String, Future<bool>>{};

  Future<bool> caricaPercentuali(String parola) {
    if (sasd.percentuali!.contiene(parola)) return Future.value(true);
    return _caricamentiPercentuali.putIfAbsent(parola, () => _scaricaPercentuali(parola)
        .whenComplete(() { _caricamentiPercentuali.remove(parola); }));
  }

  Future<bool> _scaricaPercentuali(String parola) async {
    final archivio = sasd.percentuali!;
    final nome = base64Url.encode(utf8.encode(parola));
    final dir = cartella;
    final file = dir == null ? null : File('${dir.path}/percentuali-v1-${archivio.firma}-$nome');
    try {
      if (file != null && await file.exists()) {
        final dati = await file.readAsBytes();
        if (dati.length == 2 * archivio.parole) { archivio.aggiungi(parola, dati); return true; }
      }
      final r = await server.get('/api/affinita/riga?parola=${Uri.encodeQueryComponent(parola)}',
          attesa: const Duration(seconds: 8));
      if (r.statusCode != 200 || r.headers['x-affinity-vocabolario'] != archivio.firma) return false;
      archivio.aggiungi(parola, r.bodyBytes);
      if (file != null) await file.writeAsBytes(r.bodyBytes);
      return true;
    } catch (_) { return false; }
  }

  /// Tema di ogni parola del catalogo (per il Filo e i punti deboli).
  final Map<String, String> temi = {};

  /// Categorie e sottocategorie (1/12/2026): scelte a mano per il catalogo, da Surrexi per i suoi enigmi.
  Categorie categorie = Categorie();

  Future<void> aggiornaCategorie() => categorie.aggiorna((p) => server.get(p, attesa: const Duration(seconds: 15)), prefs);

  // ---- parole che il gioco non conosce (refusi, dicembre 2026)
  static const _kSconosciute = 'affinity-sconosciute';
  static const _kEquivalenze = 'affinity-equivalenze';

  /// Parole approvate dall'admin: valgono come una parola che il gioco conosce già.
  void _caricaEquivalenze() {
    try {
      final m = jsonDecode(prefs.getString(_kEquivalenze) ?? '{}') as Map;
      sasd.impostaEquivalenze({for (final e in (m['equivalenze'] as Map? ?? const {}).entries) e.key.toString(): e.value.toString()});
    } catch (_) {}
  }

  Future<void> aggiornaEquivalenze() async {
    try {
      final r = await server.get('/api/parole-extra', attesa: const Duration(seconds: 15));
      if (r.statusCode != 200) return;
      final t = utf8.decode(r.bodyBytes);
      if (jsonDecode(t) is! Map) return;
      await prefs.setString(_kEquivalenze, t);
      _caricaEquivalenze();
    } catch (_) {}
  }

  /// Tiene da parte una parola sconosciuta: partono a gruppi verso il server (anonime, con il codice del telefono).
  void segnaSconosciuta(String parola) {
    final p = normalizza(parola);
    if (p.length < 2 || p.length > 30) return;
    final l = prefs.getStringList(_kSconosciute) ?? <String>[];
    if (l.contains(p)) return;
    l.add(p);
    prefs.setStringList(_kSconosciute, l.length > 40 ? l.sublist(l.length - 40) : l);
    if (l.length >= 5) inviaSconosciute();
  }

  Future<void> inviaSconosciute() async {
    final l = prefs.getStringList(_kSconosciute) ?? <String>[];
    if (l.isEmpty) return;
    try {
      final r = await server.post('/api/parole-sconosciute', {'dispositivo': dispositivo, 'parole': l.take(10).toList()},
          attesa: const Duration(seconds: 10));
      if (r.statusCode == 200) await prefs.setStringList(_kSconosciute, l.skip(10).toList());
    } catch (_) {}
  }

  /// Quanti enigmi giocabili ci sono in una categoria (o sottocategoria) e quanti non sono ancora risolti.
  (int, int) quantiIn(String categoria, [String? sottocategoria]) {
    var tot = 0, liberi = 0;
    for (final e in catalogo.liberi) {
      if (catalogoFermi.contains(e.id) || !categorie.corrisponde(e, categoria, sottocategoria)) continue;
      tot++;
      if (!progressi.risolti.contains(e.id)) liberi++;
    }
    return (tot, liberi);
  }
  String? temaDi(Enigma e) => (e.tema != null && e.tema!.isNotEmpty) ? e.tema : temi[e.parola];

  static const premioLoki = 60;

  /// Idea 86: difficoltà vera di ogni parola (dal server, salvata sul telefono).
  Map<String, Map<String, dynamic>> difficoltaVere = {};

  /// La difficoltà da usare: quella vera se la parola è stata giocata abbastanza, altrimenti quella stimata.
  String difficoltaDi(Enigma e) => (difficoltaVere[e.parola]?['livello'] as String?) ?? e.difficolta;

  Future<void> scaricaDifficolta() async {
    try {
      final r = await server.get('/api/difficolta', attesa: const Duration(seconds: 15));
      if (r.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      difficoltaVere = {
        // partenza: livello stimato (analisi delle parole o stima di Surrexi) per le parole ancora poco giocate
        for (final e in (j['partenza'] as Map? ?? const {}).entries) e.key.toString(): {'livello': e.value.toString(), 'provvisorio': true},
        for (final e in (j['parole'] as Map? ?? const {}).entries) e.key.toString(): Map<String, dynamic>.from(e.value as Map)
      };
      await prefs.setString('affinity-difficolta', jsonEncode(difficoltaVere));
    } catch (_) {}
  }

  /// Idea 87 e 80: il giorno del Daily lo decide il server (orario italiano), non l'orologio del telefono.
  String? giornoServer;
  Enigma? _dailyServer;
  DateTime get oggiDaily => (giornoServer == null ? null : DateTime.tryParse(giornoServer!)) ?? DateTime.now();

  /// Il Daily di oggi: un enigma nuovo di Surrexi approvato e mai visto, se il server lo dà;
  /// altrimenti (senza rete) quello del catalogo sul telefono.
  Future<Enigma> dailyDiOggi() async {
    try {
      final r = await server.get('/api/daily', attesa: const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        giornoServer = j['giorno'] as String?;
        final e = j['enigma'];
        if (e is Map) {
          _dailyServer = Enigma.daJson({...Map<String, dynamic>.from(e), 'autore': 'aehtra', 'daily': true});
          await prefs.setString('affinity-daily', jsonEncode({'giorno': giornoServer, 'enigma': _dailyServer!.toJson()}));
        } else {
          _dailyServer = null;
        }
      }
    } catch (_) {
      try {
        final j = jsonDecode(prefs.getString('affinity-daily') ?? '{}') as Map<String, dynamic>;
        if (j['giorno'] == Progressi.giorno(DateTime.now()) && j['enigma'] is Map) {
          _dailyServer = Enigma.daJson(Map<String, dynamic>.from(j['enigma'] as Map));
          giornoServer = j['giorno'] as String;
        }
      } catch (_) {}
    }
    return _dailyServer ?? catalogo.daily(oggiDaily);
  }

  /// Codice anonimo del telefono (per la classifica del Daily degli ospiti).
  String get dispositivo {
    var d = prefs.getString('affinity-dispositivo');
    if (d == null) {
      final r = math.Random.secure();
      d = List.generate(4, (_) => r.nextInt(1 << 16).toRadixString(16).padLeft(4, '0')).join('-');
      prefs.setString('affinity-dispositivo', d);
    }
    return d;
  }

  /// Manda il risultato del Daily al server, che controlla che sia credibile e dà la posizione del giorno.
  Future<Map<String, dynamic>?> esitoDaily(Partita p) async {
    try {
      final r = await server.post(
        '/api/daily/esito',
        {
          'dispositivo': dispositivo,
          'enigma': p.enigma.id,
          'risolta': p.risolta,
          'indizi': p.indiziUsati,
          'tentativi': p.tentativi.length,
          'secondi': p.durata.inSeconds,
        },
        intestazioni: account.auth,
        attesa: const Duration(seconds: 10),
      );
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Idea 13: l'enigma dei giocatori della settimana (dal server), o null.
  Future<Enigma?> enigmaSettimana() async {
    try {
      final r = await server.get('/api/enigma-settimana', attesa: const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final e = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['enigma'];
      if (e == null) return null;
      final m = Map<String, dynamic>.from(e as Map);
      return Enigma.daJson({...m, 'autore': (m['autore'] ?? '').toString().isEmpty ? 'giocatore' : m['autore']});
    } catch (_) {
      return null;
    }
  }

  /// Idea 12: evento a tempo (monete o punti doppi) dal server.
  Map<String, dynamic>? evento;
  Future<void> scaricaEvento() async {
    try {
      final r = await server.get('/api/evento', attesa: const Duration(seconds: 10));
      if (r.statusCode != 200) return;
      final ev = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['evento'];
      evento = ev == null ? null : Map<String, dynamic>.from(ev as Map);
    } catch (_) {}
    final attivo = evento != null && (DateTime.tryParse(evento!['fino'].toString())?.isAfter(DateTime.now()) ?? false);
    Progressi.moltMonete = attivo && evento!['tipo'] == 'monete' ? 2 : 1;
    Progressi.moltPunti = attivo && evento!['tipo'] == 'punti' ? 2 : 1;
    if (!attivo) evento = null;
  }

  /// Idea 3: la festa vicina (stesso calendario del pod): (id, nome) o null.
  static (String, String)? festa([DateTime? d]) {
    final o = d ?? DateTime.now();
    final g = DateTime(o.year, o.month, o.day), a = o.year;
    DateTime pasqua() {
      final x = a % 19, b = a ~/ 100, c = a % 100, dd = b ~/ 4, e = b % 4, f = (b + 8) ~/ 25, gg = (b - f + 1) ~/ 3;
      final h = (19 * x + b - dd - gg + 15) % 30, i = c ~/ 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (x + 11 * h + 22 * l) ~/ 451;
      return DateTime(a, (h + l - 7 * m + 114) ~/ 31, ((h + l - 7 * m + 114) % 31) + 1);
    }

    final p = pasqua();
    final feste = <(String, String, DateTime, DateTime)>[
      ('natale', 'Natale', DateTime(a, 12, 1), DateTime(a, 12, 26)),
      ('capodanno', 'Capodanno', DateTime(a, 12, 27), DateTime(a, 12, 31)),
      ('capodanno', 'Capodanno', DateTime(a, 1, 1), DateTime(a, 1, 6)),
      ('sanvalentino', 'San Valentino', DateTime(a, 2, 7), DateTime(a, 2, 14)),
      ('carnevale', 'Carnevale', p.subtract(const Duration(days: 57)), p.subtract(const Duration(days: 46))),
      ('pasqua', 'Pasqua', p.subtract(const Duration(days: 10)), p.add(const Duration(days: 1))),
      ('ferragosto', 'Ferragosto', DateTime(a, 8, 5), DateTime(a, 8, 16)),
      ('halloween', 'Halloween', DateTime(a, 10, 18), DateTime(a, 10, 31)),
    ];
    for (final f in feste) {
      if (!g.isBefore(f.$3) && !g.isAfter(f.$4)) return (f.$1, f.$2);
    }
    return null;
  }

  /// Gli enigmi speciali della festa vicina (creati da Surrexi e approvati), non ancora risolti.
  List<Enigma> enigmiFesta() {
    final f = festa();
    if (f == null) return const [];
    return [for (final e in catalogo.aehtra) if (e.tema == f.$2 && !progressi.risolti.contains(e.id)) e];
  }

  /// 👍/👎 del giocatore su tutto l'enigma: va al server; con troppi 👎 l'enigma torna da solo a Surrexi.
  Future<void> votaEnigma(Enigma e, int voto) async {
    if (progressi.votiEnigmi[e.id] == voto) return;
    progressi.votiEnigmi[e.id] = voto;
    if (progressi.votiEnigmi.length > 1500) progressi.votiEnigmi.remove(progressi.votiEnigmi.keys.first);
    await progressi.salva();
    await feedback.aggiungi({
      'tipo': 'enigma_voto',
      'enigma': e.id,
      'parola': e.parola,
      'indizi': e.indizi,
      'difficolta': e.difficolta,
      'autore': e.autore,
      'voto': voto,
      'dispositivo': dispositivo,
      if (account.registrato) 'giocatore': account.nick,
    });
    feedback.invia();
  }

  /// Enigmi del catalogo dell'app fermati dall'admin (in revisione) o tolti: non escono nelle partite.
  Set<String> catalogoFermi = {};

  /// Scarica dal server cosa l'admin ha deciso sugli enigmi del catalogo: fermi, tolti o corretti.
  Future<void> scaricaModificheCatalogo() async {
    try {
      final r = await server.get('/api/catalogo-modifiche', attesa: const Duration(seconds: 15));
      if (r.statusCode != 200) return;
      final testo = utf8.decode(r.bodyBytes);
      _applicaModifiche(jsonDecode(testo) as Map<String, dynamic>);
      await prefs.setString('affinity-catalogo-modifiche', testo);
    } catch (_) {}
  }

  void _applicaModifiche(Map<String, dynamic> j) {
    catalogoFermi = {
      for (final x in [...j['sospesi'] as List? ?? const [], ...j['tolti'] as List? ?? const []]) x.toString(),
    };
    for (final c in j['corretti'] as List? ?? const []) {
      final m = Map<String, dynamic>.from(c as Map);
      final i = catalogo.base.indexWhere((e) => e.id == m['id']);
      final indizi = [for (final x in m['indizi'] as List? ?? const []) x.toString()];
      if (i < 0 || indizi.length < 3) continue;
      final e = catalogo.base[i];
      catalogo.base[i] = Enigma(
          id: e.id, parola: e.parola, indizi: indizi, difficolta: e.difficolta, forme: e.forme, daily: e.daily, autore: e.autore, tema: e.tema, categoria: e.categoria, sottocategoria: e.sottocategoria);
    }
  }

  /// L'enigma della prossima partita normale: casuale, ma pesato sull'abilità del giocatore.
  /// Si preferiscono quelli vicini al suo livello onesto (un po' sopra, per crescere),
  /// mai quelli già risolti, fermati dall'admin o giocati di recente.
  Enigma enigmaPerTe({math.Random? rnd, String? tema, double spostamento = 0, String? categoria, String? sottocategoria}) {
    final caso = rnd ?? math.Random();
    if (categoria != null) {
      // scelta del giocatore: solo quella categoria; finiti i nuovi, si rigiocano quelli già risolti
      final tutti = catalogo.liberi.where((e) => !catalogoFermi.contains(e.id) && categorie.corrisponde(e, categoria, sottocategoria)).toList();
      if (tutti.isNotEmpty) {
        final recenti = progressi.recenti.toSet();
        var scelta = tutti.where((e) => !progressi.risolti.contains(e.id) && !recenti.contains(e.id)).toList();
        if (scelta.isEmpty) scelta = tutti.where((e) => !progressi.risolti.contains(e.id)).toList();
        if (scelta.isEmpty) scelta = tutti.where((e) => !recenti.contains(e.id)).toList();
        if (scelta.isEmpty) scelta = tutti;
        return _sceltaPesata(scelta, caso, spostamento);
      }
    }
    final recenti = progressi.recenti.toSet();
    bool libero(Enigma e) => !progressi.risolti.contains(e.id) && !catalogoFermi.contains(e.id);
    var pool = catalogo.liberi.where((e) => libero(e) && !recenti.contains(e.id)).toList();
    if (pool.isEmpty) pool = catalogo.liberi.where(libero).toList();
    if (pool.isEmpty) pool = catalogo.liberi.where((e) => !catalogoFermi.contains(e.id)).toList();
    if (pool.isEmpty) pool = catalogo.liberi;
    // obiettivo: poco sopra il livello; chi ha giocato poco resta vicino al suo livello
    // allenamento (idea 6): solo il tema scelto, se ce ne sono abbastanza
    if (tema != null) {
      final sulTema = pool.where((e) => temaDi(e) == tema).toList();
      if (sulTema.length >= 3) pool = sulTema;
    }
    return _sceltaPesata(pool, caso, spostamento);
  }

  /// Un enigma vicino al livello del giocatore (un po' sopra), con qualche sorpresa.
  Enigma _sceltaPesata(List<Enigma> pool, math.Random caso, double spostamento) {
    final obiettivo = progressi.elo + (progressi.partiteElo < 10 ? 20 : 70) + spostamento;
    final debole = temaDebole;
    final pesi = <double>[];
    var totale = 0.0;
    for (final e in pool) {
      final d = Progressi.valoreDifficolta(difficoltaDi(e)) - obiettivo;
      var w = math.exp(-(d * d) / (2 * 170 * 170)) + .04; // anche i lontani hanno una piccola possibilità
      if (debole != null && temaDi(e) == debole) w *= 1.3; // un po' più spesso il tema in cui si va peggio
      if (e.autore == 'aehtra') w *= 1.15; // gli enigmi nuovi e approvati escono un po' di più
      pesi.add(w);
      totale += w;
    }
    var x = caso.nextDouble() * totale;
    for (var i = 0; i < pool.length; i++) {
      x -= pesi[i];
      if (x <= 0) return pool[i];
    }
    return pool.last;
  }

  /// Idea 18: i 3 enigmi della prova di grado, un po' sopra il livello onesto, mai risolti.
  List<Enigma> enigmiProva() {
    final obiettivo = progressi.elo + 120;
    final liberi = catalogo.liberi.where((e) => !progressi.risolti.contains(e.id)).toList()..shuffle();
    liberi.sort((a, b) => (Progressi.valoreDifficolta(difficoltaDi(a)) - obiettivo)
        .abs()
        .compareTo((Progressi.valoreDifficolta(difficoltaDi(b)) - obiettivo).abs()));
    return liberi.take(3).toList();
  }

  /// Il tema in cui il giocatore va peggio (meno vittorie, più indizi), se ha giocato abbastanza.
  String? get temaDebole {
    String? peggiore;
    var punteggio = double.infinity;
    progressi.perTema.forEach((t, x) {
      if (x[0] < 2) return;
      final v = x[1] / x[0] - (x[2] / x[0]) / 10;
      if (v < punteggio) {
        punteggio = v;
        peggiore = t;
      }
    });
    return peggiore;
  }

  /// La sfida di LOKI della settimana: un enigma non ancora risolto sul tema più debole.
  /// Null se questa settimana è già stata vinta.
  Enigma? sfidaLoki() {
    final oggi = DateTime.now();
    final sett = Progressi.giorno(oggi.subtract(Duration(days: oggi.weekday - 1)));
    final pr = progressi;
    if (pr.lokiSettimana != sett) {
      final debole = temaDebole;
      final liberi = catalogo.liberi.where((e) => !pr.risolti.contains(e.id)).toList();
      if (liberi.isEmpty) return null;
      final sulTema = debole == null ? <Enigma>[] : liberi.where((e) => temaDi(e) == debole).toList();
      final scelta = (sulTema.isNotEmpty ? sulTema : liberi)..shuffle();
      scelta.sort((a, b) => Enigma.nomiDifficolta.keys.toList().indexOf(b.difficolta).compareTo(Enigma.nomiDifficolta.keys.toList().indexOf(a.difficolta)));
      pr.lokiSettimana = sett;
      pr.lokiEnigma = scelta.first.id;
      pr.lokiFatta = false;
      pr.salva();
    }
    if (pr.lokiFatta) return null;
    for (final e in catalogo.liberi) {
      if (e.id == pr.lokiEnigma) return e;
    }
    return null;
  }

  /// Da chiamare dopo la partita della sfida: se è stata vinta dà il premio. Vero se vinta.
  Future<bool> chiudiSfidaLoki(Enigma e) async {
    if (progressi.lokiFatta || e.id != progressi.lokiEnigma || !progressi.risolti.contains(e.id)) return false;
    progressi.lokiFatta = true;
    await progressi.aggiungiMonete(premioLoki, 'loki');
    return true;
  }

  Gioco._(this.sasd, this.catalogo, this.progressi, this.feedback, this.server, this.cartella, this.prefs)
      : account = Account(prefs, server, progressi) {
    progressi.movimentoMonete = (voce, n, rif) => account.movimento(voce, n, rif: rif);
  }

  static Future<Uint8List> _caricaArchivioPercentuali() async {
    const asset = 'assets/dati/affinita.bin';
    if (!kIsWeb || !const bool.fromEnvironment('ALLUSIVE_ASSET_CHUNKS')) {
      return Uint8List.sublistView(await rootBundle.load(asset));
    }
    final manifest = jsonDecode(await rootBundle.loadString('$asset.chunks.json')) as Map;
    final n = manifest['parti'] as int;
    final lunghezza = manifest['byte'] as int;
    if (n < 1 || n > 20 || lunghezza < 1 || lunghezza > 150 * 1024 * 1024) {
      throw const FormatException('Archivio percentuali web non valido');
    }
    final parti = await Future.wait([
      for (var i = 0; i < n; i++) rootBundle.load('$asset.part$i'),
    ]);
    final byte = Uint8List(lunghezza);
    var offset = 0;
    for (final parte in parti) {
      final dati = Uint8List.sublistView(parte);
      if (offset + dati.length > lunghezza) throw const FormatException('Archivio percentuali web troppo grande');
      byte.setAll(offset, dati);
      offset += dati.length;
    }
    if (offset != lunghezza) throw const FormatException('Archivio percentuali web incompleto');
    return byte;
  }

  static Future<Gioco> carica() async {
    final prefs = await SharedPreferences.getInstance();
    Directory? cartella;
    if (!kIsWeb) {
      final base = await getApplicationSupportDirectory();
      cartella = await Directory('${base.path}/gioco').create(recursive: true);
    }
    Future<String> testo(String f) => rootBundle.loadString('assets/dati/$f', cache: false);
    final voc = await testo('vocabolario.txt');
    final vet = (await rootBundle.load('assets/dati/vettori.bin')).buffer.asUint8List();
    final aff = await _caricaArchivioPercentuali();
    final motivi = await rootBundle.load('assets/dati/motivi_affinita.gz');
    final datiMotivi = Uint8List.sublistView(motivi);
    final plu = await testo('plurali.json');
    final sin = await testo('sinonimi.json');
    final cat = await testo('enigmi.json');
    Map<String, String> temi = {};
    try {
      temi = {for (final e in (jsonDecode(await testo('temi.json')) as Map).entries) e.key.toString(): e.value.toString()};
    } catch (_) {}
    Effetti.carica(prefs);
    GraficaVfx.carica(prefs);
    await Stagioni.carica();
    Sasd prepara() => Sasd.daDati(vocabolario: voc, vettori: vet, archivioPercentuali: aff, motiviAffinita: datiMotivi, plurali: plu, sinonimi: sin);
    final sasd = kIsWeb ? prepara() : await Isolate.run(prepara);
    final catalogo = Catalogo.daJson(cat);
    final server = serverGioco();
    final archivio = ArchivioTelefono(prefs);
    final feedback = cartella == null ? FeedbackGioco.web(archivio, server) : FeedbackGioco.nativo(CodaFeedback(cartella, archivio, server));
    final g = Gioco._(sasd, catalogo, Progressi(prefs), feedback, server, cartella, prefs);
    g.temi.addAll(temi);
    g.categorie = await Categorie.carica(prefs);
    g._caricaEquivalenze();
    g._caricaAehtraLocali();
    applicaAspetto(g.progressi);
    Notte.carica(prefs);
    try {
      final m = prefs.getString('affinity-catalogo-modifiche');
      if (m != null) g._applicaModifiche(jsonDecode(m) as Map<String, dynamic>);
    } catch (_) {}
    try {
      g.difficoltaVere = {
        for (final e in (jsonDecode(prefs.getString('affinity-difficolta') ?? '{}') as Map).entries)
          e.key.toString(): Map<String, dynamic>.from(e.value as Map)
      };
    } catch (_) {}
    return g;
  }

  static const _cacheEnigmiWeb = 'allusive-web-enigmi-v1';
  File? get _fileAehtra {
    final dir = cartella;
    return dir == null ? null : File('${dir.path}/enigmi_aehtra.json');
  }

  void _caricaAehtraLocali() {
    try {
      // dalla 0.5 valgono solo gli enigmi approvati: quelli scaricati prima si buttano una volta
      final file = _fileAehtra;
      if (prefs.getBool('affinity-enigmi-optin') != true) {
        if (file?.existsSync() == true) file!.deleteSync();
        if (file == null) prefs.remove(_cacheEnigmiWeb);
        prefs.setBool('affinity-enigmi-optin', true);
        return;
      }
      final testo = file == null ? prefs.getString(_cacheEnigmiWeb) : (file.existsSync() ? file.readAsStringSync() : null);
      if (testo == null) return;
      final l = jsonDecode(testo) as List;
      catalogo.aggiungiAehtra([for (final e in l) Enigma.daJson(e as Map<String, dynamic>)]);
    } catch (_) {}
  }

  /// Scarica dal server gli enigmi di Surrexi approvati dall'admin (opt-in: solo quelli).
  /// Sostituisce quelli sul telefono, così valgono anche le correzioni e le esclusioni.
  /// Restituisce quanti sono arrivati di nuovo.
  Future<int> scaricaEnigmiAehtra() async {
    try {
      final r = await server.get('/api/enigmi?approvati=1');
      if (r.statusCode != 200) return 0;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final approvati = <Enigma>[];
      for (final e in j['enigmi'] as List? ?? const []) {
        try {
          approvati.add(Enigma.daJson({...Map<String, dynamic>.from(e as Map), 'autore': 'aehtra'}));
        } catch (_) {}
      }
      final n = catalogo.sostituisciAehtra(approvati);
      final dati = jsonEncode(catalogo.aehtra.map((e) => e.toJson()).toList());
      final file = _fileAehtra;
      if (file == null) {
        await prefs.setString(_cacheEnigmiWeb, dati);
      } else {
        await file.writeAsString(dati);
      }
      return n;
    } catch (_) {
      return 0;
    }
  }

  /// Mappa universale: contatori mondiali di tutte le parole (dal server).
  Future<Map<String, dynamic>?> scaricaMappa() async {
    try {
      final r = await server.get('/api/mappa', attesa: const Duration(seconds: 15));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Dettaglio di una parola accesa: scopritore e parole usate per arrivarci.
  Future<Map<String, dynamic>?> parolaMappa(String parola) async {
    try {
      final r = await server.get('/api/mappa/parola?p=${Uri.encodeQueryComponent(parola)}', attesa: const Duration(seconds: 15));
      if (r.statusCode != 200) return null;
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Salva i progressi e manda al server il feedback della partita (per far crescere Surrexi).
  Future<Ricompensa> fine(Partita p, {bool avventura = false}) async {
    progressi.segnaGiocato(p.enigma.id);
    progressi.storico = [
      {
        'id': p.enigma.id,
        'p': p.enigma.parola,
        'r': p.risolta,
        'i': p.indiziUsati,
        't': p.tentativi.length,
        's': p.durata.inSeconds,
        'm': p.modo.name,
        'q': DateTime.now().toIso8601String().substring(0, 16),
        'b': p.tentativi.isEmpty ? 0 : p.tentativi.map((t) => t.percentuale).reduce(math.max).round(),
      },
      ...progressi.storico,
    ].take(150).toList();
    Obiettivi.partita(progressi, p);
    Stagioni.partita(progressi, p);
    if (!avventura && account.registrato) {
      // idea 33: la partita conta per la lega della settimana (il server controlla che sia credibile)
      account.accInCoda('lega-partita', {
        'risolta': p.risolta,
        'indizi': p.indiziUsati,
        'tentativi': p.tentativi.length,
        'secondi': p.durata.inSeconds,
        'modo': p.modo.name,
        'elo': progressi.livelloOnesto,
        'grado': progressi.grado,
        if (p.risolta) 'parola': p.enigma.parola,
        'enigma': p.enigma.id,
      });
    }
    final r = await progressi.registra(p, tema: temaDi(p.enigma), difficolta: difficoltaDi(p.enigma), oggiDaily: oggiDaily, saldoServer: account.economiaAttiva);
    // economia sul server: le monete della partita le calcola il server, una volta per enigma (ID stabile della partita)
    account.partitaEsito({
      'partita': '${p.enigma.id}-${p.inizio.microsecondsSinceEpoch}',
      'enigma': p.enigma.id,
      'tentativi': p.tentativi.length.clamp(1, 500),
      'indizi': p.indiziUsati,
      'secondi': p.durata.inSeconds,
      'risolta': p.risolta,
      'extraSvelati': p.extraSvelati,
    });
    await feedback.aggiungi({
      'tipo': 'partita',
      if (account.registrato) 'giocatore': account.nick,
      'modo': p.modo.name,
      'enigma': p.enigma.id,
      'parola': p.enigma.parola,
      'autore': p.enigma.autore,
      'risolta': p.risolta,
      'indizi': p.indiziUsati,
      'secondi': p.durata.inSeconds,
      'tentativi': [for (final t in p.tentativi) [t.parola, t.percentuale]],
      'extra': p.extraSvelati,
      'elo': progressi.livelloOnesto,
    });
    feedback.invia();
    return r;
  }
}
