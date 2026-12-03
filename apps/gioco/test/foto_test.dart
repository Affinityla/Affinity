// Foto dell'app Allusive in formato iPhone 14 Pro Max (1290x2796).
// flutter test --update-goldens test/foto_test.dart
import 'dart:io';
import 'package:affinity/main.dart';
import 'dart:math' as math;
import 'package:affinity/schermate/admin.dart';
import 'package:affinity/schermate/filo.dart';
import 'package:affinity/schermate/mappa.dart';
import 'package:affinity/schermate/prova.dart';
import 'package:affinity/schermate/impostazioni.dart';
import 'package:affinity/schermate/diario.dart';
import 'package:affinity/schermate/detective.dart';
import 'package:affinity/schermate/lega.dart';
import 'package:affinity/schermate/amici.dart';
import 'package:affinity/schermate/stagione.dart';
import 'package:affinity/schermate/partita.dart';
import 'package:affinity/servizi/creazioni.dart';
import 'package:affinity/servizi/dati.dart';
import 'package:affinity/servizi/stagioni.dart';
import 'package:affinity/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:affinity/schermate/modalita.dart';
import 'package:affinity/schermate/online.dart';
import 'package:affinity/schermate/party.dart';
import 'package:affinity/schermate/ruota.dart';
import 'package:affinity/schermate/minigiochi.dart';
import 'package:affinity/schermate/sociale.dart';
import 'package:affinity/schermate/club.dart';
import 'package:affinity/schermate/stanze.dart';
import 'package:affinity/schermate/avventura.dart';
import 'package:affinity/schermate/tutorial.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:affinity/servizi/premi.dart';
import 'package:affinity/widget/sblocco_raro.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Percorsi extends Fake with MockPlatformInterfaceMixin implements PathProviderPlatform {
  final String d;
  _Percorsi(this.d);
  @override
  Future<String?> getApplicationSupportPath() async => d;
  @override
  Future<String?> getApplicationDocumentsPath() async => d;
  @override
  Future<String?> getTemporaryPath() async => d;
}

Future<void> _font(String famiglia, List<String> file) async {
  final l = FontLoader(famiglia);
  var n = 0;
  for (final f in file) {
    final x = File(f);
    if (x.existsSync()) {
      l.addFont(Future.value(ByteData.view(x.readAsBytesSync().buffer)));
      n++;
    }
  }
  if (n > 0) await l.load();
}

