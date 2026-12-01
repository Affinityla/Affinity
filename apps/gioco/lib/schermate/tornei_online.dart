import 'dart:async';
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';

/// Tornei personalizzati: tutti i dati e i movimenti di monete arrivano dal server.
class TorneiOnline extends StatefulWidget {
  final Gioco gioco;
  const TorneiOnline({super.key, required this.gioco});
  @override
  State<TorneiOnline> createState() => _TorneiOnlineState();
}

class _TorneiOnlineState extends State<TorneiOnline> {
  Map<String, dynamic>? _dati;
  bool _occupato = false;
  String _formato = 'punteggio';
  String _visibilita = 'pubblico';
  int _posti = 8;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _carica();
    _poll = Timer.periodic(const Duration(seconds: 12), (_) => _carica());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _carica() async {
    if (!widget.gioco.account.registrato) return;
    final (j, e) = await widget.gioco.account.acc('tornei');
    if (!mounted || e != null || j == null) return;
    setState(() {
      _dati = j;
      final opzioni = [for (final x in j['capienze'] as List? ?? const []) (x as num).toInt()];
      if (opzioni.isNotEmpty && !opzioni.contains(_posti)) _posti = opzioni.first;
    });
  }

  int? get _costo {
    final regole = _dati?['regole'] as Map?;
    if (regole == null) return null;
    final categoria = regole[_visibilita] as Map?;
    final formati = categoria?[_formato] as Map?;
    final valore = formati?[_posti.toString()];
    return valore is num ? valore.toInt() : null;
  }

