import 'dart:convert';
import 'dati.dart';

/// Solo riferimenti di navigazione. Il catalogo autenticato determina il possesso.
class SegnalibroStorie {
  static String chiave(Gioco g, String voce) =>
      'storie:${g.account.registrato ? g.account.codice : 'ospite'}:$voce';
  static Map<String, dynamic> leggi(Gioco g, String voce) {
    try {
      return Map<String, dynamic>.from(
          jsonDecode(g.prefs.getString(chiave(g, voce)) ?? '{}'));
    } catch (_) {
      return {};
    }
  }

  static Future<void> scrivi(Gioco g, String voce, Map dati) async {
    await g.prefs.setString(chiave(g, voce), jsonEncode(dati));
  }

  static void tocca(Gioco g, String id) =>
      g.prefs.setString(chiave(g, 'ultima'), id);
  static String? ultima(Gioco g) => g.prefs.getString(chiave(g, 'ultima'));
}

class PercorsoStoria {
  final List<Map> tappe;
  final Set<String> esplorate;
  final int prossima;
  final String capitolo;
  final int numeroCapitolo;
  PercorsoStoria._(this.tappe, this.esplorate, this.prossima, this.capitolo,
      this.numeroCapitolo);
  bool get completo => tappe.isNotEmpty && prossima < 0;
  String get titoloTappa =>
      prossima < 0 ? '' : tappe[prossima]['titolo'].toString();
  factory PercorsoStoria.di(Gioco g, Map p) {
    final a = p['avventura'] as Map? ?? {};
    final tappe = (a['tappe'] as List? ?? []).whereType<Map>().toList();
    final ids = tappe.map((t) => t['enigma']).toSet();
    final lette = <String>{};
    void aggiungi(Map? dati) => lette.addAll((dati?['esplorate'] as List? ?? [])
        .whereType<String>()
        .where(ids.contains));
    aggiungi(p['progresso'] as Map?);
    try {
      aggiungi(jsonDecode(
          g.prefs.getString('avventura:${g.account.codice}:${p['id']}') ??
              '{}') as Map);
    } catch (_) {}
    final prossima = tappe.indexWhere((t) => !lette.contains(t['enigma']));
    final capitoli = (a['capitoli'] as List? ?? []).whereType<Map>().toList();
    final c = prossima < 0
        ? -1
        : capitoli.indexWhere((c) =>
            (c['tappe'] as List? ?? []).contains(tappe[prossima]['enigma']));
    return PercorsoStoria._(tappe, lette, prossima,
        c < 0 ? '' : capitoli[c]['titolo'].toString(), c + 1);
  }
}
