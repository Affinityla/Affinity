import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../servizi/notifiche.dart';
import '../tema.dart';

/// Idea 96, 76, 79: suoni, vibrazioni, musica ambient e la notifica giornaliera.
class SchermataImpostazioni extends StatefulWidget {
  final Gioco gioco;
  const SchermataImpostazioni({super.key, required this.gioco});
  @override
  State<SchermataImpostazioni> createState() => _SchermataImpostazioniState();
}

class _SchermataImpostazioniState extends State<SchermataImpostazioni> {
  late int? _ora = Notifiche.ora(widget.gioco.prefs);

  Widget _interruttore(String titolo, String testo, IconData icona, bool valore, ValueChanged<bool> cambia) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: const Color(0xFF1B1738),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF3F3578))),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
          value: valore,
          onChanged: cambia,
          activeColor: kOro,
          secondary: Icon(icona, color: kOro),
          title: Text(titolo, style: const TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
          subtitle: Text(testo, style: const TextStyle(color: kSmorto, fontSize: 12.5)),
          ),
        ),
      );

  Future<void> _scegliOra() async {
    final scelta = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 20,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('A che ora?', style: serif(20)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (final h in [8, 9, 10, 12, 13, 15, 18, 19, 20, 21, 22])
                ChoiceChip(
                  label: Text('$h:00'),
                  selected: _ora == h,
                  selectedColor: kOro,
                  backgroundColor: const Color(0xFF1B1738),
                  labelStyle: TextStyle(color: _ora == h ? const Color(0xFF21132A) : kTesto),
                  onSelected: (_) => Navigator.pop(c, h),
                ),
            ]),
          ]),
        ),
      ),
    );
    if (scelta == null) return;
    final ok = await Notifiche.imposta(widget.gioco.prefs, scelta);
    if (!mounted) return;
    setState(() => _ora = ok ? scelta : null);
    if (!ok) {
      await Notifiche.imposta(widget.gioco.prefs, null);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Permesso negato: attiva le notifiche di AFFINITY nelle impostazioni del telefono.')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
              Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                Expanded(child: Text('Impostazioni', style: serif(24))),
              ]),
              const SizedBox(height: 6),
              _interruttore('Suoni', 'Tentativi, parola trovata, monete', Icons.volume_up_outlined, Effetti.suoni, (v) async {
                await Effetti.imposta(suoni: v);
                if (v) Effetti.suono('trovata');
                setState(() {});
              }),
              _interruttore('Vibrazioni', 'Un piccolo colpo quando ti avvicini', Icons.vibration, Effetti.vibrazioni, (v) async {
                await Effetti.imposta(vibrazioni: v);
                if (v) Effetti.vibra(2);
                setState(() {});
              }),
              _interruttore('Musica ambient', 'Cosmica, si scalda quando sei vicino alla parola', Icons.music_note_outlined, Effetti.musica, (v) async {
                await Effetti.imposta(musica: v);
                setState(() {});
              }),
              Material(
                color: const Color(0xFF1B1738),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF3F3578))),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  SwitchListTile(
                    value: _ora != null,
                    activeColor: kOro,
                    secondary: const Icon(Icons.notifications_none, color: kOro),
                    title: const Text('Una notifica al giorno', style: TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Solo una, per ricordarti il Daily', style: TextStyle(color: kSmorto, fontSize: 12.5)),
                    onChanged: (v) async {
                      if (v) {
                        await _scegliOra();
                      } else {
                        await Notifiche.imposta(widget.gioco.prefs, null);
                        setState(() => _ora = null);
                      }
                    },
                  ),
                  if (_ora != null)
                    ListTile(
                      leading: const SizedBox(width: 24),
                      title: Text('Alle $_ora:00', style: const TextStyle(color: kOroChiaro)),
                      trailing: const Text('Cambia', style: TextStyle(color: kSmorto)),
                      onTap: _scegliOra,
                    ),
                ]),
              ),
            ]),
          ),
        ),
      );
}
