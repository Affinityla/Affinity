import '../servizi/disponibilita_aethra.dart';
import 'benvenuto.dart' show InvitoAccount;
import '../widget/scena_destinazione.dart';
import '../widget/figura_atlante.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/stemma.dart';
import '../widget/vfx_cosmici.dart' show ApparizioneCosmica;
import 'modalita.dart' show SchermataDuello;
import 'negozio.dart' show Intestazione;
import 'partita.dart';
import 'sociale.dart' show SchermataProfiloPubblico;
import 'stanze.dart';

const nomiLeghe = ['Bronzo', 'Argento', 'Oro', 'Diamante'];
const coloriLeghe = [Color(0xFFCD8B5A), Color(0xFFC9D1E0), Color(0xFFE9C88D), Color(0xFF71E1F4)];

/// Il club del giocatore salvato sul telefono (stemma, sigla, acquisti), per mostrarlo anche nel profilo.
Map<String, dynamic>? clubSalvato(Gioco g) {
  try {
    final s = g.prefs.getString('affinity-club');
    return s == null ? null : Map<String, dynamic>.from(jsonDecode(s) as Map);
  } catch (_) {
    return null;
  }
}

void _avviso(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

class SchermataClub extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic>? prova;
  const SchermataClub({super.key, required this.gioco, this.prova});
  @override
  State<SchermataClub> createState() => _SchermataClubState();
}

class _SchermataClubState extends State<SchermataClub> {
  Map<String, dynamic>? _d;
  String? _errore;
  int _sezione = 0;
  bool _occupato = false;
  bool _sempre = false;
  String? _chiusuraAppenaVista;
  List<Map<String, dynamic>>? _risultati;
  final _nome = TextEditingController(), _sigla = TextEditingController(), _cerca = TextEditingController();

  Gioco get g => widget.gioco;
  Map<String, dynamic>? get _c => _d?['club'] is Map ? Map<String, dynamic>.from(_d!['club'] as Map) : null;
  bool get _staff => ['capo', 'vice'].contains(_c?['ruolo']);

  @override
  void initState() {
    super.initState();
    if (widget.prova != null) {
      _d = widget.prova;
    } else {
      _carica();
    }
  }

  @override
  void dispose() {
    _nome.dispose();
    _sigla.dispose();
    _cerca.dispose();
    super.dispose();
  }

  void _ricorda() {
    final c = _c;
    if (c == null) {
      g.prefs.remove('affinity-club');
      return;
    }
    g.prefs.setString('affinity-club', jsonEncode({'nome': c['nome'], 'sigla': c['sigla'], 'stemma': c['stemma'], 'acquisti': c['acquisti'] ?? const []}));
  }

  Future<void> _carica() async {
    if (!g.account.registrato) return;
    final (j, e) = await g.account.acc('club');
    if (!mounted) return;
    setState(() {
      if (j != null) _d = j;
      _errore = e;
    });
    if (j != null) _ricorda();
  }

  /// Chiama il server; se va bene aggiorna tutto. Ritorna la risposta (null se errore).
  Future<Map<String, dynamic>?> _fai(String rotta, [Map<String, dynamic>? dati]) async {
    if (_occupato) return null;
    setState(() => _occupato = true);
    final (j, e) = await g.account.acc(rotta, dati ?? {});
    if (!mounted) return null;
    setState(() => _occupato = false);
    if (e != null) {
      _avviso(context, e);
      return null;
    }
    if (j != null && j.containsKey('classifica')) {
      setState(() => _d = {...?_d, ...j});
      _ricorda();
    }
    return j;
  }

  // ---------------------------------------------------------------- partite del club
  List<String> _treEnigmi() {
    final base = [...g.catalogo.liberi.where((e) => !e.parola.contains(' '))]..shuffle(math.Random());
    final ord = base.take(30).toList()
      ..sort((a, b) => Progressi.valoreDifficolta(g.difficoltaDi(a)).compareTo(Progressi.valoreDifficolta(g.difficoltaDi(b))));
    return [for (var i = 0; i < 3; i++) ord[(i * (ord.length - 1) / 2).round()].id];
  }

  Enigma? _enigma(String id) => g.catalogo.liberi.where((x) => x.id == id).firstOrNull;

