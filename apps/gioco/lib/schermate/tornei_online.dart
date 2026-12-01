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
  final _codice = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carica();
  }

  @override
  void dispose() {
    _codice.dispose();
    super.dispose();
  }

  Future<void> _carica() async {
    if (!widget.gioco.account.registrato) return;
    final (j, e) = await widget.gioco.account.acc('tornei');
    if (!mounted || e != null || j == null) return;
    setState(() {
      _dati = j;
      _sistemaPosti();
    });
  }

  /// Posti consentiti dal server per la visibilità e il formato scelti.
  List<int> get _capienze {
    final per = _dati?['capienzePer'] as Map?;
    final lista = (per?[_visibilita] as Map?)?[_formato] as List?;
    if (lista != null) return [for (final x in lista) (x as num).toInt()];
    return [for (final x in _dati?['capienze'] as List? ?? const []) (x as num).toInt()];
  }

  void _sistemaPosti() {
    final c = _capienze;
    if (c.isNotEmpty && !c.contains(_posti)) _posti = c.first;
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
    final quota = (preventivo['quota'] as num? ?? 0).toInt();
    final montepremi = (preventivo['montepremi'] as num? ?? 0).toInt();
    final premi = [for (final x in preventivo['premi'] as List? ?? const []) (x as num).toInt()];
    final conferma = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF211A45),
        title: Text('Crea torneo', style: serif(21)),
        content: Text(_visibilita == 'party'
            ? 'Partita privata con amici: niente quota, niente montepremi. Riceverai un codice da dare agli amici.'
            : 'Torneo online con $_posti posti.\nCosto di creazione: $costo monete.\nQuota di ingresso: $quota monete.\n'
                'Montepremi a torneo pieno: $montepremi monete (${premi.join(' / ')}).\nPer giocare anche tu, dopo ti iscrivi come gli altri.',
            style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continua', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (conferma != true || !mounted) return;
    setState(() => _occupato = true);
    final (j, e) = await widget.gioco.account.acc('torneo-crea', {'preventivo': preventivo['nonce']});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (!mounted) return;
    setState(() => _occupato = false);
    final codice = (j?['torneo'] as Map?)?['codice'];
    _avvisa(e ?? (j == null ? 'Torneo non creato.' : codice != null ? 'Party creato. Codice per gli amici: $codice' : 'Torneo creato. Attendi gli iscritti.'));
    _carica();
  }

  Future<void> _entra(Map<String, dynamic> torneo, {String? codice}) async {
    if (_occupato) return;
    final (preventivo, errorePreventivo) = await widget.gioco.account.acc('torneo-preventivo-iscrizione', {
      if (torneo['id'] != null) 'id': torneo['id'],
      if (codice != null) 'codice': codice,
    });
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
        content: Text(quota > 0
            ? 'Quota: $quota monete. Montepremi massimo: ${preventivo['montepremiMassimo'] ?? 0} monete. Le regole sono nella scheda del torneo.'
            : 'Partecipazione gratuita.',
            style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Iscriviti', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _occupato = true);
    final (j, e) = await widget.gioco.account.acc('torneo-unisciti', {'id': preventivo['id'], 'preventivo': preventivo['nonce']});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (!mounted) return;
    setState(() => _occupato = false);
    _avvisa(e ?? (j == null ? 'Iscrizione non riuscita.' : 'Iscrizione confermata.'));
    _carica();
  }

  Future<void> _annulla(Map<String, dynamic> t) async {
    final (j, e) = await widget.gioco.account.acc('torneo-annulla', {'id': t['id']});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (!mounted) return;
    _avvisa(e ?? 'Torneo annullato: il costo di creazione è tornato.');
    _carica();
  }

  Future<void> _apri(Map<String, dynamic> t) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataTorneoOnline(gioco: widget.gioco, id: t['id'].toString())));
    if (mounted) _carica();
  }

  static const _stati = {'iscrizioni': 'iscrizioni aperte', 'in_corso': 'in corso', 'concluso': 'concluso', 'annullato': 'annullato'};

  @override
  Widget build(BuildContext context) {
    final capienze = _capienze;
    final tornei = [for (final x in _dati?['tornei'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Arena dei tornei', style: serif(23, color: kOroTitolo)),
      const SizedBox(height: 8),
      if (_dati == null)
        Pannello(child: Column(children: [
          const Icon(Icons.public, color: kCiano, size: 36),
          const SizedBox(height: 6),
          const Text('Tornei online', style: TextStyle(color: kTesto, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(widget.gioco.account.registrato ? 'Collegamento al server…' : 'Accedi al profilo per creare tornei o entrare in un Party.',
              textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, height: 1.3)),
        ]))
      else ...[
        Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Entra in un Party', style: serif(19)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _codice,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(color: kTesto, letterSpacing: 2),
                decoration: const InputDecoration(hintText: 'Codice dell\'amico', hintStyle: TextStyle(color: kSmorto)),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
                width: 96,
                child: PulsanteOro('Entra', altezza: 42, dimensione: 15,
                    onTap: _occupato ? null : () => _entra(const {}, codice: _codice.text.trim().toUpperCase()))),
          ]),
        ])),
        const SizedBox(height: 10),
        Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Crea il tuo torneo', style: serif(19)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final (v, t) in const [('punteggio', 'A punteggio'), ('eliminazione', 'A eliminazione')])
              ChoiceChip(label: Text(t), selected: _formato == v, onSelected: (_) => setState(() {
                    _formato = v;
                    _sistemaPosti();
                  })),
          ]),
          Wrap(spacing: 6, children: [
            for (final (v, t) in const [('pubblico', 'Pubblico'), ('party', 'Party amici')])
              ChoiceChip(label: Text(t), selected: _visibilita == v, onSelected: (_) => setState(() {
                    _visibilita = v;
                    _sistemaPosti();
                  })),
          ]),
          if (capienze.isNotEmpty)
            DropdownButton<int>(
              value: capienze.contains(_posti) ? _posti : capienze.first, dropdownColor: const Color(0xFF241C4A),
              items: [for (final p in capienze) DropdownMenuItem(value: p, child: Text('$p partecipanti'))],
              onChanged: (v) => setState(() => _posti = v ?? _posti),
            ),
          Text(_visibilita == 'party' ? 'Senza quota e senza montepremi; non cambia la classifica 1v1.' : 'Montepremi = quote dei partecipanti meno il 10%.',
              style: const TextStyle(color: kCiano)),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(_costo == null ? 'Preventivo non disponibile' : 'Creazione: $_costo monete', style: const TextStyle(color: kTesto))),
            if (_costo != null && _costo! > 0) Monete(_costo!, dimensione: 14),
          ]),
          if (_dati?['scritture'] == false && _visibilita == 'pubblico')
            const Text('I tornei con monete si attivano a breve: il Party si può già giocare.', style: TextStyle(color: kSmorto, fontSize: 12)),
          const SizedBox(height: 10),
          PulsanteOro('Crea torneo', onTap: _costo == null || _occupato ? null : _crea),
        ])),
        const SizedBox(height: 14),
        Text('Tornei', style: serif(19)),
        if (tornei.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Nessun torneo aperto ora.', style: TextStyle(color: kSmorto))),
        for (final t in tornei)
          Pannello(margin: const EdgeInsets.only(top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${t['visibilita'] == 'party' ? 'Party' : 'Torneo'} ${t['formato'] == 'eliminazione' ? 'a eliminazione' : 'a punteggio'} di @${t['creatore'] ?? ''}',
                style: serif(18)),
            Text('${t['posti'] ?? 0}/${t['capienza'] ?? 0} giocatori · ${_stati[t['stato']] ?? t['stato']}', style: const TextStyle(color: kSmorto)),
            if (t['visibilita'] != 'party')
              Text('Quota ${t['quota'] ?? 0} · Montepremi ${t['montepremi'] ?? 0} (fino a ${t['montepremiMassimo'] ?? 0})',
                  style: const TextStyle(color: kOroChiaro)),
            if (t['codice'] != null) Text('Codice per gli amici: ${t['codice']}', style: const TextStyle(color: kCiano, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: t['iscritto'] == true || t['stato'] != 'iscrizioni'
                    ? PulsanteOro(t['stato'] == 'in_corso' && t['iscritto'] == true ? 'Gioca' : 'Apri', onTap: () => _apri(t))
                    : PulsanteOro('Iscriviti', onTap: _occupato ? null : () => _entra(t)),
              ),
              if (t['creatoreIo'] == true && t['stato'] == 'iscrizioni' && ((t['posti'] as num? ?? 0) <= (t['visibilita'] == 'party' ? 1 : 0)))
                TextButton(onPressed: () => _annulla(t), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
            ]),
          ])),
      ],
      const SizedBox(height: 20),
    ]);
  }
}

