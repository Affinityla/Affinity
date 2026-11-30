import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'enigma.dart';
import 'testo.dart';

/// Risultato del calcolo dell'affinità per un tentativo.
class Affinita {
  /// Percentuale da 0 a 100 con due decimali. Null se la parola non è conosciuta.
  final double? percentuale;

  /// La parola dopo la correzione silenziosa dei refusi.
  final String parola;

  /// Vero se è la risposta (anche come plurale, forma flessa o sinonimo rigoroso).
  final bool esatta;

  const Affinita(this.percentuale, this.parola, {this.esatta = false});
}

/// SASD (Sistema di Affinità Semantica Dinamica), versione leggera per il telefono.
///
/// Segue la stessa formula del gioco web:
///  - 100% per la parola esatta, i suoi plurali/forme flesse e i sinonimi rigorosi;
///  - affinità semantica/neurale: vicinanza dei vettori a 300 dimensioni;
///  - affinità relazionale/concettuale: legami del lessico per ogni enigma;
///  - scala calibrata come nel web (ancore + partenza da 0), massimo 99,99%.
class Sasd {
  static const dim = 300;
  static const _ancore = [
    [0.0, 0.0], [20.0, 12.0], [40.0, 32.0], [60.0, 60.0], [80.0, 86.0], [90.0, 96.0], [100.0, 99.9]
  ];
  static const _pavimento = 6.0;

  final Map<String, int> _indice;
  final Int8List _vettori;
  final Float32List _norme;
  final Map<String, Map<String, int>> _relazioni;
  final Map<String, Set<String>> _plurali;
  final Map<String, List<String>> _sinonimi;

  Sasd._(this._indice, this._vettori, this._norme, this._relazioni, this._plurali, this._sinonimi);

  int get parole => _indice.length;
  bool conosce(String parola) => _indice.containsKey(normalizza(parola));

  /// Costruisce il SASD dai file preparati (vocabolario, vettori, relazioni, plurali, sinonimi).
  factory Sasd.daDati({
    required String vocabolario,
    required Uint8List vettori,
    String relazioni = '{}',
    String plurali = '[]',
    String sinonimi = '{}',
  }) {
    final parole = vocabolario.split('\n');
    final indice = <String, int>{for (var i = 0; i < parole.length; i++) parole[i]: i};
    final v = Int8List.view(vettori.buffer, vettori.offsetInBytes, parole.length * dim);
    final norme = Float32List(parole.length);
    for (var i = 0; i < parole.length; i++) {
      var s = 0;
      final o = i * dim;
      for (var k = 0; k < dim; k++) {
        s += v[o + k] * v[o + k];
      }
      norme[i] = math.sqrt(s.toDouble());
    }
    final rel = <String, Map<String, int>>{
      for (final e in (jsonDecode(relazioni) as Map<String, dynamic>).entries)
        e.key: {for (final r in (e.value as Map<String, dynamic>).entries) r.key: (r.value as num).toInt()}
    };
    final pl = <String, Set<String>>{};
    for (final c in jsonDecode(plurali) as List) {
      final a = c[0] as String, b = c[1] as String;
      pl.putIfAbsent(a, () => {}).add(b);
      pl.putIfAbsent(b, () => {}).add(a);
    }
    final sin = <String, List<String>>{
      for (final e in (jsonDecode(sinonimi) as Map<String, dynamic>).entries)
        e.key: [for (final x in e.value as List) x.toString()]
    };
    return Sasd._(indice, v, norme, rel, pl, sin);
  }

  /// Vicinanza tra due parole (0..1), null se una delle due non è conosciuta.
  double? vicinanza(String a, String b) {
    final i = _indice[a], j = _indice[b];
    if (i == null || j == null) return null;
    final ni = _norme[i], nj = _norme[j];
    if (ni == 0 || nj == 0) return 0;
    var s = 0;
    final oi = i * dim, oj = j * dim;
    for (var k = 0; k < dim; k++) {
      s += _vettori[oi + k] * _vettori[oj + k];
    }
    return (s / (ni * nj)).clamp(0.0, 1.0);
  }

