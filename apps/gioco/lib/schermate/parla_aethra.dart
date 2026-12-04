import '../servizi/disponibilita_aethra.dart';
import 'package:flutter/material.dart';
import '../servizi/account.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../versione.dart' show firmaSurrexi;
import '../widget/ritratto_vivo.dart';
import 'benvenuto.dart';

/// Chat compresa in Allusive Plus o utilizzabile con un pass Surrexi.
class SchermataParlaAethra extends StatefulWidget {
  final Gioco gioco;
  const SchermataParlaAethra({super.key, required this.gioco});
  @override
  State<SchermataParlaAethra> createState() => _SchermataParlaAethraState();
}

class _SchermataParlaAethraState extends State<SchermataParlaAethra> {
  Map<String, dynamic>? _stato;
  String? _errore;
  bool _occupato = false;
  final _chat = <Map<String, String>>[];
  final _testo = TextEditingController();
  final _scorri = ScrollController();

  Account get _account => widget.gioco.account;

  @override
  void initState() {
    super.initState();
    if (aethraDisponibile) _carica();
  }

  @override
  void dispose() {
    _testo.dispose();
    _scorri.dispose();
    super.dispose();
  }

  Future<void> _carica() async {
    if (!_account.registrato) {
      setState(() => _errore = 'Accedi al profilo per parlare con Surrexi.');
      return;
    }
    final (j, e) = await _account.acc('aethra-stato');
    if (!mounted) return;
    setState(() {
      _errore = e;
      if (j != null) _stato = j;
    });
    if (j != null) _account.applicaSaldo(j['saldo']);
  }

