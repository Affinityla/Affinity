import '../servizi/segnalibro_storie.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../servizi/qualita_vfx.dart';
import '../widget/figura_atlante.dart';
import 'allenamento.dart';
import 'partita.dart';

/// Il racconto completo arriva dal server solo al proprietario o all'admin.
class SchermataAvventuraEspansione extends StatefulWidget {
  final Gioco gioco;
  final Map<String, dynamic> pacchetto;
  final List<Enigma> enigmi;
  final bool anteprima, riprendi;
  const SchermataAvventuraEspansione(
      {super.key,
      required this.gioco,
      required this.pacchetto,
      required this.enigmi,
      this.anteprima = false, this.riprendi = false});
  @override
  State<SchermataAvventuraEspansione> createState() => _AvventuraState();
}

class _AvventuraState extends State<SchermataAvventuraEspansione> {
  final _esplorate = <String>{}, _risolte = <String>{};
  bool _premio = false, _occupato = false;
  Map get _storia => widget.pacchetto['avventura'] as Map;
  List<Map> get _tappe => (_storia['tappe'] as List).cast<Map>();
  String get _chiave =>
      'avventura:${widget.gioco.account.codice}:${widget.pacchetto['id']}';
  @override
  void initState() {
    super.initState();
    if (!widget.anteprima) {
      try {
        _applica(
            jsonDecode(widget.gioco.prefs.getString(_chiave) ?? '{}') as Map);
      } catch (_) {}
      final confermato = widget.pacchetto['progresso'] as Map? ?? {};
      _applica(confermato);
      _premio = confermato['premio'] == true;
      if (widget.gioco.account.registrato) _sincronizza();
      if (widget.riprendi) WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final i = _tappe.indexWhere((t) => !_esplorate.contains(t['enigma']));
        if (i >= 0) _gioca(i, diretta: true);
      });
    }
  }

  void _applica(Map p) {
    final ids = _tappe.map((t) => t['enigma']).toSet();
    _esplorate.addAll((p['esplorate'] as List? ?? [])
        .whereType<String>()
        .where(ids.contains));
    _risolte.addAll(
        (p['risolte'] as List? ?? []).whereType<String>().where(ids.contains));
    // Una ricompensa locale non sostituisce la conferma del server.
  }

  Future<void> _sincronizza() async {
    await widget.gioco.account.svuotaCoda();
    final (j, _) = await widget.gioco.account.acc('espansioni');
    if (!mounted || j == null) return;
    for (final p in j['pacchetti'] as List? ?? []) {
      if (p['id'] == widget.pacchetto['id'] && p['possiede'] == true) {
        final progresso = p['progresso'] as Map? ?? {};
        setState(() {
          _applica(progresso);
          _premio = progresso['premio'] == true;
        });
      }
    }
  }

  Future<void> _scena(String titolo, String testo) async {
    await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
                scrollable: true,
                title: Text(titolo, style: serif(24)),
                content: Text(testo, style: const TextStyle(height: 1.6)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Continua'))
                ]));
  }

  Future<void> _gioca(int indice, {bool diretta = false}) async {
    if (_occupato) return;
    final t = _tappe[indice];
    final e = widget.enigmi.where((e) => e.id == t['enigma']).firstOrNull;
    if (e == null) return;
    setState(() => _occupato = true);
    if (!widget.anteprima) SegnalibroStorie.tocca(widget.gioco, widget.pacchetto['id'].toString());
    if (!diretta) await _scena(t['titolo'].toString(), t['prima'].toString());
    if (!mounted) return;
    Partita? partita;
    bool visitata = false;
    final prossimo = widget.anteprima
        ? await Navigator.of(context).push<bool>(MaterialPageRoute(
            builder: (c) => Allenamento(
                gioco: widget.gioco,
                enigma: e,
                titolo: 'ANTEPRIMA · ${t['titolo']}',
                esci: () => Navigator.pop(c, false),
                azioni: (_) => PulsanteOro('Continua anteprima', onTap: () {
                      visitata = true;
                      Navigator.pop(c, true);
                    }))))
        : await Navigator.of(context).push<bool>(MaterialPageRoute(
            builder: (_) => SchermataPartita(
                gioco: widget.gioco,
                enigma: e,
                modo: Modo.classic,
                titolo: t['titolo'].toString(),
                avventura: true,
                etichettaUscita: 'Percorso',
                etichettaContinua: 'Continua',
                onFine: (p) => partita = p)));
    if (!mounted) return;
    if (partita != null || visitata) {
      setState(() {
        _esplorate.add(e.id);
        if (partita?.risolta == true) _risolte.add(e.id);
      });
      if (!widget.anteprima) {
        await widget.gioco.prefs.setString(
            _chiave,
            jsonEncode({
              'esplorate': _esplorate.toList(),
              'risolte': _risolte.toList()
            }));
        await widget.gioco.account.accInCoda('espansione-tappa', {
          'id': widget.pacchetto['id'],
          'enigma': e.id,
          'risolta': partita!.risolta,
          'parola': partita!.risolta ? e.parola : '',
          'account': widget.gioco.account.codice
        });
        await _sincronizza();
      }
      if (!mounted) return;
      await _scena('La storia continua', t['dopo'].toString());
      if (!mounted) return;
      if (_esplorate.length == _tappe.length) {
        await _scena('Epilogo', _storia['epilogo'].toString());
      }
    }
    if (!mounted) return;
    setState(() => _occupato = false);
    if (prossimo == true &&
        indice + 1 < _tappe.length &&
        _esplorate.contains(e.id)) await _gioca(indice + 1);
  }

  @override
  Widget build(BuildContext context) {
    final frazione = _esplorate.length / _tappe.length;
    final scena = _storia['scena'].toString();
    final animazione = (MediaQuery.disableAnimationsOf(context) ||
            GraficaVfx.qualita.value == QualitaVfx.eco)
        ? Duration.zero
        : const Duration(milliseconds: 900);
    return Scaffold(
        body: Cosmo(
            scena: scena,
            lettura: true,
            child: SafeArea(
                child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                const BackButton(),
                Expanded(
                    child: Text(widget.pacchetto['titolo'].toString(),
                        style: serif(25)))
              ]),
              if (widget.anteprima)
                const Pannello(
                    child: Text(
                        'ANTEPRIMA ADMIN · Nessun premio o progresso reale.')),
              const SizedBox(height: 12),
              Semantics(
                  label:
                      '${_esplorate.length} di ${_tappe.length} tappe esplorate',
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: SizedBox(
                          height: 210,
                          child: Stack(fit: StackFit.expand, children: [
                            Image.asset(kImgArte(scena), fit: BoxFit.cover),
                            AnimatedContainer(
                                duration: animazione,
                                color: Colors.black
                                    .withValues(alpha: .64 - .47 * frazione)),
                            AnimatedOpacity(
                                duration: animazione,
                                opacity: .3 + .7 * frazione,
                                child: FiguraAtlante(
                                    identita: widget.pacchetto['id'].toString(),
                                    prossima: _tappe.indexWhere((t) => !_esplorate.contains(t['enigma'])),
                                    accese: [
                                      for (final t in _tappe)
                                        _esplorate.contains(t['enigma'])
                                    ],
                                    altezza: 180)),
                            Positioned(
                                left: 14,
                                right: 14,
                                bottom: 12,
                                child: Text(
                                    '${_esplorate.length}/${_tappe.length} tappe · ${_risolte.length} enigmi risolti',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800))),
                          ])))),
              const SizedBox(height: 16),
              Text(_storia['prologo'].toString(),
                  style: const TextStyle(
                      color: kTesto, height: 1.6, fontSize: 16)),
              const SizedBox(height: 14),
              for (final c in (_storia['capitoli'] as List).cast<Map>()) ...[
                Pannello(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      Text(c['titolo'].toString(),
                          style: serif(24, color: kOroChiaro)),
                      if ((c['introduzione'] ?? '').toString().isNotEmpty)
                        Text(c['introduzione'].toString()),
                      for (final id in c['tappe'] as List)
                        Builder(builder: (_) {
                          final i = _tappe.indexWhere((t) => t['enigma'] == id);
                          final aperta = i == 0 ||
                              _esplorate.contains(_tappe[i - 1]['enigma']);
                          final risolta = _risolte.contains(id),
                              esplorata = _esplorate.contains(id);
                          return ListTile(
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 4),
                              leading: Icon(
                                  risolta
                                      ? Icons.star_rounded
                                      : esplorata
                                          ? Icons.auto_stories
                                          : aperta
                                              ? Icons.auto_awesome
                                              : Icons.lock_outline,
                                  color: risolta
                                      ? kOroChiaro
                                      : aperta
                                          ? kCiano
                                          : kSmorto),
                              title: Text('${i + 1}. ${_tappe[i]['titolo']}',
                                  style: const TextStyle(color: kTesto)),
                              subtitle: Text(risolta
                                  ? 'Risolta · Rigioca'
                                  : esplorata
                                      ? 'Esplorata · Puoi riprovare l’enigma'
                                      : aperta
                                          ? 'La prossima scoperta'
                                          : 'Prosegui il racconto per sbloccarla'),
                              trailing: aperta
                                  ? const Icon(Icons.chevron_right)
                                  : null,
                              onTap: aperta && !_occupato
                                  ? () => _gioca(i)
                                  : null);
                        }),
                      if ((c['tappe'] as List).every(_esplorate.contains) &&
                          (c['conclusione'] ?? '').toString().isNotEmpty)
                        Text(c['conclusione'].toString(),
                            style: const TextStyle(
                                color: kOroChiaro, height: 1.5)),
                    ])),
                const SizedBox(height: 14),
              ],
              Pannello(
                  child: Column(children: [
                Icon(_premio ? Icons.auto_awesome : Icons.stars_outlined,
                    color: kOroChiaro, size: 36),
                Text(_storia['premio'].toString(),
                    style: serif(22), textAlign: TextAlign.center),
                Text(
                    widget.anteprima
                        ? 'Ricordo cosmetico di fine racconto.'
                        : _premio
                            ? 'Ricordo aggiunto alla tua collezione.'
                            : frazione == 1
                                ? 'Ricompensa in sincronizzazione. Riconnettiti per riceverla.'
                                : 'Esplora tutte le tappe per ottenere questo ricordo. Puoi proseguire anche dopo aver rivelato una risposta.',
                    textAlign: TextAlign.center),
                if (frazione == 1)
                  TextButton(
                      onPressed: () =>
                          _scena('Epilogo', _storia['epilogo'].toString()),
                      child: const Text('Rileggi il finale')),
                if (!widget.anteprima)
                  TextButton(
                      onPressed: _sincronizza,
                      child: const Text('Sincronizza percorso')),
              ])),
            ]))));
  }
}

