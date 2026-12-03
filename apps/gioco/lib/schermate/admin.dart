import 'progetto_avventura.dart';
import '../widget/scena_destinazione.dart';
import 'revisione_cieca.dart';
import 'rivali.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';

/// Pannello admin (solo account con il ruolo admin):
/// revisione degli enigmi creati da Surrexi e regali ai giocatori.
class SchermataAdmin extends StatefulWidget {
  final Gioco gioco;
  final List<Map<String, dynamic>>? enigmiProva;
  final List<Map<String, dynamic>>? utentiProva;
  final List<Map<String, dynamic>>? segnalazioniProva;
  final Map<String, dynamic>? numeriProva;
  final Map<String, dynamic>? pagellaProva;
  final Map<String, Map<String, dynamic>>? catalogoProva;
  final int schedaIniziale;
  final bool dettaglio;
  const SchermataAdmin({
    super.key,
    required this.gioco,
    this.enigmiProva,
    this.utentiProva,
    this.segnalazioniProva,
    this.numeriProva,
    this.pagellaProva,
    this.catalogoProva,
    this.schedaIniziale = 0,
    this.dettaglio = false,
  });
  @override
  State<SchermataAdmin> createState() => _SchermataAdminState();
}

class _SchermataAdminState extends State<SchermataAdmin> {
  static const _nomi = ['Enigmi', 'Catalogo', 'Segnalati', 'Categorie', 'Pagella', 'Numeri', 'Diagnostica', 'Giocatori e regali', 'Espansioni', 'Parole', 'Surrexi', 'Casi Detective', 'Rivali di Allusive'];

  List<Widget> get _pagine => [
    _Enigmi(gioco: widget.gioco, prova: widget.enigmiProva),
    _Catalogo(gioco: widget.gioco, prova: widget.catalogoProva),
    _Segnalati(gioco: widget.gioco, prova: widget.segnalazioniProva),
    _ProposteCategorie(gioco: widget.gioco),
    _Pagella(gioco: widget.gioco, prova: widget.pagellaProva),
    _Numeri(gioco: widget.gioco, prova: widget.numeriProva),
    _Diagnostica(gioco: widget.gioco),
    _Regali(gioco: widget.gioco, prova: widget.utentiProva),
    _EspansioniAdmin(gioco: widget.gioco),
    _ParoleSconosciute(gioco: widget.gioco),
    _RegaloAethra(gioco: widget.gioco),
    _CasiAdmin(gioco: widget.gioco),
    RivaliClassica(gioco: widget.gioco, admin: true),
  ];

  Widget _voce(int indice, String descrizione, IconData icona, Color accento) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: const Color(0xFF172036),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: accento.withValues(alpha: .35))),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 3),
          leading: Container(
            width: 42, height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accento.withValues(alpha: .16),
              border: Border.all(color: accento.withValues(alpha: .65)),
            ),
            child: Icon(icona, color: accento, size: 22),
          ),
          title: Text(_nomi[indice], style: const TextStyle(color: kTesto, fontWeight: FontWeight.w800)),
          subtitle: Text(descrizione, style: const TextStyle(color: kSmorto, fontSize: 12)),
          trailing: const Icon(Icons.chevron_right_rounded, color: kOroChiaro),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => SchermataAdmin(gioco: widget.gioco,
              enigmiProva: widget.enigmiProva,
              utentiProva: widget.utentiProva,
              segnalazioniProva: widget.segnalazioniProva,
              numeriProva: widget.numeriProva,
              pagellaProva: widget.pagellaProva,
              catalogoProva: widget.catalogoProva,
              schedaIniziale: indice,
              dettaglio: true),
          )),
        ),
      ),
    );
  }

  Widget _gruppo(String titolo, String nota, IconData icona, List<Widget> voci, Color accento) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(icona, color: accento, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(titolo, style: serif(23))),
      ]),
      const SizedBox(height: 5),
      Text(nota, style: const TextStyle(color: kSmorto, fontSize: 13)),
      const SizedBox(height: 12),
      ...voci,
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final indice = widget.schedaIniziale.clamp(0, _nomi.length - 1);
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'neurale', child: SafeArea(child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 3, 16, 6),
          child: TestataScena(arte: 'neurale', child: Row(children: [
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
            const Icon(Icons.admin_panel_settings_rounded, color: kOro, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text(widget.dettaglio ? _nomi[indice] : 'Centro di controllo', style: serif(21, color: kOroTitolo))),
            if (!widget.dettaglio)
              const Padding(padding: EdgeInsets.only(right: 4), child: Text('ADMIN', style: TextStyle(color: kCiano, letterSpacing: 1.5, fontSize: 10, fontWeight: FontWeight.w900))),
          ])),
        ),
        if (widget.dettaglio)
          Expanded(child: _pagine[indice])
        else
          Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: ScenaDestinazione(arte: kImgArte('neurale'), accento: kCiano,
                altezzaArte: 90, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Revisione e pubblicazione', style: serif(24)),
                  const SizedBox(height: 6),
                  const Text('Proposte, catalogo e segnalazioni. Scegli una sezione per iniziare.',
                    style: TextStyle(color: kSmorto, height: 1.4)),
                ]))),
            _gruppo('Contenuti', 'Revisione e organizzazione degli enigmi', Icons.auto_awesome_rounded, [
              _voce(0, 'Approva, revisiona o scarta le proposte', Icons.extension_rounded, kOroChiaro),
              _voce(1, 'Gestisci il catalogo pubblicato', Icons.menu_book_rounded, kCiano),
              _voce(2, 'Leggi e risolvi le segnalazioni', Icons.flag_rounded, const Color(0xFFFF8FA8)),
              _voce(3, 'Valuta le nuove categorie proposte', Icons.category_rounded, const Color(0xFFBBA6FF)),
              _voce(9, 'Decidi le parole sconosciute', Icons.spellcheck_rounded, const Color(0xFF8FE5BE)),
              _voce(11, 'Approva o rimanda i gialli del Detective', Icons.manage_search_rounded, const Color(0xFFFFA86A)),
            ], kCiano),
            _gruppo('Community', 'Supporto ai giocatori', Icons.groups_rounded, [
              _voce(7, 'Cerca giocatori e invia regali', Icons.card_giftcard_rounded, const Color(0xFFFFC2E8)),
            ], const Color(0xFFFFC2E8)),
            _gruppo('Controllo e qualità', 'Numeri, feedback e aggiornamenti', Icons.insights_rounded, [
              _voce(4, 'Leggi la pagella dei contenuti', Icons.rate_review_rounded, const Color(0xFFFFA86A)),
              _voce(5, 'Statistiche e uso dell’app', Icons.bar_chart_rounded, kCiano),
              _voce(12, 'Calibra le personalità e confronta i risultati', Icons.tune_rounded, kCiano),
              _voce(6, 'Segnalazioni, errori e aggiornamenti', Icons.science_rounded, const Color(0xFFBBA6FF)),
            ], const Color(0xFFFFA86A)),
            _gruppo('Surrexi e Shop', 'Espansioni e servizio dell’assistente', Icons.auto_awesome, [
              _voce(8, 'Crea, rivedi e pubblica espansioni', Icons.inventory_2_rounded, kOroChiaro),
              _voce(10, 'Stato e accessi Surrexi', Icons.support_agent_rounded, const Color(0xFF8FE5BE)),
            ], kOroChiaro),
          ])),
      ]))),
    );
  }
}

// ---------------------------------------------------------------- enigmi

/// Generazione manuale disponibile solo quando il Worker espone un pool approvato.
class _EspansioniAdmin extends StatefulWidget {
  final Gioco gioco;
  const _EspansioniAdmin({required this.gioco});
  @override
  State<_EspansioniAdmin> createState() => _EspansioniAdminState();
}

class _EspansioniAdminState extends State<_EspansioniAdmin> {
  Map<String, dynamic>? _dati;
  bool _occupato = false;
  String? _erroreLettura;
  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    final (j, errore) = await widget.gioco.account.gestione('espansioni');
    if (mounted) setState(() { _dati = j; _erroreLettura = errore; });
  }

  /// «Crea enigmi ora»: il server avvisa il pod, che controlla ogni 10 minuti e fa partire il lotto.
  Future<void> _creaOra() async {
    final (stato, _) = await widget.gioco.account.gestione('crea-ora-stato');
    final att = (stato?['richiesta'] as Map?);
    if (att != null && att['stato'] != 'fatta') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          att['stato'] == 'in_attesa' ? 'Richiesta già inviata: il pod la prende entro 10 minuti.' : 'Surrexi sta già creando il lotto (${att['quanti']} enigmi).')));
      return;
    }
    final bozze = [for (final x in _dati?['pacchetti'] as List? ?? const []) if ((x as Map)['stato'] == 'bozza') x];
    final quanti = TextEditingController(text: '10'), cat = TextEditingController(), sub = TextEditingController();
    var dest = 'auto';
    String? esp = bozze.isNotEmpty ? bozze.first['id'].toString() : null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) => AlertDialog(
        backgroundColor: const Color(0xFF201941),
        title: Text('Crea enigmi ora', style: serif(20)),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: quanti, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto),
              decoration: const InputDecoration(labelText: 'Quanti enigmi (1–60)')),
          TextField(controller: cat, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Categoria (facoltativa)')),
          TextField(controller: sub, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Sottocategoria (facoltativa)')),
          const SizedBox(height: 10),
          for (final (v, t) in [('auto', 'Come decide Surrexi'), ('gratis', 'Per il gioco gratuito'), if (bozze.isNotEmpty) ('espansione', 'Per un\'espansione che ho creato')])
            RadioListTile<String>(value: v, groupValue: dest, onChanged: (x) => set(() => dest = x ?? 'auto'), dense: true,
                activeColor: kOroChiaro, title: Text(t, style: const TextStyle(color: kTesto, fontSize: 14))),
          if (dest == 'espansione')
            DropdownButton<String>(value: esp, isExpanded: true, dropdownColor: const Color(0xFF201941),
                items: [for (final b in bozze) DropdownMenuItem(value: b['id'].toString(), child: Text(b['titolo'].toString(), style: const TextStyle(color: kTesto)))],
                onChanged: (x) => set(() => esp = x)),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Chiedi a Surrexi', style: TextStyle(color: kOroChiaro))),
        ],
      )),
    );
    if (ok != true || !mounted) return;
    setState(() => _occupato = true);
    final (_, err) = await widget.gioco.account.gestione('crea-ora-chiedi', {
      'quanti': int.tryParse(quanti.text.trim()) ?? 0,
      if (cat.text.trim().isNotEmpty) 'categoria': cat.text.trim(),
      if (sub.text.trim().isNotEmpty) 'sottocategoria': sub.text.trim(),
      'destinazione': dest,
      if (dest == 'espansione' && esp != null) 'espansione': esp,
    });
    if (!mounted) return;
    setState(() => _occupato = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Richiesta inviata. Il pod la prende entro 10 minuti (deve essere acceso).')));
  }

  Future<void> _genera(String taglia) async {
    if (_occupato || _dati == null) return;
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF201941),
        title: Text('Generare espansione $taglia?', style: serif(20)),
        content: const Text('Surrexi userà solo enigmi già approvati e non assegnati. Il pacchetto resterà in revisione prima della pubblicazione.',
            style: TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Genera', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _occupato = true);
    final (_, err) = await widget.gioco.account.gestione('espansioni-genera', {'taglia': taglia});
    if (!mounted) return;
    setState(() => _occupato = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Pacchetto creato. Controllalo prima di pubblicarlo.')));
    _carica();
  }

  Future<void> _azione(String rotta, Map<String, dynamic> corpo, String ok) async {
    setState(() => _occupato = true);
    final (_, err) = await widget.gioco.account.gestione(rotta, corpo);
    if (!mounted) return;
    setState(() => _occupato = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? ok)));
    await _carica();
  }

  /// Revisione di un pacchetto: titolo, descrizione e prezzo (solo per le bozze), poi pubblica o ritira.
  Future<void> _apri(Map<String, dynamic> p) async {
    final titolo = TextEditingController(text: p['titolo']?.toString() ?? '');
    final descrizione = TextEditingController(text: p['descrizione']?.toString() ?? '');
    final prezzo = TextEditingController(text: '${p['prezzoMonete'] ?? ''}');
    final bozza = p['stato'] == 'bozza';
    final scelta = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF201941),
      builder: (c) => SingleChildScrollView(child: Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, 18 + MediaQuery.of(c).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Pacchetto ${p['taglia']} · ${p['stato']}', style: serif(20)),
          const SizedBox(height: 10),
          TextField(controller: titolo, enabled: bozza, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Titolo')),
          TextField(controller: descrizione, enabled: bozza, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Descrizione')),
          TextField(controller: prezzo, enabled: bozza, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto),
              decoration: const InputDecoration(labelText: 'Prezzo in monete (10–5000)')),
          const SizedBox(height: 8),
          Text('Enigmi: ${(p['enigmi'] as List? ?? const []).join(', ')}', style: const TextStyle(color: kSmorto, fontSize: 11.5)),
          const SizedBox(height: 14),
          if (p['avventura'] is Map) OutlinedButton(onPressed: () => Navigator.pop(c, 'revisione'), child: const Text('Anteprima e revisione del racconto')),
          if (bozza) ...[
            if (p['richiesta'] is Map) Text('Surrexi sta preparando ancora ${(p['richiesta'] as Map)['quanti']} enigmi per questa espansione.',
                style: const TextStyle(color: kCiano, fontSize: 12.5)),
            if (p['avventura'] is! Map) OutlinedButton(onPressed: () => Navigator.pop(c, 'aethra'), child: const Text('Chiedi a Surrexi enigmi su questo tema')),
            const SizedBox(height: 6),
            FilledButton(onPressed: () => Navigator.pop(c, 'salva'), child: const Text('Salva le modifiche')),
            const SizedBox(height: 6),
            FilledButton(onPressed: () => Navigator.pop(c, 'pubblica'), child: const Text('Salva e pubblica nello Shop')),
            TextButton(onPressed: () => Navigator.pop(c, 'ritira'), child: const Text('Scarta la bozza (gli enigmi tornano liberi)')),
          ] else if (p['stato'] == 'pronto')
            TextButton(onPressed: () => Navigator.pop(c, 'ritira'), child: const Text('Ritira dallo Shop (chi l\'ha comprato lo tiene)')),
        ]),
      )),
    );
    if (scelta == null || !mounted) return;
    final id = p['id'];
    if (scelta == 'revisione') {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => RevisioneAvventura(gioco: widget.gioco, id: id.toString())));
      await _carica();
      return;
    }
    if (scelta == 'aethra') {
      final quanti = await showDialog<int>(
        context: context,
        builder: (c) => SimpleDialog(
          backgroundColor: const Color(0xFF201941),
          title: Text('Quanti enigmi chiedi a Surrexi?', style: serif(19)),
          children: [for (final n in const [5, 10, 20]) SimpleDialogOption(onPressed: () => Navigator.pop(c, n), child: Text('$n enigmi', style: const TextStyle(color: kTesto)))],
        ),
      );
      if (quanti == null || !mounted) return;
      await _azione('espansione-chiedi-aethra', {'id': id, 'quanti': quanti},
          'Chiesto a Surrexi: crea $quanti enigmi sul tema e li trovi in Enigmi, già destinati a questa espansione.');
      return;
    }
    if (scelta == 'salva' || scelta == 'pubblica') {
      setState(() => _occupato = true);
      final (_, err) = await widget.gioco.account.gestione('espansione-modifica', {
        'id': id, 'titolo': titolo.text, 'descrizione': descrizione.text, 'prezzoMonete': int.tryParse(prezzo.text.trim()) ?? p['prezzoMonete'],
      });
      if (!mounted) return;
      setState(() => _occupato = false);
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
        return;
      }
      if (scelta == 'salva') {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Modifiche salvate.')));
        await _carica();
        return;
      }
      await _azione('espansione-pubblica', {'id': id}, 'Pubblicato: ora è nello Shop.');
    } else if (scelta == 'ritira') {
      await _azione('espansione-ritira', {'id': id, 'motivo': 'deciso dall\'admin'}, bozza ? 'Bozza scartata.' : 'Ritirato dallo Shop.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final disponibili = _dati?['disponibili'] as Map? ?? const {};
    final pacchetti = _dati?['pacchetti'] as List? ?? const [];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Fucina delle costellazioni', style: serif(22)),
        const SizedBox(height: 8),
        const Text('Crea pacchetti con enigmi approvati. Nessun pacchetto va nello shop finché non è completo e pubblicato.',
            style: TextStyle(color: kTesto, height: 1.4)),
      ])),
      if (_erroreLettura != null) ErroreCaricamento(_erroreLettura!, riprova: _carica)
      else if (_dati == null) const LinearProgressIndicator(semanticsLabel: 'Caricamento del catalogo'),
      const SizedBox(height: 12),
      if (_dati != null) ...[
        PulsanteOro('Nuova avventura narrativa', onTap: _occupato ? null : () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataProgettoAvventura(gioco: widget.gioco)));
          await _carica();
        }),
        const SizedBox(height: 12),
        PulsanteOro('Crea enigmi ora', onTap: _occupato ? null : _creaOra),
        const SizedBox(height: 12),
      ],
      for (final (taglia, quanti, colore) in const [
        ('piccolo', 5, kCiano),
        ('medio', 10, Color(0xFFC391FF)),
        ('grande', 20, Color(0xFFFFC782)),
      ])
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            image: immagineNebulosa(tinta: const Color(0xBB221541)),
            border: Border.all(color: colore),
          ),
          child: Row(children: [
            Icon(Icons.auto_awesome, color: colore, size: 33),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(taglia.toUpperCase(), style: TextStyle(color: colore, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
              Text('$quanti enigmi · disponibili: ${disponibili[taglia] ?? '—'}', style: const TextStyle(color: kTesto, fontSize: 12)),
            ])),
            TextButton(onPressed: _dati != null && !_occupato && (disponibili[taglia] as num? ?? 0) >= quanti
                ? () => _genera(taglia) : null, child: const Text('Genera', style: TextStyle(color: kOroChiaro))),
          ]),
        ),
      if (_dati != null) ...[
        if (_dati?['catalogoRevisionato'] != true) TextButton.icon(icon: const Icon(Icons.library_books), label: const Text('Applica la revisione dei 39 enigmi e prepara le espansioni'),
          onPressed: _occupato ? null : () => _azione('catalogo-ripartisci', {}, 'Catalogo revisionato. Le espansioni sono nelle bozze.')),
        PulsanteOro('Nuova espansione', onTap: _occupato
            ? null
            : () async {
                final id = await nuovaEspansione(context, widget.gioco);
                if (id != null) await _carica();
              }),
        const SizedBox(height: 8),
      ],
      if (_dati != null)
        SwitchListTile(
          value: _dati?['auto'] == true,
          title: const Text('Bozze automatiche', style: TextStyle(color: kTesto)),
          subtitle: const Text('Quando ci sono abbastanza enigmi riservati, il server prepara una bozza. Non pubblica mai da solo.',
              style: TextStyle(color: kSmorto, fontSize: 12)),
          onChanged: _occupato ? null : (v) => _azione('espansioni-auto', {'auto': v}, v ? 'Bozze automatiche attive.' : 'Bozze automatiche spente.'),
        ),
      if (_dati != null)
        SwitchListTile(
          value: _dati?['pubblicaDaSola'] != false,
          title: const Text('Pubblica da sola quando è completa', style: TextStyle(color: kTesto)),
          subtitle: const Text('Gli album completi possono andare nello Shop da soli. Le avventure narrative richiedono sempre la pubblicazione dell’admin.',
              style: TextStyle(color: kSmorto, fontSize: 12)),
          onChanged: _occupato ? null : (v) => _azione('espansioni-pubblica-da-sola', {'si': v}, v ? 'Le espansioni complete vanno nello Shop da sole.' : 'Le pubblichi tu.'),
        ),
      const SizedBox(height: 10),
      if (pacchetti.isNotEmpty) ...[
        Text('Pacchetti creati', style: serif(19)),
        for (final x in pacchetti)
          Card(
            color: const Color(0xFF1B1538),
            child: ListTile(
              title: Text((x as Map)['titolo']?.toString() ?? 'Senza titolo', style: const TextStyle(color: kTesto)),
              subtitle: Text(
                  '${x['taglia']} · ${(x['enigmi'] as List? ?? const []).length} enigmi · ${x['prezzoMonete']} monete · '
                  '${const {'bozza': 'bozza da rivedere', 'pronto': 'nello Shop', 'ritirato': 'ritirato', 'scartato': 'scartato'}[x['stato']] ?? x['stato']}',
                  style: const TextStyle(color: kSmorto)),
              trailing: const Icon(Icons.chevron_right, color: kOroChiaro),
              onTap: () => _apri(Map<String, dynamic>.from(x)),
            ),
          ),
      ],
    ]);
  }
}

