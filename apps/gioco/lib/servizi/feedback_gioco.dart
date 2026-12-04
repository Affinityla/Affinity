import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:aehtra_core/aehtra_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class FeedbackGioco {
  Future<void> aggiungi(Map<String, dynamic> evento);
  Future<int> invia();

  static FeedbackGioco crea(Directory? dir, SharedPreferences prefs, Archivio archivio, Server server) =>
      dir == null ? _FeedbackWeb(prefs, server) : _FeedbackTelefono(CodaFeedback(dir, archivio, server));
}

class _FeedbackTelefono implements FeedbackGioco {
  final CodaFeedback coda;
  _FeedbackTelefono(this.coda);
  @override
  Future<void> aggiungi(Map<String, dynamic> evento) => coda.aggiungi(evento);
  @override
  Future<int> invia() => coda.invia();
}

class _FeedbackWeb implements FeedbackGioco {
  static const chiave = 'allusive-feedback-web';
  final SharedPreferences prefs;
  final Server server;
  bool occupato = false;
  _FeedbackWeb(this.prefs, this.server);

  @override
  Future<void> aggiungi(Map<String, dynamic> evento) async {
    var id = prefs.getString('aehtra-dispositivo');
    if (id == null) {
      id = 'web-${Random.secure().nextInt(1 << 30)}-${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString('aehtra-dispositivo', id);
    }
    final eventi = prefs.getStringList(chiave) ?? [];
    eventi.add(jsonEncode({...evento, 'dispositivo': id, 'quando': DateTime.now().toUtc().toIso8601String()}));
    await prefs.setStringList(chiave, eventi);
  }

  @override
  Future<int> invia() async {
    if (occupato) return 0;
    occupato = true;
    try {
      final lotto = (prefs.getStringList(chiave) ?? []).take(200).toList();
      if (lotto.isEmpty) return 0;
      final r = await server.post('/api/fb/eventi', lotto.map(jsonDecode).toList());
      if (r.statusCode != 200) return 0;
      final attuali = prefs.getStringList(chiave) ?? [];
      await prefs.setStringList(chiave, attuali.skip(lotto.length).toList());
      return lotto.length;
    } catch (_) {
      return 0;
    } finally {
      occupato = false;
    }
  }
}
