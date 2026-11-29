import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';

/// Pannello admin (solo account con il ruolo admin):
/// revisione degli enigmi creati da Aehtra e regali ai giocatori.
class SchermataAdmin extends StatefulWidget {
  final Gioco gioco;

  /// Solo per le foto di prova: dati già pronti invece del server.
  final List<Map<String, dynamic>>? enigmiProva;
  final List<Map<String, dynamic>>? utentiProva;
  const SchermataAdmin({super.key, required this.gioco, this.enigmiProva, this.utentiProva});
  @override
  State<SchermataAdmin> createState() => _SchermataAdminState();
}

class _SchermataAdminState extends State<SchermataAdmin> {
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: kInchiostro,
          body: Cosmo(
            child: SafeArea(
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
                  child: Row(children: [
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                    const Icon(Icons.admin_panel_settings_outlined, color: kOro),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Pannello admin', style: serif(22))),
                  ]),
                ),
                const TabBar(
                  indicatorColor: kOro,
                  labelColor: kOroChiaro,
                  unselectedLabelColor: kSmorto,
                  dividerColor: Color(0x45D5AF6A),
                  labelStyle: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                  tabs: [Tab(text: 'Enigmi di Aehtra'), Tab(text: 'Giocatori e regali')],
                ),
                Expanded(
                  child: TabBarView(children: [
                    _Enigmi(gioco: widget.gioco, prova: widget.enigmiProva),
                    _Regali(gioco: widget.gioco, prova: widget.utentiProva),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------- enigmi

class _Enigmi extends StatefulWidget {
  final Gioco gioco;
  final List<Map<String, dynamic>>? prova;
  const _Enigmi({required this.gioco, this.prova});
  @override
  State<_Enigmi> createState() => _EnigmiState();
}

class _EnigmiState extends State<_Enigmi> with AutomaticKeepAliveClientMixin {
  static const _filtri = [
    ('nuovi', 'Da approvare', 'nuovo'),
    ('revisione', 'Da Aehtra', 'revisione'),
    ('tenuti', 'Approvati', 'ok'),
    ('scartati', 'Scartati', 'no'),
    ('tutti', 'Tutti', ''),
  ];
  String _filtro = 'nuovi';
  List<Map<String, dynamic>> _enigmi = [];
  Map<String, dynamic> _conta = {};
  String? _errore;
  bool _carica = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _aggiorna();
  }

  Future<void> _aggiorna() async {
    setState(() {
      _carica = true;
      _errore = null;
    });
    if (widget.prova != null) {
      _enigmi = [for (final e in widget.prova!) if (_filtro == 'tutti' || _stato(e) == _filtri.firstWhere((f) => f.$1 == _filtro).$3) e];
      _conta = {for (final k in ['nuovo', 'ok', 'no', 'revisione']) k: widget.prova!.where((e) => _stato(e) == k).length};
      setState(() => _carica = false);
      return;
    }
    final (j, e) = await widget.gioco.account.gestione('enigmi?filtro=$_filtro');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      if (j != null) {
        _enigmi = [for (final x in j['enigmi'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
        _conta = Map<String, dynamic>.from(j['conta'] as Map? ?? const {});
      }
    });
  }

  static String _stato(Map<String, dynamic> e) => (e['stato'] ?? 'nuovo').toString();

  Future<void> _decidi(Map<String, dynamic> e, String stato) async {
    final prima = _stato(e);
    setState(() {
      e['stato'] = stato;
      if (_filtro != 'tutti') _enigmi.remove(e);
      _conta[prima] = ((_conta[prima] as num?) ?? 1) - 1;
      _conta[stato] = ((_conta[stato] as num?) ?? 0) + 1;
    });
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('enigma', {'id': e['id'], 'stato': stato});
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), backgroundColor: const Color(0xFF5A1F2A)));
      _aggiorna();
    }
  }

  static const _motiviRapidi = [
    'Rivela la parola',
    'Troppo vago',
    'Troppo facile',
    'Falso o impreciso',
    'Fuori posto nella scala',
    'Italiano non corretto',
  ];

  /// Segnala un indizio sbagliato: l'enigma torna ad Aehtra, che lo riscrive e impara dall'errore.
  Future<void> _segnala(Map<String, dynamic> e, int indice) async {
    final indizi = [for (final x in e['indizi'] as List? ?? const []) x.toString()];
    final ctl = TextEditingController();
    String? scelto;
    final motivo = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => StatefulBuilder(
        builder: (c, aggiorna) => Padding(
          padding: EdgeInsets.fromLTRB(10, 10, 10, 10 + MediaQuery.of(c).viewInsets.bottom),
          child: Pannello(
            raggio: 22,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Indizio ${indice + 1} sbagliato', style: serif(21)),
              const SizedBox(height: 6),
              Text('«${indizi[indice]}»', style: const TextStyle(color: kTesto, fontSize: 15, fontStyle: FontStyle.italic, height: 1.35)),
              const SizedBox(height: 12),
              const Text('Perché? Aehtra lo riscrive e impara a non ripetere l\'errore.', style: TextStyle(color: kSmorto, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in _motiviRapidi)
                  ChoiceChip(
                    selected: scelto == m,
                    onSelected: (_) => aggiorna(() => scelto = scelto == m ? null : m),
                    label: Text(m),
                    labelStyle: TextStyle(color: scelto == m ? const Color(0xFF21132A) : kTesto, fontSize: 13),
                    selectedColor: kOro,
                    backgroundColor: const Color(0xFF1B1738),
                    side: const BorderSide(color: Color(0xFF4E4392)),
                    showCheckmark: false,
                  ),
              ]),
              const SizedBox(height: 10),
              TextField(
                controller: ctl,
                maxLength: 160,
                maxLines: 2,
                minLines: 1,
                style: const TextStyle(color: kTesto),
                decoration: InputDecoration(
                  hintText: 'Spiega meglio (facoltativo)',
                  hintStyle: const TextStyle(color: kSmorto),
                  filled: true,
                  fillColor: const Color(0xCC110E26),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              PulsanteOro('Manda ad Aehtra', onTap: () {
                final t = [if (scelto != null) scelto!, if (ctl.text.trim().isNotEmpty) ctl.text.trim()].join(': ');
                if (t.length >= 3) Navigator.pop(c, t);
              }),
            ]),
          ),
        ),
      ),
    );
    ctl.dispose();
    if (motivo == null || !mounted) return;
    final prima = _stato(e);
    setState(() {
      e['stato'] = 'revisione';
      e['segnalati'] = [
        ...[for (final x in e['segnalati'] as List? ?? const []) x].where((x) => x is Map && x['indice'] != indice),
        {'indice': indice, 'indizio': indizi[indice], 'motivo': motivo},
      ];
      if (_filtro != 'tutti' && _filtro != 'revisione' && prima != 'revisione') {
        _enigmi.remove(e);
        _conta[prima] = ((_conta[prima] as num?) ?? 1) - 1;
        _conta['revisione'] = ((_conta['revisione'] as num?) ?? 0) + 1;
      }
    });
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('segnala', {'id': e['id'], 'indice': indice, 'motivo': motivo});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? 'Mandato ad Aehtra: lo riscrive appena il pod è acceso, poi torna qui da approvare.'),
      backgroundColor: err == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
    if (err != null) _aggiorna();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      SizedBox(
        height: 54,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(14, 10, 14, 4), children: [
          for (final f in _filtri)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: _filtro == f.$1,
                onSelected: (_) {
                  _filtro = f.$1;
                  _aggiorna();
                },
                label: Text(f.$3.isEmpty ? f.$2 : '${f.$2} · ${_conta[f.$3] ?? 0}'),
                labelStyle: TextStyle(color: _filtro == f.$1 ? const Color(0xFF21132A) : kTesto, fontWeight: FontWeight.w600),
                selectedColor: kOro,
                backgroundColor: const Color(0xFF1B1738),
                side: const BorderSide(color: Color(0xFF4E4392)),
                showCheckmark: false,
              ),
            ),
        ]),
      ),
      Expanded(
        child: _carica
            ? const Center(child: CircularProgressIndicator(color: kOro))
            : _errore != null
                ? _Messaggio(icona: Icons.wifi_off, testo: _errore!, onRiprova: _aggiorna)
                : _enigmi.isEmpty
                    ? _Messaggio(
                        icona: Icons.task_alt,
                        testo: switch (_filtro) {
                          'nuovi' => 'Nessun enigma da approvare.\nAehtra ne crea altri quando accendi il pod.',
                          'revisione' => 'Nessun enigma in revisione.\nQui vedi quelli che hai rimandato ad Aehtra.',
                          _ => 'Nessun enigma qui.',
                        },
                        onRiprova: _aggiorna)
                    : RefreshIndicator(
                        color: kOro,
                        onRefresh: _aggiorna,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                          itemCount: _enigmi.length,
                          itemBuilder: (_, i) => _CartaEnigma(
                            e: _enigmi[i],
                            onTieni: () => _decidi(_enigmi[i], 'ok'),
                            onScarta: () => _decidi(_enigmi[i], 'no'),
                            onSegnala: (k) => _segnala(_enigmi[i], k),
                          ),
                        ),
                      ),
      ),
    ]);
  }
}

