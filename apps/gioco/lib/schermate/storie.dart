part of 'espansioni.dart';

class SchermataStorie extends StatelessWidget {
  final Gioco gioco;
  @visibleForTesting
  final List<Map<String, dynamic>>? catalogoProva;
  const SchermataStorie({super.key, required this.gioco, this.catalogoProva});
  @override
  Widget build(BuildContext context) => EspansioniNegozio(
      gioco: gioco, storie: true, catalogoProva: catalogoProva);
}

class _FinaleDemo extends StatelessWidget {
  final Map<String, dynamic> pacchetto;
  const _FinaleDemo({required this.pacchetto});
  @override
  Widget build(BuildContext context) {
    final p = pacchetto,
        capitoli = (p['racconto']['capitoli'] as List).cast<Map>();
    final altre =
        capitoli.fold<int>(0, (n, c) => n + (c['tappe'] as num).toInt()) - 1;
    return AlertDialog(
        scrollable: true,
        backgroundColor: const Color(0xFF1F1934),
        title: Text('La prima scoperta', style: serif(25)),
        content:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(kImgArte(_arteAlbum(p)),
                  height: 100, fit: BoxFit.cover)),
          const SizedBox(height: 12),
          Text(p['demo']['dopo'].toString(),
              style: const TextStyle(height: 1.45)),
          if (capitoli.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text('Prosegui in «${capitoli.first['titolo']}»',
                    style: serif(20))),
          if (capitoli.length > 1)
            Text('Poi scoprirai «${capitoli[1]['titolo']}».',
                style: const TextStyle(color: kSmorto)),
          const SizedBox(height: 14),
          FilledButton(
              style: FilledButton.styleFrom(textStyle: const TextStyle(fontFamily: 'AffinitySans', fontSize: 15, fontWeight: FontWeight.w800)),
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                  'Sblocca le altre $altre tappe · ${p['prezzoMonete']} monete',
                  textAlign: TextAlign.center)),
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Torna a Storie', style: TextStyle(fontFamily:'AffinitySans'))),
        ]));
  }
}

extension _PaginaStorie on _EspansioniNegozioState {
  Future<void> _modalita(Widget pagina) async {
    if (widget.gioco.prossimoSolo != null) return _avvisa(Gioco.avvisoPercorsoSolo);
    await Navigator.push(context, MaterialPageRoute(builder: (_) => pagina));
    if (mounted) await _carica();
  }

