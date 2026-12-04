import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as google;
import '../servizi/account.dart' show kGoogleWebClientId;

Widget pulsanteGoogleWeb(ValueChanged<String> entra) => _GoogleWeb(entra);

class _GoogleWeb extends StatefulWidget {
  final ValueChanged<String> entra;
  const _GoogleWeb(this.entra);
  @override
  State<_GoogleWeb> createState() => _GoogleWebState();
}

class _GoogleWebState extends State<_GoogleWeb> {
  late final StreamSubscription<GoogleSignInAccount?> _accesso;
  @override
  void initState() {
    super.initState();
    final client = GoogleSignIn(clientId: kGoogleWebClientId, scopes: const ['email']);
    _accesso = client.onCurrentUserChanged.listen((account) async {
      final token = (await account?.authentication)?.idToken;
      if (mounted && token != null) widget.entra(token);
    });
  }
  @override
  void dispose() { _accesso.cancel(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Center(child: google.renderButton());
}
