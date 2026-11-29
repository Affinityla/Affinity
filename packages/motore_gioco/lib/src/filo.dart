import 'dart:math' as math;
import 'enigma.dart';

/// Filo tematico: 5 enigmi legati da un tema nascosto. Dopo il 2° enigma il giocatore
/// può provare a indovinare il tema (una sola volta, tra 4 scelte): più presto indovina,
/// più monete prende. Alla fine il tema si svela.
class Filo {
  static const lunghezza = 5;

  /// Monete per il tema indovinato, in base a quanti enigmi erano già fatti.
  static const bonusIpotesi = {2: 40, 3: 25, 4: 15};
  static const bonusCompleto = 20;

  final String tema;
  final List<Enigma> enigmi;
  final List<String> scelte;
  final List<bool> esiti = [];
  String? ipotesi;
  int? ipotesiDopo;

  Filo(this.tema, this.enigmi, this.scelte);

  int get fatti => esiti.length;
  bool get finito => fatti >= enigmi.length;
  Enigma? get prossimo => finito ? null : enigmi[fatti];
  bool get puoIndovinare => ipotesi == null && fatti >= 2 && fatti < enigmi.length;
  bool get indovinato => ipotesi == tema;
  int get trovate => esiti.where((x) => x).length;

  void registra(bool risolta) {
    if (!finito) esiti.add(risolta);
  }

  /// Prova a indovinare il tema. Restituisce true se è giusto.
  bool indovina(String t) {
    if (!puoIndovinare) return false;
    ipotesi = t;
    ipotesiDopo = fatti;
    return indovinato;
  }

  /// Monete del filo (oltre a quelle delle singole partite).
  int get bonus => (indovinato ? (bonusIpotesi[ipotesiDopo] ?? 0) : 0) + (finito && trovate == enigmi.length ? bonusCompleto : 0);

  /// Crea un filo con un tema che ha almeno 5 enigmi, preferendo quelli non ancora risolti.
  static Filo? crea(List<Enigma> catalogo, String? Function(Enigma) temaDi, Set<String> risolti, {math.Random? rnd}) {
    final r = rnd ?? math.Random();
    final perTema = <String, List<Enigma>>{};
    for (final e in catalogo) {
      final t = temaDi(e);
      if (t == null || t.isEmpty) continue;
      (perTema[t] ??= []).add(e);
    }
    final temi = perTema.keys.where((t) => perTema[t]!.length >= lunghezza).toList();
    if (temi.length < 4) return null;
    // preferisce i temi con più enigmi ancora da risolvere
    temi.sort((a, b) => perTema[b]!.where((e) => !risolti.contains(e.id)).length.compareTo(perTema[a]!.where((e) => !risolti.contains(e.id)).length));
    final candidati = temi.take(math.max(4, temi.length ~/ 2)).toList();
    final tema = candidati[r.nextInt(candidati.length)];
    final lista = [...perTema[tema]!]..shuffle(r);
    lista.sort((a, b) => (risolti.contains(a.id) ? 1 : 0).compareTo(risolti.contains(b.id) ? 1 : 0));
    final scelte = ([...temi]..remove(tema)..shuffle(r)).take(3).toList()
      ..add(tema)
      ..shuffle(r);
    return Filo(tema, lista.take(lunghezza).toList(), scelte);
  }
}
