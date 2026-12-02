import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Una lettera della Posta: regali, premi, riepiloghi e avvisi arrivano qui invece che in finestre che si aprono da sole.
class Lettera {
  final String id, tipo, titolo, testo;
  final int monete;
  final DateTime quando;
  bool letta;
  Lettera({required this.id, required this.tipo, required this.titolo, required this.testo, this.monete = 0, DateTime? quando, this.letta = false})
      : quando = quando ?? DateTime.now();

  Map<String, dynamic> toJson() =>
      {'id': id, 'tipo': tipo, 'titolo': titolo, 'testo': testo, 'monete': monete, 'quando': quando.toIso8601String(), 'letta': letta};
  static Lettera daJson(Map<String, dynamic> j) => Lettera(
        id: j['id'].toString(),
        tipo: (j['tipo'] ?? 'avviso').toString(),
        titolo: (j['titolo'] ?? '').toString(),
        testo: (j['testo'] ?? '').toString(),
        monete: (j['monete'] as num? ?? 0).toInt(),
        quando: DateTime.tryParse('${j['quando']}') ?? DateTime.now(),
        letta: j['letta'] == true,
      );
}

/// La casella della Posta, salvata sul telefono (le ultime 80 lettere).
class Posta {
  static const _k = 'affinity-posta';
  static const _cancellate = 'affinity-posta-cancellate';

  static List<Lettera> tutte(SharedPreferences p) {
    try {
      final l = jsonDecode(p.getString(_k) ?? '[]') as List;
      return [for (final x in l) Lettera.daJson(Map<String, dynamic>.from(x as Map))];
    } catch (_) {
      return [];
    }
  }

  static Future<void> _salva(SharedPreferences p, List<Lettera> l) async {
    l.sort((a, b) => b.quando.compareTo(a.quando));
    await p.setString(_k, jsonEncode([for (final x in l.take(80)) x.toJson()]));
  }

  /// Aggiunge una lettera (se ha un id già visto non la ripete).
  static Future<void> aggiungi(SharedPreferences p, Lettera nuova) async {
    final l = tutte(p);
    if (l.any((x) => x.id == nuova.id) || (p.getStringList(_cancellate) ?? const []).contains(nuova.id)) return;
    l.add(nuova);
    await _salva(p, l);
  }

  /// La rimozione resta registrata per non far riapparire una lettera ritirata dal server.
  static Future<void> elimina(SharedPreferences p, String id) async {
    final l = tutte(p)..removeWhere((x) => x.id == id);
    await _salva(p, l);
    final ids = [...(p.getStringList(_cancellate) ?? const <String>[])];
    if (!ids.contains(id)) ids.add(id);
    await p.setStringList(_cancellate, ids.length > 200 ? ids.sublist(ids.length - 200) : ids);
  }

  static int nonLette(SharedPreferences p) => tutte(p).where((x) => !x.letta).length;

  static Future<void> segnaTutteLette(SharedPreferences p) async {
    final l = tutte(p);
    for (final x in l) {
      x.letta = true;
    }
    await _salva(p, l);
  }
}