class _Enigmi extends StatefulWidget {
  final Gioco gioco;
  final List<Map<String, dynamic>>? prova;
  const _Enigmi({required this.gioco, this.prova});
  @override
  State<_Enigmi> createState() => _EnigmiState();
}

class _EnigmiState extends State<_Enigmi> with AutomaticKeepAliveClientMixin {
  static const _filtri = [
    ('giocatori', 'Proposte giocatori', 'giocatore'),
    ('nuovi', 'Da approvare', 'nuovo'),
    ('revisione', 'Da Surrexi', 'revisione'),
    ('tornati', 'Tornati da Surrexi', 'tornati'),
    ('bocciati', 'Non piacciono ai giocatori', 'bocciati'),
    ('rimandati', 'Rimandati in revisione', 'rimandati'),
    ('tenuti', 'Approvati', 'ok'),
    ('scartati', 'Scartati', 'no'),
    ('tutti', 'Tutti', ''),
  ];
  String _filtro = 'nuovi';
  List<Map<String, dynamic>> _enigmi = [];

  /// Idea 8: enigmi in serie — si scelgono più carte e si decide per tutte insieme.
  bool _serie = false, _cieca = true;
  final _letteAllaCieca = <String>{};
  final Set<String> _scelti = {};
  Map<String, dynamic> _conta = {};
  String? _errore;
  bool _carica = true;