  Future<Partita?> _gioca(Enigma e, String titolo) async {
    Partita? fatta;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: titolo, onFine: (p) => fatta = p),
    ));
    return fatta;
  }

  Future<void> _enigmaDelGiorno() async {
    if (g.prossimoSolo != null) return _avviso(context, Gioco.avvisoPercorsoSolo);
    final c = _c!;
    var id = (c['enigma'] as Map?)?['id']?.toString();
    if (id == null) {
      // tutti i membri dello stesso club oggi ricevono lo stesso enigma
      final base = g.catalogo.liberi.where((e) => !e.parola.contains(' ')).toList();
      final oggi = Progressi.giorno(DateTime.now());
      var h = 0;
      for (final ch in (oggi + c['nome'].toString()).codeUnits) {
        h = (h * 31 + ch) & 0x7fffffff;
      }
      id = base[h % base.length].id;
      final risposta = await _fai('club-enigma', {'enigma': id});
      if (risposta == null) return;
      id = (_c?['enigma'] as Map?)?['id']?.toString() ?? id;
    }
    final e = _enigma(id);
    if (e == null || !mounted) return;
    final p = await _gioca(e, 'ENIGMA DEL CLUB');
    if (p != null && mounted) {
      final prima = (c['enigma'] as Map?)?['bonus'] == true;
      if (p.risolta && !prima) _chiusuraAppenaVista = (_c?['enigma'] as Map?)?['giorno']?.toString();
      await _fai('club-enigma', {'risolta': p.risolta, 'id': e.id, if(p.risolta) 'parola':e.parola});
    }
  }

  Future<void> _giocaGuerra(int i, String id) async {
    if (g.prossimoSolo != null) return _avviso(context, Gioco.avvisoPercorsoSolo);
    final e = _enigma(id);
    if (e == null) return _avviso(context, 'Enigma non disponibile su questo telefono: aggiorna l\'app.');
    final p = await _gioca(e, 'GUERRA · ${i + 1}/3');
    if (p != null) await _fai('club-guerra-esito', {'indice': i, 'risolta': p.risolta, 'indizi': p.indiziUsati});
  }

  // ---------------------------------------------------------------- finestre
  Future<String?> _chiediTesto(String titolo, {String suggerimento = '', String iniziale = '', int max = 80, int righe = 1}) async {
    final t = TextEditingController(text: iniziale);
    final r = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        title: Text(titolo, style: serif(20)),
        content: TextField(
          controller: t,
          autofocus: true,
          maxLength: max,
          maxLines: righe,
          style: const TextStyle(color: kTesto),
          decoration: InputDecoration(hintText: suggerimento, hintStyle: const TextStyle(color: kSmorto)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
          TextButton(onPressed: () => Navigator.pop(c, t.text.trim()), child: const Text('Conferma', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    t.dispose();
    return r;
  }

  Future<void> _nuovoIndovinello() async {
    final parola = TextEditingController(), i1 = TextEditingController(), i2 = TextEditingController(), i3 = TextEditingController();
    Widget campo(TextEditingController t, String h) => TextField(
        controller: t, maxLength: 20, style: const TextStyle(color: kTesto), decoration: InputDecoration(hintText: h, counterText: '', hintStyle: const TextStyle(color: kSmorto)));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        title: Text('Nuovo indovinello', style: serif(20)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Scegli una parola e 3 indizi: gli altri membri hanno 5 tentativi.', style: TextStyle(color: kSmorto, fontSize: 13)),
          campo(parola, 'La parola segreta'),
          campo(i1, 'Indizio 1'),
          campo(i2, 'Indizio 2'),
          campo(i3, 'Indizio 3'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Pubblica', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (ok == true) await _fai('club-indovinello-crea', {'parola': parola.text, 'indizi': [i1.text, i2.text, i3.text]});
    for (final t in [parola, i1, i2, i3]) {
      t.dispose();
    }
  }

  Future<void> _provaIndovinello(Map x) async {
    final r = await _chiediTesto('Indizi: ${(x['indizi'] as List).join(' · ')}',
        suggerimento: '${x['lettere']} lettere · ${5 - (x['tentativi'] as num).toInt()} tentativi rimasti', max: 20);
    if (r == null || r.isEmpty) return;
    final j = await _fai('club-indovinello-prova', {'id': x['id'], 'parola': r});
    if (j == null || !mounted) return;
    _avviso(context, j['giusto'] == true ? 'Esatto! +3 gettoni club' : (j['parola'] ?? '').toString().isNotEmpty ? 'Tentativi finiti: era «${j['parola']}»' : 'Non è quella. Riprova!');
  }

  Future<void> _editorStemma() async {
    final c = _c!;
    final liv = (c['livello'] as num).toInt();
    final st = Map<String, dynamic>.from(c['stemma'] as Map? ?? const {});
    final r = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1838),
      builder: (c2) => StatefulBuilder(builder: (c2, set) {
        Widget scelta(String k, int n, Widget Function(int) w, int Function(int) liv0) => Wrap(spacing: 6, runSpacing: 6, children: [
              for (var i = 0; i < n; i++)
                GestureDetector(
                  onTap: () {
                    if (liv < liv0(i)) return _avviso(context, 'Si sblocca al livello ${liv0(i)} del club');
                    set(() => st[k] = i);
                  },
                  child: Opacity(
                    opacity: liv < liv0(i) ? .35 : 1,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10), border: Border.all(color: (st[k] ?? 0) == i ? kOro : const Color(0xFF3F3578), width: (st[k] ?? 0) == i ? 2 : 1)),
                      child: w(i),
                    ),
                  ),
                ),
            ]);
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c2).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Stemma(dati: st, dimensione: 96)),
              const SizedBox(height: 10),
              const Text('Forma', style: TextStyle(color: kSmorto)),
              scelta('f', 6, (i) => Stemma(dati: {...st, 'f': i}, dimensione: 38), (i) => i >= 3 ? 3 : 0),
              const SizedBox(height: 10),
              const Text('Simbolo', style: TextStyle(color: kSmorto)),
              scelta('s', simboliStemma.length, (i) => Icon(simboliStemma[i], color: kOroChiaro, size: 26), (i) => i >= 8 ? 5 : 0),
              const SizedBox(height: 10),
              const Text('Colore di fondo', style: TextStyle(color: kSmorto)),
              scelta('c1', 12, (i) => CircleAvatar(radius: 13, backgroundColor: coloriStemma[i]), (_) => 0),
              const SizedBox(height: 10),
              const Text('Colore del bordo e del simbolo', style: TextStyle(color: kSmorto)),
              scelta('c2', 12, (i) => CircleAvatar(radius: 13, backgroundColor: coloriStemma[i]), (_) => 0),
              const SizedBox(height: 14),
              PulsanteOro('Salva lo stemma', altezza: 46, dimensione: 15, onTap: () => Navigator.pop(c2, st)),
            ]),
          ),
        );
      }),
    );
    if (r != null) await _fai('club-modifica', {'stemma': r});
  }

  Future<void> _azioniMembro(Map m) async {
    final c = _c!;
    final capo = c['ruolo'] == 'capo', staff = _staff, nick = m['nick'].toString();
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1C1838),
      builder: (c2) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text('@$nick', style: serif(19))),
          ListTile(leading: const Icon(Icons.person_outline, color: kOro), title: const Text('Profilo', style: TextStyle(color: kTesto)), onTap: () => Navigator.pop(c2, 'profilo')),
          if (m['io'] != true)
            ListTile(
                leading: const Icon(Icons.sports_kabaddi_outlined, color: kOro),
                title: const Text('Duello amichevole', style: TextStyle(color: kTesto)),
                subtitle: const Text('Non cambia il punteggio duelli', style: TextStyle(color: kSmorto)),
                onTap: () => Navigator.pop(c2, 'duello')),
          if (capo && m['io'] != true) ...[
            ListTile(
                leading: const Icon(Icons.military_tech_outlined, color: kOro),
                title: Text(m['ruolo'] == 'vice' ? 'Togli il ruolo di vice' : 'Nomina vice', style: const TextStyle(color: kTesto)),
                onTap: () => Navigator.pop(c2, 'vice')),
            ListTile(leading: const Icon(Icons.swap_horiz, color: kOro), title: const Text('Cedi il ruolo di capo', style: TextStyle(color: kTesto)), onTap: () => Navigator.pop(c2, 'cedi')),
          ],
          if (staff && m['io'] != true && m['ruolo'] != 'capo' && (capo || m['ruolo'] != 'vice'))
            ListTile(
                leading: const Icon(Icons.person_remove_outlined, color: Color(0xFFFF8A8A)),
                title: const Text('Togli dal club', style: TextStyle(color: Color(0xFFFF8A8A))),
                onTap: () => Navigator.pop(c2, 'espelli')),
        ]),
      ),
    );
    if (!mounted || scelta == null) return;
    switch (scelta) {
      case 'profilo':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataProfiloPubblico(gioco: g, nick: nick)));
      case 'duello':
        if (g.prossimoSolo != null) return _avviso(context, Gioco.avvisoPercorsoSolo);
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataDuello(gioco: g, invita: nick, amichevole: true)));
      case 'vice':
        await _fai('club-vice', {'nick': nick});
      case 'cedi':
        await _fai('club-cedi', {'nick': nick});
      case 'espelli':
        await _fai('club-espelli', {'nick': nick});
    }
  }

  // ---------------------------------------------------------------- pezzi grafici
  Widget _titolo(String t, {Widget? destra}) => _TitoloClub(t, destra: destra);

  List<Widget> _riquadri(List<Widget> elementi) {
    final sezioni = <Widget>[];
    var gruppo = <Widget>[];
    void chiudi() {
      if (gruppo.isEmpty) return;
      sezioni.add(Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Pannello(opaco: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: gruppo)),
      ));
      gruppo = [];
    }
    for (final elemento in elementi) {
      if (elemento is _TitoloClub) chiudi();
      gruppo.add(elemento);
    }
    chiudi();
    return sezioni;
  }

  Widget _barra(double v, {Color colore = kOro, double altezza = 8}) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: v.clamp(0, 1).toDouble(), minHeight: altezza, backgroundColor: const Color(0xFF2A2350), color: colore),
      );

  Widget _riga(IconData i, String t, {String? destra, Color colore = kOro, VoidCallback? onTap, Widget? fine}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Icon(i, color: colore, size: 21),
            const SizedBox(width: 10),
            Expanded(child: Text(t, style: const TextStyle(color: kTesto, fontSize: 14.5))),
            if (destra != null) Flexible(child: Text(destra, textAlign: TextAlign.end, style: const TextStyle(color: kOroChiaro, fontSize: 13.5))),
            if (fine != null) fine,
          ]),
        ),
      );

  Widget _badgeLega(int l) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(99), border: Border.all(color: coloriLeghe[l.clamp(0, 3)])),
        child: Text(nomiLeghe[l.clamp(0, 3)], style: TextStyle(color: coloriLeghe[l.clamp(0, 3)], fontSize: 11.5, fontWeight: FontWeight.w700)),
      );

  Widget _intestazioneClub(Map<String, dynamic> c) {
    final acq = (c['acquisti'] as List? ?? const []);
    final liv = (c['livello'] as num).toInt(), xp = (c['xp'] as num).toInt(), prossimo = (c['xpProssimo'] as num).toInt(), base = 4 * (liv - 1) * (liv - 1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: ScenaDestinazione(arte: kImgArte('castello'), accento: kCiano,
        altezzaArte: 45,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 62, height: 62, alignment: Alignment.center, decoration: BoxDecoration(
            shape: BoxShape.circle, border: Border.all(color: kOro),
            image: DecorationImage(image: AssetImage(kImgArte('castello')), fit: BoxFit.cover,
              colorFilter: const ColorFilter.mode(Color(0x66301645), BlendMode.srcATop))),
            child: Stemma(dati: c['stemma'] as Map?, dimensione: 46, animato: acq.contains('stemma_animato'))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['nome'].toString(), style: serif(25, spacing: .02)),
              Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('[${c['sigla']}]', style: TextStyle(color: acq.contains('sigla_oro') ? kOro : kCiano, fontWeight: FontWeight.w800)),
                _badgeLega((c['lega'] as num).toInt()),
                Text('${c['posizione']}° tra i club', style: const TextStyle(color: kTesto, fontSize: 12)),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Livello $liv', style: serif(15, color: kOroChiaro)),
          Text('$xp/$prossimo xp', style: const TextStyle(color: kTesto, fontSize: 11.5)),
        ]),
        const SizedBox(height: 6),
        _barra((xp - base) / math.max(1, prossimo - base), colore: kCiano, altezza: 6),
      ])),
    );
  }

  // ---------------------------------------------------------------- sezioni
  List<Widget> _sezioneClub(Map<String, dynamic> c) {
    final punti = (c['punti'] as num).toInt(), obiettivo = (c['obiettivo'] as num).toInt();
    final en = c['enigma'] as Map?;
    final servono = (en?['servono'] as num?)?.toInt() ?? (((c['membri'] as List?)?.length ?? 0) / 2).ceil();
    final risolti = (en?['risolti'] as num?)?.toInt() ?? 0;
    final mancano = math.max(0, servono - risolti);
    final quanti = math.max(servono, risolti);
    final autori = en?['autori'] as List? ?? const [];
    String etichetta(int i) => i >= risolti ? 'Stella da accendere' :
      i < autori.length && autori[i] != null ? 'Stella di @${autori[i]}' : 'Contributo del club';
    final boost = (c['boostFino'] as num? ?? 0).toInt() > DateTime.now().millisecondsSinceEpoch;
    return [
      _titolo('Enigma del club'),
      Text(en?['bonus'] == true ? (en?['chiusaDaMe'] == true ? 'La tua stella ha completato la figura' : 'Costellazione completata')
          : servono == 0 ? 'Gioca insieme al club' : mancano == 1 ? 'Manca una stella' : 'Mancano $mancano stelle', style: serif(20, color: kOroChiaro)),
      FiguraAtlante(identita: '${c['nome']} · ${en?['giorno'] ?? en?['id'] ?? ''}', altezza: 100,
        accese: [for (var i = 0; i < quanti; i++) i < risolti], chiusa: en?['bonus'] == true,
        animaChiusura: en?['chiusaDaMe'] == true && _chiusuraAppenaVista != null && _chiusuraAppenaVista == en?['giorno'],
        etichette: List.generate(quanti, etichetta),
        toccaStella: (i) => _avviso(context, etichetta(i))),
      Text("${risolti == 1 ? '1 contributo' : '$risolti contributi'} · Obiettivo $servono", style: const TextStyle(color: kSmorto)),
      const SizedBox(height: 8),
      if (en?['fatto'] == true)
        const Text('Completato ✓', style: TextStyle(color: kCiano))
      else
        PulsanteOro('Gioca l’enigma', onTap: _enigmaDelGiorno, altezza: 44, dimensione: 15),
      if (en?['bonus'] == true) const Text('Bonus sbloccato: 20 monete a tutti!', style: TextStyle(color: Color(0xFF7BE0A0), fontSize: 12.5)),
      if (c['atlante'] case final Map atlante) ...[
        _titolo('Atlante settimanale'),
        if (atlante['corrente'] case final Map figura) _SettimanaClub(figura),
        if ((atlante['archivio'] as List? ?? []).isNotEmpty) ExpansionTile(
          title: const Text('Figure completate'), children: [
            for(final figura in atlante['archivio'] as List)
              if(figura is Map) _SettimanaClub(figura),
          ]),
      ],
      _titolo('Costellazione del club'),
      _Costellazione(stelle: [for (final x in c['stelle'] as List? ?? const []) Map<String, dynamic>.from(x as Map)]),
      _titolo('Obiettivo della settimana', destra: c['obiettivoFatto'] == true ? const Icon(Icons.check_circle, color: Color(0xFF7BE0A0)) : null),
      _barra(punti / math.max(1, obiettivo)),
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text('$punti / $obiettivo punti${c['obiettivoFatto'] == true ? ' · raggiunto: +150 monete a tutti!' : ' · premio: 150 monete a tutti'}${boost ? ' · BOOST punti doppi attivo' : ''}',
            style: const TextStyle(color: kSmorto, fontSize: 12.5)),
      ),

    ];
  }

  List<Widget> _sezioneAttivita(Map<String, dynamic> c) {
    final punti = (c['punti'] as num).toInt();
    final g0 = c['guerra'] is Map ? Map<String, dynamic>.from(c['guerra'] as Map) : null;
    final ev = c['evento'] as Map?, riv = c['rivale'] as Map?, stanza = c['stanza'] as Map?;
    return [
      _titolo('Missioni di oggi', destra: (c['serie'] as num) > 0 ? Text('🔥 serie di ${c['serie']} giorni', style: const TextStyle(color: Color(0xFFFFB566))) : null),
      for (final m in c['missioni'] as List? ?? const [])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Icon(m['fatta'] == true ? Icons.check_circle : Icons.radio_button_unchecked, color: m['fatta'] == true ? const Color(0xFF7BE0A0) : kSmorto, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(m['testo'].toString(), style: const TextStyle(color: kTesto))),
            Text('${math.min((m['valore'] as num).toInt(), (m['obiettivo'] as num).toInt())}/${m['obiettivo']}', style: const TextStyle(color: kOroChiaro)),
          ]),
        ),
      const Text('Ogni missione: +1 xp al club, 15 monete nella cassa e 2 gettoni club a tutti. La serie conta i giorni in cui giocano almeno 5 membri e aumenta i punti.',
          style: TextStyle(color: kSmorto, fontSize: 12)),
      _titolo('Guerra tra club'),
      if (g0 == null || g0['chiusa'] == true) ...[
        if (g0 != null)
          Text(g0['vince'] == c['nome'] ? 'Ultima guerra vinta contro «${g0['avversario']}» (${g0['noi']} a ${g0['loro']})' : g0['vince'] == '-' ? 'Ultima guerra pareggiata' : 'Ultima guerra persa contro «${g0['avversario']}» (${g0['noi']} a ${g0['loro']})',
              style: const TextStyle(color: kSmorto)),
        if (_staff)
          _riga(Icons.flag_outlined, 'Dichiara guerra: 24 ore, 3 enigmi uguali per tutti', destra: 'Cerca', onTap: () => _fai('club-guerra-cerca', {'enigmi': _treEnigmi()}))
        else
          const Text('Il capo o un vice può dichiarare una guerra contro un club di forza simile.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
      ] else if (g0['cerca'] == true)
        const Text('Cerco un club avversario… (al massimo qualche minuto)', style: TextStyle(color: kSmorto))
      else ...[
        Row(children: [
          Expanded(child: Text('Noi ${g0['noi']}', style: serif(18, color: kOro))),
          Text('${g0['loro']}  «${g0['avversario']}»', style: serif(15, color: const Color(0xFFFF8FB1))),
        ]),
        const SizedBox(height: 4),
        _barra((g0['noi'] as num) / math.max(1, (g0['noi'] as num) + (g0['loro'] as num)), colore: kOro),
        Text('Finisce ${_tra((g0['fine'] as num).toInt())}', style: const TextStyle(color: kSmorto, fontSize: 12)),
        for (var i = 0; i < 3; i++)
          _riga(Icons.extension_outlined, 'Enigma ${i + 1} della guerra',
              destra: ((g0['fatti'] as List).length > i && ((g0['fatti'] as List)[i] as num) > 0) ? '+${(g0['fatti'] as List)[i]}' : 'Gioca',
              onTap: ((g0['fatti'] as List).length > i && ((g0['fatti'] as List)[i] as num) > 0) ? null : () => _giocaGuerra(i, (g0['enigmi'] as List)[i].toString())),
      ],
      _titolo('Stanza del club'),
      if (stanza != null)
        _riga(Icons.meeting_room_outlined, '@${stanza['nick']} ha aperto una battaglia', destra: 'Entra',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataStanze(gioco: g, codiceIniziale: stanza['codice'].toString()))))
      else
        _riga(Icons.meeting_room_outlined, 'Apri una battaglia per i membri del club', destra: 'Apri',
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataStanze(gioco: g, perClub: true)));
              _carica();
            }),
      if (ev != null) ...[
        _titolo('Evento: ${ev['nome']}'),
        _barra((ev['mie'] as num) / (ev['parole'] as num), colore: const Color(0xFFF47FA5)),
        Text(ev['fatto'] == true ? 'Completato! Premio ricevuto.' : '${ev['mie']} / ${ev['parole']} parole trovate dal club · premio ${ev['monete']} monete a tutti · fino al ${ev['fino']}',
            style: const TextStyle(color: kSmorto, fontSize: 12.5)),
      ],
      _titolo('Club rivale', destra: _staff ? TextButton(onPressed: _scegliRivale, child: const Text('Scegli', style: TextStyle(color: kOroChiaro))) : null),
      if (riv == null)
        const Text('Nessun rivale: il capo può sceglierne uno per un testa a testa ogni settimana.', style: TextStyle(color: kSmorto, fontSize: 12.5))
      else ...[
        Row(children: [
          Expanded(child: Text('Noi $punti', style: serif(17, color: kOro))),
          Text('${riv['punti']}  «${riv['nome']}»', style: serif(15, color: const Color(0xFFFF8FB1))),
        ]),
        const SizedBox(height: 4),
        _barra(punti / math.max(1, punti + (riv['punti'] as num).toInt())),
      ],
      _titolo('Torneo dei club del weekend'),
      Text((c['torneo'] as Map?)?['attivo'] == true ? 'In corso: conta la media dei 5 migliori membri nel torneo del weekend.' : 'Sabato e domenica: la media dei 5 migliori membri nel torneo decide il club vincitore (+50 monete a tutti).',
          style: const TextStyle(color: kSmorto, fontSize: 12.5)),
      for (final (i, x) in ((c['torneo'] as Map?)?['classifica'] as List? ?? const []).take(5).indexed)
        _riga(Icons.emoji_events_outlined, '${i + 1}° ${x['nome']}', destra: '${x['punti']}'),
      if ((c['aethra'] as Map?)?['commento'].toString().isNotEmpty == true) ...[
        _titolo('Il commento di Surrexi'),
        Text('«${testoDellaGuida((c['aethra'] as Map)['commento'].toString())}»', style: const TextStyle(color: kCiano, fontStyle: FontStyle.italic)),
      ],
      if ((c['onori'] as List? ?? const []).isNotEmpty) ...[
        _titolo('Onori della settimana scorsa'),
        for (final o in c['onori'] as List) _riga(Icons.workspace_premium_outlined, o['titolo'].toString(), destra: '@${o['nick']}'),
      ],
      _titolo('Trofei del club'),
      if ((c['trofei'] as List? ?? const []).isEmpty) const Text('Ancora nessuno: il primo arriva con 100 parole trovate.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final t in c['trofei'] as List? ?? const [])
          Chip(
            avatar: const Icon(Icons.emoji_events, color: kOro, size: 16),
            label: Text(t.toString(), style: const TextStyle(color: kTesto, fontSize: 12)),
            backgroundColor: const Color(0xFF1B1738),
            side: const BorderSide(color: Color(0xFF3F3578)),
          ),
      ]),
    ];
  }

  String _tra(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms).difference(DateTime.now());
    if (d.isNegative) return 'a momenti';
    return d.inHours > 0 ? 'tra ${d.inHours} h ${d.inMinutes % 60} min' : 'tra ${d.inMinutes} min';
  }

  Future<void> _scegliRivale() async {
    final lista = [for (final x in _d?['classifica'] as List? ?? const []) Map<String, dynamic>.from(x as Map)].where((x) => x['nome'] != _c!['nome']).toList();
    final r = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1C1838),
      builder: (c2) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text('Scegli il club rivale', style: serif(19))),
          ListTile(title: const Text('Nessun rivale', style: TextStyle(color: kSmorto)), onTap: () => Navigator.pop(c2, '')),
          for (final x in lista.take(30))
            ListTile(
              leading: Stemma(dati: x['stemma'] as Map?, dimensione: 32),
              title: Text(x['nome'].toString(), style: const TextStyle(color: kTesto)),
              trailing: Text('${x['punti']} pt', style: const TextStyle(color: kOroChiaro)),
              onTap: () => Navigator.pop(c2, x['nome'].toString()),
            ),
        ]),
      ),
    );
    if (r != null) await _fai('club-rivale', {'nome': r});
  }

  List<Widget> _sezioneMembri(Map<String, dynamic> c) {
    final membri = [for (final x in c['membri'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    if (_sempre) membri.sort((a, b) => (b['sempre'] as num).compareTo(a['sempre'] as num));
    const medaglie = [Color(0xFFE9C88D), Color(0xFFC9D1E0), Color(0xFFCD8B5A)];
    return [
      _titolo('Il club'),
        if ((c['motto'] ?? '').toString().isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('«${c['motto']}»', style: const TextStyle(color: kSmorto, fontStyle: FontStyle.italic))),
        if ((c['annuncio'] ?? '').toString().isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: const Color(0x22E9C88D), border: Border.all(color: const Color(0x66E9C88D))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.campaign_outlined, color: kOro, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(c['annuncio'].toString(), style: const TextStyle(color: kTesto, height: 1.35))),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text.rich(TextSpan(children: [
            const TextSpan(text: 'SURREXI  ', style: TextStyle(color: kOro, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w800)),
            TextSpan(text: testoDellaGuida(((c['aethra'] as Map?)?['motto'] ?? '').toString())),
          ]), style: const TextStyle(color: kCiano, fontStyle: FontStyle.italic, fontSize: 13.5)),
        ),
      _titolo('Classifica interna', destra: SegmentedButton<bool>(
        segments: const [ButtonSegment(value: false, label: Text('Settimana')), ButtonSegment(value: true, label: Text('Sempre'))],
        selected: {_sempre},
        showSelectedIcon: false,
        onSelectionChanged: (s) => setState(() => _sempre = s.first),
      )),
      for (final (i, m) in membri.indexed)
        InkWell(
          onTap: () => _azioniMembro(m),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 26, child: i < 3 ? Icon(Icons.military_tech, color: medaglie[i], size: 22) : Text('${i + 1}', style: const TextStyle(color: kSmorto))),
              AvatarCornice(cornice: m['cornice'].toString(), ritratto: m['ritratto'].toString().isEmpty ? 'avatar' : m['ritratto'].toString(), dimensione: 36),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text('@${m['nick']}', overflow: TextOverflow.ellipsis, style: TextStyle(color: m['io'] == true ? kCiano : kTesto, fontWeight: FontWeight.w600))),
                    if (m['ruolo'] == 'capo') const Text(' 👑'),
                    if (m['ruolo'] == 'vice') const Text(' ⭐'),
                  ]),
                  Text(
                      [
                        if (m['ruolo'] != 'membro') m['ruolo'],
                        if ((m['grado'] ?? '').toString().isNotEmpty) m['grado'],
                        'liv. ${m['livello']}',
                        '${m['parole']} parole',
                        if (m['inattivo'] == true) 'inattivo da 14+ giorni',
                      ].join(' · '),
                      style: TextStyle(color: m['inattivo'] == true ? const Color(0xFFFF8A8A) : kSmorto, fontSize: 11.5)),
                ]),
              ),
              Text('${_sempre ? m['sempre'] : m['punti']}', style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      if (_staff && (c['richieste'] as List? ?? const []).isNotEmpty) ...[
        _titolo('Richieste di ingresso'),
        for (final r in c['richieste'] as List)
          Row(children: [
            Expanded(child: Text('@${r['nick']} · liv. ${r['livello']}', style: const TextStyle(color: kTesto))),
            IconButton(onPressed: () => _fai('club-accetta', {'nick': r['nick']}), icon: const Icon(Icons.check_circle_outline, color: Color(0xFF7BE0A0))),
            IconButton(onPressed: () => _fai('club-rifiuta', {'nick': r['nick']}), icon: const Icon(Icons.cancel_outlined, color: Color(0xFFFF8A8A))),
          ]),
      ],
      if (_staff) ...[
        _titolo('Reclutamento'),
        _riga(Icons.person_add_alt, 'Invita un giocatore nel club (salta i requisiti)', destra: 'Invita', onTap: () async {
          final n = await _chiediTesto('Chi vuoi invitare?', suggerimento: 'nickname', max: 16);
          if (n != null && n.isNotEmpty && await _fai('club-invita', {'nick': n}) != null && mounted) _avviso(context, 'Invito mandato a @$n');
        }),
        const Text('Chi inviti, quando fa 5 partite nel club, ti fa guadagnare 50 monete.', style: TextStyle(color: kSmorto, fontSize: 12)),
      ],
      const SizedBox(height: 18),
      Center(
        child: TextButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
                context: context,
                builder: (c2) => AlertDialog(
                      backgroundColor: const Color(0xFF1C1838),
                      title: Text('Uscire dal club?', style: serif(20)),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c2), child: const Text('Resto', style: TextStyle(color: kSmorto))),
                        TextButton(onPressed: () => Navigator.pop(c2, true), child: const Text('Esci', style: TextStyle(color: Color(0xFFFF8A8A)))),
                      ],
                    ));
            if (ok == true) await _fai('club-esci');
          },
          child: const Text('Esci dal club', style: TextStyle(color: Color(0xFFFF8A8A))),
        ),
      ),
    ];
  }

  List<Widget> _sezioneInsieme(Map<String, dynamic> c) {
    final donaz = [for (final x in c['donazioni'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final mia = donaz.where((x) => x['io'] == true).firstOrNull;
    final giorni = Map<String, dynamic>.from(c['giorni'] as Map? ?? const {});
    final indov = [for (final x in c['indovinelli'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return [
      _titolo('Donazioni di gettoni'),
      if (mia == null)
        _riga(Icons.volunteer_activism_outlined, 'Bloccato? Chiedi gettoni indizio al club', destra: 'Chiedi', onTap: () => _fai('club-chiedi'))
      else
        Text('Hai chiesto aiuto: ricevuti ${mia['ricevuti']} gettoni su 3.', style: const TextStyle(color: kSmorto)),
      for (final x in donaz.where((x) => x['io'] != true))
        _riga(Icons.redeem_outlined, '@${x['nick']} chiede un gettone (${x['ricevuti']}/3)', destra: (x['ricevuti'] as num) >= 3 ? 'completo' : 'Dona 1', onTap: (x['ricevuti'] as num) >= 3
            ? null
            : () async {
                if (g.progressi.gettoni <= 0) return _avviso(context, 'Non hai gettoni da regalare.');
                if (await _fai('club-dona', {'nick': x['nick']}) != null) {
                  g.progressi.gettoni--;
                  await g.progressi.salva();
                  if (mounted) _avviso(context, 'Gettone regalato: +2 gettoni club e punti per il club');
                }
              }),
      Text('Hai ${g.progressi.gettoni} gettoni indizio.', style: const TextStyle(color: kSmorto, fontSize: 12)),
      _titolo('Indovinelli tra membri', destra: TextButton(onPressed: _nuovoIndovinello, child: const Text('Crea', style: TextStyle(color: kOroChiaro)))),
      if (indov.isEmpty) const Text('Nessun indovinello: creane uno con una parola e 3 indizi.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
      for (final x in indov.reversed)
        _riga(Icons.quiz_outlined, 'Di @${x['autore']}: ${(x['indizi'] as List).join(' · ')}',
            destra: x['mio'] == true ? 'tuo · ${x['risolti']} risolti' : x['risolto'] == true ? 'risolto ✓' : (x['tentativi'] as num) >= 5 ? 'finiti' : 'Prova',
            onTap: x['mio'] == true || x['risolto'] == true || (x['tentativi'] as num) >= 5 ? null : () => _provaIndovinello(x)),
      _titolo('Statistiche della settimana'),
      _Grafico(giorni: giorni),
      _titolo('Diario del club'),
      for (final x in (c['diario'] as List? ?? const []).take(25))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 62, child: Text(_giorno(x['t'].toString()), style: const TextStyle(color: kSmorto, fontSize: 11.5))),
            Expanded(child: Text(x['testo'].toString(), style: const TextStyle(color: kTesto, fontSize: 13.5))),
          ]),
        ),
    ];
  }

  String _giorno(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    return '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  List<Widget> _sezioneNegozio(Map<String, dynamic> c) {
    final acq = (c['acquisti'] as List? ?? const []).map((x) => x.toString()).toSet();
    final oggetti = [
      ('titolo_club', 'Titolo «Orgoglio di ${c['nome']}»', 'Un titolo da mostrare sotto il tuo nome', 30, Icons.badge_outlined),
      ('cornice_stemma', 'Cornice con stemma', 'Lo stemma del club sul tuo avatar, nel profilo', 60, Icons.account_circle_outlined),
      ('sigla_oro', 'Sigla d\'oro', 'La sigla [${c['sigla']}] diventa dorata', 40, Icons.text_fields),
      ('stemma_animato', 'Stemma luminoso', 'Lo stemma del club brilla e pulsa', 90, Icons.auto_awesome),
    ];
    return [
      _titolo('Negozio del club', destra: Text('${c['gettoni']} gettoni club', style: const TextStyle(color: kOro, fontWeight: FontWeight.w700))),
      const Text('I gettoni club si guadagnano giocando (1 a partita), con le missioni, le donazioni e gli indovinelli.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
      const SizedBox(height: 6),
      for (final (id, nome, testo, prezzo, icona) in oggetti)
        Pannello(
          margin: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Icon(icona, color: kOro, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nome, style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                Text(testo, style: const TextStyle(color: kSmorto, fontSize: 12.5)),
              ]),
            ),
            if (acq.contains(id))
              id == 'titolo_club'
                  ? TextButton(
                      onPressed: () async {
                        g.progressi.titolo = 'Orgoglio di ${c['nome']}';
                        await g.progressi.salva();
                        if (mounted) _avviso(context, 'Titolo in uso');
                      },
                      child: const Text('Usa', style: TextStyle(color: kOroChiaro)))
                  : const Icon(Icons.check, color: Color(0xFF7BE0A0))
            else
              TextButton(onPressed: () => _fai('club-negozio', {'oggetto': id}), child: Text('$prezzo', style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700))),
          ]),
        ),
    ];
  }

  List<Widget> _sezioneGestione(Map<String, dynamic> c) {
    final req = Map<String, dynamic>.from(c['req'] as Map? ?? const {});
    final fus = c['fusione'] as Map?;
    return [
      _titolo('Aspetto'),
      _riga(Icons.shield_outlined, 'Stemma del club', destra: 'Modifica', onTap: _editorStemma),
      _riga(Icons.text_fields, 'Sigla [${c['sigla']}]', destra: 'Cambia', onTap: () async {
        final s = await _chiediTesto('Sigla (2-4 lettere)', iniziale: c['sigla'].toString(), max: 4);
        if (s != null && s.isNotEmpty) await _fai('club-modifica', {'sigla': s});
      }),
      _riga(Icons.format_quote, 'Motto', destra: 'Cambia', onTap: () async {
        final s = await _chiediTesto('Motto del club', iniziale: c['motto'].toString());
        if (s != null) await _fai('club-modifica', {'motto': s});
      }),
      _riga(Icons.campaign_outlined, 'Annuncio in cima alla pagina', destra: 'Scrivi', onTap: () async {
        final s = await _chiediTesto('Annuncio del capo', iniziale: c['annuncio'].toString(), max: 200, righe: 3);
        if (s != null) await _fai('club-modifica', {'annuncio': s});
      }),
      _titolo('Ingresso'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: c['aperto'] != false,
        activeColor: kOro,
        title: const Text('Club aperto', style: TextStyle(color: kTesto)),
        subtitle: Text(c['aperto'] != false ? 'Chiunque rispetti i requisiti entra subito' : 'Si entra su richiesta, approvata da capo o vice', style: const TextStyle(color: kSmorto, fontSize: 12)),
        onChanged: (v) => _fai('club-modifica', {'aperto': v}),
      ),
      _riga(Icons.trending_up, 'Livello minimo: ${req['livello'] ?? 0}', destra: 'Cambia', onTap: () async {
        final s = await _chiediTesto('Livello minimo per entrare', iniziale: '${req['livello'] ?? 0}', max: 2);
        if (s != null) await _fai('club-modifica', {'req': {...req, 'livello': int.tryParse(s) ?? 0}});
      }),
      _riga(Icons.sports_kabaddi_outlined, 'Punti duello minimi: ${req['duelli'] ?? 0}', destra: 'Cambia', onTap: () async {
        final s = await _chiediTesto('Punti duello minimi per entrare', iniziale: '${req['duelli'] ?? 0}', max: 4);
        if (s != null) await _fai('club-modifica', {'req': {...req, 'duelli': int.tryParse(s) ?? 0}});
      }),
      _titolo('Cassa del club', destra: Text('${c['cassa']} monete', style: const TextStyle(color: kOro, fontWeight: FontWeight.w700))),
      const Text('Si riempie da sola: 1 moneta per ogni partita dei membri e 15 per ogni missione compiuta.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
      _riga(Icons.bolt, 'Boost: punti doppi per 24 ore', destra: '300', onTap: () => _fai('club-cassa', {'azione': 'boost'})),
      _riga(Icons.redeem_outlined, 'Forziere: 10 monete a ogni membro', destra: '${10 * (c['membri'] as List).length}', onTap: () => _fai('club-cassa', {'azione': 'forziere'})),
      _titolo('Fusione'),
      if (fus != null && c['ruolo'] == 'capo') ...[
        Text('Il club «${fus['da']}» propone di unirsi al vostro: i suoi membri entrerebbero qui.', style: const TextStyle(color: kTesto)),
        Row(children: [
          TextButton(onPressed: () => _fai('club-fusione-rispondi', {'si': true}), child: const Text('Accetta', style: TextStyle(color: Color(0xFF7BE0A0)))),
          TextButton(onPressed: () => _fai('club-fusione-rispondi', {'si': false}), child: const Text('Rifiuta', style: TextStyle(color: Color(0xFFFF8A8A)))),
        ]),
      ],
      if (c['ruolo'] == 'capo')
        _riga(Icons.merge_type, 'Proponi a un altro club di unirsi', destra: 'Proponi', onTap: () async {
          final n = await _chiediTesto('Nome del club da unire', max: 24);
          if (n != null && n.isNotEmpty && await _fai('club-fusione', {'nome': n}) != null && mounted) _avviso(context, 'Proposta mandata al capo di «$n»');
        })
      else
        const Text('Solo il capo può proporre o accettare una fusione.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
    ];
  }

  List<Widget> _sezioneClassifica(Map<String, dynamic>? c) {
    final lista = _risultati ?? [for (final x in _d?['classifica'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return [
      _titolo('Cerca un club'),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _cerca,
            style: const TextStyle(color: kTesto),
            decoration: InputDecoration(
                hintText: 'Nome o sigla', isDense: true, filled: true, fillColor: const Color(0xFF15122C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            onSubmitted: (_) => _cercaClub(),
          ),
        ),
        IconButton(onPressed: _cercaClub, icon: const Icon(Icons.search, color: kOro)),
      ]),
      Wrap(spacing: 6, children: [
        FilterChip(label: const Text('Aperti', style: const TextStyle(fontFamily: 'AffinitySans')), selected: _filtri.contains('aperti'), onSelected: (v) => _filtro('aperti', v)),
        FilterChip(label: const Text('Con posti liberi', style: const TextStyle(fontFamily: 'AffinitySans')), selected: _filtri.contains('posti'), onSelected: (v) => _filtro('posti', v)),
        FilterChip(label: const Text('Livello 5+', style: const TextStyle(fontFamily: 'AffinitySans')), selected: _filtri.contains('livello'), onSelected: (v) => _filtro('livello', v)),
      ]),
      _titolo(_risultati == null ? 'Classifica dei club' : 'Risultati'),
      for (final (i, x) in lista.take(50).indexed)
        InkWell(
          onTap: c != null ? null : () => _fai('club-entra', {'nome': x['nome']}).then((j) {
            if (j?['richiesta'] == true && mounted) _avviso(context, 'Richiesta mandata: aspetta che il capo ti accetti');
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(width: 28, child: Text('${i + 1}', style: serif(15, color: kOroChiaro))),
              Stemma(dati: x['stemma'] as Map?, dimensione: 34),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${x['nome']} [${x['sigla'] ?? ''}]', style: TextStyle(color: x['nome'] == c?['nome'] ? kCiano : kTesto, fontWeight: FontWeight.w700)),
                  Text('liv. ${x['livello'] ?? 1} · ${nomiLeghe[((x['lega'] as num?) ?? 0).toInt().clamp(0, 3)]} · ${x['membri']}/30${x['aperto'] == false ? ' · su richiesta' : ''}',
                      style: const TextStyle(color: kSmorto, fontSize: 11.5)),
                ]),
              ),
              Text('${x['punti']} pt', style: const TextStyle(color: kOro)),
              if (c == null) const Icon(Icons.login, color: kOroChiaro, size: 18),
            ]),
          ),
        ),
    ];
  }

  final _filtri = <String>{};
  void _filtro(String f, bool v) {
    setState(() => v ? _filtri.add(f) : _filtri.remove(f));
    _cercaClub();
  }

  Future<void> _cercaClub() async {
    if (_cerca.text.trim().isEmpty && _filtri.isEmpty) return setState(() => _risultati = null);
    final (j, e) = await g.account.acc('club-cerca',
        {'testo': _cerca.text.trim(), 'aperti': _filtri.contains('aperti'), 'posti': _filtri.contains('posti'), if (_filtri.contains('livello')) 'livello': 5});
    if (!mounted || e != null) return;
    setState(() => _risultati = [for (final x in j!['risultati'] as List? ?? const []) Map<String, dynamic>.from(x as Map)]);
  }

  // ---------------------------------------------------------------- senza club
  List<Widget> _senzaClub() {
    final inviti = [for (final x in _d?['inviti'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return [
      if (inviti.isNotEmpty) ...[
        _titolo('Inviti'),
        for (final x in inviti)
          Row(children: [
            Expanded(child: Text('«${x['club']}» (da @${x['da']})', style: const TextStyle(color: kTesto))),
            TextButton(onPressed: () => _fai('club-entra', {'nome': x['club']}), child: const Text('Entra', style: TextStyle(color: Color(0xFF7BE0A0)))),
            TextButton(onPressed: () => _fai('club-inviti-rifiuta', {'nome': x['club']}), child: const Text('No', style: TextStyle(color: kSmorto))),
          ]),
      ],
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: kViola),
          image: immagineNebulosa(),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Fonda il tuo club', style: serif(24, spacing: .02)),
          const SizedBox(height: 4),
          Text(
              'Fino a 30 giocatori: obiettivi di squadra, missioni, guerre, leghe e premi ogni settimana.${_d?['primoIngresso'] == true ? ' Il primo club che fondi o in cui entri ti regala 50 monete.' : ''}',
              style: const TextStyle(color: kSmorto, height: 1.35)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              flex: 3,
              child: TextField(
                  controller: _nome,
                  maxLength: 24,
                  style: const TextStyle(color: kTesto),
                  decoration: InputDecoration(counterText: '', hintText: 'Nome del club', filled: true, fillColor: const Color(0xFF15122C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                  controller: _sigla,
                  maxLength: 4,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(color: kTesto),
                  decoration: InputDecoration(counterText: '', hintText: 'Sigla', filled: true, fillColor: const Color(0xFF15122C), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)))),
            ),
          ]),
          const SizedBox(height: 8),
          PulsanteOro('Fonda', altezza: 46, dimensione: 15, onTap: () async {
            if (await _fai('club-crea', {'nome': _nome.text.trim(), 'sigla': _sigla.text.trim()}) != null) {
              _nome.clear();
              _sigla.clear();
            }
          }),
        ]),
      ),
      ..._sezioneClassifica(null),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final sezioni = [
      ('Oggi', Icons.today_outlined),
      ('Membri', Icons.groups_outlined),
      ('Attività', Icons.diversity_3_outlined),
      ('Negozio', Icons.storefront_outlined),
      ('Classifica', Icons.leaderboard_outlined),
      if (_staff) ('Gestione', Icons.tune),
    ];
    final s = _sezione.clamp(0, sezioni.length - 1);
    return Scaffold(
      body: Cosmo(scena: 'cittadella', lettura: true,
        intensitaNebulosa: .43,
        accento: kCiano,
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Club'),
            if (_occupato) const LinearProgressIndicator(minHeight: 2, color: kOro, backgroundColor: Colors.transparent),
            if (c != null)
              SizedBox(
                height: 20 + MediaQuery.textScalerOf(context).scale(38),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: sezioni.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final (titolo, icona) = sezioni[i];
                    final selezionata = s == i;
                    return Center(
                      child: ChoiceChip(
                        avatar: Icon(icona, size: 18, color: selezionata ? kInchiostro : kCiano),
                        label: Text(titolo, style: const TextStyle(fontFamily: 'AffinitySans')),
                        selected: selezionata,
                        showCheckmark: false,
                        selectedColor: kOro,
                        labelStyle: TextStyle(color: selezionata ? kInchiostro : kTesto, fontWeight: FontWeight.w700),
                        backgroundColor: const Color(0xFF362762),
                        side: BorderSide(color: selezionata ? kOroChiaro : kViola.withValues(alpha: .7)),
                        onSelected: (_) => setState(() => _sezione = i),
                      ),
                    );
                  },
                ),
              ),
            Expanded(
              child: widget.prova == null && !g.account.registrato
                  ? InvitoAccount(g, 'Accedi per trovare un club, crearne uno o raggiungere i tuoi compagni.')
                  : _d == null
                  ? Center(child: _errore != null ? ErroreCaricamento(_errore!, riprova: _carica) : const CircularProgressIndicator(color: kOro))
                  : ApparizioneCosmica(
                      key: ValueKey((c != null, s)),
                      child: RefreshIndicator(
                        onRefresh: _carica,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
                          children: [
                            if (_errore != null) ErroreCaricamento(_errore!, riprova: _carica),
                            if (c == null)
                              ..._riquadri(_senzaClub())
                            else ...[
                              if (s == 0) _intestazioneClub(c),
                              if (s != 0) Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: TitoloIllustrato(sezioni[s].$1, arte: switch (sezioni[s].$1) {
                                  'Membri' => 'lanterne', 'Negozio' => 'emporio',
                                  'Classifica' => 'trofei', 'Gestione' => 'neurale',
                                  _ => 'cittadella',
                                })),
                              ..._riquadri(switch (sezioni[s].$1) {
                                'Membri' => _sezioneMembri(c),
                                'Attività' => [..._sezioneAttivita(c), ..._sezioneInsieme(c)],
                                'Negozio' => _sezioneNegozio(c),
                                'Classifica' => _sezioneClassifica(c),
                                'Gestione' => _sezioneGestione(c),
                                _ => _sezioneClub(c),
                              }),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _TitoloClub extends StatelessWidget {
  final String titolo;
  final Widget? destra;
  const _TitoloClub(this.titolo, {this.destra});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 5, bottom: 8),
    child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Icon(switch (titolo) {
        'Enigma del club' => Icons.extension_rounded,
        'Atlante settimanale' => Icons.auto_awesome_rounded,
        'Costellazione del club' => Icons.hub_rounded,
        'Obiettivo della settimana' => Icons.flag_rounded,
        _ => Icons.shield_moon_rounded,
      }, color: kCiano, size: 19),
      Text(titolo, style: serif(19, spacing: .03)),
      if (destra != null) destra!,
    ]),
  );
}

