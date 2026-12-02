import 'package:affinity/servizi/dati.dart';
import 'package:affinity/servizi/missioni.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('La Home può leggere il premio senza ritirarlo e un doppio tocco lo accredita una sola volta', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final progressi = Progressi(prefs);
    final saldo = progressi.monete;
    final ieri = DateTime.now().subtract(const Duration(days: 1));
    progressi.accessoUltimo = Progressi.giorno(ieri);
    progressi.accessoSerie = 3;

    expect(Obiettivi.accessoDiOggi(progressi), 4);
    expect(Obiettivi.accessoDiOggi(progressi), 4);
    final premi = await Future.wait([
      Obiettivi.ritiraAccesso(progressi, 4),
      Obiettivi.ritiraAccesso(progressi, 4),
    ]);
    expect(premi.map((premio) => premio.$1), [25, 0]);
    final alRientro = Progressi(prefs);
    expect(alRientro.monete, saldo + 25);
    expect(Obiettivi.accessoDiOggi(alRientro), isNull);
  });
}
