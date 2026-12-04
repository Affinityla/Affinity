import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:affinity/schermate/admin.dart';
import 'package:affinity/schermate/home.dart';
import 'package:affinity/tema.dart';
import 'classica_indizi_test.dart' show preparaGioco;

import 'package:aehtra_core/aehtra_core.dart';
import 'package:affinity/servizi/web_feedback.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class InMemoria implements Archivio {
  final dati = <String, Object>{};
  @override
  String? leggi(String k) => dati[k] as String?;
  @override
  int? leggiInt(String k) => dati[k] as int?;
  @override
  Future<void> scrivi(String k, String v) async { dati[k] = v; }
  @override
  Future<void> scriviInt(String k, int v) async { dati[k] = v; }
}

void main() {
  for (final admin in [false, true]) {
    testWidgets('La Home apre il pannello solo per il ruolo admin ($admin)', (t) async {
      final letture = <String>[];
      final server = MockClient((req) async {
        if (req.url.path.startsWith('/api/gestione/')) {
          expect(req.method, 'GET');
          letture.add(req.url.path);
          if (!admin) return http.Response('{}', 403);
          return http.Response(jsonEncode({'enigmi': [], 'casi': []}), 200);
        }
        return http.Response('{}', 200);
      });
      final g = await preparaGioco(t, server: server);
      g.account.admin = admin;
      g.account.token = 'sessione-fixture';
      await t.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataHome(gioco: g)));
      await t.tap(find.byKey(const ValueKey('menu-home')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(find.text('Profilo'), findsWidgets);
      final accesso = find.text('Admin');
      expect(accesso, admin ? findsOneWidget : findsNothing);
      if (admin) {
        await t.tap(accesso);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(find.byType(SchermataAdmin), findsOneWidget);
        for (final (titolo, percorso, messaggio) in [
          ('Enigmi', 'enigmi', 'Nessun enigma da approvare'),
          ('Casi Detective', 'casi', 'Nessun caso qui.'),
        ]) {
          final voce = find.text(titolo);
          await t.ensureVisible(voce);
          await t.tap(voce);
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
          await t.pump();
          expect(letture, contains('/api/gestione/$percorso'));
          expect(find.textContaining(messaggio), findsOneWidget);
          Navigator.of(t.element(find.textContaining(messaggio))).pop();
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
        }
      }
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(minutes: 2));
    });
  }
  test('Il server rifiuta il lotto: il feedback resta in attesa', () async {
    final archivio = InMemoria();
    final server = Server(base: 'https://example.invalid', client: MockClient((req) async {
      expect(req.url.path, '/api/fb/eventi');
      return http.Response('{}', 403);
    }));
    final coda = FeedbackGioco.web(archivio, server);
    await coda.aggiungi({'tipo': 'segnalazione_test'});
    expect(await coda.invia(), 0);
    expect(await FeedbackGioco.web(archivio, server).inAttesa(), 1);
  });

  test('Le richieste parallele condividono un invio e conservano i nuovi eventi', () async {
    final partito = Completer<void>();
    final completa = Completer<void>();
    final batch = <List<dynamic>>[];
    final archivio = InMemoria();
    final server = Server(base: 'https://example.invalid', client: MockClient((req) async {
      batch.add(jsonDecode(req.body) as List);
      if (batch.length == 1) {
        partito.complete();
        await completa.future;
      }
      return http.Response('{}', 200);
    }));
    final coda = FeedbackGioco.web(archivio, server);
    await coda.aggiungi({'tipo': 'primo'});
    final primo = coda.invia();
    await partito.future;
    await coda.aggiungi({'tipo': 'secondo'});
    final secondo = coda.invia();
    completa.complete();
    expect(await primo, 2);
    expect(await secondo, 2);
    expect(batch.map((l) => (l.single as Map)['tipo']).toList(), ['primo', 'secondo']);
    expect(await coda.inAttesa(), 0);
  });
}