class MemorieEspansioni extends StatefulWidget {
  final Gioco gioco;
  const MemorieEspansioni({super.key, required this.gioco});
  @override
  State<MemorieEspansioni> createState() => _MemorieState();
}

class _MemorieState extends State<MemorieEspansioni> {
  late final _dati = widget.gioco.account.acc('espansioni');
  @override
  Widget build(BuildContext context) {
    if (!widget.gioco.account.registrato) return const SizedBox.shrink();
    return FutureBuilder(
        builder: (context, snapshot) {
          final lista = snapshot.data?.$1?['pacchetti'] as List? ?? [];
          final memorie = lista.where((p) =>
              p['possiede'] == true && p['progresso']?['premio'] == true);
          if (memorie.isEmpty) return const SizedBox.shrink();
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ricordi delle avventure', style: serif(22)),
                for (final p in memorie)
                  Card(
                      child: ListTile(
                          leading:
                              const Icon(Icons.auto_awesome, color: kOroChiaro),
                          title: Text(
                              p['progresso']['memoria']['nome'].toString()),
                          subtitle: Text(p['titolo'].toString()),
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      SchermataAvventuraEspansione(
                                          gioco: widget.gioco,
                                          pacchetto:
                                              Map<String, dynamic>.from(p),
                                          enigmi: [
                                            for (final e in p['enigmi'] as List)
                                              Enigma.daJson(
                                                  Map<String, dynamic>.from(e))
                                          ]))))),
              ]);
        },
        future: _dati);
  }
}
