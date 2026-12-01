import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';

/// Usa esclusivamente progressi reali già salvati. Non rivela enigmi non risolti,
/// non crea premi economici e non modifica il catalogo o la mappa mondiale.
class CostellazionePersonale extends StatelessWidget {
  final Gioco gioco;
  const CostellazionePersonale({super.key, required this.gioco});
  @override
  Widget build(BuildContext context) {
    final pr = gioco.progressi;
    final gruppi = <String, List<String>>{};
    final visti = <String>{};
    for (final e in gioco.catalogo.tutti) {
      if (!pr.risolti.contains(e.id) || !visti.add(e.id)) continue;
      (gruppi[gioco.temaDi(e) ?? 'Altre scoperte'] ??= []).add(e.parola);
    }
    // ID storici non più in catalogo: si conserva il conteggio senza inventare parole.
    final mancanti = pr.risolti.length - visti.length;
    if (mancanti > 0) gruppi['Scoperte archiviate'] = List.filled(mancanti, '');
    final temi = gruppi.keys.toList()..sort();
    for (final parole in gruppi.values) { parole.sort(); }
    return Scaffold(body: Cosmo(intensitaNebulosa: .56, accento: kCiano, child: SafeArea(child: Column(children: [
      Row(children: [IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOro)), Expanded(child: Text('La mia costellazione', style: serif(21)))]),
      Text('${pr.risolti.length} stelle · ${temi.length} costellazioni', style: const TextStyle(color: kSmorto)),
      const SizedBox(height: 8),
      Expanded(child: temi.isEmpty ? const Center(child: Text('Risolvi il primo enigma per accendere una stella.', textAlign: TextAlign.center)) : InteractiveViewer(
        minScale: 1, maxScale: 5, boundaryMargin: const EdgeInsets.all(40),
        child: SizedBox.expand(child: CustomPaint(painter: _Universo(temi, gruppi))),
      )),
      const Padding(padding: EdgeInsets.all(8), child: Text('Pizzica per ingrandire · tocca un tema per esplorarlo', style: TextStyle(color: kSmorto, fontSize: 12))),
      if (temi.isNotEmpty) SizedBox(height: 146, child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 14), itemCount: temi.length, itemBuilder: (context, i) {
          final nome = temi[i]; final parole = gruppi[nome]!;
          return ListTile(leading: Icon(Icons.auto_awesome, color: _colore(i)), title: Text(nome), subtitle: Text('${parole.length} stelle'), trailing: const Icon(Icons.chevron_right),
            onTap: () => showModalBottomSheet<void>(context: context, builder: (context) => SafeArea(child: Column(children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(nome, style: serif(20))),
              Expanded(child: ListView.builder(itemCount: parole.length, itemBuilder: (_, j) => ListTile(leading: Icon(Icons.star, color: _colore(i)), title: Text(parole[j].isEmpty ? 'Scoperta archiviata' : parole[j])))),
            ]))));
        },
      )),
    ]))));
  }
}
Color _colore(int i) => const [kCiano, kViola, kOro, Color(0xFFEB89D2), Color(0xFF76E8AA), Color(0xFFFF986B)][i % 6];
class _Universo extends CustomPainter {
  final List<String> temi;
  final Map<String, List<String>> gruppi;
  _Universo(this.temi, this.gruppi);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final rad = size.shortestSide * .37;
    final p = Paint();
    for (var i = 0; i < temi.length; i++) {
      final col = _colore(i);
      final c = center + Offset.fromDirection(i * 2.399963, rad * math.sqrt((i + .5) / temi.length));
      final count = gruppi[temi[i]]!.length;
      final r = (size.shortestSide * .17 / math.sqrt(temi.length)).clamp(6.0, 48.0).toDouble();
      if (count >= 20) {
        p.shader = RadialGradient(colors: [col.withValues(alpha: .28), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: r * 2));
        canvas.drawCircle(c, r * 2, p); p.shader = null;
      }
      Offset? last;
      // Su cataloghi molto grandi si aggregano le stelle solo nella vista; il dettaglio resta completo.
      final shown = math.min(count, 240);
      for (var j = 0; j < shown; j++) {
        final pos = c + Offset.fromDirection(j * 2.399963, r * math.sqrt((j + .5) / shown));
        if (last != null && j < 18) { p..color = col.withValues(alpha: .38)..strokeWidth = .75; canvas.drawLine(last, pos, p); }
        p.color = col.withValues(alpha: .95);
        canvas.drawCircle(pos, j % 8 == 0 ? 2 : 1.1, p);
        last = pos;
      }
      if (count >= 10) { p.color = col; canvas.drawCircle(c, 3.5, p); }
    }
  }
  @override
  bool shouldRepaint(covariant _Universo o) => o.gruppi != gruppi;
}
