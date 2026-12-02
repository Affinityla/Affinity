import 'dart:math' as math;
import 'package:motore_gioco/motore_gioco.dart';
import '../widget/avatar.dart';
import 'dati.dart';

/// Una missione del giorno (idea 91).
class Missione {
  final String id, testo;
  final int obiettivo, premio;
  const Missione(this.id, this.testo, this.obiettivo, this.premio);

  static const tutte = [
    Missione('trova3', 'Trova 3 parole', 3, 20),
    Missione('pochi', 'Trova una parola con al massimo 2 indizi', 1, 20),
    Missione('veloce', 'Trova una parola in massimo 5 tentativi', 1, 20),
    Missione('daily', 'Gioca il Daily', 1, 20),
    Missione('filo', 'Finisci un Filo tematico', 1, 20),
    Missione('combo', 'Fai 3 tentativi di fila sempre più vicini', 1, 20),
    Missione('mappa', 'Visita la Mappa universale', 1, 20),
    Missione('gioca5', 'Gioca 5 partite', 5, 20),
  ];

  static Missione per(String id) => tutte.firstWhere((m) => m.id == id, orElse: () => tutte.first);
}

/// Missioni del giorno, premio di accesso e ripasso degli errori.
class Obiettivi {
  /// Le 3 missioni di oggi (uguali per tutti nello stesso giorno), con il loro stato.
  static List<Map<String, dynamic>> oggi(Progressi pr) {
    final g = Progressi.giorno(DateTime.now());
    if (pr.missioni['giorno'] != g) {
      final n = DateTime.now().difference(DateTime(2026)).inDays;
      final scelte = [...Missione.tutte]..shuffle(math.Random(n));
      pr.missioni = {
        'giorno': g,
        'lista': [
          for (final m in scelte.take(3)) {'id': m.id, 'prog': 0, 'ritirata': false}
        ],
      };
    }
    return [for (final x in pr.missioni['lista'] as List) Map<String, dynamic>.from(x as Map)];
  }

  static void _avanza(Progressi pr, String id, [int quanto = 1]) {
    final lista = oggi(pr);
    for (final x in lista) {
      if (x['id'] == id) x['prog'] = math.min((x['prog'] as int) + quanto, Missione.per(id).obiettivo);
    }
    pr.missioni = {'giorno': pr.missioni['giorno'], 'lista': lista};
  }

  /// Da chiamare a fine partita (prima del salvataggio).
  static void partita(Progressi pr, Partita p) {
    _avanza(pr, 'gioca5');
    if (p.modo == Modo.daily) _avanza(pr, 'daily');
    if (p.comboMassima >= 2) _avanza(pr, 'combo');
    if (!p.risolta) return;
    _avanza(pr, 'trova3');
    if (p.indiziUsati <= 2) _avanza(pr, 'pochi');
    if (p.tentativi.length <= 5) _avanza(pr, 'veloce');
  }

  static Future<void> evento(Progressi pr, String id) async {
    _avanza(pr, id);
    await pr.salva();
  }

  /// Ritira il premio di una missione completata. Restituisce le monete date.
  static Future<int> ritira(Progressi pr, String id) async {
    final lista = oggi(pr);
    for (final x in lista) {
      final m = Missione.per(id);
      if (x['id'] == id && x['ritirata'] != true && (x['prog'] as int) >= m.obiettivo) {
        x['ritirata'] = true;
        pr.missioni = {'giorno': pr.missioni['giorno'], 'lista': lista};
        await pr.guadagna('missione', m.premio, rif: '${pr.missioni['giorno']}-$id');
        return m.premio;
      }
    }
    return 0;
  }

  // ---------------------------------------------------------------- premio di accesso (idea 92)
  static const premiAccesso = [10, 15, 20, 25, 30, 40, 50];

  /// Consulta il prossimo premio senza consumarlo durante la costruzione della Home.
  static int? accessoDiOggi(Progressi pr) {
    final oggi = DateTime.now();
    final g = Progressi.giorno(oggi);
    if (pr.accessoUltimo == g) return null;
    final ieri = Progressi.giorno(oggi.subtract(const Duration(days: 1)));
    return pr.accessoUltimo == ieri ? pr.accessoSerie % 7 + 1 : 1;
  }

  /// Dà il premio del giorno. Il 7° giorno c'è il forziere: una cornice rara che non hai (o 3 gettoni).
  static Future<(int, String?)> ritiraAccesso(Progressi pr, int giorno) async {
    if (accessoDiOggi(pr) != giorno) return (0, null);
    pr.accessoUltimo = Progressi.giorno(DateTime.now());
    pr.accessoSerie = giorno;
    final monete = premiAccesso[giorno - 1];
    String? oggetto;
    if (giorno == 7) {
      final rare = [for (final c in Cornice.tutte) if (c.prezzo > 0 && c.prezzo <= 500 && !pr.posseduti.contains(c.id)) c]..shuffle();
      if (rare.isNotEmpty) {
        pr.posseduti.add(rare.first.id);
        oggetto = 'Cornice «${rare.first.nome}»';
      } else {
        pr.gettoni += 3;
        oggetto = '3 gettoni indizio';
      }
    }
    await pr.guadagna('accesso', monete, rif: '$giorno');
    return (monete, oggetto);
  }

  // ---------------------------------------------------------------- ripasso degli errori (idea 93)
  /// Un enigma perso almeno 2 giorni fa, con gli indizi in un ordine diverso (si parte dal 2°).
  static Enigma? ripasso(Gioco g) {
    final limite = Progressi.giorno(DateTime.now().subtract(const Duration(days: 2)));
    for (final r in g.progressi.ripasso) {
      if ((r['giorno'] as String).compareTo(limite) > 0) continue;
      for (final e in g.catalogo.tutti) {
        if (e.id == r['id'] && e.indizi.length >= 3) {
          final i = [...e.indizi];
          final primo = i.removeAt(0);
          i.insert(1, primo);
          return Enigma(id: e.id, parola: e.parola, indizi: i, difficolta: e.difficolta, forme: e.forme, autore: e.autore, tema: e.tema);
        }
      }
    }
    return null;
  }
}
