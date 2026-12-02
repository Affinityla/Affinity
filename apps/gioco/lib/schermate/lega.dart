import '../widget/scena_destinazione.dart';
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';

/// Idea 33: lega settimanale da 30 giocatori di livello simile. Ogni partita dà punti
/// (meno indizi = più punti, il Daily vale di più); a fine settimana i primi 3 vincono monete.
class SchermataLega extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic>? prova;
  const SchermataLega({super.key, required this.gioco, this.prova});
  @override
  State<SchermataLega> createState() => _SchermataLegaState();
}

class _SchermataLegaState extends State<SchermataLega> {
  Gioco get g => widget.gioco;
  Map<String, dynamic>? _d;
  String? _errore;

  @override
  void initState() {
    super.initState();
    _aggiorna();
  }

  Future<void> _aggiorna() async {
    if (widget.prova != null) {
      setState(() => _d = widget.prova);
      return;
    }
    if (!g.account.registrato) return;
    final (j, e) = await g.account.acc('lega');
    if (!mounted) return;
    setState(() {
      _d = j;
      _errore = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final membri = [for (final x in d?['membri'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final premi = [for (final x in d?['premi'] as List? ?? const [150, 100, 60]) (x as num).toInt()];
    final fine = DateTime.tryParse('${d?['fine']}');
    final giorni = fine == null ? null : fine.difference(DateTime.now()).inDays + 1;
    return Scaffold(
      body: Cosmo(scena: 'trofei',
        child: SafeArea(
          child: RefreshIndicator(
            color: kOro,
            onRefresh: _aggiorna,
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
              TestataScena(arte: 'anfiteatro', child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                Expanded(child: Text('Lega della settimana', style: serif(24))),
              ])),
              if (!g.account.registrato && widget.prova == null)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text('Le leghe sono per chi ha un account: crealo dal Profilo e la prossima partita ti mette in una lega.',
                      textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 15)),
                )
              else if (d == null)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: _errore != null
                      ? Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: kSmorto))
                      : const Center(child: CircularProgressIndicator(color: kOro)),
                )
              else ...[
                const SizedBox(height: 14),
                ScenaDestinazione(arte: kImgArte('trofei'), accento: kCiano,
                  altezzaArte: 100,
                  child: Column(children: [
                    Text(membri.isEmpty ? 'Gioca una partita per entrare in una lega' : 'Lega ${d['lega']} · sei ${d['posizione']}° su ${membri.length}',
                        style: serif(18), textAlign: TextAlign.center),
                    const SizedBox(height: 6),
                    Text(
                        'Fino a 30 giocatori di livello simile. Partita trovata: da 60 punti (1 indizio) a 20; Daily +20. '
                        '${giorni == null ? '' : 'Finisce tra $giorni ${giorni == 1 ? 'giorno' : 'giorni'}.'}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: kSmorto, fontSize: 12.5, height: 1.35)),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      for (var i = 0; i < premi.length; i++)
                        Column(children: [
                          Text('${i + 1}°', style: serif(16)),
                          Monete(premi[i], dimensione: 15),
                        ]),
                    ]),
                  ]),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < membri.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: membri[i]['io'] == true ? const Color(0x33E9C88D) : const Color(0xFF1B1738),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: membri[i]['io'] == true ? kOro : (i < 3 ? const Color(0x997BE0A0) : const Color(0xFF3F3578))),
                    ),
                    child: Row(children: [
                      SizedBox(width: 34, child: Text('${i + 1}', style: serif(17, spacing: 0))),
                      Expanded(
                          child: Text('@${membri[i]['nick']}',
                              style: TextStyle(color: kTesto, fontWeight: membri[i]['io'] == true ? FontWeight.w800 : FontWeight.w600))),
                      Text('${membri[i]['partite']} partite  ', style: const TextStyle(color: kSmorto, fontSize: 12)),
                      Text('${membri[i]['punti']}', style: const TextStyle(color: kOroChiaro, fontSize: 16, fontWeight: FontWeight.w800)),
                    ]),
                  ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
