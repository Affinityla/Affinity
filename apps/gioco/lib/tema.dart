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
      fontFamily: 'AffinitySerif',
      fontFamilyFallback: const ['Times New Roman', 'serif'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing.abs() > .3 ? spacing : size * spacing,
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
      TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
    },
  ),
  textSelectionTheme: const TextSelectionThemeData(cursorColor: kCiano, selectionColor: Color(0x6671E1F4), selectionHandleColor: kCiano),
  snackBarTheme: const SnackBarThemeData(backgroundColor: Color(0xFF35265C), contentTextStyle: TextStyle(color: kTesto)),
  dialogTheme: DialogThemeData(
    backgroundColor: const Color(0xFF181B30), surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: kBordoOro)),
    titleTextStyle: serif(25), contentTextStyle: const TextStyle(fontFamily: 'AffinitySans', color: kTesto, height: 1.4)),
  tooltipTheme: TooltipThemeData(decoration: BoxDecoration(color: const Color(0xFF22263D),
    borderRadius: BorderRadius.circular(8), border: Border.all(color: kBordoOro)),
    textStyle: const TextStyle(fontFamily: 'AffinitySans', color: kTesto, fontSize: 13)),
  bottomSheetTheme: const BottomSheetThemeData(backgroundColor: kPannello, surfaceTintColor: Colors.transparent),
  listTileTheme: const ListTileThemeData(iconColor: kViola, textColor: kTesto),
  progressIndicatorTheme: const ProgressIndicatorThemeData(
    color: kCiano, linearTrackColor: Color(0xFF28314D)),
  tabBarTheme: const TabBarThemeData(
    labelColor: kOroChiaro, unselectedLabelColor: kSmorto,
    indicatorColor: kCiano, dividerColor: Color(0x4471E1F4),
    labelStyle: TextStyle(fontFamily: 'AffinitySans', fontWeight: FontWeight.w800),
    unselectedLabelStyle: TextStyle(fontFamily: 'AffinitySans', fontWeight: FontWeight.w500)),
  expansionTileTheme: const ExpansionTileThemeData(
    iconColor: kCiano, collapsedIconColor: kOro, textColor: kOroChiaro,
    collapsedTextColor: kTesto, shape: Border(), collapsedShape: Border()),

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
      textStyle: const TextStyle(fontFamily: 'AffinitySans', fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: .2),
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
    hintStyle: const TextStyle(color: Color(0xFFB7B6CC)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBordoTasto)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kBordoTasto)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kCiano, width: 1.5)),
  ),
  chipTheme: const ChipThemeData(
    backgroundColor: Color(0xFF201A3D),
    selectedColor: Color(0xFF58427E),
    labelStyle: TextStyle(fontFamily: 'AffinitySans', color: kTesto, fontWeight: FontWeight.w700),
    side: BorderSide(color: kBordoTasto),
  ),
  fontFamily: 'AffinitySans',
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
  final String scena;
  final bool lettura, sfondoAnimato;
  final double opacita, intensitaNebulosa;
  final Color? accento;
  const Cosmo({super.key, required this.child, this.scena = 'affinity_universo', this.lettura = false, this.sfondoAnimato = true, this.opacita = .65, this.intensitaNebulosa = .25, this.accento});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: Stack(fit: StackFit.expand, children: [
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
        Image.asset(Aspetto.sfondo ?? kImgArte(scena), fit: BoxFit.cover,
          alignment: Alignment.topCenter),
        if (Aspetto.tema != null)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                  center: const Alignment(0, -1.1), radius: 1.25, colors: [Aspetto.tema!.withValues(alpha: .30), Aspetto.tema!.withValues(alpha: 0)]),
            ),
          ),
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [const Color(0x200B142A), Color.lerp(const Color(0x7210213B),
            const Color(0xBB11142E), opacita.clamp(0, 1).toDouble())!, const Color(0xDC090A19)],
          stops: const [0, .56, 1]))),
        if (intensitaNebulosa > 0) Opacity(opacity: intensitaNebulosa.clamp(0, 1).toDouble() * .5,
          child: const CustomPaint(painter: _Stelle())),
        if (sfondoAnimato) NebulosaViva(accento: accento),
        if (lettura) const DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0x19161131), Color(0x99110F29), Color(0x99100E21), Color(0x44131128)],
            stops: [0, .28, .73, 1]))),
        ])),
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
      border: Border.all(color: const Color(0xA6DBC7A0), width: 1.15),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: opaco
            ? const [Color(0xFF292940), Color(0xFF17192D), Color(0xFF101124)]
            : const [Color(0xFF293855), Color(0xF218213D), Color(0xFA130F29)],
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
            opacity: opaco ? .05 : .22,
            child: Image.asset(kImgArte(context.findAncestorWidgetOfExactType<Cosmo>()?.scena ?? 'affinity_universo'), fit: BoxFit.cover, alignment: Alignment.topCenter),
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
        const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Incisione()))),
        Padding(padding: padding, child: child),
      ]),
    ),
    ),
  );
}

