import 'benvenuto.dart' show InvitoAccount;
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'sociale.dart';
import 'rivali.dart';
import 'negozio.dart' show Intestazione;
import 'partita.dart';
import 'tornei_online.dart';

// ---------------------------------------------------------------- idee 13 e 5: classifica globale e tra amici

class SchermataClassifica extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic>? prova;
  const SchermataClassifica({super.key, required this.gioco, this.prova});
  @override
  State<SchermataClassifica> createState() => _SchermataClassificaState();
}

class _SchermataClassificaState extends State<SchermataClassifica> {
  String _tipo = 'duelli', _ambito = 'tutti';
  Map<String, dynamic>? _d;
  String? _errore;
  bool _carica = true;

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
    if (_tipo == 'rivali') return;
    final tipo = _tipo, ambito = _ambito;
    if (widget.prova != null) {
      setState(() {
        _d = widget.prova;
        _carica = false;
      });
      return;
    }
    final (j, e) = await widget.gioco.account.acc('classifica', {'tipo': _tipo, 'ambito': _ambito});
    if (!mounted || tipo != _tipo || ambito != _ambito) return;
    setState(() {
      _carica = false;
      _errore = e;
      _d = j;
    });
  }

  Widget _scelta(String valore, String testo, String attuale, void Function(String) cambia) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(testo, style: const TextStyle(fontFamily: 'AffinitySans')),
          selected: attuale == valore,
          selectedColor: kOro,
          showCheckmark: false,
          backgroundColor: const Color(0xFF1B1738),
          side: const BorderSide(color: Color(0xFF4E4392)),
          labelStyle: TextStyle(color: attuale == valore ? const Color(0xFF21132A) : kTesto, fontWeight: FontWeight.w600),
          onSelected: (_) {
            cambia(valore);
            _aggiorna();
          },
        ),
      );

  String _valore(num v) => switch (_tipo) { 'livello' || 'duelli' => '${v.round()}', _ => '${v.round()} pt' };

  @override
  Widget build(BuildContext context) {
    final g = widget.gioco;
    final lista = [for (final x in _d?['classifica'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    final mia = _d?['mia'] as Map?;
    return Scaffold(
      body: Cosmo(scena: 'anfiteatro', 
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Classifica'),
            SizedBox(
              height: 46,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                _scelta('livello', 'Abilità enigmi', _tipo, (v) => _tipo = v),
                _scelta('settimana', 'Settimana', _tipo, (v) => _tipo = v),
                _scelta('mese', 'Stagione (mese)', _tipo, (v) => _tipo = v),
                _scelta('duelli', 'Classificata 1v1', _tipo, (v) => _tipo = v),
                _scelta('rivali', 'Circuito dei rivali', _tipo, (v) => _tipo = v),
              ]),
            ),
            if (_tipo != 'rivali') SizedBox(
              height: 46,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                _scelta('tutti', '🌍 Tutti', _ambito, (v) => _ambito = v),
                _scelta('amici', '👥 Amici', _ambito, (v) => _ambito = v),
              ]),
            ),
            if (_tipo == 'mese')
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text('Stagione: a fine mese 1° posto 1000 monete e titolo «Campione», dal 2° al 10° 400 e «Élite», fino al 100° 100 e «Stella».',
                    style: TextStyle(color: kSmorto, fontSize: 12.5)),
              ),
            if (!g.account.registrato && widget.prova == null)
              Expanded(child: InvitoAccount(g, 'Accedi per vedere la classifica e confrontare i tuoi risultati.'))
            else if (_tipo == 'rivali')
              Expanded(child: RivaliClassica(gioco: g))
            else
              Expanded(
                child: _carica
                    ? const Center(child: CircularProgressIndicator(color: kOro))
                    : _errore != null
                        ? ErroreCaricamento(_errore!, riprova: _aggiorna)
                        : lista.isEmpty
                            ? const Center(
                                child: Text('Ancora nessuno qui: gioca una partita!', style: TextStyle(color: kSmorto)))
                            : RefreshIndicator(
                                color: kOro,
                                onRefresh: _aggiorna,
                                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
                                  if (mia != null)
                                    Pannello(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      child: Row(children: [
                                        Text('Tu: ${mia['pos']}°', style: serif(20)),
                                        const Spacer(),
                                        Text('${_valore(mia['valore'] as num)} · su ${_d!['totale']}',
                                            style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700)),
                                      ]),
                                    ),
                                  for (final x in lista)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: x['io'] == true ? const Color(0x33E9C88D) : const Color(0xFF1B1738),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: x['io'] == true ? kOro : const Color(0xFF3F3578)),
                                      ),
                                      child: Row(children: [
                                        SizedBox(
                                          width: 40,
                                          child: Text(
                                              switch (x['pos']) { 1 => '🥇', 2 => '🥈', 3 => '🥉', _ => '${x['pos']}°' },
                                              style: TextStyle(fontSize: (x['pos'] as num) <= 3 ? 22 : 15, color: kOroChiaro)),
                                        ),
                                        Expanded(
                                            child: GestureDetector(
                                          onTap: x['simulato'] == true ? () => mostraProfiloRivale(context, x) : () => Navigator.of(context).push(
                                              MaterialPageRoute(builder: (_) => SchermataProfiloPubblico(gioco: g, nick: x['nick'].toString()))),
                                          child: Text.rich(TextSpan(children: [
                                            if ((x['sigla'] ?? '').toString().isNotEmpty)
                                              TextSpan(text: '[${x['sigla']}] ', style: const TextStyle(color: kCiano, fontSize: 13, fontWeight: FontWeight.w800)),
                                            TextSpan(text: '@${x['nick']}'),
                                            if (x['simulato']==true) const TextSpan(text: ' · Rivale', style: TextStyle(color: kSmorto, fontSize: 12)),
                                          ]), style: const TextStyle(color: kTesto, fontSize: 16, fontWeight: FontWeight.w600)),
                                        )),
                                        Text(_valore(x['valore'] as num), style: const TextStyle(color: kOro, fontWeight: FontWeight.w700)),
                                      ]),
                                    ),
                                ]),
                              ),
              ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- idea 2: torneo del weekend