class _CartaEnigma extends StatelessWidget {
  final Map<String, dynamic> e;
  final VoidCallback onTieni, onScarta;
  final void Function(int indice) onSegnala;
  const _CartaEnigma({required this.e, required this.onTieni, required this.onScarta, required this.onSegnala});

  @override
  Widget build(BuildContext context) {
    final indizi = [for (final x in e['indizi'] as List? ?? const []) x.toString()];
    final stato = (e['stato'] ?? 'nuovo').toString();
    final segnalati = {
      for (final x in e['segnalati'] as List? ?? const [])
        if (x is Map) (x['indice'] as num).toInt(): x['motivo'].toString()
    };
    // ultima revisione di Aehtra per ogni indizio (prima → dopo)
    final rivisti = <int, Map>{};
    for (final x in e['storia'] as List? ?? const []) {
      if (x is Map) rivisti[(x['indice'] as num).toInt()] = x;
    }
    final extra = [
      if (e['tema'] != null) e['tema'].toString(),
      if (e['creato'] != null) e['creato'].toString().split('T').first,
      if ((e['rivisto'] as num? ?? 0) > 0) 'rivisto da Aehtra',
    ];
    final (etichetta, colore) = switch (stato) {
      'ok' => ('APPROVATO', const Color(0xFF7BE0A0)),
      'no' => ('SCARTATO', const Color(0xFFFF9B9B)),
      'revisione' => ('DA AEHTRA', const Color(0xFFFFC46B)),
      _ => ('', kSmorto),
    };
    return Pannello(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(e['parola'].toString().toUpperCase(), style: serif(24, spacing: .12))),
          if (etichetta.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: colore.withValues(alpha: .18)),
              child: Text(etichetta, style: TextStyle(color: colore, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
        ]),
        if (extra.isNotEmpty) Text(extra.join(' · '), style: const TextStyle(color: kSmorto, fontSize: 12.5)),
        const SizedBox(height: 10),
        for (var i = 0; i < indizi.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 24, child: Text('${i + 1}', style: serif(15, color: kOro, spacing: 0))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (rivisti[i] != null && stato != 'revisione')
                    Text(rivisti[i]!['prima'].toString(),
                        style: const TextStyle(color: Color(0xFFFF9B9B), fontSize: 13, decoration: TextDecoration.lineThrough, height: 1.3)),
                  Text(indizi[i],
                      style: TextStyle(
                          color: segnalati.containsKey(i) ? const Color(0xFFFFC46B) : (rivisti[i] != null ? const Color(0xFF7BE0A0) : kTesto),
                          fontSize: 15,
                          height: 1.3)),
                  if (segnalati.containsKey(i))
                    Text('⚠ ${segnalati[i]}', style: const TextStyle(color: Color(0xFFFFC46B), fontSize: 12.5)),
                  if (rivisti[i] != null && stato != 'revisione')
                    Text('Aehtra ha corretto: ${rivisti[i]!['motivo']}', style: const TextStyle(color: kSmorto, fontSize: 12)),
                ]),
              ),
              if (stato != 'revisione')
                GestureDetector(
                  onTap: () => onSegnala(i),
                  child: const Padding(
                    padding: EdgeInsets.only(left: 6, top: 1),
                    child: Icon(Icons.flag_outlined, color: Color(0xFFFFC46B), size: 21),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 12),
        if (stato == 'revisione')
          const Text('Aehtra sta riscrivendo gli indizi segnalati: appena ha finito l\'enigma torna in «Da approvare».',
              style: TextStyle(color: kSmorto, fontSize: 13, height: 1.35))
        else
          Row(children: [
            Expanded(
              child: _Bottone(
                  testo: 'Scarta', icona: Icons.close_rounded, colore: const Color(0xFFFF7A7A), attivo: stato != 'no', onTap: onScarta),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Bottone(
                  testo: 'Approva', icona: Icons.check_rounded, colore: const Color(0xFF66E9AE), attivo: stato != 'ok', onTap: onTieni),
            ),
          ]),
        if (stato != 'revisione')
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('🚩 su un indizio = rimandalo ad Aehtra senza scartare l\'enigma', style: TextStyle(color: kSmorto, fontSize: 11.5)),
          ),
      ]),
    );
  }
}

