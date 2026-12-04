import 'dart:io';
import 'dart:convert';
import 'package:affinity/servizi/disponibilita_aethra.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:affinity/schermate/home.dart';
import 'package:affinity/schermate/revisione_cieca.dart';
import 'package:affinity/schermate/fine.dart';
import 'package:affinity/schermate/altre_modalita.dart';
import 'package:affinity/schermate/negozio.dart';
import 'package:affinity/schermate/club.dart';
import 'package:affinity/schermate/crediti.dart';
import 'package:affinity/schermate/rivali.dart';
import 'package:affinity/schermate/online.dart' show SchermataClassifica;
import 'package:affinity/widget/orbi.dart';
import 'package:affinity/widget/scia_record.dart';
import 'package:affinity/servizi/qualita_vfx.dart';
import 'package:affinity/widget/costellazione_tentativi.dart';
import 'package:affinity/schermate/modalita.dart';
import 'package:affinity/schermate/partita.dart';
import 'package:affinity/schermate/sblocco_classica.dart';
import 'package:affinity/schermate/party_hub.dart';
import 'package:affinity/schermate/competizioni_hub.dart';
import 'package:affinity/schermate/benvenuto.dart';
import 'package:affinity/schermate/parla_aethra.dart';
import 'package:affinity/servizi/dati.dart';
import 'package:affinity/servizi/voci_classica.dart';
import 'package:affinity/tema.dart';
import 'package:affinity/widget/tastiera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Percorsi extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  final String path;
  _Percorsi(this.path);
  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

