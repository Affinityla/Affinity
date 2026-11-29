import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:aehtra_core/aehtra_core.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'account.dart';
import 'acquisti.dart';
import 'pubblicita.dart';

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
  final int monete, bonusDaily, bonusLivello;
  final bool nuovoLivello;
  const Ricompensa({this.monete = 0, this.bonusDaily = 0, this.bonusLivello = 0, this.nuovoLivello = false});
  int get totale => monete + bonusDaily + bonusLivello;
}

/// I progressi del giocatore: sul telefono e, per chi ha un account, anche sul server.
class Progressi {
  static const _k = 'affinity-progressi-v1';
  static const videoAlGiorno = 5;
  final SharedPreferences _p;
  Set<String> risolti = {};
  int punti = 0, partite = 0, vittorie = 0, tentativiTotali = 0, indiziTotali = 0, perfetti = 0;
  int serieDaily = 0, recordSerie = 0;
  int monete = 120;
  String? ultimaDaily;
  String nome = 'Giocatore';
  String cornice = 'nessuna';
  String titolo = '';
  String ritratto = 'avatar';
  int gettoni = 0, scudi = 0;
  Set<String> offerte = {};
  Set<String> posseduti = {'nessuna'};
  List<String> ultime = [];
  String? giornoVideo;
  int videoOggi = 0;

  /// Chiamato dopo ogni salvataggio (per mandare i progressi all'account).
  void Function()? dopoSalvataggio;

  Progressi(this._p) {
    try {
      applica(jsonDecode(_p.getString(_k) ?? '{}') as Map<String, dynamic>);
    } catch (_) {}
  }

  /// Carica i progressi da un JSON (dal telefono o dall'account).
  void applica(Map<String, dynamic> j) {
    risolti = {for (final x in j['risolti'] as List? ?? const []) x.toString()};
    punti = (j['punti'] ?? 0) as int;
    partite = (j['partite'] ?? 0) as int;
    vittorie = (j['vittorie'] ?? risolti.length) as int;
    tentativiTotali = (j['tentativi'] ?? 0) as int;
    indiziTotali = (j['indizi'] ?? 0) as int;
    perfetti = (j['perfetti'] ?? 0) as int;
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
    posseduti = {'nessuna', for (final x in j['posseduti'] as List? ?? const []) x.toString()};
    ultime = [for (final x in j['ultime'] as List? ?? const []) x.toString()];
    giornoVideo = j['giornoVideo'] as String?;
    videoOggi = (j['videoOggi'] ?? 0) as int;
  }

  /// Livello: 400 punti per livello, come una scala lenta.
  int get livello => 1 + (punti / 400).floor().clamp(0, 98);
  double get progressoLivello => (punti % 400) / 400;
  int get puntiAlProssimo => 400 - punti % 400;