class SchermataTorneo extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic>? prova;
  final bool soloParty;
  const SchermataTorneo({super.key, required this.gioco, this.prova, this.soloParty = false});
  @override
  State<SchermataTorneo> createState() => _SchermataTorneoState();
}

class _SchermataTorneoState extends State<SchermataTorneo> {
  Map<String, dynamic>? _d;
  String? _errore;

  Gioco get g => widget.gioco;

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
    if (widget.soloParty || !g.account.registrato) return;
    final (j, e) = await g.account.acc('torneo', {});
    if (!mounted) return;
    setState(() {
      _d = j;
      _errore = e;
    });
  }

  Future<void> _gioca(int i, Enigma e) async {
    final weekend = _d!['weekend'].toString();
    Partita? fatta;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'TORNEO · ${i + 1}/5', onFine: (p) => fatta = p),
    ));
    final p = fatta;
    if (p != null) {
      final (j, errore) = await g.account.acc('torneo-esito', {
        'weekend': weekend, 'enigma': e.id, if (p.risolta) 'parola': p.tentativi.last.parola,
        'indice': i,
        'risolta': p.risolta,
        'indizi': p.indiziUsati,
        'secondi': p.durata.inSeconds,
      });
      if (!mounted) return;
      if (errore != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errore)));
      if (j != null) setState(() => _d = j);
    }
    _aggiorna();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final attivo = d?['attivo'] == true;
    final fatti = {for (final x in (d?['mio'] as Map?)?['fatti'] as List? ?? const []) (x as num).toInt()};
    final enigmi = [for (final id in (d?['enigmi'] as List? ?? const [])) g.catalogo.perId(id.toString())];
    final lista = [for (final x in d?['classifica'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    return Scaffold(
      body: Cosmo(scena: 'anfiteatro', 
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: widget.soloParty ? 'Tornei Party' : 'Tornei'),
            Expanded(
              child: !g.account.registrato && widget.prova == null
                  ? InvitoAccount(g, widget.soloParty ? 'Accedi per creare un torneo privato o entrare con un codice.' : 'Accedi per iscriverti ai tornei e seguire le partite.')
                  : widget.soloParty
                      ? ListView(padding: const EdgeInsets.all(16), children: [TorneiOnline(gioco: g, soloParty: true)])
                      : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
                          TorneiOnline(gioco: g),
                          Text('Torneo del weekend', style: serif(21, color: kOroTitolo)),
                          const SizedBox(height: 8),
                          if (d == null)
                            _errore != null ? ErroreCaricamento(_errore!, riprova: _aggiorna)
                                : const LinearProgressIndicator(semanticsLabel: 'Caricamento del torneo del weekend')
                          else ...[
                            Pannello(
                              child: Column(children: [
                                Image.asset('assets/grafica/coppe/coppa_torneo.webp', height: 90),
                                const SizedBox(height: 6),
                                Text(attivo ? 'Il torneo è aperto!' : 'Il torneo apre sabato', style: serif(21)),
                                const SizedBox(height: 4),
                                Text(
                                    '5 enigmi uguali per tutti, si gioca sabato e domenica. Ogni enigma una volta sola: '
                                    'meno indizi usi, più punti fai. Ai primi 3: ${(d['premi'] as List).join(' · ')} monete e la coppa del torneo.',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: kSmorto, fontSize: 13.5, height: 1.35)),
                                if ((d['mio'] as Map)['punti'] != null && fatti.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text('I tuoi punti: ${(d['mio'] as Map)['punti']}${(d['posizione'] as num? ?? 0) > 0 ? ' · ${d['posizione']}° posto' : ''}',
                                      style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700, fontSize: 15)),
                                ],
                              ]),
                            ),
                            const SizedBox(height: 12),
                            for (var i = 0; i < enigmi.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Material(
                                  color: const Color(0xFF1B1738),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14), side: BorderSide(color: fatti.contains(i) ? kBordoOro : const Color(0xFF3F3578))),
                                  child: ListTile(
                                    enabled: attivo && !fatti.contains(i) && enigmi[i] != null,
                                    leading: Text('${i + 1}', style: serif(22, color: kOro)),
                                    title: Text(fatti.contains(i) && enigmi[i] != null ? enigmi[i]!.parola.toUpperCase() : 'Enigma ${i + 1}',
                                        style: const TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
                                    subtitle: Text(fatti.contains(i) ? 'giocato' : enigmi[i] == null ? 'Questo enigma richiede un catalogo aggiornato' : (attivo ? 'tocca per giocare' : 'apre sabato'),
                                        style: const TextStyle(color: kSmorto)),
                                    trailing: Icon(fatti.contains(i) ? Icons.check_circle : Icons.play_circle_outline,
                                        color: fatti.contains(i) ? const Color(0xFF7BE0A0) : kOroChiaro),
                                    onTap: enigmi[i] == null ? null : () => _gioca(i, enigmi[i]!),
                                  ),
                                ),
                              ),
                            if (lista.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text('Classifica del torneo', style: serif(19)),
                              const SizedBox(height: 8),
                              for (var k = 0; k < lista.length; k++)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(children: [
                                    SizedBox(width: 36, child: Text('${k + 1}°', style: const TextStyle(color: kOroChiaro))),
                                    Expanded(
                                        child: Text('@${lista[k]['nick']}${lista[k]['simulato']==true ? ' · Rivale' : ''}',
                                            style: TextStyle(
                                                color: lista[k]['io'] == true ? kOro : kTesto, fontWeight: FontWeight.w600))),
                                    Text('${lista[k]['punti']} pt · ${lista[k]['fatti']}/5', style: const TextStyle(color: kSmorto)),
                                  ]),
                                ),
                            ],
                          ],
                        ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- idea 14: se nessuno risponde, si gioca contro LOKI

/// Una partita contro LOKI: lui «gioca» in parallelo (la sua percentuale sale col tempo) e trova la parola
/// dopo un tempo che dipende dalla difficoltà. Se la trovi prima tu, vinci 15 monete.
Future<void> giocaControLoki(BuildContext context, Gioco g) async {
  final e = g.enigmaPerTe();
  final caso = math.Random();
  final secondiLoki = 45 + caso.nextInt(40) + (Progressi.valoreDifficolta(g.difficoltaDi(e)) - 1000).clamp(0, 600) ~/ 10;
  var vinta = false;
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => SchermataPartita(
      gioco: g,
      enigma: e,
      modo: Modo.classic,
      titolo: 'DUELLO · LOKI',
      sopra: _BarraLoki(secondi: secondiLoki),
      onFine: (p) {
        if (p.risolta && p.durata.inSeconds < secondiLoki) {
          vinta = true;
          g.progressi.guadagna('duello-loki', 15);
        }
      },
    ),
  ));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(vinta ? 'Hai battuto LOKI: +15 monete!' : 'LOKI ha vinto questa volta. «Ritenta, se hai coraggio.»'),
    backgroundColor: const Color(0xFF241C3A),
  ));
}

