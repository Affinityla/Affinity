import 'package:affinity/servizi/qualita_vfx.dart';
import 'package:affinity/widget/costellazione_tentativi.dart';
import 'package:affinity/widget/vfx_cosmici.dart';
import 'package:affinity/widget/portale_premio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
  testWidgets('La costellazione entra su schermi stretti e rivela solo la soluzione ricevuta', (tester) async {
    const tentativi = [Tentativo('neve', 82, 2), Tentativo('acqua', 48, 1)];
    Widget scena(String? soluzione) => MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 260,
                child: CostellazioneTentativi(migliori: tentativi, soluzione: soluzione),
              ),
            ),
          ),
        );

    await tester.pumpWidget(scena(null));
    expect(find.text('neve · 82%'), findsOneWidget);
    expect(find.text('acqua · 48%'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('ghiaccio'), findsNothing);

    await tester.pumpWidget(scena('ghiaccio'));
    expect(find.text('ghiaccio'), findsOneWidget);
    expect(find.text('?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Riduci movimento ed Eco rimuovono i nuovi effetti', (tester) async {
    Widget scena(bool riduci) => MaterialApp(home: MediaQuery(
      data: MediaQueryData(disableAnimations: riduci),
      child: const Scaffold(body: Stack(fit: StackFit.expand, children: [
        NebulosaViva(), NucleoCosmico(colore: Colors.cyan),
        ImpulsoCosmico(evento: EventoVfx.perfetto),
        PortalePremio(rarita: 'Infinity', colore: Colors.amber),
      ])),
    ));
    GraficaVfx.qualita.value = QualitaVfx.ultra;
    await tester.pumpWidget(scena(true));
    expect(find.descendant(of: find.byType(NebulosaViva), matching: find.byType(CustomPaint)), findsNothing);
    expect(find.descendant(of: find.byType(NucleoCosmico), matching: find.byType(CustomPaint)), findsNothing);
    GraficaVfx.qualita.value = QualitaVfx.eco;
    await tester.pumpWidget(scena(false));
    expect(find.descendant(of: find.byType(ImpulsoCosmico), matching: find.byType(CustomPaint)), findsNothing);
    expect(find.descendant(of: find.byType(PortalePremio), matching: find.byType(CustomPaint)), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    GraficaVfx.qualita.value = QualitaVfx.standard;
  });
}
