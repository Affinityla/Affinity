import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/effetti.dart';
import 'package:flutter/services.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/ritratto_vivo.dart';

/// Idea 77: primo avvio. Tre pagine con Aethra che spiega il gioco,
/// l'ultima è un enigma di prova. Si vede una volta sola (prefs `affinity-intro`).
class SchermataIntro extends StatefulWidget {
  final Gioco gioco;
  final Widget dopo;
  const SchermataIntro({super.key, required this.gioco, required this.dopo});

  static bool daMostrare(Gioco g) => g.prefs.getBool('affinity-intro') != true;

  @override
  State<SchermataIntro> createState() => _SchermataIntroState();
}

class _SchermataIntroState extends State<SchermataIntro> {
  final _pagine = PageController();
  final _risposta = TextEditingController();
  int _pagina = 0;
  String? _esito;
  bool _trovata = false;

  static const _indizi = ['sabbia', 'ombrellone', 'onde'];
  static const _parola = 'spiaggia';
  late final _partitaProva = Partita(
    Enigma(id: 'intro-spiaggia', parola: _parola, indizi: _indizi),
    widget.gioco.sasd,
  );

  Future<void> _fine() async {
    await widget.gioco.prefs.setBool('affinity-intro', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      pageBuilder: (_, __, ___) => widget.dopo,
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      transitionDuration: const Duration(milliseconds: 450),
    ));
  }

  void _prova() {
    final t = _risposta.text.trim().toLowerCase();
    if (t.isEmpty) return;
    final esito = _partitaProva.prova(t);
    setState(() {
      _trovata = _partitaProva.risolta;
      _esito = switch (esito.tipo) {
        TipoEsito.risolto => 'Esatto! La soluzione è «$_parola».',
        TipoEsito.valido => '«$t» · ${formattaPct(esito.tentativo!.percentuale)}. Prova a migliorare!',
        TipoEsito.ripetuto => 'Hai già provato «$t». Scegli un’altra parola.',
        TipoEsito.sconosciuta => 'Non conosco «$t». Prova un’altra parola.',
        _ => null,
      };
      if (!_trovata) _risposta.clear();
    });
    if (_trovata) Effetti.vibra(2);
  }


  @override
  void dispose() {
    _pagine.dispose();
    _risposta.dispose();
    super.dispose();
  }

  Widget _aehtra(String testo, {String posa = 'parla'}) => Column(children: [
        // pacchetto Studio 5: Aethra viva che parla (con il movimento ridotto resta ferma)
        SizedBox(
          height: 230,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Colors.white, Colors.transparent],
              stops: [0, .72, 1],
            ).createShader(r),
            child: RitrattoVivo(id: 'aehtra', stato: posa == 'parla' ? StatoVivo.parla : StatoVivo.felice, battuta: testo.length),
          ),
        ),
        const SizedBox(height: 12),
        Pannello(
          raggio: 18,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Text(testo, textAlign: TextAlign.center, style: const TextStyle(color: kTesto, fontSize: 16, height: 1.4)),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    final pagine = [
      _aehtra('Ciao, sono Aethra.\nIn AFFINITY c\'è una parola segreta e io ti do degli indizi: parole che le stanno vicino.'),
      _aehtra('Scrivi una parola e ti dico quanto sei vicino, in percentuale. Più indizi usi, meno monete guadagni.\nCon le monete prendi cornici, ritratti e aiuti nel negozio.',
          posa: 'posa2'),
      Column(children: [
        Text('Proviamo insieme', style: serif(26)),
        const SizedBox(height: 6),
        const Text('Quale parola lega questi tre indizi?', style: TextStyle(color: kSmorto, fontSize: 14)),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          for (final i in _indizi)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                color: const Color(0xFF1B1738),
                border: Border.all(color: kCiano.withValues(alpha: .7)),
              ),
              child: Text(i, style: const TextStyle(color: kTesto, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
        ]),
        const SizedBox(height: 10),
        if (!_trovata)
          Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
            for (final esempio in ['montagna', 'mare'])
              ActionChip(
                label: Text(esempio, style: const TextStyle(fontFamily: 'AffinitySans')),
                onPressed: () {
                  _risposta.text = esempio;
                  _prova();
                },
              ),
          ]),
        const SizedBox(height: 10),
        TextField(
          controller: _risposta,
          enabled: !_trovata,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _prova(),
          style: const TextStyle(color: kTesto, fontSize: 18),
          decoration: InputDecoration(
            hintText: 'La tua parola…',
            filled: true,
            fillColor: const Color(0xFF15122C),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            suffixIcon: IconButton(icon: const Icon(Icons.send, color: kOro), onPressed: _trovata ? null : _prova),
          ),
        ),
        if (_esito != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_esito!,
                textAlign: TextAlign.center,
                style: TextStyle(color: _trovata ? const Color(0xFF7BE0A0) : kOroChiaro, fontSize: 15)),
          ),
      ]),
    ];
    final ultima = _pagina == pagine.length - 1;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Cosmo(scena: 'osservatorio', 
        child: SafeArea(
          child: Column(children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _fine, child: const Text('Salta', style: TextStyle(color: kSmorto))),
            ),
            Expanded(
              child: PageView(
                controller: _pagine,
                onPageChanged: (i) => setState(() => _pagina = i),
                children: [
                  for (final p in pagine)
                    SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 8, 22, 8), child: p),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < pagine.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.all(4),
                  width: i == _pagina ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), color: i == _pagina ? kOro : const Color(0xFF3F3578)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
              child: PulsanteOro(
                ultima ? (_trovata ? 'Inizia a giocare' : 'Salta la prova') : 'Avanti',
                altezza: 50,
                onTap: () => ultima
                    ? _fine()
                    : _pagine.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