  void _avvisa(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(testoDellaGuida(t))));

  Future<void> _compra(String id, Map o) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF211A45),
        title: Text(testoDellaGuida(o['nome'].toString()), style: serif(20)),
        content: Text('Costo: ${o['monete']} monete.', style: const TextStyle(color: kTesto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Conferma', style: TextStyle(color: kOroChiaro))),
        ],
      ),
    );
    if (si != true || !mounted) return;
    setState(() => _occupato = true);
    final (j, e) = await _account.acc('aethra-acquista', {'offerta': id, 'chiave': Account.nuovaChiave()});
    if (!mounted) return;
    setState(() => _occupato = false);
    if (j != null) _account.applicaSaldo(j['saldo']);
    _avvisa(e ?? 'Fatto: ${o['nome']}.');
    _carica();
  }

  Future<void> _manda() async {
    final t = _testo.text.trim();
    if (t.isEmpty || _occupato) return;
    setState(() {
      _occupato = true;
      _chat.add({'role': 'user', 'content': t});
      _testo.clear();
    });
    _giu();
    final (j, e) = await _account.richiestaLibera('/api/aethra-gioco/parla', {
      'chiave': Account.nuovaChiave(),
      'messaggi': [
        for (final m in (_chat.length > 12 ? _chat.sublist(_chat.length - 12) : _chat))
          if (m['pronta'] == null) {'role': m['role'], 'content': m['content']}
      ],
    });
    if (!mounted) return;
    setState(() {
      _occupato = false;
      if (j != null && j['risposta'] != null) {
        _chat.add({'role': 'assistant', 'content': testoDellaGuida(j['risposta'].toString()), if (j['pronta'] == true) 'pronta': '1'});
        final a = j['accesso'];
        if (a is Map && _stato != null) _stato = {..._stato!, ...Map<String, dynamic>.from(a)};
      } else {
        _chat.removeLast();
        _testo.text = t;
        _avvisa(e ?? 'Surrexi ora non risponde.');
      }
    });
    _giu();
    if (j == null && _stato?['inclusoInPlus'] == true) await _carica();
  }

  void _giu() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scorri.hasClients) _scorri.animateTo(_scorri.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  Widget _offerte() {
    final s = _stato!;
    final offerte = Map<String, dynamic>.from(s['offerte'] as Map? ?? const {});
    final pass = s['passAttivo'] == true;
    final incluso = s['inclusoInPlus'] == true;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Pannello(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.auto_awesome, color: kCiano, size: 30),
          const SizedBox(width: 10),
          Expanded(child: Text('Parla con Surrexi', style: serif(22))),
        ]),
        const SizedBox(height: 8),
        Text(
            incluso
                ? 'Surrexi è inclusa in Allusive Plus. ${_quotaPlus(s)}. La quota si rinnova a mezzanotte, ora italiana.'
                : pass
                ? 'Hai il pass di questa stagione. Messaggi: ${s['crediti']}${s['senzaLimitiFino'] != null ? ' · senza limiti fino al ${s['senzaLimitiFino'].toString().substring(0, 10)}' : ''}.'
                : 'Per parlare con Surrexi serve il pass Surrexi di questa stagione (stagione ${s['stagione']}, fino al ${s['fineStagione'].toString().substring(0, 10)}).',
            style: const TextStyle(color: kTesto, height: 1.4)),
        if (!incluso && s['scritture'] == false)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Gli acquisti con le monete si attivano a breve. I regali dell\'admin funzionano già.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
          ),
      ])),
      const SizedBox(height: 12),
      for (final e in offerte.entries)
        if (!incluso && ((e.value as Map)['tipo'] == 'pass' ? !pass : pass))
          Card(
            color: const Color(0xFF1B1538),
            child: ListTile(
              leading: Icon((e.value as Map)['tipo'] == 'pass' ? Icons.workspace_premium_outlined : (e.value as Map)['tipo'] == 'tempo' ? Icons.timer_outlined : Icons.chat_bubble_outline,
                  color: kOro),
              title: Text(testoDellaGuida((e.value as Map)['nome'].toString()), style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
              trailing: Text('${(e.value as Map)['monete']} 🪙', style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w800)),
              onTap: _occupato || s['scritture'] == false ? null : () => _compra(e.key, e.value as Map),
            ),
          ),
      if (s['puoParlare'] == true) ...[
        const SizedBox(height: 10),
        PulsanteOro('Torna alla chat', onTap: () => setState(() => _vediOfferte = false)),
      ],
    ]);
  }

  String _quotaPlus(Map<String, dynamic> stato) {
    final tetto = stato['tettoGiorno'];
    final rimasti = stato['rimastiOggi'];
    if (rimasti is! int || tetto is! int) return 'Inclusa in Plus';
    return '$rimasti di $tetto rimasti oggi';
  }

  bool _vediOfferte = false;

  @override
  Widget build(BuildContext context) {
    if (!aethraDisponibile) {
      return Scaffold(body: Cosmo(scena: 'osservatorio', child: SafeArea(
        child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Column(children: [
            const SizedBox(height: 200, child: RitrattoVivo(id: 'aehtra')),
            Pannello(opaco: true, child: Column(children: [
              Text('Surrexi è in viaggio', textAlign: TextAlign.center, style: serif(30)),
              const SizedBox(height: 4),
              const Text(firmaSurrexi, textAlign: TextAlign.center, style: TextStyle(color: kOroChiaro)),
              const SizedBox(height: 12),
              const Text(messaggioViaggioAethra, textAlign: TextAlign.center,
                style: TextStyle(color: kTesto, fontSize: 17, height: 1.45)),
              const SizedBox(height: 18),
              PulsanteOro('Continua a giocare', onTap: () => Navigator.maybePop(context)),
            ])),
          ])),
        )),
      )));
    }
    final s = _stato;
    final parla = s != null && s['puoParlare'] == true && !_vediOfferte;
    return Scaffold(
      backgroundColor: kInchiostro,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        flexibleSpace: Image.asset(kImgArte('osservatorio'), fit: BoxFit.cover, color: const Color(0xB814122D), colorBlendMode: BlendMode.srcATop),
        title: Text(firmaSurrexi, style: serif(22)),
        actions: [
          if (parla)
            TextButton(
              onPressed: () => setState(() => _vediOfferte = true),
              child: Text(s['inclusoInPlus'] == true ? _quotaPlus(s)
                  : s['senzaLimitiFino'] != null ? 'Senza limiti' : '${s['crediti']} messaggi', style: const TextStyle(color: kOroChiaro)),
            ),
        ],
      ),
      body: Cosmo(scena: 'osservatorio', child: s == null
          ? Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(height: 180, child: RitrattoVivo(id: 'aehtra')),
                Pannello(opaco: true, child: Column(children: [
                  Text('Parla con Surrexi', textAlign: TextAlign.center, style: serif(27)),
                  const SizedBox(height: 8),
                  if (_errore == null) const CircularProgressIndicator(color: kOro)
                  else ...[
                    Text(testoDellaGuida(_errore!), textAlign: TextAlign.center, style: const TextStyle(color: kTesto)),
                    const SizedBox(height: 14),
                    if (_account.registrato)
                      PulsanteOro('Riprova', onTap: _carica)
                    else
                      PulsanteOro('Accedi o crea un account', onTap: () async {
                        await Navigator.of(context).push(rottaBenvenuto(widget.gioco));
                        if (mounted) await _carica();
                      }),
                  ],
                ])),
              ])))
          : !parla
              ? _offerte()
              : Column(children: [
                  Expanded(
                    child: ListView(controller: _scorri, padding: const EdgeInsets.all(14), children: [
                      if (_chat.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('Chiedi a Surrexi quello che vuoi: parole, curiosità, consigli sul gioco. Non ti dirà le soluzioni degli enigmi.',
                              textAlign: TextAlign.center, style: TextStyle(color: kSmorto, height: 1.4)),
                        ),
                      for (final m in _chat)
                        Align(
                          alignment: m['role'] == 'user' ? Alignment.centerLeft : Alignment.centerRight,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
                            decoration: BoxDecoration(
                              color: m['role'] == 'user' ? const Color(0xFF3A2C6E) : const Color(0xFF172A3E),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: m['role'] == 'user' ? kBordoOro : kCiano.withValues(alpha: .5)),
                            ),
                            child: Text(m['content'] ?? '',
                                style: TextStyle(color: m['pronta'] != null ? kSmorto : kTesto, height: 1.35, fontStyle: m['pronta'] != null ? FontStyle.italic : FontStyle.normal)),
                          ),
                        ),
                      if (_occupato) const Align(alignment: Alignment.centerRight, child: Text('Surrexi sta scrivendo…', style: TextStyle(color: kSmorto))),
                    ]),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                      child: Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _testo,
                            minLines: 1,
                            maxLines: 4,
                            maxLength: 1500,
                            style: const TextStyle(color: kTesto),
                            decoration: const InputDecoration(hintText: 'Scrivi a Surrexi…', hintStyle: TextStyle(color: kSmorto), counterText: ''),
                          ),
                        ),
                        IconButton(onPressed: _occupato ? null : _manda, icon: const Icon(Icons.send_rounded, color: kOro)),
                      ]),
                    ),
                  ),
                ])),
    );
  }
}
