import '../servizi/disponibilita_aethra.dart';
import '../widget/atlante_partita.dart';
import '../widget/nascita_orbe.dart';
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/aehtra_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/premi.dart' show cosmetico;
import '../widget/effetto_vittoria.dart';
import '../widget/cosmetici.dart';
import '../widget/costellazione_tentativi.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/collezione.dart' show annunciaTrofei;
import 'minigiochi.dart' show apriForziere;
import '../widget/condividi.dart';
import '../widget/voto_enigma.dart';

String _linkSfida(Enigma enigma) =>
    'https://affinity.sascau1607.workers.dev/e/${Uri.encodeComponent(enigma.id)}';

String? _statisticheDifficolta(Map<String, dynamic>? dati) {
  if (dati == null) return null;
  final livello = Enigma.nomiDifficolta[dati['livello']];
  if (livello == null) return null;
  final giocate = dati['g'], vinte = dati['v'], indizi = dati['i'];
  if (dati['provvisorio'] == true || giocate is! num || !giocate.isFinite || giocate <= 0 ||
      vinte is! num || !vinte.isFinite || vinte < 0 || vinte > giocate ||
      indizi is! num || !indizi.isFinite || indizi < 0) {
    return 'Difficoltà stimata · $livello';
  }
  final percentuale = (vinte / giocate * 100).round();
  return 'Difficoltà $livello · La trova il $percentuale% dei giocatori, '
      'in media con ${indizi.toStringAsFixed(1).replaceAll('.', ',')} indizi';
}

/// Fine partita nello stile del gioco web: la parola, la definizione (resta leggibile
/// finché non si va avanti), stelle e punti. Restituisce true per il prossimo enigma.
Future<bool> mostraFineGioco(BuildContext context, Partita p, Gioco g, Ricompensa r, {String? uscita, String? continua, Commento? commento, bool percorsoSolo = false, bool salvaRivincita = false, bool senzaPremi = false}) async {
  final esito = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (c) => _Fine(p: p, g: g, r: r, uscita: uscita, continua: continua, commento: commento, percorsoSolo: percorsoSolo, salvaRivincita: salvaRivincita, senzaPremi: senzaPremi),
  );
  return esito ?? false;
}

class _Fine extends StatelessWidget {
  final Partita p;
  final Gioco g;
  final Ricompensa r;
  final String? uscita, continua;
  final Commento? commento;
  final bool percorsoSolo, salvaRivincita, senzaPremi;
  const _Fine({required this.percorsoSolo, required this.salvaRivincita, required this.senzaPremi,required this.p, required this.g, required this.r, this.uscita, this.continua, this.commento});

