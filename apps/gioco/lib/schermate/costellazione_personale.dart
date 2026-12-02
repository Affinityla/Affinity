import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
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
    final gruppi = <String, List<Enigma?>>{};
    final visti = <String>{};
    for (final e in gioco.catalogo.tutti) {
      if (!pr.risolti.contains(e.id) || !visti.add(e.id)) continue;
      (gruppi[gioco.temaDi(e) ?? 'Altre scoperte'] ??= []).add(e);
    }
    // ID storici non più in catalogo: si conserva il conteggio senza inventare parole.
    final mancanti = pr.risolti.length - visti.length;
    if (mancanti > 0) gruppi['Scoperte archiviate'] = List<Enigma?>.filled(mancanti, null);
    final temi = gruppi.keys.toList()..sort();
    for (final parole in gruppi.values) { parole.sort((a, b) => (a?.parola ?? '').compareTo(b?.parola ?? '')); }
    return Scaffold(body: Cosmo(scena: 'osservatorio', intensitaNebulosa: .56, accento: kCiano, child: SafeArea(child: Column(children: [
      TestataScena(arte: 'osservatorio', child: Row(children: [IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOro)), Expanded(child: Text('La mia costellazione', style: serif(21)))])),
      Text('${pr.risolti.length} stelle · ${temi.length} costellazioni', style: const TextStyle(color: kSmorto)),
      const SizedBox(height: 8),
      Expanded(child: temi.isEmpty ? const Center(child: Text('Risolvi il primo enigma per accendere una stella.', textAlign: TextAlign.center)) : InteractiveViewer(
        minScale: 1, maxScale: 5, boundaryMargin: const EdgeInsets.all(40),
        child: LayoutBuilder(builder: (context, box) {
          final size = Size(box.maxWidth, box.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (gesto) {
              var distanza = 22.0;
              Enigma? scelto;
              for (var i = 0; i < temi.length; i++) {
                final parole = gruppi[temi[i]]!;
                final punti = _Universo.posizioni(size, i, temi.length, parole.length);
                for (var j = 0; j < punti.length; j++) {
                  final d = (punti[j] - gesto.localPosition).distance;
                  if (parole[j] != null && d <= distanza) { distanza = d; scelto = parole[j]; }
                }
              }
              if (scelto != null) _dettaglio(context, scelto);
            },
            child: CustomPaint(size: size, painter: _Universo(temi, gruppi)),
          );
        }),
      )),
      const Padding(padding: EdgeInsets.all(8), child: Text('Pizzica per ingrandire · tocca una stella o esplora un tema', style: TextStyle(color: kSmorto, fontSize: 12))),
      if (temi.isNotEmpty) SizedBox(height: 146, child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 14), itemCount: temi.length, itemBuilder: (context, i) {
          final nome = temi[i]; final parole = gruppi[nome]!;
          return ListTile(leading: Icon(Icons.auto_awesome, color: _colore(i)), title: Text(nome), subtitle: Text('${parole.length} stelle'), trailing: const Icon(Icons.chevron_right),
            onTap: () => showModalBottomSheet<void>(context: context, builder: (context) => SafeArea(child: Column(children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(nome, style: serif(20))),
              Expanded(child: ListView.builder(itemCount: parole.length, itemBuilder: (context, j) {
                final enigma = parole[j];
                return ListTile(
                  leading: Icon(Icons.star, color: _colore(i)),
                  title: Text(enigma?.parola ?? 'Scoperta archiviata'),
                  trailing: enigma == null ? null : const Icon(Icons.chevron_right),
                  onTap: enigma == null ? null : () => _dettaglio(context, enigma),
                );
              })),
            ]))));
        },
      )),
    ]))));
  }
  void _dettaglio(BuildContext context, Enigma e) {
    Map<String, dynamic>? storico;
    for (final r in gioco.progressi.storico) {
      if (r['r'] == true && (r['id'] == e.id || (r['id'] == null && r['p'] == e.parola))) {
        storico = r;
        break;
      }
    }
    final partita = storico;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(e.parola, style: serif(24)),
        content: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (e.definizione.isNotEmpty) Text(e.definizione),
          if (partita != null) ...[
            const SizedBox(height: 10),
            Text('${partita['t']} tentativi · ${partita['i']} indizi'),
            if (partita['s'] is num) Text('Durata: ${partita['s']} s'),
            if (partita['q'] is String)
              Text('Trovata il ${partita['q'].toString().split('T').first}'),
          ] else
            const Text('La parola è nella tua costellazione. Il dettaglio della partita non è più nello storico.',
              style: TextStyle(color: kSmorto)),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Chiudi'))],
      ),
    );
  }

}
Color _colore(int i) => const [kCiano, kViola, kOro, Color(0xFFEB89D2), Color(0xFF76E8AA), Color(0xFFFF986B)][i % 6];
class _Universo extends CustomPainter {
  final List<String> temi;
  final Map<String, List<Enigma?>> gruppi;
  _Universo(this.temi, this.gruppi);
  static Offset _centro(Size size, int i, int temi) =>
      size.center(Offset.zero) + Offset.fromDirection(i * 2.399963, size.shortestSide * .37 * math.sqrt((i + .5) / temi));

  static double _raggio(Size size, int temi) =>
      (size.shortestSide * .17 / math.sqrt(temi)).clamp(6.0, 48.0).toDouble();

  static List<Offset> posizioni(Size size, int i, int temi, int count) {
    final c = _centro(size, i, temi);
    final r = _raggio(size, temi);
    final visibili = math.min(count, 240);
    return [
      for (var j = 0; j < visibili; j++)
        c + Offset.fromDirection(j * 2.399963, r * math.sqrt((j + .5) / visibili)),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final p = Paint();
    for (var i = 0; i < temi.length; i++) {
      final col = _colore(i);
      final c = _centro(size, i, temi.length);
      final count = gruppi[temi[i]]!.length;
      final r = _raggio(size, temi.length);
      if (count >= 20) {
        p.shader = RadialGradient(colors: [col.withValues(alpha: .28), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: r * 2));
        canvas.drawCircle(c, r * 2, p); p.shader = null;
      }
      Offset? last;
      // Su cataloghi molto grandi si aggregano le stelle solo nella vista; il dettaglio resta completo.
      final punti = posizioni(size, i, temi.length, count);
      for (var j = 0; j < punti.length; j++) {
        final pos = punti[j];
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