  static const _gradi = [
    [1, 'Recluta'], [3, 'Apprendista'], [6, 'Esploratore'], [10, 'Cercatore'], [15, 'Associatore'],
    [21, 'Stratega'], [28, 'Maestro'], [36, 'Gran Maestro'], [46, 'Mente Cosmica'], [60, 'Leggenda'],
  ];
  String get grado {
    var g = 'Recluta';
    for (final x in _gradi) {
      if (livello >= (x[0] as int)) g = x[1] as String;
    }
    return g;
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

  Future<void> aggiungiMonete(int n) async {
    monete += n;
    await salva();
  }

  /// Usa un gettone indizio, se ne hai.
  Future<bool> usaGettone() async {
    if (gettoni <= 0) return false;
    gettoni--;
    await salva();
    return true;
  }

  /// Spende monete se bastano.
  Future<bool> spendi(int n) async {
    if (monete < n) return false;
    monete -= n;
    await salva();
    return true;
  }

  Future<Ricompensa> registra(Partita p) async {
    partite++;
    final livelloPrima = livello;
    var m = 0, daily = 0, bonusLiv = 0;
    if (p.risolta) {
      vittorie++;
      tentativiTotali += p.tentativi.length;
      indiziTotali += p.indiziUsati;
      if (p.tentativi.length == 1 && p.indiziUsati == 1) perfetti++;
      if (!risolti.contains(p.enigma.id)) {
        punti += p.punti;
        m = p.monete;
      }
      risolti.add(p.enigma.id);
      ultime = [p.enigma.parola, ...ultime.where((x) => x != p.enigma.parola)].take(20).toList();
    }
    if (p.modo == Modo.daily) {
      final oggi = DateTime.now();
      final ieri = giorno(oggi.subtract(const Duration(days: 1)));
      // giorno di grazia: niente serie punitive; uno scudo copre un giorno saltato
      final altroIeri = giorno(oggi.subtract(const Duration(days: 2)));
      if (ultimaDaily == ieri || ultimaDaily == giorno(oggi)) {
        serieDaily++;
      } else if (ultimaDaily == altroIeri && scudi > 0 && serieDaily > 0) {
        scudi--;
        serieDaily++;
      } else {
        serieDaily = 1;
      }
      if (serieDaily > recordSerie) recordSerie = serieDaily;
      ultimaDaily = giorno(oggi);
      if (p.risolta) daily = 20 + 5 * (serieDaily.clamp(1, 7) - 1);
    }
    for (var l = livelloPrima + 1; l <= livello; l++) {
      bonusLiv += 5 + (l % 10 == 0 ? 25 : 0);
    }
    monete += m + daily + bonusLiv;
    await salva();
    return Ricompensa(monete: m, bonusDaily: daily, bonusLivello: bonusLiv, nuovoLivello: livello > livelloPrima);
  }

  Map<String, dynamic> toJson() => {
        'risolti': risolti.toList(),
        'punti': punti,
        'partite': partite,
        'vittorie': vittorie,
        'tentativi': tentativiTotali,
        'indizi': indiziTotali,
        'perfetti': perfetti,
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
        'posseduti': posseduti.toList(),
        'ultime': ultime,
        'giornoVideo': giornoVideo,
        'videoOggi': videoOggi,
      };

  Future<void> salva() async {
    await _p.setString(_k, jsonEncode(toJson()));
    dopoSalvataggio?.call();
  }
}

/// Tutto quello che serve per giocare, caricato all'avvio.
class Gioco {
  final Sasd sasd;
  final Catalogo catalogo;
  final Progressi progressi;
  final CodaFeedback feedback;
  final Server server;
  final Directory cartella;
  final SharedPreferences prefs;
  final Regista regista = Regista();
  final Pubblicita pubblicita = Pubblicita();
  final Acquisti acquisti = Acquisti();
  final Account account;

  Gioco._(this.sasd, this.catalogo, this.progressi, this.feedback, this.server, this.cartella, this.prefs)
      : account = Account(prefs, server, progressi);

  static Future<Gioco> carica() async {
    final prefs = await SharedPreferences.getInstance();
    final base = await getApplicationSupportDirectory();
    final cartella = Directory('${base.path}/gioco');
    await cartella.create(recursive: true);
    Future<String> testo(String f) => rootBundle.loadString('assets/dati/$f', cache: false);
    final voc = await testo('vocabolario.txt');
    final vet = (await rootBundle.load('assets/dati/vettori.bin')).buffer.asUint8List();
    final rel = await testo('relazioni.json');
    final plu = await testo('plurali.json');
    final sin = await testo('sinonimi.json');
    final cat = await testo('enigmi.json');
    final sasd = await Isolate.run(() => Sasd.daDati(vocabolario: voc, vettori: vet, relazioni: rel, plurali: plu, sinonimi: sin));
    final catalogo = Catalogo.daJson(cat);
    final server = Server();
    final g = Gioco._(sasd, catalogo, Progressi(prefs), CodaFeedback(cartella, ArchivioTelefono(prefs), server), server, cartella, prefs);
    g._caricaAehtraLocali();
    return g;
  }

  File get _fileAehtra => File('${cartella.path}/enigmi_aehtra.json');

  void _caricaAehtraLocali() {
    try {
      // dalla 0.5 valgono solo gli enigmi approvati: quelli scaricati prima si buttano una volta
      if (prefs.getBool('affinity-enigmi-optin') != true) {
        if (_fileAehtra.existsSync()) _fileAehtra.deleteSync();
        prefs.setBool('affinity-enigmi-optin', true);
        return;
      }
      if (!_fileAehtra.existsSync()) return;
      final l = jsonDecode(_fileAehtra.readAsStringSync()) as List;
      catalogo.aggiungiAehtra([for (final e in l) Enigma.daJson(e as Map<String, dynamic>)]);
    } catch (_) {}
  }

  /// Scarica dal server gli enigmi di Aehtra approvati dall'admin (opt-in: solo quelli).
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
      await _fileAehtra.writeAsString(jsonEncode(catalogo.aehtra.map((e) => e.toJson()).toList()));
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

  /// Salva i progressi e manda al server il feedback della partita (per far crescere Aehtra).
  Future<Ricompensa> fine(Partita p) async {
    final r = await progressi.registra(p);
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
    });
    feedback.invia();
    return r;
  }
}
