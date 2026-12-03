import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import 'avventura_espansione.dart';
import 'revisione_cieca.dart';

Map<String, dynamic> leggiProgettoAvventura(String testo) {
  var pulito = testo.trim().replaceAll(RegExp(r'^```(?:json)?\s*|\s*```$'), '');
  final dato = jsonDecode(pulito);
  if (dato is! Map) throw const FormatException('Serve un oggetto JSON.');
  return Map<String, dynamic>.from(dato);
}

/// Una generazione produce una bozza editabile: non importa né approva da sola.
class SchermataProgettoAvventura extends StatefulWidget {
  final Gioco gioco;
  const SchermataProgettoAvventura({super.key, required this.gioco});
  @override
  State<SchermataProgettoAvventura> createState() => _ProgettoState();
}

class _ProgettoState extends State<SchermataProgettoAvventura> {
  final _tema = TextEditingController(), _json = TextEditingController();
  String get _chiaveBozza => 'fucina-avventure:${widget.gioco.account.codice}';
  @override
  void initState() {
    super.initState();
    _json.text = widget.gioco.prefs.getString(_chiaveBozza) ?? '';
    _json.addListener(
        () => widget.gioco.prefs.setString(_chiaveBozza, _json.text));
  }

  String _taglia = 'medio', _stato = '', _errore = '';
  bool _occupato = false;
  @override
  void dispose() {
    _tema.dispose();
    _json.dispose();
    super.dispose();
  }

  void _modello() {
    final n = {'piccolo': 5, 'medio': 10, 'grande': 20}[_taglia]!;
    final p = {
      'titolo': '',
      'taglia': _taglia,
      'tema': _tema.text.trim(),
      'descrizione': '',
      'scena': 'osservatorio',
      'prologo': '',
      'epilogo': '',
      'premio': 'Ricordo dell’avventura',
      'capitoli': [
        for (var c = 0; c < n ~/ 5; c++)
          {
            'titolo': 'Capitolo ${c + 1}',
            'tappe': [for (var j = 0; j < 5; j++) 'T${c * 5 + j + 1}']
          }
      ],
      'tappe': [
        for (var i = 0; i < n; i++)
          {
            'id_editoriale': 'T${i + 1}',
            'titolo': '',
            'parola': '',
            'indizi': List.filled(5, ''),
            'definizione': '',
            'forme': <String>[],
            'difficolta': 'normal',
            'scena_prima': '',
            'scena_dopo': ''
          }
      ]
    };
    _json.text = const JsonEncoder.withIndent('  ').convert(p);
  }

  Future<Map<String, dynamic>> _chiedi(String prompt) async {
    final risposta = await widget.gioco.aehtra.chiedi(prompt,
        massimo: 2400,
        attesa: const Duration(seconds: 180),
        temperatura: .7,
        forza: true);
    if (risposta == null)
      throw StateError(
          'SUREKSI non ha risposto. La bozza resta qui: puoi completarla a mano o riprovare.');
    return leggiProgettoAvventura(risposta);
  }