class _Incisione extends CustomPainter {
  const _Incisione();
  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide < 36) return;
    final pen = Paint()..color = const Color(0xBAF6CF86)..style = PaintingStyle.stroke..strokeWidth = 1;
    final edge = math.min(size.width * .24, 80.0);
    for (final right in [false, true]) {
      canvas.save();
      if (right) { canvas.translate(size.width, size.height); canvas.rotate(math.pi); }
      canvas.drawPath(Path()..moveTo(6, 25)..lineTo(6, 16)..lineTo(16, 6)..lineTo(37, 6), pen);
      canvas.drawPath(Path()..moveTo(10, 12)..lineTo(13, 9)..lineTo(16, 12)..lineTo(13, 15)..close(), pen);
      final node = Offset(edge, 6);
      canvas.drawLine(const Offset(37, 6), node, pen);
      canvas.drawCircle(node, 2, Paint()..color = kCiano);
      canvas.restore();
    }
  }
  @override
  bool shouldRepaint(_Incisione oldDelegate) => false;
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
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE6A6), Color(0xFFF4C376), Color(0xFFDAA065)]),
                boxShadow: const [BoxShadow(color: Color(0x40D7A663), blurRadius: 13, offset: Offset(0, 4))],
              ),
              child: Center(
                child: Text(testo,
                    style: TextStyle(color: const Color(0xFF23172A), fontFamily: 'AffinitySans', letterSpacing: .2, fontWeight: FontWeight.w800, fontSize: dimensione)),
              ),
            ),
          ),
        ),
      );
}

/// Una montatura in smalto per i glifi dei comandi e degli stati di pagina.
class IconaAffinity extends StatelessWidget {
  final IconData icona;
  final Color colore;
  final double lato;
  const IconaAffinity(this.icona, {super.key,this.colore=kOroChiaro,this.lato=26});
  @override
  Widget build(BuildContext context) => Container(
    width:lato,height:lato,alignment:Alignment.center,
    decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:kBordoOro),
      gradient:const RadialGradient(center:Alignment.topLeft,radius:1.6,
        colors:[Color(0xFF425A7A),Color(0xFF241E43),kInchiostro])),
    child:Icon(icona,size:lato*.74,color:colore));
}

class MedagliaPodio extends StatelessWidget {
  final int posto;
  final double lato;
  const MedagliaPodio(this.posto,{super.key,this.lato=30});
  @override
  Widget build(BuildContext context) {
    final metallo = const ['oro','argento','bronzo'][posto-1];
    return Image.asset('assets/grafica/medaglie/medaglia_stagione_$metallo.webp',
        width:lato,height:lato,semanticLabel:'$posto° posto');
  }
}

