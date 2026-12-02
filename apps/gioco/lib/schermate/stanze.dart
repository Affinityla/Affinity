import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'negozio.dart' show Intestazione;
import 'partita.dart';

/// Idee 6 e 7: stanze online. «2 contro 2» (4 giocatori, 3 enigmi, si sommano le squadre)
/// e «Battaglia» (da 3 a 10, 5 enigmi, punti per posizione). 2 minuti a enigma, tutti nello stesso momento.
class SchermataStanze extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic>? prova;

  /// Stanza del club: crea subito una battaglia e la segnala al club, oppure entra in quella col codice.
  final bool perClub;
  final String? codiceIniziale;
  const SchermataStanze({super.key, required this.gioco, this.prova, this.perClub = false, this.codiceIniziale});
  @override
  State<SchermataStanze> createState() => _SchermataStanzeState();
}

class _SchermataStanzeState extends State<SchermataStanze> {
  final _codice = TextEditingController();
  Map<String, dynamic>? _s;
  String? _errore;
  Timer? _t;
  bool _inPartita = false;
  int _roundGiocato = -1;

  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    _s = widget.prova;
    if (widget.prova == null && widget.codiceIniziale != null) {
      _codice.text = widget.codiceIniziale!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _entra());
    } else if (widget.prova == null && widget.perClub) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _crea('battaglia'));
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _codice.dispose();
    // chi lascia la stanza (anche a partita iniziata) esce davvero: i round non lo aspettano più
    if (_s != null && _s!['finito'] != true) g.account.acc('stanza-esci', {'codice': _s!['codice']});
    super.dispose();
  }

  void _segui() {
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 2), (_) => _chiama('stanza-stato'));
  }

  Future<void> _chiama(String rotta, [Map<String, dynamic>? extra]) async {
    final (j, e) = await g.account.acc(rotta, {if (_s != null) 'codice': _s!['codice'], ...?extra});
    if (!mounted) return;
    if (e != null) {
      setState(() => _errore = e);
      return;
    }
    setState(() {
      _errore = null;
      _s = Map<String, dynamic>.from(j!['stanza'] as Map);
    });
    if (_s!['finito'] == true) _t?.cancel();
    _forseGioca();
  }

  Future<void> _crea(String modo) async {
    final base = [...g.catalogo.base.where((e) => !e.parola.contains(' '))]..shuffle(math.Random());
    final ord = base.take(40).toList()
      ..sort((a, b) => Progressi.valoreDifficolta(g.difficoltaDi(a)).compareTo(Progressi.valoreDifficolta(g.difficoltaDi(b))));
    final quanti = modo == 'battaglia' ? 5 : 3;
    // dal più facile al più difficile, presi a intervalli regolari
    final enigmi = [for (var i = 0; i < quanti; i++) ord[(i * (ord.length - 1) / math.max(1, quanti - 1)).round()].id];
    final (j, e) = await g.account.acc('stanza-crea', {'modo': modo, 'enigmi': enigmi});
    if (!mounted) return;
    if (e != null) {
      setState(() => _errore = e);
      return;
    }
    setState(() => _s = Map<String, dynamic>.from(j!['stanza'] as Map));
    if (widget.perClub) g.account.acc('club-stanza', {'codice': _s!['codice']});
    _segui();
  }

  Future<void> _entra() async {
    final c = _codice.text.replaceAll(RegExp(r'\D'), '');
    if (c.length != 5) {
      setState(() => _errore = 'Il codice ha 5 cifre.');
      return;
    }
    final (j, e) = await g.account.acc('stanza-entra', {'codice': c});
    if (!mounted) return;
    if (e != null) {
      setState(() => _errore = e);
      return;
    }
    setState(() => _s = Map<String, dynamic>.from(j!['stanza'] as Map));
    _segui();
  }

  /// Appena il round in corso parte, si apre la partita su quell'enigma.
  Future<void> _forseGioca() async {
    final s = _s!;
    final round = (s['round'] as num).toInt();
    if (_inPartita || s['finito'] == true || round < 0 || round == _roundGiocato || (s['attesa'] as num) > 0) return;
    final e = g.catalogo.tutti.where((x) => x.id == s['enigma']).firstOrNull;
    if (e == null) return;
    _inPartita = true;
    _roundGiocato = round;
    final codice = s['codice'];
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(
        gioco: g,
        enigma: e,
        modo: Modo.classic,
        titolo: '${s['modo'] == '2v2' ? '2 CONTRO 2' : 'BATTAGLIA'} · ${round + 1}/${s['totale']}',
        limite: Duration(seconds: math.max(10, (s['resta'] as num).toInt())),
        sopra: _BarraStanza(gioco: g, codice: codice.toString()),
        onMossa: (p) => g.account.acc('stanza-mossa', {
          'codice': codice,
          'best': p.tentativi.isEmpty ? 0 : p.tentativi.map((t) => t.percentuale).reduce(math.max),
          'risolta': p.risolta,
        }),
        onFine: (p) => g.account.acc('stanza-mossa', {
          'codice': codice,
          'best': p.tentativi.isEmpty ? 0 : p.tentativi.map((t) => t.percentuale).reduce(math.max),
          'risolta': p.risolta,
          if (!p.risolta) 'arreso': true,
        }),
      ),
    ));
    _inPartita = false;
    if (mounted) _chiama('stanza-stato');
  }

  Widget _scelta(String titolo, String testo, IconData icona, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: const Color(0xFF1B1738),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF3F3578))),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: Icon(icona, color: kOro, size: 32),
            title: Text(titolo, style: serif(19)),
            subtitle: Text(testo, style: const TextStyle(color: kSmorto, fontSize: 13, height: 1.3)),
            onTap: onTap,
          ),
        ),
      );

  Widget _inizio() => ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
        _scelta('2 contro 2', 'Quattro giocatori, due squadre, 3 enigmi. Vince la squadra che somma di più. +40 monete a chi vince.', Icons.groups_2_outlined,
            () => _crea('2v2')),
        _scelta('Battaglia', 'Da 3 a 10 giocatori, 5 enigmi. Punti per posizione a ogni enigma. 60/40/20 monete al podio.', Icons.military_tech_outlined,
            () => _crea('battaglia')),
        const SizedBox(height: 10),
        Text('Hai un codice?', style: serif(18)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _codice,
              keyboardType: TextInputType.number,
              maxLength: 5,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(color: kTesto, fontSize: 20, letterSpacing: 6),
              decoration: InputDecoration(
                counterText: '',
                hintText: '00000',
                filled: true,
                fillColor: const Color(0xFF15122C),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 110, child: PulsanteOro('Entra', altezza: 50, dimensione: 15, onTap: _entra)),
        ]),
      ]);

  Widget _riga(Map g0, {String? destra}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          if (_s!['modo'] == '2v2')
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(shape: BoxShape.circle, color: g0['squadra'] == 'A' ? const Color(0x5571E1F4) : const Color(0x55FF9B9B)),
              child: Text('${g0['squadra']}', style: const TextStyle(color: kTesto, fontWeight: FontWeight.w800)),
            ),
          Expanded(
              child: Text('@${g0['nick']}${g0['io'] == true ? ' (tu)' : ''}${g0['uscito'] == true ? ' · uscito' : ''}',
                  style: TextStyle(color: kTesto, fontWeight: g0['io'] == true ? FontWeight.w800 : FontWeight.w500))),
          if (destra != null) Text(destra, style: const TextStyle(color: kOro, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _stanza() {
    final s = _s!;
    final gioc = [for (final x in s['giocatori'] as List) Map<String, dynamic>.from(x as Map)];
    final round = (s['round'] as num).toInt();
    final esiti = [for (final x in s['esiti'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final ord = [...gioc]..sort((a, b) => (b['punti'] as num).compareTo(a['punti'] as num));
    final due = s['modo'] == '2v2';
    int squadra(String q) => gioc.where((x) => x['squadra'] == q).fold<int>(0, (t, x) => math.max(t, (x['punti'] as num).toInt()));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
      Pannello(
        child: Column(children: [
          Text(due ? '2 contro 2' : 'Battaglia', style: serif(22)),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () => Clipboard.setData(ClipboardData(text: '${s['codice']}')),
            child: Text('Codice ${s['codice']}', style: serif(30, color: kOro, spacing: .3)),
          ),
          Text(
              round < 0
                  ? 'Dai il codice agli altri. ${due ? 'Servono 4 giocatori.' : 'Da 3 a 10 giocatori.'}'
                  : s['finito'] == true
                      ? 'Partita finita'
                      : (s['attesa'] as num) > 0
                          ? 'Enigma ${round + 1} di ${s['totale']} tra ${s['attesa']} s…'
                          : 'Enigma ${round + 1} di ${s['totale']} in corso · ${s['resta']} s',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kSmorto)),
        ]),
      ),
      const SizedBox(height: 12),
      if (s['finito'] == true)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
              due
                  ? (s['vince'] == '-' ? 'Pareggio!' : 'Vince la squadra ${s['vince']}!')
                  : 'Vince @${s['vince']}!',
              textAlign: TextAlign.center,
              style: serif(26, color: kOro)),
        ),
      if (s['finito'] == true && s['motivo'] == 'ritiro')
        const Padding(
          padding: EdgeInsets.only(bottom: 10),
          child: Text('Gli avversari hanno lasciato la partita: la vittoria va a chi è rimasto. Il premio è nella Posta.',
              textAlign: TextAlign.center, style: TextStyle(color: kOroChiaro)),
        ),
      if (due && round >= 0) Text('Squadra A ${squadra('A')}  ·  Squadra B ${squadra('B')}  (enigmi vinti)', textAlign: TextAlign.center, style: const TextStyle(color: kOroChiaro)),
      Text(round < 0 ? 'Nella stanza' : 'Classifica', style: serif(18)),
      for (final x in round < 0 ? gioc : ord)
        _riga(x, destra: round < 0 ? null : (due ? null : '${x['punti']} pt')),
      if (round < 0 && s['ioHost'] == true) ...[
        const SizedBox(height: 14),
        PulsanteOro('Avvia la partita', onTap: () => _chiama('stanza-avvia')),
      ],
      if (round < 0 && s['ioHost'] != true)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text('Aspetta che @${s['host']} avvii la partita.', textAlign: TextAlign.center, style: const TextStyle(color: kSmorto)),
        ),
      if (!_inPartita && round >= 0 && s['finito'] != true && (s['attesa'] as num) == 0 && round == _roundGiocato)
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('Hai finito questo enigma: aspetta gli altri.', textAlign: TextAlign.center, style: TextStyle(color: kSmorto)),
        ),
      for (final e in esiti.reversed) ...[
        const SizedBox(height: 12),
        Text(
            'Enigma ${(e['round'] as num) + 1}${due ? ' · A ${e['A']} – B ${e['B']}${e['vince'] == '-' ? ' · pari' : ' · vince ${e['vince']}'}' : ''}',
            style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700)),
        for (final r in e['righe'] as List)
          Text('@${(r as Map)['nick']}: ${r['valore'] >= 100 ? 'trovata' : '${r['valore']}%'}${due ? '' : ' · +${r['punti']}'}',
              style: const TextStyle(color: kSmorto, fontSize: 13.5)),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'castello', 
          child: SafeArea(
            child: Column(children: [
              Intestazione(gioco: g, titolo: 'Stanze'),
              if (_errore != null) Padding(padding: const EdgeInsets.all(8), child: Text(_errore!, style: const TextStyle(color: kArancio))),
              if (!g.account.registrato && widget.prova == null)
                const Expanded(
                    child: Center(
                        child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Crea un account dal profilo per giocare nelle stanze.', textAlign: TextAlign.center, style: TextStyle(color: kSmorto)),
                )))
              else
                Expanded(child: _s == null ? _inizio() : _stanza()),
            ]),
          ),
        ),
      );
}