/// Un torneo online in corso: enigmi, cronometro e risultati arrivano dal server.
class SchermataTorneoOnline extends StatefulWidget {
  final Gioco gioco;
  final String id;
  const SchermataTorneoOnline({super.key, required this.gioco, required this.id});
  @override
  State<SchermataTorneoOnline> createState() => _SchermataTorneoOnlineState();
}

class _SchermataTorneoOnlineState extends State<SchermataTorneoOnline> {
  Map<String, dynamic>? _t;
  List<String> _regole = const [];
  String? _errore, _esito;
  bool _occupato = false;
  Timer? _timer;
  final _parola = TextEditingController();

  @override
  void initState() {
    super.initState();
    _aggiorna();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _aggiorna());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _parola.dispose();
    super.dispose();
  }

  Future<void> _aggiorna() async {
    final (j, e) = await widget.gioco.account.acc('torneo-stato', {'id': widget.id});
    if (!mounted) return;
    setState(() {
      _errore = e;
      if (j != null) {
        _t = Map<String, dynamic>.from(j['torneo'] as Map);
        _regole = [for (final x in j['regole'] as List? ?? const []) x.toString()];
      }
    });
    if (_t?['stato'] == 'concluso' || _t?['stato'] == 'annullato') {
      _timer?.cancel();
      await widget.gioco.account.aggiorna();
    }
  }

  Future<void> _mossa(String azione, {int? indice, String? parola}) async {
    if (_occupato) return;
    setState(() => _occupato = true);
    final (j, e) = await widget.gioco.account.acc('torneo-mossa', {
      'id': widget.id, 'azione': azione, if (indice != null) 'indice': indice, if (parola != null) 'parola': parola,
    });
    if (!mounted) return;
    setState(() {
      _occupato = false;
      if (j != null) _t = Map<String, dynamic>.from(j['torneo'] as Map);
      _esito = e ?? (j?['giusta'] == true ? 'Esatto!' : j?['giusta'] == false ? '«$parola» non è la risposta.' : null);
    });
    if (azione == 'prova') _parola.clear();
  }

  Future<void> _esci() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF211A45),
        title: Text('Uscire dal torneo?', style: serif(20)),
        content: Text(_t?['stato'] == 'iscrizioni'
            ? 'Il torneo non è iniziato: la quota ti torna indietro.'
            : 'Resti in classifica con quello che hai fatto, ma non puoi più giocare e la quota non torna.',
            style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Resta')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Esci', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (si != true) return;
    final (j, _) = await widget.gioco.account.acc('torneo-esci', {'id': widget.id});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (mounted) Navigator.of(context).pop();
  }

  /// L'enigma da giocare ora (dati del server) e il suo indice.
  (Map<String, dynamic>?, int?) get _attuale {
    final t = _t;
    if (t == null || t['stato'] != 'in_corso') return (null, null);
    if (t['formato'] == 'punteggio') {
      final mio = t['mio'] as Map?;
      for (final e in mio?['enigmi'] as List? ?? const []) {
        final m = Map<String, dynamic>.from(e as Map);
        if (m['stato'] == 'da_aprire' || m['stato'] == 'in_corso') return (m, (m['indice'] as num).toInt());
      }
      return (null, null);
    }
    final turni = (t['tabellone'] as Map?)?['sfide'] as List? ?? const [];
    if (turni.isEmpty) return (null, null);
    for (final s in turni.last as List) {
      final m = (s as Map)['mia'];
      if (m is Map && s['vincitore'] == null && m['finito'] != true) return (Map<String, dynamic>.from(m), null);
    }
    return (null, null);
  }

  Widget _gioco(Map<String, dynamic> e, int? indice) {
    final indizi = [for (final x in e['indizi'] as List? ?? const []) x.toString()];
    final daAprire = e['stato'] == 'da_aprire' || (indizi.isEmpty && e['finito'] != true);
    return Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(indice != null ? 'Enigma ${indice + 1}' : 'La tua sfida', style: serif(20)),
      if (e['secondiRimasti'] != null) Text('Tempo rimasto: ${e['secondiRimasti']} s', style: const TextStyle(color: kArancio)),
      const SizedBox(height: 8),
      if (daAprire)
        PulsanteOro('Apri l\'enigma (parte il cronometro)', onTap: _occupato ? null : () => _mossa('apri', indice: indice))
      else ...[
        for (var i = 0; i < indizi.length; i++) Text('${i + 1}. ${indizi[i]}', style: const TextStyle(color: kTesto, fontSize: 16, height: 1.5)),
        const SizedBox(height: 8),
        TextField(
          controller: _parola,
          style: const TextStyle(color: kTesto, fontSize: 18),
          textInputAction: TextInputAction.send,
          onSubmitted: (v) => v.trim().isEmpty ? null : _mossa('prova', indice: indice, parola: v.trim()),
          decoration: const InputDecoration(hintText: 'La tua risposta', hintStyle: TextStyle(color: kSmorto)),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextButton(onPressed: _occupato ? null : () => _mossa('indizio', indice: indice), child: const Text('Altro indizio'))),
          Expanded(child: TextButton(onPressed: _occupato ? null : () => _mossa('arrenditi', indice: indice), child: const Text('Passa'))),
          Expanded(
              child: PulsanteOro('Prova', altezza: 42, dimensione: 15,
                  onTap: _occupato ? null : () => _parola.text.trim().isEmpty ? null : _mossa('prova', indice: indice, parola: _parola.text.trim()))),
        ]),
      ],
      if (_esito != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_esito!, style: const TextStyle(color: kCiano))),
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    final (attuale, indice) = _attuale;
    final risultato = t?['risultato'] as Map?;
    return Scaffold(
      backgroundColor: kInchiostro,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('Torneo', style: serif(21)),
        actions: [if (t != null && t['iscritto'] == true && (t['stato'] == 'iscrizioni' || t['stato'] == 'in_corso')) TextButton(onPressed: _esci, child: const Text('Esci'))],
      ),
      body: t == null
          ? Center(child: Text(_errore ?? 'Caricamento…', style: const TextStyle(color: kSmorto)))
          : ListView(padding: const EdgeInsets.all(14), children: [
              Text('${t['formato'] == 'eliminazione' ? 'Eliminazione' : 'Punteggio'} · ${t['posti']}/${t['capienza']} · ${t['stato']}',
                  style: const TextStyle(color: kSmorto)),
              if (t['visibilita'] != 'party') Text('Montepremi: ${t['montepremi']} monete', style: const TextStyle(color: kOroChiaro)),
              const SizedBox(height: 10),
              if (t['stato'] == 'iscrizioni')
                Text('In attesa degli iscritti. Parte appena è pieno o alla scadenza delle iscrizioni (${t['iscrizioniFino']}).',
                    style: const TextStyle(color: kTesto)),
              if (attuale != null) _gioco(attuale, indice),
              if (t['stato'] == 'in_corso' && attuale == null)
                const Text('Hai finito per ora: aspetta gli altri giocatori o il prossimo turno.', style: TextStyle(color: kTesto)),
              if (t['mio'] is Map) ...[
                const SizedBox(height: 10),
                Text('I tuoi punti: ${(t['mio'] as Map)['punti']} · risolti ${(t['mio'] as Map)['risolti']}', style: const TextStyle(color: kOroChiaro)),
                for (final e in (t['mio'] as Map)['enigmi'] as List? ?? const [])
                  if ((e as Map)['soluzione'] != null)
                    Text('Enigma ${(e['indice'] as num) + 1}: ${e['soluzione']} · ${e['punti']} punti', style: const TextStyle(color: kSmorto)),
              ],
              if (t['tabellone'] is Map) ...[
                const SizedBox(height: 10),
                Text('Tabellone', style: serif(18)),
                for (final (i, turno) in ((t['tabellone'] as Map)['sfide'] as List? ?? const []).indexed) ...[
                  Text('Turno ${i + 1}', style: const TextStyle(color: kOroChiaro)),
                  for (final s in turno as List)
                    Text('${(s as Map)['a'] ?? '—'} contro ${s['b'] ?? '—'}${s['vincitore'] != null ? ' → ${s['vincitore']}' : ''}'
                        '${s['spareggio'] != null && (s['spareggio'] as num) > 0 ? ' (spareggio)' : ''}',
                        style: const TextStyle(color: kTesto)),
                ],
              ],
              if (risultato != null) ...[
                const SizedBox(height: 12),
                Text('Classifica finale', style: serif(19)),
                for (final r in risultato['classifica'] as List? ?? const [])
                  Text('${(r as Map)['posizione']}° @${r['nick']}${r['punti'] != null ? ' · ${r['punti']} punti' : ''}'
                      '${(r['premio'] as num? ?? 0) > 0 ? ' · +${r['premio']} monete' : ''}',
                      style: const TextStyle(color: kTesto)),
              ],
              if (t['annullato'] is Map)
                Text('Annullato: ${(t['annullato'] as Map)['motivo']}. Monete restituite.', style: const TextStyle(color: kArancio)),
              const SizedBox(height: 14),
              ExpansionTile(
                title: const Text('Regole', style: TextStyle(color: kOroChiaro)),
                children: [for (final r in _regole) Padding(padding: const EdgeInsets.all(6), child: Text('• $r', style: const TextStyle(color: kSmorto)))],
              ),
            ]),
    );
  }
}