  Widget _paginaStorie(BuildContext context) {
    final g = widget.gioco;
    final account = g.account.registrato || widget.catalogoProva != null;
    final mie = _pacchetti.where((p) => p['possiede'] == true).toList();
    final daScoprire = _pacchetti
        .where((p) => p['possiede'] != true && p['stato'] == 'pronto')
        .toList();
    final lette = {
      for (final p in mie.where((e) => e['avventura'] is Map))
        p['id']: PercorsoStoria.di(g, p)
    };
    final ultima = SegnalibroStorie.ultima(g);
    final caso = SegnalibroStorie.leggi(g, 'indagine');
    final mondo = SegnalibroStorie.leggi(g, 'mondo');
    final aperte = mie
        .where((p) =>
            lette[p['id']]?.prossima != null && lette[p['id']]!.prossima >= 0)
        .toList()
      ..sort((a, b) => (b['progresso']?['aggiornato'] ?? '')
          .toString()
          .compareTo((a['progresso']?['aggiornato'] ?? '').toString()));
    final corrente = aperte.where((p) => p['id'] == ultima).firstOrNull ??
        aperte.where((p) => lette[p['id']]!.esplorate.isNotEmpty).firstOrNull ??
        aperte.firstOrNull;
    final demo =
        daScoprire.where((p) => p['demoGiocata'] == true).firstOrNull ??
            daScoprire.where((p) => p['demo'] is Map).firstOrNull;
    void detective() => _modalita(SchermataDetective(gioco: g));
    void avventura({bool riprendi = false}) =>
        _modalita(SchermataAvventura(gioco: g, riprendi: riprendi));
    final scegliCaso = caso['caso'] is Map &&
        (ultima == 'detective' || corrente == null && ultima != 'mondi');
    final scegliMondo = mondo.isNotEmpty &&
        (ultima == 'mondi' || corrente == null && !scegliCaso);
    Widget? vetrina;
    if (scegliCaso) {
      vetrina = _CopertinaStoria(
          titolo: caso['caso']['titolo'].toString(),
          arte: 'cittadella',
          riga: 'Detective · Capitolo ${(caso['capitolo'] as int) + 1}',
          azione: "Riprendi dal capitolo ${(caso['capitolo'] as int) + 1}",
          onTap: detective);
    } else if (scegliMondo) {
      vetrina = _CopertinaStoria(
          titolo: mondo['tema'].toString(),
          arte: 'avventura',
          riga: 'Avventura · Livello ${(mondo['livello'] as int) + 1}',
          azione: "Continua dalla tappa ${(mondo['livello'] as int) + 1}",
          onTap: () => avventura(riprendi: true));
    } else if (corrente != null) {
      final t = lette[corrente['id']]!;
      vetrina = _CopertinaStoria(
          titolo: corrente['titolo'].toString(),
          arte: _arteAlbum(corrente),
          fascicolo: _albumIndagine(corrente), identitaAlbum: _identitaAlbum(corrente),
          riga: 'Capitolo ${t.numeroCapitolo} · ${t.capitolo}',
          descrizione: t.tappe[t.prossima]['prima']?.toString(),
          progresso: t,
          azione:
              t.esplorate.isEmpty ? 'Gioca · ${t.titoloTappa}' : 'Riprendi dalla tappa ${t.prossima + 1}',
          onTap: () => _apri(corrente, riprendi: true));
    } else if (demo != null) {
      final giocata = demo['demoGiocata'] == true;
      vetrina = _CopertinaStoria(
          titolo: demo['titolo'].toString(),
          arte: _arteAlbum(demo),
          fascicolo: _albumIndagine(demo), identitaAlbum: _identitaAlbum(demo),
          riga: giocata ? 'Prima tappa esplorata' : 'Prima tappa gratuita',
          descrizione: (giocata ? demo['demo']['dopo'] : demo['demo']['prima'])
              ?.toString(),
          azione: giocata ? 'Continua la storia' : 'Prova la prima tappa',
          onTap: () => giocata ? _fineDemo(demo) : _provaStoria(demo));
    }
    return Scaffold(
        body: Cosmo(
            scena: 'atlante',
            lettura: true,
            child: SafeArea(
                child: Column(children: [
              TestataScena(
                  arte: 'atlante',
                  child: Row(children: [
                    const BackButton(),
                    Expanded(
                        child: Text(
                            widget.soloBiblioteca ? 'Espansioni' : 'Storie',
                            style: serif(27)))
                  ])),
              Expanded(
                  child: RefreshIndicator(
                      onRefresh: _carica,
                      child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                          children: [
                            if (!widget.soloBiblioteca && vetrina != null) ...[
                              vetrina,
                              const SizedBox(height: 18)
                            ],
                            if (_caricamento)
                              const LinearProgressIndicator(
                                  semanticsLabel: 'Caricamento delle storie'),
                            if (!widget.soloBiblioteca) ...[
                              Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                        child: _IngressoRacconto(
                                            detective: true, segnalibro: caso, onTap: detective)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: _IngressoRacconto(
                                            detective: false, segnalibro: mondo,
                                            onTap: () => avventura(riprendi: mondo.isNotEmpty))),
                                  ]),
                              const SizedBox(height: 10),
                              _Scaffale(
                                  onTap: () => _modalita(EspansioniNegozio(
                                      gioco: g,
                                      storie: true,
                                      soloBiblioteca: true,
                                      catalogoProva: widget.catalogoProva))),
                            ],
                            const SizedBox(height: 24),
                            Text('La mia biblioteca',
                                style: serif(25, color: kOroChiaro)),
                            const SizedBox(height: 8),
                            if (!account)
                              Pannello(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    const Text(
                                        'Accedi per ritrovare le espansioni del tuo account.'),
                                    TextButton(
                                        onPressed: () => _modalita(
                                            SchermataProfilo(gioco: g)),
                                        child: const Text('Apri il profilo')),
                                  ]))
                            else if (_errore != null)
                              Pannello(
                                  child: TextButton.icon(
                                      onPressed: _carica,
                                      icon: const Icon(Icons.refresh),
                                      label: const Text(
                                          'Biblioteca non disponibile. Riprova')))
                            else if (mie.isEmpty && !_caricamento)
                              const Pannello(
                                  child: Text(
                                      'Le espansioni che acquisti compariranno qui.')),
                            for (final p in (widget.soloBiblioteca ? mie : mie.take(3)))
                              _Volume(
                                  p: p,
                                  percorso: lette[p['id']],
                                  stelleAlbum: lette[p['id']] != null ? const [] : [
                                    for (final e in _enigmiAlbum(p)) g.progressi.risolti.contains(e.id),
                                  ],
                                  onTap: () => _apri(p,
                                      riprendi:
                                          lette[p['id']]?.completo != true)),
                            if (account && widget.soloBiblioteca && daScoprire.isNotEmpty) ...[
                              const SizedBox(height: 18),
                              Text('Espansioni da scoprire', style: serif(23)),
                              const SizedBox(height: 8),
                              for (final p in daScoprire)
                                _Volume(
                                    p: p,
                                    onTap:
                                        _occupato ? null : () => _acquista(p)),
                            ],
                          ]))),
            ]))));
  }
}

