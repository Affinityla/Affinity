import 'avventura.dart' show SchermataAvventura;
import 'detective.dart';
import 'benvenuto.dart' show InvitoAccount, rottaBenvenuto;
import '../servizi/segnalibro_storie.dart';
import 'avventura_espansione.dart';
import '../widget/figura_atlante.dart';
import 'allenamento.dart';
import '../widget/sigillo_stellare.dart';
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import 'partita.dart';

part 'storie.dart';

(String, Emblema, Color) _copertina(Object? taglia) => switch (taglia) {
  'grande' => ('cittadella', Emblema.arena, Color(0xFFFFC782)),
  'medio' => ('lanterne', Emblema.festa, Color(0xFFD8A9FF)),
  _ => ('atlante', Emblema.atlante, kCiano),
};

String _temaAlbum(Map dati) {
  final tema = (dati['tema'] ?? '').toString().trim();
  if (tema.isNotEmpty) return tema;
  final categorie = (dati['categorie'] as Map? ?? {}).entries.toList()
    ..sort((a,b) => (b.value as num).compareTo(a.value as num));
  return categorie.isEmpty ? (dati['titolo'] ?? 'Atlante delle parole').toString() : categorie.first.key.toString();
}
String _arteAlbum(Map dati) {
  if (dati['racconto'] is Map) return (dati['racconto']['scena'] ?? 'osservatorio').toString();
  final tema = _temaAlbum(dati).toLowerCase();
  if(RegExp('geograf|viagg|città|paes').hasMatch(tema)) return 'atlante';
  if(RegExp('stori|regni|castell').hasMatch(tema)) return 'castello';
  if(RegExp('musica|arte|teatro').hasMatch(tema)) return 'anfiteatro';
  if(RegExp('scienz|spazio|cielo').hasMatch(tema)) return 'osservatorio';
  const scene=['lanterne','orizzonte','cittadella','avventura','atlante'];
  return scene[FiguraAtlante.seme(tema)%scene.length];
}
String _identitaAlbum(Map dati) => dati['id']?.toString() ?? _temaAlbum(dati);

bool _albumIndagine(Map p) => RegExp(r'detective|indagin|giall[oi]|mister[oi]|delitt|investig',
    caseSensitive: false).hasMatch("${p['titolo']} ${_temaAlbum(p)} ${p['racconto']?['genere'] ?? ''}");

class _ProveFascicolo extends StatelessWidget {
  final int prove;
  const _ProveFascicolo(this.prove);
  @override
  Widget build(BuildContext context) => Center(child: Transform.rotate(angle: -.08,
    child: DecoratedBox(decoration: BoxDecoration(color: const Color(0xFF3B2933),
      border: Border.all(color: const Color(0xFFDCBC91), width: 2), borderRadius: BorderRadius.circular(4)),
      child: Padding(padding: const EdgeInsets.all(4), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.fingerprint, color: Color(0xFFFFDC9A), size: 23),
        Text(prove < 0 ? 'Dossier' : '$prove prove', style: const TextStyle(color: kOroChiaro, fontSize: 11)),
      ])))));
}

class _Frontespizio extends StatelessWidget {
  final String taglia;
  final double altezza;
  final Map? dati;
  final List<bool>? progressi;
  const _Frontespizio(this.taglia, {this.altezza = 96,this.dati,this.progressi});
  @override
  Widget build(BuildContext context) {
    final (scena, segno, colore) = _copertina(taglia);
    return Container(height: altezza, alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
        image: DecorationImage(image: AssetImage(kImgArte(dati==null ? scena : _arteAlbum(dati!))), fit: BoxFit.cover,
          colorFilter: const ColorFilter.mode(Color(0x44160D2E), BlendMode.srcATop)),
        border: Border.all(color: colore)),
      child: dati==null ? SigilloStellare(segno, colore, altezza * .63) :
        _albumIndagine(dati!) ? _ProveFascicolo(progressi?.where((v) => v).length ?? -1) :
        FiguraAtlante(identita:_identitaAlbum(dati!), accese:progressi ?? List.filled(7,true),
          prossima: progressi?.indexOf(false), altezza:altezza));
  }
}