void main() {
  setUpAll(() async {
    final d = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await _font('AffinitySans', ['assets/caratteri/DMSans.ttf']);
    await _font('AffinitySerif', ['assets/caratteri/CormorantGaramond.ttf']);
    await _font('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Italic.ttf', 'Roboto-Light.ttf', 'Roboto-Black.ttf'].map((f) => '$d/$f').toList());
    await _font('MaterialIcons', ['$d/MaterialIcons-Regular.otf']);
    await _font('Georgia', ['/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf']);
  });

  testWidgets('foto del gioco', (tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    PathProviderPlatform.instance = _Percorsi(Directory.systemTemp.createTempSync('gioco').path);
    SharedPreferences.setMockInitialValues({
      'affinity-progressi-v1':
          '{"risolti":["a","b","c","d","e","f","g","h","i","j","k","l"],"punti":2650,"partite":16,"vittorie":12,"tentativi":61,"indizi":27,'
              '"perfetti":2,"serie":3,"record":5,"monete":340,"nome":"Andrei","cornice":"corona","titolo":"Mente brillante",'
              '"ritratto":"ritratto_studio_01","gettoni":4,"scudi":1,"accessoUltimo":"${Progressi.giorno(DateTime.now().subtract(const Duration(days: 1)))}","accessoSerie":3,"posseduti":["aurora","brillante","corona","ritratto_nova"],"ultime":["faro","bicchiere","ombrello","chiave","orologio","ponte","candela"]}',
    });

    Future<void> aspetta([int ms = 600]) async {
      await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
      await tester.pump(const Duration(milliseconds: 950));
    }

    Future<void> immagini() async {
      final ctx = tester.element(find.byType(Scaffold).first);
      await tester.runAsync(() async {
        await precacheImage(const AssetImage(kImgSfondo), ctx);
        for (final a in ['carte', 'avventura', 'arena', 'castello', 'neurale', 'avatar', 'passaporto', 'trofei']) {
          await precacheImage(AssetImage(kImgArte(a)), ctx);
        }
        await precacheImage(const AssetImage('assets/grafica/icona.png'), ctx);
        await precacheImage(const AssetImage('assets/studio/logo.webp'), ctx);
        for (final b in ['classica', 'party', 'impostore', 'telepatia', 'bomba', 'caos', 'finale', 'afterdark', 'infinity']) {
          await precacheImage(AssetImage('assets/studio/banner/$b.webp'), ctx);
        }
        for (var i = 1; i <= 30; i++) {
          final n = i.toString().padLeft(2, '0');
          for (final c in ['badge', 'medaglie', 'trofei', 'cornici', 'avatar']) {
            await precacheImage(AssetImage('assets/studio/$c/$n.webp'), ctx);
          }
          if (i <= 12) await precacheImage(AssetImage('assets/studio/profilo/sp$n.webp'), ctx);
        }
        for (final p in ['nova', 'atlas', 'loki', 'nyx', 'echo', 'aehtra']) {
          for (final x in ['base', 'parla', 'posa2']) {
            await precacheImage(AssetImage(kImgPersonaggio(p, x)), ctx);
          }
        }
      });
      await tester.pump();
    }

    Future<void> foto(String nome) => expectLater(find.byType(MaterialApp), matchesGoldenFile('foto/$nome.png'));

    late Gioco g;
    await tester.runAsync(() async => g = await Gioco.carica());
    await tester.pumpWidget(AffinityApp(gioco: Future.value(g)));
    await tester.pump();
    await immagini();
    await aspetta();
    await foto('00_intro');
    for (final l in 'bicchiere'.split('')) {
      await tester.tap(find.text(l).last);
      await tester.pump();
    }
    await tester.tap(find.text('Invia'));
    await tester.pump(const Duration(seconds: 1));
    await foto('00b_intro_prova');
    await tester.tap(find.text('Continua'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await aspetta();
    await foto('0_benvenuto');

    await tester.tap(find.text('Crea account').first);
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).at(1), 'andrei@esempio.it');
    await tester.enterText(find.byType(TextField).at(2), 'parolasegreta');
    await tester.enterText(find.byType(TextField).at(0), 'andrei');
    await tester.pump(const Duration(seconds: 1));
    await foto('0_crea_account');
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pump(const Duration(seconds: 1));

    await g.prefs.setInt('affinity-percorso-ospite-solo', 10);
    await g.prefs.setInt('affinity-percorso-ospite-vittorie', 10);
    await tester.tap(find.text('Entra come ospite'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await immagini();
    await aspetta();
    await foto('1_home');
    await tester.tap(find.byKey(const ValueKey('menu-home')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await foto('1a_menu');
    await tester.tap(find.text('Posta').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await foto('1a_posta');
    await tester.tap(find.text('Ritira').first);
    await tester.pump(const Duration(seconds: 1));
    await foto('1a_posta_ritirato');
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await aspetta();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await aspetta();
    await foto('1b_missioni');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await aspetta();
    await foto('1c_sezioni');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1400));
    await aspetta();

    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Shop'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await immagini();
    await aspetta();
    await foto('5_negozio');
    await tester.tap(find.text('Aspetto'));
    await aspetta();
    await tester.scrollUntilVisible(find.text('Cornici avatar'), 300, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
    await aspetta();
    await foto('5b_cornici');
    await tester.scrollUntilVisible(find.text('Cornici Studio'), 300, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -80));
    await aspetta();
    await foto('5c_cornici_studio');
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('menu-home')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Profilo').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() async {
      final ctx = tester.element(find.byType(Scaffold).last);
      for (var i = 1; i <= 6; i++) {
        await precacheImage(AssetImage('assets/grafica/medaglie/medaglia_$i.png'), ctx);
      }
    });
    await aspetta();
    await foto('6_profilo');
    await tester.ensureVisible(find.text('Collezione'));
    await tester.tap(find.text('Collezione'));
    await aspetta();
    await tester.scrollUntilVisible(find.text('Personalizza profilo'), 300, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
    await aspetta();
    await foto('6b_personalizza');
    await tester.scrollUntilVisible(find.text('badge, medaglie e trofei'), -200, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await tester.pump();
    await tester.tap(find.text('badge, medaglie e trofei'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await aspetta();
    await foto('6c_bacheca');
    await tester.tap(find.text('Trofei'));
    await tester.pump(const Duration(seconds: 1));
    await aspetta();
    await foto('6d_bacheca_trofei');
    // pacchetto Studio 6: lo sblocco raro a schermo intero
    mostraSbloccoRaro(tester.element(find.byType(Scaffold).last), premiBadge[60]);
    await tester.pump(const Duration(milliseconds: 400));
    await aspetta();
    await foto('6e_sblocco_raro');
    await tester.tapAt(const Offset(200, 200));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byIcon(Icons.arrow_back).last);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaAffinity,
      home: SchermataAdmin(
        gioco: g,
        enigmiProva: [
          {
            'id': 'aehtra-41',
            'parola': 'faro',
            'tema': 'mare',
            'rivisto': 1,
            'tornato': true,
            'voti': {'su': 2, 'giu': 5, 'inviati': 1},
            'indizi': [
              'Resta sveglio quando tutti dormono.',
              'Il mare lo conosce meglio della terra.',
              'Gira la testa senza mai muoversi.',
              'Sta in alto, dove il vento è più forte.',
              'Indica la rotta alle navi con la sua luce.'
            ],
            'storia': [
              {'indice': 2, 'prima': 'È una torre.', 'dopo': 'Gira la testa senza mai muoversi.', 'motivo': 'Troppo vago'}
            ],
            'creato': '2026-11-29T21:10:00Z'
          },
          {'id': 'aehtra-42', 'parola': 'ombrello', 'indizi': ['pioggia', 'manico', 'aprire', 'tela', 'riparo'], 'creato': '2026-11-29T21:10:00Z'},
          {
            'id': 'aehtra-43',
            'parola': 'chiave',
            'stato': 'revisione',
            'indizi': ['porta', 'serratura', 'girare', 'mazzo', 'casa'],
            'segnalati': [
              {'indice': 0, 'indizio': 'porta', 'motivo': 'Troppo facile: è il primo indizio'}
            ],
            'creato': '2026-11-29T21:11:00Z'
          },
        ],
        catalogoProva: {
          g.catalogo.base[1].id: {
            'id': g.catalogo.base[1].id,
            'parola': g.catalogo.base[1].parola,
            'stato': 'nuovo',
            'indizi': [g.catalogo.base[1].indizi[0], 'Un indizio riscritto da SUREKSI, più preciso.', ...g.catalogo.base[1].indizi.skip(2)],
            'storia': [
              {'indice': 1, 'prima': g.catalogo.base[1].indizi[1], 'dopo': 'Un indizio riscritto da SUREKSI, più preciso.', 'motivo': 'Troppo vago'}
            ],
          },
          g.catalogo.base[2].id: {'id': g.catalogo.base[2].id, 'parola': g.catalogo.base[2].parola, 'stato': 'no', 'indizi': g.catalogo.base[2].indizi},
        },
        utentiProva: [
          {'nick': 'andrei', 'admin': true, 'regali': 0, 'app': {'livello': 7, 'punti': 2650, 'monete': 340, 'parole': 12}},
          {'nick': 'giulia.b', 'regali': 1, 'app': {'livello': 3, 'punti': 980, 'monete': 210, 'parole': 5}},
          {'nick': 'marco_92', 'regali': 0, 'bloccato': true},
        ],
        segnalazioniProva: [
          {'chiave': 'sg:aehtra-41:2', 'enigma': 'aehtra-41', 'indizio': 2, 'testo': 'Gira la testa senza mai muoversi.', 'n': 4},
          {'chiave': 'sg:mare-3:0', 'enigma': 'mare-3', 'indizio': 0, 'testo': 'Ci fai il bagno d\'estate.', 'n': 1},
        ],
        pagellaProva: {
          'settimane': [
            {'settimana': '2026-46', 'creati': 30, 'approvati': 14, 'scartati': 9, 'rivisti': 6, 'attesa': 7, 'errori': 11},
            {'settimana': '2026-47', 'creati': 60, 'approvati': 35, 'scartati': 12, 'rivisti': 9, 'attesa': 13, 'errori': 14},
            {'settimana': '2026-48', 'creati': 90, 'approvati': 61, 'scartati': 11, 'rivisti': 10, 'attesa': 18, 'errori': 12},
            {'settimana': '2026-49', 'creati': 30, 'approvati': 22, 'scartati': 3, 'rivisti': 4, 'attesa': 5, 'errori': 4},
          ],
          'motivi': [
            {'motivo': 'troppo vago', 'n': 17},
            {'motivo': 'rivela la parola', 'n': 9},
            {'motivo': 'troppo facile', 'n': 6},
            {'motivo': 'italiano non corretto', 'n': 3},
          ],
          'stime': {'giuste': 23, 'totale': 41},
        },
        numeriProva: {
          'dailyOggi': 14,
          'sospettiOggi': 1,
          'parole': 212,
          'registrati': 37,
          'nuovi7': 9,
          'attivi7': 21,
          'monete': 18450,
          'giorni': [
            for (var i = 6; i >= 0; i--)
              {
                'giorno': DateTime(2026, 11, 30).subtract(Duration(days: i)).toIso8601String().substring(0, 10),
                'partite': [12, 18, 9, 25, 31, 22, 27][6 - i],
                'giocatori': [4, 6, 3, 8, 11, 7, 9][6 - i],
              }
          ],
          'difficili': [
            {'parola': 'nostalgia', 'giocate': 9, 'vinte': 2, 'indizi': 4.6},
            {'parola': 'eco', 'giocate': 7, 'vinte': 2, 'indizi': 4.1},
            {'parola': 'bussola', 'giocate': 11, 'vinte': 4, 'indizi': 3.8},
          ],
        },
      ),
    ));
    await aspetta();
    Future<void> apriAdmin(String nome, {String? gruppo}) async {
      final indietro = find.byIcon(Icons.arrow_back_rounded);
      if (Navigator.of(tester.element(indietro.first)).canPop()) {
        await tester.tap(indietro.first);
        await tester.pump();
        await aspetta();
      }
      if (gruppo != null && find.text(nome).hitTestable().evaluate().isEmpty) {
        final titolo = find.text(gruppo);
        await tester.ensureVisible(titolo);
        if (find.text(nome).evaluate().isEmpty) {
          await tester.tap(titolo);
          await tester.pump();
          await aspetta();
        }
      }
      final voce = find.text(nome);
      await tester.ensureVisible(voce);
      await tester.tap(voce);
      await tester.pump();
      await aspetta();
    }
    await apriAdmin('Enigmi');
    await foto('7_admin_enigmi');
    await apriAdmin('Catalogo');
    await foto('7a_admin_catalogo');
    await apriAdmin('Segnalati');
    await foto('7b_admin_segnalati');
    await apriAdmin('Pagella', gruppo: 'Controllo e qualità');
    await foto('7d_admin_pagella');
    await apriAdmin('Numeri', gruppo: 'Controllo e qualità');
    await foto('7c_admin_numeri');
    await apriAdmin('Giocatori e regali', gruppo: 'Community');
    await foto('8_admin_regali');

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaAffinity,
      home: SchermataProva(gioco: g, esitiProva: [true, null, null]),
    ));
    await aspetta();
    await foto('11_prova_grado');

    Future<void> schermata(Widget w, String nome) async {
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: temaAffinity, home: w));
      await aspetta();
      await foto(nome);
    }

    g.progressi.stagioneN = Stagioni.numero();
    g.progressi.stagionePS = 740;
    g.progressi.stagioneRitirati = {1, 2, 3, 4, 5};
    await schermata(SchermataStagione(gioco: g), '12_stagione');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await aspetta();
    await foto('12b_pass');
    await schermata(
        SchermataAmici(
          gioco: g,
          amiciProva: {
            'codice': 'AFF-K7QM-3XPA',
            'amici': [
              {'nick': 'giulia.b', 'livello': 5, 'elo': 1084},
              {'nick': 'marco_92', 'livello': 3, 'elo': 962},
            ]
          },
          sfideProva: {
            'sfide': [
              {'id': 'a', 'tipo': 'enigma', 'avversario': 'giulia.b', 'mio': null, 'suo': {'fatto': true}},
              {
                'id': 'b',
                'tipo': 'filo',
                'avversario': 'marco_92',
                'esito': 'vinta',
                'mio': {'percorso': '5/5 trovate, tema indovinato dopo 2', 'punti': 140},
                'suo': {'percorso': '3/5 trovate', 'punti': 60}
              },
            ]
          },
          invitiProva: {'codice': 'AFF-K7QM-3XPA', 'invitati': []},
        ),
        '13_amici');
    await tester.tap(find.text('Sfide'));
    await tester.pump(const Duration(seconds: 1));
    await aspetta();
    await foto('13b_sfide');
    await schermata(
        SchermataLega(gioco: g, prova: {
          'settimana': '2026-49',
          'fine': DateTime.now().add(const Duration(days: 5)).toIso8601String().substring(0, 10),
          'lega': 4,
          'posizione': 3,
          'premi': [150, 100, 60],
          'membri': [
            {'nick': 'nebula', 'punti': 610, 'partite': 14},
            {'nick': 'giulia.b', 'punti': 540, 'partite': 11},
            {'nick': 'andrei', 'punti': 480, 'partite': 10, 'io': true},
            {'nick': 'marco_92', 'punti': 300, 'partite': 7},
            {'nick': 'stella.v', 'punti': 120, 'partite': 3},
          ],
        }),
        '14_lega');
    await schermata(
        SchermataDetective(
          gioco: g,
          casoProva: const Caso('Il furto al museo', 'Alle due di notte, al museo di città, l\'allarme suona una volta sola. Poi silenzio.', [
            CapitoloCaso('Il custode giura di aver visto solo il riflesso di una ___ sul vetro della teca vuota.', 'candela', 'Fa luce e si consuma', [
              IndizioGiallo('Sul pavimento ci sono gocce di cera ancora tiepide.', true),
              IndizioGiallo('La finestra del secondo piano è socchiusa.', false),
            ]),
            CapitoloCaso('Sul tavolo della guardiola resta un ___ con le chiavi del museo.', 'mazzo', 'Tiene insieme più cose', [
              IndizioGiallo('Solo chi apre il museo ogni mattina conosce il codice della teca.', true),
              IndizioGiallo('Un visitatore ha chiesto informazioni sulla spada nel pomeriggio.', false),
            ]),
          ], sospettati: [Sospettato('Bruno', 'il custode'), Sospettato('Elena', 'la restauratrice'), Sospettato('Marco', 'un visitatore')],
              colpevole: 'Bruno', movente: 'Voleva vendere la spada per pagare i debiti.', moventiFalsi: ['Voleva vendicarsi del direttore.', 'Voleva restaurarla di nascosto.'],
              indizioFinale: 'Chi ha acceso una candela nel buio conosceva il codice della teca: era qualcuno che apre il museo ogni mattina.'),
        ),
        '15_detective');
    await schermata(
        SchermataDiario(gioco: g, prova: [
          {
            'quando': '2026-11-30T10:00:00Z',
            'titolo': 'La parola che nessuno trovava',
            'testo': 'Questa settimana ho capito che «nostalgia» è una parola timida: la trovano solo due giocatori su nove, '
                'e quasi sempre dopo il quarto indizio. Ho anche sbagliato: un mio indizio per «faro» era troppo vago. '
                'Me l\'avete detto, e l\'ho riscritto. Sulla mappa si sono accese undici stelle nuove.'
          },
        ]),
        '16_diario');
    await schermata(SchermataImpostazioni(gioco: g), '17_impostazioni');
    await schermata(SchermataContrario(gioco: g), '18_contrario');
    await schermata(SchermataDuello(gioco: g), '19_duello');
    await schermata(SchermataCreaEnigma(gioco: g), '20_crea');
    await schermata(SchermataParole(gioco: g), '21_parole');
    await schermata(SchermataStorico(gioco: g), '22_storico');
    await schermata(
        SchermataClassifica(gioco: g, prova: {
          'classifica': [
            {'pos': 1, 'nick': 'giulia.b', 'valore': 1340, 'io': false},
            {'pos': 2, 'nick': 'andrei', 'valore': 1210, 'io': true},
            {'pos': 3, 'nick': 'marco_92', 'valore': 1105, 'io': false},
            {'pos': 4, 'nick': 'sara', 'valore': 990, 'io': false},
          ],
          'mia': {'pos': 2, 'valore': 1210},
          'totale': 37,
        }),
        '23_classifica');
    await schermata(
        SchermataTorneo(gioco: g, prova: {
          'weekend': '2026-12-05', 'enigmi': g.catalogo.weekend.take(5).toList(),
          'attivo': true,
          'premi': [200, 120, 80],
          'mio': {'punti': 185, 'fatti': [0, 2]},
          'posizione': 2,
          'classifica': [
            {'nick': 'giulia.b', 'punti': 290, 'fatti': 3, 'io': false},
            {'nick': 'andrei', 'punti': 185, 'fatti': 2, 'io': true},
          ],
        }),
        '24_torneo');
    await schermata(SchermataParty(gioco: g), '25_party');
    await schermata(SchermataRuota(gioco: g), '26_ruota');
    await schermata(SchermataMinigiochi(gioco: g), '27_minigiochi');
    await schermata(SchermataOrdina(gioco: g), '28_ordina');
    await schermata(
        SchermataProfiloPubblico(gioco: g, nick: 'giulia.b', prova: const {
          'nick': 'giulia.b', 'livello': 14, 'elo': 1240, 'duello': 1085, 'gradoIndice': 5, 'ritratto': '', 'cornice': '', 'titolo': 'Mente brillante',
          'partite': 212, 'vittorie': 168, 'serie': 19, 'settimana': 340, 'mese': 1290, 'club': 'Le Sinapsi', 'amico': true, 'ultimo': '2026-11-30T16:00:00Z',
        }),
        '29_profilo_pubblico');
    await schermata(
        SchermataClub(gioco: g, prova: const {
          'club': {
            'nome': 'Le Sinapsi', 'sigla': 'SIN', 'stemma': {'f': 0, 's': 6, 'c1': 1, 'c2': 0}, 'motto': 'Una parola tira l\'altra',
            'annuncio': 'Stasera guerra contro Via Lattea: tutti dentro!', 'aperto': true, 'req': {'livello': 5, 'duelli': 0},
            'livello': 4, 'xp': 41, 'xpProssimo': 64, 'lega': 1, 'cassa': 420, 'boostFino': 0, 'ruolo': 'capo', 'posizione': 3,
            'punti': 1530, 'obiettivo': 2400, 'obiettivoFatto': false, 'serie': 4,
            'membri': [
              {'nick': 'giulia.b', 'punti': 640, 'sempre': 5200, 'parole': 18, 'ruolo': 'vice', 'grado': 'veterano', 'inattivo': false, 'io': false, 'ritratto': '', 'cornice': '', 'livello': 14},
              {'nick': 'andrei', 'punti': 520, 'sempre': 6100, 'parole': 15, 'ruolo': 'capo', 'grado': 'veterano', 'inattivo': false, 'io': true, 'ritratto': '', 'cornice': '', 'livello': 12},
              {'nick': 'marco_92', 'punti': 370, 'sempre': 900, 'parole': 9, 'ruolo': 'membro', 'grado': 'recluta', 'inattivo': false, 'io': false, 'ritratto': '', 'cornice': '', 'livello': 6},
            ],
            'missioni': [
              {'id': 'parole', 'testo': 'Trovate 32 parole oggi', 'obiettivo': 32, 'valore': 32, 'fatta': true},
              {'id': 'gioc', 'testo': '5 membri diversi giocano oggi', 'obiettivo': 5, 'valore': 3, 'fatta': false},
              {'id': 'partite', 'testo': 'Giocate 64 partite oggi', 'obiettivo': 64, 'valore': 40, 'fatta': false},
            ],
            'giorni': {}, 'stelle': [{'p': 'luna', 'n': 'andrei'}, {'p': 'mare', 'n': 'giulia.b'}, {'p': 'vento', 'n': 'marco_92'}],
            'diario': [{'t': '2026-12-01T09:00:00Z', 'testo': 'Missione compiuta: trovate 32 parole oggi'}],
            'onori': [{'titolo': 'Miglior risolutore', 'nick': 'giulia.b'}], 'trofei': ['100 parole trovate', '1 obiettivi raggiunti'],
            'richieste': [], 'indovinelli': [], 'donazioni': [],
            'rivale': {'nome': 'Via Lattea', 'punti': 1710, 'sigla': 'VLT'},
            'guerra': {'id': 'x', 'cerca': false, 'avversario': 'Via Lattea', 'noi': 340, 'loro': 280, 'enigmi': ['a', 'b', 'c'], 'fatti': [85, 0, 0], 'fine': 1893456000000, 'chiusa': false, 'vince': ''},
            'stanza': null, 'enigma': {'id': 'x', 'risolti': 1, 'servono': 2, 'fatto': false, 'bonus': false}, 'evento': null,
            'torneo': {'attivo': false, 'classifica': []}, 'fusione': null,
            'aethra': {'motto': 'Ogni parola trovata accende una stella in più.', 'commento': ''}, 'gettoni': 74, 'acquisti': ['titolo_club'],
          },
          'classifica': [
            {'nome': 'Stelle Cadenti', 'sigla': 'STC', 'membri': 30, 'punti': 2410, 'livello': 7, 'lega': 2, 'aperto': false},
            {'nome': 'Le Sinapsi', 'sigla': 'SIN', 'membri': 3, 'punti': 1530, 'livello': 4, 'lega': 1, 'aperto': true},
          ],
        }),
        '30_club');
    await schermata(
        SchermataStanze(gioco: g, prova: const {
          'codice': '48213', 'modo': '2v2', 'host': 'andrei', 'ioHost': true, 'round': 1, 'totale': 3, 'enigma': null, 'attesa': 4, 'resta': 124,
          'giocatori': [
            {'nick': 'andrei', 'squadra': 'A', 'punti': 1, 'io': true, 'best': 0, 'risolta': false},
            {'nick': 'giulia.b', 'squadra': 'B', 'punti': 0, 'io': false, 'best': 0, 'risolta': false},
            {'nick': 'marco_92', 'squadra': 'A', 'punti': 1, 'io': false, 'best': 0, 'risolta': false},
            {'nick': 'sara', 'squadra': 'B', 'punti': 0, 'io': false, 'best': 0, 'risolta': false},
          ],
          'esiti': [
            {'round': 0, 'A': 186, 'B': 141, 'vince': 'A', 'righe': [
              {'nick': 'andrei', 'squadra': 'A', 'valore': 112}, {'nick': 'giulia.b', 'squadra': 'B', 'valore': 78},
              {'nick': 'marco_92', 'squadra': 'A', 'valore': 74}, {'nick': 'sara', 'squadra': 'B', 'valore': 63},
            ]},
          ],
          'finito': false, 'vince': '',
        }),
        '31_stanze');
    await schermata(SchermataAvventura(gioco: g), '32_avventura');
    await schermata(SchermataCostellazioni(gioco: g), '33_costellazioni');
    await schermata(SchermataSvela(gioco: g), '34_svela');
    await schermata(SchermataTutorial(gioco: g), '35_tutorial');

    final parolePr = [for (final e in g.catalogo.base) e.parola];
    final mondo = <String, dynamic>{};
    for (var i = 0; i < parolePr.length; i++) {
      if (i % 9 == 0) {
        mondo[parolePr[i]] = {'c': 5 + i % 4, 's': true, 'chi': i % 2 == 0 ? 'andrei' : 'giulia.b', 'quando': '2026-11-29T20:00:00Z'};
      } else if (i % 13 == 0) {
        mondo[parolePr[i]] = {'c': 4};
      } else if (i % 5 == 0) {
        mondo[parolePr[i]] = {'c': 1 + i % 2};
      }
    }
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: temaAffinity,
      home: SchermataMappa(gioco: g, prova: {'soglia': 5, 'settimana': {'trovate': 63, 'obiettivo': 100}, 'parole': mondo}),
    ));
    await aspetta();
    await aspetta();
    await foto('9_mappa');

    final filo = Filo.crea(g.catalogo.base, g.temaDi, {}, rnd: math.Random(5))!;
    filo.registra(true);
    filo.registra(false);
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: temaAffinity, home: SchermataFilo(gioco: g, filo: filo)));
    await aspetta();
    await foto('10_filo');

    final candela = g.catalogo.base.firstWhere((e) => e.parola == 'candela');
    await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: temaAffinity, home: SchermataPartita(gioco: g, enigma: candela, modo: Modo.classic)));
    await immagini();
    Future<void> scrivi(String parola) async {
      for (final l in parola.split('')) {
        await tester.tap(find.text(l).last);
        await tester.pump();
      }
      await tester.tap(find.text('Invia').last);
      await aspetta(200);
    }

    await scrivi('torta');
    await scrivi('fiamma');
    await tester.tap(find.byIcon(Icons.lightbulb_outline));
    await tester.pump();
    await aspetta(200);
    await tester.tap(find.text('Sblocca'));
    await tester.pump();
    await aspetta(200);
    await scrivi('lampada');
    await tester.pump(const Duration(seconds: 1));
    await foto('2_partita');

    await scrivi('cera');
    for (final l in 'cand'.split('')) {
      await tester.tap(find.text(l).last);
      await tester.pump();
    }
    await tester.pump(const Duration(seconds: 1));
    await foto('3_scrivendo');
    for (final l in 'ela'.split('')) {
      await tester.tap(find.text(l).last);
      await tester.pump();
    }
    // Il salvataggio della partita scrive la coda di feedback su disco.
    await tester.runAsync(() => tester.tap(find.text('Invia').last));
    for (var i = 0; i < 50 && find.text('Hai trovato la parola').evaluate().isEmpty; i++) {
      await aspetta(100);
    }
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Hai trovato la parola'), findsOneWidget);
    await foto('4_trovata');
    await tester.pump(const Duration(seconds: 6));
  });
}
