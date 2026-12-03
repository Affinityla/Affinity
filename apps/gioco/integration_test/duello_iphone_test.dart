import 'package:integration_test/integration_test.dart';
import '../test/duello_iphone_test.dart' show proveDuello;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  proveDuello(suDispositivo: true);
}