  bool _pausa = false;
  bool _pausaOccupato = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.prova == null) {
      _caricaNomiEsp();
      _caricaPausa();
    }
    _aggiorna();
  }

  Future<void> _caricaPausa() async {
    final (j, _) = await widget.gioco.account.gestione('pausa-enigmi-stato');
    if (!mounted || j == null) return;
    setState(() => _pausa = j['pausa'] == true);
  }

  Future<void> _cambiaPausa(bool pausa) async {
    if (widget.prova != null) return;
    setState(() => _pausaOccupato = true);
    final (j, err) = await widget.gioco.account.gestione('pausa-enigmi', {'pausa': pausa});
    if (!mounted) return;
    setState(() {
      _pausaOccupato = false;
      if (err == null && j != null) _pausa = pausa;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? (pausa ? 'Produzione fermata: Surrexi non crea più enigmi da sola.' : 'Produzione ripresa: Surrexi torna a creare enigmi.')),
      backgroundColor: err == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
  }

  Future<void> _aggiorna() async {
    setState(() {
      _carica = true;
      _errore = null;
    });
    if (widget.prova != null) {
      _enigmi = [for (final e in widget.prova!)
        if (_filtro == 'giocatori' ? e['origine'] == 'giocatore' && _stato(e) == 'nuovo' : _filtro == 'tutti' || _stato(e) == _filtri.firstWhere((f) => f.$1 == _filtro).$3) e];
      _conta = {for (final k in ['nuovo', 'ok', 'no', 'revisione']) k: widget.prova!.where((e) => _stato(e) == k).length};
      setState(() => _carica = false);
      return;
    }
    final (j, e) = await widget.gioco.account.gestione('enigmi?filtro=${_filtro == 'giocatori' ? 'tutti' : _filtro}');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      if (j != null) {
        _enigmi = [for (final x in j['enigmi'] as List? ?? const [])
          if (_filtro != 'giocatori' || ((x as Map)['origine'] == 'giocatore' && x['stato'] == 'nuovo')) Map<String, dynamic>.from(x as Map)];
        _conta = Map<String, dynamic>.from(j['conta'] as Map? ?? const {});
      }
    });
  }

  static String _stato(Map<String, dynamic> e) => (e['stato'] ?? 'nuovo').toString();

  /// Sceglie in quale espansione (in bozza) mettere l'enigma; si può anche crearne una nuova al volo.
  Future<String?> _scegliEspansione(Map<String, dynamic> e) async {
    final (j, err) = await widget.gioco.account.gestione('espansioni');
    if (!mounted) return null;
    if (j == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Espansioni non disponibili.')));
      return null;
    }
    final aperte = [
      for (final x in j['pacchetti'] as List? ?? const [])
        if ((x as Map)['stato'] == 'bozza') Map<String, dynamic>.from(x)
    ];
    final taglie = Map<String, dynamic>.from(j['taglie'] as Map? ?? const {});
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF201941),
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(14), children: [
          Text('In quale espansione va «${e['parola']}»?', style: serif(19)),
          const SizedBox(height: 8),
          for (final p in aperte)
            ListTile(
              leading: Icon(p['id'] == e['perEspansione'] ? Icons.star_rounded : Icons.auto_awesome, color: kOro),
              title: Text(p['titolo'].toString(), style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
              subtitle: Text('${(p['enigmi'] as List? ?? const []).length}/${taglie[p['taglia']] ?? '?'} enigmi · ${p['taglia']}'
                  '${p['id'] == e['perEspansione'] ? ' · creato da Surrexi per questa' : ''}', style: const TextStyle(color: kSmorto)),
              onTap: () => Navigator.pop(c, p['id'].toString()),
            ),
          ListTile(
            leading: const Icon(Icons.add_circle_outline, color: kCiano),
            title: const Text('Nuova espansione…', style: TextStyle(color: kCiano)),
            onTap: () => Navigator.pop(c, '+'),
          ),
        ]),
      ),
    );
    if (scelta != '+' || !mounted) return scelta;
    return nuovaEspansione(context, widget.gioco);
  }

  /// Nomi delle espansioni (per mostrare dove Surrexi vuole mettere ogni enigma).
  Map<String, String> _nomiEsp = {};
  Future<void> _caricaNomiEsp() async {
    final (j, _) = await widget.gioco.account.gestione('espansioni');
    if (!mounted || j == null) return;
    setState(() => _nomiEsp = {for (final x in j['pacchetti'] as List? ?? const []) (x as Map)['id'].toString(): x['titolo'].toString()});
  }

  Future<void> _decidi(Map<String, dynamic> e, String stato, {bool espansioni = false, bool tornei = false, bool gratis = false}) async {
    String? espansione;
    if (espansioni) {
      espansione = await _scegliEspansione(e);
      if (espansione == null) return;
    }
    final prima = _stato(e);
    setState(() {
      e['stato'] = stato;
      if (_filtro != 'tutti' && _filtro != 'rimandati') _enigmi.remove(e);
      _conta[prima] = ((_conta[prima] as num?) ?? 1) - 1;
      _conta[stato] = ((_conta[stato] as num?) ?? 0) + 1;
    });
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('enigma', {
      'id': e['id'], 'stato': stato, if (espansioni) 'destinazione': 'espansioni', if (espansione != null) 'espansione': espansione, if (tornei) 'destinazione': 'tornei',
      if (gratis) 'gratis': true,
    });
    if (err == null && mounted && stato == 'ok' && !espansioni && !tornei && e['perEspansione'] != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(gratis ? 'Reso gratis: entra nel gioco normale.' : 'Approvato in «${_nomiEsp[e['perEspansione']] ?? e['perEspansione']}».')));
      _caricaNomiEsp();
    }
    if (err == null && (espansioni || tornei) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tornei ? 'Riservato ai tornei: non andrà mai sui telefoni.' : 'Messo nell\'espansione: non andrà gratis nel gioco.')));
    }
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err), backgroundColor: const Color(0xFF5A1F2A)));
      _aggiorna();
    }
  }


  /// Rifai: tutto l'enigma torna a Surrexi; quando l'ha riscritto ricompare in «Tornati da Surrexi».
  Future<void> _rifai(Map<String, dynamic> e, [String? segnalazione]) async {
    final motivo = segnalazione ?? await _chiediPerche(context,
        titolo: 'Rifare «${e['parola']}»?',
        spiega: 'Surrexi riscrive tutti gli indizi. Quando ha finito lo ritrovi in «Tornati da Surrexi».',
        pulsante: 'Manda a Surrexi');
    if (motivo == null || !mounted) return;
    final prima = _stato(e);
    setState(() {
      e['stato'] = 'revisione';
      if (_filtro != 'tutti' && _filtro != 'revisione' && _filtro != 'rimandati') _enigmi.remove(e);
      _conta[prima] = ((_conta[prima] as num?) ?? 1) - 1;
      _conta['revisione'] = ((_conta['revisione'] as num?) ?? 0) + 1;
    });
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('rifai', {'id': e['id'], 'motivo': motivo});
    _esito(err, 'Mandato a Surrexi da rifare: lo ritrovi in «Tornati da Surrexi».');
  }

  /// Elimina: via per sempre dalla bacheca; Surrexi riceve il perché e impara a non ripetere quella struttura.
  Future<void> _elimina(Map<String, dynamic> e) async {
    final motivo = await _chiediPerche(context,
        titolo: 'Eliminare «${e['parola']}» per sempre?',
        spiega: 'Sparisce dalla bacheca e dal gioco. Surrexi riceve l\'enigma con le sue revisioni e impara che quella struttura non va.',
        pulsante: 'Elimina');
    if (motivo == null || !mounted) return;
    final prima = _stato(e);
    setState(() {
      _enigmi.remove(e);
      _conta[prima] = ((_conta[prima] as num?) ?? 1) - 1;
    });
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('elimina', {'id': e['id'], 'motivo': motivo});
    _esito(err, 'Eliminato. Surrexi ne terrà conto.');
  }

  Future<void> _inSerie(String azione) async {
    final lista = [for (final e in _enigmi) if (_scelti.contains(e['id'].toString())) e];
    if (lista.isEmpty) return;
    String motivo = '';
    if (azione != 'ok') {
      final m = await _chiediPerche(context,
          titolo: azione == 'elimina' ? 'Eliminare ${lista.length} enigmi per sempre?' : 'Rifare ${lista.length} enigmi?',
          spiega: azione == 'elimina'
              ? 'Spariscono dalla bacheca e dal gioco. Surrexi riceve il perché e impara a non ripetere quelle strutture.'
              : 'Surrexi riscrive tutti gli indizi di ciascuno; li ritrovi in «Tornati da Surrexi».',
          pulsante: azione == 'elimina' ? 'Elimina tutti' : 'Manda a Surrexi');
      if (m == null || !mounted) return;
      motivo = m;
    }
    setState(() {
      for (final e in lista) {
        _enigmi.remove(e);
      }
      _scelti.clear();
    });
    if (widget.prova != null) return;
    var errori = 0;
    for (final e in lista) {
      final (_, err) = switch (azione) {
        'ok' => await widget.gioco.account.gestione('enigma', {'id': e['id'], 'stato': 'ok'}),
        'elimina' => await widget.gioco.account.gestione('elimina', {'id': e['id'], 'motivo': motivo}),
        _ => await widget.gioco.account.gestione('rifai', {'id': e['id'], 'motivo': motivo}),
      };
      if (err != null) errori++;
    }
    _esito(errori == 0 ? null : '$errori non riusciti: riprova.',
        '${lista.length} enigmi ${azione == 'ok' ? 'approvati' : azione == 'elimina' ? 'eliminati' : 'mandati a Surrexi'}.');
    _aggiorna();
  }

  void _esito(String? err, String ok) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? ok),
      backgroundColor: err == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
    if (err != null) _aggiorna();
  }

  /// Segnala un indizio sbagliato: l'enigma torna a Surrexi, che lo riscrive e impara dall'errore.
  Future<void> _segnala(Map<String, dynamic> e, int indice) async {
    final indizi = [for (final x in e['indizi'] as List? ?? const []) x.toString()];
    final motivo = await _chiediMotivo(context, indizi[indice], indice);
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
      content: Text(err ?? 'Mandato a Surrexi: lo riscrive appena il pod è acceso, poi torna qui da approvare.'),
      backgroundColor: err == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
    if (err != null) _aggiorna();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(children: [
      if (widget.prova == null)
        Container(
          margin: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1738),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _pausa ? const Color(0xFFFFC46B) : const Color(0xFF4E4392)),
          ),
          child: Row(children: [
            Icon(_pausa ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                color: _pausa ? const Color(0xFFFFC46B) : const Color(0xFF66E9AE), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _pausa ? 'Produzione di enigmi in pausa' : 'Surrexi produce enigmi in automatico',
                style: const TextStyle(color: kTesto, fontWeight: FontWeight.w600),
              ),
            ),
            if (_pausaOccupato)
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kOroChiaro))
            else
              OutlinedButton(
                onPressed: () => _cambiaPausa(!_pausa),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _pausa ? const Color(0xFF66E9AE) : const Color(0xFFFFC46B),
                  side: BorderSide(color: _pausa ? const Color(0xFF66E9AE) : const Color(0xFFFFC46B)),
                ),
                child: Text(_pausa ? 'Riprendi' : 'Ferma'),
              ),
          ]),
        ),
      SizedBox(
        height: 54,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(14, 10, 14, 4), children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              selected: _serie,
              onSelected: (v) => setState(() {
                _serie = v;
                _scelti.clear();
              }),
              avatar: Icon(Icons.checklist_rounded, size: 18, color: _serie ? const Color(0xFF21132A) : kOroChiaro),
              label: const Text('In serie'),
              labelStyle: TextStyle(color: _serie ? const Color(0xFF21132A) : kTesto, fontWeight: FontWeight.w600),
              selectedColor: kOro,
              backgroundColor: const Color(0xFF1B1738),
              side: const BorderSide(color: Color(0xFF8A7049)),
              showCheckmark: false,
            ),
          ),
          for (final f in _filtri)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: _filtro == f.$1,
                onSelected: (_) {
                  _filtro = f.$1;
                  _scelti.clear();
                  _aggiorna();
                },
                label: Text(f.$1 == 'giocatori' || f.$3.isEmpty ? f.$2 : '${f.$2} · ${_conta[f.$3] ?? 0}'),
                labelStyle: TextStyle(color: _filtro == f.$1 ? const Color(0xFF21132A) : kTesto, fontWeight: FontWeight.w600),
                selectedColor: kOro,
                backgroundColor: const Color(0xFF1B1738),
                side: const BorderSide(color: Color(0xFF4E4392)),
                showCheckmark: false,
              ),
            ),
        ]),
      ),
      if (_serie)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
          child: Row(children: [
            TextButton(
              onPressed: () => setState(() {
                if (_scelti.length == _enigmi.length) {
                  _scelti.clear();
                } else {
                  _scelti.addAll(_enigmi.map((e) => e['id'].toString()));
                }
              }),
              child: Text(_scelti.length == _enigmi.length && _enigmi.isNotEmpty ? 'Nessuno' : 'Tutti', style: const TextStyle(color: kOroChiaro)),
            ),
            Text('${_scelti.length} scelti', style: const TextStyle(color: kSmorto)),
            const Spacer(),
            IconButton(
                tooltip: 'Elimina',
                onPressed: _scelti.isEmpty ? null : () => _inSerie('elimina'),
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF5C7A))),
            IconButton(
                tooltip: 'Rifai',
                onPressed: _scelti.isEmpty ? null : () => _inSerie('rifai'),
                icon: const Icon(Icons.autorenew_rounded, color: Color(0xFFFFC46B))),
            IconButton(
                tooltip: 'Approva',
                onPressed: _scelti.isEmpty ? null : () => _inSerie('ok'),
                icon: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF66E9AE))),
          ]),
        )
      else if ((_filtro == 'nuovi' || _filtro == 'giocatori') && _enigmi.isNotEmpty)
        SwitchListTile(dense: true, title: const Text('Revisione alla cieca'), value: _cieca,
          onChanged: (v) => setState(() => _cieca = v)),
      if (_filtro == 'giocatori')
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: Text('Proposte inviate dai giocatori: leggi parola e indizi, poi scegli se pubblicare, mandare a Surrexi o eliminare con una motivazione.',
              style: TextStyle(color: kCiano, fontSize: 12.5, height: 1.3)),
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
                          'nuovi' => 'Nessun enigma da approvare.\nSurrexi ne crea altri quando accendi il pod.',
                          'revisione' => 'Nessun enigma in revisione.\nQui vedi quelli che hai rimandato a Surrexi.',
                          'tornati' => 'Nessun enigma tornato da Surrexi.\nQui arrivano quelli che hai fatto rifare, appena Surrexi li riscrive.',
                          'bocciati' => 'Nessun enigma bocciato dai giocatori.\nCon troppi 👎 un enigma torna da solo a Surrexi.',
                          'rimandati' => 'Non hai ancora rimandato nessun enigma a Surrexi.\nQui restano tutti, anche dopo la correzione.',
                          _ => 'Nessun enigma qui.',
                        },
                        onRiprova: _aggiorna)
                    : RefreshIndicator(
                        color: kOro,
                        onRefresh: _aggiorna,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                          itemCount: _enigmi.length,
                          itemBuilder: (_, i) {
                            final e = _enigmi[i];
                            if (_cieca && !_serie && !_letteAllaCieca.contains(e['id'].toString()) && (_filtro == 'nuovi' || _filtro == 'giocatori')) {
                              return Card(child: ListTile(title: Text('Enigma ${i+1}'), subtitle: Text('${(e['indizi'] as List? ?? []).length} indizi'),
                                trailing: const Icon(Icons.chevron_right), onTap: () async {
                                  final motivo = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => RevisioneCieca(enigma: e, gioco: widget.gioco)));
                                  if (!mounted) return;
                                  if (motivo == null) return;
                                  if (motivo.isNotEmpty) { await _rifai(e,motivo); } else { setState(() => _letteAllaCieca.add(e['id'].toString())); }
                                }));
                            }
                            final carta = _CartaEnigma(
                              e: e,
                              onTieni: () => _decidi(e, 'ok'),
                              onEspansione: e['proposta'] == true || e['perEspansione'] != null ? null : () => _decidi(e, 'ok', espansioni: true),
                              onGratis: e['perEspansione'] == null ? null : () => _decidi(e, 'ok', gratis: true),
                              nomeEspansione: _nomiEsp[e['perEspansione']],
                              onTornei: e['proposta'] == true ? null : () => _decidi(e, 'ok', tornei: true),
                              onScarta: () => _rifai(e),
                              onElimina: () => _elimina(e),
                              onSegnala: (k) => _segnala(e, k),
                            );
                            if (_serie) {
                              final id = e['id'].toString(), si = _scelti.contains(id);
                              return GestureDetector(
                                onTap: () => setState(() => si ? _scelti.remove(id) : _scelti.add(id)),
                                child: Stack(children: [
                                  AbsorbPointer(child: Opacity(opacity: si ? 1 : .7, child: carta)),
                                  Positioned(
                                    top: 10,
                                    right: 10,
                                    child: Icon(si ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                                        color: si ? kOro : kSmorto, size: 30),
                                  ),
                                ]),
                              );
                            }
                            if (_filtro != 'nuovi') return carta;
                            // Idea 83: scorri a destra per approvare, a sinistra per scartare.
                            return Dismissible(
                              key: ValueKey('enigma-${e['id']}'),
                              background: const _Sfondo(destra: false),
                              secondaryBackground: const _Sfondo(destra: true),
                              confirmDismiss: (d) async {
                                if (d == DismissDirection.startToEnd) return true;
                                await _rifai(e);
                                return false;
                              },
                              onDismissed: (_) => _decidi(e, 'ok'),
                              child: carta,
                            );
                          },
                        ),
                      ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- catalogo (gli enigmi dell'app, non di Surrexi)

class _Catalogo extends StatefulWidget {
  final Gioco gioco;
  final Map<String, Map<String, dynamic>>? prova;
  const _Catalogo({required this.gioco, this.prova});
  @override
  State<_Catalogo> createState() => _CatalogoState();
}

class _CatalogoState extends State<_Catalogo> with AutomaticKeepAliveClientMixin {
  static const _filtri = [
    ('tutti', 'Tutti'),
    ('base', 'Mai controllati'),
    ('bocciati', 'Non piacciono'),
    ('nuovo', 'Da approvare'),
    ('revisione', 'Da Surrexi'),
    ('ok', 'Corretti'),
    ('no', 'Tolti'),
  ];
  String _filtro = 'tutti';
  String _cerca = '';
  Map<String, Map<String, dynamic>> _server = {};
  Map<String, dynamic> _voti = {};
  Map<String, dynamic> _stat = {};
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
      _server = widget.prova!;
      setState(() => _carica = false);
      return;
    }
    final (j, e) = await widget.gioco.account.gestione('catalogo');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      if (j != null) {
        _server = {
          for (final x in j['enigmi'] as List? ?? const [])
            (x as Map)['id'].toString(): Map<String, dynamic>.from(x),
        };
        _voti = Map<String, dynamic>.from(j['voti'] as Map? ?? const {});
        _stat = Map<String, dynamic>.from(j['stat'] as Map? ?? const {});
      }
    });
  }

  /// L'enigma come lo vede l'admin: la scheda del server se esiste, altrimenti quello del telefono.
  Map<String, dynamic> _scheda(Enigma e) {
    final g = widget.gioco;
    final srv = _server[e.id];
    final info = [g.temaDi(e), Enigma.nomiDifficolta[g.difficoltaDi(e)] ?? g.difficoltaDi(e)].whereType<String>().join(' · ');
    if (srv != null) return {...srv, 'tema': info, 'stato': (srv['stato'] ?? 'nuovo').toString(), 'stat': _stat[e.parola]};
    return {
      'id': e.id,
      'parola': e.parola,
      'indizi': e.indizi,
      'tema': info,
      'stato': 'base',
      'difficolta': e.difficolta,
      'voti': _voti[e.id],
      'stat': _stat[e.parola]
    };
  }

  static int _giu(Map<String, dynamic> x) => x['voti'] is Map ? ((x['voti'] as Map)['giu'] as num? ?? 0).toInt() : 0;

  Map<String, dynamic> _corpo(Map<String, dynamic> e) =>
      {'id': e['id'], 'parola': e['parola'], 'indizi': e['indizi'], 'difficolta': e['difficolta'] ?? 'normal'};

  Future<void> _rifai(Map<String, dynamic> e, [String? segnalazione]) async {
    final motivo = segnalazione ?? await _chiediPerche(context,
        titolo: 'Rifare «${e['parola']}»?',
        spiega: 'Surrexi riscrive tutti gli indizi; intanto l\'enigma non esce nelle partite. Quando torna lo trovi in «Da approvare».',
        pulsante: 'Manda a Surrexi');
    if (motivo == null || !mounted) return;
    setState(() => _server[e['id'].toString()] = {...e, 'stato': 'revisione'});
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('rifai', {'id': e['id'], 'motivo': motivo, 'enigma': _corpo(e)});
    _avviso(err, 'Mandato a Surrexi da rifare.');
    if (err != null) _aggiorna();
  }

  Future<void> _elimina(Map<String, dynamic> e) async {
    final motivo = await _chiediPerche(context,
        titolo: 'Eliminare «${e['parola']}» per sempre?',
        spiega: 'Non uscirà più nelle partite. Surrexi riceve l\'enigma e impara che quella struttura non va.',
        pulsante: 'Elimina');
    if (motivo == null || !mounted) return;
    setState(() => _server[e['id'].toString()] = {...e, 'stato': 'no', 'eliminato': true});
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('elimina', {'id': e['id'], 'motivo': motivo, 'enigma': _corpo(e)});
    _avviso(err, 'Eliminato: non uscirà più. Surrexi ne terrà conto.');
    if (err != null) _aggiorna();
  }

  void _avviso(String? err, String ok) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? ok),
      backgroundColor: err == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
  }

  Future<void> _segnala(Map<String, dynamic> e, int indice) async {
    final indizi = [for (final x in e['indizi'] as List? ?? const []) x.toString()];
    final motivo = await _chiediMotivo(context, indizi[indice], indice);
    if (motivo == null || !mounted) return;
    setState(() {
      _server[e['id'].toString()] = {
        ...e,
        'stato': 'revisione',
        'segnalati': [
          ...[for (final x in e['segnalati'] as List? ?? const []) x].where((x) => x is Map && x['indice'] != indice),
          {'indice': indice, 'indizio': indizi[indice], 'motivo': motivo},
        ],
      };
    });
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione('catalogo-segnala', {
      'enigma': {'id': e['id'], 'parola': e['parola'], 'indizi': indizi, 'difficolta': e['difficolta'] ?? 'normal'},
      'indice': indice,
      'motivo': motivo,
    });
    _avviso(err, 'Mandato a Surrexi: finché non lo approvi non esce nelle partite.');
    if (err != null) _aggiorna();
  }

  Future<void> _decidi(Map<String, dynamic> e, String stato) async {
    final id = e['id'].toString();
    final esiste = _server.containsKey(id);
    setState(() => _server[id] = {...e, 'stato': stato});
    if (widget.prova != null) return;
    final (_, err) = esiste
        ? await widget.gioco.account.gestione('enigma', {'id': id, 'stato': stato})
        // mai toccato prima: per toglierlo lo si registra direttamente come «tolto»
        : await widget.gioco.account.gestione('catalogo-segnala', {
            'enigma': {'id': id, 'parola': e['parola'], 'indizi': e['indizi'], 'difficolta': e['difficolta'] ?? 'normal'},
            'tutto': true,
            'motivo': 'tolto dall\'admin',
          });
    _avviso(err, stato == 'no' ? 'Tolto: non uscirà più nelle partite.' : 'Fatto: nelle partite esce questa versione.');
    if (err != null) _aggiorna();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tutte = [for (final e in widget.gioco.catalogo.base) _scheda(e)];
    final conta = <String, int>{};
    for (final x in tutte) {
      conta[x['stato'] as String] = (conta[x['stato'] as String] ?? 0) + 1;
      if (_giu(x) > 0) conta['bocciati'] = (conta['bocciati'] ?? 0) + 1;
    }
    if (_filtro == 'bocciati') tutte.sort((a, b) => _giu(b).compareTo(_giu(a)));
    final q = _cerca.trim().toLowerCase();
    final lista = [
      for (final x in tutte)
        if ((_filtro == 'tutti' || x['stato'] == _filtro || (_filtro == 'bocciati' && _giu(x) > 0)) && (q.isEmpty || x['parola'].toString().contains(q))) x
    ];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: TextField(
          onChanged: (t) => setState(() => _cerca = t),
          style: const TextStyle(color: kTesto),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search, color: kSmorto),
            hintText: 'Cerca una parola (${tutte.length} enigmi del gioco)',
            hintStyle: const TextStyle(color: kSmorto),
            filled: true,
            fillColor: const Color(0xCC110E26),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      SizedBox(
        height: 54,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(14, 10, 14, 4), children: [
          for (final f in _filtri)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: _filtro == f.$1,
                onSelected: (_) => setState(() => _filtro = f.$1),
                label: Text(f.$1 == 'tutti' ? f.$2 : '${f.$2} · ${conta[f.$1] ?? 0}', style: const TextStyle(fontFamily: 'AffinitySans')),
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
                : lista.isEmpty
                    ? _Messaggio(icona: Icons.task_alt, testo: 'Nessun enigma qui.', onRiprova: _aggiorna)
                    : RefreshIndicator(
                        color: kOro,
                        onRefresh: _aggiorna,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                          itemCount: lista.length,
                          itemBuilder: (_, i) {
                            final e = lista[i];
                            return _CartaEnigma(
                              e: e,
                              catalogo: true,
                              onProva: () async {
                                final motivo = await Navigator.push<String>(context, MaterialPageRoute(
                                  builder: (_) => RevisioneCieca(enigma: e, gioco: widget.gioco)));
                                if (mounted && motivo != null && motivo.isNotEmpty) {
                                  await _rifai(e, motivo);
                                }
                              },
                              onTieni: () => _decidi(e, 'ok'),
                              onScarta: () => _rifai(e),
                              onElimina: () => _elimina(e),
                              onSegnala: (k) => _segnala(e, k),
                            );
                          },
                        ),
                      ),
      ),
    ]);
  }
}