  @override
  Widget build(BuildContext context) {
    final e = p.enigma;
    final percorso = [for (final t in p.tentativi) t.percentuale.toDouble()];
    final azioni = Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: kOroChiaro,
                  side: const BorderSide(color: Color(0xFF8A7049)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: () => Navigator.pop(context, false),
                child: Text(uscita ?? 'Home', style: TextStyle(fontSize: 16)),
              ),
            ),
            if (p.modo != Modo.daily) ...[
              const SizedBox(width: 12),
              Expanded(
                  flex: 2,
                  child: PulsanteOro(continua ?? (p.modo == Modo.filo ? 'Continua il filo' : 'Prossimo enigma'),
                      onTap: () => Navigator.pop(context, true), dimensione: 16)),
            ],
          ]);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .94,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        bottomNavigationBar: SafeArea(top: false,
          child: Padding(padding: const EdgeInsets.all(10), child: azioni)),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Stack(children: [
        SingleChildScrollView(
          child: Pannello(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        raggio: 22,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TestataScena(arte: p.risolta ? 'anfiteatro' : 'atlante',
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(p.risolta ? Icons.auto_awesome : Icons.menu_book_rounded, color: kOroChiaro),
                const SizedBox(width: 8),
                Flexible(child: Text(p.risolta ? 'Hai trovato la parola' : 'La parola era',
                  style: serif(21, spacing: 0))),
              ]))),
          const SizedBox(height: 10),
          if (p.risolta)
            TitoloVittoria(testo: e.parola.toUpperCase(), stile: serif(34), vittoria: sceltaCosmetica(g.progressi, 'vittorie'))
          else
            Text(e.parola.toUpperCase(),
                style: serif(34).copyWith(shadows: const [Shadow(color: Color(0xFFBB7DFF), blurRadius: 18)])),
          if (commento case final c?)
            Text('${c.chi.nome} · «${c.frase}»', textAlign: TextAlign.center, style: const TextStyle(color: kOroChiaro)),
          if (p.risolta) ...[
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                Icon(i < p.stelle ? Icons.star_rounded : Icons.star_outline_rounded, color: kOro, size: 34),
            ]),
          ],
          if (p.tentativi.isNotEmpty) ...[
            const SizedBox(height: 8),
            CostellazioneFinale(tentativi: p.tentativi, spiega: (parola) => g.sasd.percentuali?.spiegaLegame(e.id, e.parola, parola)),
          ],
          if (percorsoSolo && p.risolta) ...[
            const SizedBox(height: 12),
            MappaSolo(semi: g.semiCostellazioniSolo, completate: g.soloRisolti),
          ],
          if (r.totale > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(99),
                color: const Color(0x33E9C88D),
                border: Border.all(color: kBordoOro),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Monete(r.totale, dimensione: 17),
                Text(
                    '  monete${r.bonusDaily > 0 ? ' · bonus Daily ${r.bonusDaily}' : ''}${r.bonusLivello > 0 ? ' · nuovo livello!' : ''}',
                    style: const TextStyle(color: kOroChiaro, fontSize: 13)),
              ]),
            ),
          ],
          if (salvaRivincita && !p.risolta && p.tentativi.isNotEmpty)
            TextButton.icon(icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Riprova domani'), onPressed: () async {
                final pista = p.classifica.first;
                final oggi = DateTime.now();
                final domani = DateTime(oggi.year, oggi.month, oggi.day + 1);
                await g.prefs.setStringList(g.chiaveRivincitaSolo,
                  [e.id, pista.parola, pista.percentuale.toString(), domani.toIso8601String()]);
                if (context.mounted) Navigator.pop(context, false);
              }),
          if (p.risolta && !senzaPremi) _ForzierePartita(gioco: g),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(colors: [Color(0xFF242047), Color(0xFF18152D)]),
              border: Border.all(color: kBordoTasto),
            ),
            child: Text(e.definizione, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.4, color: kTesto)),
          ),
          if (_statisticheDifficolta(g.difficoltaVere[e.parola]) case final descrizione?) ...[
            const SizedBox(height: 6),
            Text(descrizione,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kSmorto, fontSize: 12.5)),
          ],
          if (p.tentativi.length > 1)
            ExpansionTile(
              title: const Text('Andamento dell’affinità'),
              children: [Semantics(
                label: percorso.map(formattaPct).join(', '),
                child: SizedBox(height: 96, width: double.infinity,
                  child: CustomPaint(painter: MappaTentativi(percorso))),
              )],
            ),
          if (!p.risolta && p.tentativi.isNotEmpty) _Spiegazione(p: p, g: g),
          const SizedBox(height: 10),
          VotoEnigma(gioco: g, enigma: e),
          // idea 6: sfida un amico su questo stesso enigma (link con il codice)
          Builder(
            builder: (b) => TextButton.icon(
              onPressed: () => condividi(b,
                  'Ti sfido su Allusive! Trova la parola nascosta di questo enigma${p.risolta ? ' (io ce l\'ho fatta con ${p.indiziUsati} indizi)' : ''}: '
                  '${_linkSfida(e)}', immagine: () => cartolinaPartita(percorso, p.indiziUsati, p.risolta)),
              icon: const Icon(Icons.ios_share, color: kOroChiaro, size: 18),
              label: const Text('Sfida un amico su questo enigma', style: TextStyle(color: kOroChiaro)),
            ),
          ),
          const SizedBox(height: 10),
          _Racconto(p: p, g: g),
          if (p.modo == Modo.daily) _ClassificaDaily(p: p, g: g),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _Dato('Tentativi', '${p.tentativi.length}'),
            _Dato('Indizi', '${p.indiziUsati}/${p.indiziTotali}'),
            _Dato('XP', '+${r.esperienza}'),
            if (p.comboMassima >= 2) _Dato('Combo', '×${p.comboMassima + 1}'),
          ]),
          const SizedBox(height: 8),
          _DettaglioRicompensa(p: p),

          if (r.scudiUsati > 0) ...[
            const SizedBox(height: 8),
            Text('🛡 ${r.scudiUsati == 1 ? 'Uno scudo ha salvato' : '${r.scudiUsati} scudi hanno salvato'} la tua serie Daily: ${g.progressi.serieDaily} giorni!',
                textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFB566), fontSize: 13.5, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'Abilità enigmi ${g.progressi.livelloOnesto} '),
              if (r.deltaElo != 0)
                TextSpan(
                    text: '(${r.deltaElo > 0 ? '+' : ''}${r.deltaElo})',
                    style: TextStyle(color: r.deltaElo > 0 ? const Color(0xFF7BE0A0) : const Color(0xFFFF8A8A), fontWeight: FontWeight.w700)),
              TextSpan(text: ' · ${g.progressi.grado} · ${g.progressi.monete} monete'),
            ]),
            textAlign: TextAlign.center,
            style: const TextStyle(color: kSmorto, fontSize: 13),
          ),
          if (r.provaSbloccata)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Hai sbloccato la prova per diventare ${g.progressi.prossimoGrado}: la trovi in Home.',
                  textAlign: TextAlign.center, style: const TextStyle(color: kOro, fontSize: 13.5, fontWeight: FontWeight.w700)),
            ),

        ]),
          ),
        ),
        if (p.risolta) Positioned.fill(child: EffettoVittoriaAnimato.di(cosmetico('effetti', g.progressi.effetto))),
          ]),
        ),
      ),
    );
  }
}