  static const _funzionali = {
    'della', 'delle', 'dello', 'degli', 'dalla', 'dalle', 'dallo', 'dagli', 'nella', 'nelle', 'nello', 'negli', 'sulla', 'sulle', 'sullo', 'sugli', 'alla', 'alle', 'allo', 'agli', 'anche', 'sono', 'come', 'questo', 'questa', 'questi', 'queste', 'quello', 'quella', 'quelli', 'quelle', 'essere', 'avere', 'fare', 'stato', 'stata', 'molto', 'molti', 'molte', 'tutto', 'tutti', 'tutte', 'quando', 'dove', 'perché', 'mentre', 'però', 'quindi', 'ogni', 'altro', 'altri', 'altra', 'altre', 'loro', 'suoi', 'sue', 'propri', 'proprio', 'propria', 'stesso', 'stessa', 'invece', 'ancora', 'sempre', 'dopo', 'prima', 'senza', 'verso', 'dentro', 'fuori', 'sotto', 'sopra', 'tipo', 'tipi', 'cosa', 'cose', 'modo', 'parte', 'esempio', 'genere', 'oggetto', 'oggetti', 'qualcosa', 'nessuno', 'ciascuno', 'alcuni', 'alcune', 'possono', 'viene', 'vengono', 'erano', 'aveva', 'hanno',
  };

  /// Una parola «ponte» tra il tentativo e la soluzione: tra le parole comuni del vocabolario,
  /// quella più vicina a entrambe (calcolata con i vettori del gioco, niente da inventare).
  /// Esclude le parole con la stessa radice di [a], di [b] o di quelle in [escludi]. Null se nessuna è abbastanza vicina.
  String? ponte(String a, String b, {Set<String> escludi = const {}, int comuni = 20000, double minimo = .38}) {
    final i = _indice[normalizza(a)], j = _indice[normalizza(b)];
    if (i == null || j == null) return null;
    final ni = _norme[i], nj = _norme[j];
    if (ni == 0 || nj == 0) return null;
    String radice(String x) => x.length <= 4 ? x : x.substring(0, x.length - 2 < 4 ? 4 : x.length - 2);
    final vietate = {radice(normalizza(a)), radice(normalizza(b)), for (final e in escludi) radice(normalizza(e))};
    final parole = _indice.keys.toList(growable: false);
    final oi = i * dim, oj = j * dim;
    String? migliore;
    var punteggio = minimo;
    final n = math.min(comuni, parole.length);
    final soloLettere = RegExp(r'^[a-zàèéìòù]{4,14}$');
    for (var w = 60; w < n; w++) {
      if (w == i || w == j) continue;
      final nw = _norme[w];
      if (nw == 0) continue;
      final ow = w * dim;
      var sa = 0, sb = 0;
      for (var k = 0; k < dim; k++) {
        final x = _vettori[ow + k];
        sa += x * _vettori[oi + k];
        sb += x * _vettori[oj + k];
      }
      final m = math.min(sa / (nw * ni), sb / (nw * nj));
      if (m <= punteggio) continue;
      final p = parole[w];
      if (!soloLettere.hasMatch(p) || _funzionali.contains(p) || vietate.any((r) => p.startsWith(r) || r.startsWith(radice(p)))) continue;
      punteggio = m;
      migliore = p;
    }
    return migliore;
  }