/// Pulsante secondario: viola scuro con bordo, come «Indizio · Rivela · Salta» nel web.
class PulsanteScuro extends StatelessWidget {
  final IconData icona;
  final String testo;
  final VoidCallback? onTap;
  final bool evidenziato;
  final String? dettaglio;
  const PulsanteScuro({super.key, required this.icona, required this.testo, this.onTap, this.evidenziato = false, this.dettaglio});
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
                gradient: const LinearGradient(colors: [Color(0xFF236580), Color(0xFF353060)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: evidenziato ? kOro : const Color(0xFF4E4392), width: evidenziato ? 1.5 : 1),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                IconaAffinity(icona,colore:evidenziato ? kOroChiaro : kCiano,lato:24),
                const SizedBox(height: 3),
                Text(testo,
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600, color: evidenziato ? kOroChiaro : const Color(0xFFD7D0F5))),
                if (dettaglio != null)
                  Text(dettaglio!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, height: 1.15, color: kTesto)),
              ]),
            ),
          ),
        ),
      );
}

class TitoloIllustrato extends StatelessWidget {
  final String titolo, arte;
  const TitoloIllustrato(this.titolo, {super.key, required this.arte});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 60),
    margin: const EdgeInsets.only(top: 14, bottom: 8),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
      border: Border.all(color: kBordoOro), color: kInchiostro),
    child: Stack(alignment: Alignment.centerLeft, children: [
      Positioned.fill(child: Image.asset(kImgArte(arte), fit: BoxFit.cover, alignment: const Alignment(.45, -.25))),
      const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFA11132D), Color(0xDF1D1835), Color(0x3311132D)],
          stops: [0, .48, 1])))),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        child: Text(titolo, style: serif(20, spacing: .025))),
    ]),
  );
}

/// Fascia illustrata con una zona di contrasto costante sotto i comandi.
class TestataScena extends StatelessWidget {
  final String arte;
  final Widget child;
  const TestataScena({super.key, required this.arte, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 65),
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: const Color(0xAAAC8C61)),
      image: DecorationImage(image: AssetImage(kImgArte(arte)), fit: BoxFit.cover,
        alignment: const Alignment(.55, -.2))),
    child: DecoratedBox(decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(11),
      gradient: const LinearGradient(colors: [Color(0xF3111225), Color(0xD014172A), Color(0xA5181428)])),
      child: child),
  );
}

/// Un messaggio unico per accesso, attesa o raccolte ancora vuote.
class MessaggioScena extends StatelessWidget {
  final Widget child;
  final IconData icona;
  const MessaggioScena({super.key, required this.child, this.icona = Icons.auto_stories_outlined});
  @override
  Widget build(BuildContext context) => Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 450),
    child: Pannello(opaco: true, margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(children: [
        ExcludeSemantics(child: IconaAffinity(icona,lato:30)),
        const SizedBox(width: 14), Expanded(child: child),
      ]))));
}

class ErroreCaricamento extends StatelessWidget {
  final String messaggio;
  final VoidCallback riprova;
  const ErroreCaricamento(this.messaggio, {super.key, required this.riprova});

  @override
  Widget build(BuildContext context) => MessaggioScena(
    icona: Icons.cloud_off_outlined,
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(messaggio, style: const TextStyle(color: kTesto)),
      TextButton.icon(onPressed: riprova, icon: const Icon(Icons.refresh), label: const Text('Riprova')),
    ]),
  );
}

(String, Color) temperaturaAffinita(double p) => switch (p) {
        >= 90 => ('Bollente!', const Color(0xFFFF5A3C)),
        >= 75 => ('Caldissimo', const Color(0xFFFF8A3C)),
        >= 60 => ('Caldo', const Color(0xFFFFB347)),
        >= 45 => ('Fuocherello', const Color(0xFFF6C76C)),
        >= 25 => ('Fresco', const Color(0xFF9FD8F0)),
        _ => ('Freddo', const Color(0xFF71C8F4)),
      };