/// Il server restituisce soltanto pacchetti completi e approvati.
class EspansioniNegozio extends StatefulWidget {
  final Gioco gioco;
  final bool storie, soloBiblioteca;
  @visibleForTesting final List<Map<String, dynamic>>? catalogoProva;
  const EspansioniNegozio({super.key, required this.gioco, this.storie = false, this.soloBiblioteca = false, this.catalogoProva});
  @override
  State<EspansioniNegozio> createState() => _EspansioniNegozioState();
}

class _EspansioniNegozioState extends State<EspansioniNegozio> {
  List<Map<String, dynamic>> _pacchetti = [];
  bool _occupato = false, _caricamento = false;
  String? _errore, _tokenLista;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    if (widget.catalogoProva != null) { setState(() => _pacchetti = widget.catalogoProva!); return; }
    final token = widget.gioco.account.token;
    if (_tokenLista != token) { _tokenLista = token; _pacchetti = []; }
    if (token == null) { setState(() { _pacchetti = []; _errore = null; _caricamento = false; }); return; }
    setState(() { _caricamento = true; _errore = null; });
    final (j, e) = await widget.gioco.account.acc('espansioni');
    if (!mounted || token != widget.gioco.account.token) return;
    setState(() {
      _caricamento = false;
      if (e != null || j == null) _errore = 'Catalogo non disponibile.';
    });
    if (!mounted || e != null || j == null) return;
    setState(() => _pacchetti = [
      for (final x in j['pacchetti'] as List? ?? const [])
        if (x is Map && (x['stato'] == 'pronto' || x['possiede']==true)) Map<String, dynamic>.from(x),
    ]);
  }

  void _avvisa(String testo) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo)));

  Enigma? _demo(Map dati) {
    if (dati['demo'] is Map) return Enigma.daJson(Map<String, dynamic>.from(dati['demo']));
    final g=widget.gioco;
    final categorie=(dati['categorie'] as Map? ?? {}).keys.map((v)=>v.toString().toLowerCase()).toSet();
    final tema=_temaAlbum(dati).toLowerCase();
    final base=g.catalogo.liberi.where((e)=>e.indizi.isNotEmpty && !g.catalogoFermi.contains(e.id)).toList();
    final affini=base.where((e)=>g.temaDi(e)?.toLowerCase()==tema ||
      categorie.contains(e.categoria?.toLowerCase()) || categorie.contains(g.categorie.di(e)?.$1.toLowerCase())).toList();
    final lista=affini.isEmpty ? base : affini;
    return lista.isEmpty ? null : lista[FiguraAtlante.seme("${dati['id']} · ${_temaAlbum(dati)}")%lista.length];
  }

  Future<void> _acquista(Map<String, dynamic> pacchetto) async {
    if (_occupato || !widget.gioco.account.registrato) {
      _avvisa('Accedi al profilo per acquistare un’espansione.');
      return;
    }
    final costo = (pacchetto['prezzoMonete'] as num? ?? 0).toInt();
    if (costo <= 0) return;
    final demo = _demo(pacchetto);
    final scelta = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF201941),
        scrollable: true,
        title: Text((pacchetto['titolo'] ?? 'Espansione').toString(), style: serif(21)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Frontespizio((pacchetto['taglia'] ?? 'piccolo').toString(), dati:pacchetto),
          Text(_temaAlbum(pacchetto),style:serif(18)),
          const SizedBox(height: 12),
          if ((pacchetto['descrizione'] ?? '').toString().isNotEmpty)
            Text(pacchetto['descrizione'].toString(), style: const TextStyle(color: kTesto)),
          if (pacchetto['racconto'] is Map) ...[
            const SizedBox(height: 10),
            Text(pacchetto['racconto']['prologo'].toString()),
            for (final c in pacchetto['racconto']['capitoli'] as List) Text('✦ ${c['titolo']} · ${c['tappe']} tappe'),
            Text('Ricordo finale: ${pacchetto['racconto']['premio']}'),
          ],
          const SizedBox(height: 6),
          Text('$costo monete · Gli enigmi resteranno nella tua collezione.', style: const TextStyle(color: kOroChiaro)),
        ]),
        actions: [
          if (demo != null) TextButton(onPressed: () => Navigator.pop(c, 'demo'),
              child: Text(pacchetto['demo'] is Map ? 'Gioca la prima tappa gratuita' : 'Prova un enigma gratuito')),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Indietro')),
          FilledButton(onPressed: () => Navigator.pop(c, 'compra'), child: Text('Acquista · $costo monete')),
        ],
      ),
    );
    if (!mounted) return;
    if (scelta == 'demo' && demo != null) {
      if (widget.gioco.prossimoSolo != null) return _avvisa(Gioco.avvisoPercorsoSolo);
      if (pacchetto['demo'] is Map) { await _provaStoria(pacchetto); }
      else { await Navigator.push(context, MaterialPageRoute(builder: (pagina) => Allenamento(
        gioco: widget.gioco, enigma: demo, titolo: 'Enigma dimostrativo', esci: () => Navigator.pop(pagina),
        azioni: (_) => PulsanteOro('Torna all’album', onTap: () => Navigator.pop(pagina))))); }
    } else if (scelta == 'compra') { await _compra(pacchetto); }
  }

  Future<void> _provaStoria(Map<String, dynamic> p) async {
    if (widget.gioco.prossimoSolo != null) return _avvisa(Gioco.avvisoPercorsoSolo);
    if (_occupato || p['demo'] is! Map || p['possiede'] == true) return;
    final e = _demo(p)!;
    final g = widget.gioco, account = g.account.codice;
    Future<void>? registrazione;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataPartita(
      gioco: g, enigma: e, modo: Modo.classic, titolo: 'PRIMA TAPPA GRATUITA',
      etichettaUscita: 'Espansione', etichettaContinua: 'Continua', avventura: true,
      onFine: (risultato) { registrazione = g.account.accInCoda('espansione-tappa', {
        'id': p['id'], 'demo': true, 'enigma': e.id, 'risolta': risultato.risolta,
        'parola': risultato.risolta ? e.parola : '', 'account': account}); })));
    if (registrazione == null) return;
    await registrazione;
    if (!mounted || g.account.codice != account) return;
    await _fineDemo(p);
  }

  Future<void> _fineDemo(Map<String, dynamic> p) async {
    final compra = await showDialog<bool>(context: context, builder: (c) => _FinaleDemo(pacchetto: p));
    if (!mounted) return;
    if (compra == true) { await _compra(p); return; }
    if (compra == false && widget.soloBiblioteca) { Navigator.pop(context); return; }
    if (compra == false && !widget.storie) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataStorie(gioco: widget.gioco)));
    }
    if (mounted) await _carica();
  }

  Future<void> _compra(Map<String, dynamic> pacchetto) async {
    if (_occupato || !widget.gioco.account.registrato || pacchetto['possiede'] == true) return;
    setState(() => _occupato = true);
    final (j, err) = await widget.gioco.account.acc('espansione-acquista', {'id': pacchetto['id']});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (j != null) await widget.gioco.account.aggiorna();
    if (!mounted) return;
    setState(() => _occupato = false);
    _avvisa(err ?? (j == null ? 'Acquisto non disponibile.' : 'Espansione sbloccata!'));
    if (j == null || err != null) return;
    await _carica();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    for (final aggiornato in _pacchetti) {
      if (aggiornato['id'] == pacchetto['id'] && aggiornato['possiede'] == true) {
        await _apri(aggiornato, riprendi: widget.storie);
        break;
      }
    }
  }

  List<Enigma> _enigmiAlbum(Map pacchetto) {
    final enigmi = <Enigma>[];
    for (final dato in pacchetto['enigmi'] as List? ?? const []) {
      try {
        final Enigma? enigma = dato is Map
            ? Enigma.daJson(Map<String, dynamic>.from(dato))
            : widget.gioco.catalogo.perId(dato.toString());
        if (enigma != null) enigmi.add(enigma);
      } catch (_) {}
    }
    return enigmi;
  }

  Future<void> _apri(Map<String, dynamic> pacchetto, {bool riprendi = false}) async {
    if (pacchetto['possiede'] != true) {
      await _acquista(pacchetto);
      return;
    }
    if (widget.gioco.prossimoSolo != null) return _avvisa(Gioco.avvisoPercorsoSolo);
    final enigmi = _enigmiAlbum(pacchetto);
    if (!mounted) return;
    if (enigmi.isEmpty) {
      _avvisa('Contenuti non ancora scaricati. Riprova quando sei online.');
      return;
    }
    final riduci = MediaQuery.disableAnimationsOf(context);
    await Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: riduci ? Duration.zero : const Duration(milliseconds: 460),
      reverseTransitionDuration: riduci ? Duration.zero : const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => pacchetto['avventura'] is Map
        ? SchermataAvventuraEspansione(gioco: widget.gioco, pacchetto: pacchetto, enigmi: enigmi, riprendi: riprendi)
        : _AlbumEspansione(gioco: widget.gioco, pacchetto: pacchetto, enigmi: enigmi, riprendi: riprendi),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation,
        child: ScaleTransition(scale: Tween(begin: .93, end: 1.0).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)), child: child)),
    ));
    if (mounted) await _carica();
  }

  @override
  Widget build(BuildContext context) => widget.storie ? _paginaStorie(context) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 20, 2, 8),
          child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text('Espansioni di SUREKSI', style: serif(21, color: kOroTitolo)),
            TextButton.icon(icon: const Icon(Icons.auto_stories_outlined, size: 18), label: const Text('Apri Storie'), onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataStorie(gioco: widget.gioco)));
              if (mounted) await _carica();
            })]),
        ),
        if (_caricamento && _pacchetti.isEmpty)
          const LinearProgressIndicator(semanticsLabel: 'Caricamento delle espansioni')
        else if (_errore != null)
          TextButton.icon(onPressed: _carica, icon: const Icon(Icons.refresh), label: Text('$_errore Riprova'))
        else if (_pacchetti.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), image: DecorationImage(image: AssetImage(kImgArte('emporio')), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Color(0xA515142A), BlendMode.srcATop)),
                border: Border.all(color: const Color(0xFF815CB6))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                for (final taglia in const ['piccolo', 'medio', 'grande'])
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(children: [
                      _Frontespizio(taglia, altezza: 64),
                      const SizedBox(height: 4),
                      Text(taglia, style: const TextStyle(color: kOroChiaro, fontSize: 13)),
                    ]))),
              ]),
              const SizedBox(height: 12),
              Text(widget.gioco.account.registrato ? 'Nuovi universi in preparazione' : 'Espansioni e collezione', style: serif(18)),
              const SizedBox(height: 4),
              Text(widget.gioco.account.registrato ? 'I prossimi album appariranno qui quando gli enigmi saranno pronti.' :
                'Le tue espansioni si conservano nel tuo account.', style: const TextStyle(color: kTesto)),
              if (!widget.gioco.account.registrato) TextButton(onPressed: () => Navigator.push(context, rottaBenvenuto(widget.gioco)), child: const Text('Accedi o crea account')),
            ]),
          )
        else
          SizedBox(
            height: 198 + 94 * (MediaQuery.textScalerOf(context).scale(1) - 1).clamp(0, 3),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _pacchetti.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _CartaEspansione(dati: _pacchetti[i], onTap: _occupato ? null : () => _apri(_pacchetti[i])),
            ),
          ),
      ]);
}