class _ForzierePartita extends StatefulWidget {
  final Gioco gioco;
  const _ForzierePartita({required this.gioco});
  @override
  State<_ForzierePartita> createState() => _ForzierePartitaState();
}

class _ForzierePartitaState extends State<_ForzierePartita> {
  bool _occupato = false;
  @override
  Widget build(BuildContext context) {
    final oggi = Progressi.giorno(DateTime.now());
    if (widget.gioco.progressi.forziereGiorno == oggi) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: OutlinedButton.icon(
        onPressed: _occupato ? null : () async {
          setState(() => _occupato = true);
          try {
            await apriForziere(context, widget.gioco);
          } finally {
            if (mounted) setState(() => _occupato = false);
          }
        },
        icon: const Icon(Icons.card_giftcard_rounded),
        label: Text(_occupato ? 'Apertura…' : 'Apri il forziere del giorno'),
      ),
    );
  }
}

class _DettaglioRicompensa extends StatelessWidget {
  final Partita p;
  const _DettaglioRicompensa({required this.p});

  @override
  Widget build(BuildContext context) {
    final f = p.fattoriPunti;
    String fattore(double valore) => '×${valore.toStringAsFixed(2).replaceAll('.', ',')}';
    return Pannello(
      opaco: true,
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        title: const Text('Come è calcolato il premio'),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        children: [
          if (p.risolta) ...[
            Text('Difficoltà: ${f.base} punti base'),
            Text('Indizi: ${fattore(f.indizi)} · Tentativi: ${fattore(f.tentativi)} · Extra: ${fattore(f.extra)}'),
            const SizedBox(height: 6),
            Text('${p.punti} punti partita · ${p.monete} monete base · ${p.stelle}/3 stelle', style: const TextStyle(color: kOroChiaro)),
            const Text('Le monete base dipendono da tentativi e indizi. Con un extra, si dimezzano e il risultato vale una stella.',
              style: TextStyle(color: kSmorto)),
          ] else
            const Text('Il premio della partita si ottiene trovando la soluzione.', style: TextStyle(color: kSmorto)),
        ],
      ),
    );
  }
}

/// Idea 9: dopo una partita persa, dove ti sei fermato e quale parola ti avrebbe portato alla risposta.
class _Spiegazione extends StatelessWidget {
  final Partita p;
  final Gioco g;
  const _Spiegazione({required this.p, required this.g});
  @override
  Widget build(BuildContext context) {
    final migliore = p.tentativi.reduce((a, b) => a.percentuale >= b.percentuale ? a : b);
    final ponte = g.sasd.ponte(migliore.parola, p.enigma.parola, escludi: {for (final t in p.tentativi) t.parola});
    final pct = formattaPct(migliore.percentuale);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text.rich(
        TextSpan(children: [
          const TextSpan(text: 'SURREXI  ', style: TextStyle(color: kOro, fontSize: 11, letterSpacing: 2, fontWeight: FontWeight.w800)),
          TextSpan(
              text: ponte == null
                  ? 'Ti sei fermato a «${migliore.parola}» ($pct): eri sulla strada, mancava l\'ultimo passo.'
                  : 'Ti sei fermato a «${migliore.parola}» ($pct). Da lì la strada passava per «$ponte».'),
        ]),
        textAlign: TextAlign.center,
        style: const TextStyle(color: kTesto, fontSize: 14.5, fontStyle: FontStyle.italic, height: 1.35),
      ),
    );
  }
}

