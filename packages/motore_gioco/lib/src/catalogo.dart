import 'dart:convert';
import 'dart:math' as math;
import 'enigma.dart';

/// Tutti gli enigmi disponibili: quelli del catalogo (sempre sul telefono)
/// più quelli nuovi creati da Surrexi e scaricati dal server.
class Catalogo {
  final List<Enigma> base;
  final List<String> ordineDaily;
  final List<Enigma> aehtra = [];
  final List<String> solo, classica, classificata, weekend;
  final List<Enigma> extra;
  final Set<String> aethraAssegnati;
  late final Set<String> _gratuiti = {...solo, ...classica};
  List<Enigma> get liberi => _gratuiti.isEmpty ? tutti :
      [...base.where((e) => _gratuiti.contains(e.id)), ...extra, ...aehtra];
  final math.Random _rnd;

  Catalogo(this.base, {this.ordineDaily = const [], this.solo = const [], this.classica = const [],
      this.classificata = const [], this.weekend = const [], this.extra = const [], this.aethraAssegnati = const {}, math.Random? rnd}) : _rnd = rnd ?? math.Random();

  factory Catalogo.daJson(String testo) {
    final j = jsonDecode(testo) as Map<String, dynamic>;
    final percorsi = j['percorsi'] as Map? ?? {};
    List<String> ids(String nome) => List<String>.from(percorsi[nome] as List? ?? const []);
    return Catalogo(
      [for (final e in j['enigmi'] as List) Enigma.daJson(e as Map<String, dynamic>)],
      aethraAssegnati: ids('aethraAssegnati').toSet(),
      solo: ids('solo'), classica: ids('classica'), classificata: ids('classificata'), weekend: ids('weekend'),
      extra: [for (final e in j['classicaExtra'] as List? ?? const []) Enigma.daJson(e as Map<String, dynamic>)],
      ordineDaily: [for (final x in j['daily'] as List? ?? const []) x.toString()],
    );
  }

  List<Enigma> get tutti => [...base, ...extra, ...aehtra];
  int get totale => base.length + extra.length + aehtra.length;

  /// Sostituisce gli enigmi di Surrexi con quelli approvati dall'admin (anche con indizi corretti).
  /// Restituisce quanti sono nuovi rispetto a prima.
  int sostituisciAehtra(Iterable<Enigma> approvati) {
    final prima = {for (final e in aehtra) e.id};
    final paroleBase = {for (final e in [...base, ...extra]) e.parola};
    aehtra
      ..clear()
      ..addAll(approvati.where((e) => e.indizi.length >= 3 && !aethraAssegnati.contains(e.id) && !paroleBase.contains(e.parola)));
    return aehtra.where((e) => !prima.contains(e.id)).length;
  }

  /// Toglie gli enigmi di Surrexi scartati dall'admin. Restituisce quanti ne ha tolti.
  int togliAehtra(Iterable<String> ids) {
    final via = ids.toSet();
    final prima = aehtra.length;
    aehtra.removeWhere((e) => via.contains(e.id));
    return prima - aehtra.length;
  }

  Enigma? perId(String id) {
    for (final e in tutti) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Aggiunge gli enigmi di Surrexi, scartando quelli con una parola già presente.
  int aggiungiAehtra(Iterable<Enigma> nuovi) {
    final parole = {for (final e in tutti) e.parola};
    var n = 0;
    for (final e in nuovi) {
      if (e.indizi.length < 3 || aethraAssegnati.contains(e.id) || parole.contains(e.parola)) continue;
      aehtra.add(e);
      parole.add(e.parola);
      n++;
    }
    return n;
  }

  /// L'enigma del giorno: uguale per tutti, cambia a mezzanotte.
  Enigma daily(DateTime giorno) {
    final lista = ordineDaily.isEmpty ? base.map((e) => e.id).toList() : ordineDaily;
    final n = DateTime.utc(giorno.year, giorno.month, giorno.day).difference(DateTime.utc(2026, 1, 1)).inDays;
    return perId(lista[n % lista.length]) ?? base.first;
  }

  /// Un enigma Classic non ancora risolto, scelto a caso tra quelli adatti al livello.
  Enigma classic(Set<String> risolti, {int livello = 1}) {
    const ordine = ['easy', 'normal', 'hard', 'expert', 'legendary', 'mythic', 'impossible'];
    final massimo = (1 + livello ~/ 3).clamp(1, ordine.length);
    final disponibili = classica.isEmpty ? base : classica.map(perId).whereType<Enigma>().toList();
    var scelta = disponibili.where((e) => !risolti.contains(e.id) && ordine.indexOf(e.difficolta) < massimo).toList();
    if (scelta.isEmpty) scelta = disponibili.where((e) => !risolti.contains(e.id)).toList();
    if (scelta.isEmpty) scelta = disponibili;
    return scelta[_rnd.nextInt(scelta.length)];
  }

  /// Il prossimo enigma di Surrexi non ancora risolto (il più recente prima).
  Enigma? nuovoAehtra(Set<String> risolti) {
    for (final e in aehtra.reversed) {
      if (!risolti.contains(e.id)) return e;
    }
    return null;
  }
}