const _motiviRapidi = [
  'Rivela la parola',
  'Troppo vago',
  'Troppo facile',
  'Falso o impreciso',
  'Fuori posto nella scala',
  'Italiano non corretto',
  ];

/// Rifai o Elimina: chiede (facoltativo) il perché. Null se si annulla, '' se si conferma senza motivo.
Future<String?> _chiediPerche(BuildContext context, {required String titolo, required String spiega, required String pulsante}) async {
  final ctl = TextEditingController();
  const motivi = [
    'La soluzione non è univoca: più parole soddisfano gli indizi.',
    'Gli indizi non hanno una progressione chiara dal difficile al facile.',
    'Uno o più indizi contengono fatti falsi o non verificabili.',
    'L’enigma è troppo simile a uno già pubblicato.',
    'Il testo contiene contenuti offensivi o inadatti al gioco.',
    'La parola o gli indizi non sono in italiano naturale.',
  ];
  final obbligatorio = pulsante.toLowerCase().contains('elimina');
  final r = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => StatefulBuilder(builder: (c, aggiorna) => Padding(
      padding: EdgeInsets.fromLTRB(10, 10, 10, 10 + MediaQuery.of(c).viewInsets.bottom),
      child: Pannello(
        raggio: 22,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(titolo, style: serif(21)),
          const SizedBox(height: 6),
          Text(spiega, style: const TextStyle(color: kSmorto, fontSize: 13.5, height: 1.35)),
          const SizedBox(height: 10),
          const Text('Motivi pronti', style: TextStyle(color: kOroChiaro, fontSize: 12, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          SizedBox(
            height: 116,
            child: SingleChildScrollView(
              child: Wrap(spacing: 5, runSpacing: 4, children: [
                for (final m in motivi)
                  ActionChip(
                    label: Text(m, style: const TextStyle(color: kTesto, fontSize: 11.5)),
                    backgroundColor: const Color(0xFF2C2456),
                    side: const BorderSide(color: Color(0xFF6853A2)),
                    onPressed: () => aggiorna(() => ctl.text = m),
                  ),
              ]),
            ),
          ),
          TextField(
            controller: ctl,
            maxLength: 160,
            maxLines: 2,
            minLines: 1,
            style: const TextStyle(color: kTesto),
            decoration: InputDecoration(
              hintText: obbligatorio ? 'Motivo richiesto per eliminare' : 'Aggiungi dettagli per Surrexi',
              hintStyle: const TextStyle(color: kSmorto),
              filled: true,
              fillColor: const Color(0xCC110E26),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (_) => aggiorna(() {}),
          ),
          PulsanteOro(pulsante, onTap: obbligatorio && ctl.text.trim().isEmpty ? null : () => Navigator.pop(c, ctl.text.trim())),
        ]),
      ),
    )),
  );
  ctl.dispose();
  return r;
}

/// Chiede perché un indizio è sbagliato (motivi rapidi + testo libero). Null se si annulla.
Future<String?> _chiediMotivo(BuildContext context, String indizio, int indice) async {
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
              Text('«$indizio»', style: const TextStyle(color: kTesto, fontSize: 15, fontStyle: FontStyle.italic, height: 1.35)),
              const SizedBox(height: 12),
              const Text('Perché? Surrexi lo riscrive e impara a non ripetere l\'errore.', style: TextStyle(color: kSmorto, fontSize: 13)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in _motiviRapidi)
                  ChoiceChip(
                    selected: scelto == m,
                    onSelected: (_) => aggiorna(() => scelto = scelto == m ? null : m),
                    label: Text(m, style: const TextStyle(fontFamily: 'AffinitySans')),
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
              PulsanteOro('Manda a Surrexi', onTap: () {
                final t = [if (scelto != null) scelto!, if (ctl.text.trim().isNotEmpty) ctl.text.trim()].join(': ');
                if (t.length >= 3) Navigator.pop(c, t);
              }),
            ]),
          ),
        ),
      ),
    );
    ctl.dispose();
    return motivo;
}

class _CartaEnigma extends StatelessWidget {
  final Map<String, dynamic> e;
  final VoidCallback onTieni, onScarta, onElimina;

  /// Approva tenendolo per le espansioni (mai gratis): solo per gli enigmi nuovi di Surrexi.
  final VoidCallback? onProva, onEspansione;

  /// Approva tenendolo per i tornei con monete (mai sui telefoni, usato in un solo torneo).
  final VoidCallback? onTornei;

  /// Enigma che Surrexi ha destinato a un'espansione: «Rendi gratis» lo porta nel gioco normale.
  final VoidCallback? onGratis;
  final String? nomeEspansione;
  final void Function(int indice) onSegnala;

  /// Per gli enigmi del catalogo dell'app: «Scarta» li toglie dal gioco, «Approva» accetta la correzione di Surrexi.
  final bool catalogo;
  const _CartaEnigma(
      {required this.e, required this.onTieni, required this.onScarta, required this.onElimina, required this.onSegnala, this.catalogo = false, this.onProva, this.onEspansione, this.onTornei, this.onGratis, this.nomeEspansione});

