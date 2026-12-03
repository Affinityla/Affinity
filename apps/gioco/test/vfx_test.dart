import 'package:affinity/schermate/revisione_cieca.dart';
import 'package:affinity/widget/atlante_partita.dart';
import 'package:affinity/widget/pista_duello.dart';
import 'package:affinity/schermate/club.dart';
import 'package:affinity/servizi/dati.dart';
import 'package:affinity/tema.dart';
import 'package:affinity/servizi/qualita_vfx.dart';
import 'package:affinity/widget/costellazione_tentativi.dart';
import 'package:affinity/widget/vfx_cosmici.dart';
import 'package:affinity/widget/portale_premio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _GiocoClub extends Fake implements Gioco {
  @override
  final Progressi progressi;

  _GiocoClub(this.progressi);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('La revisione nasconde la risposta fino al confronto e restituisce la motivazione', (tester) async {
    String? motivo;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(c)=>TextButton(
      onPressed:() async { motivo = await Navigator.push<String>(c,MaterialPageRoute(builder:(_)=>
        const RevisioneCieca(enigma:{'parola':'faro','indizi':['Brillo sul mare.','Guido le navi.']}))); },
      child:const Text('Apri')))));
    await tester.tap(find.text('Apri')); await tester.pumpAndSettle();
    expect(find.textContaining('faro'), findsNothing);
    expect(find.text('Guido le navi.'),findsNothing);
    await tester.enterText(find.byType(TextField),'fanale');
    await tester.tap(find.text('Indizio successivo')); await tester.pump();
    expect(find.text('Guido le navi.'),findsOneWidget);
    await tester.tap(find.text('Concludi e confronta')); await tester.pump();
    expect(find.textContaining('faro'),findsOneWidget);
    await tester.tap(find.byTooltip('Segnala ambiguità')); await tester.pumpAndSettle();
    expect(motivo,contains('fanale')); expect(motivo,contains('faro'));
  });
  testWidgets('La pista distingue il rivale in attesa dal suo primo punteggio', (tester) async {
    Future<void> mostra(double? altro) => tester.pumpWidget(MaterialApp(home: Scaffold(
      body: PistaDuello(mio: 63.5, altro: altro, rivale: 'Rivale'))));
    await mostra(null);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('63,50%'), findsOneWidget);
    await mostra(0);
    expect(find.text('0,00%'), findsOneWidget);
    expect(find.text('Sei in vantaggio'), findsOneWidget);
    await mostra(63.5);
    expect(find.text('In parità'), findsOneWidget);
    await mostra(70);
    expect(find.text('Rivale in vantaggio'), findsOneWidget);
    final scia = find.byKey(const ValueKey(1));
    expect(scia, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await mostra(70);
    expect(find.byKey(const ValueKey(2)), findsNothing);
    await mostra(63.5);
    await mostra(70);
    expect(scia, findsNothing);
  });

  test('La svolta richiede un record distinto dalla prima parola e dalla soluzione', () {
    const parole = [Tentativo('mare', 41, 1), Tentativo('sale', 38, 2),
      Tentativo('acqua', 53, 3), Tentativo('calice', 62, 4), Tentativo('bicchiere', 100, 5)];
    expect(tappeCostellazione(parole).map((t) => t.tentativo.parola), ['mare', 'acqua', 'bicchiere']);
    expect(tappeCostellazione(parole)[1].salto, 12);
    expect(tappeCostellazione([parole.last]).single.titolo, 'Al primo colpo');
    expect(tappeCostellazione(parole.take(2).toList()).map((t) => t.titolo), ['Prima parola', 'Ultima parola']);
  });
  testWidgets('La stella migliore spiega soltanto una coppia revisionata', (tester) async {
    const parole = [Tentativo('mare',41,1), Tentativo('acqua',60,2),
      Tentativo('archetto',67,3), Tentativo('violino',100,4)];
    Widget cielo(String? frase) => MaterialApp(home:Scaffold(body:CostellazioneFinale(
      tentativi:parole, spiega:(parola) => parola == 'archetto' ? frase : null)));
    const frase = 'L’archetto sfrega le corde del violino e le fa vibrare.';
    await tester.pumpWidget(cielo(frase)); await tester.pumpAndSettle();
    await tester.tap(find.text('archetto')); await tester.pumpAndSettle();
    expect(find.text(frase), findsOneWidget);
    await tester.tap(find.text('Chiudi')); await tester.pumpAndSettle();
    await tester.pumpWidget(cielo(null)); await tester.pumpAndSettle();
    expect(find.textContaining('Il legame di'),findsNothing);
  });
  test('La cartolina produce un PNG anche con un unico tentativo', () async {
    final dati = await cartolinaPartita([100], 1, true);
    expect(dati.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final intestazione = dati.buffer.asByteData(dati.offsetInBytes, dati.lengthInBytes);
    expect(intestazione.getUint32(16), 960);
    expect(intestazione.getUint32(20), 720);
  });

  test('qualità grafica persiste e gestisce valori sconosciuti', () async {
    SharedPreferences.setMockInitialValues({GraficaVfx.chiave: 'sconosciuta'});
    final p = await SharedPreferences.getInstance();
    GraficaVfx.carica(p);
    expect(GraficaVfx.qualita.value, QualitaVfx.standard);
    await GraficaVfx.imposta(QualitaVfx.ultra);
    expect(p.getString(GraficaVfx.chiave), 'ultra');
    GraficaVfx.carica(p);
    expect(GraficaVfx.qualita.value, QualitaVfx.ultra);
    expect(GraficaVfx.particelle(QualitaVfx.eco), 0);
  });
  testWidgets('La costellazione ricostruita nel risultato conserva i posti della partita', (tester) async {
    const parole = [
      Tentativo('neve', 82, 1), Tentativo('acqua', 48, 2),
      Tentativo('vento', 60, 3), Tentativo('vetro', 50, 4),
      Tentativo('mare', 65, 5), Tentativo('ghiaccio', 100, 6),
    ];
    Widget scena(List<Tentativo> tentativi) => MaterialApp(home: Scaffold(
      body: Center(child: SizedBox(width: 260, child: RiquadroAffinita(
        diametro: 82, tentativi: tentativi, orbe: const SizedBox.square(dimension: 82),
      ))),
    ));
    for (var n = 1; n <= parole.length; n++) {
      await tester.pumpWidget(scena(parole.take(n).toList()));
    }
    final visibili = parole.where((t) => find.text(t.parola).evaluate().isNotEmpty).toList();
    expect(visibili.length, 4);
    final posti = [for (final t in visibili) tester.getTopLeft(find.text(t.parola))];
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(scena(parole));
    expect([for (final t in visibili) tester.getTopLeft(find.text(t.parola))], posti);
  });
  testWidgets('Le parole ai lati non invadono la percentuale', (tester) async {
    const simbolo = ValueKey('percentuale');
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 280,
            child: RiquadroAffinita(
              diametro: 82,
              tentativi: [
                Tentativo('ghiaccio marino', 58, 1),
                Tentativo('neve', 82, 2),
                Tentativo('brina', 90, 3),
                Tentativo('acqua', 48, 4),
              ],
              orbe: SizedBox(key: simbolo, width: 123, height: 86, child: Text('48%')),
            ),
          ),
        ),
      ),
    ));
    final centro = tester.getRect(find.byKey(simbolo));
    for (final parola in ['ghiaccio marino', 'neve', 'brina', 'acqua']) {
      expect(tester.getRect(find.text(parola)).overlaps(centro), isFalse, reason: parola);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Il quinto tentativo non sposta le stelle ancora visibili', (tester) async {
    const iniziali = [
      Tentativo('a', 90, 1),
      Tentativo('b', 60, 2),
      Tentativo('c', 35, 3),
      Tentativo('d', 75, 4),
    ];
    Widget scena(List<Tentativo> tentativi) => MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: 280, child: RiquadroAffinita(
        diametro: 82, tentativi: tentativi, orbe: const SizedBox(width: 123, height: 86),
      )))),
    );
    await tester.pumpWidget(scena(iniziali));
    final migliori = [for (final p in ['a', 'c', 'd']) tester.getTopLeft(find.text(p))];
    await tester.pumpWidget(scena([...iniziali, const Tentativo('e', 70, 5)]));
    expect(find.text('b'), findsNothing);
    expect(find.text('e'), findsOneWidget);
    expect([for (final p in ['a', 'c', 'd']) tester.getTopLeft(find.text(p))], migliori);
  });

  testWidgets('Il Club mantiene accessibili le sezioni su uno schermo stretto', (tester) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final gioco = _GiocoClub(Progressi(await SharedPreferences.getInstance()));
    await tester.pumpWidget(MaterialApp(
      theme: temaAffinity,
      home: MediaQuery(
        data: const MediaQueryData(size: Size(320, 680), disableAnimations: true),
        child: SchermataClub(gioco: gioco, prova: const {
          'club': {
            'nome': 'Le Sinapsi', 'sigla': 'SIN', 'livello': 4, 'xp': 41,
            'xpProssimo': 64, 'lega': 1, 'posizione': 3, 'punti': 1530,
            'obiettivo': 2400, 'serie': 0, 'ruolo': 'membro',
            'enigma': {'id': 'e', 'autori': ['Nova'], 'servono': 2, 'risolti': 1},
            'stelle': [{'p': 'luna'}, {'p': 'mare'}],
          },
        }),
      ),
    ));
    expect(find.text('Le Sinapsi'), findsOneWidget);
    expect(find.text('Enigma del club'), findsOneWidget);
    expect(find.text('Manca una stella'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Stella di @Nova'));
    await tester.tap(find.byTooltip('Stella di @Nova')); await tester.pump();
    expect(find.text('Stella di @Nova'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Membri'));
    await tester.pump();
    expect(find.text('Classifica interna'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Oggi'));
    await tester.pump();
    expect(find.text('Le Sinapsi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Riduci movimento ed Eco rimuovono i nuovi effetti', (tester) async {
    Widget scena(bool riduci) => MaterialApp(home: MediaQuery(
      data: MediaQueryData(disableAnimations: riduci),
      child: const Scaffold(body: Stack(fit: StackFit.expand, children: [
        NebulosaViva(), NucleoCosmico(colore: Colors.cyan),
        ImpulsoCosmico(evento: EventoVfx.perfetto),
        PortalePremio(rarita: 'Infinity', colore: Colors.amber),
        ApparizioneCosmica(child: Text('Stella')),
      ])),
    ));
    GraficaVfx.qualita.value = QualitaVfx.ultra;
    await tester.pumpWidget(scena(true));
    expect(find.descendant(of: find.byType(NebulosaViva), matching: find.byType(CustomPaint)), findsNothing);
    expect(find.descendant(of: find.byType(ApparizioneCosmica), matching: find.byType(TweenAnimationBuilder<double>)), findsNothing);
    expect(find.descendant(of: find.byType(NucleoCosmico), matching: find.byType(CustomPaint)), findsNothing);
    GraficaVfx.qualita.value = QualitaVfx.eco;
    await tester.pumpWidget(scena(false));
    expect(find.descendant(of: find.byType(ImpulsoCosmico), matching: find.byType(CustomPaint)), findsNothing);
    expect(find.descendant(of: find.byType(PortalePremio), matching: find.byType(CustomPaint)), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    GraficaVfx.qualita.value = QualitaVfx.standard;
  });
}
