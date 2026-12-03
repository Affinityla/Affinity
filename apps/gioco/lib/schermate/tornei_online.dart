import 'benvenuto.dart' show InvitoAccount;
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/figura_atlante.dart';
import '../widget/scena_destinazione.dart';

String _dataFinale(dynamic valore) {
  final d = DateTime.tryParse(valore.toString())?.toLocal();
  if (d == null) return '';
  String due(int n) => n.toString().padLeft(2, '0');
  return '${due(d.day)}/${due(d.month)}/${d.year} · ${due(d.hour)}:${due(d.minute)}';
}

class _QuoteTorneo extends StatelessWidget {
  final Map dati;
  const _QuoteTorneo(this.dati);

  @override
  Widget build(BuildContext context) {
    final quota = dati['quota'] as num? ?? 0;
    final premi = (dati['premiAttuali'] as List? ?? const []);
    final data = _dataFinale(dati['iscrizioniFino']);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(quota == 0 ? 'Ingresso libero' : 'Ingresso · $quota monete', style: serif(19, color: kOroChiaro)),
      if (dati['rivaliAmmessi']==true) const Text('Possono partecipare rivali simulati. Pagano la quota e concorrono agli stessi premi.'),
      if (quota > 0) ...[
        if (dati['incassato'] != null) ...[
          Text("Quote già versate · ${dati['incassato']} monete"),
          Text("Trattenuta del ${dati['commissionePercentuale']}% · ${dati['commissioneAttuale']} monete"),
        ],
        if (dati['montepremiAttuale'] != null || dati['montepremi'] != null)
          Text("Montepremi maturato · ${dati['montepremiAttuale'] ?? dati['montepremi']} monete", style: const TextStyle(color: kOroChiaro)),
        if (premi.isNotEmpty) Text('Ripartizione attuale · ${[for (final (i, premio) in premi.indexed) "${i+1}° $premio"].join(" · ")}'),
        if (dati['montepremiMassimo'] != null && (dati['posti'] == null || dati['posti'] != dati['capienza']))
          Text("A posti esauriti · ${dati['montepremiMassimo']} monete", style: const TextStyle(color: kSmorto)),
      ],
      if (data.isNotEmpty) Text('Chiusura iscrizioni · $data'),
      if (dati['minimo'] != null) Text("Parte appena è pieno o, alla scadenza, con almeno ${dati['minimo']} iscritti."),
      if (quota > 0 || (dati['costoCreazione'] as num? ?? 0) > 0)
        const Text('Se il torneo viene annullato per iscritti insufficienti, il server rimborsa le quote e il costo di creazione.'),
    ]);
  }
}

/// Tornei personalizzati: tutti i dati e i movimenti di monete arrivano dal server.
class TorneiOnline extends StatefulWidget {
  final Gioco gioco;
  final VoidCallback? esplora;
  final bool soloParty;
  const TorneiOnline({super.key, required this.gioco, this.esplora, this.soloParty = false});
  @override
  State<TorneiOnline> createState() => _TorneiOnlineState();
}