  @override
  Widget build(BuildContext context) {
    final indizi = [for (final x in e['indizi'] as List? ?? const []) x.toString()];
    final stato = (e['stato'] ?? 'nuovo').toString();
    final segnalati = {
      for (final x in e['segnalati'] as List? ?? const [])
        if (x is Map) (x['indice'] as num).toInt(): x['motivo'].toString()
    };
    // ultima revisione di Surrexi per ogni indizio (prima → dopo)
    final rivisti = <int, Map>{};
    for (final x in e['storia'] as List? ?? const []) {
      if (x is Map) rivisti[(x['indice'] as num).toInt()] = x;
    }
    final extra = [
      if (e['tema'] != null) e['tema'].toString(),
      if (e['creato'] != null) _quando(e['creato'].toString()),
      if ((e['rivisto'] as num? ?? 0) > 0) 'rivisto da Surrexi ${e['rivisto']}×',
      if ((e['rifatto'] as num? ?? 0) > 0) 'rifatto ${e['rifatto']}×',
      if (e['origine'] == 'giocatore') 'proposto da @${e['autore']}',
    ];
    final voti = e['voti'] is Map ? e['voti'] as Map : null;
    final tornato = e['tornato'] == true && stato == 'nuovo';
    final (etichetta, colore) = switch (stato) {
      'ok' => (catalogo ? 'CORRETTO' : 'APPROVATO', const Color(0xFF7BE0A0)),
      'no' => (catalogo ? 'TOLTO DAL GIOCO' : 'SCARTATO', const Color(0xFFFF9B9B)),
      'nuovo' when tornato => ('TORNATO DA SURREXI', const Color(0xFF8FD8FF)),
      'nuovo' when catalogo => ('DA APPROVARE', kOroChiaro),
      'revisione' => ('DA SURREXI', const Color(0xFFFFC46B)),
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
        if (onProva != null) TextButton.icon(onPressed: onProva, icon: const Icon(Icons.visibility_outlined), label: const Text('Prova alla cieca')),
        // idea 10: i numeri dell'enigma (partite, quanti lo trovano, indizi e tentativi medi)
        if (e['stat'] is Map && ((e['stat'] as Map)['g'] as num? ?? 0) > 0)
          Builder(builder: (_) {
            final st = e['stat'] as Map, g = (st['g'] as num).toInt(), v = (st['v'] as num? ?? 0).toInt();
            final tv = v / g;
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  '📊 $g partite · lo trova il ${(100 * tv).round()}% · ${((st['i'] as num? ?? 0) / g).toStringAsFixed(1).replaceAll('.', ',')} indizi · '
                  '${((st['t'] as num? ?? 0) / g).toStringAsFixed(1).replaceAll('.', ',')} tentativi'
                  '${tv > .9 && g >= 5 ? ' · troppo facile?' : tv < .25 && g >= 5 ? ' · troppo difficile?' : ''}',
                  style: const TextStyle(color: kCiano, fontSize: 12.5)),
            );
          }),
        if (voti != null && ((voti['su'] as num? ?? 0) + (voti['giu'] as num? ?? 0)) > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
                'Giocatori: 👍 ${voti['su'] ?? 0} · 👎 ${voti['giu'] ?? 0}'
                '${(voti['inviati'] as num? ?? 0) > 0 ? ' · mandato da solo a Surrexi ${voti['inviati']}×' : ''}',
                style: TextStyle(
                    color: (voti['giu'] as num? ?? 0) > (voti['su'] as num? ?? 0) ? const Color(0xFFFF9B9B) : const Color(0xFF7BE0A0),
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ),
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
                    Text('Surrexi ha corretto: ${rivisti[i]!['motivo']}', style: const TextStyle(color: kSmorto, fontSize: 12)),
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
          const Text('Surrexi sta riscrivendo gli indizi segnalati: appena ha finito l\'enigma torna in «Da approvare».',
              style: TextStyle(color: kSmorto, fontSize: 13, height: 1.35))
        else
          Row(children: [
            Expanded(
              child: _Bottone(
                  testo: 'Elimina', icona: Icons.delete_outline_rounded, colore: const Color(0xFFFF5C7A), attivo: true, onTap: onElimina),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Bottone(
                  testo: e['origine'] == 'giocatore' ? 'Surrexi' : 'Rifai', icona: Icons.autorenew_rounded, colore: const Color(0xFFFFC46B), attivo: true, onTap: onScarta),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Bottone(
                  testo: stato == 'no' ? 'Rimetti' : e['origine'] == 'giocatore' ? 'Pubblica' : 'Approva',
                  icona: Icons.check_rounded,
                  colore: const Color(0xFF66E9AE),
                  attivo: stato != 'ok' && stato != 'base',
                  onTap: onTieni),
            ),
          ]),
        if (e['perEspansione'] != null && stato == 'nuovo')
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('✦ Surrexi lo mette nell\'espansione «${nomeEspansione ?? e['perEspansione']}»: «Approva» lo manda lì',
                style: const TextStyle(color: Color(0xFFC391FF), fontSize: 12.5)),
          ),
        if (stato == 'nuovo' && onGratis != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _Bottone(testo: 'Rendi gratis', icona: Icons.lock_open_rounded, colore: kCiano, attivo: true, onTap: onGratis!),
          ),
        if (stato == 'nuovo' && onEspansione != null && !catalogo)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(
                child: _Bottone(testo: 'Espansioni', icona: Icons.auto_awesome, colore: const Color(0xFFC391FF), attivo: true, onTap: onEspansione!),
              ),
              if (onTornei != null) ...[
                const SizedBox(width: 8),
                Expanded(child: _Bottone(testo: 'Tornei', icona: Icons.emoji_events_outlined, colore: kCiano, attivo: true, onTap: onTornei!)),
              ],
            ]),
          ),
        if (stato != 'revisione')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
                '🚩 un indizio = Surrexi riscrive solo quello · Rifai = Surrexi rifà tutto l\'enigma e te lo riporta · '
                'Elimina = via per sempre, e Surrexi impara a non ripetere quella struttura',
                style: const TextStyle(color: kSmorto, fontSize: 11.5)),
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
                Icon(icona, color: colore, size: 20),
                const SizedBox(width: 4),
                Flexible(child: Text(testo, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: TextStyle(color: colore, fontSize: 15, fontWeight: FontWeight.w800))),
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
  final _punti = TextEditingController(text: '0');

  /// Idea 11: quando mandare il regalo o il messaggio (null = subito).
  DateTime? _programma;

  /// Ricerca di un giocatore per codice personale (AFF-…), nickname o email.
  String _cerca = '';
  List<Map<String, dynamic>> _programmati = [];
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
    _punti.dispose();
    _gettoni.dispose();
    _scudi.dispose();
    _messaggio.dispose();
    super.dispose();
  }

  /// Idea 90: rinomina un nickname offensivo o blocca un account.
  Future<void> _azioni(Map<String, dynamic> u) async {
    final nick = u['nick'].toString(), bloccato = u['bloccato'] == true, admin = u['admin'] == true;
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 20,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('@$nick', style: serif(20)),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: kOroChiaro),
              title: const Text('Cambia nickname', style: TextStyle(color: kTesto)),
              onTap: () => Navigator.pop(c, 'rinomina'),
            ),
            ListTile(
              leading: Icon(admin ? Icons.star : Icons.star_outline, color: kOroChiaro),
              title: Text(admin ? 'Togli admin' : 'Rendi admin', style: const TextStyle(color: kTesto)),
              subtitle: admin ? null : const Text('Vedrà il pannello admin nel suo Profilo', style: TextStyle(color: kSmorto, fontSize: 12)),
              onTap: () => Navigator.pop(c, 'ruolo'),
            ),
            ListTile(
              leading: Icon(bloccato ? Icons.lock_open : Icons.block, color: bloccato ? const Color(0xFF7BE0A0) : const Color(0xFFFF8A8A)),
              title: Text(bloccato ? 'Sblocca account' : 'Blocca account', style: const TextStyle(color: kTesto)),
              subtitle: bloccato ? null : const Text('Non potrà più entrare finché non lo sblocchi', style: TextStyle(color: kSmorto, fontSize: 12)),
              onTap: () => Navigator.pop(c, 'blocca'),
            ),
          ]),
        ),
      ),
    );
    if (scelta == null || !mounted) return;
    Map<String, dynamic> dati;
    if (scelta == 'ruolo') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1B1738),
          title: Text(admin ? 'Togliere admin a @$nick?' : 'Rendere admin @$nick?', style: const TextStyle(color: kTesto, fontSize: 17)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(admin ? 'Togli' : 'Rendi admin')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      dati = {'nick': nick, 'admin': !admin};
    } else if (scelta == 'rinomina') {
      final ctl = TextEditingController();
      final nuovo = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1B1738),
          title: Text('Nuovo nickname per @$nick', style: const TextStyle(color: kTesto, fontSize: 17)),
          content: TextField(controller: ctl, autofocus: true, style: const TextStyle(color: kTesto)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla')),
            TextButton(onPressed: () => Navigator.pop(c, ctl.text.trim().toLowerCase()), child: const Text('Cambia')),
          ],
        ),
      );
      ctl.dispose();
      if (nuovo == null || nuovo.isEmpty || !mounted) return;
      dati = {'nick': nick, 'nuovo': nuovo};
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1B1738),
          title: Text(bloccato ? 'Sbloccare @$nick?' : 'Bloccare @$nick?', style: const TextStyle(color: kTesto, fontSize: 17)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(bloccato ? 'Sblocca' : 'Blocca')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      dati = {'nick': nick, 'blocca': !bloccato};
    }
    if (widget.prova != null) return;
    final (_, err) = await widget.gioco.account.gestione(scelta, dati);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ??
          (scelta == 'rinomina'
              ? 'Nickname cambiato.'
              : scelta == 'ruolo'
                  ? (admin ? '@$nick non è più admin.' : '⭐ @$nick ora è admin.')
                  : (bloccato ? '@$nick sbloccato.' : '@$nick bloccato.'))),
      backgroundColor: err == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
    _aggiorna();
  }

  Future<void> _aggiorna() async {
    _caricaProgrammati();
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
    final punti = int.tryParse(_punti.text.trim()) ?? 0;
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
              if (punti > 0) '$punti punti',
              if (_messaggio.text.trim().isNotEmpty) '«${_messaggio.text.trim()}»',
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
        'punti': punti,
        'gettoni': gettoni,
        'scudi': scudi,
        'oggetto': _oggetto,
        'messaggio': _messaggio.text.trim(),
        if (_programma != null) 'programma': _programma!.toUtc().toIso8601String(),
      });
      err = e;
    }
    if (!mounted) return;
    setState(() => _invio = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ??
          (_programma != null
              ? '⏰ Programmato per il ${_programma!.day}/${_programma!.month} alle ${_programma!.hour}:${_programma!.minute.toString().padLeft(2, '0')}'
              : '🎁 Regalo mandato a $a: arriva quando apre il gioco.')),
      backgroundColor: err == null ? const Color(0xFF1E3A2C) : const Color(0xFF5A1F2A),
    ));
    if (err == null) {
      _messaggio.clear();
      _programma = null;
      _aggiorna();
    }
  }

  /// Idea 42: esporta tutti i giocatori in un CSV e lo apre nella condivisione di iOS.
  Future<void> _esporta() async {
    final (j, e) = await widget.gioco.account.gestione('export');
    if (!mounted) return;
    if (e != null || j == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e ?? 'Esportazione non riuscita')));
      return;
    }
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/affinity-giocatori-${Progressi.giorno(DateTime.now())}.csv');
    await f.writeAsString(j['csv'].toString());
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await Share.shareXFiles([XFile(f.path, mimeType: 'text/csv')],
        subject: 'Giocatori Allusive', sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size);
  }

  List<Map<String, dynamic>> get _trovati {
    if (_cerca == '!') return [for (final u in _utenti) if (u['sospetti'] is Map) u];
    if (_cerca.isEmpty) return _utenti;
    final q = _cerca.replaceAll('@', '');
    final esatti = [for (final u in _utenti) if ((u['codice'] ?? '').toString().toLowerCase() == q) u];
    if (esatti.isNotEmpty) return esatti;
    return [
      for (final u in _utenti)
        if ((u['codice'] ?? '').toString().toLowerCase().contains(q) ||
            (u['nick'] ?? '').toString().toLowerCase().contains(q) ||
            (u['email'] ?? '').toString().toLowerCase().contains(q))
          u
    ];
  }

  Future<void> _scegliQuando() async {
    final ora = DateTime.now();
    final giorno = await showDatePicker(context: context, firstDate: ora, lastDate: ora.add(const Duration(days: 60)), initialDate: ora);
    if (giorno == null || !mounted) return;
    final orario = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(ora.add(const Duration(hours: 1))));
    if (orario == null || !mounted) return;
    final t = DateTime(giorno.year, giorno.month, giorno.day, orario.hour, orario.minute);
    setState(() => _programma = t.isAfter(DateTime.now()) ? t : null);
  }

  Future<void> _caricaProgrammati() async {
    if (widget.prova != null) return;
    final (j, _) = await widget.gioco.account.gestione('programmati', {});
    if (j != null && mounted) setState(() => _programmati = [for (final x in j['programmati'] as List? ?? const []) Map<String, dynamic>.from(x as Map)]);
  }

  Future<void> _annullaProgrammato(String id) async {
    final (j, _) = await widget.gioco.account.gestione('programmati', {'annulla': id});
    if (j != null && mounted) setState(() => _programmati = [for (final x in j['programmati'] as List? ?? const []) Map<String, dynamic>.from(x as Map)]);
  }

  /// Idea 12: evento a tempo per tutti (monete o punti doppi).
  Future<void> _evento(String? tipo) async {
    if (widget.prova != null) return;
    final (j, e) = await widget.gioco.account.gestione('evento', {if (tipo != null) 'tipo': tipo, 'ore': 48});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(e ?? (tipo == null ? 'Evento fermato.' : '${(j!['evento'] as Map)['titolo']} per 48 ore: parte subito per tutti!')),
      backgroundColor: e == null ? const Color(0xFF1E3A2C) : const Color(0xFF5A1F2A),
    ));
    await widget.gioco.scaricaEvento();
  }

  Future<void> _messaggioATutti() async {
    final testo = _messaggio.text.trim();
    if (testo.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Scrivi prima il messaggio nel campo qui sopra.')));
      return;
    }
    setState(() {
      _chi = '*';
      _monete.text = '0';
      _punti.text = '0';
      _gettoni.text = '0';
      _scudi.text = '0';
      _oggetto = '';
    });
    await _invia();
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
                    controller: _punti, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: _stile('Punti')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: _gettoni, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: _stile('Gettoni')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                    controller: _scudi, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: _stile('Scudi')),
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
              maxLength: 300,
              maxLines: 3,
              minLines: 1,
              style: const TextStyle(color: kTesto),
              decoration: _stile('Messaggio (facoltativo, o da solo)'),
            ),
            _invio
                ? const Center(child: Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(color: kOro)))
                : PulsanteOro('Manda regalo', onTap: _invia),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _scegliQuando,
              icon: const Icon(Icons.schedule, color: kOroChiaro, size: 18),
              label: Text(
                  _programma == null
                      ? 'Subito (tocca per programmarlo)'
                      : 'Parte il ${_programma!.day}/${_programma!.month} alle ${_programma!.hour}:${_programma!.minute.toString().padLeft(2, '0')} · tocca per cambiare',
                  style: const TextStyle(color: kOroChiaro)),
            ),
            if (_programma != null)
              TextButton(onPressed: () => setState(() => _programma = null), child: const Text('Manda subito invece', style: TextStyle(color: kSmorto))),
            const SizedBox(height: 4),
            // idea 9: messaggio a tutti, senza regali (arriva come «Un messaggio per te» all'apertura del gioco)
            OutlinedButton.icon(
              onPressed: _invio ? null : _messaggioATutti,
              icon: const Icon(Icons.campaign_outlined, color: kOroChiaro),
              label: const Text('Solo messaggio a tutti', style: TextStyle(color: kOroChiaro, fontSize: 15)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF8A7049)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ]),
        ),
        if (_programmati.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('⏰ Programmati', style: serif(18)),
          for (final x in _programmati)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${x['a']} · ${DateTime.parse(x['t'].toString()).toLocal().toString().substring(0, 16)}',
                  style: const TextStyle(color: kTesto)),
              subtitle: Text(
                  [
                    if ((x['monete'] as num? ?? 0) > 0) '${x['monete']} monete',
                    if ((x['punti'] as num? ?? 0) > 0) '${x['punti']} punti',
                    if ((x['messaggio'] ?? '').toString().isNotEmpty) '«${x['messaggio']}»',
                  ].join(' · '),
                  style: const TextStyle(color: kSmorto)),
              trailing: IconButton(
                  onPressed: () => _annullaProgrammato(x['id'].toString()), icon: const Icon(Icons.close, color: Color(0xFFFF7A7A))),
            ),
        ],
        const SizedBox(height: 12),
        Pannello(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('⚡ Evento a tempo', style: serif(19)),
            const SizedBox(height: 4),
            Text(
                widget.gioco.evento == null
                    ? 'Nessun evento in corso. Per 48 ore tutte le partite di tutti valgono il doppio.'
                    : 'In corso: ${widget.gioco.evento!['titolo']} fino al ${DateTime.parse(widget.gioco.evento!['fino'].toString()).toLocal().toString().substring(0, 16)}',
                style: const TextStyle(color: kSmorto, height: 1.35)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: PulsanteOro('🪙 Monete ×2', altezza: 44, dimensione: 14, onTap: () async {
                await _evento('monete');
                if (mounted) setState(() {});
              })),
              const SizedBox(width: 8),
              Expanded(child: PulsanteOro('✨ Punti ×2', altezza: 44, dimensione: 14, onTap: () async {
                await _evento('punti');
                if (mounted) setState(() {});
              })),
            ]),
            if (widget.gioco.evento != null)
              TextButton(
                  onPressed: () async {
                    await _evento(null);
                    if (mounted) setState(() {});
                  },
                  child: const Text('Ferma l\'evento', style: TextStyle(color: Color(0xFFFF7A7A)))),
          ]),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text('Giocatori registrati · ${_utenti.length}', style: serif(19))),
          TextButton.icon(
            onPressed: _esporta,
            icon: const Icon(Icons.file_download_outlined, color: kOroChiaro, size: 18),
            label: const Text('CSV', style: TextStyle(color: kOroChiaro)),
          ),
        ]),
        _Backup(gioco: widget.gioco),
        const SizedBox(height: 10),
        if (_utenti.any((u) => u['sospetti'] is Map))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('⚠️ ${_utenti.where((u) => u['sospetti'] is Map).length} giocatori con segnali di trucchi: cerca «!» per vederli',
                style: const TextStyle(color: kArancio, fontSize: 13)),
          ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (t) => setState(() => _cerca = t.trim().toLowerCase()),
          style: const TextStyle(color: kTesto),
          decoration: _stile('🔎 Cerca per codice AFF-…, @nick o email'),
        ),
        const SizedBox(height: 8),
        if (_cerca.isNotEmpty && _trovati.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Text('Nessun giocatore con questo codice.', style: TextStyle(color: kSmorto))),
        for (final u in _trovati)
          _RigaGiocatore(u: u, onTap: () => setState(() => _chi = u['nick'].toString()), onAzioni: () => _azioni(u)),
      ]),
    );
  }
}

class _RigaGiocatore extends StatelessWidget {
  final Map<String, dynamic> u;
  final VoidCallback onTap, onAzioni;
  const _RigaGiocatore({required this.u, required this.onTap, required this.onAzioni});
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
                if (u['bloccato'] == true)
                  const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.block, color: Color(0xFFFF8A8A), size: 15)),
              ]),
              if ((u['codice'] ?? '').toString().isNotEmpty)
                Text(u['codice'].toString(), style: const TextStyle(color: kOroChiaro, fontSize: 12, letterSpacing: 1.2)),
              Text(
                  app == null
                      ? 'Non ha ancora giocato dall\'app'
                      : 'Livello ${app['livello']} · ${app['parole']} parole · ${app['punti']} punti',
                  style: const TextStyle(color: kSmorto, fontSize: 12.5)),
              if (regali > 0) Text('🎁 $regali regali in arrivo', style: const TextStyle(color: kCiano, fontSize: 12.5)),
              if (u['sospetti'] is Map)
                Text('⚠️ ${(u['sospetti'] as Map)['n']} segnali: ${((u['sospetti'] as Map)['motivi'] as List? ?? const []).toSet().join(', ')}',
                    style: const TextStyle(color: kArancio, fontSize: 12)),
            ]),
          ),
          if (app != null) Monete((app['monete'] as num? ?? 0).toInt(), dimensione: 14),
          IconButton(
            onPressed: onAzioni,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.more_vert, color: kSmorto),
          ),
        ]),
      ),
    );
  }
}

class _Sfondo extends StatelessWidget {
  final bool destra;
  const _Sfondo({required this.destra});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: destra ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: destra ? const Color(0x665A1F2A) : const Color(0x661E3A2C),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(destra ? Icons.delete_outline : Icons.check_circle_outline,
              color: destra ? const Color(0xFFFF8A8A) : const Color(0xFF7BE0A0), size: 30),
          const SizedBox(width: 8),
          Text(destra ? 'Scarta' : 'Approva',
              style: TextStyle(color: destra ? const Color(0xFFFF8A8A) : const Color(0xFF7BE0A0), fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
      );
}

// ---------------------------------------------------------------- segnalati (idea 85)

/// Gli indizi che i giocatori hanno bocciato con il pollice giù.
/// Per gli enigmi di Surrexi: «Manda a Surrexi» li rimanda in revisione, così impara.
class _Segnalati extends StatefulWidget {
  final Gioco gioco;
  final List<Map<String, dynamic>>? prova;
  const _Segnalati({required this.gioco, this.prova});
  @override
  State<_Segnalati> createState() => _SegnalatiState();
}

class _SegnalatiState extends State<_Segnalati> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> _lista = [];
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
      setState(() {
        _lista = [...widget.prova!];
        _carica = false;
      });
      return;
    }
    final (j, e) = await widget.gioco.account.gestione('segnalazioni');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      if (j != null) _lista = [for (final x in j['segnalazioni'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    });
  }

  Future<void> _chiudi(Map<String, dynamic> s, {bool adAehtra = false}) async {
    setState(() => _lista.remove(s));
    if (widget.prova != null) return;
    String? err;
    if (adAehtra) {
      final n = (s['n'] as num? ?? 1).toInt();
      err = (await widget.gioco.account.gestione('segnala', {
        'id': s['enigma'],
        'indice': (s['indizio'] as num? ?? 0).toInt(),
        'motivo': 'Bocciato da $n ${n == 1 ? 'giocatore' : 'giocatori'} con il pollice giù',
      })).$2;
    }
    err ??= (await widget.gioco.account.gestione('segnalazione-chiudi', {'chiave': s['chiave']})).$2;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(err ?? (adAehtra ? 'Mandato a Surrexi: lo riscrive e impara dall\'errore.' : 'Segnalazione chiusa.')),
      backgroundColor: err == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
    if (err != null) _aggiorna();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_carica) return const Center(child: CircularProgressIndicator(color: kOro));
    if (_errore != null) return _Messaggio(icona: Icons.wifi_off, testo: _errore!, onRiprova: _aggiorna);
    if (_lista.isEmpty) {
      return _Messaggio(icona: Icons.thumb_up_alt_outlined, testo: 'Nessun indizio bocciato dai giocatori.', onRiprova: _aggiorna);
    }
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
        for (final s in _lista)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1738),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF3F3578)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.thumb_down_alt_outlined, color: Color(0xFFFF8A8A), size: 18),
                const SizedBox(width: 6),
                Text('${s['n']} ${(s['n'] as num? ?? 1) == 1 ? 'voto' : 'voti'}',
                    style: const TextStyle(color: Color(0xFFFF8A8A), fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${s['enigma']} · indizio ${(s['indizio'] as num? ?? 0).toInt() + 1}',
                      overflow: TextOverflow.ellipsis, style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                ),
              ]),
              const SizedBox(height: 6),
              Text('«${s['testo']}»', style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.3)),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: () => _chiudi(s), child: const Text('Va bene così', style: TextStyle(color: kSmorto))),
                if ('${s['enigma']}'.startsWith('aehtra'))
                  TextButton.icon(
                    onPressed: () => _chiudi(s, adAehtra: true),
                    icon: const Icon(Icons.auto_fix_high, color: kCiano, size: 18),
                    label: const Text('Manda a Surrexi', style: TextStyle(color: kCiano, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ]),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- numeri (idea 88)

class _Numeri extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic>? prova;
  const _Numeri({required this.gioco, this.prova});
  @override
  State<_Numeri> createState() => _NumeriState();
}

