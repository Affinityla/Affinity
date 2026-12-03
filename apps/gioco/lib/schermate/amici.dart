import 'benvenuto.dart' show InvitoAccount;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'modalita.dart' show SchermataDuello;
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/condividi.dart';
import '../widget/qr_amico.dart';
import 'filo.dart';
import 'partita.dart';
import 'sociale.dart';
import 'club.dart';

/// Idea 94, 95, 27: amici con il codice AFF-…, sfide dirette (stesso enigma, vince chi usa
/// meno indizi), Filo condiviso (stessi 5 enigmi) e inviti con premio.
class SchermataAmici extends StatefulWidget {
  final Gioco gioco;

  /// Solo per le foto di prova.
  final Map<String, dynamic>? amiciProva, sfideProva, invitiProva;
  const SchermataAmici({super.key, required this.gioco, this.amiciProva, this.sfideProva, this.invitiProva});
  @override
  State<SchermataAmici> createState() => _SchermataAmiciState();
}

class _SchermataAmiciState extends State<SchermataAmici> {
  Gioco get g => widget.gioco;
  Map<String, dynamic>? _amici, _sfide, _inviti;
  String? _erroreAmici, _erroreSfide, _erroreInviti;
  bool _aggiornamento = false;
  final _codice = TextEditingController();
  final _enigmaCondiviso = TextEditingController();

  bool get _prova => widget.amiciProva != null;

  @override
  void initState() {
    super.initState();
    _aggiorna();
  }

  @override
  void dispose() {
    _codice.dispose();
    _enigmaCondiviso.dispose();
    super.dispose();
  }

  Future<void> _aggiorna() async {
    if (_prova) {
      setState(() {
        _amici = widget.amiciProva;
        _sfide = widget.sfideProva ?? {};
        _inviti = widget.invitiProva ?? {};
      });
      return;
    }
    if (!g.account.registrato || _aggiornamento) return;
    _aggiornamento = true;
    try {
      final (amici, sfide, inviti) = await (
        g.account.acc('amici'), g.account.acc('sfide'), g.account.acc('inviti'),
      ).wait;
      if (!mounted) return;
      setState(() {
        _amici = amici.$1;
        _erroreAmici = amici.$2;
        _sfide = sfide.$1;
        _erroreSfide = sfide.$2;
        _inviti = inviti.$1;
        _erroreInviti = inviti.$2;
      });
    } finally {
      _aggiornamento = false;
    }
  }

