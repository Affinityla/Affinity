import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../servizi/missioni.dart';
import '../servizi/posta.dart';
import '../tema.dart';
import '../widget/avatar.dart';

/// La Posta: premio del giorno da ritirare, regali, riepiloghi e avvisi.
/// Niente finestre che si aprono da sole: arriva tutto qui e si legge quando si vuole.
class SchermataPosta extends StatefulWidget {
  final Gioco gioco;
  const SchermataPosta({super.key, required this.gioco});
  @override
  State<SchermataPosta> createState() => _SchermataPostaState();
}

class _SchermataPostaState extends State<SchermataPosta> {
  Gioco get g => widget.gioco;
  late final List<Lettera> _lettere;
  late final Set<String> _nuove;

  @override
  void initState() {
    super.initState();
    _lettere = Posta.tutte(g.prefs);
    _nuove = {for (final x in _lettere) if (!x.letta) x.id};
    Posta.segnaTutteLette(g.prefs);
  }

  Future<void> _ritiraAccesso(int giorno) async {
    final (monete, oggetto) = await Obiettivi.ritiraAccesso(g.progressi, giorno);
    if (!mounted) return;
    setState(() {});
    if (monete == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('+$monete monete${oggetto != null ? ' · $oggetto' : ''}')));
  }

  Future<void> _elimina(Lettera lettera) async {
    await Posta.elimina(g.prefs, lettera.id);
    if (!mounted) return;
    setState(() {
      _lettere.removeWhere((x) => x.id == lettera.id);
      _nuove.remove(lettera.id);
    });
  }

  static const _mesi = ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'];
  String _data(DateTime d) {
    final oggi = DateTime.now();
    final ora = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (d.year == oggi.year && d.month == oggi.month && d.day == oggi.day) return 'oggi, $ora';
    return '${d.day} ${_mesi[d.month - 1]}, $ora';
  }

  IconData _icona(String tipo) => switch (tipo) {
        'regalo' => Icons.card_giftcard,
        'premio' => Icons.redeem,
        'settimana' => Icons.insights,
        'sfida' => Icons.bolt,
        _ => Icons.mail_outline,
      };

  @override
  Widget build(BuildContext context) {
    final giorno = Obiettivi.accessoDiOggi(g.progressi);
    return Scaffold(
      body: Cosmo(scena: 'atlante', 
        child: SafeArea(
          child: Column(children: [
            TestataScena(arte: 'atlante', child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
              Expanded(child: Text('Posta', style: serif(24))),
            ])),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text('Inviti, regali e avvisi', style: TextStyle(color: kSmorto, fontSize: 12.5)),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
                if (giorno != null) _CartaAccesso(giorno: giorno, onRitira: () => _ritiraAccesso(giorno)),
                if (_lettere.isEmpty && giorno == null)
                  const MessaggioScena(icona: Icons.mark_email_read_rounded,
                    child: Text('Nessun messaggio per ora.',
                      style: TextStyle(color: kSmorto, height: 1.5))),
                for (final x in _lettere)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(colors: _nuove.contains(x.id) ? const [Color(0xFF36334F), Color(0xFF1C2038)] : const [Color(0xFF22263B), Color(0xFF191B31)]),
                      border: Border.all(color: _nuove.contains(x.id) ? kOro : const Color(0xFF3F3578)),
                    ),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(_icona(x.tipo), color: kOro, size: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(x.titolo, style: const TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700))),
                            if (_nuove.contains(x.id))
                              const Text('NUOVA', style: TextStyle(color: kCiano, fontSize: 10.5, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                          ]),
                          const SizedBox(height: 3),
                          Text(x.testo, style: const TextStyle(color: kSmorto, fontSize: 13.5, height: 1.35)),
                          const SizedBox(height: 6),
                          Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            if (x.monete > 0) Monete(x.monete, dimensione: 14),
                            Text(_data(x.quando), style: const TextStyle(color: Color(0xFF8E87B8), fontSize: 11.5)),
                          ]),
                        ]),
                      ),
                      IconButton(
                        tooltip: 'Elimina messaggio',
                        onPressed: () => _elimina(x),
                        icon: const Icon(Icons.delete_outline_rounded, color: kSmorto, size: 20),
                      ),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Il premio di accesso del giorno: si ritira dalla Posta, quando si vuole.
class _CartaAccesso extends StatelessWidget {
  final int giorno;
  final VoidCallback onRitira;
  const _CartaAccesso({required this.giorno, required this.onRitira});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: const Color(0x33E9C88D),
          border: Border.all(color: kOro),
        ),
        child: Column(children: [
          Text(giorno == 7 ? 'Il forziere ti aspetta!' : 'Premio del giorno', style: serif(20)),
          const SizedBox(height: 2),
          Text('Giorno $giorno di 7 · torna domani per il premio dopo', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
          const SizedBox(height: 10),
          Wrap(alignment: WrapAlignment.center, spacing: 5, runSpacing: 5, children: [
            for (var i = 1; i <= 7; i++)
              Container(
                width: 44,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: i == giorno ? const Color(0x55E9C88D) : (i < giorno ? const Color(0x2266E9AE) : const Color(0xFF1B1738)),
                  border: Border.all(color: i == giorno ? kOro : (i < giorno ? const Color(0x997BE0A0) : const Color(0xFF3F3578))),
                ),
                child: Column(children: [
                  Text(i == 7 ? '🎁' : '$i', style: serif(14, spacing: 0)),
                  Text('${Obiettivi.premiAccesso[i - 1]}', style: const TextStyle(color: kOroChiaro, fontSize: 10.5)),
                ]),
              ),
          ]),
          const SizedBox(height: 12),
          PulsanteOro('Ritira', altezza: 44, dimensione: 16, onTap: onRitira),
        ]),
      );
}