class _CartaEspansione extends StatelessWidget {
  final Map<String, dynamic> dati;
  final VoidCallback? onTap;
  const _CartaEspansione({required this.dati, this.onTap});

  @override
  Widget build(BuildContext context) {
    final taglia = (dati['taglia'] ?? 'piccolo').toString();
    final (_, segno, colore) = _copertina(taglia);
    final scena=_arteAlbum(dati);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 176,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          image: DecorationImage(image: AssetImage(kImgArte(scena)), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Color(0x8B121027), BlendMode.srcATop)),
          border: Border.all(color: colore, width: 1.3),
          boxShadow: [BoxShadow(color: colore.withValues(alpha: .3), blurRadius: 16)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SigilloStellare(segno, colore, 38),
            const Spacer(),
            Text(taglia.toUpperCase(), style: TextStyle(color: colore, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
          ]),
          Expanded(child: FiguraAtlante(identita:_identitaAlbum(dati), accese:List.filled(7,true), altezza:34)),
          Text((dati['titolo'] ?? 'Nuova costellazione').toString(), maxLines: 2, overflow: TextOverflow.ellipsis,
              style: serif(19, color: kTesto)),
          const SizedBox(height: 4),
          Text(((dati['numeroEnigmi'] as num?)?.toInt() ?? (dati['enigmi'] as List? ?? const []).length).toString() + (dati['racconto'] is Map ? ' tappe narrative · ricordo finale' : ' enigmi da esplorare'),
              style: const TextStyle(color: kTesto, fontSize: 12)),
          const SizedBox(height: 8),
          dati['possiede'] == true
              ? const Text('GIOCA ›', style: TextStyle(color: kCiano, fontWeight: FontWeight.w900))
              : Monete((dati['prezzoMonete'] as num? ?? 0).toInt(), dimensione: 15),
        ]),
      ),
    );
  }
}

