import 'benvenuto.dart' show InvitoAccount;
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/collezione.dart' show kImgEmblema;
import 'negozio.dart' show Intestazione;

void _avviso(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

String _quando(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  final m = DateTime.now().difference(d).inMinutes;
  if (m < 2) return 'adesso';
  if (m < 60) return '$m min fa';
  if (m < 60 * 24) return '${m ~/ 60} h fa';
  return '${m ~/ (60 * 24)} g fa';
}

// ================================================================ idea 1: profilo pubblico (+ idea 11: regala monete)

class SchermataProfiloPubblico extends StatefulWidget {
  final Gioco gioco;
  final String nick;
  final String? rivale;
  final Map<String, dynamic>? prova;
  const SchermataProfiloPubblico({super.key, required this.gioco, required this.nick, this.rivale, this.prova});
  @override
  State<SchermataProfiloPubblico> createState() => _SchermataProfiloPubblicoState();
}

class _SchermataProfiloPubblicoState extends State<SchermataProfiloPubblico> {
  Map<String, dynamic>? _d;
  String? _errore;

  @override
  void initState() {
    super.initState();
    if (widget.prova != null) {
      _d = widget.prova;
    } else {
      _carica();
    }
  }

  Future<void> _carica() async {
    final (j, e) = await widget.gioco.account.acc('profilo-pubblico', {'nick': widget.nick, if (widget.rivale != null) 'rivale':widget.rivale});
    if (mounted) {
      setState(() {
        _d = j;
        _errore = e;
      });
    }
  }

  Future<void> _regala() async {
    final pr = widget.gioco.progressi;
    final quante = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        title: Text('Regala monete a @${widget.nick}', style: serif(19)),
        content: Text('Ne hai ${pr.monete}. Fino a 300 al giorno.', style: const TextStyle(color: kSmorto)),
        actions: [
          for (final n in [20, 50, 100])
            TextButton(
              onPressed: pr.monete >= n ? () => Navigator.pop(c, n) : null,
              child: Text('$n 🪙', style: TextStyle(color: pr.monete >= n ? kOroChiaro : kSmorto, fontSize: 16)),
            ),
        ],
      ),
    );
    if (quante == null) return;
    final (_, e) = await widget.gioco.account.acc('regala-monete', {'nick': widget.nick, 'monete': quante});
    if (!mounted) return;
    if (e != null) {
      _avviso(context, e);
      return;
    }
    pr.monete -= quante;
    await pr.salva();
    if (!mounted) return;
    _avviso(context, '🎁 $quante monete inviate a @${widget.nick}');
    setState(() {});
  }

  Widget _dato(String v, String t) => Expanded(
        child: Column(children: [
          Text(v, style: serif(21, color: kOro)),
          Text(t, textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, fontSize: 11.5)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      body: Cosmo(scena: 'lanterne', 
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: widget.gioco, titolo: '@${d?['nick'] ?? widget.nick}'),
            Expanded(
              child: d == null
                  ? Center(
                      child: _errore != null
                          ? ErroreCaricamento(_errore!, riprova: _carica)
                          : const CircularProgressIndicator(color: kOro))
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
                      Center(
                        child: AvatarCornice(
                            cornice: (d['cornice'] ?? '').toString().isEmpty ? 'nessuna' : d['cornice'].toString(),
                            ritratto: d['simulato']==true ? ritrattoRivale(d['id'].toString()) : (d['ritratto'] ?? '').toString().isEmpty ? 'avatar' : d['ritratto'].toString(),
                            dimensione: 110),
                      ),
                      const SizedBox(height: 8),
                      Center(child: Text('@${d['nick']}', style: serif(26))),
                      if ((d['titolo'] ?? '').toString().isNotEmpty)
                        Center(child: Text(d['titolo'].toString(), style: const TextStyle(color: kOroChiaro, fontStyle: FontStyle.italic))),
                      const SizedBox(height: 6),
                      if (d['simulato'] == true) ...[
                        Center(child: Text(d['nome'].toString(),style:serif(20,color:kOroChiaro))),
                        Text(d['bio'].toString(),textAlign:TextAlign.center,style:const TextStyle(color:kSmorto)),
                      ] else
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Image.asset(kImgEmblema((d['gradoIndice'] as num? ?? 0).toInt()), height: 34),
                        const SizedBox(width: 6),
                        Text(Progressi.gradi[(d['gradoIndice'] as num? ?? 0).toInt().clamp(0, Progressi.gradi.length - 1)].$2,
                            style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                      ]),
                      if ((d['club'] ?? '').toString().isNotEmpty)
                        Center(child: Text('🛡 Club «${d['club']}»', style: const TextStyle(color: kCiano))),
                      const SizedBox(height: 14),
                      Pannello(
                        child: Column(children: [
                          if (d['simulato']==true) ...[
                            Row(children:[_dato("${d['duello']}",'Elo duelli'),_dato("${d['vittorie']}",'vittorie'),_dato("${d['pareggi']}",'pareggi')]),
                            const SizedBox(height:12),
                            Row(children:[_dato("${d['partiteCircuito']}",'duelli nel circuito'),_dato("${d['partiteControGiocatori']}",'duelli con giocatori'),_dato("${d['puntiCircuito']}",'punti circuito')]),
                          ] else ...[
                          Row(children: [
                            _dato('${d['livello']}', 'livello'),
                            _dato('${d['elo']}', 'livello onesto'),
                            _dato('${d['duello']}', 'Elo duelli'),
                          ]),
                          const SizedBox(height: 12),
                          Row(children: [
                            _dato('${d['partite']}', 'partite'),
                            _dato('${d['vittorie']}', 'vittorie'),
                            _dato('${d['serie']}', 'serie record'),
                          ]),
                          const SizedBox(height: 12),
                          Row(children: [
                            _dato('${d['settimana']}', 'punti settimana'),
                            _dato('${d['mese']}', 'punti stagione'),
                            _dato(_quando((d['ultimo'] ?? '').toString()), 'ultima partita'),
                          ]),
                          ],
                        ]),
                      ),
                      const SizedBox(height: 16),
                      if (d['amico'] == true) PulsanteOro('🎁 Regala monete', onTap: _regala),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ================================================================ idea 12: cosa fanno gli amici

class SchermataAttivita extends StatefulWidget {
  final Gioco gioco;
  const SchermataAttivita({super.key, required this.gioco});
  @override
  State<SchermataAttivita> createState() => _SchermataAttivitaState();
}

class _SchermataAttivitaState extends State<SchermataAttivita> {
  List<Map<String, dynamic>>? _l;
  String? _errore;
  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    if (!widget.gioco.account.registrato) return;
    final (j, e) = await widget.gioco.account.acc('attivita-amici');
    if (!mounted) return;
    setState(() {
      _errore = e;
      _l = [for (final x in j?['attivita'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'lanterne', 
          child: SafeArea(
            child: Column(children: [
              Intestazione(gioco: widget.gioco, titolo: 'Cosa fanno gli amici'),
              Expanded(
                child: !widget.gioco.account.registrato
                    ? InvitoAccount(widget.gioco, 'Accedi per seguire le attività dei tuoi amici.')
                    : _l == null
                    ? const Center(child: CircularProgressIndicator(color: kOro))
                    : RefreshIndicator(
                        color: kOro,
                        onRefresh: _carica,
                        child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 20), children: [
                          if (_errore != null) ErroreCaricamento(_errore!, riprova: _carica),
                          if (_l!.isEmpty && _errore == null)
                            const Text('Ancora niente: quando i tuoi amici trovano parole, vincono duelli o entrano in un club, lo vedi qui.',
                                style: TextStyle(color: kSmorto)),
                          for (final x in _l!)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.bolt, color: kOro),
                              title: Text.rich(TextSpan(children: [
                                TextSpan(text: '@${x['nick']} ', style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700)),
                                TextSpan(text: x['testo'].toString(), style: const TextStyle(color: kTesto)),
                              ])),
                              subtitle: Text(_quando(x['t'].toString()), style: const TextStyle(color: kSmorto, fontSize: 12)),
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => SchermataProfiloPubblico(gioco: widget.gioco, nick: x['nick'].toString()))),
                            ),
                        ]),
                      ),
              ),
            ]),
          ),
        ),
      );
}