/// Le parole trovate dal club questa settimana, come stelle collegate in una costellazione.
class _Costellazione extends StatelessWidget {
  final List<Map<String, dynamic>> stelle;
  const _Costellazione({required this.stelle});
  @override
  Widget build(BuildContext context) {
    if (stelle.isEmpty) {
      return const Text('Ogni parola trovata dai membri questa settimana accende una stella qui.', style: TextStyle(color: kSmorto, fontSize: 12.5));
    }
    final parole = [for (final stella in stelle) stella['p'].toString()];
    final membri = {for (final stella in stelle) if ((stella['n'] ?? '').toString().isNotEmpty) stella['n'].toString().toLowerCase()};
    final recenti = parole.reversed.take(8).join(', ');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.only(bottom: 8),
        child: Text('${stelle.length} stelle accese${membri.isEmpty ? "" : " · ${membri.length} contributori"}',
          style: const TextStyle(color: kOroChiaro))),
      Semantics(
        label: 'Costellazione del club. Ultime parole trovate: $recenti',
        child: Container(
          height: 200,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            image: DecorationImage(image: AssetImage(kImgArte('cittadella')), fit: BoxFit.cover,
              colorFilter: const ColorFilter.mode(Color(0xBF15132D), BlendMode.srcATop)),
            border: Border.all(color: kViola.withValues(alpha: .7)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: LayoutBuilder(builder: (context, box) {
              final size = Size(box.maxWidth, box.maxHeight);
              final punti = _PittoreCostellazione.posizioni(parole, size);
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (gesto) {
                  var distanza = 24.0;
                  int? scelto;
                  for (var i = 0; i < punti.length; i++) {
                    final d = (punti[i] - gesto.localPosition).distance;
                    if (d <= distanza) { distanza = d; scelto = i; }
                  }
                  if (scelto != null) _dettaglio(context, stelle[scelto]);
                },
                child: CustomPaint(size: size, painter: _PittoreCostellazione(parole)),
              );
            }),
          ),
        ),
      ),
      TextButton.icon(
        icon: const Icon(Icons.list_alt),
        label: const Text('Contributi dei membri'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (context) => FractionallySizedBox(
            heightFactor: .72,
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text('Contributi dei membri', style: serif(21)),
                for (final stella in stelle.reversed)
                  ListTile(
                    leading: const Icon(Icons.star, color: kOro),
                    title: Text(stella['p'].toString()),
                    subtitle: stella['n'] == null ? null : Text('@${stella['n']}'),
                    onTap: () => _dettaglio(context, stella),
                  ),
              ],
            ),
          ),
        ),
      ),
    ]);
  }

  void _dettaglio(BuildContext context, Map<String, dynamic> stella) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(stella['p'].toString(), style: serif(22)),
        content: Text(stella['n'] == null ? 'Autore non disponibile.' : 'Stella accesa da @${stella['n']}'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Chiudi'))],
      ),
    );
  }
}

