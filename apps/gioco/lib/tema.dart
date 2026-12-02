import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'widget/vfx_cosmici.dart';

/// Stile del gioco web AFFINITY «Costellazione», ripreso tale e quale.
const kInchiostro = Color(0xFF09091A);
const kPannello = Color(0xFF221946);
const kOro = Color(0xFFE9C88D);
const kOroChiaro = Color(0xFFFFF0C7);
const kOroTitolo = Color(0xFFFFEFC9);
const kSmorto = Color(0xFFC0BBDA);
const kCiano = Color(0xFF71E1F4);
const kViola = Color(0xFFA28BFF);
const kTesto = Color(0xFFF8F3FF);
const kBordoOro = Color(0x99B68B57);
const kBordoTasto = Color(0x808E6E9A);

// compatibilità con i nomi usati nelle altre schermate
const kNotte = kInchiostro;
const kAzzurro = kCiano;
const kArancio = Color(0xFFF6C76C);

const kImgSfondo = 'assets/grafica/arte/orizzonte.webp';
const kImgNebulosa = 'assets/grafica/sfondi/sfondo_nebulosa.jpg';

DecorationImage immagineNebulosa({Color tinta = const Color(0x921C1542)}) => DecorationImage(
      image: const AssetImage(kImgNebulosa),
      fit: BoxFit.cover,
      colorFilter: ColorFilter.mode(tinta, BlendMode.srcATop),
    );

/// Idea 10: modalità notte — colori più caldi e più scuri, meno luce blu. «auto» = dalle 22 alle 7.
class Notte {
  static final modo = ValueNotifier<String>('spenta');
  static SharedPreferences? _p;
  static void carica(SharedPreferences p) {
    _p = p;
    modo.value = p.getString('affinity-notte') ?? 'spenta';
  }

  static Future<void> imposta(String m) async {
    modo.value = m;
    await _p?.setString('affinity-notte', m);
  }

  static bool get attiva {
    if (modo.value == 'accesa') return true;
    if (modo.value != 'auto') return false;
    final h = DateTime.now().hour;
    return h >= 22 || h < 7;
  }

  /// Toglie gran parte del blu e abbassa un po' la luce.
  static const filtro = ColorFilter.matrix([
    .92, 0, 0, 0, 0, //
    0, .78, 0, 0, 0, //
    0, 0, .52, 0, 0, //
    0, 0, 0, 1, 0,
  ]);
}

/// Aspetto scelto nel negozio: la trama dell'orbe e lo sfondo di tutte le schermate.
class Aspetto {
  static String orbe = kImgSfondo;
  static String? sfondo;

  /// Tema (Studio 6): una luce del colore scelto sopra il cosmo. Sfera: il colore dell'orbe Gioca.
  static Color? tema, sfera;
}
String kImgArte(String nome) => 'assets/grafica/arte/$nome.webp';
String kImgPersonaggio(String id, String posa) => 'assets/grafica/personaggi/${id}_$posa.png';

