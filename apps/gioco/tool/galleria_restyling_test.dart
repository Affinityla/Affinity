import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:affinity/schermate/espansioni.dart';
import 'package:affinity/widget/figura_atlante.dart';
import 'package:affinity/schermate/avventura_espansione.dart';
import 'package:affinity/schermate/progetto_avventura.dart';
import 'package:affinity/schermate/revisione_cieca.dart';
import 'package:affinity/schermate/fine.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:affinity/schermate/partita.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:affinity/tema.dart';
import 'package:affinity/servizi/dati.dart';
import 'package:affinity/servizi/disponibilita_aethra.dart';
import 'package:affinity/servizi/creazioni.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:affinity/schermate/admin.dart';
import 'package:affinity/schermate/altre_modalita.dart';
import 'package:affinity/schermate/amici.dart';
import 'package:affinity/schermate/avventura.dart';
import 'package:affinity/schermate/bacheca.dart';
import 'package:affinity/schermate/benvenuto.dart';
import 'package:affinity/schermate/categorie.dart';
import 'package:affinity/schermate/club.dart';
import 'package:affinity/schermate/competizioni_hub.dart';
import 'package:affinity/schermate/costellazione_personale.dart';
import 'package:affinity/schermate/crediti.dart';
import 'package:affinity/schermate/detective.dart';
import 'package:affinity/schermate/diario.dart';
import 'package:affinity/schermate/filo.dart';
import 'package:affinity/schermate/home.dart';
import 'package:affinity/schermate/impostazioni.dart';
import 'package:affinity/schermate/infinito.dart';
import 'package:affinity/schermate/intro.dart';
import 'package:affinity/schermate/lega.dart';
import 'package:affinity/schermate/mappa.dart';
import 'package:affinity/schermate/minigiochi.dart';
import 'package:affinity/schermate/modalita.dart';
import 'package:affinity/schermate/modalita_hub.dart';
import 'package:affinity/schermate/negozio.dart';
import 'package:affinity/schermate/online.dart';
import 'package:affinity/schermate/parla_aethra.dart';
import 'package:affinity/schermate/party.dart';
import 'package:affinity/schermate/party_hub.dart';
import 'package:affinity/schermate/posta.dart';
import 'package:affinity/schermate/profilo.dart';
import 'package:affinity/schermate/prova.dart';
import 'package:affinity/schermate/ruota.dart';
import 'package:affinity/schermate/sociale.dart';
import 'package:affinity/schermate/stagione.dart';
import 'package:affinity/schermate/stanze.dart';
import 'package:affinity/schermate/studio_vfx.dart';
import 'package:affinity/schermate/tornei_online.dart';
import 'package:affinity/schermate/tutorial.dart';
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


// Solo enigmi già gratuiti del catalogo: nessun contenuto editoriale a pagamento.
Map<String, dynamic> avventuraProva(Gioco g, int esplorate) {
  final e = g.catalogo.base.take(10).toList();
  final a = {'versione': 1, 'scena': 'osservatorio',
    'prologo': 'Dati dimostrativi · Un osservatorio silenzioso attende che le sue stelle tornino a brillare. Ogni parola ritrovata riaccende una parte del cielo.',
    'epilogo': 'Il cielo dell’osservatorio risplende di nuovo.', 'premio': 'Ricordo del cielo ritrovato',
    'capitoli': [for (var c = 0; c < 2; c++) {'titolo': c == 0 ? 'I · La porta delle stelle' : 'II · Il cielo ritrovato', 'tappe': e.skip(c * 5).take(5).map((e) => e.id).toList()}],
    'tappe': [for (var i = 0; i < e.length; i++) {'enigma': e[i].id, 'titolo': 'Scoperta ${i + 1}', 'prima': 'Una traccia attende una parola.', 'dopo': 'Una nuova luce compare nel cielo.'}]};
  return {'id': 'demo-galleria', 'titolo': 'Il cielo ritrovato', 'stato': 'bozza', 'avventura': a,
    'progresso': {'esplorate': e.take(esplorate).map((e) => e.id).toList(), 'risolte': e.take(esplorate > 0 ? esplorate - 1 : 0).map((e) => e.id).toList(), 'premio': false}};
}