class _CopertinaStoria extends StatelessWidget {
  final String titolo, arte, riga, azione;
  final String? descrizione, identitaAlbum;
  final bool fascicolo;
  final PercorsoStoria? progresso;
  final VoidCallback onTap;
  const _CopertinaStoria(
      {required this.titolo,
      required this.arte,
      required this.riga,
      required this.azione,
      required this.onTap,
      this.descrizione,
      this.fascicolo = false, this.identitaAlbum,
      this.progresso});
  @override
  Widget build(BuildContext context) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          color: const Color(0xFF17162E),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kBordoOro)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(alignment: Alignment.bottomLeft, children: [
          Positioned.fill(child: Image.asset(kImgArte(arte), fit: BoxFit.cover)),
          if (identitaAlbum != null)
            Positioned(top: 6, right: 12, width: 130, height: 70,
              child: ExcludeSemantics(child: fascicolo ? _ProveFascicolo(progresso?.esplorate.length ?? -1) : FiguraAtlante(
                identita: identitaAlbum!,
                prossima: progresso?.prossima,
                accese: progresso == null
                    ? const [true, true, true, true, true, true, true]
                    : [for (final x in progresso!.tappe) progresso!.esplorate.contains(x['enigma'])],
              ))),
          const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0x0017162E), Color(0x5017162E), Color(0xFF17162E)],
              stops: [0, .35, 1])))),
          Padding(padding: const EdgeInsets.fromLTRB(17, 74, 17, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(riga, style: const TextStyle(color: kOroChiaro, fontSize: 13, fontWeight: FontWeight.w700)),
              Text(titolo, style: serif(28)),
            ])),
        ]),
        Padding(
            padding: const EdgeInsets.fromLTRB(17, 2, 17, 14),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (descrizione?.isNotEmpty == true)
                    Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(descrizione!,
                            style: const TextStyle(height: 1.35))),
                  if (progresso case final t?) ...[
                    const SizedBox(height: 7),
                    Text(
                        '${t.esplorate.length} di ${t.tappe.length} tappe esplorate',
                        style: const TextStyle(color: kSmorto, fontSize: 12))
                  ],
                  const SizedBox(height: 8),
                  FilledButton(
              style: FilledButton.styleFrom(textStyle: const TextStyle(fontFamily: 'AffinitySans', fontSize: 15, fontWeight: FontWeight.w800)),
                      onPressed: onTap,
                      child: Text(azione, textAlign: TextAlign.center)),
                ])),
      ]));
}

