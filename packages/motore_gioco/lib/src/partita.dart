import 'enigma.dart';
import 'sasd.dart';

enum Modo { classic, daily, aehtra, filo }

/// Esito di un tentativo.
enum TipoEsito { valido, risolto, ripetuto, sconosciuta, vuoto, finita }

class Tentativo {
  final String parola;
  final double percentuale;
  final int ordine;
  const Tentativo(this.parola, this.percentuale, this.ordine);
}

class Esito {
  final TipoEsito tipo;
  final Tentativo? tentativo;

  /// Di quanto è migliorato rispetto al tentativo migliore precedente (punti percentuali).
  final double salto;

  /// Quanti tentativi di fila sono stati sempre più vicini.
  final int combo;
  const Esito(this.tipo, {this.tentativo, this.salto = 0, this.combo = 0});
}

/// Una partita su un enigma.
///
/// Si parte con un indizio visibile; gli altri si sbloccano a richiesta.
/// Il punteggio premia pochi indizi, pochi tentativi, il percorso di avvicinamento
/// (idea 5) e le combo di tentativi sempre più vicini (idea 25).
class Partita {
  final Enigma enigma;
  final Sasd sasd;
  final Modo modo;
  final DateTime inizio = DateTime.now();
  final List<Tentativo> tentativi = [];
  int indiziVisibili = 1;

  /// Indizi usati davvero dal giocatore (a fine partita si mostrano tutti, ma non contano).
  int indiziUsati = 1;
  bool risolta = false;
  bool arresa = false;

  /// Indizi extra oltre al quinto (lunghezza, iniziale): si sbloccano con un video o con le monete.
  int extraSvelati = 0;
  int _combo = 0, comboMassima = 0;
  double _ultima = -1;

  Partita(this.enigma, this.sasd, {this.modo = Modo.classic});

  bool get finita => risolta || arresa;
  int get indiziTotali => enigma.indizi.length;
  bool get altriIndizi => indiziVisibili < indiziTotali;
  double get migliore => tentativi.isEmpty ? 0 : tentativi.map((t) => t.percentuale).reduce((a, b) => a > b ? a : b);

  /// I tentativi dal più vicino al più lontano.
  List<Tentativo> get classifica => [...tentativi]..sort((a, b) => b.percentuale.compareTo(a.percentuale));

  /// Gli indizi extra possibili per questo enigma.
  List<String> get indiziExtra {
    final p = enigma.parola;
    final parole = p.split(' ').length;
    return [
      parole > 1 ? 'Sono $parole parole, ${p.replaceAll(' ', '').length} lettere in tutto.' : 'La parola ha ${p.length} lettere.',
      'Inizia con «${p[0].toUpperCase()}».',
      'Finisce con «${p[p.length - 1].toUpperCase()}».',
    ];
  }

  bool get altriExtra => !altriIndizi && extraSvelati < indiziExtra.length && !finita;

  void mostraExtra() {
    if (altriExtra) extraSvelati++;
  }

  void mostraIndizio() {
    if (altriIndizi && !finita) indiziUsati = ++indiziVisibili;
  }

  void arrenditi() {
    if (!finita) arresa = true;
  }

  Esito prova(String testo) {
    if (finita) return const Esito(TipoEsito.finita);
    if (testo.trim().isEmpty) return const Esito(TipoEsito.vuoto);
    final a = sasd.valuta(enigma, testo);
    if (tentativi.any((t) => t.parola == a.parola)) {
      return Esito(TipoEsito.ripetuto, tentativo: tentativi.firstWhere((t) => t.parola == a.parola));
    }
    if (a.percentuale == null) return const Esito(TipoEsito.sconosciuta);
    final prima = migliore;
    final t = Tentativo(a.parola, a.percentuale!, tentativi.length + 1);
    tentativi.add(t);
    _combo = (_ultima >= 0 && t.percentuale > _ultima) ? _combo + 1 : 0;
    if (_combo > comboMassima) comboMassima = _combo;
    _ultima = t.percentuale;
    if (a.esatta) {
      risolta = true;
      indiziVisibili = indiziTotali;
      return Esito(TipoEsito.risolto, tentativo: t, salto: 100 - prima, combo: _combo);
    }
    return Esito(TipoEsito.valido, tentativo: t, salto: t.percentuale - prima, combo: _combo);
  }

  static const _base = {'easy': 50, 'normal': 100, 'hard': 200, 'expert': 350, 'legendary': 500, 'mythic': 750, 'impossible': 1000};

  /// Punti della partita (0 se non risolta).
  int get punti {
    if (!risolta) return 0;
    final base = _base[enigma.difficolta] ?? 100;
    final n = tentativi.length;
    final perIndizi = const [1.0, .8, .6, .4, .2][(indiziUsati - 1).clamp(0, 4)];
    final perTentativi = n == 1 ? 2.0 : n <= 3 ? 1.5 : n <= 5 ? 1.25 : n <= 10 ? 1.0 : n <= 20 ? .9 : .8;
    // percorso: quanto in media i tentativi si sono avvicinati prima della soluzione
    final altri = tentativi.where((t) => t.percentuale < 100).map((t) => t.percentuale).toList();
    final percorso = altri.isEmpty ? 1.0 : 1 + (altri.reduce((a, b) => a + b) / altri.length) / 400;
    final combo = 1 + comboMassima * .05;
    final extra = const [1.0, .8, .65, .5][extraSvelati.clamp(0, 3)];
    return (base * perIndizi * perTentativi * percorso * combo * extra).round();
  }

  /// Monete guadagnate (tabella coinMatrix del gioco web: tentativi × indizi usati).
  static const _monete = [
    [32, 16, 12, 8, 4],
    [20, 16, 12, 8, 4],
    [16, 12, 8, 4, 2],
    [12, 8, 6, 4, 2],
    [8, 6, 4, 2, 2],
    [4, 4, 2, 2, 2],
  ];
  int get monete {
    if (!risolta) return 0;
    final n = tentativi.length;
    final riga = n == 1 ? 0 : n == 2 ? 1 : n <= 5 ? 2 : n <= 10 ? 3 : n <= 20 ? 4 : 5;
    final m = _monete[riga][(indiziUsati - 1).clamp(0, 4)];
    return extraSvelati > 0 ? (m / 2).ceil() : m;
  }

  /// Da 1 a 3 stelle.
  int get stelle {
    if (!risolta) return 0;
    final n = tentativi.length;
    if (extraSvelati > 0) return 1;
    if (n <= 3 && indiziUsati <= 2) return 3;
    if (n <= 10 && indiziUsati <= 4) return 2;
    return 1;
  }

  Duration get durata => DateTime.now().difference(inizio);
}