class _Bottone extends StatelessWidget {
  final String testo;
  final IconData icona;
  final Color colore;
  final bool attivo;
  final VoidCallback onTap;
  const _Bottone({required this.testo, required this.icona, required this.colore, required this.attivo, required this.onTap});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: attivo ? 1 : .35,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: attivo ? onTap : null,
            child: Ink(
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: colore.withValues(alpha: .14),
                border: Border.all(color: colore.withValues(alpha: .8), width: 1.3),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icona, color: colore, size: 22),
                const SizedBox(width: 6),
                Text(testo, style: TextStyle(color: colore, fontSize: 16, fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
      );
}

class _Messaggio extends StatelessWidget {
  final IconData icona;
  final String testo;
  final VoidCallback onRiprova;
  const _Messaggio({required this.icona, required this.testo, required this.onRiprova});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icona, color: kSmorto, size: 42),
            const SizedBox(height: 12),
            Text(testo, textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, fontSize: 15, height: 1.4)),
            const SizedBox(height: 14),
            TextButton(onPressed: onRiprova, child: const Text('Aggiorna', style: TextStyle(color: kOroChiaro, fontSize: 15))),
          ]),
        ),
      );
}

// ---------------------------------------------------------------- giocatori e regali

class _Regali extends StatefulWidget {
  final Gioco gioco;
  final List<Map<String, dynamic>>? prova;
  const _Regali({required this.gioco, this.prova});
  @override
  State<_Regali> createState() => _RegaliState();
}

