import 'package:flutter/material.dart';

/// Stile «cosmico luminoso» di AFFINITY.
const kNotte = Color(0xFF0D1020);
const kNotte2 = Color(0xFF161233);
const kVela = Color(0xCC161233);
const kAzzurro = Color(0xFF4FC3F7);
const kArancio = Color(0xFFFF9E40);
const kViola = Color(0xFF9B7BFF);
const kOro = Color(0xFFE9CF93);
const kBordo = Color(0x33FFFFFF);

const kImgSfondo = 'assets/grafica/sfondo.jpg';
String kImgPersonaggio(String id, String posa) => 'assets/grafica/personaggi/${id}_$posa.png';

final temaAffinity = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: kNotte,
  colorScheme: const ColorScheme.dark(primary: kAzzurro, secondary: kArancio, surface: kNotte2),
  useMaterial3: true,
  fontFamilyFallback: const ['NotoColorEmoji'],
);

/// Colore dell'affinità: freddo (azzurro) → viola → caldo (arancio) → oro (risolto).
Color coloreAffinita(double p) {
  if (p >= 100) return kOro;
  if (p < 40) return Color.lerp(kAzzurro, kViola, p / 40)!;
  return Color.lerp(kViola, kArancio, ((p - 40) / 60).clamp(0, 1))!;
}

String formattaPct(double p) => '${p.toStringAsFixed(2).replaceAll('.', ',')}%';

/// Sfondo cosmico comune a tutte le schermate.
class Cosmo extends StatelessWidget {
  final Widget child;
  final double opacita;
  const Cosmo({super.key, required this.child, this.opacita = .7});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: kNotte,
          image: DecorationImage(image: const AssetImage(kImgSfondo), fit: BoxFit.cover, opacity: opacita),
        ),
        child: child,
      );
}