/// Sopra la partita: come vanno gli altri nella stanza (aggiornato ogni 3 secondi).
class _BarraStanza extends StatefulWidget {
  final Gioco gioco;
  final String codice;
  const _BarraStanza({required this.gioco, required this.codice});
  @override
  State<_BarraStanza> createState() => _BarraStanzaState();
}

class _BarraStanzaState extends State<_BarraStanza> {
  Timer? _t;
  List<Map<String, dynamic>> _g = [];
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 3), (_) => _leggi());
    _leggi();
  }

  Future<void> _leggi() async {
    final (j, _) = await widget.gioco.account.acc('stanza-stato', {'codice': widget.codice});
    if (!mounted || j == null) return;
    final st = Map<String, dynamic>.from(j['stanza'] as Map);
    setState(() => _g = [for (final x in st['giocatori'] as List) Map<String, dynamic>.from(x as Map)]);
    // la partita è finita mentre giocavo (gli altri sono usciti): lo dico e torno alla stanza
    if (st['finito'] == true && !_chiusa) {
      _chiusa = true;
      _t?.cancel();
      final due = st['modo'] == '2v2';
      final mia = _g.firstWhere((x) => x['io'] == true, orElse: () => const {});
      final vinto = due ? st['vince'] == mia['squadra'] : st['vince'].toString().toLowerCase() == widget.gioco.account.nick.toLowerCase();
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1C1838),
          title: Text(vinto ? 'Hai vinto!' : 'Partita finita', style: serif(22)),
          content: Text(
            st['motivo'] == 'ritiro'
                ? (vinto ? 'Gli avversari hanno lasciato la partita: hai vinto! Il premio è nella Posta.' : 'La partita è finita perché gli altri sono usciti.')
                : (vinto ? 'Hai vinto la partita! Il premio è nella Posta.' : 'La partita è finita.'),
            style: const TextStyle(color: kTesto, height: 1.4),
          ),
          actions: [SizedBox(width: 120, child: PulsanteOro('Continua', altezza: 42, dimensione: 15, onTap: () => Navigator.pop(c)))],
        ),
      );
      if (mounted) Navigator.of(context).maybePop();
    }
  }

  bool _chiusa = false;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _g.isEmpty
      ? const SizedBox.shrink()
      : SizedBox(
          height: 30,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final x in _g.where((x) => x['io'] != true))
              Container(
                margin: const EdgeInsets.only(right: 6, top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: x['squadra'] == 'B' ? const Color(0x33FF9B9B) : const Color(0x3371E1F4),
                ),
                child: Text('${x['nick']} ${x['risolta'] == true ? '✓' : '${(x['best'] as num).round()}%'}',
                    style: const TextStyle(color: kTesto, fontSize: 12.5)),
              ),
          ]),
        );
}
