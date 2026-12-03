import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'enigma.dart';
import 'testo.dart';
import 'percentuali.dart';

/// Risultato del calcolo dell'affinità per un tentativo.
class Affinita {
  /// Percentuale da 0 a 100 con due decimali. Null se la parola non è conosciuta.
  final double? percentuale;

  /// La parola dopo la correzione silenziosa dei refusi.
  final String parola;

  /// Vero se è la risposta (anche come plurale, forma flessa o sinonimo rigoroso).
  final bool esatta;
  final bool datiMancanti;
  final String? motivo, legame;

  /// Se la parola è stata corretta, quella scritta davvero (per mostrare «bicchere → bicchiere»).
  final String? correttaDa;

  const Affinita(this.percentuale, this.parola, {this.esatta = false, this.correttaDa, this.datiMancanti = false, this.motivo, this.legame});
}

/// SASD (Sistema di Affinità Semantica Dinamica), versione leggera per il telefono.
///
/// Per gli enigmi legge i punteggi prodotti sul server. I vettori locali
/// rimangono disponibili per parole ponte e ricerca dei minigiochi.
class Sasd {
  static const dim = 300;
  static const _ancore = [
    [0.0, 0.0], [20.0, 12.0], [40.0, 32.0], [60.0, 60.0], [80.0, 86.0], [90.0, 96.0], [100.0, 99.9]
  ];
  static const _pavimento = 6.0;

  final Map<String, int> _indice;
  final Int8List _vettori;
  final Float32List _norme;
  final Percentuali? percentuali;
  final Map<String, Set<String>> _plurali;
  final Map<String, List<String>> _sinonimi;

  Sasd._(this._indice, this._vettori, this._norme, this.percentuali, this._plurali, this._sinonimi);

  int get parole => _indice.length;
  int? _indicePercentuale(String parola) => _indice[parola] ?? percentuali?.extra[parola];
  bool conosce(String parola) => _indicePercentuale(normalizza(parola)) != null || _equivalenze.containsKey(senzaAccenti(normalizza(parola)));

  /// Parole che il gioco non aveva e che l'admin ha fatto valere come una parola conosciuta (da /api/parole-extra).
  final Map<String, String> _equivalenze = {};

  /// Imposta le equivalenze approvate: valgono solo per parole sconosciute verso parole conosciute.
  void impostaEquivalenze(Map<String, String> m) {
    _equivalenze.clear();
    m.forEach((da, a) {
      final k = senzaAccenti(normalizza(da)), v = normalizza(a);
      if (k.isNotEmpty && !_indice.containsKey(k) && _indice.containsKey(v)) _equivalenze[k] = v;
    });
  }

  /// Costruisce il SASD dai file preparati (vocabolario, vettori, relazioni, plurali, sinonimi).
  factory Sasd.daDati({
    required String vocabolario,
    required Uint8List vettori,
    Uint8List? archivioPercentuali,
    Uint8List? motiviAffinita,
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
    return Sasd._(indice, v, norme, archivioPercentuali == null ? null : Percentuali(archivioPercentuali, parole.length, motiviAffinita), pl, sin);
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
    final f = {e.parola, ...e.forme};
    // Il catalogo editoriale include le forme valide per lo specifico significato.
    // Es. Mosca è una città e «mosche» non è una sua forma plurale.
    if (percentuali?.idsEditoriali.contains(e.id) != true && !e.id.startsWith('aehtra-') && e.autore != 'aehtra') {
      f.addAll(_plurali[e.parola] ?? const {});
      f.addAll(_sinonimi[e.parola] ?? const []);
    }
    return {for (final x in f) normalizza(x)};
  }

  /// Parole del vocabolario divise per lunghezza (solo lettere), preparate alla prima correzione.
  /// Per ogni lunghezza: (parola, parola senza accenti).
  List<List<(String, String)>>? _perLunghezza;
  List<List<(String, String)>> get _gruppi {
    final g = _perLunghezza;
    if (g != null) return g;
    final out = List<List<(String, String)>>.generate(41, (_) => <(String, String)>[]);
    final soloLettere = RegExp(r'^[a-zàèéìíòóùú]+$');
    for (final p in _indice.keys) {
      if (p.length < 2 || p.length > 40 || !soloLettere.hasMatch(p)) continue;
      out[p.length].add((p, senzaAccenti(p)));
    }
    return _perLunghezza = out;
  }

  /// Correzione automatica SICURA di una parola che non esiste (idea refusi 2, dicembre 2026):
  /// corregge solo se c'è UNA SOLA parola vera più vicina di tutte le altre, entro la soglia
  /// (mezzo errore fino a 5 lettere: solo tasto vicino, lettere invertite o doppia; un errore da 6 lettere).
  /// Restituisce null se non è sicura: allora resta «Non conosco».
  String? correzioneSicura(String scritta) {
    final t = senzaAccenti(normalizza(scritta));
    if (t.length < 4 || t.length > 40 || _indice.containsKey(t)) return null;
    final lim = t.length <= 5 ? .5 : 1.0;
    String? migliore;
    var dMin = 99.0, pari = 0;
    for (var len = math.max(2, t.length - 2); len <= math.min(40, t.length + 2); len++) {
      for (final (p, ps) in _gruppi[len]) {
        final d = distanzaTastiera(t, ps, limite: lim);
        if (d > lim) continue;
        if (d < dMin) {
          dMin = d;
          migliore = p;
          pari = 1;
        } else if (d == dMin && ps != senzaAccenti(migliore!)) {
          pari++;
        }
      }
    }
    return pari == 1 ? migliore : null;
  }

  Affinita valuta(Enigma e, String tentativo) {
    final scritta = normalizza(tentativo);
    final originale = tentativo.trim().toLowerCase().replaceAll('’', "'").replaceAll('`', "'").replaceAll(RegExp(r'\s+'), ' ');
    if (scritta.isEmpty || scritta != originale) return Affinita(null, originale);
    final esatte = formeEsatte(e);
    if (esatte.contains(scritta)) return Affinita(100, scritta, esatta: true);
    var t = scritta;
    final equivalente = _equivalenze[senzaAccenti(t)];
    if (_indicePercentuale(t) == null) {
      t = equivalente ?? correzioneSicura(t) ?? t;
      if (esatte.contains(t)) return Affinita(null, scritta);
    }
    final indice = _indicePercentuale(t);
    if (indice == null) return Affinita(null, scritta);
    final pct = percentuali?.leggi(e.parola, indice);
    return Affinita(pct, equivalente == null ? t : scritta,
        motivo: percentuali?.motivo(e.parola, indice),
        legame: percentuali?.legame(e.id, e.parola, t),
        correttaDa: t != scritta && equivalente == null ? scritta : null, datiMancanti: pct == null);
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
