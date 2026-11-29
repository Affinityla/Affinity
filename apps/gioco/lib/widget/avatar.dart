import 'package:flutter/material.dart';
import '../tema.dart';

/// Una cornice per l'avatar (estetica, nessun vantaggio di gioco).
class Cornice {
  final String id, nome;
  final List<Color> colori;
  final int prezzo;
  const Cornice(this.id, this.nome, this.colori, this.prezzo);

  static const tutte = [
    Cornice('nessuna', 'Classica', [Color(0xFFE9C88D), Color(0xFFE9C88D)], 0),
    Cornice('aurora', 'Aurora', [Color(0xFF71E1F4), Color(0xFFA28BFF)], 150),
    Cornice('brace', 'Brace', [Color(0xFFFF9E40), Color(0xFFE2463B)], 150),
    Cornice('nebulosa', 'Nebulosa', [Color(0xFFB04DFF), Color(0xFFFF6FD8)], 250),
    Cornice('smeraldo', 'Smeraldo', [Color(0xFF66E9AE), Color(0xFF1E9E75)], 250),
    Cornice('stella', 'Stella d\'oro', [Color(0xFFFFF0C7), Color(0xFFC69755), Color(0xFFFFF0C7)], 500),
    Cornice('cosmo', 'Mente cosmica', [Color(0xFF71E1F4), Color(0xFFB04DFF), Color(0xFFFF9E40), Color(0xFF71E1F4)], 900),
  ];

  static Cornice per(String id) => tutte.firstWhere((c) => c.id == id, orElse: () => tutte.first);
}

/// Un titolo da mostrare sotto il nome.
class Titolo {
  final String id, testo;
  final int prezzo;
  const Titolo(this.id, this.testo, this.prezzo);
  static const tutti = [
    Titolo('cacciatore', 'Cacciatore di parole', 120),
    Titolo('brillante', 'Mente brillante', 200),
    Titolo('cosmico', 'Esploratore cosmico', 300),
    Titolo('connessioni', 'Re delle connessioni', 450),
    Titolo('leggenda', 'Leggenda di AFFINITY', 800),
  ];
}

/// Avatar rotondo con la cornice scelta.
class AvatarCornice extends StatelessWidget {
  final String cornice;
  final double dimensione;
  const AvatarCornice({super.key, required this.cornice, this.dimensione = 64});
  @override
  Widget build(BuildContext context) {
    final c = Cornice.per(cornice);
    return Container(
      width: dimensione,
      height: dimensione,
      padding: EdgeInsets.all(dimensione * .05),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(colors: c.colori.length > 1 ? [...c.colori, c.colori.first] : [c.colori.first, c.colori.first]),
        boxShadow: [BoxShadow(color: c.colori.first.withValues(alpha: .45), blurRadius: dimensione * .18)],
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: kInchiostro, width: dimensione * .02),
          image: DecorationImage(image: AssetImage(kImgArte('avatar')), fit: BoxFit.cover),
        ),
      ),
    );
  }
}

/// Monete con l'icona dorata.
class Monete extends StatelessWidget {
  final int quante;
  final double dimensione;
  const Monete(this.quante, {super.key, this.dimensione = 15});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: dimensione * 1.15,
          height: dimensione * 1.15,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF0C7), Color(0xFFC69755)]),
          ),
          child: Icon(Icons.star_rounded, size: dimensione * .8, color: const Color(0xFF8A6A2E)),
        ),
        SizedBox(width: dimensione * .35),
        Text('$quante', style: TextStyle(color: kOro, fontWeight: FontWeight.w800, fontSize: dimensione)),
      ]);
}