class _BarraLoki extends StatefulWidget {
  final int secondi;
  const _BarraLoki({required this.secondi});
  @override
  State<_BarraLoki> createState() => _BarraLokiState();
}

class _BarraLokiState extends State<_BarraLoki> {
  late final Timer _t;
  int _passati = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _passati++);
      if (_passati >= widget.secondi) _t.cancel();
    });
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fatto = _passati >= widget.secondi;
    // curva credibile: sale in fretta all'inizio, poi rallenta prima della parola
    final pct = fatto ? 100.0 : (95 * (1 - math.exp(-3.2 * _passati / widget.secondi))).clamp(0, 94.9).toDouble();
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x33FF7A7A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x88FF7A7A)),
      ),
      child: Row(children: [
        const Icon(Icons.bolt, color: Color(0xFFFF9B9B), size: 20),
        const SizedBox(width: 6),
        Expanded(
          child: Text(fatto ? '🏆 LOKI ha trovato la parola' : 'LOKI: ${formattaPct(pct)}',
              style: const TextStyle(color: kTesto, fontSize: 14, fontWeight: FontWeight.w600)),
        ),
        SizedBox(
          width: 70,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: pct / 100, minHeight: 6, color: const Color(0xFFFF9B9B), backgroundColor: const Color(0x33FFFFFF)),
          ),
        ),
      ]),
    );
  }
}
