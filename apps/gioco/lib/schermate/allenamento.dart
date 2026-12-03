import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/orbi.dart';
import '../widget/tastiera.dart';

const primoEnigma = Enigma(id: 'intro-spiaggia', parola: 'spiaggia', forme: [
  'spiaggia',
  'spiagge'
], indizi: [
  'Le mie impronte spariscono al passaggio delle onde.',
  'In estate mi copro di ombrelloni.',
  'Sono la distesa di sabbia sulla riva del mare.'
]);

/// Una partita di prova usa la valutazione reale, senza accreditare premi per i replay.
class Allenamento extends StatefulWidget {
  final Gioco gioco;
  final Enigma enigma;
  final String titolo;
  final Future<void> Function(Enigma, String)? risolta;
  final VoidCallback esci;
  final Widget Function(BuildContext) azioni;
  const Allenamento(
      {super.key,
      required this.gioco,
      required this.enigma,
      required this.titolo,
      required this.esci, this.risolta,
      required this.azioni});
  @override
  State<Allenamento> createState() => _AllenamentoState();
}

class _AllenamentoState extends State<Allenamento> {
  late final partita = Partita(widget.enigma, widget.gioco.sasd);
  String parola = '', avviso = '';
  int indizio = 0;
  bool svelata = false;
  void invia() {
    if (parola.trim().isEmpty) return;
    final esito = partita.prova(parola.trim());
    if (esito.tipo == TipoEsito.risolto) widget.risolta?.call(widget.enigma, partita.tentativi.last.parola);
    setState(() {
      avviso = switch (esito.tipo) {
        TipoEsito.ripetuto => 'Hai già provato questa parola.',
        TipoEsito.sconosciuta =>
          'Questa parola manca dal dizionario. Provane un’altra.',
        _ => '',
      };
      parola = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final fine = partita.risolta || svelata;
    final t = partita.tentativi.lastOrNull;
    return Scaffold(
        body: Cosmo(
            scena: 'atlante',
            lettura: true,
            child: SafeArea(
                child: Column(children: [
              ListTile(
                  title: Text(widget.titolo, style: serif(21)),
                  trailing: TextButton(
                      onPressed: widget.esci, child: const Text('Salta'))),
              Expanded(
                  child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                    Center(
                        child: OrbAffinita(
                            percentuale: t?.percentuale ?? 0,
                            parola: t?.parola,
                            dimensione: 100)),
                    Pannello(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(
                              'Indizio ${indizio + 1} di ${widget.enigma.indizi.length}',
                              style: const TextStyle(color: kOroChiaro)),
                          Text(widget.enigma.indizi[indizio],
                              style:
                                  const TextStyle(color: kTesto, fontSize: 17)),
                          if (!fine)
                            TextButton(
                                onPressed: () => setState(() {
                                      if (indizio + 1 <
                                          widget.enigma.indizi.length) {
                                        indizio++;
                                      } else {
                                        svelata = true;
                                      }
                                    }),
                                child: Text(
                                    indizio + 1 < widget.enigma.indizi.length
                                        ? 'Altro indizio'
                                        : 'Svela la risposta')),
                        ])),
                    const SizedBox(height: 8),
                    Row(children: [
                      Image.asset(kImgPersonaggio('aehtra', 'base'),
                          width: 52, height: 52),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(
                              fine
                                  ? 'La parola è «${widget.enigma.parola}».'
                                  : t == null
                                      ? 'Sono SUREKSI. Leggi l’indizio e prova la prima parola che ti viene in mente.'
                                      : '«${t.parola}» ha ${formattaPct(t.percentuale)} di affinità. Una percentuale più alta ti porta più vicino alla soluzione.',
                              style: const TextStyle(color: kTesto)))
                    ]),
                  ])),
              if (fine)
                Padding(
                    padding: const EdgeInsets.all(14),
                    child: widget.azioni(context))
              else
                Padding(
                    padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
                    child: Column(children: [
                      if (avviso.isNotEmpty)
                        Text(avviso, style: const TextStyle(color: kOroChiaro)),
                      Semantics(
                          liveRegion: true,
                          child: Text(
                              parola.isEmpty ? 'Scrivi una parola…' : parola,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: serif(20))),
                      Tastiera(
                          onLettera: (l) => setState(() {
                                if (parola.length < 48) parola += l;
                              }),
                          onCancella: () => setState(() {
                                if (parola.isNotEmpty)
                                  parola =
                                      parola.substring(0, parola.length - 1);
                              }),
                          onInvio: invia),
                    ])),
            ]))));
  }
}
