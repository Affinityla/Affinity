import 'dart:convert';
import 'package:http/http.dart' as http;

/// Parla con il server di AFFINITY (Maestro e lezioni).
class Server {
  static const base = 'https://affinity.sascau1607.workers.dev';

  /// Chiede una risposta al Maestro. Lancia un'eccezione con il motivo se non risponde.
  static Future<String> chiediMaestro(String q) async {
    final r = await http
        .post(Uri.parse('$base/api/maestro'),
            headers: {'content-type': 'application/json'}, body: jsonEncode({'q': q}))
        .timeout(const Duration(seconds: 60));
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (j['a'] is String && (j['a'] as String).isNotEmpty) return j['a'] as String;
    if (j['off'] == true) throw 'Il Maestro non è ancora collegato.';
    if (j['limite'] == true) throw 'Oggi il Maestro è stanco, riprova domani.';
    throw 'Il Maestro non risponde. ${j['det'] ?? ''}';
  }

  /// Scarica le nuove lezioni generate dal server.
  static Future<({int n, List<Map<String, dynamic>> lezioni})> lezioni(int da) async {
    final r = await http
        .get(Uri.parse('$base/api/lezioni?da=$da'))
        .timeout(const Duration(seconds: 30));
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    final l = (j['lezioni'] as List? ?? []).cast<Map<String, dynamic>>();
    return (n: (j['n'] ?? da) as int, lezioni: l);
  }
}