/// Titoli in Georgia, come nel web (su Android ripiega su un serif).
TextStyle serif(double size, {Color color = kOroTitolo, double spacing = .06, FontWeight weight = FontWeight.w600}) => TextStyle(
      fontFamily: 'Georgia',
      fontFamilyFallback: const ['Times New Roman', 'serif'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: size * spacing,
      shadows: const [Shadow(color: Color(0x885B46A4), blurRadius: 8, offset: Offset(0, 2))],
    );

final temaAffinity = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: kInchiostro,
  colorScheme: const ColorScheme.dark(primary: kOro, secondary: kViola, surface: kPannello),
  useMaterial3: true,
  dividerTheme: const DividerThemeData(color: Color(0x668D79C8), thickness: 1),
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {
      TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
    },
  ),
  textSelectionTheme: const TextSelectionThemeData(cursorColor: kCiano, selectionColor: Color(0x6671E1F4), selectionHandleColor: kCiano),
  snackBarTheme: const SnackBarThemeData(backgroundColor: Color(0xFF35265C), contentTextStyle: TextStyle(color: kTesto)),
  dialogTheme: const DialogThemeData(backgroundColor: kPannello, surfaceTintColor: Colors.transparent),
  bottomSheetTheme: const BottomSheetThemeData(backgroundColor: kPannello, surfaceTintColor: Colors.transparent),
  listTileTheme: const ListTileThemeData(iconColor: kViola, textColor: kTesto),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.transparent,
    foregroundColor: kOroChiaro,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    iconTheme: IconThemeData(color: kOroChiaro),
    actionsIconTheme: IconThemeData(color: kOroChiaro),
  ),
  cardTheme: CardThemeData(
    color: Color(0xFF211B43),
    surfaceTintColor: Colors.transparent,
    elevation: 6,
    shadowColor: Color(0x553F83C8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(17)),
      side: BorderSide(color: Color(0x777D6DB2)),
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: Color(0xFFFFD98A),
      foregroundColor: Color(0xFF21132A),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(15))),
      side: const BorderSide(color: Color(0xFFFFEEC0), width: 1),
      textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: .2),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: kOroChiaro,
      side: const BorderSide(color: Color(0xB8D7B978)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: kCiano,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: const Color(0xAA17132F),
    labelStyle: const TextStyle(color: kSmorto),
    hintStyle: const TextStyle(color: Color(0xFF8F89AC)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBordoTasto)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBordoTasto)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kCiano, width: 1.5)),
  ),
  choiceChipTheme: const ChoiceChipThemeData(
    backgroundColor: Color(0xFF201A3D),
    selectedColor: Color(0xFF58427E),
    labelStyle: TextStyle(color: kTesto, fontWeight: FontWeight.w700),
    side: BorderSide(color: kBordoTasto),
  ),
  fontFamilyFallback: const ['NotoColorEmoji'],
  textTheme: const TextTheme().apply(bodyColor: kTesto, displayColor: kTesto),
);

/// Colore dell'affinità come nel web: viola freddo → oro caldo → verde-oro a 100.
Color coloreAffinita(double p) {
  if (p >= 100) return const Color(0xFF66E9AE);
  if (p >= 75) return const Color(0xFFF6C76C);
  if (p >= 40) return const Color(0xFFAD96FC);
  return const Color(0xFF7582AC);
}

String formattaPct(double p) => '${p.toStringAsFixed(2).replaceAll('.', ',')}%';

/// Sfondo: cielo stellato con bagliori viola e l'orizzonte luminoso in basso.
class Cosmo extends StatelessWidget {
  final Widget child;
  final double opacita, intensitaNebulosa;
  final Color? accento;
  const Cosmo({super.key, required this.child, this.opacita = .65, this.intensitaNebulosa = .25, this.accento});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF11173C), Color(0xFF231643), kInchiostro],
              stops: [0, .55, 1],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: Alignment(.72, -.6), radius: .9, colors: [Color(0x88473C9C), Color(0x00473C9C)]),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(center: Alignment(-.76, .06), radius: .8, colors: [Color(0x774C257F), Color(0x004C257F)]),
          ),
        ),
        if (Aspetto.tema != null)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                  center: const Alignment(0, -1.1), radius: 1.25, colors: [Aspetto.tema!.withValues(alpha: .30), Aspetto.tema!.withValues(alpha: 0)]),
            ),
          ),
        if (Aspetto.sfondo != null)
          Opacity(opacity: .55, child: Image.asset(Aspetto.sfondo!, fit: BoxFit.cover, alignment: Alignment.bottomCenter))
        else if (intensitaNebulosa > 0)
          Opacity(opacity: intensitaNebulosa, child: Image.asset(kImgNebulosa, fit: BoxFit.cover, alignment: Alignment.center)),
        if (Aspetto.sfondo == null)
          Opacity(opacity: .38, child: Image.asset('assets/grafica/arte/affinity_universo.webp', fit: BoxFit.cover, alignment: Alignment.center)),
        const CustomPaint(painter: _Stelle()),
        if (Aspetto.sfondo == null)
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: MediaQuery.of(context).size.height * .22,
          child: Opacity(
            opacity: opacita,
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.white],
                stops: [0, .55],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: Image.asset(kImgSfondo, fit: BoxFit.cover, alignment: Alignment.bottomCenter),
            ),
          ),
        ),
        NebulosaViva(accento: accento),
        child,
      ]);
}