class _NumeriState extends State<_Numeri> with AutomaticKeepAliveClientMixin {
  Map<String, dynamic>? _d;
  String? _errore;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _aggiorna();
  }

  Future<void> _aggiorna() async {
    if (widget.prova != null) {
      setState(() => _d = widget.prova);
      return;
    }
    setState(() => _errore = null);
    final (j, e) = await widget.gioco.account.gestione('cruscotto');
    if (!mounted) return;
    setState(() {
      _errore = e;
      if (j != null) _d = j;
    });
  }

  Widget _cifra(String etichetta, Object valore, IconData icona, {num? ieri}) => Expanded(
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1738),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF3F3578)),
          ),
          child: Column(children: [
            Icon(icona, color: kOro, size: 20),
            const SizedBox(height: 4),
            Text('$valore', style: serif(22, spacing: 0)),
            if (ieri != null && valore is num)
              Text(
                  valore > ieri
                      ? '▲ ${valore - ieri} su ieri'
                      : valore < ieri
                          ? '▼ ${ieri - valore} su ieri'
                          : '= come ieri',
                  style: TextStyle(
                      color: valore > ieri ? const Color(0xFF7BE0A0) : valore < ieri ? const Color(0xFFFF8A8A) : kSmorto, fontSize: 11, fontWeight: FontWeight.w700)),
            Text(etichetta, textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, fontSize: 11.5)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_errore != null) return _Messaggio(icona: Icons.wifi_off, testo: _errore!, onRiprova: _aggiorna);
    final d = _d;
    if (d == null) return const Center(child: CircularProgressIndicator(color: kOro));
    final giorni = [for (final x in d['giorni'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final difficili = [for (final x in d['difficili'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final massimo = giorni.fold<int>(1, (m, x) => (x['partite'] as num? ?? 0).toInt() > m ? (x['partite'] as num).toInt() : m);
    const nomi = ['lun', 'mar', 'mer', 'gio', 'ven', 'sab', 'dom'];
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.fromLTRB(10, 12, 10, 24), children: [
        Row(children: [
          _cifra('registrati', d['registrati'] ?? 0, Icons.people_alt_outlined),
          _cifra('nuovi in 7 giorni', d['nuovi7'] ?? 0, Icons.person_add_alt),
          _cifra('attivi in 7 giorni', d['attivi7'] ?? 0, Icons.bolt),
        ]),
        Row(children: [
          _cifra('partite oggi', giorni.isEmpty ? 0 : giorni.last['partite'] ?? 0, Icons.sports_esports_outlined,
              ieri: giorni.length < 2 ? null : giorni[giorni.length - 2]['partite'] as num?),
          _cifra('giocatori oggi', giorni.isEmpty ? 0 : giorni.last['giocatori'] ?? 0, Icons.face_outlined,
              ieri: giorni.length < 2 ? null : giorni[giorni.length - 2]['giocatori'] as num?),
          _cifra('monete in giro', d['monete'] ?? 0, Icons.toll_outlined),
        ]),
        Row(children: [
          _cifra('Daily giocati oggi', d['dailyOggi'] ?? 0, Icons.today_outlined),
          _cifra('Daily sospetti oggi', d['sospettiOggi'] ?? 0, Icons.gpp_maybe_outlined),
          _cifra('parole con difficoltà vera', d['parole'] ?? 0, Icons.query_stats),
        ]),
        const SizedBox(height: 12),
        Pannello(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Partite negli ultimi 7 giorni', style: serif(16)),
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final x in giorni)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text('${x['partite']}', style: const TextStyle(color: kOroChiaro, fontSize: 11)),
                      const SizedBox(height: 3),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        height: 4 + 86 * (x['partite'] as num? ?? 0) / massimo,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFF6B4FD8), kCiano]),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(nomi[(DateTime.tryParse('${x['giorno']}')?.weekday ?? 1) - 1],
                          style: const TextStyle(color: kSmorto, fontSize: 11)),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Pannello(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Le parole più difficili', style: serif(16)),
            const SizedBox(height: 2),
            const Text('Meno vinte, più indizi usati (almeno 3 partite)', style: TextStyle(color: kSmorto, fontSize: 12)),
            const SizedBox(height: 8),
            if (difficili.isEmpty) const Text('Servono ancora un po\' di partite.', style: TextStyle(color: kSmorto, fontSize: 13)),
            for (final x in difficili)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text('${x['parola']}', style: const TextStyle(color: kTesto, fontSize: 15, fontWeight: FontWeight.w600))),
                  Text('${x['vinte']}/${x['giocate']} vinte · ${x['indizi']} indizi',
                      style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- pagella di Surrexi (idea 84)

/// Settimana per settimana: quanti enigmi di Surrexi passano, quanti errori fa e su cosa,
/// e quanto indovina la difficoltà. Serve a vedere se sta imparando.
class _Pagella extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic>? prova;
  const _Pagella({required this.gioco, this.prova});
  @override
  State<_Pagella> createState() => _PagellaState();
}

class _PagellaState extends State<_Pagella> with AutomaticKeepAliveClientMixin {
  Map<String, dynamic>? _d;
  String? _errore;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _aggiorna();
  }

  Future<void> _aggiorna() async {
    if (widget.prova != null) {
      setState(() => _d = widget.prova);
      return;
    }
    setState(() => _errore = null);
    final (j, e) = await widget.gioco.account.gestione('pagella');
    if (!mounted) return;
    setState(() {
      _errore = e;
      if (j != null) _d = j;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_errore != null) return _Messaggio(icona: Icons.wifi_off, testo: _errore!, onRiprova: _aggiorna);
    final d = _d;
    if (d == null) return const Center(child: CircularProgressIndicator(color: kOro));
    final sett = [for (final x in d['settimane'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final motivi = [for (final x in d['motivi'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final stime = Map<String, dynamic>.from(d['stime'] as Map? ?? const {});
    int n(Map<String, dynamic> x, String k) => (x[k] as num? ?? 0).toInt();
    double perc(Map<String, dynamic> x) {
      final decisi = n(x, 'approvati') + n(x, 'scartati');
      return decisi == 0 ? 0 : n(x, 'approvati') / decisi;
    }

    final ultima = sett.isEmpty ? null : sett.last, prima = sett.length < 2 ? null : sett[sett.length - 2];
    final tendenza = ultima == null || prima == null ? null : perc(ultima) - perc(prima);
    final maxErr = motivi.fold<int>(1, (m, x) => n(x, 'n') > m ? n(x, 'n') : m);
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        Pannello(
          child: Row(children: [
            Image.asset(kImgPersonaggio('aehtra', 'base'), height: 74),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ultima == null ? 'Nessun enigma ancora' : '${(100 * perc(ultima)).round()}% approvati', style: serif(22, spacing: 0)),
                Text(
                    tendenza == null
                        ? 'questa settimana'
                        : tendenza >= 0
                            ? 'questa settimana · +${(100 * tendenza).round()} punti sulla precedente'
                            : 'questa settimana · ${(100 * tendenza).round()} punti sulla precedente',
                    style: TextStyle(color: tendenza == null || tendenza >= 0 ? const Color(0xFF7BE0A0) : const Color(0xFFFF8A8A), fontSize: 12.5)),
                const SizedBox(height: 4),
                Text(
                    n(stime, 'totale') == 0
                        ? 'Stime di difficoltà: servono enigmi giocati almeno 3 volte'
                        : 'Difficoltà indovinata: ${n(stime, 'giuste')} su ${n(stime, 'totale')} (${(100 * n(stime, 'giuste') / n(stime, 'totale')).round()}%)',
                    style: const TextStyle(color: kSmorto, fontSize: 12.5)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Pannello(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Settimana per settimana', style: serif(16)),
            const SizedBox(height: 4),
            const Text('Barra: % approvati sugli enigmi decisi · sotto: creati e errori segnalati', style: TextStyle(color: kSmorto, fontSize: 12)),
            const SizedBox(height: 12),
            SizedBox(
              height: 150,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final x in sett)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text('${(100 * perc(x)).round()}%', style: const TextStyle(color: kOroChiaro, fontSize: 11)),
                      const SizedBox(height: 3),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        height: 4 + 86 * perc(x),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFF1E8F6A), Color(0xFF7BE0A0)]),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('s${'${x['settimana']}'.split('-').last}', style: const TextStyle(color: kSmorto, fontSize: 11)),
                      Text('${n(x, 'creati')} · ${n(x, 'errori')}', style: const TextStyle(color: kSmorto, fontSize: 10.5)),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Pannello(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Errori più frequenti', style: serif(16)),
            const SizedBox(height: 8),
            if (motivi.isEmpty) const Text('Nessun indizio segnalato finora.', style: TextStyle(color: kSmorto, fontSize: 13)),
            for (final x in motivi)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(
                      width: 150,
                      child: Text('${x['motivo']}'.isEmpty ? '—' : '${x['motivo']}'[0].toUpperCase() + '${x['motivo']}'.substring(1),
                          overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTesto, fontSize: 13.5))),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(value: n(x, 'n') / maxErr, minHeight: 8, color: const Color(0xFFFF8A8A), backgroundColor: const Color(0x22FFFFFF)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${x['n']}', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}


/// Idea 39: backup notturni (ogni notte alle 3, si tengono gli ultimi 7) e ripristino.
class _Backup extends StatefulWidget {
  final Gioco gioco;
  const _Backup({required this.gioco});
  @override
  State<_Backup> createState() => _BackupState();
}

class _BackupState extends State<_Backup> {
  List<Map<String, dynamic>>? _l;
  bool _aperto = false, _lavoro = false;
  String? _erroreElenco;

  Future<void> _carica() async {
    final (j, errore) = await widget.gioco.account.gestione('backup-elenco');
    if (mounted) setState(() {
      _erroreElenco = errore;
      _l = j == null ? null : [for (final x in j['backup'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    });
  }

  void _avviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _ora() async {
    setState(() => _lavoro = true);
    final (j, e) = await widget.gioco.account.gestione('backup-ora', {});
    if (!mounted) return;
    setState(() => _lavoro = false);
    _avviso(e ?? 'Backup fatto: ${(j?['backup']?['chiavi'] as Map?)?.values.fold<num>(0, (a, b) => a + (b as num))} chiavi salvate');
    await _carica();
  }

  Future<void> _ripristina(Map<String, dynamic> b) async {
    final nick = TextEditingController();
    final scelta = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        title: Text('Ripristina dal ${b['data']}', style: serif(19)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Un solo giocatore (scrivi il nickname) oppure tutto il gioco. I dati di quel giocatore tornano come erano in quel momento.',
              style: TextStyle(color: kSmorto)),
          const SizedBox(height: 8),
          TextField(controller: nick, style: const TextStyle(color: kTesto), decoration: const InputDecoration(hintText: '@nickname')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
          TextButton(onPressed: () => Navigator.pop(c, 'tutto'), child: const Text('Tutto', style: TextStyle(color: Color(0xFFFF8A8A)))),
          TextButton(onPressed: () => Navigator.pop(c, 'uno'), child: const Text('Solo lui', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (scelta == null || !mounted) return;
    if (scelta == 'tutto') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1C1838),
          title: Text('Sicuro?', style: serif(20)),
          content: const Text('Tutti i giocatori e gli enigmi tornano come erano in quel backup. Le chiavi create dopo restano. Non si può annullare.',
              style: TextStyle(color: kSmorto)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No', style: TextStyle(color: kSmorto))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sì, ripristina tutto', style: TextStyle(color: Color(0xFFFF8A8A)))),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _lavoro = true);
    final (j, e) = await widget.gioco.account
        .gestione('ripristina', {'data': b['data'], if (scelta == 'uno') 'nick': nick.text.trim().replaceAll('@', '').toLowerCase()});
    if (!mounted) return;
    setState(() => _lavoro = false);
    _avviso(e ?? 'Ripristinate ${j?['ripristinate']} chiavi');
  }

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF1B1738),
        borderRadius: BorderRadius.circular(14),
        child: Column(children: [
          ListTile(
            leading: const Icon(Icons.backup_outlined, color: kOro),
            title: const Text('Backup notturni', style: TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
            subtitle: const Text('Ogni notte alle 3, gli ultimi 7', style: TextStyle(color: kSmorto, fontSize: 12.5)),
            trailing: Icon(_aperto ? Icons.expand_less : Icons.expand_more, color: kSmorto),
            onTap: () {
              setState(() => _aperto = !_aperto);
              if (_aperto && _l == null) _carica();
            },
          ),
          if (_aperto) ...[
            if (_erroreElenco != null) ErroreCaricamento(_erroreElenco!, riprova: _carica),
            if (_lavoro || (_l == null && _erroreElenco == null)) const LinearProgressIndicator(color: kOro),
            for (final b in _l ?? const <Map<String, dynamic>>[])
              ListTile(
                dense: true,
                title: Text('${b['data']}', style: const TextStyle(color: kTesto)),
                subtitle: Text('${(b['chiavi'] as Map?)?['utenti'] ?? 0} chiavi giocatori · ${(b['chiavi'] as Map?)?['raccolta'] ?? 0} enigmi e voti',
                    style: const TextStyle(color: kSmorto, fontSize: 12)),
                trailing: TextButton(onPressed: _lavoro ? null : () => _ripristina(b), child: const Text('Ripristina', style: TextStyle(color: kOroChiaro))),
              ),
            if (_l != null && _l!.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Ancora nessun backup.', style: TextStyle(color: kSmorto))),
            TextButton.icon(
              onPressed: _lavoro ? null : _ora,
              icon: const Icon(Icons.save_outlined, color: kOro),
              label: const Text('Fai un backup adesso', style: TextStyle(color: kOro)),
            ),
          ],
        ]),
      );
}


/// Diagnostica: segnalazioni dei giocatori, errori dell'app, modalità più usate, versione da annunciare.
class _Diagnostica extends StatefulWidget {
  final Gioco gioco;
  const _Diagnostica({required this.gioco});
  @override
  State<_Diagnostica> createState() => _DiagnosticaState();
}

class _DiagnosticaState extends State<_Diagnostica> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> _problemi = [], _errori = [];
  List<List<dynamic>> _uso = [];
  bool _carico = true;
  String? _erroreProblemi, _erroreRegistro, _erroreUso;
  final _nome = TextEditingController(), _build = TextEditingController(), _note = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _aggiorna();
  }

  @override
  void dispose() {
    _nome.dispose();
    _build.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _aggiorna() async {
    final a = widget.gioco.account;
    final ((p, ep), (e, ee), (u, eu)) = await (a.gestione('problemi'), a.gestione('errori'), a.gestione('uso')).wait;
    if (!mounted) return;
    setState(() {
      _carico = false;
      _erroreProblemi = ep;
      _erroreRegistro = ee;
      _erroreUso = eu;
      _problemi = [for (final x in p?['problemi'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
      _errori = [for (final x in e?['errori'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
      _uso = [for (final x in u?['uso'] as List? ?? const []) List<dynamic>.from(x as List)];
    });
  }

  Future<void> _segna(Map<String, dynamic> x) async {
    await widget.gioco.account.gestione('problemi', {'id': x['id'], 'stato': x['stato'] == 'risolto' ? 'nuovo' : 'risolto'});
    await _aggiorna();
  }

  Future<void> _pubblicaVersione() async {
    final build = int.tryParse(_build.text.trim());
    if (_nome.text.trim().isEmpty || build == null) return;
    final (_, e) = await widget.gioco.account.gestione('versione', {'nome': _nome.text.trim(), 'build': build, 'note': _note.text.trim()});
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(e ?? 'Fatto: chi ha una versione più vecchia vede l\'avviso in Home.')));
  }

  Widget _titolo(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 6), child: Text(t, style: serif(19)));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_carico) return const Center(child: CircularProgressIndicator(color: kOro));
    final nuovi = _problemi.where((x) => x['stato'] != 'risolto').length;
    final massimo = _uso.isEmpty ? 1 : (_uso.first[1] as num).toInt();
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), children: [
        _titolo(_erroreProblemi == null ? 'Segnalazioni dei giocatori · $nuovi da guardare' : 'Segnalazioni dei giocatori'),
        if (_erroreProblemi != null) ErroreCaricamento(_erroreProblemi!, riprova: _aggiorna)
        else if (_problemi.isEmpty) const Text('Nessuna segnalazione.', style: TextStyle(color: kSmorto)),
        for (final x in _problemi)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1738),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: x['stato'] == 'risolto' ? const Color(0xFF3F3578) : kArancio),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text('@${x['nick']} · ${x['dove']} · ${x['versione']}',
                        style: const TextStyle(color: kOroChiaro, fontSize: 12.5, fontWeight: FontWeight.w700))),
                TextButton(
                    onPressed: () => _segna(x),
                    child: Text(x['stato'] == 'risolto' ? 'Riapri' : 'Risolto', style: const TextStyle(color: kCiano))),
              ]),
              Text(x['testo'].toString(), style: const TextStyle(color: kTesto, height: 1.35)),
              Text('${x['dispositivo']} · ${_quando(x['quando']?.toString() ?? '')}',
                  style: const TextStyle(color: kSmorto, fontSize: 11.5)),
            ]),
          ),
        _titolo(_erroreRegistro == null ? "Errori dell’app · ${_errori.length}" : "Errori dell’app"),
        if (_erroreRegistro != null) ErroreCaricamento(_erroreRegistro!, riprova: _aggiorna)
        else if (_errori.isEmpty) const Text('Nessun errore registrato.', style: TextStyle(color: kSmorto)),
        for (final x in _errori)
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text(x['messaggio'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTesto, fontSize: 14)),
            subtitle: Text('${x['n']} volte · ultima ${_quando(x['ultimo']?.toString() ?? '')} · ${(x['versioni'] as List? ?? const []).join(', ')}',
                style: const TextStyle(color: kSmorto, fontSize: 12)),
            children: [
              SelectableText(x['stack'].toString(), style: const TextStyle(color: kSmorto, fontSize: 11, fontFamily: 'monospace')),
            ],
          ),
        _titolo('Più usate negli ultimi 7 giorni'),
        if (_erroreUso != null) ErroreCaricamento(_erroreUso!, riprova: _aggiorna)
        else if (_uso.isEmpty) const Text('Ancora nessun dato.', style: TextStyle(color: kSmorto)),
        for (final x in _uso.take(20))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 120, child: Text(x[0].toString(), overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTesto))),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: (x[1] as num) / massimo, minHeight: 8, color: kOro, backgroundColor: const Color(0x22FFFFFF)),
                ),
              ),
              SizedBox(width: 44, child: Text('${x[1]}', textAlign: TextAlign.right, style: const TextStyle(color: kOroChiaro))),
            ]),
          ),
        _titolo('Annuncia una versione nuova'),
        const Text('Chi ha una build più vecchia vede in Home l\'avviso con le note.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: _nome, style: const TextStyle(color: kTesto), decoration: const InputDecoration(hintText: 'Versione, es. 1.10.0'))),
          const SizedBox(width: 8),
          SizedBox(
              width: 90,
              child: TextField(
                  controller: _build,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: kTesto),
                  decoration: const InputDecoration(hintText: 'Build'))),
        ]),
        TextField(controller: _note, style: const TextStyle(color: kTesto), decoration: const InputDecoration(hintText: 'Novità in una riga')),
        const SizedBox(height: 10),
        PulsanteOro('Pubblica l\'avviso', altezza: 44, dimensione: 15, onTap: _pubblicaVersione),
      ]),
    );
  }
}


