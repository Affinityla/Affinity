import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Simbolo e logotipo conservano i tracciati a ogni dimensione.
class MarchioAffinity extends StatelessWidget {
  final double altezza;
  final bool scritta;
  const MarchioAffinity({super.key, required this.altezza, this.scritta = false});

  @override
  Widget build(BuildContext context) {
    final chiaro = Theme.of(context).brightness == Brightness.light;
    final nome = scritta ? 'allusive' : 'segno';
    return SvgPicture.asset(
      'assets/grafica/marchio/$nome${chiaro ? '_inchiostro' : ''}.svg',
      height: altezza, fit: BoxFit.contain, alignment: Alignment.centerLeft,
      semanticsLabel: 'Allusive',
    );
  }
}
