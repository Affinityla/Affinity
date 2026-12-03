import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/creazioni.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'partita.dart';

/// Idea 14: Enigma infinito. Il giocatore sceglie un tema qualsiasi e Surrexi crea
/// enigmi su quello, uno dopo l'altro, finché vuole.
class SchermataInfinito extends StatefulWidget {
  final Gioco gioco;
  const SchermataInfinito({super.key, required this.gioco});
  @override
  State<SchermataInfinito> createState() => _SchermataInfinitoState();
}

class _SchermataInfinitoState extends State<SchermataInfinito> {
  Gioco get g => widget.gioco;
  final _tema = TextEditingController();
  final Set<String> _fatte = {};
  bool _crea = false;
  String? _avviso;
  int _giocati = 0, _trovati = 0;

  static const _idee = ['Il mare', 'La cucina italiana', 'Lo spazio', 'Il calcio', 'I castelli', 'La musica', 'Il bosco', 'I viaggi in treno'];

  @override
  void dispose() {
    _tema.dispose();
    super.dispose();
  }

  Future<void> _gioca() async {
    final tema = _tema.text.trim();
    if (tema.length < 3) {
      setState(() => _avviso = 'Scrivi un tema (almeno 3 lettere).');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _crea = true;
      _avviso = null;
    });
    final e = await Creazioni.enigmaSu(g, tema, _fatte);
    if (!mounted) return;
    setState(() => _crea = false);
    if (e == null) {
      setState(() => _avviso = g.aehtra.ultimoStato == 503 || g.aehtra.ultimoStato == 0
          ? 'Surrexi si sta svegliando: riprova tra un minuto.'
          : 'Surrexi non è riuscita a creare un enigma buono su questo tema. Riprova o cambia tema.');
      return;
    }
    _fatte.add(e.parola);
    var risolta = false;
    final ancora = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SchermataPartita(
          gioco: g, enigma: e, modo: Modo.aehtra, titolo: 'INFINITO · ${tema.toUpperCase()}', onFine: (p) => risolta = p.risolta),
    ));
    if (!mounted) return;
    setState(() {
      _giocati++;
      if (risolta) _trovati++;
    });
    if (ancora == true) _gioca();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'osservatorio', 
          accento: kViola,
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              TestataScena(arte: 'osservatorio', child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                Expanded(child: Text('Enigma infinito', style: serif(24))),
              ])),
              Pannello(
                raggio: 20,
                child: Row(children: [
                  Image.asset(kImgPersonaggio('aehtra', 'parla'), height: 96),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Dimmi un tema, qualsiasi, e creo enigmi solo per te. Quando ne finisci uno, ne scrivo un altro.',
                        style: TextStyle(color: kTesto, fontSize: 15, height: 1.4)),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _tema,
                enabled: !_crea,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _gioca(),
                style: const TextStyle(color: kTesto, fontSize: 17),
                decoration: InputDecoration(
                  hintText: 'Un tema: «i dinosauri», «Napoli», «il jazz»…',
                  filled: true,
                  fillColor: const Color(0xFF15122C),
                  prefixIcon: const Icon(Icons.auto_awesome, color: kOro),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final i in _idee)
                  ActionChip(
                    label: Text(i, style: const TextStyle(fontFamily: 'AffinitySans')),
                    labelStyle: const TextStyle(color: kTesto),
                    backgroundColor: const Color(0xFF1B1738),
                    side: const BorderSide(color: Color(0xFF4E4392)),
                    onPressed: _crea ? null : () => setState(() => _tema.text = i),
                  ),
              ]),
              const SizedBox(height: 18),
              if (_crea)
                const Column(children: [
                  CircularProgressIndicator(color: kOro),
                  SizedBox(height: 10),
                  Text('Surrexi sta scrivendo il tuo enigma…', style: TextStyle(color: kSmorto)),
                ])
              else
                PulsanteOro(_giocati == 0 ? 'Crea un enigma' : 'Un altro enigma', onTap: _gioca),
              if (_avviso != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_avviso!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF9B9B), fontSize: 14)),
                ),
              if (_giocati > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text('In questa sessione: $_trovati trovate su $_giocati', textAlign: TextAlign.center, style: const TextStyle(color: kSmorto)),
                ),
            ]),
          ),
        ),
      );
}