Map<String, dynamic> episodioStorie(Gioco g, {bool possiede = true, bool demoGiocata = false, int lette = 5}) {
  final originale = avventuraProva(g, lette), a = originale['avventura'], e = g.catalogo.base.take(10).toList();
  return {'titolo': originale['titolo'], 'id': originale['id'], 'possiede': possiede,
    'taglia': 'medio', 'stato': possiede ? 'ritirato' : 'pronto', 'prezzoMonete': 280,
    'numeroEnigmi': 10, 'racconto': {'scena':'osservatorio', 'premio':a['premio'], 'prologo':a['prologo'],
      'capitoli':[for(final c in a['capitoli']) {'titolo': c['titolo'], 'tappe':5}]},
    'demo': {...e.first.toJson(), 'prima': 'Una debole luce arriva dalla cupola.', 'dopo': 'Una luce risponde oltre le montagne.'},
    'demoGiocata': demoGiocata, 'enigmi': [if (possiede) for (final x in e) x.toJson()],
    if (possiede) ...{'avventura': a, 'progresso': originale['progresso']}};
}

void main() {
  setUpAll(() async {
    await _font('AffinitySans', ['assets/caratteri/DMSans.ttf']);
    await _font('AffinitySerif', ['assets/caratteri/CormorantGaramond.ttf']);
    final d = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await _font('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Italic.ttf', 'Roboto-Light.ttf', 'Roboto-Black.ttf'].map((f) => '$d/$f').followedBy(['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf']).toList());
    await _font('MaterialIcons', ['$d/MaterialIcons-Regular.otf']);
    await _font('Georgia', ['/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf']);
  });


  final viste = <String, Widget Function(Gioco)>{
    'StorieRiprendi': (g) => SchermataStorie(gioco:g,catalogoProva:[episodioStorie(g)]),
    'StorieAlbumClassico': (g) {
      final p = episodioStorie(g)..remove('avventura')..remove('progresso');
      g.progressi.risolti.addAll(g.catalogo.base.take(5).map((e) => e.id));
      return EspansioniNegozio(gioco:g,storie:true,soloBiblioteca:true,catalogoProva:[p]);
    },
    'StorieCompletata': (g) => EspansioniNegozio(gioco:g,storie:true,soloBiblioteca:true,catalogoProva:[episodioStorie(g, lette:10)]),
    'StorieNuovoLettore': (g) => SchermataStorie(gioco:g,catalogoProva:[episodioStorie(g,possiede:false)]),
    'StorieBiblioteca': (g) => EspansioniNegozio(gioco:g,storie:true,soloBiblioteca:true,catalogoProva:[episodioStorie(g)]),
    'StorieDopoDemo': (g) => SchermataStorie(gioco:g,catalogoProva:[episodioStorie(g,possiede:false,demoGiocata:true)]),
    'AvventuraNarrativa': (g) => SchermataAvventuraEspansione(gioco: g, pacchetto: avventuraProva(g, 0), enigmi: g.catalogo.base.take(10).toList()),
    'AvventuraCapitoloDue': (g) => SchermataAvventuraEspansione(gioco: g, pacchetto: avventuraProva(g, 5), enigmi: g.catalogo.base.take(10).toList()),
    'AvventuraEpilogo': (g) => SchermataAvventuraEspansione(gioco: g, pacchetto: avventuraProva(g, 10), enigmi: g.catalogo.base.take(10).toList()),
    'FucinaAvventure': (g) => SchermataProgettoAvventura(gioco: g),
    'RevisioneAvventura': (g) => RevisioneAvventura(gioco: g, id: 'demo-galleria', datiProva: {
      'pacchetto': avventuraProva(g, 0), 'avventura': avventuraProva(g, 0)['avventura'],
      'enigmi': g.catalogo.base.take(10).map((e) => e.toJson()).toList(),
      'stati': {for (final e in g.catalogo.base.take(10)) e.id: 'nuovo'}}),
    'ProvaAllaCieca': (g) => const RevisioneCieca(enigma: {'parola':'bussola','indizi':['Mi consulti quando perdi la strada.','Il mio ago punta a nord.']}),
    'StoricoPistaMigliore': (g) => SchermataPartita(gioco:g,enigma:g.catalogo.base.first,modo:Modo.classic),
    'SchermataAdmin': (g) => SchermataAdmin(gioco: g ,enigmiProva: const []),
    'SchermataAltreModalita': (g) => SchermataAltreModalita(gioco: g),
    'SchermataAmici': (g) => SchermataAmici(gioco: g),
    'SchermataAvventura': (g) => SchermataAvventura(gioco: g),
    'SchermataCostellazioni': (g) => SchermataCostellazioni(gioco: g),
    'SchermataSvela': (g) => SchermataSvela(gioco: g),
    'SchermataBacheca': (g) => SchermataBacheca(gioco: g),
    'SchermataBenvenuto': (g) => SchermataBenvenuto(gioco: g),
    'SchermataCategorie': (g) => SchermataCategorie(gioco: g),
    'SchermataClub': (g) => SchermataClub(gioco: g, prova: const {
          'club': {
            'atlante': {'corrente':{'nome':'Lira','settimana':'2026-49','obiettivo':5,'giorni':{'2026-12-01':['giulia.b','andrei'],'2026-12-02':['marco_92']}},'archivio':[]},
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
            'stanza': null, 'enigma': {'id': 'x', 'giorno': '2026-12-03', 'autori': ['giulia.b'], 'risolti': 1, 'servono': 2, 'fatto': false, 'bonus': false}, 'evento': null,
            'torneo': {'attivo': false, 'classifica': []}, 'fusione': null,
            'aethra': {'motto': 'Ogni parola trovata accende una stella in più.', 'commento': ''}, 'gettoni': 74, 'acquisti': ['titolo_club'],
          },
          'classifica': [
            {'nome': 'Stelle Cadenti', 'sigla': 'STC', 'membri': 30, 'punti': 2410, 'livello': 7, 'lega': 2, 'aperto': false},
            {'nome': 'Le Sinapsi', 'sigla': 'SIN', 'membri': 3, 'punti': 1530, 'livello': 4, 'lega': 1, 'aperto': true},
          ],
        }),
    'SchermataCompetizioni': (g) => SchermataCompetizioni(gioco: g),
    'CostellazionePersonale': (g) => CostellazionePersonale(gioco: g),
    'SchermataCrediti': (g) => SchermataCrediti(),
    'SchermataDetective': (g) => SchermataDetective(gioco: g),
    'SchermataDiario': (g) => SchermataDiario(gioco: g),
    'SchermataFilo': (g) => SchermataFilo(gioco: g),
    'SchermataHome': (g) => SchermataHome(gioco: g),
    'SchermataImpostazioni': (g) => SchermataImpostazioni(gioco: g),
    'SchermataInfinito': (g) => SchermataInfinito(gioco: g),
    'SchermataIntro': (g) => SchermataIntro(gioco: g, dopo: const SizedBox()),
    'SchermataLega': (g) => SchermataLega(gioco: g),
    'SchermataMappa': (g) => SchermataMappa(gioco: g),
    'SchermataCatena': (g) => SchermataCatena(gioco: g),
    'SchermataIntruso': (g) => SchermataIntruso(gioco: g),
    'SchermataPonte': (g) => SchermataPonte(gioco: g),
    'SchermataOrdina': (g) => SchermataOrdina(gioco: g),
    'SchermataMinigiochi': (g) => SchermataMinigiochi(gioco: g),
    'SchermataContrario': (g) => SchermataContrario(gioco: g),
    'SchermataDuello': (g) => SchermataDuello(gioco: g),
    'SchermataCreaEnigma': (g) => SchermataCreaEnigma(gioco: g),
    'SchermataMieProposte': (g) => SchermataMieProposte(gioco: g),
    'SchermataParole': (g) => SchermataParole(gioco: g),
    'SchermataStorico': (g) => SchermataStorico(gioco: g),
    'SchermataModalita': (g) => SchermataModalita(gioco: g),
    'SchermataNegozio': (g) => SchermataNegozio(gioco: g),
    'SchermataClassifica': (g) => SchermataClassifica(gioco: g),
    'SchermataTorneo': (g) => SchermataTorneo(gioco: g),
    'SchermataParlaAethra': (g) => SchermataParlaAethra(gioco: g),
    'SchermataParty': (g) => SchermataParty(gioco: g),
    'SchermataPartyHub': (g) => SchermataPartyHub(gioco: g),
    'SchermataPosta': (g) => SchermataPosta(gioco: g),
    'SchermataProfilo': (g) => SchermataProfilo(gioco: g),
    'SchermataProva': (g) => SchermataProva(gioco: g),
    'SchermataRuota': (g) => SchermataRuota(gioco: g),
    'SchermataProfiloPubblico': (g) => SchermataProfiloPubblico(gioco: g, nick: 'nova'),
    'SchermataAttivita': (g) => SchermataAttivita(gioco: g),
    'SchermataStagione': (g) => SchermataStagione(gioco: g),
    'SchermataArchivio': (g) => SchermataArchivio(gioco: g),
    'SchermataStanze': (g) => SchermataStanze(gioco: g),
    'StudioVfx': (g) => StudioVfx(),
    'SchermataTorneoOnline': (g) => SchermataTorneoOnline(gioco: g, id: 'anteprima'),
    'SchermataTutorial': (g) => SchermataTutorial(gioco: g),
    'SchermataPartita': (g) => SchermataPartita(gioco:g, enigma:g.catalogo.base.first, modo:Modo.classic),
    'ParoleInPartita': (g) => SchermataPartita(gioco:g, enigma:g.catalogo.base.first, modo:Modo.classic),
    'Esito': (g) => Builder(builder: (context) => Scaffold(body: Center(
      child: TextButton(onPressed: () {
        final e = g.catalogo.base.first;
        final partita = Partita(e, g.sasd, modo: Modo.classic)..prova('mare')..prova('stoppino')..prova(e.parola);
        mostraFineGioco(context, partita, g, const Ricompensa(monete: 20));
      }, child: const Text('Mostra esito'))))),
    'ShopEspansioni': (g) => SchermataNegozio(gioco:g),
    'ShopAspetto': (g) => SchermataNegozio(gioco:g),
    'ProfiloStatistiche': (g) => SchermataProfilo(gioco:g),
    'ProfiloCollezione': (g) => SchermataProfilo(gioco:g),
    'ShopMonete': (g) => SchermataNegozio(gioco:g),
    'HomeClassica': (g) => SchermataHome(gioco:g),
    'AdminRevisione': (g) => SchermataAdmin(gioco:g,dettaglio:true,enigmiProva:const []),
  };
  for (final nome in ['ClubMembri', 'ClubAttivita', 'ClubNegozio', 'ClubClassifica', 'ClubGestione']) {
    viste[nome] = viste['SchermataClub']!;
  }
  viste['ProfiloAccount'] = viste['SchermataProfilo']!;
  viste['TuttiGliIndizi'] = viste['ParoleInPartita']!;
  viste['PartitaAvanzata'] = viste['ParoleInPartita']!;
  for (final voce in viste.entries) {
    testWidgets(voce.key, (tester) async {
      final compatta = Platform.environment['AFFINITY_SCHERMO'] == 'compatto';
      tester.view.physicalSize = compatta ? const Size(320, 690) : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dati = Directory.systemTemp.createTempSync('affinity-vista');
      addTearDown(() => dati.deleteSync(recursive: true));
      PathProviderPlatform.instance = _Percorsi(dati.path);
      SharedPreferences.setMockInitialValues({
        'affinity-percorso-ospite-solo': 10,
        'affinity-percorso-ospite-vittorie': 10,
      });
      late Gioco g;
      await tester.runAsync(() async { g = await Gioco.carica(); });
      await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: temaAffinity, home: voce.value(g)));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
      await tester.pump(const Duration(seconds: 1));
      const azioni = {
        'ClubMembri': 'Membri', 'ClubAttivita': 'Attività', 'ClubNegozio': 'Negozio',
        'ClubClassifica': 'Classifica', 'ClubGestione': 'Gestione', 'ProfiloAccount': 'Account',
        'HomeClassica': 'Classica', 'ShopAspetto': 'Aspetto', 'Esito': 'Mostra esito',
        'ShopMonete': aethraDisponibile ? 'Monete e Plus' : 'Monete', 'ProfiloStatistiche': 'Statistiche', 'ProfiloCollezione': 'Collezione'};
      if (azioni[voce.key] case final etichetta?) {
        final pulsante = voce.key == 'ShopMonete'
            ? find.widgetWithText(ChoiceChip, etichetta)
            : find.text(etichetta).first;
        if (voce.key.startsWith('Club')) {
          await tester.scrollUntilVisible(find.text(etichetta), 120,
            scrollable: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.right).first);
          await Scrollable.ensureVisible(tester.element(pulsante), alignment: .5);
          await tester.pump(const Duration(milliseconds: 300));
        } else {
          await tester.ensureVisible(pulsante);
        }
        await tester.tap(pulsante);
        if (voce.key.startsWith('Club')) {
          await tester.pump(const Duration(milliseconds: 400));
          expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, etichetta)).selected, isTrue);
        }
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
        await tester.pump(const Duration(seconds: 1));
      }
      if (voce.key == 'ShopMonete') expect(find.text('Pacchetti di monete'), findsOneWidget);
      if (voce.key == 'ShopEspansioni') {
        final album = find.text('Espansioni di Aethra');
        await tester.scrollUntilVisible(album, 180,
          scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
        await Scrollable.ensureVisible(tester.element(album), alignment: .08);
        await tester.pump(const Duration(milliseconds: 350));
      }
      if (voce.key == 'TuttiGliIndizi' || voce.key == 'PartitaAvanzata') {
        for (var n = 1; n < g.catalogo.base.first.indizi.length; n++) {
          await tester.tap(find.text('Indizio'));
          await tester.pump(const Duration(milliseconds: 350));
          await tester.tap(find.text('Sblocca'));
          await tester.pump(const Duration(milliseconds: 650));
        }
        await tester.tap(find.byTooltip('Indizi già letti'));
        await tester.pump(); await tester.pump(const Duration(milliseconds: 350));
        for (final indizio in g.catalogo.base.first.indizi) {
          expect(find.text(indizio), findsWidgets);
        }
        Navigator.pop(tester.element(find.text('Indizi già letti')));
        await tester.pump(); await tester.pump(const Duration(milliseconds: 350));

      }
      if (voce.key == 'ParoleInPartita' || voce.key == 'StoricoPistaMigliore' || voce.key == 'TuttiGliIndizi' || voce.key == 'PartitaAvanzata') {
        final parole = voce.key == 'PartitaAvanzata'
          ? ['luce', 'fuoco', 'mare', 'vento', 'sole', 'notte']
          : ['luce', 'fuoco'];
        for (final parola in parole) {
          for (final lettera in parola.split('')) {
            await tester.tap(find.text(lettera).last);
            await tester.pump();
          }
          await tester.tap(find.text('Invia').last);
          await tester.pump(const Duration(milliseconds: 600));
        }
        expect(find.byTooltip('Tutte le parole usate'), findsOneWidget);
        if (voce.key == 'StoricoPistaMigliore') {
          final pista = find.textContaining('Pista migliore ·');
          await tester.ensureVisible(pista);
          await tester.tap(pista);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 650));
          await tester.pump();
          expect(find.text('Tentativi (2)'), findsOneWidget);
        }
      }
      if (voce.key == 'Esito') {
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Prossimo enigma').hitTestable(), findsOneWidget);
        expect(find.text('Home').hitTestable(), findsOneWidget);
      }
      if (voce.key == 'TuttiGliIndizi') {
        final tastiera = find.text('Inserisci una parola…');
        final posizione = tester.getTopLeft(tastiera);
        await Scrollable.ensureVisible(tester.element(find.text(g.catalogo.base.first.indizi.last)),
          alignment: 1, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.getTopLeft(tastiera), posizione,
          reason: 'Leggere tutti gli indizi mantiene ferma la tastiera');
      }
      if (voce.key == 'StorieDopoDemo') {
        await tester.tap(find.text('Continua la storia')); await tester.pump(); await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Sblocca le altre 9 tappe · 280 monete'), findsOneWidget);
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('galleria/${compatta ? '320' : '390'}/${voce.key}.png'));
      if (voce.key == 'SchermataHome' || voce.key == 'HomeClassica') {
        expect(find.text('Aethra'), findsOneWidget);
        await tester.tap(find.text('Aethra'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(SchermataParlaAethra), findsOneWidget);
        Navigator.pop(tester.element(find.byType(SchermataParlaAethra)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }
      if (voce.key == 'SchermataHome' || voce.key == 'SchermataAltreModalita') {
        final link = find.text(voce.key == 'SchermataHome' ? 'Storie' : 'Apri Storie');
        await tester.ensureVisible(link); await tester.tap(link); await tester.pump(); await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(SchermataStorie), findsOneWidget);
        expect(find.text('Detective'), findsOneWidget); expect(find.text('Avventura'), findsOneWidget);
        await tester.ensureVisible(find.text('Espansioni')); await tester.tap(find.text('Espansioni')); await tester.pump(); await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('La mia biblioteca'), findsOneWidget);
      }
      if (['StorieCompletata', 'StorieBiblioteca', 'StorieAlbumClassico'].contains(voce.key)) {
        final mappa = tester.widget<FiguraAtlante>(find.byType(FiguraAtlante).first);
        final completa = voce.key == 'StorieCompletata';
        expect(mappa.accese.where((s) => s).length, completa ? 10 : 5);
        expect(mappa.prossima, completa ? -1 : 5);
        if (completa) expect(find.text('Completata · Rileggi'), findsOneWidget);
      }
      if (voce.key == 'Esito') expect(find.textContaining('La svolta è stata «stoppino»'), findsOneWidget);
      if (['StorieRiprendi', 'StorieBiblioteca', 'StorieAlbumClassico'].contains(voce.key)) {
        final link = find.text('Riprendi dalla tappa 6').first;
        await tester.ensureVisible(link); await tester.tap(link); await tester.pump(); await tester.pump(const Duration(milliseconds: 650));
        await tester.pump(); await tester.pump(const Duration(milliseconds: 650));
        final partita = tester.widget<SchermataPartita>(find.byType(SchermataPartita));
        expect(partita.enigma.id, g.catalogo.base[5].id);
      }
      if (voce.key == 'StorieNuovoLettore') {
        await tester.tap(find.text('Prova la prima tappa')); await tester.pump(); await tester.pump(const Duration(milliseconds: 600));
        expect(tester.widget<SchermataPartita>(find.byType(SchermataPartita)).enigma.id, g.catalogo.base.first.id);
      }
      if (voce.key == 'StorieDopoDemo') {
        await tester.tap(find.text('Torna a Storie')); await tester.pump(); await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Continua la storia'), findsOneWidget);
      }
      if (voce.key == 'AvventuraNarrativa') {
        final prima = find.widgetWithText(ListTile, '1. Scoperta 1');
        final seconda = find.widgetWithText(ListTile, '2. Scoperta 2');
        expect(tester.widget<ListTile>(prima).onTap, isNotNull);
        expect(tester.widget<ListTile>(seconda).onTap, isNull);
        await tester.tap(prima);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Una traccia attende una parola.'), findsOneWidget);
        await tester.tap(find.text('Continua'));
        await tester.pump(); await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(SchermataPartita), findsOneWidget);
        expect(tester.widget<SchermataPartita>(find.byType(SchermataPartita)).avventura, isTrue);
      }
      if (voce.key == 'FucinaAvventure') {
        await tester.ensureVisible(find.text('Crea un modello vuoto'));
        await tester.tap(find.text('Crea un modello vuoto')); await tester.pump();
        final progetto = leggiProgettoAvventura(tester.widgetList<TextField>(find.byType(TextField)).last.controller!.text);
        expect(progetto['tappe'], hasLength(10)); expect(progetto['capitoli'], hasLength(2));
      }
      if (voce.key == 'RevisioneAvventura') {
        await tester.tap(find.text('Modifica racconto, scene e ricordo')); await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Prologo'), findsOneWidget); expect(find.text('Epilogo'), findsOneWidget);
        await tester.tap(find.text('Annulla')); await tester.pump(const Duration(milliseconds: 400));
      }
      if (voce.key == 'Esito') {
        await tester.tap(find.text('Prossimo enigma'));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Mostra esito'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
    });
  }
  testWidgets('Acquisto e riapertura di Storie dallo stesso account', (tester) async {
    tester.view.physicalSize = Platform.environment['AFFINITY_SCHERMO'] == 'compatto' ? const Size(320,690) : const Size(390,844);
    tester.view.devicePixelRatio = 1; addTearDown(tester.view.reset);
    final directory = Directory.systemTemp.createTempSync('affinity-biblioteca');
    addTearDown(() => directory.deleteSync(recursive:true));
    PathProviderPlatform.instance = _Percorsi(directory.path);
    SharedPreferences.setMockInitialValues({'affinity-percorso-AFF-LETT-solo': 10});
    late Gioco g;
    int acquisti = 0;
    final client = MockClient((req) async {
      final risposta = switch (req.url.path) {
        '/api/acc/espansioni' => {'pacchetti': [episodioStorie(g,possiede:acquisti > 0,demoGiocata:true,lette:1)]},
        '/api/acc/espansione-acquista' => {'ok':true, 'saldo':{'monete':420}, 'numero':++acquisti},
        '/api/acc/io' => {'profilo':{'codice':'AFF-LETT','nick':'lettrice'}},
        _ => <String,dynamic>{},
      };
      return http.Response(jsonEncode(risposta), 200, headers:{'content-type':'application/json; charset=utf-8'});
    });
    Future<void> avvia() async {
      await tester.runAsync(() async { g = await http.runWithClient(Gioco.carica, () => client); });
      g.account.token = 'sessione-di-test'; g.account.codice = 'AFF-LETT';
      await tester.pumpWidget(MaterialApp(theme: temaAffinity,home: SchermataStorie(gioco:g)));
      await tester.pump(); await tester.pump(const Duration(milliseconds:500));
    }
    await avvia(); await tester.tap(find.text('Continua la storia')); await tester.pump(); await tester.pump(const Duration(milliseconds:400));
    await tester.tap(find.text('Sblocca le altre 9 tappe · 280 monete')); await tester.pump(); await tester.pump(const Duration(milliseconds:650));
    await tester.pump(); await tester.pump(const Duration(milliseconds:650));
    expect(acquisti,1);
    expect(tester.widget<SchermataPartita>(find.byType(SchermataPartita)).enigma.id,g.catalogo.base[1].id);
    await tester.pumpWidget(const SizedBox()); await tester.pump(const Duration(minutes:2));
    await avvia(); await tester.tap(find.text('Riprendi dalla tappa 2').first); await tester.pump(); await tester.pump(const Duration(milliseconds:650));
    await tester.pump(); await tester.pump(const Duration(milliseconds:650));
    expect(tester.widget<SchermataPartita>(find.byType(SchermataPartita)).enigma.id,g.catalogo.base[1].id);
    expect(acquisti,1); await tester.pumpWidget(const SizedBox()); await tester.pump(const Duration(minutes:2));
  });

}
