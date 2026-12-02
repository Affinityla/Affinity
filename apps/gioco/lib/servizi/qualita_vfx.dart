import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Solo impostazioni visive: non modifica il salvataggio dei progressi.
enum QualitaVfx { eco, standard, ultra, cinematic }

class GraficaVfx {
  static const chiave = 'affinity-qualita-vfx';
  static final qualita = ValueNotifier(QualitaVfx.standard);
  static SharedPreferences? _prefs;
  static void carica(SharedPreferences prefs) {
    _prefs = prefs;
    final nome = prefs.getString(chiave);
    qualita.value = QualitaVfx.values.firstWhere((q) => q.name == nome,
        orElse: () => QualitaVfx.standard);
  }
  static Future<void> imposta(QualitaVfx q) async {
    qualita.value = q;
    await _prefs?.setString(chiave, q.name);
  }
  static int particelle(QualitaVfx q) => switch (q) {
    QualitaVfx.eco => 0, QualitaVfx.standard => 32,
    QualitaVfx.ultra => 64, QualitaVfx.cinematic => 100,
  };
}
