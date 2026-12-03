import 'package:flutter/material.dart';
import '../widget/nascita_orbe.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/tastiera.dart';

/// Idea 34: il tutorial con NOVA. Una partita vera, guidata passo per passo, su un enigma facile.
class SchermataTutorial extends StatefulWidget {
  final Gioco gioco;
  const SchermataTutorial({super.key, required this.gioco});

  static bool daMostrare(Gioco g) => g.prefs.getBool('affinity-tutorial') != true;
  static Future<void> fatto(Gioco g) => g.prefs.setBool('affinity-tutorial', true);

  @override
  State<SchermataTutorial> createState() => _SchermataTutorialState();
}

class _SchermataTutorialState extends State<SchermataTutorial> {
  late final Enigma _e;
  int _passo = 0, _indizi = 1;
  String _scritto = '';
  final List<(String, double)> _tentativi = [];
  bool _trovata = false;

  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    final facili = g.catalogo.liberi.where((e) => !e.parola.contains(' ') && Progressi.valoreDifficolta(g.difficoltaDi(e)) <= 850).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    _e = g.prossimoSolo ?? (facili.isNotEmpty ? facili.first : g.catalogo.base.first);
  }

  // Le battute di NOVA, una per passo
  String get _battuta => switch (_passo) {
        0 => 'Ciao, sono NOVA! Ti mostro come si gioca in un minuto. C\'è una parola segreta: la trovi scrivendo parole che le somigliano.',
        1 => 'Questo è il primo indizio. Scrivi una parola che ti viene in mente e premi Invio.',
        2 => _tentativi.isEmpty
            ? ''
            : 'Vedi la percentuale? Dice quanto «${_tentativi.first.$1}» è vicina alla parola segreta. Più è alta, più scotti. Prova ancora!',
        3 => 'Bloccato? Il tasto Indizio ne apre un altro, più chiaro. Meno indizi usi, più punti prendi.',
        4 => _trovata
            ? 'Bravissimo, era «${_e.parola}»! Ogni parola trovata ti dà punti e monete. Ogni giorno c\'è il Daily, uguale per tutti.'
            : 'Era «${_e.parola}». Nessun problema: anche le sconfitte allenano.',
        _ => 'Ultima cosa: nel Party giocate in tanti sullo stesso telefono, nelle Stanze sfidi gli altri online. Buon divertimento!',
      };

  Future<void> _invia() async {
    final w = _scritto.trim();
    if (w.isEmpty) return;
    final a = g.sasd.valuta(_e, w);
    setState(() {
      _scritto = '';
      if (a.percentuale == null) return;
      _tentativi.insert(0, (a.parola, a.percentuale!));
      if (a.esatta) {
        _trovata = true;
        _passo = 4;
        Effetti.suono('trovata');
      } else {
        if (_passo == 1) {
          _passo = 2;
        } else if (_passo == 2 && _tentativi.length >= 3) {
          _passo = 3;
        }
        if (_tentativi.length >= 8) _passo = 4;
      }
    });
    if (a.esatta) {
      final tappe = _tentativi.reversed.indexed
          .map((voce) => Tentativo(voce.$2.$1, voce.$2.$2, voce.$1 + 1)).toList();
      await g.risoltoInSolo(_e, w, tentativi: tappe);
      if (mounted) setState(() {});
    }
  }

  Future<void> _fine() async {
    if (SchermataTutorial.daMostrare(g)) {
      await SchermataTutorial.fatto(g);
      await g.progressi.guadagna('tutorial', 20);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final gioca = _passo >= 1 && _passo <= 3;
    return Scaffold(
      body: Cosmo(scena: 'atlante', 
        child: SafeArea(
          child: Column(children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _fine, child: const Text('Salta', style: TextStyle(color: kSmorto))),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Image.asset(kImgPersonaggio('nova', _passo.isEven ? 'parla' : 'base'), height: gioca ? 90 : 150),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xEE1B1738),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kCiano.withValues(alpha: .6)),
                    ),
                    child: Text(_battuta, style: const TextStyle(color: kTesto, fontSize: 15, height: 1.35)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            if (gioca) ...[
              for (var i = 0; i < _indizi; i++)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                  child: Text('${i + 1}. ${_e.indizi[i]}', style: const TextStyle(color: kOroTitolo, fontSize: 16, height: 1.3)),
                ),
              Expanded(
                child: ListView(padding: const EdgeInsets.symmetric(horizontal: 24), children: [
                  for (final (w, p) in _tentativi)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(children: [
                        Expanded(child: Text(w, style: const TextStyle(color: kTesto, fontSize: 16))),
                        Text(formattaPct(p), style: TextStyle(color: coloreAffinita(p), fontWeight: FontWeight.w800)),
                      ]),
                    ),
                ]),
              ),
              if (_passo == 3 && _indizi < _e.indizi.length)
                TextButton.icon(
                  onPressed: () => setState(() => _indizi++),
                  icon: const Icon(Icons.lightbulb_outline, color: kOro),
                  label: const Text('Indizio', style: TextStyle(color: kOro)),
                ),
              Container(
                height: 48,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                    color: const Color(0xFF110E26), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF8A7049))),
                child: Text(_scritto.isEmpty ? 'Scrivi una parola…' : _scritto,
                    style: TextStyle(color: _scritto.isEmpty ? const Color(0xFF8D86AB) : kTesto, fontSize: 18)),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Tastiera(
                  onLettera: (l) => setState(() => _scritto += l),
                  onCancella: () => setState(() {
                    if (_scritto.isNotEmpty) _scritto = _scritto.substring(0, _scritto.length - 1);
                  }),
                  onInvio: _invia,
                ),
              ),
            ] else ...[
              if (_trovata && _passo == 4 && g.catalogo.solo.contains(_e.id))
                Flexible(child: FittedBox(fit: BoxFit.scaleDown,
                  child: MappaSolo(semi: g.semiCostellazioniSolo, completate: g.soloRisolti))),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.all(20),
                child: PulsanteOro(
                  _passo == 0
                      ? 'Proviamo!'
                      : _passo == 4
                          ? 'Avanti'
                          : SchermataTutorial.daMostrare(g) ? 'Inizia a giocare (+20 monete)' : 'Torna al gioco',
                  onTap: () => _passo >= 5 ? _fine() : setState(() => _passo++),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