class _TorneiOnlineState extends State<TorneiOnline> {
  Map<String, dynamic>? _dati;
  bool _occupato = false;
  String _formato = 'punteggio';
  bool _ingressoLibero = true;
  late String _visibilita = widget.soloParty ? 'party' : 'pubblico';
  int _posti = 8;
  final _codice = TextEditingController();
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
    _codice.dispose();
    super.dispose();
  }

  void _guarda(String id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => _SchermataSpettatoreTorneo(gioco: widget.gioco, partitaId: id)));
  }

  String? _erroreTornei;
  bool _leggendo = false;
  Future<void> _carica() async {
    if (_leggendo || !widget.gioco.account.registrato) return;
    _leggendo = true;
    final (j, e) = await widget.gioco.account.acc('tornei');
    _leggendo = false;
    if (!mounted) return;
    if (e != null || j == null) {
      setState(() => _erroreTornei = e ?? 'Tornei non disponibili.');
      return;
    }
    setState(() {
      _erroreTornei = null;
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
    setState(() => _occupato = true);
    try {
      await _confermaCreazione(_visibilita, _posti);
    } finally {
      if (mounted) setState(() => _occupato = false);
    }
  }

  Future<void> _confermaCreazione(String visibilita, int posti) async {
    final (preventivo, errorePreventivo) = await widget.gioco.account.acc('torneo-preventivo', {
      'formato': _formato, 'visibilita': visibilita, 'capienza': posti, 'ingressoLibero': _ingressoLibero,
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
        scrollable: true,
        title: Text('Crea torneo', style: serif(21)),
        content: Text(visibilita == 'party'
            ? 'Torneo privato con $posti posti. Creazione · $costo monete. Ingresso gratuito, senza montepremi. Riceverai il codice da dare agli amici.'
            : 'Torneo online con $posti posti.\nCosto di creazione · $costo monete\n'
                '${quota == 0 ? 'Ingresso libero · Nessun montepremi' : 'Ingresso · $quota monete\nA posti esauriti, ${preventivo['commissione']} monete di trattenuta e $montepremi monete al montepremi (${premi.join(' / ')}).'}'
                '\nPer giocare anche tu, iscriviti dopo averlo creato. Alla scadenza i rivali simulati possono completare i posti pagando la quota. Se il torneo viene annullato, ricevi il rimborso della creazione.',
            style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Continua', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (conferma != true || !mounted) return;
    final (j, e) = await widget.gioco.account.acc('torneo-crea', {'preventivo': preventivo['nonce']});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (!mounted) return;
    final codice = (j?['torneo'] as Map?)?['codice'];
    _avvisa(e ?? (j == null ? 'Torneo non creato.' : codice != null ? 'Party creato. Codice per gli amici: $codice' : 'Torneo creato. Attendi gli iscritti.'));
    _carica();
  }

  Future<void> _entra(Map<String, dynamic> torneo, {String? codice}) async {
    if (_occupato) return;
    setState(() => _occupato = true);
    try {
      if (torneo['finaleCircuito'] == true || torneo['mondiale'] == true) { await _confermaFinale(torneo); }
      else { await _confermaIngresso(torneo, codice); }
    } finally {
      if (mounted) setState(() => _occupato = false);
    }
  }

  Future<void> _confermaFinale(Map f) async {
    final mondiale = f['mondiale'] == true;
    final si = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      scrollable: true, title: Text(mondiale ? 'Torneo mondiale' : 'Finale del circuito'),
      content: Text(mondiale ? "${_dataFinale(f['inizio'] ?? f['iscrizioniFino'])}\n\nTabellone da 4 a 8 giocatori. Quarti al meglio di 5. Semifinali al meglio di 7 con 90 secondi di pausa dopo il quarto enigma. Finale al meglio di 10 con tre minuti di pausa dopo il quinto. Sul 5–5 contano indizi, tentativi e tempo totali, poi l’ordine di iscrizione. Anche i rivali simulati devono avere il ticket. Il ticket torna disponibile se esci prima dell’inizio o il torneo viene annullato." : '${_dataFinale(f['inizio'] ?? f['iscrizioniFino'])}\n\n'
        'Torneo a punteggio da 4 a 32 giocatori. A parità di punti contano soluzioni, tempo e ordine di iscrizione. '
        'Il podio richiede almeno una soluzione. Il primo vince il ticket mondiale e 30 giorni senza video. Il secondo ne vince 7, il terzo 3. '
        'I rivali simulati accedono con quattro ticket e concorrono agli stessi premi. I quattro ticket vengono restituiti se la finale viene annullata o se esci prima dell’inizio.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Indietro')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(mondiale ? 'Usa il ticket mondiale' : 'Iscriviti con 4 ticket'))],
    ));
    if (si != true || !mounted) return;
    final (j, e) = await widget.gioco.account.acc('finale-iscriviti', {'id': f['id']});
    if (!mounted) return;
    _avvisa(e ?? (j?['iscritto'] == true ? 'Posto confermato nella finale.' : 'Iscrizione non confermata.'));
    await _carica();
  }

  Widget _qualificazioni() {
    final q = _dati?['circuito_annuale']?['qualifica'] as Map?;
    if (q == null) return const SizedBox.shrink();
    final fasce = (q['fasce'] as List? ?? const []).whereType<Map>().toList();
    final scelto = (_dati?['tornei'] as List? ?? const []).whereType<Map>()
      .where((t) => t['id'] == q['scelta']).firstOrNull;
    final quota = (q['quota'] as num).toInt();
    final puoCambiare = scelto == null || scelto['stato'] == 'iscrizioni';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(),
      Text('Qualificazioni settimanali', style: serif(19)),
      if (scelto != null)
        Text('Il tuo torneo · ${_dataFinale(scelto['iscrizioniFino'])}'),
      if (scelto == null && fasce.isEmpty)
        const Text('Le prossime fasce saranno disponibili lunedì.'),
      if (scelto != null)
        TextButton(onPressed: () => _apri(Map<String,dynamic>.from(scelto)),
          child: Text(scelto['stato'] == 'in_corso' ? 'Rientra nella qualificazione' : 'Apri il tuo torneo')),
      if (puoCambiare && fasce.isNotEmpty)
        PulsanteOro(scelto == null ? 'Scegli quando giocare' : 'Cambia fascia',
          onTap: _occupato ? null : () => _scegliQualificazione(fasce, quota, scelto)),
    ]);
  }

  Future<void> _scegliQualificazione(List<Map> fasce, int quota, Map? scelto) async {
    final fascia = await showDialog<Map>(context: context, builder: (c) => SimpleDialog(
      title: Text(scelto != null ? 'Cambia fascia' : quota == 0 ? 'Ingresso gratuito conquistato' : 'Ingresso · $quota monete'),
      children: [for (final f in fasce)
        SimpleDialogOption(onPressed: () => Navigator.pop(c, f), child: Text(
          '${_dataFinale(f['inizio'])} · ${(f['tabelloni'] as List).fold<int>(0, (n,t) => n + (t['posti'] as int))} iscritti',
        )),
      ],
    ));
    if (fascia == null || !mounted || _occupato) return;
    final conferma = await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title: const Text('Conferma la qualificazione'),
      content: Text(_dataFinale(fascia['inizio']) + '\nAnche i rivali simulati pagano la quota e possono vincere il ticket.' + (scelto != null
        ? '\nLa quota o il vantaggio della prenotazione seguono la nuova fascia.'
        : quota == 0 ? '\nIngresso gratis grazie alla tua vittoria.' : '\nQuota · $quota monete')),
      actions: [
        TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Indietro')),
        FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Conferma')),
      ],
    ));
    if (conferma != true || !mounted || _occupato) return;
    setState(() => _occupato = true);
    final (j, e) = await widget.gioco.account.acc('qualificazione-iscriviti', {'fascia':fascia['fascia'],'quota':quota});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (!mounted) return;
    setState(() => _occupato = false);
    _avvisa(e ?? 'Qualificazione confermata.');
    await _carica();
  }

  Widget _sigilloFinale() {
    final circuito = _dati?['circuito_annuale'] as Map?;
    final f = circuito?['finale'] as Map?;
    final m = circuito?['mondiale'] as Map?;
    if (f == null) return const SizedBox.shrink();
    final pronto = (circuito?['ticket_settimanali'] ?? 0) >= 4;
    final iscritto = f['iscritto'] == true;
    final mondiali = (circuito?['premio']?['mondiali'] as List?)?.length ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (mondiali > 0) Text('Ticket mondiali conquistati · $mondiali', style: const TextStyle(color: kOroChiaro)),
      if (m != null && (m['disponibile'] == true || m['iscritto'] == true)) ...[
        Text("Mondiale · ${_dataFinale(m['inizio'])}", style: serif(18)),
        TextButton(onPressed: _occupato ? null : m['iscritto'] == true ? () => _apri(Map<String,dynamic>.from(m))
          : m['aperta'] == false ? null : () => _entra({...Map<String,dynamic>.from(m), 'mondiale':true}),
          child: Text(m['iscritto'] == true ? 'Apri il Mondiale' : 'Ingresso al Mondiale')),
      ],
      if (f['qualificati'] != null) Text("Qualificati · ${f['qualificati']}. Le iscrizioni aprono al quarto giocatore con quattro ticket.", style: const TextStyle(color:kSmorto)),
      if ((pronto || iscritto) && f['id'] != null) ...[
        Semantics(label: 'Sigillo della finale', child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0), duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 720),
          builder: (_, v, __) => SizedBox(height: 52, child: Stack(alignment: Alignment.center, children: [
            for (int i = 0; i < 4; i++) Transform.translate(offset: Offset((i - 1.5) * 23 * (1-v), 0),
              child: Opacity(opacity: 1-v, child: const Icon(Icons.confirmation_number, color: kOroChiaro))),
            Opacity(opacity: v, child: Icon(Icons.workspace_premium, size: 44, color: kOroChiaro))
          ])))),
        Text('${iscritto ? 'Sei iscritto' : 'Finale del circuito'} · ${_dataFinale(f['inizio'])}', textAlign: TextAlign.center),
        if (iscritto) TextButton(onPressed: () => _apri(Map<String,dynamic>.from(f)), child: const Text('Apri la finale'))
        else PulsanteOro(f['aperta'] == false ? 'Iscrizioni chiuse' : 'Scopri la finale', onTap: _occupato || f['aperta'] == false ? null :
          () => _entra({...Map<String,dynamic>.from(f), 'finaleCircuito': true})),
      ]
    ]);
  }

  Future<void> _confermaIngresso(Map<String, dynamic> torneo, String? codice) async {
    final (preventivo, errorePreventivo) = await widget.gioco.account.acc('torneo-preventivo-iscrizione', {
      if (torneo['id'] != null) 'id': torneo['id'],
      if (codice != null) 'codice': codice,
    });
    if (!mounted) return;
    if (preventivo == null) {
      _avvisa(errorePreventivo ?? 'Iscrizione non disponibile.');
      return;
    }
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF211A45),
        title: Text('Iscriverti al torneo?', style: serif(21)),
        scrollable: true,
        content: _QuoteTorneo(preventivo),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Iscriviti', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    final (j, e) = await widget.gioco.account.acc('torneo-unisciti', {'id': preventivo['id'], 'preventivo': preventivo['nonce']});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (!mounted) return;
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

  Widget _arena(List<Map<String, dynamic>> tornei) {
    final live = {for (final p in (_dati?['partite_live'] as List? ?? []).whereType<Map>()) p['id']};
    bool finale(Map t) {
      final tab = t['tabellone'] as Map?;
      return live.contains(t['id']) && tab?['turno'] != null && tab!['turno'] == tab['turni'];
    }
    bool giocaFinale(Map t) {
      final turni = (t['tabellone'] as Map?)?['sfide'] as List?;
      return ((turni?.lastOrNull as List?) ?? []).whereType<Map>().any((sfida) =>
          sfida['mia'] is Map && sfida['mia']['finito'] != true && sfida['vincitore'] == null);
    }
    final t = tornei.where((t) => t['stato'] == 'in_corso' && t['iscritto'] == true &&
          (!finale(t) || giocaFinale(t))).firstOrNull ??
        tornei.where(finale).firstOrNull ??
        tornei.where((t) => t['iscritto'] == true && t['stato'] == 'iscrizioni').firstOrNull ??
        tornei.where((t) => t['stato'] == 'iscrizioni' && t['visibilita'] == 'pubblico' && t['qualificazione'] != true &&
          (_dati?['scritture'] == true || t['quota'] == 0)).firstOrNull ??
        tornei.where((t) => live.contains(t['id'])).firstOrNull;
    final biglietti = ((_dati?['circuito_annuale'] as Map?)?['ticket_settimanali'] as num?)?.toInt();
    String quando(Map t) {
      final aperto = t['stato'] == 'iscrizioni';
      final ora = DateTime.tryParse((t[aperto ? 'iscrizioniFino' : 'iniziato'] ?? '').toString())?.toLocal();
      if (ora == null) return aperto ? 'Parte al completo o alla chiusura delle iscrizioni' : 'In corso';
      String due(int n) => n.toString().padLeft(2, '0');
      final data = '${due(ora.day)}/${due(ora.month)} alle ${due(ora.hour)}:${due(ora.minute)}';
      return aperto ? 'Parte al completo · Iscrizioni fino al $data' : 'Iniziato il $data';
    }
    final guarda = t != null && live.contains(t['id']) && (t['iscritto'] != true || finale(t) && !giocaFinale(t));
    return ScenaDestinazione(arte: kImgArte('arena'), altezzaArte: 118,
      simbolo: const Icon(Icons.emoji_events_rounded, color: kOroChiaro),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t == null ? 'Arena dei tornei' : t['qualificazione'] == true ? 'Qualificazione settimanale' : t['mondiale'] == true ? 'Torneo mondiale' : t['finaleCircuito'] == true ? 'Finale del circuito' :
          '${t['formato'] == 'eliminazione' ? 'Eliminazione' : 'Torneo a punteggio'} · @${t['creatore']}',
          style: serif(24, color: kOroChiaro)),
        if (t != null) ...[
          Text((t['mondiale'] == true || t['finaleCircuito'] == true || t['qualificazione'] == true) && t['stato'] == 'iscrizioni' ? 'Inizio · ${_dataFinale(t['iscrizioniFino'])}' : quando(t), style: const TextStyle(color: kTesto)),
          Text(t['qualificazione'] == true ? "In palio · Ticket e prossimo ingresso gratuito" : t['mondiale'] == true ? "Ingresso · 1 ticket mondiale" : t['finaleCircuito'] == true ? "${t['posti']}/${t['capienza']} posti · 4 ticket" : "${t['posti']}/${t['capienza']} posti · Quota ${t['quota']} monete"),
          if (t['mondiale'] != true && t['finaleCircuito'] != true && t['qualificazione'] != true && (t['quota'] as num? ?? 0) > 0) Text("Montepremi ${t['montepremi']} monete", style: const TextStyle(color: kOroChiaro)),
          const SizedBox(height: 8),
          PulsanteOro(guarda ? (finale(t) ? 'Guarda la finale' : 'Guarda live') :
              t['iscritto'] == true ? 'Rientra' : 'Iscriviti',
            onTap: _occupato ? null : () {
              if (guarda) { _guarda(t['id'].toString()); }
              else if (t['iscritto'] == true) { _apri(t); }
              else { _entra(t); }
            }),
        ],
        if (_erroreTornei != null) ErroreCaricamento(_erroreTornei!, riprova: _carica),
        TextButton(onPressed: widget.esplora, child: const Text('Esplora i tornei')),
        const Divider(), Text('Qualificazione · 4 ticket', style: serif(18)),
        if (biglietti == null || biglietti < 4 || _dati?['circuito_annuale']?['finale'] == null) Semantics(label: biglietti == null ? 'Saldo ticket non disponibile' : '$biglietti ticket settimanali',
          child: Row(children: [for (var i = 0; i < 4; i++) Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(biglietti != null && biglietti > i ? Icons.confirmation_number : Icons.confirmation_number_outlined,
              color: biglietti != null && biglietti > i ? kOroChiaro : kSmorto))])),
        Text(biglietti == null ? (widget.gioco.account.registrato ? 'Saldo ticket non disponibile' : 'Accedi per vedere i tuoi ticket') : biglietti >= 4 ? 'Soglia di qualificazione raggiunta · $biglietti ticket'
          : '$biglietti su 4 · Il primo di ogni qualificazione vince un ticket', style: const TextStyle(color: kSmorto)),
        _qualificazioni(),
        _sigilloFinale(),
      ]));
  }

  static const _stati = {'iscrizioni': 'iscrizioni aperte', 'in_corso': 'in corso', 'concluso': 'concluso', 'annullato': 'annullato'};

  @override
  Widget build(BuildContext context) {
    final capienze = _capienze;
    final tornei = [for (final x in _dati?['tornei'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    if (widget.esplora != null) return _arena(tornei);
    final torneiVisibili = tornei.where((t) => widget.soloParty ? t['visibilita'] == 'party' : t['qualificazione'] != true || t['iscritto'] == true);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (!widget.soloParty) ...[
      Text('Arena dei tornei', style: serif(23, color: kOroTitolo)),
      const SizedBox(height: 8),
      Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.stars_rounded, color: Color(0xFFFFD978), size: 25),
          const SizedBox(width: 8),
          Text('Circuito annuale', style: serif(19, color: kOroTitolo)),
        ]),
        const SizedBox(height: 7),
        const Text('Puoi giocare una qualificazione a settimana. Il vincitore guadagna un ticket e il prossimo ingresso gratuito. Con 4 ticket puoi entrare nella finale del circuito.',
          style: TextStyle(color: kTesto, height: 1.35, fontSize: 13)),
        const SizedBox(height: 5),
        Builder(builder: (_) {
          final c = _dati?['circuito_annuale'] as Map?;
          if (c == null) {
            return const Text('Ticket e accessi verranno mostrati solo dopo la conferma del server.',
              style: TextStyle(color: kSmorto, fontSize: 11.5));
          }
          return Text('Ticket settimanali: ${c['ticket_settimanali']}' ,
            style: const TextStyle(color: kCiano, fontWeight: FontWeight.w700));
        }),
        const SizedBox(height: 4),
        _qualificazioni(),
        _sigilloFinale(),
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
      ],
      if (_erroreTornei != null) ErroreCaricamento(_erroreTornei!, riprova: _carica),
      if (_dati == null && !widget.gioco.account.registrato)
        InvitoAccount(widget.gioco, 'Accedi per creare tornei o entrare in un Party.')
      else if (_dati == null && _erroreTornei == null)
        const LinearProgressIndicator(semanticsLabel: 'Caricamento dei tornei'),
      if (_dati != null) ...[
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
              ChoiceChip(label: Text(t, style: const TextStyle(fontFamily: 'AffinitySans')), selected: _formato == v, onSelected: (_) => setState(() {
                    _formato = v;
                    _sistemaPosti();
                  })),
          ]),
          if (!widget.soloParty) Wrap(spacing: 6, children: [
            for (final (v, t) in const [('pubblico', 'Pubblico'), ('party', 'Party amici')])
              ChoiceChip(label: Text(t, style: const TextStyle(fontFamily: 'AffinitySans')), selected: _visibilita == v, onSelected: (_) => setState(() {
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
          if (_visibilita == 'pubblico') Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text('Ingresso libero'), selected: _ingressoLibero,
              onSelected: (_) => setState(() => _ingressoLibero = true)),
            ChoiceChip(label: const Text('Con quota'), selected: !_ingressoLibero,
              onSelected: (_) => setState(() => _ingressoLibero = false)),
          ]),
          Text(_visibilita == 'party' ? 'Senza quota e senza montepremi; non cambia la classifica 1v1.' : _ingressoLibero ? 'Paghi la creazione. I giocatori entrano gratis.' : 'Il 90% delle quote va al montepremi, ripartito per piazzamento.',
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
        if (torneiVisibili.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Nessun torneo da mostrare in questo elenco.', style: TextStyle(color: kSmorto))),
        for (final t in torneiVisibili)
          Pannello(margin: const EdgeInsets.only(top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t['qualificazione'] == true ? 'Qualificazione settimanale' : t['mondiale'] == true ? 'Torneo mondiale' : t['finaleCircuito'] == true ? 'Finale del circuito' : '${t['visibilita'] == 'party' ? 'Party' : 'Torneo'} ${t['formato'] == 'eliminazione' ? 'a eliminazione' : 'a punteggio'} di @${t['creatore'] ?? ''}',
                style: serif(18)),
            Text('${t['posti'] ?? 0}/${t['capienza'] ?? 0} giocatori · ${_stati[t['stato']] ?? t['stato']}', style: const TextStyle(color: kSmorto)),
            if (t['qualificazione'] == true) const Text('In palio · Ticket e prossimo ingresso gratuito')
            else if (t['mondiale'] == true) const Text('Ingresso · Ticket mondiale')
            else if (t['finaleCircuito'] == true) const Text('Ingresso · 4 ticket')
            else if (t['visibilita'] != 'party')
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
    final salvato = widget.gioco.prefs.getString(_chiaveInvio);
    if (salvato != null) {
      try { _inSospeso = Map<String,dynamic>.from(jsonDecode(salvato) as Map); }
      on FormatException { widget.gioco.prefs.remove(_chiaveInvio); }
    }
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
    if (_letturaTorneo || _occupato) return;
    _letturaTorneo = true;
    final versione = _versioneRichiesta;
    final (j, e) = await widget.gioco.account.acc('torneo-stato', {'id': widget.id});
    _letturaTorneo = false;
    if (!mounted || _occupato || versione != _versioneRichiesta) return;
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

  String get _chiaveInvio => 'torneo-invio:${widget.gioco.account.nick}:${widget.id}';
  Map<String,dynamic>? _inSospeso;
  bool _letturaTorneo = false;
  int _versioneRichiesta = 0;

  Future<void> _mossa(String azione, {int? indice, String? parola}) async {
    if (_occupato) return;
    final dati = _inSospeso ?? {
      'id': widget.id, 'azione': azione,
      'invio': List.generate(4, (_) => Random.secure().nextInt(1<<24).toRadixString(16).padLeft(6,'0')).join(),
      if (_attuale.$1?['mano'] case final int mano) 'mano': mano,
      if (indice != null) 'indice': indice,
      if (parola != null) 'parola': parola,
    };
    _versioneRichiesta++;
    setState(() { _occupato = true; _inSospeso = dati; });
    await widget.gioco.prefs.setString(_chiaveInvio, jsonEncode(dati));
    final (j, e) = await widget.gioco.account.acc('torneo-mossa', dati);
    if (j != null) await widget.gioco.prefs.remove(_chiaveInvio);
    if (!mounted) return;
    setState(() {
      _occupato = false;
      if (j != null) {
        _inSospeso = null;
        _t = Map<String, dynamic>.from(j['torneo'] as Map);
        if (dati['azione'] == 'prova') _parola.clear();
      }
      final percentuale = j?['percentuale'] as num?;
      _esito = e ?? (j?['giusta'] == true ? 'Esatto! 100,00%' : percentuale != null
          ? '«${dati['parola']}» · ${formattaPct(percentuale.toDouble())}' : null);
    });
  }

  Future<void> _esci() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF211A45),
        title: Text('Uscire dal torneo?', style: serif(20)),
        content: Text(_t?['stato'] == 'iscrizioni'
            ? (_t?['mondiale'] == true ? 'Il ticket mondiale tornerà disponibile.' : _t?['finaleCircuito'] == true ? 'I quattro ticket torneranno al tuo account.' : 'Il torneo non è iniziato: la quota ti torna indietro.')
            : 'Resti in classifica con quello che hai fatto, ma non puoi più giocare e la quota non torna.',
            style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Resta')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Esci', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (si != true || !mounted || _occupato) return;
    setState(() => _occupato = true);
    final (j, errore) = await widget.gioco.account.acc('torneo-esci', {'id': widget.id});
    if (j != null) widget.gioco.account.applicaSaldo(j['saldo']);
    if (!mounted) return;
    setState(() => _occupato = false);
    if (j?['ok'] == true) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errore ?? 'Uscita non confermata. Riprova.')));
    }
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

  Iterable<Map> _mieSerie(Map t) sync* {
    final turni = t['tabellone']?['sfide'] as List? ?? const [];
    for (final turno in turni) {
      for (final sfida in (turno as List).whereType<Map>()) {
        if (sfida['sala'] is Map) yield sfida;
      }
    }
  }

  Widget _sala(Map serie) {
    final sala = serie['sala'] as Map;
    return Pannello(child: Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text("Sfida contro @${sala['avversario']}",style:serif(20)),
      Text("Al meglio di ${serie['limite']} · ${serie['vinteA']}–${serie['vinteB']}"),
      if ((sala['pausaDopo'] as num) > 0)
        Text("Pausa dopo l’enigma ${sala['pausaDopo']}"),
      Text(sala['rivalePronto'] == true ? 'Avversario presente' : 'In attesa della conferma dell’avversario'),
      if (sala['pronto'] != true) TextButton(onPressed:_occupato || _inSospeso != null ? null : () => _mossa('pronto'),child:const Text('Ci sono'))
      else const Text('Presenza confermata',style:TextStyle(color:kCiano)),
      if (sala['decisiva'] == true) Text('Puoi chiudere la serie con questo enigma',style:serif(17,color:kOroChiaro)),
    ]));
  }

  Widget _verdetto(Map serie) {
    final a = serie['totaliA'] as Map, b = serie['totaliB'] as Map;
    final criterio = serie['motivo'];
    return Pannello(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text("5–5 · Vince @${serie['vincitore']}",style:serif(22,color:kOroChiaro)),
      for (final (chiave, titolo, motivo) in const [
        ('indizi','Indizi','meno indizi totali'),('tentativi','Tentativi','meno tentativi totali'),
        ('millisecondi','Tempo','meno tempo totale'),
      ]) TweenAnimationBuilder<double>(
        tween:Tween(begin:0,end:1),
        duration:MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:700),
        builder: (_,luce,__) => Text(
          "$titolo · ${chiave == 'millisecondi' ? (a[chiave]/1000).toStringAsFixed(3) : a[chiave]} – ${chiave == 'millisecondi' ? (b[chiave]/1000).toStringAsFixed(3) : b[chiave]}${chiave == 'millisecondi' ? ' s' : ''}",
          style:TextStyle(color:criterio==motivo ? Color.lerp(kTesto,kOroChiaro,luce) : kTesto,
            fontWeight:criterio==motivo ? FontWeight.bold : FontWeight.normal)),
      ),
      Text(criterio.toString(), style:const TextStyle(color:kOroChiaro)),
    ]));
  }

  Future<void> _apriStoricoSerie() async {
    final (j, errore) = await widget.gioco.account.acc('torneo-stato', {'id':widget.id,'storicoSerie':true});
    if (!mounted) return;
    if (j == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errore ?? 'Storico non disponibile.')));
      return;
    }
    final concluse = (j['torneo']?['mancheConcluse'] as List? ?? const []).whereType<Map>();
    await showDialog<void>(context:context, builder:(c) => AlertDialog(
      scrollable:true, title: const Text('Le tue manche concluse'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children:[
        if (concluse.isEmpty) const Text('Le tue parole appariranno alla fine della manche.'),
        for (final m in concluse) ...[
          Text("Turno ${m['turno']} · Enigma ${m['manche']}", style:serif(18)),
          _storico(m),
        ],
      ]),
      actions:[TextButton(onPressed:() => Navigator.pop(c), child: const Text('Chiudi'))],
    ));
  }

  Widget _storico(Map mano) {
    final voci = (mano['storico'] as List? ?? const []).whereType<Map>().toList();
    String esito(Map t) => t['affinita'] is num ? formattaPct((t['affinita'] as num).toDouble()) : 'Percentuale indisponibile';
    final valutati = voci.where((t) => t['affinita'] is num);
    final record = valutati.isEmpty ? null : valutati.reduce((a,b) => a['affinita'] >= b['affinita'] ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (record != null) Text("Record · ${record['parola']} · ${esito(record)} · ${temperaturaAffinita((record['affinita'] as num).toDouble()).$1}",
          style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.bold)),
      if (voci.isNotEmpty) Text("Ultimo · ${voci.last['parola']} · ${esito(voci.last)}"),
      ExpansionTile(tilePadding: EdgeInsets.zero, title: Text("I tuoi tentativi · ${mano['tentativi']}"), children: [
        for (final t in voci.reversed) ListTile(dense: true, title: Text("${t['ordine']}. ${t['parola']}"), trailing: Text(esito(t))),
        if (voci.length < (mano['tentativi'] as num? ?? 0)) const Text('Alcune parole di questa partita precedente non sono disponibili.'),
      ]),
    ]);
  }

  Widget _gioco(Map<String, dynamic> e, int? indice) {
    final indizi = [for (final x in e['indizi'] as List? ?? const []) x.toString()];
    final pausa = (e['pausaSecondi'] as num?)?.toInt() ?? 0;
    if (pausa > 0) return Pannello(child: Text("Pausa ufficiale · ${pausa ~/ 60}:${(pausa % 60).toString().padLeft(2,'0')}", style: serif(21, color:kOroChiaro)));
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
        if ((e['tentativi'] as num? ?? 0) > 0) _storico(e),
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
        flexibleSpace: Image.asset(kImgArte('anfiteatro'), fit: BoxFit.cover, color: const Color(0xB814122D), colorBlendMode: BlendMode.srcATop),
        title: Text(t?['mondiale'] == true ? 'Torneo mondiale' : t?['finaleCircuito'] == true ? 'Finale del circuito' : 'Torneo', style: serif(21)),
        actions: [if (t != null && t['iscritto'] == true && (t['stato'] == 'iscrizioni' || t['stato'] == 'in_corso')) TextButton(onPressed: _occupato ? null : _esci, child: const Text('Esci'))],
      ),
      body: Cosmo(scena: 'anfiteatro', child: t == null
          ? (_errore != null ? ErroreCaricamento(_errore!, riprova: _aggiorna) : const Center(child: CircularProgressIndicator(color: kOro)))
          : ListView(padding: const EdgeInsets.all(14), children: [
              if (_errore != null) ErroreCaricamento(_errore!, riprova: _aggiorna),
              Text('${t['formato'] == 'eliminazione' ? 'Eliminazione' : 'Punteggio'} · ${t['posti']}/${t['capienza']} · ${_TorneiOnlineState._stati[t['stato']] ?? 'Stato in aggiornamento'}',
                  style: const TextStyle(color: kSmorto)),
              if (t['mondiale'] == true) const Text('Torneo mondiale · Eliminazione diretta')
              else if (t['finaleCircuito'] == true) const Text('Podio · Ticket mondiale e giorni senza video', style: TextStyle(color: kOroChiaro))
              else if (t['qualificazione'] == true) const Text('In palio · Ticket e prossimo ingresso gratuito')
              else if (t['stato'] == 'iscrizioni') _QuoteTorneo(t)
              else if (t['visibilita'] != 'party') Text('Montepremi: ${t['montepremi']} monete', style: const TextStyle(color: kOroChiaro)),
              const SizedBox(height: 10),
              if (t['stato'] == 'iscrizioni' && (t['mondiale'] == true || t['finaleCircuito'] == true || t['qualificazione'] == true))
                Text("Inizio del torneo · ${_dataFinale(t['iscrizioniFino'])}"),
              for (final serie in _mieSerie(t))
                if (serie['vincitore'] == null && attuale != null) _sala(serie)
                else if (t['mondiale'] == true && serie['limite'] == 10 && serie['vinteA'] == 5 && serie['vinteB'] == 5 && serie['totaliA'] is Map) _verdetto(serie),
              for (final turno in (t['tabellone']?['sfide'] as List? ?? const []))
                for (final sfida in (turno as List).whereType<Map>())
                  if (sfida['mia'] case final Map mano when mano['finito'] == true && (mano['tentativi'] as num? ?? 0) > 0)
                    _storico(mano),
              if (_inSospeso != null)
                Pannello(child: Column(children: [
                  Text(_esito ?? 'Una mossa è in attesa di conferma.'),
                  PulsanteOro('Recupera invio', onTap: _occupato ? null : () => _mossa('')),
                  TextButton(onPressed: _occupato ? null : () async {
                    await widget.gioco.prefs.remove(_chiaveInvio);
                    if (mounted) { setState(() => _inSospeso = null); await _aggiorna(); }
                  }, child: const Text('Torna allo stato del server')),
                ]))
              else if (attuale != null) _gioco(attuale, indice),
              if (t['stato'] == 'in_corso' && t['iscritto'] == true && attuale == null)
                const Text('Hai finito per ora: aspetta gli altri giocatori o il prossimo turno.', style: TextStyle(color: kTesto)),
              if (t['mio'] is Map) ...[
                const SizedBox(height: 10),
                Text('I tuoi punti: ${(t['mio'] as Map)['punti']} · risolti ${(t['mio'] as Map)['risolti']}', style: const TextStyle(color: kOroChiaro)),
                for (final e in (t['mio'] as Map)['enigmi'] as List? ?? const [])
                  if ((e as Map)['soluzione'] != null) ...[
                    Text('Enigma ${(e['indice'] as num) + 1}: ${e['soluzione']} · ${e['punti']} punti', style: const TextStyle(color: kSmorto)),
                    if ((e['tentativi'] as num? ?? 0) > 0) _storico(e),
                  ],
              ],
              if (t['tabellone'] is Map) ...[
                const SizedBox(height: 10),
                Text('Tabellone', style: serif(18)),
                if ((t['rivali'] as List? ?? const []).isNotEmpty)
                  Text("Rivali simulati · ${(t['rivali'] as List).join(', ')}", style: const TextStyle(color: kSmorto)),
                if (_mieSerie(t).isNotEmpty) TextButton.icon(onPressed:_apriStoricoSerie,
                  icon:const Icon(Icons.history),label:const Text('Le tue manche concluse')),
                for (final (i, turno) in ((t['tabellone'] as Map)['sfide'] as List? ?? const []).indexed) ...[
                  Text('Turno ${i + 1}', style: const TextStyle(color: kOroChiaro)),
                  for (final s in turno as List)
                    Text('${(s as Map)['a'] ?? '—'} contro ${s['b'] ?? '—'}${s['vincitore'] != null ? ' → ${s['vincitore']}' : ''}'
                        "${s['limite'] == null ? '' : ' · ${s['vinteA']}–${s['vinteB']} · Enigma ${s['manche']}/${s['limite']}'}"
                        "${s['vincitore'] != null && s['limite'] != null ? ' · ${s['motivo']}' : ''}"
                        '${s['spareggio'] != null && (s['spareggio'] as num) > 0 ? ' (spareggio)' : ''}',
                        style: const TextStyle(color: kTesto)),
                ],
              ],
              if (risultato != null) ...[
                const SizedBox(height: 12),
                Text('Classifica finale', style: serif(19)),
                for (final r in risultato['classifica'] as List? ?? const [])
                  Text('${(r as Map)['posizione']}° @${r['nick']}${r['simulato']==true ? ' · Rivale' : ''}${r['punti'] != null ? ' · ${r['punti']} punti' : ''}'
                      '${r['premioCircuito'] != null ? ' · ${r['premioCircuito']}' : ''}'
                      '${(r['premio'] as num? ?? 0) > 0 ? ' · +${r['premio']} monete' : ''}',
                      style: const TextStyle(color: kTesto)),
              ],
              if (t['annullato'] is Map)
                Text("Annullato: ${(t['annullato'] as Map)['motivo']}. ${(t['mondiale'] == true || t['finaleCircuito'] == true) ? 'Ticket restituiti' : 'Monete restituite'}.", style: const TextStyle(color: kArancio)),
              const SizedBox(height: 14),
              if (_regole.isNotEmpty) ExpansionTile(
                title: const Text('Regole', style: TextStyle(color: kOroChiaro)),
                children: [for (final r in _regole) Padding(padding: const EdgeInsets.all(6), child: Text('• $r', style: const TextStyle(color: kSmorto)))],
              ),
            ])),
    );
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

  bool _inLettura = false;
  Future<void> _carica() async {
    if (_inLettura) return;
    _inLettura = true;
    final (j, e) = await widget.gioco.account.acc('torneo-spettatore', {'partita': widget.partitaId});
    _inLettura = false;
    if (!mounted) return;
    if (j?['finita'] == true) _poll?.cancel();
    setState(() {
      _dati = j ?? _dati;
      _errore = e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final eventi = _dati?['eventi'] as List? ?? const [];
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'anfiteatro', child: SafeArea(child: Column(children: [
        TestataScena(arte: 'anfiteatro', child: Row(children: [
          IconButton(onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
          Expanded(child: Text(_dati?['finita'] == true ? 'Riepilogo partita' : 'Partita in diretta', style: serif(22, color: kOroTitolo))),
          if (_dati != null && _errore == null && _dati!['finita'] != true)
            const Padding(padding: EdgeInsets.only(right: 16), child: _IndicatoreLive()),
        ])),
        Expanded(child: _dati == null
          ? (_errore != null ? ErroreCaricamento(_errore!, riprova: _carica) : const Center(child: CircularProgressIndicator(color: kOro)))
          : ListView(padding: const EdgeInsets.all(16), children: [
              if (_errore != null) ErroreCaricamento(_errore!, riprova: _carica),
              Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((_dati!['torneo'] ?? 'Torneo').toString(), style: serif(20)),
                Text((_dati!['turno'] ?? 'Partita in corso').toString(),
                  style: const TextStyle(color: kCiano)),
                const SizedBox(height: 4),
                Text(_dati!['finita'] == true ? 'La partita è terminata. Qui trovi gli ultimi tentativi.' : 'Segui i tentativi in diretta. Le parole si rivelano alla fine del duello.',
                  style: const TextStyle(color: kSmorto, fontSize: 12)),
              ])),
              const SizedBox(height: 10),
              for (final d in (_dati?['duelli'] as List? ?? const []).whereType<Map>()) _CieloDuello(d),
              for (final x in eventi)
                Pannello(margin: const EdgeInsets.only(bottom: 7), child: Row(children: [
                  const Icon(Icons.bolt_rounded, color: Color(0xFFFFD978)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(
                    '${x is Map ? (x['giocatore'] ?? 'Giocatore') : 'Giocatore'}  ·  '
                    '${x is Map ? (x['tentativo'] ?? 'ha giocato') : 'ha giocato'}',
                    style: const TextStyle(color: kTesto, fontSize: 14))),
                  if (x is Map && x['affinita'] is num)
                    Text(formattaPct((x['affinita'] as num).toDouble()), style: const TextStyle(color: kCiano, fontWeight: FontWeight.w800)),
                ])),
            ])),
      ]))),
    );
  }
}