class _AlbumEspansione extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic> pacchetto;
  final List<Enigma> enigmi;
  final bool riprendi;
  const _AlbumEspansione({required this.gioco, required this.pacchetto, required this.enigmi, required this.riprendi});
  @override
  State<_AlbumEspansione> createState() => _AlbumEspansioneState();
}

class _AlbumEspansioneState extends State<_AlbumEspansione> {
  @override
  void initState() {
    super.initState();
    if (widget.riprendi) WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final prossima = widget.enigmi.where((e) => !widget.gioco.progressi.risolti.contains(e.id)).firstOrNull;
      if (prossima != null) _gioca(prossima);
    });
  }

  Future<void> _gioca(Enigma enigma) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: widget.gioco, enigma: enigma, modo: Modo.classic,
        titolo: 'ESPANSIONE · ${widget.pacchetto['titolo'] ?? ''}'),
    ));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'emporio', child: SafeArea(child: Column(children: [
          TestataScena(arte: _arteAlbum(widget.pacchetto), child: Row(children: [
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
            Expanded(child: Text((widget.pacchetto['titolo'] ?? 'Espansione').toString(), style: serif(22))),
          ])),
          Expanded(child: ListView(padding: const EdgeInsets.all(16), children: [
            Pannello(child: Column(children: [
              _Frontespizio((widget.pacchetto['taglia'] ?? 'piccolo').toString(),dati:widget.pacchetto,
                progressi:[for(final enigma in widget.enigmi) widget.gioco.progressi.risolti.contains(enigma.id)]),
              Text(_temaAlbum(widget.pacchetto),style:serif(19)),
              Text('${widget.enigmi.where((e)=>widget.gioco.progressi.risolti.contains(e.id)).length} di ${widget.enigmi.length} stelle accese'),
              const SizedBox(height: 8),
              Text((widget.pacchetto['descrizione'] ?? 'Una nuova costellazione di parole.').toString(), textAlign: TextAlign.center,
                  style: const TextStyle(color: kTesto, height: 1.4)),
            ])),
            const SizedBox(height: 12),
            for (var i = 0; i < widget.enigmi.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  tileColor: const Color(0xFF211A45),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: kViola)),
                  leading: Icon(widget.gioco.progressi.risolti.contains(widget.enigmi[i].id) ? Icons.star_rounded : Icons.auto_awesome_outlined, color: kOro),
                  title: Text(widget.gioco.progressi.risolti.contains(widget.enigmi[i].id) ? widget.enigmi[i].parola : 'Enigma ' + (i + 1).toString(),
                      style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                  subtitle: Text(widget.gioco.progressi.risolti.contains(widget.enigmi[i].id) ? 'Completato · rigiocabile' : 'Da scoprire',
                      style: const TextStyle(color: kSmorto)),
                  trailing: const Icon(Icons.chevron_right, color: kOroChiaro),
                  onTap: () => _gioca(widget.enigmi[i]),
                ),
              ),
          ])),
        ]))),
      );
}
