import 'package:affinity/servizi/qualita_vfx.dart';
import 'package:affinity/widget/vfx_cosmici.dart';
import 'package:affinity/widget/portale_premio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