class _RegaliState extends State<_Regali> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> _utenti = [];
  String? _errore;
  bool _carica = true, _invio = false;
  String _chi = '*';
  String _oggetto = '';
  final _monete = TextEditingController(text: '100');
  final _gettoni = TextEditingController(text: '0');
  final _scudi = TextEditingController(text: '0');
  final _messaggio = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  static final _oggetti = <(String, String)>[
    ('', 'Nessun oggetto'),
    for (final c in Cornice.tutte)
      if (c.prezzo > 0) (c.id, 'Cornice ${c.nome}'),
    for (final t in Titolo.tutti) (t.id, 'Titolo ${t.testo}'),
    for (final r in Ritratto.tutti)
      if (r.prezzo > 0) (r.id, 'Ritratto ${r.nome}'),
  ];

  @override
  void initState() {
    super.initState();
    _aggiorna();
  }

  @override
  void dispose() {
    _monete.dispose();
    _gettoni.dispose();
    _scudi.dispose();
    _messaggio.dispose();
    super.dispose();
  }

  Future<void> _aggiorna() async {
    setState(() {
      _carica = true;
      _errore = null;
    });
    if (widget.prova != null) {
      setState(() {
        _utenti = widget.prova!;
        _carica = false;
      });
      return;
    }
    final (j, e) = await widget.gioco.account.gestione('utenti');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      if (j != null) _utenti = [for (final x in j['utenti'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    });
  }

  Future<void> _invia() async {
    FocusScope.of(context).unfocus();
    final monete = int.tryParse(_monete.text.trim()) ?? 0, gettoni = int.tryParse(_gettoni.text.trim()) ?? 0;
    final scudi = (int.tryParse(_scudi.text.trim()) ?? 0).clamp(0, 3);
    final a = _chi == '*' ? 'tutti i giocatori (${_utenti.length})' : '@$_chi';
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBordoOro)),
        title: Text('Mandare il regalo?', style: serif(20)),
        content: Text(
            'A $a:\n${[
              if (monete > 0) '$monete monete',
              if (gettoni > 0) '$gettoni gettoni indizio',
              if (scudi > 0) '$scudi scudi serie',
              if (_oggetto.isNotEmpty) _oggetti.firstWhere((o) => o.$1 == _oggetto).$2,
            ].join(' + ')}',
            style: const TextStyle(color: kSmorto, height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
          SizedBox(width: 110, child: PulsanteOro('Manda', altezza: 42, dimensione: 15, onTap: () => Navigator.pop(c, true))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _invio = true);
    String? err;
    if (widget.prova == null) {
      final (_, e) = await widget.gioco.account.gestione('regalo', {
        'tutti': _chi == '*',
        'nick': _chi,
        'monete': monete,
        'gettoni': gettoni,
        'scudi': scudi,
        'oggetto': _oggetto,
        'messaggio': _messaggio.text.trim(),
      });
      err = e;
    }
    if (!mounted) return;
    setState(() => _invio = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? '🎁 Regalo mandato a $a: arriva quando apre il gioco.'),
      backgroundColor: err == null ? const Color(0xFF1E3A2C) : const Color(0xFF5A1F2A),
    ));
    if (err == null) {
      _messaggio.clear();
      _aggiorna();
    }
  }

  InputDecoration _stile(String etichetta) => InputDecoration(
        labelText: etichetta,
        labelStyle: const TextStyle(color: kSmorto),
        filled: true,
        fillColor: const Color(0xCC110E26),
        isDense: true,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF4E4392))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kOro, width: 1.4)),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_carica) return const Center(child: CircularProgressIndicator(color: kOro));
    if (_errore != null) return _Messaggio(icona: Icons.wifi_off, testo: _errore!, onRiprova: _aggiorna);
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
        Pannello(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('🎁  Manda un regalo', style: serif(19)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _chi,
              isExpanded: true,
              dropdownColor: const Color(0xFF1C1838),
              style: const TextStyle(color: kTesto, fontSize: 15),
              decoration: _stile('A chi'),
              items: [
                DropdownMenuItem(value: '*', child: Text('Tutti i giocatori (${_utenti.length})')),
                for (final u in _utenti) DropdownMenuItem(value: u['nick'].toString(), child: Text('@${u['nick']}')),
              ],
              onChanged: (v) => setState(() => _chi = v ?? '*'),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: TextField(
                    controller: _monete, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: _stile('Monete')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: _gettoni, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: _stile('Gettoni')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: _scudi, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: _stile('Scudi (max 3)')),
              ),
            ]),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _oggetto,
              isExpanded: true,
              dropdownColor: const Color(0xFF1C1838),
              style: const TextStyle(color: kTesto, fontSize: 15),
              decoration: _stile('Oggetto (facoltativo)'),
              items: [for (final o in _oggetti) DropdownMenuItem(value: o.$1, child: Text(o.$2))],
              onChanged: (v) => setState(() => _oggetto = v ?? ''),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _messaggio,
              maxLength: 140,
              style: const TextStyle(color: kTesto),
              decoration: _stile('Messaggio (facoltativo)'),
            ),
            _invio
                ? const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(color: kOro)))
                : PulsanteOro('Manda regalo', onTap: _invia),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Giocatori registrati · ${_utenti.length}', style: serif(19)),
        const SizedBox(height: 8),
        for (final u in _utenti) _RigaGiocatore(u: u, onTap: () => setState(() => _chi = u['nick'].toString())),
      ]),
    );
  }
}

class _RigaGiocatore extends StatelessWidget {
  final Map<String, dynamic> u;
  final VoidCallback onTap;
  const _RigaGiocatore({required this.u, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final app = u['app'] is Map ? Map<String, dynamic>.from(u['app'] as Map) : null;
    final regali = (u['regali'] as num? ?? 0).toInt();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1738),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3F3578)),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                    child: Text('@${u['nick']}',
                        overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700))),
                if (u['admin'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: Text('⭐', style: TextStyle(fontSize: 13))),
              ]),
              Text(
                  app == null
                      ? 'Non ha ancora giocato dall\'app'
                      : 'Livello ${app['livello']} · ${app['parole']} parole · ${app['punti']} punti',
                  style: const TextStyle(color: kSmorto, fontSize: 12.5)),
              if (regali > 0) Text('🎁 $regali regali in arrivo', style: const TextStyle(color: kCiano, fontSize: 12.5)),
            ]),
          ),
          if (app != null) Monete((app['monete'] as num? ?? 0).toInt(), dimensione: 14),
        ]),
      ),
    );
  }
}