  Future<void> _genera() async {
    if (_tema.text.trim().length < 3) {
      setState(() => _errore = 'Descrivi prima il tema dell’avventura.');
      return;
    }
    if (_json.text.trim().isNotEmpty) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                  title: const Text('Sostituire la bozza aperta?'),
                  content: const Text(
                      'Copia il JSON se vuoi conservare questa versione.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c, false),
                        child: const Text('Mantieni')),
                    TextButton(
                        onPressed: () => Navigator.pop(c, true),
                        child: const Text('Nuova generazione'))
                  ]));
      if (ok != true || !mounted) return;
    }
    setState(() {
      _occupato = true;
      _errore = '';
      _stato = 'SUREKSI prepara la trama…';
    });
    final n = {'piccolo': 5, 'medio': 10, 'grande': 20}[_taglia]!;
    try {
      final p = await _chiedi(
          'Scrivi solo JSON valido in italiano per un’avventura Allusive sul tema: ${_tema.text.trim()}. '
          'Schema: {"titolo":"max60 caratteri","descrizione":"max300","prologo":"max500","epilogo":"max500",'
          '"premio":"nome ricordo cosmetico max80","capitoli":[{"titolo":"max60"}],'
          '"tappe":[{"titolo":"max60","parola":"soluzione"}]}. '
          'Esattamente $n tappe e ${n ~/ 5} capitoli. Soluzioni italiane comuni, distinte, niente nomi propri. '
          'Trama con scoperta iniziale, svolta e conclusione; niente prezzi o premi competitivi. Non scrivere ancora gli indizi.');
      if (!mounted) return;
      if (p['tappe'] is! List ||
          (p['tappe'] as List).length != n ||
          p['capitoli'] is! List ||
          (p['capitoli'] as List).length != n ~/ 5) {
        throw const FormatException(
            'Trama incompleta. Riprova o correggi il JSON.');
      }
      p['taglia'] = _taglia;
      p['tema'] = _tema.text.trim();
      p['scena'] = 'osservatorio';
      final tappe = (p['tappe'] as List).cast<Map>();
      for (var i = 0; i < n; i++) {
        tappe[i]['id_editoriale'] = 'T${i + 1}';
      }
      for (var c = 0; c < n ~/ 5; c++) {
        p['capitoli'][c]
            ['tappe'] = [for (var j = 0; j < 5; j++) 'T${c * 5 + j + 1}'];
      }
      _json.text = const JsonEncoder.withIndent('  ').convert(p);
      for (var c = 0; c < n ~/ 5; c++) {
        if (!mounted) return;
        setState(
            () => _stato = 'Indizi e scene · capitolo ${c + 1}/${n ~/ 5}…');
        final gruppo = tappe.skip(c * 5).take(5).toList();
        final r = await _chiedi(
            'Restituisci SOLO JSON {"tappe":[...]}. Avventura: ${p['titolo']}. '
            'Prologo: ${p['prologo']}. Epilogo: ${p['epilogo']}. Trama completa: ${jsonEncode(tappe.map((t) => {
                  'id_editoriale': t['id_editoriale'],
                  'titolo': t['titolo'],
                  'parola': t['parola']
                }).toList())}. '
            'Completa ESATTAMENTE queste cinque tappe senza cambiare ID, titolo e parola: ${jsonEncode(gruppo)}. '
            'Ogni tappa richiede indizi (esattamente 5 stringhe, max140 caratteri ciascuna, dal vago al preciso, '
            'tutti veri per la soluzione senza scriverla né usare sue flessioni), definizione (max180), '
            'forme (solo equivalenti grammaticali accettabili), difficolta (easy/normal/hard/expert), '
            'scena_prima e scena_dopo (max240 ciascuna, scoperte coerenti che fanno avanzare la trama). '
            'L’ultimo indizio deve distinguere alternative comuni. Niente spiegazioni fuori dal JSON.');
        if (!mounted) return;
        final arr = r['tappe'];
        if (arr is! List || arr.length != 5)
          throw const FormatException(
              'Un capitolo è incompleto: completa la bozza conservata.');
        for (var j = 0; j < 5; j++) {
          final attesa = gruppo[j];
          final dati = arr[j];
          if (dati is! Map ||
              dati['id_editoriale'] != attesa['id_editoriale'] ||
              dati['parola'] != attesa['parola']) {
            throw const FormatException(
                'SUREKSI ha cambiato l’ordine o una soluzione: correggi la bozza.');
          }
          tappe[c * 5 + j] = Map<String, dynamic>.from(dati);
        }
        p['tappe'] = tappe;
        _json.text = const JsonEncoder.withIndent('  ').convert(p);
      }
      setState(() => _stato =
          'Bozza pronta. Controlla parole, ambiguità e racconto prima di importare.');
    } catch (e) {
      if (mounted) setState(() => _errore = e.toString());
    } finally {
      if (mounted) setState(() => _occupato = false);
    }
  }

  Future<void> _importa() async {
    setState(() {
      _occupato = true;
      _errore = '';
    });
    try {
      final p = leggiProgettoAvventura(_json.text);
      final tappe = p['tappe'];
      if (tappe is! List || tappe.isEmpty)
        throw const FormatException('Mancano le tappe.');
      final ignote = [
        for (final t in tappe)
          if (t is! Map ||
              !widget.gioco.sasd.conosce((t['parola'] ?? '').toString()))
            t is Map ? t['parola'] : '?'
      ];
      if (ignote.isNotEmpty)
        throw FormatException(
            'Soluzioni fuori dal dizionario di gioco: ${ignote.join(', ')}. Sostituiscile prima di importare.');
      final (r, e) = await widget.gioco.account
          .gestione('avventura-importa', {'progetto': p});
      if (!mounted) return;
      if (e != null || r == null)
        throw StateError(e ?? 'Importazione non disponibile.');
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => RevisioneAvventura(
                  gioco: widget.gioco, id: r['id'].toString())));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _errore = e.toString());
    } finally {
      if (mounted) setState(() => _occupato = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      body: Cosmo(
          scena: 'osservatorio',
          lettura: true,
          child: SafeArea(
              child: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              const BackButton(),
              Expanded(child: Text('Fucina delle avventure', style: serif(26)))
            ]),
            Pannello(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  Text('Un racconto, cinque scoperte per capitolo',
                      style: serif(23, color: kOroChiaro)),
                  const Text(
                      'Incolla un progetto editoriale oppure chiedi una bozza a SUREKSI. Importare crea enigmi da revisionare: non li pubblica e non li approva.'),
                  TextField(
                      controller: _tema,
                      enabled: !_occupato,
                      decoration:
                          const InputDecoration(labelText: 'Tema e atmosfera')),
                  DropdownButton<String>(
                      value: _taglia,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                            value: 'piccolo',
                            child: Text('Piccola · 5 tappe · 1 capitolo')),
                        DropdownMenuItem(
                            value: 'medio',
                            child: Text('Media · 10 tappe · 2 capitoli')),
                        DropdownMenuItem(
                            value: 'grande',
                            child: Text('Grande · 20 tappe · 4 capitoli'))
                      ],
                      onChanged: _occupato
                          ? null
                          : (v) => setState(() => _taglia = v!)),
                  PulsanteOro('Prepara con SUREKSI',
                      onTap: _occupato ? null : _genera),
                  TextButton(
                      onPressed: _occupato ? null : _modello,
                      child: const Text('Crea un modello vuoto')),
                ])),
            if (_occupato) const LinearProgressIndicator(),
            if (_stato.isNotEmpty)
              Padding(padding: const EdgeInsets.all(12), child: Text(_stato)),
            if (_errore.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.all(12),
                  child:
                      Text(_errore, style: const TextStyle(color: kOroChiaro))),
            const SizedBox(height: 12),
            TextField(
                controller: _json,
                enabled: !_occupato,
                minLines: 12,
                maxLines: 24,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                decoration: const InputDecoration(
                    labelText: 'Progetto JSON · modificabile',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder())),
            TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _json.text));
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copia bozza per conservarla')),
            PulsanteOro('Importa come bozza da revisionare',
                onTap: _occupato ? null : _importa),
          ]))));
}