/// Una fotografia fissata al fascicolo e una rotta disegnata sulla carta celeste.
class _IngressoRacconto extends StatelessWidget {
  final bool detective;
  final VoidCallback onTap;
  final Map segnalibro;
  const _IngressoRacconto({required this.detective, required this.segnalibro, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final livello = (segnalibro['livello'] as int?) ?? 0;
    final capitolo = (segnalibro['capitolo'] as int?) ?? 0;
    final prove = (segnalibro['scelte'] as Map?)?.values.where((v) => v == true).length ?? 0;
    final tappe = (segnalibro['totale'] as int?) ?? (livello + 1).clamp(6, 32);
    final tinta = detective ? const Color(0xFFFFCB98) : kCiano;
    return Semantics(
        button: true,
        child: Material(
            color:
                detective ? const Color(0xFF302333) : const Color(0xFF142C3A),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: tinta.withValues(alpha: .6))),
            child: InkWell(
                onTap: onTap,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ExcludeSemantics(
                          child: SizedBox(
                              height: 105,
                              child: Stack(fit: StackFit.expand, children: [
                                Image.asset(
                                    kImgArte(detective ? 'carte' : 'atlante'),
                                    fit: BoxFit.cover),
                                if (detective)
                                  Center(
                                      child: Transform.rotate(
                                          angle: -.11,
                                          child: Container(
                                              width: 78,
                                              height: 68,
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                      4, 4, 4, 10),
                                              color: const Color(0xFFEDD7B6),
                                              child: Stack(
                                                  fit: StackFit.expand,
                                                  children: [
                                                    Image.asset(
                                                        kImgArte('cittadella'),
                                                        fit: BoxFit.cover),
                                                    const Align(
                                                        alignment:
                                                            Alignment.topCenter,
                                                        child: Icon(
                                                            Icons.push_pin,
                                                            color: Color(
                                                                0xFFBA5262),
                                                            size: 15)),
                                                    if (prove > 0) Align(alignment: Alignment.bottomRight,
                                                      child: ColoredBox(color: const Color(0xFF38202D), child: Padding(
                                                        padding: const EdgeInsets.symmetric(horizontal: 3),
                                                        child: Text('$prove prove', style: const TextStyle(fontSize: 10, color: kOroChiaro))))),
                                                  ]))))
                                else
                                  Center(
                                      child: FiguraAtlante(
                                          identita: segnalibro['tema']?.toString() ?? 'Mondi del viaggio',
                                          prossima: livello,
                                          accese: [for (var i = 0; i < tappe; i++) i < livello],
                                          altezza: 76)),
                              ]))),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 11),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(detective ? 'Detective' : 'Avventura',
                                    style: serif(22, color: tinta)),
                                Text(
                                    detective
                                        ? (segnalibro['caso'] is Map ? 'Riprendi dal capitolo ${capitolo + 1}' : 'Apri il fascicolo')
                                        : (segnalibro.isNotEmpty ? 'Continua dalla tappa ${livello + 1}' : 'Esplora i mondi'),
                                    style: const TextStyle(
                                        fontSize: 13, color: kTesto)),
                              ])),
                    ]))));
  }
}