/// Idea 80: il risultato del Daily va al server, che lo controlla e dice la posizione di oggi.
class _ClassificaDaily extends StatefulWidget {
  final Partita p;
  final Gioco g;
  const _ClassificaDaily({required this.p, required this.g});
  @override
  State<_ClassificaDaily> createState() => _ClassificaDailyState();
}

class _ClassificaDailyState extends State<_ClassificaDaily> {
  late final Future<Map<String, dynamic>?> _esito = widget.g.esitoDaily(widget.p);

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
        future: _esito,
        builder: (_, s) {
          final j = s.data;
          if (j == null) return const SizedBox.shrink();
          final pos = j['posizione'], su = j['su'];
          final primi = [for (final x in j['primi'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
          return Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: const Color(0xFF15122C),
              border: Border.all(color: kCiano.withValues(alpha: .5)),
            ),
            child: Column(children: [
              Text(
                  (j['sospetto'] as String? ?? '').isNotEmpty
                      ? 'Risultato non in classifica: ${j['sospetto']}'
                      : pos == null
                          ? 'Classifica del Daily: $su giocatori oggi'
                          : 'Oggi sei $pos° su $su${j['ripetuta'] == true ? ' (conta la prima partita)' : ''}',
                  style: const TextStyle(color: kCiano, fontSize: 14, fontWeight: FontWeight.w700)),
              for (var i = 0; i < primi.length && i < 3; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                      '${i + 1}. ${primi[i]['chi']} · ${primi[i]['risolta'] == true ? '${primi[i]['indizi']} indizi, ${primi[i]['tentativi']} tentativi' : 'non trovata'}',
                      style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                ),
            ]),
          );
        },
      );
}

class _Dato extends StatelessWidget {
  final String etichetta, valore;
  const _Dato(this.etichetta, this.valore);
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(valore, style: serif(21, color: kOroTitolo, spacing: 0)),
        Text(etichetta, style: const TextStyle(fontSize: 12, color: kSmorto)),
      ]);
}

/// Idea 9: due righe su come hai ragionato. Subito quelle del gioco, poi (se il pod è acceso)
/// quelle scritte da Surrexi. Si possono condividere senza svelare la parola.
class _Racconto extends StatefulWidget {
  final Partita p;
  final Gioco g;
  const _Racconto({required this.p, required this.g});
  @override
  State<_Racconto> createState() => _RaccontoState();
}

class _RaccontoState extends State<_Racconto> {
  // racconto scritto dal gioco con i dati veri della partita: Surrexi qui inventava frasi senza senso
  late final String _testo = _locale();

  /// Una riga di Surrexi, ogni tanto e solo se ha senso (vedi _chiediAehtra).
  String? _aehtra;
  static int _partite = 0;

  Partita get p => widget.p;

  String _pct(double x) => formattaPct(x);

  String _locale() {
    final t = p.tentativi;
    final w = p.enigma.parola;
    if (t.isEmpty) return 'Questa volta «$w» è rimasta nell\'ombra: nessun tentativo.';
    final primo = t.first;
    final chiave = tappeCostellazione(t).where((v) => v.titolo == 'Svolta').firstOrNull?.tentativo;
    if (!p.risolta) {
      final migliore = p.classifica.first;
      return 'Hai girato intorno a «$w»: il tentativo più vicino è stato «${migliore.parola}» (${_pct(migliore.percentuale)}). '
          'La prossima volta parti da lì.';
    }
    if (t.length == 1) return 'Un colpo solo: hai letto ${p.indiziUsati == 1 ? 'il primo indizio' : '${p.indiziUsati} indizi'} e sei andato dritto a «$w».';
    return 'Sei partito da «${primo.parola}» (${_pct(primo.percentuale)})'
        '${chiave != null ? ', poi «${chiave.parola}» ti ha fatto salire al ${_pct(chiave.percentuale)}' : ''}, '
        'e in ${t.length} tentativi con ${p.indiziUsati} indizi hai trovato «$w».';
  }