/// Data e ora di produzione di un enigma, nell'ora del telefono (es. «30/11/2026 · 22:14»).
String _quando(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return iso.trim().isEmpty ? 'Data non disponibile' : iso.split('T').first;
  String due(int n) => n.toString().padLeft(2, '0');
  return '${due(d.day)}/${due(d.month)}/${d.year} · ${due(d.hour)}:${due(d.minute)}';
}

// ---------------------------------------------------------------- sottocategorie proposte da Surrexi (1/12/2026)
class _ProposteCategorie extends StatefulWidget {
  final Gioco gioco;
  const _ProposteCategorie({required this.gioco});
  @override
  State<_ProposteCategorie> createState() => _ProposteCategorieState();
}

class _ProposteCategorieState extends State<_ProposteCategorie> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> _lista = [];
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
    final (j, e) = await widget.gioco.account.gestione('categorie-proposte');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      if (j != null) _lista = [for (final x in j['proposte'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    });
  }

  Future<void> _esito(Map<String, dynamic> p, bool ok) async {
    setState(() => _lista.remove(p));
    final (_, e) = await widget.gioco.account.gestione('categorie-esito', {'categoria': p['categoria'], 'sottocategoria': p['sottocategoria'], 'ok': ok});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(e ?? (ok ? 'Sottocategoria «${p['sottocategoria']}» aggiunta: Surrexi ora può usarla.' : 'Proposta rifiutata.')),
      backgroundColor: e == null ? const Color(0xFF241C3A) : const Color(0xFF5A1F2A),
    ));
    if (e != null) {
      _aggiorna();
    } else if (ok) {
      widget.gioco.aggiornaCategorie();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_carica) return const Center(child: CircularProgressIndicator(color: kOro));
    return RefreshIndicator(
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Sottocategorie nuove proposte da Surrexi quando un enigma non sta in nessuna di quelle che ci sono. '
            'Se le approvi, compaiono nel gioco e lei può usarle.',
            style: TextStyle(color: kSmorto, fontSize: 13)),
        const SizedBox(height: 12),
        if (_errore != null) Text(_errore!, style: const TextStyle(color: Color(0xFFFF8A8A))),
        if (_lista.isEmpty && _errore == null)
          const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: Text('Nessuna proposta da vedere.', style: TextStyle(color: kSmorto)))),
        for (final p in _lista)
          Pannello(
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['categoria']} › ${p['sottocategoria']}', style: serif(17)),
              if ((p['parole'] as List? ?? const []).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Per: ${(p['parole'] as List).join(', ')}', style: const TextStyle(color: kCiano, fontSize: 13)),
                ),
              if ((p['perche'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('«${p['perche']}»', style: const TextStyle(color: kTesto, fontSize: 13.5, fontStyle: FontStyle.italic)),
                ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => _esito(p, false), child: const Text('Rifiuta', style: TextStyle(color: kSmorto)))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(style: FilledButton.styleFrom(backgroundColor: kOro), onPressed: () => _esito(p, true), child: const Text('Approva', style: TextStyle(color: Color(0xFF1B1433))))),
              ]),
            ]),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- parole sconosciute (refusi, dicembre 2026)

/// Parole che tanti giocatori hanno scritto e che il gioco non conosce: farle valere come una parola conosciuta, o ignorarle.
class _ParoleSconosciute extends StatefulWidget {
  final Gioco gioco;
  const _ParoleSconosciute({required this.gioco});
  @override
  State<_ParoleSconosciute> createState() => _ParoleSconosciuteState();
}

class _ParoleSconosciuteState extends State<_ParoleSconosciute> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>> _lista = [];
  int _sotto = 0;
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
    final (j, e) = await widget.gioco.account.gestione('parole-sconosciute');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      _lista = [for (final x in j?['parole'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
      _sotto = (j?['sotto'] as num? ?? 0).toInt();
    });
  }

  Future<void> _equivale(Map<String, dynamic> p) async {
    final c = TextEditingController(text: widget.gioco.sasd.correzioneSicura(p['parola'].toString()) ?? '');
    final a = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: const Color(0xFF201941),
        title: Text('«${p['parola']}» vale come…', style: serif(20)),
        content: TextField(controller: c, autofocus: true, style: const TextStyle(color: kTesto),
            decoration: const InputDecoration(hintText: 'una parola che il gioco conosce (es. cocomero)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Approva', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (a == null || a.isEmpty || !mounted) return;
    if (!widget.gioco.sasd.conosce(a)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Il gioco non conosce «$a»: scegline un\'altra.')));
      return;
    }
    await _decidi(p, {'azione': 'equivale', 'a': a}, '«${p['parola']}» ora vale come «$a».');
  }

  Future<void> _decidi(Map<String, dynamic> p, Map<String, dynamic> corpo, String ok) async {
    final (_, err) = await widget.gioco.account.gestione('parola-esito', {'parola': p['parola'], ...corpo});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? ok)));
    if (err == null) setState(() => _lista.remove(p));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_carica) return const Center(child: CircularProgressIndicator(color: kOro));
    if (_errore != null) return _Messaggio(icona: Icons.wifi_off_rounded, testo: _errore!, onRiprova: _aggiorna);
    return RefreshIndicator(
      color: kOro,
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        Text('Parole che il gioco non conosce, scritte da almeno 3 giocatori diversi${_sotto > 0 ? ' · altre $_sotto sotto la soglia' : ''}.',
            style: const TextStyle(color: kSmorto, fontSize: 12.5)),
        const SizedBox(height: 8),
        if (_lista.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Nessuna parola da decidere.', style: TextStyle(color: kTesto))),
        for (final p in _lista)
          Card(
            color: const Color(0xFF1B1538),
            child: ListTile(
              title: Text('«${p['parola']}»', style: const TextStyle(color: kTesto, fontWeight: FontWeight.w800)),
              subtitle: Text('${p['giocatori']} giocatori · ${p['volte']} volte', style: const TextStyle(color: kSmorto)),
              trailing: Wrap(spacing: 4, children: [
                IconButton(tooltip: 'Ignora', icon: const Icon(Icons.block, color: Color(0xFFFF5C7A)),
                    onPressed: () => _decidi(p, {'azione': 'ignora'}, 'Ignorata.')),
                IconButton(tooltip: 'Vale come…', icon: const Icon(Icons.check_rounded, color: Color(0xFF66E9AE)), onPressed: () => _equivale(p)),
              ]),
            ),
          ),
      ]),
    );
  }
}


// ---------------------------------------------------------------- regalare l'accesso a Surrexi (dicembre 2026)

/// L'admin regala il pass Surrexi della stagione, messaggi o giorni senza limiti a un giocatore (non servono monete).
class _RegaloAethra extends StatefulWidget {
  final Gioco gioco;
  const _RegaloAethra({required this.gioco});
  @override
  State<_RegaloAethra> createState() => _RegaloAethraState();
}

class _RegaloAethraState extends State<_RegaloAethra> {
  final _nick = TextEditingController(), _crediti = TextEditingController(text: '20'), _giorni = TextEditingController(text: '0');
  bool _pass = true, _occupato = false;
  bool _fuori = false;
  final _msgFuori = TextEditingController();

  @override
  void initState() {
    super.initState();
    _statoServizio();
  }

  Future<void> _statoServizio() async {
    final (j, _) = await widget.gioco.account.gestione('aethra-servizio-stato');
    final sv = j?['servizio'];
    if (!mounted || sv is! Map) return;
    setState(() {
      _fuori = sv['fuori'] == true;
      if (_fuori && (sv['messaggio'] ?? '').toString().isNotEmpty) _msgFuori.text = sv['messaggio'].toString();
    });
  }

  Future<void> _cambiaServizio(bool fuori) async {
    setState(() => _occupato = true);
    final (j, e) = await widget.gioco.account.gestione('aethra-servizio', {'fuori': fuori, 'messaggio': _msgFuori.text.trim()});
    if (!mounted) return;
    setState(() {
      _occupato = false;
      if (e == null && j != null) _fuori = fuori;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e ?? (fuori ? 'Surrexi è fuori servizio per i giocatori.' : 'Surrexi è di nuovo in servizio.'))));
  }

  @override
  void dispose() {
    _msgFuori.dispose();
    _nick.dispose();
    _crediti.dispose();
    _giorni.dispose();
    super.dispose();
  }

  Future<void> _manda() async {
    final nick = _nick.text.trim().replaceAll('@', '');
    if (nick.isEmpty) return;
    setState(() => _occupato = true);
    final (_, e) = await widget.gioco.account.gestione('aethra-regala', {
      'nick': nick, 'pass': _pass, 'crediti': int.tryParse(_crediti.text.trim()) ?? 0, 'giorni': int.tryParse(_giorni.text.trim()) ?? 0,
    });
    if (!mounted) return;
    setState(() => _occupato = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e ?? 'Regalo inviato a @$nick: lo trova nella Posta.')));
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_fuori ? 'Surrexi è FUORI SERVIZIO' : 'Surrexi è in servizio', style: serif(20, color: _fuori ? const Color(0xFFFF8A8A) : kOroChiaro)),
          const SizedBox(height: 6),
          const Text('Fuori servizio: i giocatori non possono parlarle e non perdono messaggi né crediti. Tu continui a usare Surrexi come sempre.',
              style: TextStyle(color: kSmorto, fontSize: 12.5)),
          TextField(controller: _msgFuori, style: const TextStyle(color: kTesto), maxLength: 200,
              decoration: const InputDecoration(labelText: 'Messaggio per i giocatori (facoltativo)')),
          FilledButton(onPressed: _occupato ? null : () => _cambiaServizio(!_fuori),
              child: Text(_fuori ? 'Rimetti in servizio' : 'Metti fuori servizio')),
        ])),
        const SizedBox(height: 16),
        Text('Regala l\'accesso a Surrexi', style: serif(21)),
        const SizedBox(height: 6),
        const Text('Il pass vale per la stagione in corso. I messaggi restano anche nelle stagioni dopo; i giorni sono senza limiti di messaggi.',
            style: TextStyle(color: kSmorto, fontSize: 12.5)),
        const SizedBox(height: 10),
        TextField(controller: _nick, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Nickname del giocatore')),
        SwitchListTile(value: _pass, onChanged: (v) => setState(() => _pass = v), title: const Text('Pass Surrexi di questa stagione', style: TextStyle(color: kTesto))),
        TextField(controller: _crediti, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Messaggi')),
        TextField(controller: _giorni, keyboardType: TextInputType.number, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Giorni senza limiti')),
        const SizedBox(height: 14),
        FilledButton(onPressed: _occupato ? null : _manda, child: const Text('Regala')),
      ]);
}


