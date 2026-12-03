import 'package:flutter/material.dart';
import '../tema.dart';
import '../widget/orbi.dart';
import '../widget/portale_premio.dart';
import '../widget/ritratto_vivo.dart';
import '../widget/vfx_cosmici.dart';

/// Laboratorio locale: anteprime senza modificare partite, monete o premi.
class StudioVfx extends StatefulWidget {
  const StudioVfx({super.key});
  @override
  State<StudioVfx> createState() => _StudioVfxState();
}
class _StudioVfxState extends State<StudioVfx> {
  EventoVfx? _evento;
  int _seq = 0, _seqPremio = 0, _battuta = 0;
  double _pct = 55;
  String _rarita = 'Epica', _personaggio = 'aehtra';
  StatoVivo _stato = StatoVivo.riposo;
  Color get _colore => switch (_rarita) {
    'Leggendaria' => const Color(0xFFFFCF78), 'Mitica' => const Color(0xFFBD74FF),
    'Infinity' => const Color(0xFFB4E7FF), _ => kViola,
  };
  @override
  Widget build(BuildContext context) => Scaffold(body: Cosmo(scena: 'osservatorio', child: SafeArea(child: ListView(
    padding: const EdgeInsets.all(14), children: [
      TestataScena(arte: 'osservatorio', child: Row(children: [IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOro)), Expanded(child: Text('Studio VFX', style: serif(24)))])),
      const Text('Anteprime locali · nessun premio o risultato registrato', style: TextStyle(color: kSmorto)),
      const SizedBox(height: 12),
      Pannello(child: Column(children: [
        Text('Nucleo energetico', style: serif(20)),
        OrbAffinita(percentuale: _pct, parola: 'Anteprima', dimensione: 144, evento: _evento, sequenza: _seq),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final (e, nome, valore) in const [(EventoVfx.indizio, 'Indizio', 55.0), (EventoVfx.freddo, 'Freddo', 15.0), (EventoVfx.vicino, 'Vicino', 86.0), (EventoVfx.soluzione, 'Soluzione', 100.0), (EventoVfx.perfetto, 'Perfetto', 100.0)])
            ActionChip(label: Text(nome, style: const TextStyle(fontFamily: 'AffinitySans')), onPressed: () => setState(() { _evento = e; _pct = valore; _seq++; })),
        ]),
      ])),
      const SizedBox(height: 12),
      Pannello(child: Column(children: [
        Text('Portali delle rarità', style: serif(20)),
        SizedBox(height: 210, child: Stack(fit: StackFit.expand, children: [
          PortalePremio(key: ValueKey(_seqPremio), rarita: _rarita, colore: _colore),
          Center(child: Icon(Icons.auto_awesome, size: 68, color: _colore)),
        ])),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final r in const ['Epica', 'Leggendaria', 'Mitica', 'Infinity'])
            ActionChip(label: Text(r, style: const TextStyle(fontFamily: 'AffinitySans')), onPressed: () => setState(() { _rarita = r; _seqPremio++; })),
        ]),
      ])),
      const SizedBox(height: 12),
      Pannello(child: Column(children: [
        Text('Personaggi', style: serif(20)),
        SizedBox(height: 210, child: Center(child: RitrattoVivo(id: _personaggio, stato: _stato, battuta: _battuta))),
        Wrap(spacing: 6, children: [for (final id in personaggiVivi) ChoiceChip(label: Text(id == 'aehtra' ? 'SURREXI' : id.toUpperCase(), style: const TextStyle(fontFamily: 'AffinitySans')), selected: _personaggio == id, onSelected: (_) => setState(() => _personaggio = id))]),
        Wrap(spacing: 6, children: [for (final s in StatoVivo.values) ActionChip(label: Text(s.name, style: const TextStyle(fontFamily: 'AffinitySans')), onPressed: () => setState(() { _stato = s; if (s == StatoVivo.parla) { _battuta++; } else { _battuta = 0; } }))]),
      ])),
    ],
  ))));
}
