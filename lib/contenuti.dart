import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'server.dart';

/// Tiene aggiornati i file dell'app (rete, modelli, dati) scaricandoli dal server
/// e sostituendo quelli vecchi. Se la rete manca o un file è rovinato, resta il precedente.
class Contenuti {
  /// Controlla il server e scarica i file nuovi. Restituisce quanti ne ha sostituiti.
  static Future<int> aggiorna() async {
    try {
      final p = await SharedPreferences.getInstance();
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}/contenuti');
      await dir.create(recursive: true);
      final r = await http
          .get(Uri.parse('${Server.base}/contenuti/manifest.json'))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return 0;
      final m = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      var sostituiti = 0;
      for (final f in (m['file'] as List).cast<Map<String, dynamic>>()) {
        final nome = f['nome'] as String;
        final hash = f['sha256'] as String;
        if (nome.contains('/') || nome.contains('..')) continue;
        final dest = File('${dir.path}/$nome');
        if (p.getString('h:$nome') == hash && await dest.exists()) continue;
        final x = await http
            .get(Uri.parse('${Server.base}/contenuti/$nome'))
            .timeout(const Duration(seconds: 120));
        if (x.statusCode != 200) continue;
        if (sha256.convert(x.bodyBytes).toString() != hash) continue;
        final tmp = File('${dest.path}.tmp');
        await tmp.writeAsBytes(x.bodyBytes, flush: true);
        await tmp.rename(dest.path);
        await p.setString('h:$nome', hash);
        sostituiti++;
      }
      return sostituiti;
    } catch (_) {
      return 0;
    }
  }

  /// Restituisce un file scaricato, se c'è.
  static Future<File?> file(String nome) async {
    final base = await getApplicationSupportDirectory();
    final f = File('${base.path}/contenuti/$nome');
    return await f.exists() ? f : null;
  }
}