class _CieloDuello extends StatelessWidget {
  final Map duello;
  const _CieloDuello(this.duello);

  @override
  Widget build(BuildContext context) {
    final giocatori = (duello['giocatori'] as List).cast<Map>();
    final primo = giocatori.first, secondo = giocatori.last;
    final delta = ((primo['migliore'] as num) - (secondo['migliore'] as num));
    final nome = delta > 0 ? primo['nick'] : secondo['nick'];
    String numero(num n) => n.toStringAsFixed(2).replaceAll('.', ',');
    return Pannello(margin: const EdgeInsets.only(bottom: 10), child: Column(children: [
      Text(duello['chiusa'] == true ? (duello['vincitore'] == null ? "Enigma in parità" : "Vince ${duello['vincitore']}") :
        delta == 0 ? 'Affinità in parità' : '$nome avanti di ${numero(delta.abs())} punti di affinità', style: serif(17)),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final g in giocatori) Expanded(child: Column(children: [
          Text(g['nick'].toString(), textAlign: TextAlign.center),
          FiguraAtlante(identita: "${duello['enigma']}:${g['nick']}", altezza: 64,
            accese: [for (var i = 0; i < ((g['tentativi'] as int) + 1).clamp(8, 201); i++) i < (g['tentativi'] as int)]),
          Text("${numero(g['migliore'])}% · ${g['tentativi']} tent.", style: const TextStyle(color: kCiano)),
        ])),
      ]),
      if (duello['sorpasso'] != null) Text("Ultimo sorpasso · ${duello['sorpasso']}", style: const TextStyle(color: kOroChiaro)),
      if (duello['chiusa'] == true) ExpansionTile(title: const Text('Parole del duello'), children: [
        for (final g in giocatori) ListTile(title: Text(g['nick'].toString()),
          subtitle: Text((g['parole'] as List? ?? const []).join(' · '))),
      ])
    ]));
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