/// Crea un'espansione con nome, descrizione, tema e taglia (es. «Miti e religioni», «Dei moderni e dei antichi»).
/// Restituisce l'ID della nuova espansione, o null.
Future<String?> nuovaEspansione(BuildContext context, Gioco gioco) async {
  final titolo = TextEditingController(), descrizione = TextEditingController(), tema = TextEditingController();
  var taglia = 'piccolo';
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, aggiorna) => AlertDialog(
        backgroundColor: const Color(0xFF201941),
        title: Text('Nuova espansione', style: serif(20)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: titolo, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Nome (es. Dei moderni e dei antichi)')),
            TextField(controller: descrizione, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Descrizione per lo Shop')),
            TextField(controller: tema, style: const TextStyle(color: kTesto), decoration: const InputDecoration(labelText: 'Tema per Surrexi (cosa deve contenere)')),
            const SizedBox(height: 10),
            Wrap(spacing: 6, children: [
              for (final (v, t) in const [('piccolo', 'Piccola · 5'), ('medio', 'Media · 10'), ('grande', 'Grande · 20')])
                ChoiceChip(label: Text(t, style: const TextStyle(fontFamily: 'AffinitySans')), selected: taglia == v, onSelected: (_) => aggiorna(() => taglia = v)),
            ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Crea', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return null;
  final (j, e) = await gioco.account.gestione('espansione-crea', {
    'titolo': titolo.text.trim(), 'descrizione': descrizione.text.trim(), 'tema': tema.text.trim(), 'taglia': taglia,
  });
  if (!context.mounted) return null;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e ?? 'Espansione «${titolo.text.trim()}» creata.')));
  return j?['id']?.toString();
}


// ---------------------------------------------------------------- casi del Detective (2/12/2026)

/// I gialli preparati da Surrexi sul pod: arrivano ai giocatori solo dopo l'approvazione.
/// «Segnala» li rimanda a Surrexi con il motivo; lei li riscrive e tornano qui.
class _CasiAdmin extends StatefulWidget {
  final Gioco gioco;
  const _CasiAdmin({required this.gioco});
  @override
  State<_CasiAdmin> createState() => _CasiAdminState();
}

class _CasiAdminState extends State<_CasiAdmin> with AutomaticKeepAliveClientMixin {
  static const _filtri = {'nuovi': 'Da approvare', 'revisione': 'Da Surrexi', 'tenuti': 'Approvati', 'scartati': 'Scartati'};
  static const _chiaviConta = {'nuovi': 'nuovo', 'revisione': 'revisione', 'tenuti': 'ok', 'scartati': 'no'};
  static const _motivi = [
    'Il colpevole non si deduce dagli indizi',
    'Una pista falsa in realtà porta al colpevole',
    'Un indizio vero è troppo ovvio',
    'La storia non è coerente',
    'Italiano non corretto',
  ];
  String _filtro = 'nuovi';
  List<Map<String, dynamic>> _casi = [];
  Map<String, dynamic> _conta = {};
  String? _errore;
  bool _carica = true;
  bool? _produzioneFerma; // null finché il server non risponde
  bool _produzioneOccupato = false;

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
    final (j, e) = await widget.gioco.account.gestione('casi?filtro=$_filtro');
    if (!mounted) return;
    setState(() {
      _carica = false;
      _errore = e;
      if (j != null) {
        _casi = [for (final x in j['casi'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
        _conta = Map<String, dynamic>.from(j['conta'] as Map? ?? const {});
        final p = j['produzione'];
        if (p is Map) _produzioneFerma = p['pausa'] == true;
      }
    });
  }

  Future<void> _cambiaProduzione(bool ferma) async {
    setState(() => _produzioneOccupato = true);
    final (j, e) = await widget.gioco.account.gestione('casi-produzione', {'pausa': ferma});
    if (!mounted) return;
    setState(() {
      _produzioneOccupato = false;
      if (e == null && j != null) _produzioneFerma = j['pausa'] == true;
    });
    _avviso(e ?? (ferma ? 'Produzione fermata: Surrexi non scrive più casi nuovi (continua a correggere quelli rimandati).'
        : 'Produzione avviata: Surrexi riprende a scrivere casi nuovi.'), errore: e != null);
  }

  Widget _interruttore() {
    final ferma = _produzioneFerma == true;
    final giallo = const Color(0xFFFFC46B), verde = const Color(0xFF66E9AE);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1738),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ferma ? giallo : const Color(0xFF4E4392)),
      ),
      child: Row(children: [
        Icon(ferma ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded, color: ferma ? giallo : verde, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _produzioneFerma == null ? 'Produzione dei casi…' : (ferma ? 'Produzione di casi ferma' : 'Surrexi scrive casi in automatico'),
            style: const TextStyle(color: kTesto, fontWeight: FontWeight.w600),
          ),
        ),
        if (_produzioneOccupato)
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kOroChiaro))
        else if (_produzioneFerma != null)
          OutlinedButton(
            onPressed: () => _cambiaProduzione(!ferma),
            style: OutlinedButton.styleFrom(foregroundColor: ferma ? verde : giallo, side: BorderSide(color: ferma ? verde : giallo)),
            child: Text(ferma ? 'Avvia' : 'Ferma'),
          ),
      ]),
    );
  }

  void _avviso(String testo, {bool errore = false}) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(testo),
        backgroundColor: errore ? const Color(0xFF5A1F2A) : const Color(0xFF241C3A),
      ));

  Future<void> _stato(Map<String, dynamic> c, String stato) async {
    setState(() => _casi.remove(c));
    final (_, e) = await widget.gioco.account.gestione('caso', {'id': c['id'], 'stato': stato});
    if (!mounted) return;
    _avviso(e ?? (stato == 'ok' ? '«${c['titolo']}» approvato: ora arriva ai giocatori.' : '«${c['titolo']}» scartato.'), errore: e != null);
    _aggiorna();
  }

  Future<void> _segnala(Map<String, dynamic> c) async {
    final capitoli = (c['capitoli'] as List? ?? const []).length;
    final posti = ['Tutto il caso', for (var i = 1; i <= capitoli; i++) 'Capitolo $i', 'Colpevole e movente', 'Grande indizio finale'];
    var dove = posti.first;
    String? scelto;
    final altro = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, aggiorna) => AlertDialog(
          backgroundColor: const Color(0xFF1B1738),
          title: Text('Cosa non va?', style: serif(19)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              DropdownButton<String>(
                value: dove,
                isExpanded: true,
                dropdownColor: const Color(0xFF241C3A),
                style: const TextStyle(color: kTesto),
                items: [for (final p in posti) DropdownMenuItem(value: p, child: Text(p))],
                onChanged: (v) => aggiorna(() => dove = v ?? dove),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final m in _motivi)
                  ChoiceChip(
                    label: Text(m, style: TextStyle(color: scelto == m ? kInchiostro : kTesto, fontSize: 12.5)),
                    selected: scelto == m,
                    selectedColor: kOroChiaro,
                    backgroundColor: const Color(0xFF241C3A),
                    onSelected: (_) => aggiorna(() => scelto = scelto == m ? null : m),
                  ),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: altro,
                maxLines: 3,
                style: const TextStyle(color: kTesto),
                decoration: const InputDecoration(hintText: 'Spiega a Surrexi cosa correggere (facoltativo)', hintStyle: TextStyle(color: kSmorto)),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kOro),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Rimanda a Surrexi', style: TextStyle(color: Color(0xFF1B1433))),
            ),
          ],
        ),
      ),
    );
    final motivo = [if (scelto != null) scelto!, if (altro.text.trim().isNotEmpty) altro.text.trim()].join('. ');
    altro.dispose();
    if (ok != true || !mounted) return;
    if (motivo.length < 3) {
      _avviso('Scegli o scrivi cosa non va.', errore: true);
      return;
    }
    setState(() => _casi.remove(c));
    final (_, e) = await widget.gioco.account.gestione('caso-segnala', {'id': c['id'], 'dove': dove, 'motivo': motivo});
    if (!mounted) return;
    _avviso(e ?? 'Rimandato a Surrexi: lo riscrive e torna qui.', errore: e != null);
    _aggiorna();
  }

  Widget _carta(Map<String, dynamic> c) {
    final sospettati = [for (final x in c['sospettati'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final capitoli = [for (final x in c['capitoli'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final verifica = c['verifica'] is Map ? Map<String, dynamic>.from(c['verifica'] as Map) : null;
    final segnalati = [for (final x in c['segnalati'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    const piccolo = TextStyle(color: kSmorto, fontSize: 12.5);
    const corpo = TextStyle(color: kTesto, fontSize: 14, height: 1.4);
    Widget etichetta(String t, Color col) => Container(
          margin: const EdgeInsets.only(right: 6, top: 4),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: col.withValues(alpha: .15), borderRadius: BorderRadius.circular(8), border: Border.all(color: col.withValues(alpha: .6))),
          child: Text(t, style: TextStyle(color: col, fontSize: 11.5, fontWeight: FontWeight.w700)),
        );
    return Pannello(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: ExpansionTile(
        key: PageStorageKey(c['id']),
        title: Text('${c['titolo']}', style: serif(17)),
        subtitle: Wrap(children: [
          if ((c['tema'] ?? '').toString().isNotEmpty) etichetta('${c['tema']}', kCiano),
          if (verifica != null)
            etichetta(verifica['giusta'] == true ? 'Surrexi l\'ha risolto' : 'Non risolto da Surrexi',
                verifica['giusta'] == true ? const Color(0xFF8EE6B0) : const Color(0xFFFF9B9B)),
          if (c['tornato'] == true) etichetta('Riscritto ×${c['rivisto'] ?? 1}', const Color(0xFFBBA6FF)),
        ]),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${c['intro']}', style: corpo.copyWith(fontStyle: FontStyle.italic)),
          const SizedBox(height: 8),
          Text('Sospettati', style: serif(15, color: kOroTitolo)),
          for (final x in sospettati)
            Text('${x['nome'] == c['colpevole'] ? '★ ' : '• '}${x['nome']}${(x['ruolo'] ?? '').toString().isEmpty ? '' : ' — ${x['ruolo']}'}${x['nome'] == c['colpevole'] ? '  (colpevole)' : ''}',
                style: corpo.copyWith(color: x['nome'] == c['colpevole'] ? kOroChiaro : kTesto, fontWeight: x['nome'] == c['colpevole'] ? FontWeight.w700 : null)),
          const SizedBox(height: 6),
          Text('Movente: ${c['movente']}', style: corpo),
          if ((c['moventiFalsi'] as List? ?? const []).isNotEmpty) Text('Moventi falsi: ${(c['moventiFalsi'] as List).join(' · ')}', style: piccolo),
          for (final (i, cap) in capitoli.indexed) ...[
            const SizedBox(height: 10),
            Text('Capitolo ${i + 1}${cap['parola'] == null ? '' : ' · parola: ${cap['parola']}'}', style: serif(15, color: kOroTitolo)),
            Text('${cap['testo']}', style: corpo),
            if ((cap['aiuto'] ?? '').toString().isNotEmpty) Text('Aiuto: ${cap['aiuto']}', style: piccolo),
            for (final ind in cap['indizi'] as List? ?? const [])
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text.rich(TextSpan(style: corpo, children: [
                  TextSpan(text: ind['vero'] == true ? 'VERO  ' : 'FALSO  ', style: TextStyle(color: ind['vero'] == true ? const Color(0xFF8EE6B0) : const Color(0xFFFF9B9B), fontWeight: FontWeight.w800, fontSize: 11.5)),
                  TextSpan(text: '${ind['testo']}'),
                ])),
              ),
          ],
          const SizedBox(height: 10),
          Text('Grande indizio', style: serif(15, color: kOroTitolo)),
          Text('${c['finale']}', style: corpo),
          if (verifica != null && verifica['giusta'] != true)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text('Dagli indizi veri Surrexi aveva capito: ${verifica['risposta']}', style: piccolo)),
          if (segnalati.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final x in segnalati) Text('Segnalato · ${x['dove']}: ${x['motivo']}', style: piccolo.copyWith(color: const Color(0xFFFF9B9B))),
          ],
          for (final x in (c['storia'] as List? ?? const []).take(3))
            for (final m in (x['motivi'] as List? ?? const []))
              Text('Corretto dopo: ${m['dove']} — ${m['motivo']}', style: piccolo.copyWith(color: const Color(0xFFBBA6FF))),
          const SizedBox(height: 12),
          if (_filtro != 'revisione')
            Row(children: [
              if (_filtro != 'scartati') Expanded(child: OutlinedButton(onPressed: () => _stato(c, 'no'), child: const Text('Scarta', style: TextStyle(color: kSmorto)))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () => _segnala(c), child: const Text('Segnala', style: TextStyle(color: Color(0xFFFF9B9B))))),
              if (_filtro != 'tenuti') ...[
                const SizedBox(width: 8),
                Expanded(
                    child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: kOro),
                        onPressed: () => _stato(c, 'ok'),
                        child: const Text('Approva', style: TextStyle(color: Color(0xFF1B1433))))),
              ],
            ])
          else
            const Text('Surrexi lo sta riscrivendo: quando ha finito torna in «Da approvare».', style: piccolo),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: _aggiorna,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Gialli scritti da Surrexi per il Detective. Prima di arrivare qui li ha già risolti lei stessa '
            'conoscendo solo sospettati e indizi veri. Arrivano ai giocatori solo quelli che approvi.',
            style: TextStyle(color: kSmorto, fontSize: 13)),
        const SizedBox(height: 10),
        _interruttore(),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final f in _filtri.entries)
            ChoiceChip(
              label: Text('${f.value} ${_conta[_chiaviConta[f.key]] ?? ''}', style: TextStyle(color: _filtro == f.key ? kInchiostro : kTesto)),
              selected: _filtro == f.key,
              selectedColor: kOroChiaro,
              backgroundColor: const Color(0xFF1B1738),
              onSelected: (_) {
                setState(() => _filtro = f.key);
                _aggiorna();
              },
            ),
        ]),
        const SizedBox(height: 12),
        if (_carica)
          const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(color: kOro)))
        else ...[
          if (_errore != null) Text(_errore!, style: const TextStyle(color: Color(0xFFFF8A8A))),
          if (_casi.isEmpty && _errore == null)
            const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: Text('Nessun caso qui.', style: TextStyle(color: kSmorto)))),
          for (final c in _casi) _carta(c),
        ],
      ]),
    );
  }
}
