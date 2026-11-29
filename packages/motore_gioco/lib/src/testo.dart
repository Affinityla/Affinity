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