class _Volume extends StatelessWidget {
  final Map<String, dynamic> p;
  final PercorsoStoria? percorso;
  final VoidCallback? onTap;
  final List<bool> stelleAlbum;
  const _Volume({required this.p, this.percorso, this.onTap, this.stelleAlbum = const []});
  @override
  Widget build(BuildContext context) {
    final t = percorso, mio = p['possiede'] == true;
    final accese = t == null ? stelleAlbum : [for (final x in t.tappe) t.esplorate.contains(x['enigma'])];
    final prossima = accese.indexOf(false);
    final fatte = accese.where((v) => v).length;
    final stato = !mio
        ? '${p['prezzoMonete']} monete${p['demo'] is Map ? ' · Prima tappa gratuita' : ''}'
        : accese.isEmpty ? 'Album acquistato · Gioca'
        : prossima < 0 ? 'Completata · Rileggi'
        : fatte == 0 ? 'Da iniziare · Gioca' : _albumIndagine(p) ? 'Riprendi dal caso ${prossima + 1}' : 'Riprendi dalla tappa ${prossima + 1}';
    final (_, segno, tinta) = _copertina(p['taglia']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFF19192E),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: tinta.withValues(alpha: .5))),
        child: InkWell(onTap: onTap, child: Row(children: [
          ExcludeSemantics(child: Container(
            margin: const EdgeInsets.all(8), width: accese.isEmpty ? 58 : 90, height: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              image: DecorationImage(image: AssetImage(kImgArte(_arteAlbum(p))), fit: BoxFit.cover),
              border: Border(left: BorderSide(color: tinta, width: 4)),
            ),
            child: _albumIndagine(p) ? _ProveFascicolo(mio ? fatte : -1) : accese.isEmpty ? SigilloStellare(segno, tinta, 35)
              : ColoredBox(color: const Color(0x8010142C), child: FiguraAtlante(
                  identita: _identitaAlbum(p), prossima: prossima, accese: accese,
                )))),
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['titolo'].toString(), style: serif(20)),
              const SizedBox(height: 3),
              Text(stato, style: const TextStyle(color: kTesto, fontSize: 13)),
              if (accese.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 8),
                  child: LinearProgressIndicator(
                    value: fatte / accese.length, color: tinta,
                    semanticsLabel: 'Tappe esplorate, $fatte di ${accese.length}',
                  )),
            ]))),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(Icons.chevron_right, color: tinta)),
        ])),
      ),
    );
  }
}

class _Scaffale extends StatelessWidget {
  final VoidCallback onTap;
  const _Scaffale({required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      child: Material(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: kBordoOro)),
          clipBehavior: Clip.antiAlias,
          color: const Color(0xFF2C2038),
          child: InkWell(
              onTap: onTap,
              child: Row(children: [
                ExcludeSemantics(
                    child: SizedBox(
                        width: 92,
                        height: 85,
                        child: Stack(fit: StackFit.expand, children: [
                          Image.asset(kImgArte('osservatorio'),
                              fit: BoxFit.cover),
                          Align(
                              alignment: Alignment.bottomCenter,
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    for (final (colore, h, segno) in const [
                                      (
                                        Color(0xFF345967),
                                        52.0,
                                        Icons.nights_stay
                                      ),
                                      (
                                        Color(0xFF67435B),
                                        65.0,
                                        Icons.star_rounded
                                      ),
                                      (Color(0xFF424578), 58.0, Icons.sunny)
                                    ])
                                      Container(
                                          width: 19,
                                          height: h,
                                          margin:
                                              const EdgeInsets.only(right: 2),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                              color: colore,
                                              border:
                                                  Border.all(color: kOroChiaro),
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                      top: Radius.circular(3))),
                                          child: Icon(segno,
                                              size: 13, color: kOroChiaro)),
                                  ])),
                        ]))),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Espansioni', style: serif(22, color: kOroChiaro)),
                      const Text('Sfoglia tutti gli episodi',
                          style: TextStyle(fontSize: 13))
                    ])),
                const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.chevron_right, color: kOroChiaro)),
              ]))));
}
