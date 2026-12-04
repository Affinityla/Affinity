import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'schermate/benvenuto.dart';
import 'schermate/home.dart';
import 'schermate/intro.dart';
import 'servizi/diagnostica.dart';
import 'servizi/dati.dart';
import 'tema.dart';
import 'widget/intro_animata.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Diagnostica.avvia();
  if (!kIsWeb) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
  runApp(const AffinityApp());
}

class AffinityApp extends StatelessWidget {
  /// Per le prove: si può passare un gioco già caricato.
  final Future<Gioco>? gioco;
  const AffinityApp({super.key, this.gioco});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Allusive',
        debugShowCheckedModeBanner: false,
        theme: temaAffinity,
        // idea 10: la modalità notte filtra tutta l'app
        builder: (c, figlio) => ValueListenableBuilder<String>(
          valueListenable: Notte.modo,
          builder: (c, _, __) {
            final gioco = Notte.attiva ? ColorFiltered(colorFilter: Notte.filtro, child: figlio!) : figlio!;
            final media = MediaQuery.of(c);
            if (!kIsWeb || media.size.width <= 430) return gioco;
            // Keep the iPhone layout on desktop; don't stretch buttons and clues.
            return ColoredBox(
              color: const Color(0xFF090B17),
              child: Center(
                child: SizedBox(
                  width: 430,
                  height: media.size.height,
                  child: MediaQuery(
                    data: media.copyWith(size: Size(430, media.size.height)),
                    child: gioco,
                  ),
                ),
              ),
            );
          },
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
  // all'avvio vero l'animazione del logo dura almeno 2,8 secondi (nei test no)
  late final Future<Gioco> _g = widget.gioco ??
      Future.wait<Object>([Gioco.carica(), Future<void>.delayed(const Duration(milliseconds: 2800)).then((_) => 0)]).then((l) => l.first as Gioco);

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
                    : const IntroAnimata(),
              ),
            ),
          );
        },
      );
}
