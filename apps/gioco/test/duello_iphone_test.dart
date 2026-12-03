import 'dart:convert';
import 'package:affinity/schermate/modalita.dart';
import 'package:affinity/tema.dart';
import 'package:affinity/widget/tastiera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'classica_indizi_test.dart' show preparaGioco;

void main() => proveDuello();

void proveDuello({bool suDispositivo = false}) {
  for (final scenario in ['resa','ripresa conclusa','conferma differita']) {
    testWidgets('Duello iPhone: indizi, tastiera e soluzione ($scenario)', (t) async {
      final giaConcluso = scenario == 'ripresa conclusa';
      final differita = scenario == 'conferma differita';
      if (!suDispositivo) {
        t.view.physicalSize=const Size(375,667);
        t.view.devicePixelRatio=1;
        t.view.padding=FakeViewPadding(top:20);
        addTearDown(t.view.reset);
      }
      final creato=DateTime.now().millisecondsSinceEpoch;
      const id='gen-90533265dc77f668c23f';
      var concluso=giaConcluso, rese=0;
      final server=MockClient((req) async {
        final rotta=req.url.pathSegments.last;
        if (rotta=='duello-mossa' && jsonDecode(req.body)['arreso']==true) {
          rese++;
          concluso=true;
          if (differita && rese==1) return http.Response('{"errore":"Connessione interrotta"}',503);
        }
        final risposta=rotta=='duello-mossa' || rotta=='duello-stato' ? {'duello':{
          'codice':'D123','creato':creato,'enigma':id,'iniziato':true,'vincitore':concluso?'lira':'',
          'io':{'nick':'vega','best':34.0},'avversario':{'nick':'lira','best':28.0}}} : <String,dynamic>{};
        return http.Response(jsonEncode(risposta),200,headers:{'content-type':'application/json; charset=utf-8'});
      });
      final g=await preparaGioco(t,server:server);
      g.account.token='sessione-di-prova'; g.account.codice='AFF-TEST'; g.account.nick='vega';
      await g.prefs.setString(SchermataDuello.chiaveRipresa(g),jsonEncode({
        'codice':'D123','creato':creato,'enigma':id,'indizi':3,'parole':[{'parola':'acqua','affinita':34.0}]}));
      Future<void> apri() => t.pumpWidget(MaterialApp(key:UniqueKey(),theme:temaAffinity,
          home:SchermataDuello(gioco:g,riprendi:true,classificata:false)));
      await apri();
      Future<void> tempo() async {
        for (var i=0;i<8;i++) {await t.pump(const Duration(milliseconds:90));}
      }
      await tempo();
      if (!giaConcluso) {
        expect(find.byType(Tastiera),findsOneWidget);
        void leggibile(String testo) {
          final f=find.text(testo);
          expect(f.hitTestable(at:const Alignment(0,-.92)),findsOneWidget,reason:'Inizio indizio: $testo');
          expect(f.hitTestable(at:const Alignment(0,.92)),findsOneWidget,reason:'Ultima riga: $testo');
          expect(t.getRect(f).bottom,lessThan(t.getRect(find.byType(Tastiera)).top));
        }
        leggibile('Si serve spesso come contorno.');
        expect(find.text('lattuga'),findsNothing);
        await t.tap(find.text('Indizio')); await tempo();
        await t.tap(find.text('Indizio')); await tempo();
        leggibile('Pianta erbacea coltivata per le foglie commestibili consumate spesso crude.');
        await t.tap(find.byTooltip('Indizi già letti')); await tempo();
        expect(find.text('Si serve spesso come contorno.').hitTestable(),findsOneWidget);
        expect(find.text('Ha molte varietà.').hitTestable(),findsOneWidget);
        Navigator.pop(t.element(find.text('Indizi già letti'))); await tempo();
        await t.tap(find.text('Abbandona')); await tempo();
        await t.tap(find.text('Annulla')); await tempo();
        expect(rese,0);
        await t.tap(find.text('Abbandona')); await tempo();
        await t.tap(find.descendant(of:find.byType(AlertDialog),matching:find.text('Abbandona'))); await tempo();
        for (var i=0; i<30 && find.text('Continua').evaluate().isEmpty; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds:80)));
          await tempo();
        }
        expect(rese,1);
        if (differita) {
          expect(find.text('Risultato in attesa di conferma'),findsOneWidget);
          expect(find.text('LATTUGA'),findsNothing);
          expect(SchermataDuello.salvato(g)?['resaInAttesa'],true);
          await t.tap(find.text('Continua')); await tempo();
          await apri(); await tempo();
        }
      }
      expect(find.text('LATTUGA').hitTestable(),findsOneWidget);
      await tempo();
      expect(find.text('LATTUGA').hitTestable(),findsOneWidget);
      await t.tap(find.text('Continua')); await tempo();
      expect(find.text('LATTUGA'),findsNothing);
      expect(rese,giaConcluso ? 0 : 1);
      await t.pumpWidget(const SizedBox.shrink());
      if (!suDispositivo) await t.pump(const Duration(minutes:2));
    });
  }
}
