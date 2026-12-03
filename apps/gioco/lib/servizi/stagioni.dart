import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../widget/avatar.dart';
import 'dati.dart';

/// Idea 16, 31, 32, 61: stagioni di 4 settimane con una storia di SUREKSI (un capitolo a settimana),
/// pass di stagione a 20 livelli con premi estetici e aiuti, medaglia a fine stagione e archivio.
class Capitolo {
  final String titolo, testo;
  const Capitolo(this.titolo, this.testo);
}

class Storia {
  final String titolo, colore;
  final List<Capitolo> capitoli;
  const Storia(this.titolo, this.colore, this.capitoli);
}

class Stagioni {
  static DateTime inizio = DateTime(2026, 11, 30);
  static int durata = 28;
  static List<Storia> storie = [];

  static const livelliPass = 20, puntiPerLivello = 100;

  static Future<void> carica() async {
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/dati/stagioni.json')) as Map<String, dynamic>;
      inizio = DateTime.tryParse(j['inizio'] as String? ?? '') ?? inizio;
      durata = (j['giorni'] as num? ?? 28).toInt();
      storie = [
        for (final s in j['stagioni'] as List)
          Storia(s['titolo'] as String, s['colore'] as String? ?? '#E9C88D',
              [for (final c in s['capitoli'] as List) Capitolo(c['titolo'] as String, c['testo'] as String)])
      ];
    } catch (_) {}
  }

  static int _giorni(DateTime d) => DateTime(d.year, d.month, d.day).difference(inizio).inDays;

  /// Numero della stagione in corso (dalla 1).
  static int numero([DateTime? d]) => (_giorni(d ?? DateTime.now()) ~/ durata).clamp(0, 9999) + 1;

  /// Settimana della stagione in corso (1-4): i capitoli fino a questa sono svelati.
  static int settimana([DateTime? d]) => ((_giorni(d ?? DateTime.now()) % durata) ~/ 7 + 1).clamp(1, 4);

  static int giorniRimasti([DateTime? d]) => durata - (_giorni(d ?? DateTime.now()) % durata);

  static int giorniAlCapitolo([DateTime? d]) => 7 - (_giorni(d ?? DateTime.now()) % 7);

  /// La storia della stagione n (le stagioni oltre quelle scritte ripartono dalla prima).
  static Storia? storia(int n) => storie.isEmpty ? null : storie[(n - 1) % storie.length];

  /// Se è cominciata una stagione nuova, quella vecchia va nell'archivio con la sua medaglia.
  static void assicura(Progressi pr) {
    final n = numero();
    if (pr.stagioneN == n) return;
    if (pr.stagioneN > 0 && pr.stagionePS > 0) {
      final liv = livello(pr.stagionePS);
      pr.archivioStagioni = [
        {'n': pr.stagioneN, 'livello': liv, 'punti': pr.stagionePS, 'medaglia': medaglia(liv)},
        ...pr.archivioStagioni.where((x) => x['n'] != pr.stagioneN),
      ];
    }
    pr.stagioneN = n;
    pr.stagionePS = 0;
    pr.stagioneRitirati = {};
  }

  static int livello(int ps) => (ps ~/ puntiPerLivello).clamp(0, livelliPass);

  /// Idea 31: bronzo dal livello 5, argento dal 12, oro al 20.
  static String? medaglia(int livello) => livello >= 20 ? 'oro' : livello >= 12 ? 'argento' : livello >= 5 ? 'bronzo' : null;

  /// Punti stagione di una partita.
  static int punti(Partita p) => !p.risolta ? 2 : 10 + (5 - p.indiziUsati).clamp(0, 4) * 3 + (p.modo == Modo.daily ? 10 : 0);

  static void partita(Progressi pr, Partita p) {
    assicura(pr);
    pr.stagionePS += punti(p);
  }

  /// Il premio di un livello del pass: (monete, gettoni, scudi, cornice rara?).
  static (int, int, int, bool) premio(int liv) => switch (liv) {
        5 => (0, 3, 0, false),
        10 => (0, 0, 0, true),
        15 => (0, 0, 1, false),
        20 => (300, 0, 0, false),
        _ => (20 + liv * 2, 0, 0, false),
      };

  static String descrizionePremio(int liv) {
    final (m, g, s, c) = premio(liv);
    if (c) return 'Cornice rara';
    if (g > 0) return '$g gettoni';
    if (s > 0) return '$s scudo';
    return '$m monete';
  }

  /// Ritira il premio di un livello raggiunto. Restituisce la descrizione, o null.
  static Future<String?> ritira(Progressi pr, int liv) async {
    assicura(pr);
    if (liv > livello(pr.stagionePS) || pr.stagioneRitirati.contains(liv)) return null;
    final (m, g, s, c) = premio(liv);
    var testo = descrizionePremio(liv);
    var moneteStagione = m;
    pr.gettoni += g;
    pr.scudi = (pr.scudi + s).clamp(0, Progressi.maxScudi);
    if (c) {
      final rare = [for (final x in Cornice.tutte) if (x.prezzo > 0 && !pr.posseduti.contains(x.id)) x]..shuffle();
      if (rare.isNotEmpty) {
        pr.posseduti.add(rare.first.id);
        testo = 'Cornice «${rare.first.nome}»';
      } else {
        moneteStagione += 200;
        testo = '200 monete';
      }
    }
    pr.stagioneRitirati = {...pr.stagioneRitirati, liv};
    await pr.salva();
    await pr.guadagna('stagione', moneteStagione, rif: '${pr.stagioneN}-$liv');
    return testo;
  }
}