class RevisioneAvventura extends StatefulWidget {
  final Gioco gioco;
  final String id;
  final Map<String, dynamic>? datiProva;
  const RevisioneAvventura(
      {super.key, required this.gioco, required this.id, this.datiProva});
  @override
  State<RevisioneAvventura> createState() => _RevisioneState();
}

class _RevisioneState extends State<RevisioneAvventura> {
  Map<String, dynamic>? _dati;
  String? _errore;
  bool _occupato = false;
  final _provati = <String>{};
  @override
  void initState() {
    super.initState();
    _dati = widget.datiProva;
    if (_dati == null) _carica();
  }

  Future<void> _carica() async {
    final (j, e) = await widget.gioco.account
        .gestione('avventura-anteprima?id=${Uri.encodeComponent(widget.id)}');
    if (mounted)
      setState(() {
        _dati = j;
        _errore = e;
      });
  }

  Future<void> _salvaEnigma(Map<String, dynamic> e, String stato) async {
    setState(() => _occupato = true);
    final (_, err) = stato == 'nuovo'
        ? await widget.gioco.account.gestione(
            'avventura-enigma-modifica', {...e, 'pacchetto': widget.id})
        : await widget.gioco.account.gestione('enigma', {
            'id': e['id'],
            'stato': stato,
            'destinazione': 'espansioni',
            'espansione': widget.id
          });
    if (!mounted) return;
    setState(() {
      _occupato = false;
      _errore = err;
    });
    if (err == null) await _carica();
  }