class _Stelle extends CustomPainter {
  const _Stelle();
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 140; i++) {
      final x = r.nextDouble() * size.width, y = r.nextDouble() * size.height;
      final a = .25 + r.nextDouble() * .6;
      p.color = Color.fromRGBO(220, 215, 255, a);
      canvas.drawCircle(Offset(x, y), r.nextDouble() < .1 ? 1.4 : .7, p);
    }
    // qualche linea di costellazione, come nel web
    p
      ..color = const Color(0x22B9B2DF)
      ..strokeWidth = .7;
    final punti = [for (var i = 0; i < 10; i++) Offset(r.nextDouble() * size.width, r.nextDouble() * size.height * .45)];
    for (var i = 0; i < punti.length - 1; i += 2) {
      canvas.drawLine(punti[i], punti[i + 1], p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pannello del web: sfumatura scura, bordo oro sottile e riflesso dorato in alto.
class Pannello extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final double raggio;
  final bool opaco;
  const Pannello({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.margin = EdgeInsets.zero, this.raggio = 16, this.opaco = false});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .965, end: 1),
    duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : const Duration(milliseconds: 420),
    curve: Curves.easeOutBack,
    builder: (context, scala, child) => Transform.scale(scale: scala, child: child),
    child: Container(
    margin: margin,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(raggio),
      border: Border.all(color: const Color(0xB8E3C47C), width: 1.15),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: opaco
            ? const [Color(0xFF30265C), Color(0xFF201B42), Color(0xFF171633)]
            : const [Color(0xF32D2458), Color(0xF3211B43), Color(0xF3171633)],
        stops: const [0, .56, 1],
      ),
      boxShadow: const [
        BoxShadow(color: Color(0x552F83CB), blurRadius: 22, spreadRadius: 1, offset: Offset(0, 7)),
        BoxShadow(color: Color(0x40000000), blurRadius: 28, offset: Offset(0, 11)),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(raggio),
      child: Stack(children: [
        Positioned.fill(
          child: Opacity(
            opacity: opaco ? .30 : .24,
            child: Image.asset('assets/grafica/arte/affinity_universo.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0x66312464),
                  const Color(0x35130E2D),
                  const Color(0x77120F2A),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              margin: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(raggio - 4),
                border: Border.all(color: const Color(0x35FFF0C7), width: .8),
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 18,
          right: 18,
          child: FractionallySizedBox(
            widthFactor: .82,
            child: Container(
              height: 1.2,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0x00FFF1C8), Color(0xFFFFE7A8), Color(0x00FFF1C8)]),
              ),
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 10,
          child: IgnorePointer(
            child: Icon(Icons.auto_awesome_rounded, size: 11, color: kOroChiaro.withValues(alpha: .56)),
          ),
        ),
        Padding(padding: padding, child: child),
      ]),
    ),
    ),
  );
}

/// Pulsante principale dorato del web.
class PulsanteOro extends StatelessWidget {
  final String testo;
  final VoidCallback? onTap;
  final double altezza;
  final double dimensione;
  const PulsanteOro(this.testo, {super.key, this.onTap, this.altezza = 50, this.dimensione = 18});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .5 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Ink(
              height: altezza,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFFDF9A)),
                gradient: const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF1C0), Color(0xFFE6A548)]),
                boxShadow: const [BoxShadow(color: Color(0x40D7A663), blurRadius: 13, offset: Offset(0, 4))],
              ),
              child: Center(
                child: Text(testo,
                    style: TextStyle(color: const Color(0xFF21132A), fontWeight: FontWeight.w800, fontSize: dimensione)),
              ),
            ),
          ),
        ),
      );
}

/// Pulsante secondario: viola scuro con bordo, come «Indizio · Rivela · Salta» nel web.
class PulsanteScuro extends StatelessWidget {
  final IconData icona;
  final String testo;
  final VoidCallback? onTap;
  final bool evidenziato;
  const PulsanteScuro({super.key, required this.icona, required this.testo, this.onTap, this.evidenziato = false});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? .45 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Ink(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF4A378A), Color(0xFF282052)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: evidenziato ? kOro : const Color(0xFF4E4392), width: evidenziato ? 1.5 : 1),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icona, color: evidenziato ? kOroChiaro : const Color(0xFFD7D0F5), size: 22),
                const SizedBox(height: 3),
                Text(testo,
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600, color: evidenziato ? kOroChiaro : const Color(0xFFD7D0F5))),
              ]),
            ),
          ),
        ),
      );
}
