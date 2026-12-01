import 'package:package_info_plus/package_info_plus.dart';

/// Queste informazioni distinguono una build di prova dalla release.
const numeroAnteprima = String.fromEnvironment('AFFINITY_ANTEPRIMA');
const etichettaAnteprima = 'BETA · BUILD $numeroAnteprima';

/// Versione e numero di build del pacchetto installato sul dispositivo.
class VersioneApp {
  final String versione;
  final int build;

  const VersioneApp._(this.versione, this.build);

  String get completa => '$versione+$build';

  static final Future<VersioneApp?> installata = _leggi();

  static Future<VersioneApp?> _leggi() async {
    try {
      final info = await PackageInfo.fromPlatform().timeout(const Duration(seconds: 2));
      final build = int.tryParse(info.buildNumber);
      if (info.version.isEmpty || build == null) return null;
      return VersioneApp._(info.version, build);
    } catch (_) {
      return null;
    }
  }
}
