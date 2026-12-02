import 'package:affinity/schermate/partita.dart';
import 'package:flutter_test/flutter_test.dart';

/// Partita a tutto schermo: su ogni iPhone indizi e tentativi devono avere almeno 96 px.
void main() {
  double fisso((double, double, double) m, bool t) =>
      24 + m.$1 * 1.05 + 8 + (t ? 22 : 0) + 17 + 6 + m.$2 + 6 + 6 + 50 + 8 + 5 * m.$3 + 16 + 8 + 50;

  // altezza libera dentro il riquadro della partita (schermo meno barre di sistema, intestazione e margini)
  const telefoni = {'iPhone SE': 577.0, 'iPhone 13 mini': 650.0, 'iPhone 14': 700.0, 'iPhone 14 Pro Max': 770.0, 'iPad': 1000.0};

  for (final t in telefoni.entries) {
    for (final conTentativi in [false, true]) {
      test('${t.key} ${conTentativi ? 'con' : 'senza'} tentativi', () {
        final m = SchermataPartita.misurePartita(t.value, conTentativi);
        expect(fisso(m, conTentativi) + 96, lessThanOrEqualTo(t.value));
      });
    }
  }

  test('sui telefoni grandi orbe e tasti restano grandi', () {
    final m = SchermataPartita.misurePartita(770, true);
    expect(m.$1, greaterThanOrEqualTo(90));
    expect(m.$3, greaterThanOrEqualTo(42));
  });
}
