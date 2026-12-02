import 'package:affinity/tema.dart';
import 'package:affinity/widget/tastiera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('la cancellazione tenuta premuta si ferma quando termina la partita', (tester) async {
    var cancellazioni = 0;
    Widget pagina(bool attiva) => MaterialApp(theme: temaAffinity, home: Scaffold(
      body: Tastiera(attiva: attiva,
        onLettera: (_) {}, onInvio: () {},
        onCancella: () => cancellazioni++),
    ));
    await tester.pumpWidget(pagina(true));
    final gesto = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Cancella')));
    await tester.pump(const Duration(milliseconds: 650));
    expect(cancellazioni, greaterThan(1));
    await tester.pumpWidget(pagina(false));
    final prima = cancellazioni;
    await tester.pump(const Duration(seconds: 1));
    expect(cancellazioni, prima);
    await gesto.up();
  });
}