  @override
  void initState() {
    super.initState();
    _partite++;
    if (_partite % 3 == 0) _chiediAehtra();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) annunciaTrofei(context, widget.g.progressi);

    });
  }

  /// Surrexi commenta in poche parole il tentativo migliore: domanda chiusa, risposta corta,
  /// e la riga si mostra solo se cita davvero una parola del giocatore e non si ripete.
  Future<void> _chiediAehtra() async {
    final a = widget.g.aehtra;
    if (!a.forseAccesa || p.tentativi.length < 2) return;
    final provate = [for (final t in p.classifica) if (t.percentuale < 100) t];
    if (provate.isEmpty) return;
    final m = provate.first;
    final r = await a.chiedi(
      'La parola segreta era «${p.enigma.parola}». Il giocatore ci si è avvicinato con «${m.parola}». '
      'In una frase di al massimo 12 parole, spiega che legame c\'è tra «${m.parola}» e «${p.enigma.parola}». '
      'Esempio: «faro» e «candela» → Entrambi fanno luce nel buio, uno per le navi. Rispondi solo con la frase.',
      massimo: 40,
      temperatura: .3,
      attesa: const Duration(seconds: 6),
    );
    if (r == null || !mounted) return;
    final f = r.split('\n').first.replaceAll(RegExp(r'^.*→'), '').replaceAll(RegExp(r'^[«"\s]+|[»"\s]+$'), '').trim();
    final parole = f.toLowerCase().split(RegExp(r"[^a-zàèéìòù']+")).where((x) => x.isNotEmpty).toList();
    final trigrammi = <String>{};
    var ripete = false;
    for (var i = 0; i + 2 < parole.length; i++) {
      if (!trigrammi.add('${parole[i]} ${parole[i + 1]} ${parole[i + 2]}')) ripete = true;
    }
    if (ripete || parole.length < 4 || parole.length > 16 || !AehtraGioco.pulito(f)) return;
    setState(() => _aehtra = testoDellaGuida(f[0].toUpperCase() + f.substring(1)));
  }

  /// Testo da condividere: la parola segreta viene nascosta per non rovinarla agli altri.
  String get _condiviso {
    if (p.modo == Modo.daily) {
      final nodi = [
        for (final t in p.tentativi)
          if (t.percentuale == 100) '✦'
          else if (t.percentuale >= 75) '◆'
          else if (t.percentuale >= 40) '◇'
          else '·',
      ];
      final righe = <String>[
        for (var i = 0; i < nodi.length; i += 8) nodi.skip(i).take(8).join('─'),
      ];
      return [
        'Allusive · Daily ${p.risolta ? 'risolto' : 'non risolto'}',
        '${p.tentativi.length} tentativi · ${p.indiziUsati} indizi',
        ...righe,
        _linkSfida(p.enigma),
      ].join('\n');
    }
    final e = p.enigma;
    var t = _testo;
    for (final f in {...e.forme, e.parola}..removeWhere((x) => x.length < 3)) {
      t = t.replaceAll(RegExp(RegExp.escape(f), caseSensitive: false), '★' * f.length);
    }
    final esito = p.risolta ? '✦ trovata in ${p.tentativi.length} tentativi e ${p.indiziUsati} indizi' : '✦ non trovata';
    return 'Allusive · ${p.modo == Modo.daily ? 'Daily' : 'una parola'} $esito\n\n$t';
  }

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: const Color(0x1A71E1F4),
          border: Border.all(color: kCiano.withValues(alpha: .45)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('IL TUO PERCORSO',
                  style: const TextStyle(color: kCiano, fontSize: 10.5, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(_testo, style: const TextStyle(color: kTesto, fontSize: 14, height: 1.35, fontStyle: FontStyle.italic)),
              if (_aehtra != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Surrexi: «$_aehtra»', style: const TextStyle(color: kCiano, fontSize: 13.5, height: 1.3)),
                ),
            ]),
          ),
          Builder(
            builder: (b) => IconButton(
              tooltip: 'Condividi',
              onPressed: () => condividi(b, _condiviso),
              icon: const Icon(Icons.ios_share, color: kCiano, size: 21),
            ),
          ),
        ]),
      );
}
