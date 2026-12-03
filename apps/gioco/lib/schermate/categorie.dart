import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/diagnostica.dart';
import '../servizi/categorie.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'partita.dart';

/// Gioca per categoria (1/12/2026): Geografia, Storia… e dentro le sottocategorie
/// (Fiumi, Antico Egitto…). Le sottocategorie ancora senza enigmi si vedono «in arrivo»:
/// le riempie Surrexi.
class SchermataCategorie extends StatefulWidget {
  final Gioco gioco;
  const SchermataCategorie({super.key, required this.gioco});
  @override
  State<SchermataCategorie> createState() => _SchermataCategorieState();
}

class _SchermataCategorieState extends State<SchermataCategorie> {
  Gioco get g => widget.gioco;
  String? _aperta;

  Future<void> _gioca(String categoria, [String? sottocategoria]) async {
    Diagnostica.usa('categoria');
    final titolo = (sottocategoria ?? categoria).toUpperCase();
    var prossimo = true;
    while (prossimo && mounted) {
      final e = g.enigmaPerTe(categoria: categoria, sottocategoria: sottocategoria);
      if (!g.categorie.corrisponde(e, categoria, sottocategoria)) break;
      final r = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: titolo),
      ));
      prossimo = r == true;
      if (mounted) setState(() {});
    }
  }

  void _sorprendimi() {
    final piene = [for (final c in g.categorie.tassonomia.keys) if (g.quantiIn(c).$1 > 0) c];
    if (piene.isEmpty) return;
    _gioca(piene[math.Random().nextInt(piene.length)]);
  }

  @override
  Widget build(BuildContext context) {
    final cat = g.categorie.tassonomia;
    return Scaffold(
      body: Cosmo(scena: 'atlante', 
        accento: kCiano,
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
            TestataScena(arte: 'atlante', child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
              Expanded(child: Text('Categorie', style: serif(24))),
            ])),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text('Scegli un argomento: gli enigmi arrivano solo da lì, sempre al tuo livello.', style: TextStyle(color: kSmorto, fontSize: 13.5)),
            ),
            PulsanteOro('Sorprendimi', altezza: 46, dimensione: 16, onTap: _sorprendimi),
            const SizedBox(height: 14),
            for (final c in cat.keys) _categoria(c, cat[c]!),
          ]),
        ),
      ),
    );
  }

  Widget _categoria(String c, List<String> subs) {
    final (tot, liberi) = g.quantiIn(c);
    final aperta = _aperta == c;
    return Pannello(
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.zero,
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _aperta = aperta ? null : c),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(children: [
              Icon(Categorie.icona(c), color: kOro, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c, style: serif(17)),
                  Text(tot == 0 ? 'in arrivo' : '$tot enigmi · $liberi da risolvere', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                ]),
              ),
              Icon(aperta ? Icons.expand_less : Icons.expand_more, color: kOroChiaro),
            ]),
          ),
        ),
        if (aperta) ...[
          const Divider(height: 1, color: Color(0x33D5AF6A)),
          if (tot > 0) _riga('Tutta la categoria', tot, liberi, () => _gioca(c), forte: true),
          for (final s in subs)
            () {
              final (t, l) = g.quantiIn(c, s);
              return _riga(s, t, l, t == 0 ? null : () => _gioca(c, s));
            }(),
          const SizedBox(height: 6),
        ],
      ]),
    );
  }

  Widget _riga(String nome, int tot, int liberi, VoidCallback? onTap, {bool forte = false}) => ListTile(
        dense: true,
        enabled: onTap != null,
        onTap: onTap,
        title: Text(nome, style: TextStyle(color: onTap == null ? kSmorto : kTesto, fontSize: 15, fontWeight: forte ? FontWeight.w700 : FontWeight.w500)),
        trailing: Text(
          tot == 0 ? 'in arrivo' : (liberi == 0 ? 'tutti risolti · $tot' : '$liberi / $tot'),
          style: TextStyle(color: tot == 0 ? kSmorto : (liberi == 0 ? kOroChiaro : kCiano), fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      );
}