  Widget _campo(String label, String valore, ValueChanged<String> cambia,
          {int max = 400}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: TextFormField(
              initialValue: valore,
              minLines: 1,
              maxLines: 4,
              maxLength: max,
              onChanged: cambia,
              decoration: InputDecoration(labelText: label, counterText: '')));

  Future<bool> _editor(String titolo, List<Widget> campi) async =>
      await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  scrollable: true,
                  title: Text(titolo, style: serif(22)),
                  content:
                      Column(mainAxisSize: MainAxisSize.min, children: campi),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Annulla')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Salva'))
                  ])) ??
      false;

  Future<void> _modificaEnigma(Map<String, dynamic> e) async {
    final nuovo = Map<String, dynamic>.from(e);
    final indizi = List<String>.from(e['indizi'] as List);
    nuovo['indizi'] = indizi;
    final si = await _editor('Rifinisci l’enigma', [
      _campo('Soluzione', e['parola'], (v) => nuovo['parola'] = v.trim(),
          max: 60),
      for (var i = 0; i < indizi.length; i++)
        _campo('Indizio ${i + 1}', indizi[i], (v) => indizi[i] = v, max: 220),
      _campo('Definizione di fine partita', e['definizione'] ?? indizi.last,
          (v) => nuovo['definizione'] = v,
          max: 300),
      _campo(
          'Altre forme accettate, separate da virgola',
          (e['forme'] as List? ?? []).join(', '),
          (v) => nuovo['forme'] = v
              .split(',')
              .map((f) => f.trim())
              .where((f) => f.isNotEmpty)
              .toList()),
    ]);
    if (!si || !mounted) return;
    if (!widget.gioco.sasd.conosce(nuovo['parola'].toString())) {
      setState(() => _errore =
          'La soluzione manca dal dizionario. Scegli una parola giocabile.');
      return;
    }
    _provati.remove(e['id']);
    await _salvaEnigma(nuovo, 'nuovo');
  }

  Future<void> _trama() async {
    final a =
        jsonDecode(jsonEncode(_dati!['avventura'])) as Map<String, dynamic>;
    final tappe = {for (final t in a['tappe'] as List) t['enigma']: t};
    final si = await _editor('Racconto e ricordo finale', [
      _campo('Prologo', a['prologo'], (v) => a['prologo'] = v, max: 600),
      for (final c in a['capitoli'] as List)
        ExpansionTile(
            title: Text(c['titolo']),
            children: [
              _campo('Titolo del capitolo', c['titolo'], (v) => c['titolo'] = v,
                  max: 80),
              _campo('Apertura del capitolo', c['introduzione'] ?? '',
                  (v) => c['introduzione'] = v),
              for (final id in c['tappe'] as List)
                ExpansionTile(
                    title: Text(tappe[id]['titolo']),
                    children: [
                      _campo('Titolo della tappa', tappe[id]['titolo'],
                          (v) => tappe[id]['titolo'] = v,
                          max: 80),
                      _campo('Scena prima dell’enigma', tappe[id]['prima'],
                          (v) => tappe[id]['prima'] = v),
                      _campo('Scena dopo la partita', tappe[id]['dopo'],
                          (v) => tappe[id]['dopo'] = v),
                    ],
                    maintainState: true),
              _campo('Chiusura del capitolo', c['conclusione'] ?? '',
                  (v) => c['conclusione'] = v),
            ],
            maintainState: true),
      _campo('Epilogo', a['epilogo'], (v) => a['epilogo'] = v, max: 600),
      _campo('Nome del ricordo cosmetico', a['premio'], (v) => a['premio'] = v,
          max: 100),
    ]);
    if (!si || !mounted) return;
    final (_, err) = await widget.gioco.account
        .gestione('espansione-modifica', {'id': widget.id, 'avventura': a});
    if (mounted) setState(() => _errore = err);
    if (err == null) await _carica();
  }

  @override
  Widget build(BuildContext context) {
    final p = _dati?['pacchetto'] as Map?;
    final enigmi = [
      for (final e in _dati?['enigmi'] as List? ?? [])
        Map<String, dynamic>.from(e)
    ];
    final bozza = p?['stato'] == 'bozza';
    return Scaffold(
        body: Cosmo(
            scena: 'osservatorio',
            lettura: true,
            child: SafeArea(
                child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                const BackButton(),
                Expanded(
                    child: Text('Revisione dell’avventura', style: serif(25)))
              ]),
              if (_errore != null)
                Text(_errore!, style: const TextStyle(color: kOroChiaro)),
              if (_dati == null)
                TextButton(
                    onPressed: _carica,
                    child: const Text('Carica il percorso')),
              if (p != null) ...[
                Text(p['titolo'].toString(), style: serif(23)),
                Text(
                    '${enigmi.where((e) => _dati!['stati'][e['id']] == 'ok').length}/${enigmi.length} enigmi approvati · ${p['stato']}'),
                const Text(
                    'Prova gli indizi senza leggere la soluzione. Correggi le risposte alternative e controlla la continuità del racconto. La pubblicazione resta un’azione separata.'),
                const SizedBox(height: 12),
                PulsanteOro('Anteprima giocabile del percorso',
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => SchermataAvventuraEspansione(
                                gioco: widget.gioco,
                                pacchetto: Map<String, dynamic>.from(p),
                                enigmi: enigmi.map(Enigma.daJson).toList(),
                                anteprima: true)))),
                if (bozza)
                  TextButton(
                      onPressed: _occupato ? null : _trama,
                      child: const Text('Modifica racconto, scene e ricordo')),
                for (var i = 0; i < enigmi.length; i++)
                  Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Pannello(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                            Text(
                                'Tappa ${i + 1} · ${_dati!['avventura']['tappe'][i]['titolo']}',
                                style: serif(21)),
                            Text('Stato: ${_dati!['stati'][enigmi[i]['id']]}'),
                            TextButton(
                                onPressed: _occupato
                                    ? null
                                    : () async {
                                        final risultato =
                                            await Navigator.push<String>(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (_) =>
                                                        RevisioneCieca(
                                                            gioco: widget.gioco,
                                                            enigma:
                                                                enigmi[i])));
                                        if (!mounted || risultato == null)
                                          return;
                                        setState(() {
                                          if (risultato.isEmpty) {
                                            _provati.add(
                                                enigmi[i]['id'].toString());
                                            _errore = null;
                                          } else {
                                            _errore = risultato;
                                            _provati.remove(enigmi[i]['id']);
                                          }
                                        });
                                      },
                                child: const Text('Prova alla cieca')),
                            if (bozza) ...[
                              TextButton(
                                  onPressed: _occupato
                                      ? null
                                      : () => _modificaEnigma(enigmi[i]),
                                  child:
                                      const Text('Modifica parola e indizi')),
                              OutlinedButton(
                                  onPressed: !_occupato &&
                                          _provati.contains(enigmi[i]['id']) &&
                                          _dati!['stati'][enigmi[i]['id']] !=
                                              'ok'
                                      ? () => _salvaEnigma(enigmi[i], 'ok')
                                      : null,
                                  child: const Text('Approva questo enigma')),
                            ],
                          ]))),
              ],
            ]))));
  }
}