  /// Modalità «al contrario»: dagli indizi (parole) del giocatore, le parole che il SASD pensa siano la risposta,
  /// dalla più probabile. Si cercano tra le parole comuni, escludendo gli indizi stessi e quelle in [escludi].
  List<String> indovina(List<String> indizi, {Set<String> escludi = const {}, int comuni = 20000, int quanti = 3}) {
    final idx = [for (final w in indizi) _indice[normalizza(w)]].whereType<int>().where((i) => _norme[i] > 0).toList();
    if (idx.isEmpty) return const [];
    String radice(String x) => x.length <= 4 ? x : x.substring(0, x.length - 2 < 4 ? 4 : x.length - 2);
    final vietate = {for (final w in [...indizi, ...escludi]) radice(normalizza(w))};
    final parole = _indice.keys.toList(growable: false);
    final n = math.min(comuni, parole.length);
    final soloLettere = RegExp(r'^[a-zàèéìòù]{3,14}$');
    final migliori = <(double, String)>[];
    for (var w = 60; w < n; w++) {
      final nw = _norme[w];
      if (nw == 0 || idx.contains(w)) continue;
      final ow = w * dim;
      var somma = 0.0, minimo = 1.0;
      for (final i in idx) {
        final oi = i * dim;
        var x = 0;
        for (var k = 0; k < dim; k++) {
          x += _vettori[ow + k] * _vettori[oi + k];
        }
        final c = x / (nw * _norme[i]);
        somma += c;
        if (c < minimo) minimo = c;
      }
      // media più un premio a chi è vicino a TUTTI gli indizi, non solo a uno
      final punteggio = somma / idx.length * .7 + minimo * .3;
      if (migliori.length == quanti && punteggio <= migliori.last.$1) continue;
      final p = parole[w];
      if (!soloLettere.hasMatch(p) || _funzionali.contains(p) || vietate.any((r) => p.startsWith(r) || r.startsWith(radice(p)))) continue;
      migliori.add((punteggio, p));
      migliori.sort((a, b) => b.$1.compareTo(a.$1));
      if (migliori.length > quanti) migliori.removeLast();
    }
    return [for (final m in migliori) m.$2];
  }

  /// Tutte le forme che valgono come risposta esatta.
  Set<String> formeEsatte(Enigma e) {
    final f = <String>{};
    for (final x in {e.parola, ...e.forme}) {
      f.addAll(formeRegolari(x));
      f.addAll(_plurali[x] ?? const {});
      for (final s in _sinonimi[x] ?? const <String>[]) {
        f.add(s);
        f.addAll(_plurali[s] ?? const {});
      }
    }
    return {for (final x in f) senzaAccenti(x)};
  }

  /// Corregge in silenzio i refusi vicini alla risposta (mai una parola valida diversa).
  String _correggi(String t, Iterable<String> esatte) {
    if (_indice.containsKey(t)) return t;
    for (final f in esatte) {
      final lim = f.length >= 8 ? 2 : (f.length >= 5 ? 1 : 0);
      if (lim > 0 && distanza(senzaAccenti(t), f, limite: lim) <= lim) return f;
    }
    // accento dimenticato o sbagliato: «perche» → «perché»
    final s = senzaAccenti(t);
    for (final v in [s, '${s.substring(0, math.max(0, s.length - 1))}${_accento(s)}']) {
      if (_indice.containsKey(v)) return v;
    }
    return t;
  }

  static String _accento(String s) {
    if (s.isEmpty) return s;
    const da = 'aeiou', a = 'àèìòù';
    final i = da.indexOf(s[s.length - 1]);
    return i >= 0 ? a[i] : s[s.length - 1];
  }

  /// Calcola l'affinità di un tentativo con l'enigma.
  Affinita valuta(Enigma e, String tentativo) {
    final esatte = formeEsatte(e);
    var t = normalizza(tentativo);
    if (t.isEmpty) return Affinita(null, t);
    t = _correggi(t, esatte);
    if (esatte.contains(senzaAccenti(t))) return Affinita(100, t, esatta: true);

    double? sim;
    for (final f in {e.parola, ...e.forme}) {
      final v = vicinanza(f, t);
      if (v != null) sim = math.max(sim ?? 0, v);
    }
    final g = (_relazioni[e.id]?[t] ?? 0) / 100;
    if (sim == null && g == 0) return Affinita(null, t);

    var ext = sim == null ? g * .85 : math.max(.82 * sim + .18 * g, .85 * g);
    if (g >= 1) ext = math.max(ext, .91);
    return Affinita(scala(ext * 100), t);
  }

  /// Scala del gioco web: ancore di calibrazione, poi partenza da 0 (le parole senza legame vanno vicino a 0).
  static double scala(double grezzo) {
    var v = 99.9;
    for (var i = 1; i < _ancore.length; i++) {
      final a = _ancore[i - 1], c = _ancore[i];
      if (grezzo <= c[0]) {
        v = a[1] + (grezzo - a[0]) * (c[1] - a[1]) / (c[0] - a[0]);
        break;
      }
    }
    v = math.max(0, (v - _pavimento) * 100 / (100 - _pavimento));
    return (math.min(99.99, v) * 100).round() / 100;
  }
}