class _PittoreCostellazione extends CustomPainter {
  final List<String> parole;
  _PittoreCostellazione(this.parole);
  static List<Offset> posizioni(List<String> parole, Size size) {
    final punti = <Offset>[];
    for (final (indice, parola) in parole.indexed) {
      var h = indice + 1;
      for (final ch in parola.codeUnits) {
        h = (h * 131 + ch) & 0x7fffffff;
      }
      punti.add(Offset(14 + (h % 1000) / 1000 * (size.width - 28), 14 + ((h ~/ 1000) % 1000) / 1000 * (size.height - 28)));
    }
    return punti;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final punti = posizioni(parole, size);
    final linea = Paint()
      ..color = const Color(0xA671E1F4)
      ..strokeWidth = 1.2;
    for (var i = 1; i < punti.length; i++) {
      if ((punti[i] - punti[i - 1]).distance < size.width * .45) canvas.drawLine(punti[i - 1], punti[i], linea);
    }
    final testo = TextPainter(textDirection: TextDirection.ltr, maxLines: 1, ellipsis: '…');
    final etichette = <Rect>[];
    for (var i = punti.length - 1; i >= 0; i--) {
      final recente = i >= punti.length - 8;
      canvas.drawCircle(
        punti[i],
        recente ? 7 : 4,
        Paint()..color = recente ? const Color(0x88E9C88D) : const Color(0x3371E1F4)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(punti[i], recente ? 2.6 : 1.8, Paint()..color = recente ? const Color(0xFFF3DFA6) : Colors.white70);
      if (recente) {
        testo.text = TextSpan(text: parole[i], style: const TextStyle(
          color: kTesto, fontSize: 12, fontWeight: FontWeight.w700,
          shadows: [Shadow(color: kInchiostro, blurRadius: 5)],
        ));
        testo.layout(maxWidth: math.min(100.0, size.width * .42));
        final posizione = Offset(
          (punti[i].dx + 5).clamp(0, math.max(0, size.width - testo.width - 4)).toDouble(),
          (punti[i].dy - testo.height - 2).clamp(0, math.max(0, size.height - testo.height)).toDouble(),
        );
        final area = posizione & testo.size;
        if (etichette.any(area.inflate(2).overlaps)) continue;
        etichette.add(area);
        testo.paint(canvas, posizione);
      }
    }
    testo.dispose();
  }

  @override
  bool shouldRepaint(covariant _PittoreCostellazione o) => !listEquals(o.parole, parole);
}

/// Statistiche: i punti del club giorno per giorno della settimana.
class _Grafico extends StatelessWidget {
  final Map<String, dynamic> giorni;
  const _Grafico({required this.giorni});
  @override
  Widget build(BuildContext context) {
    final oggi = DateTime.now();
    final lunedi = DateTime(oggi.year, oggi.month, oggi.day).subtract(Duration(days: oggi.weekday - 1));
    const nomi = ['L', 'M', 'M', 'G', 'V', 'S', 'D'];
    final valori = [for (var i = 0; i < 7; i++) (giorni[Progressi.giorno(lunedi.add(Duration(days: i)))] as num? ?? 0).toInt()];
    final massimo = math.max(1, valori.reduce(math.max));
    return SizedBox(
      height: 120,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text(valori[i] > 0 ? '${valori[i]}' : '', style: const TextStyle(color: kSmorto, fontSize: 10)),
              const SizedBox(height: 2),
              Container(
                height: 80 * valori[i] / massimo + 2,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: i == oggi.weekday - 1 ? kOro : const Color(0xFF6E5DB0)),
              ),
              const SizedBox(height: 4),
              Text(nomi[i], style: const TextStyle(color: kSmorto, fontSize: 11)),
            ]),
          ),
      ]),
    );
  }
}

class _SettimanaClub extends StatelessWidget {
  final Map figura;
  const _SettimanaClub(this.figura);
  @override
  Widget build(BuildContext context) {
    final giorni=figura['giorni'] as Map? ?? {};
    final obiettivo=(figura['obiettivo'] as num?)?.toInt() ?? 5;
    final membri={for(final lista in giorni.values.whereType<List>()) ...lista.map((n)=>'@$n')};
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('${figura['nome']} · settimana ${figura['settimana']}',style:serif(20)),
      FiguraAtlante(identita:figura['nome'].toString(),accese:List.generate(obiettivo,(i)=>i<giorni.length)),
      Text(giorni.length>=obiettivo?'Figura completata':'${giorni.length} di $obiettivo giorni. Risolvete l’enigma del club in cinque giorni diversi.'),
      if(membri.isNotEmpty) Text(membri.join(' · '),style:const TextStyle(color:kOroChiaro)),
    ]);
  }
}
