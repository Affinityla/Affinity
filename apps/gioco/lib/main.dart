import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'schermate/benvenuto.dart';
import 'schermate/home.dart';
import 'schermate/intro.dart';
import 'servizi/dati.dart';
import 'tema.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const AffinityApp());
}

class AffinityApp extends StatelessWidget {
  /// Per le prove: si può passare un gioco già caricato.
  final Future<Gioco>? gioco;
  const AffinityApp({super.key, this.gioco});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AFFINITY',
        debugShowCheckedModeBanner: false,
        theme: temaAffinity,
        // idea 10: la modalità notte filtra tutta l'app
        builder: (c, figlio) => ValueListenableBuilder<String>(
          valueListenable: Notte.modo,
          builder: (c, _, __) => Notte.attiva ? ColorFiltered(colorFilter: Notte.filtro, child: figlio!) : figlio!,
        ),
        home: _Avvio(gioco: gioco),
      );
}

/// Carica dati e percentuali (un secondo circa), poi apre la home
/// (o il benvenuto con «Crea account · Entra · Ospite» se non hai fatto l'accesso).
class _Avvio extends StatefulWidget {
  final Future<Gioco>? gioco;
  const _Avvio({this.gioco});
  @override
  State<_Avvio> createState() => _AvvioState();
}

class _AvvioState extends State<_Avvio> {
  late final Future<Gioco> _g = widget.gioco ?? Gioco.carica();

  @override
  Widget build(BuildContext context) => FutureBuilder<Gioco>(
        future: _g,
        builder: (c, s) {
          if (s.hasData) {
            final g = s.data!;
            final Widget dopo = g.account.registrato ? SchermataHome(gioco: g) : SchermataBenvenuto(gioco: g);
            if (SchermataIntro.daMostrare(g)) return SchermataIntro(gioco: g, dopo: dopo);
            return dopo;
          }
          return Scaffold(
            body: Cosmo(
              child: Center(
                child: s.hasError
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('Non riesco ad aprire il gioco:\n${s.error}', textAlign: TextAlign.center),
                      )
                    : const Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('AFFINITY', style: TextStyle(fontSize: 40, letterSpacing: 10, color: kOro, fontWeight: FontWeight.w300)),
                        SizedBox(height: 20),
                        SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2, color: kAzzurro)),
                      ]),
              ),
            ),
          );
        },
      );
}
