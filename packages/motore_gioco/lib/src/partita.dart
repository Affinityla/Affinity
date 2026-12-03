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

/// La svolta è il maggiore guadagno su un record già stabilito, prima della soluzione.
List<({String titolo, Tentativo tentativo, double salto})> tappeCostellazione(List<Tentativo> tentativi) {
  if (tentativi.isEmpty) return [];
  final primo = tentativi.first, ultimo = tentativi.last;
  if (tentativi.length == 1) {
    return [(titolo: primo.percentuale == 100 ? 'Al primo colpo' : 'Prima parola', tentativo: primo, salto: 0)];
  }
  var record = primo.percentuale, salto = 0.0;
  Tentativo? svolta;
  for (final t in tentativi.skip(1)) {
    if (t.percentuale == 100) break;
    final delta = t.percentuale - record;
    if (delta > salto) {
      salto = delta;
      svolta = t;
    }
    if (delta > 0) record = t.percentuale;
  }
  return [
    (titolo: 'Prima parola', tentativo: primo, salto: 0),
    if (svolta != null) (titolo: 'Svolta', tentativo: svolta, salto: salto),
    if (ultimo != svolta) (titolo: ultimo.percentuale == 100 ? 'Soluzione' : 'Ultima parola', tentativo: ultimo, salto: 0),
  ];
}

class Esito {
  final TipoEsito tipo;
  final Tentativo? tentativo;

  /// Di quanto è migliorato rispetto al tentativo migliore precedente (punti percentuali).
  final double salto;

  /// Quanti tentativi di fila sono stati sempre più vicini.
  final int combo;

  /// Parola scritta davvero, se il gioco l'ha corretta (da mostrare: «bicchere → bicchiere»).
  final String? correttaDa;
  const Esito(this.tipo, {this.tentativo, this.salto = 0, this.combo = 0, this.correttaDa});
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

  /// Difficoltà vera (dai dati delle partite o dall'analisi), se diversa da quella scritta nel catalogo.
  final String? difficolta;

  Partita(this.enigma, this.sasd, {this.modo = Modo.classic, this.difficolta});

  /// La difficoltà che conta per i punti.
  String get difficoltaPunti => difficolta ?? enigma.difficolta;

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

  Esito prova(String testo, {Affinita? valutazione}) {
    if (finita) return const Esito(TipoEsito.finita);
    if (testo.trim().isEmpty) return const Esito(TipoEsito.vuoto);
    final a = valutazione ?? sasd.valuta(enigma, testo);
    if (tentativi.any((t) => t.parola == a.parola)) {
      return Esito(TipoEsito.ripetuto, tentativo: tentativi.firstWhere((t) => t.parola == a.parola), correttaDa: a.correttaDa);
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
      return Esito(TipoEsito.risolto, tentativo: t, salto: 100 - prima, combo: _combo, correttaDa: a.correttaDa);
    }
    return Esito(TipoEsito.valido, tentativo: t, salto: t.percentuale - prima, combo: _combo, correttaDa: a.correttaDa);
  }

  static const _base = {'easy': 50, 'normal': 100, 'hard': 200, 'expert': 350, 'legendary': 500, 'mythic': 750, 'impossible': 1000};

  /// Il rendimento cala quando si usano più tentativi o indizi.
  /// Affinità e combo restano feedback di gioco.
  ({int base, double indizi, double tentativi, double extra}) _fattori(int n, int i, int e) => (
        base: _base[difficoltaPunti] ?? 100,
        indizi: const [1.0, .8, .6, .4, .2][(i - 1).clamp(0, 4)],
        tentativi: n == 1 ? 2 : n <= 3 ? 1.5 : n <= 5 ? 1.25 : n <= 10 ? 1.0 : n <= 20 ? .9 : .8,
        extra: const [1.0, .8, .65, .5][e.clamp(0, 3)],
      );

  ({int base, double indizi, double tentativi, double extra}) get fattoriPunti =>
      _fattori(tentativi.length, indiziUsati, extraSvelati);

  static const _monete = [
    [32, 28, 26, 24, 20],
    [30, 27, 25, 23, 20],
    [28, 26, 24, 22, 20],
    [26, 24, 23, 21, 20],
    [24, 23, 22, 21, 20],
    [22, 22, 21, 20, 20],
  ];

  ({int punti, int monete, int stelle}) _premio(int n, int i, int e) {
    final f = _fattori(n, i, e);
    final riga = n == 1 ? 0 : n == 2 ? 1 : n <= 5 ? 2 : n <= 10 ? 3 : n <= 20 ? 4 : 5;
    final monete = _monete[riga][(i - 1).clamp(0, 4)];
    return (
      punti: (f.base * f.indizi * f.tentativi * f.extra).round(),
      monete: e > 0 ? (monete / 2).ceil() : monete,
      stelle: e > 0 ? 1 : n <= 3 && i <= 2 ? 3 : n <= 10 && i <= 4 ? 2 : 1,
    );
  }

  /// Stima a indizi e tentativi noti, se la prossima parola è la soluzione.
  ({int punti, int monete, int stelle}) anteprimaPremio({int indiziInPiu = 0, int extraInPiu = 0}) =>
      _premio(tentativi.length + 1, indiziUsati + indiziInPiu, extraSvelati + extraInPiu);

  ({int punti, int monete, int stelle}) get _premioFinale =>
      risolta ? _premio(tentativi.length, indiziUsati, extraSvelati) : (punti: 0, monete: 0, stelle: 0);

  /// Esperienza per il primo completamento, con le soglie del registro economico.
  int get esperienza {
    if (!risolta || tentativi.isEmpty) return 0;
    final costoTentativi = (3 * (tentativi.length - 1)).clamp(0, 30);
    return (100 - 15 * (indiziUsati - 1) - costoTentativi).clamp(30, 100);
  }

  int get punti => _premioFinale.punti;
  int get monete => _premioFinale.monete;
  int get stelle => _premioFinale.stelle;

  Duration get durata => DateTime.now().difference(inizio);
}