  void _avvisa(String testo) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testo)));

  Future<void> _crea() async {
    if (_occupato || _costo == null) return;
    final (preventivo, errorePreventivo) = await widget.gioco.account.acc('torneo-preventivo', {
      'formato': _formato, 'visibilita': _visibilita, 'capienza': _posti,
    });
    if (!mounted) return;
    if (preventivo == null) {
      _avvisa(errorePreventivo ?? 'Preventivo non disponibile.');
      return;
    }
    final costo = (preventivo['costo'] as num? ?? 0).toInt();
    final montepremi = (preventivo['montepremi'] as num? ?? 0).toInt();
    final conferma = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF211A45),
        title: Text('Crea torneo', style: serif(21)),
        content: Text(_visibilita == 'party'
            ? 'Partita privata con amici, senza montepremi. Costo di creazione: ' + costo.toString() + ' monete.'
            : 'Torneo online con ' + _posti.toString() + ' posti. Costo di creazione: ' + costo.toString() + ' monete. Montepremi: ' + montepremi.toString() + ' monete.',
            style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continua', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (conferma != true || !mounted) return;
    setState(() => _occupato = true);
    final (j, e) = await widget.gioco.account.acc('torneo-crea', {
      'preventivo': preventivo['nonce'],
    });
    if (j != null) await widget.gioco.account.aggiorna();
    if (!mounted) return;
    setState(() => _occupato = false);
    _avvisa(e ?? (j == null ? 'Torneo non creato.' : 'Torneo creato. Attendi gli iscritti.'));
    _carica();
  }

  Future<void> _entra(Map<String, dynamic> torneo) async {
    if (_occupato) return;
    final (preventivo, errorePreventivo) = await widget.gioco.account.acc('torneo-preventivo-iscrizione', {'id': torneo['id']});
    if (!mounted) return;
    if (preventivo == null) {
      _avvisa(errorePreventivo ?? 'Iscrizione non disponibile.');
      return;
    }
    final quota = (preventivo['quota'] as num? ?? 0).toInt();
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF211A45),
        title: Text('Iscriverti al torneo?', style: serif(21)),
        content: Text('Quota: ' + quota.toString() + ' monete. Premi e regole sono indicati nella scheda del torneo.',
            style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Iscriviti', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _occupato = true);
    final (j, e) = await widget.gioco.account.acc('torneo-unisciti', {'id': torneo['id'], 'preventivo': preventivo['nonce']});
    if (j != null) await widget.gioco.account.aggiorna();
    if (!mounted) return;
    setState(() => _occupato = false);
    _avvisa(e ?? (j == null ? 'Iscrizione non riuscita.' : 'Iscrizione confermata.'));
    _carica();
  }

  void _guarda(String id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) =>
      _SchermataSpettatoreTorneo(gioco: widget.gioco, partitaId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final capienze = [for (final x in _dati?['capienze'] as List? ?? const []) (x as num).toInt()];
    final tornei = [for (final x in _dati?['tornei'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Arena dei tornei', style: serif(23, color: kOroTitolo)),
      const SizedBox(height: 8),
      Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.stars_rounded, color: Color(0xFFFFD978), size: 25),
          const SizedBox(width: 8),
          Text('Circuito annuale', style: serif(19, color: kOroTitolo)),
        ]),
        const SizedBox(height: 7),
        const Text('Il formato previsto è una qualificazione a settimana: il vincitore guadagna 1 ticket. Con 4 ticket si accede alla finale per il ticket mondiale e i premi premium.',
          style: TextStyle(color: kTesto, height: 1.35, fontSize: 13)),
        const SizedBox(height: 5),
        Builder(builder: (_) {
          final c = _dati?['circuito_annuale'] as Map?;
          if (c == null) {
            return const Text('Ticket e accessi verranno mostrati solo dopo la conferma del server.',
              style: TextStyle(color: kSmorto, fontSize: 11.5));
          }
          return Text('I tuoi ticket: ${c['ticket_settimanali'] ?? 0} · ${c['ticket_mondiali'] ?? 0} ticket mondiale',
            style: const TextStyle(color: kCiano, fontWeight: FontWeight.w700));
        }),
        const SizedBox(height: 4),
        const Text('Finale: 1° ticket mondiale + 1 mese senza pubblicità · 2° una settimana · 3° tre giorni.',
          style: TextStyle(color: kOroChiaro, height: 1.3, fontSize: 12)),
      ])),
      const SizedBox(height: 12),
      if (_dati != null && (_dati!['partite_live'] as List? ?? const []).isNotEmpty) ...[
        Row(children: [
          const Icon(Icons.live_tv_rounded, color: Color(0xFFFF6B87)),
          const SizedBox(width: 7),
          Text('In diretta', style: serif(19, color: kOroTitolo)),
          const Spacer(),
          const _IndicatoreLive(),
        ]),
        const SizedBox(height: 6),
        for (final m in _dati!['partite_live'] as List)
          Builder(builder: (_) {
            final partita = Map<String, dynamic>.from(m as Map);
            final id = (partita['id'] ?? '').toString();
            final giocatori = (partita['giocatori'] as List? ?? const []).map((x) => x.toString()).join('  ·  ');
            return Pannello(margin: const EdgeInsets.only(bottom: 7), child: Row(children: [
              const Icon(Icons.sensors_rounded, color: Color(0xFFFF6B87), size: 24),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(giocatori.isEmpty ? 'Partita del torneo' : giocatori,
                  style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                Text(partita['formato']?.toString() ?? 'Torneo · in corso',
                  style: const TextStyle(color: kSmorto, fontSize: 11.5)),
              ])),
              TextButton(onPressed: id.isEmpty ? null : () => _guarda(id),
                child: const Text('GUARDA', style: TextStyle(color: kCiano, fontWeight: FontWeight.w900))),
            ]));
          }),
        const SizedBox(height: 6),
      ],
      if (_dati == null)
        Pannello(child: Column(children: [
          const Icon(Icons.public, color: kCiano, size: 36),
          const SizedBox(height: 6),
          const Text('Tornei online in preparazione', style: TextStyle(color: kTesto, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Creazione, iscrizioni, tabelloni e montepremi saranno gestiti dal server. Il torneo del weekend resta giocabile qui sotto.',
              textAlign: TextAlign.center, style: TextStyle(color: kSmorto, height: 1.3)),
        ]))
      else ...[
        Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Crea il tuo torneo', style: serif(19)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final (v, t) in const [('punteggio', 'A punteggio'), ('eliminazione', 'A eliminazione')])
              ChoiceChip(label: Text(t), selected: _formato == v, onSelected: (_) => setState(() => _formato = v)),
          ]),
          Wrap(spacing: 6, children: [
            for (final (v, t) in const [('pubblico', 'Pubblico'), ('party', 'Party amici')])
              ChoiceChip(label: Text(t), selected: _visibilita == v, onSelected: (_) => setState(() => _visibilita = v)),
          ]),
          if (capienze.isNotEmpty)
            DropdownButton<int>(
              value: _posti, dropdownColor: const Color(0xFF241C4A),
              items: [for (final p in capienze) DropdownMenuItem(value: p, child: Text(p.toString() + ' partecipanti'))],
              onChanged: (v) => setState(() => _posti = v ?? _posti),
            ),
          Text(_visibilita == 'party' ? 'Senza montepremi' : 'Montepremi e premiati definiti dal server',
              style: const TextStyle(color: kCiano)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(_costo == null ? 'Preventivo non disponibile' : 'Creazione: ' + _costo.toString() + ' monete',
                style: const TextStyle(color: kTesto))),
            if (_costo != null) Monete(_costo!, dimensione: 14),
          ]),
          const SizedBox(height: 10),
          PulsanteOro('Crea torneo', onTap: _costo == null || _occupato ? null : _crea),
        ])),
        const SizedBox(height: 14),
        Text('Tornei aperti', style: serif(19)),
        for (final t in tornei)
          Pannello(margin: const EdgeInsets.only(top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((t['titolo'] ?? 'Torneo').toString(), style: serif(18)),
            Text((t['formato'] ?? '').toString() + ' · ' + (t['iscritti'] ?? 0).toString() + '/' + (t['capienza'] ?? 0).toString() + ' giocatori',
                style: const TextStyle(color: kSmorto)),
            if (t['visibilita'] != 'party')
              Text('Quota ' + (t['quota'] ?? 0).toString() + ' · Montepremi ' + (t['montepremi'] ?? 0).toString(),
                  style: const TextStyle(color: kOroChiaro)),
            const SizedBox(height: 8),
            PulsanteOro(t['iscritto'] == true ? 'Iscritto' : 'Iscriviti',
                onTap: t['iscritto'] == true || _occupato ? null : () => _entra(t)),
          ])),
      ],
      const SizedBox(height: 20),
    ]);
  }
}