Future<Gioco> preparaGioco(WidgetTester tester, {MockClient? server}) async {
  final dir = Directory.systemTemp.createTempSync('classica-588');
  addTearDown(() => dir.deleteSync(recursive: true));
  PathProviderPlatform.instance = _Percorsi(dir.path);
  SharedPreferences.setMockInitialValues({});
  return (await tester.runAsync(() => server == null
      ? Gioco.carica()
      : http.runWithClient(Gioco.carica, () => server)))!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('I vecchi nomi della guida nei testi del servizio diventano Surrexi', () {
    for (final nome in ['Aethra', 'Aehtra', 'Aetrha', 'Aertha', 'AETHRA', 'SUREKSI']) {
      expect(testoDellaGuida('Il diario di $nome'), 'Il diario di Surrexi');
    }
    expect(testoDellaGuida('Surrexi ti aspetta su Allusive'), 'Surrexi ti aspetta su Allusive');
  });
  setUpAll(() async {
    for (final (famiglia, file) in [
      ('AffinitySans', 'DMSans'),
      ('AffinitySerif', 'CormorantGaramond')
    ]) {
      final font = FontLoader(famiglia)
        ..addFont(rootBundle.load('assets/caratteri/$file.ttf'));
      await font.load();
    }
  });
  for (final risolta in [true, false]) {
    testWidgets('Riepilogo con statistiche provvisorie, vittoria = $risolta', (tester) async {
      final g = await preparaGioco(tester);
      final e = g.catalogo.base.first;
      g.difficoltaVere[e.parola] = {'livello': 'normal', 'provvisorio': true};
      final partita = Partita(e, g.sasd);
      if (risolta) {
        partita.prova(e.parola);
      } else {
        partita.arrenditi();
      }
      await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: Builder(
        builder: (context) => TextButton(
          onPressed: () => mostraFineGioco(context, partita, g, const Ricompensa()),
          child: const Text('Apri risultato')),
      )));
      await tester.tap(find.text('Apri risultato'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(find.text(risolta ? 'Hai trovato la parola' : 'La parola era'), findsOneWidget);
      await tester.tap(find.text('Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Apri risultato'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }

  testWidgets('Rivali: profilo riconoscibile e taratura indipendente dal pannello admin', (tester) async {
    final profilo = <String,dynamic>{'id':'nora','nick':'nora-di-carta','nome':'Nora',
      'bio':'Libraia di Orione.','punti':6,'partite':2,'vinte':2,'umani':{'partite':3,'vinte':1},
      'ritmo':14,'pazienza':2,'precisione':75,'curiosita':18};
    Map? salvato;
    final g = await preparaGioco(tester,server:MockClient((req) async {
      if (req.url.path.endsWith('/profilo-pubblico')) return http.Response(jsonEncode({
        ...profilo,'simulato':true,'duello':1040,'pareggi':0,'vittorie':3,'partiteCircuito':2,'partiteControGiocatori':3,'puntiCircuito':6}),200);
      if (req.url.path.endsWith('/rivali-calibra') && req.method == 'POST') {
        salvato = jsonDecode(req.body) as Map;
      }
      return http.Response(jsonEncode({'rivali':[profilo],'recenti':[]}),200);
    }));
    g.account.token = 'sessione';
    await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: Scaffold(body: RivaliClassica(gioco:g,admin:true))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('@nora-di-carta'));
    await tester.pumpAndSettle();
    expect(find.text('Elo duelli'),findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Calibra Nora'));
    await tester.pumpAndSettle();
    final sliders = find.byType(Slider);
    expect(sliders,findsNWidgets(4));
    await tester.tapAt(tester.getCenter(sliders.first));
    await tester.pump();
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(salvato?['id'],'nora');
    expect(salvato?['ritmo'],isNot(14));
    expect(salvato?['precisione'],75);
    expect(salvato?['revisione'],0);
  });

  testWidgets('La Classificata mostra il rivale insieme al giocatore e apre la scheda corretta', (tester) async {
    final g=await preparaGioco(tester,server:MockClient((req) async => http.Response(jsonEncode({
      'nick':'milo-blu','id':'milo','nome':'Milo','bio':'Musicista delle Pleiadi.','simulato':true,
      'duello':984,'partiteCircuito':0,'partiteControGiocatori':1,'vittorie':0,'pareggi':0,'puntiCircuito':0}),200)));
    g.account.token='sessione';
    final righe=[
      {'nick':'luna','pos':1,'valore':1016,'io':true},
      {'nick':'milo-blu','id':'milo','nome':'Milo','bio':'Musicista delle Pleiadi.',
       'pos':2,'valore':984,'simulato':true}
    ];
    await tester.pumpWidget(MaterialApp(theme: temaAffinity,home: SchermataClassifica(gioco:g,prova:{'classifica':righe})));
    await tester.pump();
    expect(find.text('@luna'),findsOneWidget);
    final rivale=find.text('@milo-blu · Rivale');
    expect(rivale,findsOneWidget);
    await tester.tap(rivale);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Elo duelli'),findsOneWidget);
    expect(find.text('Musicista delle Pleiadi.'),findsOneWidget);
  });

  testWidgets('Percorso iniziale: dieci risposte distinte, salvataggio e Classica separata', (tester) async {
    final g = await preparaGioco(tester);
    final intro = g.prossimoSolo!;
    expect(intro.parola, 'bicchiere');
    await g.risoltoInSolo(intro, 'bicchierex');
    await g.risoltoInSolo(g.catalogo.perId(g.catalogo.solo[1])!, 'ombrello');
    expect(g.soloRisolti, 0);
    for (final id in g.catalogo.solo) {
      final e = g.catalogo.perId(id)!;
      expect(g.prossimoSolo!.id, id);
      expect(await g.risoltoInSolo(e, e.forme.last), id == g.catalogo.solo.last);
      expect(await g.risoltoInSolo(e, e.forme.last), isFalse);
    }
    expect(g.soloRisolti, 10);
    expect(g.prossimoSolo, isNull);
    expect(g.vittorieClassiche, 0);
    final ripreso = await tester.runAsync(Gioco.carica);
    expect(ripreso!.soloRisolti, 10);
    expect(ripreso.semiCostellazioniSolo, g.semiCostellazioniSolo);
    for (var n=0; n<100; n++) {
      expect(g.catalogo.classica, contains(g.enigmaDuello().id));
      expect(g.catalogo.classificata, contains(g.enigmaDuello(classificata:true).id));
    }
  });

  testWidgets('La Home completa resta disponibile e il primo Solo registra la soluzione', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = MockClient((req) async => http.Response('{}', 200));
    final g = await preparaGioco(tester, server: server);
    await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataHome(gioco: g)));
    expect(find.text('La tua prima costellazione'), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-home')), findsOneWidget);
    expect(find.text('Storie'), findsOneWidget);
    expect(find.text('Party Mode'), findsOneWidget);
    expect(find.text('Competizioni'), findsOneWidget);
    expect(find.bySemanticsLabel('Surrexi è in viaggio'), findsOneWidget);
    await tester.tap(find.text('Classica'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text(Gioco.avvisoPercorsoSolo), findsOneWidget);
    expect(find.byType(SchermataDuello), findsNothing);

    Future<void> controllaDestinazione(String voce, Type pagina) async {
      await tester.tap(find.text(voce));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(pagina), findsOneWidget);
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await tester.tap(find.bySemanticsLabel('Surrexi è in viaggio'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Surrexi è in viaggio'), findsOneWidget);
    await tester.tap(find.text('Continua a giocare'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Shop'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SchermataNegozio), findsOneWidget);
    final repartoMonete = find.widgetWithText(ChoiceChip, 'Monete');
    await tester.ensureVisible(repartoMonete);
    await tester.tap(repartoMonete);
    await tester.pump();
    expect(find.text('Pacchetti di monete'), findsOneWidget);
    expect(find.text('Allusive Plus'), findsNothing);
    expect(find.textContaining('Abbonati'), findsNothing);
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await controllaDestinazione('Club', SchermataClub);
    await tester.tap(find.text('Modalità'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SchermataAltreModalita), findsOneWidget);
    expect(find.text('Daily'), findsOneWidget);
    expect(find.text('Minigiochi'), findsOneWidget);
    expect(find.text('Dopo il Solo'), findsNWidgets(2));
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(OrbGioca), findsOneWidget);
    await tester.tap(find.byType(OrbGioca));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final partita = tester.widget<SchermataPartita>(find.byType(SchermataPartita));
    expect(partita.percorsoSolo, isTrue);
    expect(partita.enigma.parola, 'bicchiere');
    for (final lettera in 'bicchiere'.split('')) {
      await tester.tap(find.text(lettera).last);
      await tester.pump();
    }
    await tester.tap(find.text('Invia'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(g.soloRisolti, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  for (final (ospite, riepilogo) in [(false, false), (true, false), (true, true)]) {
    testWidgets('Decima soluzione, ingresso Classica (ospite: $ospite, riepilogo: $riepilogo)', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var ricerche = 0;
      final server = MockClient((req) async {
        if (req.url.path.endsWith('/io')) return http.Response('{}', 503);
        if (req.url.path.endsWith('/duello-classica-cerca')) ricerche++;
        return http.Response(jsonEncode({'ok': true, 'duello': {'codice': '4261', 'iniziato': false}}), 200);
      });
      final g = await preparaGioco(tester, server: server);
      if (!ospite) {
        g.account.token = 'sessione';
        g.account.codice = 'TEST';
      }
      for (final id in g.catalogo.solo.take(9)) {
        final e = g.catalogo.perId(id)!;
        await g.risoltoInSolo(e, e.parola);
      }
      await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataHome(gioco: g)));
      await tester.tap(find.byType(OrbGioca));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      tester.widget<Tastiera>(find.byType(Tastiera)).onDettata!(g.prossimoSolo!.parola);
      for (var i = 0; i < 80 && find.byType(SbloccoClassica).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(find.byType(SbloccoClassica), findsOneWidget);
      expect(g.soloRisolti, 10);
      expect(g.progressi.partite, 1);
      expect(find.text('Cerca un avversario'), findsNothing);
      if (ospite) {
        final ripreso = await tester.runAsync(Gioco.carica);
        expect(ripreso!.soloRisolti, 10);
    expect(ripreso.semiCostellazioniSolo, g.semiCostellazioniSolo);
        await tester.tap(find.text('Salta animazione'));
      } else {
        for (var i = 0; i <= SbloccoClassica.durata.inSeconds; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
      }
      await tester.pump();
      expect(find.bySemanticsLabel('Classica 1v1 sbloccata'), findsOneWidget);
      if (riepilogo) {
        await tester.tap(find.text('Riepilogo partita'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Hai trovato la parola'), findsOneWidget);
        await tester.tap(find.text('Home'));
      } else {
        await tester.tap(find.text('Cerca un avversario'));
      }
      for (var i = 0; i < 7; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      if (riepilogo) {
        expect(find.byType(SchermataHome), findsOneWidget);
        expect(find.byType(SbloccoClassica), findsNothing);
        expect(g.soloRisolti, 10);
        expect(g.progressi.partite, 1);
      } else if (ospite) {
        expect(find.byType(SchermataBenvenuto), findsOneWidget);
        expect(g.prefs.getBool('affinity-prima-sfida'), isTrue);
      } else {
        expect(find.byType(SchermataDuello), findsOneWidget);
        expect(ricerche, 1);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }

  testWidgets('Una luce resta al centro della pausa e Salta apre subito la Classica', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SbloccoClassica(
      parole: const ['candela', 'bicchiere'], onHome: () {}, onRiepilogo: () {}, onCerca: () {},
    )));
    final nero = find.byWidgetPredicate((w) => w is ColoredBox && w.color == Colors.black);
    await tester.pump(const Duration(milliseconds: 4120));
    expect(nero, findsNothing);
    await tester.pump(const Duration(milliseconds: 700));
    expect(nero, findsNothing);
    final luce = find.byKey(const ValueKey('luce-al-centro'));
    expect(luce, findsOneWidget);
    final schermo = tester.getSize(find.byType(SbloccoClassica));
    expect(tester.getCenter(luce).dx, closeTo(schermo.width / 2, .01));
    expect(tester.getCenter(luce).dy, closeTo(schermo.height * .43, .01));
    await tester.tap(find.text('Salta animazione'));
    await tester.pump();
    expect(nero, findsNothing);
    expect(luce, findsNothing);
    expect(find.text('Cerca un avversario'), findsOneWidget);
  });

  testWidgets('Riduci movimento apre il finale accessibile anche a schermo piccolo', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var uscite = 0;
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: SbloccoClassica(parole: const ['bicchiere'], onHome: () => uscite++, onRiepilogo: () {}, onCerca: () {}),
    )));
    expect(find.text('Salta animazione'), findsNothing);
    expect(find.text('Cerca un avversario'), findsOneWidget);
    await tester.tap(find.text('Torna alla Home'));
    expect(uscite, 1);
  });

  testWidgets('Rientro 1v1 dalla Home: il record resta a 57% e l’ultimo a 1,61%', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final creato = DateTime.now().millisecondsSinceEpoch;
    late String enigma;
    final duello = {'codice':'1234','creato':creato,'vincitore':'','iniziato':true,
      'io':{'nick':'luna','tent':2,'best':57},'avversario':{'nick':'sole','tent':0,'best':0}};
    final g = await preparaGioco(tester,server:MockClient((req) async {
      if (req.url.path.endsWith('/io')) return http.Response('{}',503);
      if (req.url.path.endsWith('/duello-stato') || req.url.path.endsWith('/duello-mossa')) {
        return http.Response(jsonEncode({'duello':{...duello,'enigma':enigma}}),200);
      }
      return http.Response('{}',200);
    }));
    enigma = g.catalogo.solo.first;
    g.account.token = 'sessione';
    g.account.codice = 'AFF-LUNA';
    await g.prefs.setString(SchermataDuello.chiaveRipresa(g),jsonEncode({
      'codice':'1234','creato':creato,'enigma':enigma,'classificata':false,'indizi':2,'extra':0,
      'parole':[{'parola':'vetro','affinita':57.0},{'parola':'fuoco','affinita':1.61}],
    }));
    await tester.pumpWidget(MaterialApp(theme: temaAffinity,home: SchermataHome(gioco:g)));
    await tester.tap(find.text('Rientra nel duello'));
    for (var i=0;i<8;i++) { await tester.pump(const Duration(milliseconds:150)); }
    expect(find.text('Record · vetro · 57,00% · Fuocherello'),findsOneWidget);
    expect(find.text('Ultimo · fuoco · 1,61%'),findsOneWidget);
    expect(find.text(g.catalogo.perId(enigma)!.indizi[1]),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes:2));
  });

  testWidgets('Digitazione con 25 tentativi e nuovo record', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final g = await preparaGioco(tester);
    final enigma = g.catalogo.base.firstWhere((e) => e.parola == 'bicchiere');
    late Partita partita;
    await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataPartita(
      gioco: g, enigma: enigma, modo: Modo.classic, classica: true, onMossa: (p) {
        partita = p;
        if (p.tentativi.length == 1) {
          p.tentativi.addAll([for (var i = 2; i < 25; i++) Tentativo('parola $i', i.toDouble(), i)]);
        }
      },
    )));
    Future<void> scrivi(String parola) async {
      for (final lettera in parola.split('')) {
        await tester.tap(find.text(lettera).last);
        await tester.pump();
      }
    }
    await scrivi('vetro');
    await tester.tap(find.text('Invia'));
    await tester.pump();
    await scrivi('acqua');
    await tester.tap(find.text('Invia'));
    await tester.pump();
    expect(partita.tentativi.length, 25);
    await tester.pump(const Duration(seconds: 4));

    final orbe = find.byType(RiquadroAffinita);
    final tastiera = find.byType(Tastiera);
    var orbePrecedente = tester.widget(orbe);
    var tastieraPrecedente = tester.widget(tastiera);
    var aggiornamentiOrbe = 0, aggiornamentiTastiera = 0;
    var testo = '';
    for (final lettera in 'calice'.split('')) {
      testo += lettera;
      final gesto = await tester.startGesture(tester.getCenter(find.text(lettera).last));
      await tester.pump();
      expect(find.text(testo), findsWidgets);
      final orbeAttuale = tester.widget(orbe);
      final tastieraAttuale = tester.widget(tastiera);
      if (!identical(orbePrecedente, orbeAttuale)) aggiornamentiOrbe++;
      if (!identical(tastieraPrecedente, tastieraAttuale)) aggiornamentiTastiera++;
      orbePrecedente = orbeAttuale;
      tastieraPrecedente = tastieraAttuale;
      await gesto.up();
      await tester.pump();
    }
    debugPrint('25 tentativi, 6 tasti: orbe $aggiornamentiOrbe, tastiera $aggiornamentiTastiera');
    expect(aggiornamentiOrbe, 0);
    expect(aggiornamentiTastiera, 0);
    final posizioneTastiera = tester.getTopLeft(tastiera);
    final posizioneOrbe = tester.getTopLeft(orbe);
    await tester.tap(find.text('Invia'));
    await tester.pump();
    expect(partita.tentativi.last.parola, 'calice');
    expect(find.text('+38,90 punti'), findsOneWidget);
    expect(find.text('calice · Hai trovato un tipo più specifico'), findsOneWidget);
    final scia = find.descendant(of: find.byType(SciaRecord), matching: find.byType(CustomPaint));
    await tester.pump(const Duration(milliseconds: 220));
    expect(scia, findsOneWidget);
    expect(scia, paints..path()..circle()..circle());
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getTopLeft(tastiera), posizioneTastiera);
      expect(tester.getTopLeft(orbe), posizioneOrbe);
    }
    expect(scia, findsNothing);
    await scrivi('bottiglia');
    await tester.tap(find.text('Invia'));
    await tester.pump();
    expect(partita.tentativi.last.parola, 'bottiglia');
    expect(find.byType(SciaRecord), findsNothing);
    expect(find.textContaining('Record · calice'), findsOneWidget);
    expect(find.text('+38,90 punti'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });

  for (final eco in [true, false]) {
    testWidgets('Record statico con Eco o Riduci movimento (eco: $eco)', (tester) async {
      tester.view.physicalSize = const Size(320, 690);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final g = await preparaGioco(tester);
      final qualitaPrima = GraficaVfx.qualita.value;
      addTearDown(() => GraficaVfx.qualita.value = qualitaPrima);
      GraficaVfx.qualita.value = eco ? QualitaVfx.eco : QualitaVfx.standard;
      await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: !eco),
          child: SchermataPartita(gioco: g, modo: Modo.classic, classica: true,
            enigma: g.catalogo.base.firstWhere((e) => e.parola == 'bicchiere')),
        ),
      )));
      for (final parola in ['vetro', 'calice']) {
        tester.widget<Tastiera>(find.byType(Tastiera)).onDettata!(parola);
        await tester.pump();
      }
      expect(find.text('calice · Hai trovato un tipo più specifico'), findsOneWidget);
      expect(find.byType(SciaRecord), findsOneWidget);
      expect(find.descendant(of: find.byType(SciaRecord), matching: find.byType(CustomPaint)), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }

  testWidgets('I crediti distinguono il gioco dalla chatbot e mostrano entrambe le firme', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: const SchermataCrediti()));
    expect(find.text('Allusive By Cindrime'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Surrexi By Cindrime'), 320);
    expect(find.textContaining('Surrexi è la chatbot di Allusive.'), findsOneWidget);
  });

  testWidgets('Il viaggio di Surrexi precede chat, pass e crediti', (tester) async {
    final richieste = <String>[];
    final server = MockClient((req) async {
      richieste.add(req.url.path);
      return http.Response('{"puoParlare":true,"inclusoInPlus":true}', 200);
    });
    final g = await preparaGioco(tester, server: server);
    for (final token in [null, 'sessione-plus']) {
      g.account.token = token;
      await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataParlaAethra(gioco: g)));
      expect(find.text('Surrexi è in viaggio'), findsOneWidget);
      expect(find.text('Surrexi By Cindrime'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Continua a giocare'), findsOneWidget);
      expect(richieste.where((p) => p.contains('aethra-stato') || p.endsWith('/parla')), isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final riduci in [false, true]) {
    testWidgets('La Home evolve al decimo successo sullo stesso percorso (riduci: $riduci)', (tester) async {
      tester.view.physicalSize = Size(riduci ? 320 : 390, riduci ? 568 : 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late Gioco g;
      var vittorie = 9;
      final server = MockClient((req) async => http.Response(jsonEncode(
        req.url.path.endsWith('/percorso') ? {'solo': g.catalogo.solo, 'vittorie': vittorie} : {}), req.url.path.endsWith('/io') ? 503 : 200));
      g = await preparaGioco(tester, server: server);
      g.account.token = 'sessione';
      g.account.codice = 'ALFA';
      await g.sincronizzaPercorso();
      vittorie = 10;
      await Future.wait([g.sincronizzaPercorso(), g.sincronizzaPercorso()]);
      expect(g.scenaClassificataInAttesa, isNotNull);
      g.account.codice = 'BETA';
      await g.sincronizzaPercorso();
      expect(g.scenaClassificataInAttesa, isNull);
      g.account.codice = 'ALFA';
      await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: Builder(builder: (context) =>
        MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: riduci), child: SchermataHome(gioco: g)))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      final centrale = find.byType(OrbGioca).first;
      final centro = tester.getCenter(centrale);
      Rect? rettangoloDuranteLaLuce;
      if (!riduci) {
        expect(find.byType(MedaglioneHome), findsNWidgets(3));
        await tester.pump(const Duration(seconds: 6));
        expect(find.byType(MedaglioneHome), findsNothing);
        expect(find.byType(OrbGioca), findsOneWidget);
        expect(tester.getCenter(centrale), centro);
        await tester.pump(const Duration(milliseconds: 2200));
        expect(find.byType(OrbGioca), findsNWidgets(2));
        await tester.pump(const Duration(milliseconds: 1550));
        expect(find.byType(OrbGioca), findsNWidgets(3));
        await tester.pump(const Duration(milliseconds: 2800));
        final luce = tester.widget<OrbGioca>(centrale).rivelazioneTitolo!;
        expect(luce, allOf(greaterThan(0), lessThan(1)));
        rettangoloDuranteLaLuce = tester.getRect(find.text('CLASSIFICATA'));
        await tester.pump(const Duration(milliseconds: 3200));
      }
      await tester.pump();
      expect(g.scenaClassificataInAttesa, isNull);
      expect(find.byType(OrbGioca), findsNWidgets(4));
      final titolo = tester.getRect(find.text('CLASSIFICATA'));
      if (rettangoloDuranteLaLuce != null) {
        expect((titolo.center - rettangoloDuranteLaLuce.center).distance, lessThan(.1));
        expect(rettangoloDuranteLaLuce.width, lessThan(titolo.width));
      }
      final diametro = tester.widget<OrbGioca>(centrale).dimensione;
      for (final angolo in [titolo.topLeft,titolo.topRight,titolo.bottomLeft,titolo.bottomRight]) {
        expect((angolo - centro).distance, lessThan(diametro / 2));
      }
      expect(ModalRoute.of(tester.element(centrale))!.isFirst, isTrue);
      final party = find.byType(OrbGioca).last;
      await tester.ensureVisible(party);
      await tester.pump();
      await tester.tap(party);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SchermataPartyHub), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }

  for (final size in [const Size(390, 844), const Size(320, 690)]) {
    testWidgets('Classica ${size.width}: errore, doppio tocco e premio finale',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.reset();
        debugDefaultTargetPlatformOverride = null;
      });
      final g = await preparaGioco(tester);
      final enigma = g.catalogo.base.firstWhere((e) => e.parola == 'candela');
      Partita? partita;
      await tester.pumpWidget(MaterialApp(
          theme: temaAffinity,
          home: SchermataPartita(
            gioco: g,
            enigma: enigma,
            modo: Modo.classic,
            classica: true,
            onMossa: (p) => partita = p,
          )));
      await tester.pump();
      Future<void> parola(String w) async {
        for (final lettera in w.split('')) {
          await tester.tap(find.text(lettera).last);
          await tester.pump();
        }
        await tester.tap(find.text('Invia'));
        await tester.pump();
      }

      String anteprima(Partita p) {
        final a = p.anteprimaPremio(), b = p.anteprimaPremio(indiziInPiu: 1);
        return 'Base al prossimo tentativo\n${a.punti} → ${b.punti} punti\n${a.monete} → ${b.monete} monete';
      }

      final modello =
          Partita(enigma, g.sasd, difficolta: g.difficoltaDi(enigma));
      expect(find.text(anteprima(modello)), findsOneWidget);
      await parola('mare');
      final p = partita!;
      expect(p.risolta, isFalse);
      expect(p.tentativi.single.parola, 'mare');
      expect(find.text(anteprima(p)), findsOneWidget);
      final atteso = p.anteprimaPremio(indiziInPiu: 1);
      final saldo = g.progressi.monete;
      final primaTastiera = tester.getTopLeft(find.byType(Tastiera));
      final hint = find.text('Indizio');
      await tester.tap(hint);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tap(hint);
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(p.indiziVisibili, 2);
      await tester.pump(const Duration(milliseconds: 280));
      expect(tester.getTopLeft(find.byType(Tastiera)), primaTastiera);
      expect(find.text(enigma.indizi[1]), findsOneWidget);
      expect(find.text(enigma.indizi.first), findsNothing);
      await tester.tap(find.byTooltip('Indizi già letti'));
      await tester.pump(); await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(enigma.indizi.first), findsOneWidget);
      Navigator.pop(tester.element(find.text('Indizi già letti')));
      await tester.pump(); await tester.pump(const Duration(milliseconds: 400));
      expect(p.indiziUsati, 2);
      expect(g.progressi.monete, saldo);
      expect(find.text(anteprima(p)), findsOneWidget);
      await parola('candela');
      expect(p.risolta, isTrue);
      expect(p.tentativi.length, 2);
      expect((p.punti, p.monete), (atteso.punti, atteso.monete));
      expect(VociClassica.finale(p), isNull);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets(
      'Classica: personaggi contestuali, spazio stabile e conferme extra',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final g = await preparaGioco(tester);
    final e = g.catalogo.base.firstWhere((e) => e.parola == 'candela');
    final p = Partita(e, g.sasd);
    final voci = VociClassica();
    for (final w in ['mare', 'oceano', 'forchetta']) {
      final esito = p.prova(w);
      final c = voci.dopo(p, esito);
      expect(c?.chi, w == 'forchetta' ? Personaggio.atlas : null);
    }
    final brillante = Partita(e, g.sasd)..prova('candela');
    expect(VociClassica.finale(brillante)?.chi, Personaggio.loki);
    await tester.pumpWidget(MaterialApp(
        theme: temaAffinity,
        home: SchermataPartita(
            gioco: g, enigma: e, modo: Modo.classic, classica: true)));
    await tester.pump();
    expect(find.textContaining('NOVA ·'), findsNothing);
    Future<void> tenta(String w) async {
      tester.widget<Tastiera>(find.byType(Tastiera)).onDettata!(w);
      await tester.pump();
    }

    await tenta('fiamma');
    await tenta('mare');
    await tenta('pietra');
    await tenta('tavolo');
    expect(find.textContaining('NOVA ·'), findsOneWidget);
    final elementi = [
      find.text('Indizio'),
      find.byType(Tastiera),
      find.byTooltip('Tutte le parole usate'),
      find.text(e.indizi.first)
    ];
    final posizioni = elementi.map(tester.getTopLeft).toList();
    await tester.pump(const Duration(seconds: 9));
    expect(find.textContaining('NOVA ·'), findsNothing);
    expect(elementi.map(tester.getTopLeft), orderedEquals(posizioni));
    final saldo = g.progressi.monete;
    g.progressi.gettoni = 1;
    final gettoni = g.progressi.gettoni;
    final aiuto = find.textContaining('Chiedi un indizio a Surrexi');
    expect(aiuto, findsNothing);
    expect(g.progressi.monete, saldo);
    for (var i = 1; i < e.indizi.length; i++) {
      await tester.tap(find.text('Indizio'));
      await tester.pump();
      if (i < e.indizi.length - 1)
        await tester.pump(const Duration(milliseconds: 400));
    }
    final extra = find.textContaining('Extra').first;
    await tester.tap(extra);
    await tester.pump();
    expect(find.text('Indizio extra'), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(extra);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Indizio extra'), findsOneWidget);
    expect(find.textContaining('Guarda un video'), findsOneWidget);
    expect(find.textContaining('Usa un gettone'), findsOneWidget);
    expect(find.textContaining('monete (ne hai'), findsOneWidget);
    Navigator.of(tester.element(find.text('Indizio extra'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(g.progressi.monete, saldo);
    expect(g.progressi.gettoni, gettoni);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
  testWidgets('La prova alla cieca mostra la percentuale restituita dal server', (tester) async {
    final g = await preparaGioco(tester,server:MockClient((req) async {
      if (req.url.path.endsWith('/affinita-anteprima')) {
        expect(jsonDecode(req.body)['ipotesi'],['vetro']);
        return http.Response(jsonEncode({'risultati':[{'parola':'vetro','punteggio':57,'esatta':false}]}),200);
      }
      return http.Response('{}',200);
    }));
    g.account.token = 'sessione';
    await tester.pumpWidget(MaterialApp(theme: temaAffinity,home: RevisioneCieca(
      gioco:g,enigma:const {'id':'test','parola':'bicchiere','indizi':['Puoi riempirmi.']})));
    await tester.enterText(find.byType(TextField),'vetro');
    await tester.tap(find.text('Concludi e confronta'));
    await tester.pump();
    expect(find.text('57,00%'),findsOneWidget);
    expect(find.text('Soluzione prevista · bicchiere'),findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes:2));
  });

  testWidgets('Arena: quota confermata, rientro e diretta della finale', (tester) async {
    var iscritto = false, finale = false, addebiti = 0;
    final g = await preparaGioco(tester, server: MockClient((req) async {
      final rotta = req.url.path.split('/').last;
      final t = {'id':'t1', 'formato':'eliminazione', 'visibilita':'pubblico', 'quota':30,
        'posti':2, 'capienza':4, 'creatore':'Vega', 'montepremi':54, 'iscritto':iscritto,
        'stato':finale ? 'in_corso' : 'iscrizioni', 'iscrizioniFino':'2026-12-05T19:00:00Z',
        if (finale) 'tabellone':{'turno':2,'turni':2}};
      Map dati = {};
      if (rotta == 'tornei') dati = {'tornei':[t], 'scritture':true,
        'partite_live':[if (finale) {'id':'t1'}], 'circuito_annuale':{'ticket_settimanali':2}};
      if (rotta == 'torneo-preventivo-iscrizione') dati = {...t,'nonce':'preventivo',
        'incassato':60,'montepremiAttuale':54,'commissioneAttuale':6,'commissionePercentuale':10,
        'premiAttuali':[35,19],'montepremiMassimo':108,'minimo':4};
      if (rotta == 'torneo-unisciti') { addebiti++; iscritto = true; dati = {'ok':true}; }
      return http.Response(jsonEncode(dati),200);
    }));
    g.account.token = 'sessione';
    await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataCompetizioni(gioco:g)));
    await tester.pump(); await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('2 su 4'), findsOneWidget);
    Future<void> premi(String testo) async {
      final f = find.text(testo).last;
      await tester.ensureVisible(f); await tester.tap(f);
      await tester.pump(); await tester.pump(const Duration(milliseconds: 400));
    }
    await premi('Iscriviti');
    expect(find.text('Quote già versate · 60 monete'),findsOneWidget);
    expect(find.text('Montepremi maturato · 54 monete'),findsOneWidget);
    expect(find.text('Ripartizione attuale · 1° 35 · 2° 19'),findsOneWidget);
    expect(find.text('A posti esauriti · 108 monete'),findsOneWidget);
    expect(addebiti,0);
    await premi('Annulla');
    expect(addebiti,0);
    await premi('Iscriviti'); await premi('Iscriviti');
    expect(addebiti,1);
    expect(find.text('Rientra'), findsOneWidget);
    finale = true; iscritto = false;
    await tester.pump(const Duration(seconds: 13)); await tester.pump();
    await premi('Guarda la finale');
    expect(find.text('Partita in diretta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Quattro ticket: sigillo, conferma e posto nella finale', (tester) async {
    var ingressi = 0;
    final g = await preparaGioco(tester, server: MockClient((req) async {
      if (req.url.path.endsWith('/finale-iscriviti')) {
        ingressi++;
        return http.Response('{"iscritto":true}', 200);
      }
      return http.Response(jsonEncode({'circuito_annuale': {
        'ticket_settimanali': ingressi == 0 ? 4 : 0,
        'finale': {'id': 'finale202612', 'inizio':'2026-12-05T18:00:00Z', 'aperta':true, 'iscritto': ingressi > 0}
      }}), 200);
    }));
    g.account.token = 'sessione';
    await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataCompetizioni(gioco:g)));
    await tester.pump(); await tester.pump(const Duration(seconds:1));
    Future<void> premi(String testo) async {
      final pulsante = find.text(testo);
      await tester.ensureVisible(pulsante); await tester.tap(pulsante);
      await tester.pump(); await tester.pump(const Duration(milliseconds:450));
    }
    await premi('Scopri la finale');
    expect(ingressi,0);
    await premi('Iscriviti con 4 ticket');
    expect(ingressi,1);
    expect(find.textContaining('Sei iscritto'), findsOneWidget);
    expect(find.text('Apri la finale'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Party online: entra con codice e accendi il posto al tavolo', (tester) async {
    final s = {'codice':'12345','modo':'2v2','ioHost':false,'host':'Nova','round':-1,
      'totale':3,'esiti':[], 'giocatori':[
        {'nick':'Nova','squadra':'A','punti':0}, {'nick':'Luna','squadra':'B','io':true,'punti':0}]};
    final g = await preparaGioco(tester, server:MockClient((_) async => http.Response(jsonEncode({'stanza':s}),200)));
    g.account.token = 'sessione';
    await tester.pumpWidget(MaterialApp(theme:temaAffinity,home:SchermataPartyHub(gioco:g)));
    expect(find.text('Un telefono sul tavolo'), findsOneWidget);
    await tester.tap(find.text('Ognuno dal suo telefono'));
    await tester.pump(); await tester.pump(const Duration(milliseconds:500));
    await tester.tap(find.text('Entra con codice')); await tester.pump();
    await tester.enterText(find.byType(TextField),'12345'); await tester.tap(find.text('Entra'));
    await tester.pump(); await tester.pump(const Duration(milliseconds:400));
    expect(find.text('2/4'), findsOneWidget);
    expect(find.byTooltip('@Luna'), findsOneWidget);
    expect(find.text('Avvia la partita'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Decima Classica online: dal risultato con Loki la Home si trasforma',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late Gioco g;
    var risolta = false;
    var bestConfermato = 0.0;
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/percorso')) {
        return http.Response(jsonEncode({'solo': g.catalogo.solo, 'vittorie': risolta ? 10 : 9}), 200);
      }
      if (!req.url.path.contains('/duello-')) return http.Response('{}', req.url.path.endsWith('/io') ? 503 : 200);
      final dati = req.body.isEmpty ? {} : jsonDecode(req.body);
      if (req.url.path.endsWith('/duello-mossa') && dati['risolta'] == true)
        risolta = true;
      final duello = {
        'iniziato': true,
        'codice': '1234',
        'invitato': '',
        'vincitore': risolta ? 'alice' : '',
        'enigma': g.catalogo.base.firstWhere((e) => e.parola == 'candela').id,
        'avversario': {'nick': 'bob', 'best': 30, 'tent': 1},
        'io': {'nick': 'alice', 'best': bestConfermato, 'tent': bestConfermato == 0 ? 0 : 1},
      };
      return http.Response(jsonEncode({'ok': true, 'duello': duello}), 200);
    });
    g = await preparaGioco(tester, server: client);
    g.account.token = 'sessione-di-test';
    g.account.codice = 'TEST';
    g.account.nick = 'alice';
    await g.sincronizzaPercorso();
    await tester.pumpWidget(MaterialApp(theme: temaAffinity, home: SchermataHome(gioco: g)));
    await tester.pump();
    await tester.tap(find.byType(OrbGioca).first);
    Future<void> avanza() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    await avanza();
    expect(
        tester.widget<SchermataPartita>(find.byType(SchermataPartita)).classica,
        isTrue);
    expect(find.textContaining('Base al prossimo tentativo'), findsOneWidget);
    tester.widget<Tastiera>(find.byType(Tastiera)).onDettata!('stoppino');
    await tester.pump();
    expect(find.text('stoppino · Hai trovato una sua parte'), findsOneWidget);
    expect(find.text('Rivale in vantaggio'), findsOneWidget);
    bestConfermato = 82;
    await tester.pump(const Duration(seconds: 2)); await tester.pump();
    expect(find.text('Sei in vantaggio'), findsOneWidget);
    tester.widget<Tastiera>(find.byType(Tastiera)).onDettata!('candela');
    for (var i = 0;
        i < 30 && find.text('Hai vinto il duello').evaluate().isEmpty;
        i++) {
      // Gioco.fine registra l'esito su disco prima di chiudere la rotta.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 150));
    }
    await avanza();
    expect(risolta, isTrue);
    expect(find.text('Hai vinto il duello'), findsOneWidget);
    final pannello = find.byKey(const ValueKey('risultato-duello'));
    final dettagli = find.descendant(of: pannello, matching: find.text('Vedi dettagli'));
    await tester.ensureVisible(dettagli);
    await tester.tap(dettagli);
    await avanza();
    expect(find.text('La tua costellazione'), findsOneWidget);
    expect(find.textContaining('LOKI ·'), findsOneWidget);
    final home = find.descendant(of: pannello, matching: find.text('HOME'));
    await tester.ensureVisible(home);
    await tester.tap(home);
    await avanza();
    expect(find.byType(SchermataHome), findsOneWidget);
    expect(ModalRoute.of(tester.element(find.byType(SchermataHome)))!.isFirst, isTrue);
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('CLASSIFICATA'), findsOneWidget);
    expect(g.scenaClassificataInAttesa, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
  });
}
