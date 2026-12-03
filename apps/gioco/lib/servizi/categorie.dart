import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Categorie e sottocategorie degli enigmi (1/12/2026).
/// Le 390 parole del catalogo sono classificate a mano in assets/dati/categorie.json;
/// gli enigmi di Surrexi portano categoria e sottocategoria scelte da lei.
/// Le sottocategorie nuove approvate dall'admin arrivano da /api/categorie.
class Categorie {
  /// Categoria -> sottocategorie, nell'ordine in cui si mostrano.
  final Map<String, List<String>> tassonomia = {};

  /// Parola del catalogo -> (categoria, sottocategoria).
  final Map<String, (String, String)> parole = {};

  static const _chiave = 'affinity-categorie';

  static Future<Categorie> carica(SharedPreferences prefs) async {
    final c = Categorie();
    try {
      c._leggi(jsonDecode(await rootBundle.loadString('assets/dati/categorie.json', cache: false)) as Map<String, dynamic>);
    } catch (_) {}
    try {
      final s = prefs.getString(_chiave);
      if (s != null) c._unisci(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {}
    return c;
  }

  void _leggi(Map<String, dynamic> j) {
    for (final e in (j['tassonomia'] as Map? ?? const {}).entries) {
      tassonomia[e.key.toString()] = [for (final s in e.value as List) s.toString()];
    }
    for (final e in (j['parole'] as Map? ?? const {}).entries) {
      final v = e.value as List;
      parole[e.key.toString()] = (v[0].toString(), v[1].toString());
    }
  }

  /// Aggiunge le sottocategorie approvate dopo (non toglie mai quelle che ci sono).
  void _unisci(Map<String, dynamic> j) {
    for (final e in (j['tassonomia'] as Map? ?? const {}).entries) {
      final l = tassonomia.putIfAbsent(e.key.toString(), () => []);
      for (final s in e.value as List) {
        if (!l.contains(s.toString())) l.add(s.toString());
      }
    }
  }

  /// Scarica dal server l'elenco aggiornato (sottocategorie nuove approvate).
  Future<void> aggiorna(Future<dynamic> Function(String) get, SharedPreferences prefs) async {
    try {
      final r = await get('/api/categorie?leggero=1');
      if (r.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(r.bodyBytes as List<int>)) as Map<String, dynamic>;
      _unisci(j);
      await prefs.setString(_chiave, jsonEncode({'tassonomia': j['tassonomia']}));
    } catch (_) {}
  }

  /// Categoria e sottocategoria di un enigma: quelle scelte da Surrexi, altrimenti quelle del catalogo.
  (String, String)? di(Enigma e) {
    final c = e.categoria, s = e.sottocategoria;
    if (c != null && c.isNotEmpty && s != null && s.isNotEmpty) return (c, s);
    return parole[e.parola];
  }

  bool corrisponde(Enigma e, String? categoria, String? sottocategoria) {
    if (categoria == null) return true;
    final x = di(e);
    if (x == null || x.$1 != categoria) return false;
    return sottocategoria == null || x.$2 == sottocategoria;
  }

  static IconData icona(String categoria) => switch (categoria) {
        'Geografia' => Icons.public,
        'Storia' => Icons.account_balance_outlined,
        'Arte e cultura' => Icons.palette_outlined,
        'Scienza' => Icons.science_outlined,
        'Natura' => Icons.eco_outlined,
        'Cibo e cucina' => Icons.restaurant_outlined,
        'Casa e oggetti' => Icons.chair_outlined,
        'Tecnologia' => Icons.memory_outlined,
        'Trasporti e viaggi' => Icons.flight_takeoff,
        'Sport e giochi' => Icons.sports_soccer_outlined,
        'Persone e mestieri' => Icons.badge_outlined,
        'Mente ed emozioni' => Icons.psychology_outlined,
        _ => Icons.category_outlined,
      };
}
