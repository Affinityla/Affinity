/// Pulizia del testo scritto dal giocatore.
String normalizza(String s) => s
    .toLowerCase()
    .replaceAll('’', "'")
    .replaceAll('`', "'")
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r"[^a-zàèéìòùáíóúç' ]"), '')
    .trim();

const _accentate = 'àèéìòùáíóú';
const _semplici = 'aeeiouaiou';

/// Toglie gli accenti (solo per confrontare: «perche» = «perché»).
String senzaAccenti(String s) {
  final b = StringBuffer();
  for (final c in s.split('')) {
    final i = _accentate.indexOf(c);
    b.write(i >= 0 ? _semplici[i] : c);
  }
  return b.toString();
}

/// Distanza tra due parole (quante lettere vanno cambiate, aggiunte o tolte).
int distanza(String a, String b, {int limite = 3}) {
  if ((a.length - b.length).abs() > limite) return limite + 1;
  var prec = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    var minimo = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final costo = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prec[j] + 1, cur[j - 1] + 1, prec[j - 1] + costo].reduce((x, y) => x < y ? x : y);
      if (cur[j] < minimo) minimo = cur[j];
    }
    if (minimo > limite) return limite + 1;
    prec = cur;
  }
  return prec[b.length];
}

/// Plurali regolari di una parola al singolare (solo in avanti, dal singolare:
/// così «case» non diventa mai il plurale di «caso»).
Set<String> formeRegolari(String p) {
  final f = <String>{p};
  void sost(String fine, List<String> nuove) {
    if (p.length > fine.length + 1 && p.endsWith(fine)) {
      final r = p.substring(0, p.length - fine.length);
      for (final n in nuove) {
        f.add(r + n);
      }
    }
  }

  sost('ca', ['che']);
  sost('ga', ['ghe']);
  sost('co', ['chi', 'ci']);
  sost('go', ['ghi', 'gi']);
  sost('cia', ['ce', 'cie']);
  sost('gia', ['ge', 'gie']);
  sost('io', ['i']);
  sost('o', ['i']);
  sost('a', ['e']);
  sost('e', ['i']);
  return f;
}

/// Tasti vicini sulla tastiera italiana (QWERTY): sbagliare di un tasto costa meno di un errore qualsiasi.
const _righeTastiera = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
final Map<String, Set<String>> _vicini = () {
  final m = <String, Set<String>>{};
  for (var r = 0; r < _righeTastiera.length; r++) {
    final riga = _righeTastiera[r];
    for (var i = 0; i < riga.length; i++) {
      final s = m.putIfAbsent(riga[i], () => <String>{});
      if (i > 0) s.add(riga[i - 1]);
      if (i < riga.length - 1) s.add(riga[i + 1]);
      // riga sopra e sotto (sfalsate di mezzo tasto)
      for (final dr in [-1, 1]) {
        final r2 = r + dr;
        if (r2 < 0 || r2 >= _righeTastiera.length) continue;
        final altra = _righeTastiera[r2];
        for (final j in dr < 0 ? [i, i + 1] : [i - 1, i]) {
          if (j >= 0 && j < altra.length) s.add(altra[j]);
        }
      }
    }
  }
  return m;
}();

bool tastiVicini(String a, String b) => _vicini[a]?.contains(b) ?? false;

/// Distanza fra due parole pesata sugli errori tipici del telefono (idea refusi 3, dicembre 2026):
///  - tasto vicino al posto di quello giusto: 0,5
///  - due lettere vicine invertite («pizaz» → «pizza»): 0,5
///  - doppia mancante o di troppo («piza», «pallla»): 0,5
///  - ogni altro errore (lettera sbagliata, in più o in meno): 1
/// Oltre [limite] si ferma subito e restituisce un valore più grande del limite.
double distanzaTastiera(String a, String b, {double limite = 2}) {
  if ((a.length - b.length).abs() > limite * 2) return limite + 1;
  final n = a.length, m = b.length;
  var p2 = List<double>.filled(m + 1, 0); // riga i-2
  var p1 = List<double>.generate(m + 1, (j) => j.toDouble()); // riga i-1
  // inserire o togliere una lettera uguale a quella accanto è una doppia
  double costoIns(String s, int k) => (k > 0 && s[k] == s[k - 1]) || (k + 1 < s.length && s[k] == s[k + 1]) ? .5 : 1;
  for (var j = 1; j <= m; j++) {
    p1[j] = p1[j - 1] + costoIns(b, j - 1);
  }
  for (var i = 1; i <= n; i++) {
    final cur = List<double>.filled(m + 1, 0);
    cur[0] = p1[0] + costoIns(a, i - 1);
    var minimo = cur[0];
    for (var j = 1; j <= m; j++) {
      final x = a[i - 1], y = b[j - 1];
      final sost = x == y ? 0.0 : (tastiVicini(x, y) ? .5 : 1.0);
      var v = p1[j - 1] + sost;
      final canc = p1[j] + costoIns(a, i - 1);
      if (canc < v) v = canc;
      final ins = cur[j - 1] + costoIns(b, j - 1);
      if (ins < v) v = ins;
      if (i > 1 && j > 1 && x == b[j - 2] && a[i - 2] == y && x != y) {
        final tr = p2[j - 2] + .5;
        if (tr < v) v = tr;
      }
      cur[j] = v;
      if (v < minimo) minimo = v;
    }
    if (minimo > limite) return limite + 1;
    p2 = p1;
    p1 = cur;
  }
  return p1[m];
}
