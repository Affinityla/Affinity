import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:aehtra_core/aehtra_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../tema.dart';
import '../versione.dart';
import 'dati.dart';

/// Diagnostica dell’app: errori inviati da soli, statistiche d'uso, versione nuova, «Segnala un problema».
class Diagnostica {
  static final Server _s = kIsWeb ? Server(base: Uri.base.origin) : Server();
  static bool get _prova => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  static final Map<String, int> _uso = {};
  static final Set<String> _errori = {};
  static Timer? _timer;
  static String _dove = '';

  static String get _sistema {
    if (kIsWeb) return 'web';
    final v = Platform.operatingSystemVersion;
    return '${Platform.operatingSystem} ${v.length > 40 ? v.substring(0, 40) : v}';
  }

  /// Da chiamare all'avvio: gli errori dell'app arrivano al server (al massimo 20 diversi per sessione).
  static void avvia() {
    if (_prova) return;
    final prima = FlutterError.onError;
    FlutterError.onError = (d) {
      prima?.call(d);
      errore(d.exceptionAsString(), d.stack);
    };
    PlatformDispatcher.instance.onError = (e, st) {
      errore(e.toString(), st);
      return true;
    };
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => invia());
  }

  static void errore(String messaggio, StackTrace? stack) {
    if (_prova) return;
    final chiave = messaggio.length > 120 ? messaggio.substring(0, 120) : messaggio;
    if (_errori.length >= 20 || !_errori.add(chiave)) return;
    unawaited(_inviaErrore(messaggio, stack, _dove));
  }

  static Future<void> _inviaErrore(String messaggio, StackTrace? stack, String dove) async {
    final versione = await VersioneApp.installata;
    try {
      await _s.post('/api/errore', {
        'messaggio': messaggio,
        'stack': (stack?.toString() ?? '').split('\n').take(15).join('\n'),
        'versione': versione?.completa ?? 'sconosciuta',
        'dove': dove,
        'dispositivo': _sistema,
      }, attesa: const Duration(seconds: 10));
    } catch (_) {}
  }

  /// Una modalità o schermata aperta (si manda al server a gruppi, ogni 2 minuti).
  static void usa(String nome) {
    _dove = nome;
    _uso[nome] = (_uso[nome] ?? 0) + 1;
  }

  static Future<void> invia() async {
    if (_prova || _uso.isEmpty) return;
    final voci = [for (final e in _uso.entries) [e.key, e.value]];
    _uso.clear();
    try {
      await _s.post('/api/uso', {'voci': voci}, attesa: const Duration(seconds: 10));
    } catch (_) {}
  }

  static void ferma() => _timer?.cancel();

  /// La versione più recente pubblicata dall'admin, se è più nuova di questa.
  static Future<Map<String, dynamic>?> versioneNuova() async {
    if (kIsWeb) return null;
    if (_prova) return null;
    final versione = await VersioneApp.installata;
    if (versione == null) return null;
    try {
      final r = await _s.get('/api/versione', attesa: const Duration(seconds: 8));
      final v = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['versione'];
      if (v is! Map || ((v['build'] as num?) ?? 0) <= versione.build) return null;
      return Map<String, dynamic>.from(v);
    } catch (_) {
      return null;
    }
  }
}

/// Il modulo «Segnala un problema»: testo libero + dove + versione e telefono (aggiunti da soli).
Future<void> segnalaProblema(BuildContext context, Gioco g, {String? dove}) async {
  if (!g.account.registrato) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Crea un account dal profilo per mandare segnalazioni.')));
    return;
  }
  final versione = await VersioneApp.installata;
  if (!context.mounted) return;
  final testo = TextEditingController();
  final invia = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF1C1838),
      title: Text('Segnala un problema', style: serif(20)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Cosa è successo? Più dettagli scrivi (dove eri, cosa hai toccato), prima lo sistemiamo.',
            style: TextStyle(color: kSmorto, height: 1.35)),
        const SizedBox(height: 10),
        TextField(
          controller: testo,
          maxLines: 5,
          maxLength: 1500,
          style: const TextStyle(color: kTesto),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF15122C),
            hintText: 'Es.: nel Duello la percentuale dell\'avversario resta ferma…',
            hintStyle: const TextStyle(color: Color(0xFF8D86AB)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        Text('Versione ${versione?.completa ?? 'sconosciuta'} · ${Diagnostica._sistema}', style: const TextStyle(color: kSmorto, fontSize: 11.5)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Invia', style: TextStyle(color: kOroChiaro))),
      ],
    ),
  );
  final t = testo.text.trim();
  testo.dispose();
  if (invia != true || t.isEmpty) return;
  final (_, e) = await g.account.acc('segnala-problema', {
    'testo': t,
    'dove': dove ?? Diagnostica._dove,
    'versione': versione?.completa ?? 'sconosciuta',
    'dispositivo': Diagnostica._sistema,
  });
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e ?? 'Grazie! La segnalazione è arrivata.')));
}
