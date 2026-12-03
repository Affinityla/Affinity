import 'dart:convert';
import 'package:surrexi_core/surrexi_core.dart';

/// Surrexi dal vivo dentro la partita (tramite il server, che la inoltra al pod).
/// Ogni richiesta ha un tempo massimo breve: se il pod è spento o lento il gioco usa
/// subito le frasi locali, e per un minuto non riprova (niente attese inutili).
class AehtraGioco {
  final Server _s;
  DateTime? _spentaFinoA;
  AehtraGioco(this._s);

  /// Ultimo codice di risposta del server (503 = Surrexi si sta accendendo).
  int ultimoStato = 0;

  bool get forseAccesa => _spentaFinoA == null || DateTime.now().isAfter(_spentaFinoA!);

  /// Una risposta breve di Surrexi, o null se non arriva in tempo.
  Future<String?> chiedi(String richiesta,
      {int massimo = 120, Duration attesa = const Duration(seconds: 8), double temperatura = .8, bool forza = false}) async {
    if (!forseAccesa && !forza) return null;
    try {
      final r = await _s.post(
        '/api/surrexi/chat',
        {
          'gioco': true,
          'messages': [
            {'role': 'user', 'content': '$richiesta /no_think'}
          ],
          'max_tokens': massimo,
          'temperature': temperatura,
        },
        attesa: attesa,
      );
      if (r.statusCode != 200) {
        _spentaFinoA = DateTime.now().add(const Duration(minutes: 1));
        ultimoStato = r.statusCode;
        return null;
      }
      ultimoStato = 200;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      var t = (((j['choices'] as List).first as Map)['message'] as Map)['content'].toString();
      t = t.replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '').replaceAll(RegExp(r'<think>[\s\S]*$'), '').trim();
      t = t.replaceAll(RegExp(r'^["«“]+|["»”]+$'), '').trim();
      if (t.isEmpty || !pulito(t)) return null;
      return t;
    } catch (_) {
      _spentaFinoA = DateTime.now().add(const Duration(minutes: 1));
      return null;
    }
  }

  /// Idea 74: parole che Surrexi non deve mai dire in partita (se capita, si usa la frase locale).
  static final _vietate = RegExp(
      r"\b(cazz\w*|minchi\w*|stronz\w*|vaffanc\w*|fancul\w*|merd\w*|puttan\w*|troi\w*|coglion\w*|figa|fighe|porco ?dio|porca ?madonna|dio ?cane|negr[oi]|froci\w*|ricchion\w*|frocio|ritardat\w*|suicid\w*|ammazzat\w*|bastard\w*|zoccol\w*|sesso|porno\w*|nazist\w*)\b",
      caseSensitive: false);

  /// Vero se il testo è adatto al gioco.
  static bool pulito(String testo) => !_vietate.hasMatch(testo);

  /// Vero se il testo non svela la parola segreta (né le sue forme, né la sua radice).
  static bool nonSvela(String testo, String parola, Iterable<String> forme) {
    final t = testo.toLowerCase();
    final radice = parola.length > 5 ? parola.substring(0, parola.length - 2) : parola;
    if (t.contains(radice)) return false;
    for (final f in forme) {
      if (f.length >= 3 && t.contains(f.toLowerCase())) return false;
    }
    return true;
  }
}