  void _messaggio(String t, {bool errore = false}) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t), backgroundColor: errore ? const Color(0xFF5A1F2A) : const Color(0xFF241C3A)));

  Future<void> _aggiungi() async {
    final c = _codice.text.trim();
    if (c.isEmpty) return;
    final (j, e) = await g.account.acc('amico-aggiungi', {'codice': c});
    if (!mounted) return;
    if (e != null) return _messaggio(e, errore: true);
    _codice.clear();
    setState(() => _amici = {...?_amici, 'amici': j!['amici']});
    _messaggio('Amico aggiunto!');
  }

  Future<void> _sfida(String nick) async {
    if (g.prossimoSolo != null) return _messaggio(Gioco.avvisoPercorsoSolo);
    final tipo = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 20,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Sfida @$nick', style: serif(20)),
            ListTile(
              leading: const Icon(Icons.bolt, color: kOro),
              title: const Text('Duello dal vivo', style: TextStyle(color: kTesto)),
              subtitle: const Text('Gli arriva l\'invito: quando accetta giocate lo stesso enigma insieme', style: TextStyle(color: kSmorto, fontSize: 12.5)),
              onTap: () => Navigator.pop(c, 'vivo'),
            ),
            ListTile(
              leading: const Icon(Icons.linear_scale, color: kCiano),
              title: const Text('Filo condiviso', style: TextStyle(color: kTesto)),
              subtitle: const Text('Gli stessi 5 enigmi a tema: poi confrontate i percorsi', style: TextStyle(color: kSmorto, fontSize: 12.5)),
              onTap: () => Navigator.pop(c, 'filo'),
            ),
          ]),
        ),
      ),
    );
    if (tipo == null) return;
    if (tipo == 'vivo') {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataDuello(gioco: g, invita: nick)));
      return;
    }
    final e = tipo == 'enigma' ? g.enigmaPerTe() : null;
    final (j, err) = await g.account.acc('sfida-crea', {
      'nick': nick,
      'tipo': tipo,
      if (e != null) 'enigma': e.id,
      if (tipo == 'filo') 'seme': math.Random().nextInt(999999999) + 1,
    });
    if (!mounted) return;
    if (err != null) return _messaggio(err, errore: true);
    _messaggio('Sfida lanciata a @$nick: ora tocca a te giocarla!');
    await _gioca(Map<String, dynamic>.from(j!['sfida'] as Map));
  }

  Future<void> _gioca(Map<String, dynamic> sf) async {
    if (g.prossimoSolo != null) return _messaggio(Gioco.avvisoPercorsoSolo);
    final avversario = sf['avversario'];
    Map<String, dynamic>? esito;
    if (sf['tipo'] == 'filo') {
      final f = Filo.crea(g.catalogo.liberi, g.temaDi, {}, rnd: math.Random((sf['seme'] as num).toInt()));
      if (f == null) return;
      final inizio = DateTime.now();
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataFilo(gioco: g, filo: f)));
      if (!f.finito) return _messaggio('Il Filo non è finito: la sfida resta aperta.');
      esito = {
        'punti': f.trovate * 20 + (f.indovinato ? (6 - (f.ipotesiDopo ?? 5)) * 10 : 0),
        'secondi': DateTime.now().difference(inizio).inSeconds,
        'risolta': f.trovate == f.enigmi.length,
        'percorso': '${f.trovate}/${f.enigmi.length} trovate${f.indovinato ? ', tema indovinato dopo ${f.ipotesiDopo}' : ''}',
      };
    } else {
      final e = g.catalogo.perId(sf['enigma'].toString());
      if (e == null) return _messaggio('Questo enigma non c\'è sul tuo telefono: aggiorna l\'app.', errore: true);
      await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => SchermataPartita(
          gioco: g,
          enigma: e,
          modo: Modo.classic,
          titolo: 'SFIDA CON @${avversario.toString().toUpperCase()}',
          onFine: (p) => esito = {'risolta': p.risolta, 'indizi': p.indiziUsati, 'tentativi': p.tentativi.length, 'secondi': p.durata.inSeconds},
        ),
      ));
    }
    if (esito == null || !mounted) return;
    final (j, err) = await g.account.acc('sfida-esito', {'id': sf['id'], ...esito!});
    if (err == null && g.progressi.posseduti.add('medaglia_amicizia')) await g.progressi.salva();
    if (!mounted) return;
    if (err != null) return _messaggio(err, errore: true);
    final v = Map<String, dynamic>.from(j!['sfida'] as Map);
    _messaggio(switch (v['esito']) {
      'vinta' => 'Hai vinto contro @$avversario! +30 monete in arrivo',
      'persa' => '@$avversario ha fatto meglio questa volta',
      'pari' => 'Pareggio con @$avversario',
      _ => 'Fatto! Aspettiamo che giochi @$avversario',
    });
    _aggiorna();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          body: Cosmo(scena: 'lanterne', 
            child: SafeArea(
              child: Column(children: [
                TestataScena(arte: 'lanterne', child: Row(children: [
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                  Expanded(child: Text('Amici e sfide', style: serif(24))),
                ])),
                if (!g.account.registrato && !_prova)
                  Expanded(child: InvitoAccount(g, 'Accedi per aggiungere amici, invitarli e sfidarli.'))
                else ...[
                  const TabBar(
                    indicatorColor: kOro,
                    labelColor: kOroChiaro,
                    unselectedLabelColor: kSmorto,
                    dividerColor: Color(0x45D5AF6A),
                    tabs: [Tab(text: 'Amici'), Tab(text: 'Sfide'), Tab(text: 'Invita')],
                  ),
                  Expanded(
                    child: TabBarView(children: [_schedaAmici(), _schedaSfide(), _schedaInviti()]),
                  ),
                ],
              ]),
            ),
          ),
        ),
      );

  Widget _codiceMio(String? codice) => Pannello(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Il tuo codice amico', style: TextStyle(color: kSmorto, fontSize: 12.5)),
              Text(codice ?? '…', style: serif(22, spacing: .08)),
            ]),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_2, color: kOroChiaro),
            onPressed: codice == null ? null : () => mostraQrAmico(context, codice: codice, nick: g.account.nick),
          ),
          IconButton(
            icon: const Icon(Icons.copy, color: kOroChiaro),
            onPressed: codice == null
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: codice));
                    _messaggio('Codice copiato');
                  },
          ),
          Builder(
            builder: (b) => IconButton(
              icon: const Icon(Icons.share, color: kOroChiaro),
              onPressed: codice == null
                  ? null
                  : () => condividi(b, 'Gioca con me ad AFFINITY! Quando crei l\'account inserisci il mio codice $codice: '
                      'dopo 5 partite riceviamo 100 monete a testa.'),
            ),
          ),
        ]),
      );

  Future<void> _giocaCondiviso() async {
    if (g.prossimoSolo != null) return _messaggio(Gioco.avvisoPercorsoSolo);
    var t = _enigmaCondiviso.text.trim();
    final i = t.indexOf('/e/');
    if (i >= 0) t = Uri.decodeComponent(t.substring(i + 3).split(RegExp(r'[?#\s]')).first);
    final e = g.catalogo.perId(t);
    if (e == null) {
      _messaggio('Non trovo questo enigma: forse il tuo amico ha una versione più nuova del gioco.', errore: true);
      return;
    }
    _enigmaCondiviso.clear();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'ENIGMA CONDIVISO'),
    ));
    if (mounted) setState(() {});
  }

  Widget _schedaAmici() {
    if (_amici == null) {
      return _erroreAmici != null
          ? ErroreCaricamento(_erroreAmici!, riprova: _aggiorna)
          : const Center(child: CircularProgressIndicator(color: kOro));
    }
    final l = [for (final x in _amici!['amici'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        _codiceMio(_amici!['codice'] as String?),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _codice,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(color: kTesto),
              decoration: InputDecoration(
                hintText: 'Codice AFF-… o @nickname',
                filled: true,
                fillColor: const Color(0xFF15122C),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 110, child: PulsanteOro('Aggiungi', altezza: 50, dimensione: 15, onTap: _aggiungi)),
        ]),
        const SizedBox(height: 14),
        // idea 6: un enigma condiviso da un amico (link o codice)
        Text('Gioca un enigma condiviso', style: serif(17)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _enigmaCondiviso,
              style: const TextStyle(color: kTesto),
              decoration: InputDecoration(
                hintText: 'Incolla il link o il codice',
                filled: true,
                fillColor: const Color(0xFF15122C),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 110, child: PulsanteOro('Gioca', altezza: 50, dimensione: 15, onTap: _giocaCondiviso)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataAttivita(gioco: widget.gioco))),
              icon: const Icon(Icons.dynamic_feed_outlined, color: kOroChiaro, size: 18),
              label: const Text('Attività', style: TextStyle(color: kOroChiaro)),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: kBordoOro)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataClub(gioco: widget.gioco))),
              icon: const Icon(Icons.shield_outlined, color: kOroChiaro, size: 18),
              label: const Text('Club', style: TextStyle(color: kOroChiaro)),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: kBordoOro)),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        if (l.isEmpty) const Text('Ancora nessun amico: scambiatevi i codici!', textAlign: TextAlign.center, style: TextStyle(color: kSmorto)),
        for (final a in l)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1738),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF3F3578)),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataProfiloPubblico(gioco: widget.gioco, nick: a['nick'].toString()))),
                    child: Text('@${a['nick']} ›', style: const TextStyle(color: kTesto, fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                  Text('Livello ${a['livello']} · livello onesto ${a['elo']}', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                ]),
              ),
              SizedBox(width: 96, child: PulsanteOro('Sfida', altezza: 38, dimensione: 14, onTap: () => _sfida(a['nick'].toString()))),
            ]),
          ),
      ]),
    );
  }

  Widget _schedaSfide() {
    final l = [for (final x in _sfide?['sfide'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    if (_erroreSfide != null) return ErroreCaricamento(_erroreSfide!, riprova: _aggiorna);
    if (_sfide == null) return const Center(child: CircularProgressIndicator(color: kOro));
    if (l.isEmpty) {
      return const Center(
          child: Text('Nessuna sfida. Sfida un amico dalla scheda Amici!', style: TextStyle(color: kSmorto), textAlign: TextAlign.center));
    }
    String riga(Map? e, bool filo) => e == null
        ? 'deve ancora giocare'
        : e['fatto'] == true
            ? 'ha già giocato'
            : filo
                ? '${e['percorso']} · ${e['punti']} punti'
                : e['risolta'] == true
                    ? '${e['indizi']} indizi, ${e['tentativi']} tentativi'
                    : 'non trovata';
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        for (final s in l)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1738),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: switch (s['esito']) {
                'vinta' => const Color(0xFF7BE0A0),
                'persa' => const Color(0xFFFF8A8A),
                _ => s['mio'] == null ? kOro : const Color(0xFF3F3578),
              }),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(s['tipo'] == 'filo' ? Icons.linear_scale : Icons.bolt, color: kOro, size: 20),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('${s['tipo'] == 'filo' ? 'Filo condiviso' : 'Sfida'} con @${s['avversario']}',
                        style: const TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700))),
                if (s['esito'] != null)
                  Text(
                      switch (s['esito']) {
                        'vinta' => 'VINTA',
                        'persa' => 'PERSA',
                        _ => 'PARI',
                      },
                      style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w800, letterSpacing: 1)),
              ]),
              const SizedBox(height: 6),
              Text('Tu: ${riga(s['mio'] as Map?, s['tipo'] == 'filo')}', style: const TextStyle(color: kSmorto, fontSize: 13)),
              Text('@${s['avversario']}: ${riga(s['suo'] as Map?, s['tipo'] == 'filo')}', style: const TextStyle(color: kSmorto, fontSize: 13)),
              if (s['mio'] == null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: PulsanteOro('Gioca la sfida', altezza: 40, dimensione: 15, onTap: () => _gioca(s)),
                ),
            ]),
          ),
      ]),
    );
  }

  Widget _schedaInviti() {
    if (_erroreInviti != null) return ErroreCaricamento(_erroreInviti!, riprova: _aggiorna);
    if (_inviti == null) return const Center(child: CircularProgressIndicator(color: kOro));
    final l = [for (final x in _inviti?['invitati'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return ListView(padding: const EdgeInsets.all(14), children: [
      _codiceMio(_inviti?['codice'] as String? ?? _amici?['codice'] as String?),
      const SizedBox(height: 12),
      const Text(
        'Manda il tuo codice a un amico. Quando crea l\'account lo inserisce: dopo le sue prime 5 partite '
        'ricevete 100 monete a testa.',
        style: TextStyle(color: kSmorto, fontSize: 14, height: 1.4),
      ),
      const SizedBox(height: 14),
      for (final x in l)
        ListTile(
          tileColor: const Color(0xFF1B1738),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Icon(x['premiato'] == true ? Icons.check_circle : Icons.hourglass_top,
              color: x['premiato'] == true ? const Color(0xFF7BE0A0) : kSmorto),
          title: Text('@${x['nick']}', style: const TextStyle(color: kTesto)),
          subtitle: Text(x['premiato'] == true ? 'Premio ricevuto' : '${x['partite']}/5 partite',
              style: const TextStyle(color: kSmorto, fontSize: 12.5)),
        ),
    ]);
  }
}
