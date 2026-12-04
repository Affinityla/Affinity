import 'dart:convert';
import 'dart:math';

import 'package:aehtra_core/aehtra_core.dart';

/// Retains the native queue unchanged and supplies a browser-backed queue.
class FeedbackGioco {
  FeedbackGioco.nativo(this._nativo) : _archivio = null, _server = null;
  FeedbackGioco.web(this._archivio, this._server) : _nativo = null;

  final CodaFeedback? _nativo;
  final Archivio? _archivio;
  final Server? _server;
  static const _cache = 'allusive-web-feedback-v1';
  static const _identita = 'aehtra-dispositivo';
  String? _thisDevice;
  Future<void> _mutazioni = Future<void>.value();
  Future<int>? _inCorso;

  List<Map<String, dynamic>> _leggi() {
    try {
      final entries = jsonDecode(_archivio!.leggi(_cache) ?? '[]') as List;
      return entries.map((x) => Map<String, dynamic>.from(x as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _scrivi(List<Map<String, dynamic>> righe) =>
      _archivio!.scrivi(_cache, jsonEncode(righe));

  Future<T> _modifica<T>(Future<T> Function() opera) {
    final esito = _mutazioni.then((_) => opera());
    _mutazioni = esito.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return esito;
  }

  String get dispositivo {
    final nativo = _nativo;
    if (nativo != null) return nativo.dispositivo;
    return _thisDevice ??= _archivio!.leggi(_identita) ??
        'web-${List.generate(16, (_) => Random.secure().nextInt(36).toRadixString(36)).join()}';
  }

  Future<void> aggiungi(Map<String, dynamic> evento) {
    final nativo = _nativo;
    if (nativo != null) return nativo.aggiungi(evento);
    return _modifica(() async {
      final id = dispositivo;
      final archivio = _archivio!;
      await archivio.scrivi(_identita, id);
      final utente = archivio.leggi('aehtra-nome-utente') ?? '';
      final righe = _leggi();
      righe.add({
        ...evento,
        'dispositivo': id,
        'quando': DateTime.now().toIso8601String(),
        if (utente.isNotEmpty) 'utente': utente,
      });
      await _scrivi(righe);
    });
  }

  Future<int> inAttesa() async {
    final nativo = _nativo;
    if (nativo != null) return nativo.inAttesa();
    await _mutazioni;
    return _leggi().length;
  }

  Future<int> invia() {
    final nativo = _nativo;
    if (nativo != null) return nativo.invia();
    return _inCorso ??= _mandaWeb().whenComplete(() { _inCorso = null; });
  }

  Future<int> _mandaWeb() async {
    var inviati = 0;
    try {
      while (true) {
        final lotto = await _modifica(() async => _leggi().take(200).toList());
        if (lotto.isEmpty) return inviati;
        final risposta = await _server!.post('/api/fb/eventi', lotto);
        if (risposta.statusCode != 200) return inviati;
        await _modifica(() async {
          final rimasti = _leggi().skip(lotto.length).toList();
          await _scrivi(rimasti);
        });
        inviati += lotto.length;
      }
    } catch (_) {
      // Mancanza di rete o spazio locale: il lotto non confermato resta in coda.
      return inviati;
    }
  }
}
