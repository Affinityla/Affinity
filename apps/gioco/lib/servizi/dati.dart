import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:aehtra_core/aehtra_core.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// I progressi del giocatore (solo sul telefono, per ora).
class Progressi {
  static const _k = 'affinity-progressi-v1';
  final SharedPreferences _p;
  Set<String> risolti = {};
  int punti = 0, partite = 0, serieDaily = 0, recordSerie = 0;
  String? ultimaDaily;

  Progressi(this._p) {
    try {
      final j = jsonDecode(_p.getString(_k) ?? '{}') as Map<String, dynamic>;
      risolti = {for (final x in j['risolti'] as List? ?? const []) x.toString()};
      punti = (j['punti'] ?? 0) as int;
      partite = (j['partite'] ?? 0) as int;
      serieDaily = (j['serie'] ?? 0) as int;
      recordSerie = (j['record'] ?? 0) as int;
      ultimaDaily = j['ultimaDaily'] as String?;
    } catch (_) {}
  }

  /// Livello: cresce sempre più lentamente con i punti.
  int get livello => 1 + (punti / 400).floor().clamp(0, 98);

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

  static String giorno(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  bool dailyFatta(DateTime oggi) => ultimaDaily == giorno(oggi);

  Future<void> registra(Partita p) async {
    partite++;
    if (p.risolta) {
      risolti.add(p.enigma.id);
      punti += p.punti;
    }
    if (p.modo == Modo.daily) {
      final oggi = DateTime.now();
      final ieri = giorno(oggi.subtract(const Duration(days: 1)));
      // giorno di grazia: niente serie punitive, si perde solo se salti 2 giorni
      serieDaily = (ultimaDaily == ieri || ultimaDaily == giorno(oggi)) ? serieDaily + 1 : 1;
      if (serieDaily > recordSerie) recordSerie = serieDaily;
      ultimaDaily = giorno(oggi);
    }
    await _p.setString(_k, jsonEncode({
      'risolti': risolti.toList(),
      'punti': punti,
      'partite': partite,
      'serie': serieDaily,
      'record': recordSerie,
      'ultimaDaily': ultimaDaily,
    }));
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

  Gioco._(this.sasd, this.catalogo, this.progressi, this.feedback, this.server, this.cartella, this.prefs);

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
      if (!_fileAehtra.existsSync()) return;
      final l = jsonDecode(_fileAehtra.readAsStringSync()) as List;
      catalogo.aggiungiAehtra([for (final e in l) Enigma.daJson(e as Map<String, dynamic>)]);
    } catch (_) {}
  }

  /// Scarica dal server gli enigmi nuovi creati da Aehtra. Restituisce quanti ne sono arrivati.
  Future<int> scaricaEnigmiAehtra() async {
    try {
      var da = prefs.getInt('affinity-enigmi-da') ?? 0;
      final nuovi = <Enigma>[];
      for (var giri = 0; giri < 10; giri++) {
        final r = await server.get('/api/enigmi?da=$da');
        if (r.statusCode != 200) break;
        final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final l = j['enigmi'] as List? ?? const [];
        if (l.isEmpty) break;
        for (final e in l) {
          try {
            nuovi.add(Enigma.daJson({...e as Map<String, dynamic>, 'autore': 'aehtra'}));
          } catch (_) {}
        }
        da = (j['n'] as num).toInt();
      }
      final n = catalogo.aggiungiAehtra(nuovi);
      await prefs.setInt('affinity-enigmi-da', da);
      if (n > 0) await _fileAehtra.writeAsString(jsonEncode(catalogo.aehtra.map((e) => e.toJson()).toList()));
      return n;
    } catch (_) {
      return 0;
    }
  }

  /// Salva i progressi e manda al server il feedback della partita (per far crescere Aehtra).
  Future<void> fine(Partita p) async {
    await progressi.registra(p);
    await feedback.aggiungi({
      'tipo': 'partita',
      'modo': p.modo.name,
      'enigma': p.enigma.id,
      'parola': p.enigma.parola,
      'autore': p.enigma.autore,
      'risolta': p.risolta,
      'indizi': p.indiziVisibili,
      'secondi': p.durata.inSeconds,
      'tentativi': [for (final t in p.tentativi) [t.parola, t.percentuale]],
    });
    feedback.invia();
  }
}