/// Minimal live viewer. It asks the server for public match events only; it never
/// receives a target word or hidden clue.
class _SchermataSpettatoreTorneo extends StatefulWidget {
  final Gioco gioco;
  final String partitaId;
  const _SchermataSpettatoreTorneo({required this.gioco, required this.partitaId});
  @override
  State<_SchermataSpettatoreTorneo> createState() => _SchermataSpettatoreTorneoState();
}

class _SchermataSpettatoreTorneoState extends State<_SchermataSpettatoreTorneo> {
  Map<String, dynamic>? _dati;
  String? _errore;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _carica();
    _poll = Timer.periodic(const Duration(seconds: 3), (_) => _carica());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _carica() async {
    final (j, e) = await widget.gioco.account.acc('torneo-spettatore', {'partita': widget.partitaId});
    if (!mounted) return;
    setState(() {
      _dati = j;
      _errore = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final eventi = _dati?['eventi'] as List? ?? const [];
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(child: SafeArea(child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
          Expanded(child: Text('Partita in diretta', style: serif(22, color: kOroTitolo))),
          const Padding(padding: EdgeInsets.only(right: 16), child: _IndicatoreLive()),
        ]),
        Expanded(child: _dati == null
          ? Center(child: Text(_errore ?? 'Collegamento alla diretta…',
              textAlign: TextAlign.center, style: const TextStyle(color: kSmorto)))
          : ListView(padding: const EdgeInsets.all(16), children: [
              Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((_dati!['torneo'] ?? 'Torneo').toString(), style: serif(20)),
                Text((_dati!['turno'] ?? 'Partita in corso').toString(),
                  style: const TextStyle(color: kCiano)),
                const SizedBox(height: 4),
                const Text('Diretta testuale: le soluzioni e gli indizi non ancora svelati restano nascosti.',
                  style: TextStyle(color: kSmorto, fontSize: 12)),
              ])),
              const SizedBox(height: 10),
              for (final x in eventi)
                Pannello(margin: const EdgeInsets.only(bottom: 7), child: Row(children: [
                  const Icon(Icons.bolt_rounded, color: Color(0xFFFFD978)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(
                    '${x is Map ? (x['giocatore'] ?? 'Giocatore') : 'Giocatore'}  ·  '
                    '${x is Map ? (x['tentativo'] ?? 'ha giocato') : 'ha giocato'}',
                    style: const TextStyle(color: kTesto, fontSize: 14))),
                  if (x is Map && x['affinita'] != null)
                    Text('${x['affinita']}%', style: const TextStyle(color: kCiano, fontWeight: FontWeight.w800)),
                ])),
            ])),
      ]))),
    );
  }
}

class _IndicatoreLive extends StatelessWidget {
  const _IndicatoreLive();
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFFFF526F), shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: Color(0xFFFF526F), blurRadius: 9)])),
    const SizedBox(width: 5),
    const Text('LIVE', style: TextStyle(color: Color(0xFFFF8296), fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
  ]);
}
