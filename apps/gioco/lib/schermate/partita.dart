import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../widget/cosmetici.dart';
import '../widget/costellazione_tentativi.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/aehtra_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../versione.dart';
import '../servizi/qualita_vfx.dart';
import '../widget/ritratto_vivo.dart';
import '../widget/avatar.dart';
import '../widget/orbi.dart';
import '../widget/vfx_cosmici.dart';
import '../widget/tastiera.dart';
import '../widget/voto_enigma.dart';
import 'fine.dart';

/// La partita, nello stile del gioco web, con più visibilità: tutti gli indizi svelati
/// e tutti i tentativi restano sempre a vista sopra la tastiera.
class SchermataPartita extends StatefulWidget {
  /// Partita a tutto schermo (1/12/2026): misura l'altezza libera e rimpicciolisce, in quest'ordine,
  /// orbe, nastro dei personaggi e tasti, finché indizi e tentativi hanno sempre almeno 2 righe.
  /// Restituisce (diametro dell'orbe, altezza del nastro o 0 se nascosto, altezza massima di un tasto).
  static (double, double, double) misurePartita(double h, bool conTentativi) {
    double fisso(double d, double n, double k) =>
        24 + d * 1.05 + 8 + (conTentativi ? 22 : 0) + 17 + 6 + n + 6 + 6 + 50 + 8 + 5 * k + 16 + 8 + 50;
    const minimoLista = 96.0;
    final passi = <(double, double, double)>[
      (112, 70, 48), (112, 70, 44), (90, 70, 44), (90, 57, 44), (72, 57, 42), (72, 57, 40),
      (72, 0, 40), (58, 0, 38), (58, 0, 36), (50, 0, 34), (44, 0, 32), (40, 0, 30),
    ];
    for (final p in passi) {
      if (fisso(p.$1, p.$2, p.$3) + minimoLista <= h) return p;
    }
    return passi.last;
  }

  final Gioco gioco;
  final Enigma enigma;
  final Modo modo;

  /// Titolo da mostrare al posto di quello della modalità (es. «FILO · 2/5», «SFIDA DI LOKI»).
  final String? titolo;

  /// Chiamato a fine partita con il risultato (sfide tra amici, Detective…).
  final void Function(Partita p)? onFine;

  /// Lampo: tempo massimo; allo scadere l'enigma si chiude da solo.
  final Duration? limite;

  /// Dopo ogni tentativo (duello dal vivo: si manda il progresso all'avversario).
  final void Function(Partita p)? onMossa;

  /// Riquadro in più sotto il titolo (es. l'avversario del duello che gioca in diretta).
  final Widget? sopra;
  final ValueNotifier<bool>? duelloConcluso;
  const SchermataPartita(
      {super.key,
      required this.gioco,
      required this.enigma,
      required this.modo,
      this.titolo,
      this.onFine,
      this.limite,
      this.onMossa,
      this.duelloConcluso, this.sopra});
  @override
  State<SchermataPartita> createState() => _SchermataPartitaState();
}

class _SchermataPartitaState extends State<SchermataPartita> {
  late final Partita _p = Partita(widget.enigma, widget.gioco.sasd, modo: widget.modo, difficolta: widget.gioco.difficoltaDi(widget.enigma));
  final Map<int, bool> _voti = {};
  String _scritto = '';
  EventoVfx? _eventoVfx;
  int _sequenzaVfx = 0;
  void _impulso(EventoVfx e) { _eventoVfx = e; _sequenzaVfx++; }
  String? _avviso, _sconosciuta;

  /// «bicchere → bicchiere»: la correzione fatta dal gioco, mostrata finché non si scrive di nuovo.
  String? _corretta;
  int _indiceIndizio = 0;
  bool _sbloccoInCorso = false;
  final _segnalate = <String>{};

  int get _numeroIndizi => _p.indiziVisibili + _p.extraSvelati;

  void _ruotaIndizio(int verso) {
    if (_numeroIndizi < 2) return;
    setState(() => _indiceIndizio = (_indiceIndizio + verso) % _numeroIndizi);
  }
  /// Idea 16: indizi personali chiesti ad Aethra (30 monete l'uno).
  final List<String> _sussurri = [];
  bool _chiedendo = false, _aehtraCommenta = false;
  Commento? _commento;

  /// Dopo qualche secondo la battuta resta nel nastro ma più tenue, finché non arriva la prossima.
  bool _spento = false;
  static const _benvenuto = Commento(Personaggio.nova, 'Leggi l\'indizio e prova una parola: ti dico quanto sei vicino.');
  int _chiaveCommento = 0;

  Regista get _regista => widget.gioco.regista;
  int get _risolti => widget.gioco.progressi.risolti.length;

  /// Frasi di Aethra che partono dai tentativi sbagliati (idea 2): (tentativo, frase).
  final List<(String, String)> _ponti = [];
  static int _partiteAperte = 0;

  /// Lampo: secondi rimasti (null se la partita non ha un limite).
  int? _restano;
  Timer? _orologio;

  @override
  void initState() {
    super.initState();
    widget.duelloConcluso?.addListener(_esitoRemoto);
    if (widget.limite != null) {
      _restano = widget.limite!.inSeconds;
      _orologio = Timer.periodic(const Duration(seconds: 1), (t) async {
        if (!mounted || _p.finita) {
          t.cancel();
          return;
        }
        setState(() => _restano = _restano! - 1);
        if (_restano! <= 5 && _restano! > 0) Effetti.vibra(1);
        if (_restano! <= 0) {
          t.cancel();
          _p.arrenditi();
          setState(() {});
          await _concludi();
        }
      });
    }
    _partiteAperte++;
    Effetti.avviaMusica();
    // idea 28: se la parola è del campo di un personaggio, è lui a presentarsi e a guidare la partita
    final spec = _regista.inizia(widget.gioco.temaDi(widget.enigma), _risolti);
    if (spec != null) {
      Future<void>.delayed(const Duration(milliseconds: 1400), () {
        if (mounted && _p.tentativi.isEmpty) _mostra(spec);
      });
    } else if (_partiteAperte % 3 == 1) {
      // i personaggi ricordano le partite passate (idea 7): un saluto ogni tanto, non sempre
      Future<void>.delayed(const Duration(milliseconds: 1400), () {
        if (mounted && _p.tentativi.isEmpty) _mostra(_saluto());
      });
    }
  }

  void _esitoRemoto() {
    if (!mounted || _uscendo || _p.finita || widget.duelloConcluso?.value != true) return;
    final rotta = ModalRoute.of(context);
    if (rotta == null || !rotta.isActive) return;
    Navigator.of(context).popUntil((r) => r == rotta);
    _chiudi();
  }

  Commento? _saluto() {
    final pr = widget.gioco.progressi;
    final r = pr.ricordi.where((x) => x['parola'] != widget.enigma.parola).firstOrNull;
    if (r == null) return null;
    final w = r['parola'], n = r['tentativi'] as int? ?? 0;
    final quando = r['quando'] == Progressi.giorno(DateTime.now()) ? 'Poco fa' : 'L\'ultima volta';
    if (r['risolta'] != true) {
      return Commento(Personaggio.loki, '$quando «$w» ti ha battuto. Vediamo se questa la trovi.');
    }
    if (n <= 3) return Commento(Personaggio.nova, '$quando hai trovato «$w» in $n tentativi. Stesso passo?');
    if (n >= 10) return Commento(Personaggio.atlas, '«$w» ti chiese $n tentativi. Oggi guarda bene gli indizi.');
    if (pr.serieDaily >= 3) return Commento(Personaggio.nova, 'Serie di ${pr.serieDaily} giorni: si vede che ci tieni.');
    return Commento(Personaggio.atlas, '$quando: «$w» in $n tentativi. Ricomincio a contare.');
  }

  @override
  void dispose() {
    widget.duelloConcluso?.removeListener(_esitoRemoto);
    Effetti.vicinanza(0);
    _orologio?.cancel();
    super.dispose();
  }

  Future<void> _sussurro() async {
    final g = widget.gioco, pr = g.progressi, e = widget.enigma;
    if (_chiedendo || _p.finita) return;
    if (pr.monete < 30) {
      setState(() => _avviso = 'Servono 30 monete per un indizio di Aethra');
      return;
    }
    setState(() => _chiedendo = true);
    final visti = [for (var i = 0; i < _p.indiziVisibili; i++) e.indizi[i], ..._sussurri];
    final tentati = [for (final t in _p.classifica.take(5)) t.parola];
    String? t = await g.aehtra.chiedi(
        'Sei Aethra e conduci un gioco di parole. Il giocatore deve indovinare la parola «${e.parola}». '
        'Indizi già visti: ${visti.join(' / ')}. Parole già provate: ${tentati.join(', ')}. '
        'Scrivi UN indizio nuovo e diverso, al massimo 14 parole, in italiano, senza scrivere la parola né parole con la stessa radice. '
        'Rispondi solo con l\'indizio.',
        massimo: 60,
        attesa: const Duration(seconds: 10),
        temperatura: .7);
    if (t != null && !AehtraGioco.nonSvela(t, e.parola, e.forme)) t = null;
    if (t == null && tentati.isNotEmpty) {
      // senza Aethra: una parola ponte calcolata dal gioco tra il tentativo migliore e la soluzione
      final ponte = g.sasd.ponte(tentati.first, e.parola, escludi: {...tentati});
      if (ponte != null) t = 'Da «${tentati.first}» passa per «$ponte».';
    }
    if (!mounted) return;
    setState(() {
      _chiedendo = false;
      if (t == null) {
        _avviso = 'Aethra ora non risponde: nessuna moneta spesa';
      } else {
        pr.monete -= 30;
        pr.movimentoMonete?.call('spesa:indizio-aethra', 30, null);
        _sussurri.add(t);
        _impulso(EventoVfx.indizio);
      }
    });
    if (t != null) await pr.salva();
  }

  final List<Commento> _codaCommenti = [];

  /// Un solo personaggio parla alla volta. Aethra può prendere il turno e gli altri
  /// commenti attendono in coda, così le battute non si coprono a vicenda.
  /// Aethra interviene per prima quando il pod ha già risposto in questa sessione.
  /// Se non è noto come disponibile, o non risponde rapidamente, parla il bot scelto dal Regista.
  Future<void> _mostraConPrioritaAethra(Commento fallback, Esito esito) async {
    final aehtra = widget.gioco.aehtra;
    if (aehtra.ultimoStato != 200 || _aehtraCommenta) {
      _mostra(fallback);
      return;
    }
    _aehtraCommenta = true;
    String? frase;
    try {
      final tentativo = esito.tentativo;
      frase = await aehtra.chiedi(
        'Sei Aethra, guida del gioco AFFINITY. Rispondi con una sola battuta naturale in italiano, massimo 14 parole. '
        'Il giocatore ha provato «${tentativo?.parola ?? ''}» con affinità ${tentativo?.percentuale.toStringAsFixed(0) ?? '0'}%. '
        'Indizi già visibili: ${widget.enigma.indizi.take(_p.indiziVisibili).join(' / ')}. '
        '${esito.tipo == TipoEsito.risolto ? 'Ha trovato la parola: congratulati con una frase personale.' : 'Commenta la direzione o incoraggialo con un suggerimento indiretto.'} '
        'Non nominare la soluzione, non rivelare la risposta, non usare frasi generiche ripetute.',
        massimo: 64,
        attesa: const Duration(seconds: 2),
        temperatura: .65,
      );
    } catch (_) {
      frase = null;
    } finally {
      _aehtraCommenta = false;
    }
    if (!mounted) return;
    if (frase != null && frase.isNotEmpty &&
        AehtraGioco.nonSvela(frase, widget.enigma.parola, widget.enigma.forme)) {
      _mostra(Commento(Personaggio.aehtra, frase));
    } else {
      _mostra(fallback);
    }
  }

  void _mostra(Commento? c) {
    if (c == null) return;
    if (_commento != null && !_spento) {
      // Finisci la frase corrente. Le risposte di Aethra precedono gli altri bot.
      if (c.chi.id == 'aehtra') {
        final primoBot = _codaCommenti.indexWhere((m) => m.chi.id != 'aehtra');
        _codaCommenti.insert(primoBot < 0 ? _codaCommenti.length : primoBot, c);
      } else {
        _codaCommenti.add(c);
      }
      return;
    }
    _visualizzaCommento(c);
  }

  void _visualizzaCommento(Commento c) {
    setState(() {
      _commento = c;
      _spento = false;
      _chiaveCommento++;
    });
    final chiave = _chiaveCommento;
    Future<void>.delayed(const Duration(milliseconds: 5200), () {
      if (!mounted || chiave != _chiaveCommento) return;
      if (_codaCommenti.isNotEmpty) {
        final prossimo = _codaCommenti.removeAt(0);
        _visualizzaCommento(prossimo);
      } else {
        setState(() => _spento = true);
      }
    });
  }

  Future<void> _prova() async {
    final t = _scritto.trim();
    if (t.isEmpty) return;
    final e = _p.prova(t);
    if (e.tipo == TipoEsito.sconosciuta) widget.gioco.segnaSconosciuta(t);
    setState(() {
      _corretta = e.correttaDa != null && e.tentativo != null ? '«${e.correttaDa}» → ${e.tentativo!.parola}' : null;
      _sconosciuta = e.tipo == TipoEsito.sconosciuta ? t : null;
      _avviso = switch (e.tipo) {
        TipoEsito.ripetuto => '«${e.tentativo!.parola}» l\'hai già provata',
        TipoEsito.sconosciuta => 'Non conosco «$t»: prova un\'altra parola',
        _ => null,
      };
      _scritto = '';
      if (e.tipo == TipoEsito.risolto) {
        _impulso(_p.tentativi.length == 1 && _p.indiziUsati == 1 ? EventoVfx.perfetto : EventoVfx.soluzione);
      } else if (e.tipo == TipoEsito.valido) {
        _impulso(e.tentativo!.percentuale >= 60 ? EventoVfx.vicino : EventoVfx.freddo);
      }
    });
    if (e.tipo == TipoEsito.risolto) {
      Effetti.vibra(3);
      Effetti.suono('trovata');
    } else if (e.tipo == TipoEsito.valido) {
      final pct = e.tentativo!.percentuale;
      Effetti.vibra(pct >= 70 ? 2 : 1);
      Effetti.suono(pct >= 60 ? 'vicino' : 'freddo');
    }
    if (_p.classifica.isNotEmpty) Effetti.vicinanza(_p.classifica.first.percentuale);
    final intervento = _regista.dopo(_p, e, risolti: _risolti);
    if (intervento != null) unawaited(_mostraConPrioritaAethra(intervento, e));
    widget.onMossa?.call(_p);
    if (_p.finita) await _concludi();
  }

  Future<void> _concludi({bool mostraFine = true}) async {
    final r = await widget.gioco.fine(_p);
    widget.onFine?.call(_p);
    if (!_p.risolta) Effetti.suono('persa');
    Effetti.vicinanza(0);
    if (!mounted) return;
    if (!mostraFine || widget.duelloConcluso != null) {
      await _chiudi(true);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final prossimo = await mostraFineGioco(context, _p, widget.gioco, r);
    if (!mounted) return;
    await _chiudi(prossimo);
  }

  String _effettoPremio({bool extra = false}) {
    final prima = _p.anteprimaPremio();
    final dopo = _p.anteprimaPremio(indiziInPiu: extra ? 0 : 1, extraInPiu: extra ? 1 : 0);
    return 'Se trovi la parola al prossimo tentativo, il premio base passa da '
        '${prima.punti} a ${dopo.punti} punti e da ${prima.monete} a ${dopo.monete} monete.';
  }

  Future<void> _indizio() async {
    if (!_p.altriIndizi || _p.finita || _sbloccoInCorso) return;
    _sbloccoInCorso = true;
    try {
      final confermato = await _conferma('Sbloccare un indizio?', _effettoPremio(), 'Sblocca');
      if (!mounted || !confermato || !_p.altriIndizi || _p.finita) return;
      setState(() {
        _p.mostraIndizio();
        _indiceIndizio = _numeroIndizi - 1;
        _impulso(EventoVfx.indizio);
      });
      _mostra(_regista.indizio(_p.indiziVisibili));
      _ponteDalTentativo();
    } finally {
      _sbloccoInCorso = false;
    }
  }

  Future<void> _segnalaTentativo(String parola, double? percentuale) async {
    if (!widget.gioco.account.registrato) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Accedi per inviare una segnalazione.')));
      return;
    }
    final valutazione = percentuale == null ? 'Parola sconosciuta' : formattaPct(percentuale);
    if (_segnalate.contains(parola)) return;
    final confermato = await _conferma('Segnala valutazione', '«$parola» · $valutazione', 'Invia');
    if (!mounted || !confermato || !_segnalate.add(parola)) return;
    try {
      final versione = await VersioneApp.installata;
      final (_, errore) = await widget.gioco.account.acc('segnala-problema', {
        'testo': 'Valutazione AFFINITY. Enigma ${widget.enigma.id}. Tentativo: «$parola». Esito: $valutazione.',
        'dove': 'Affinità in partita',
        'versione': versione?.completa ?? '',
      });
      if (errore != null) _segnalate.remove(parola);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errore ?? 'Segnalazione inviata.')));
    } catch (_) {
      _segnalate.remove(parola);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invio non riuscito. Riprova.')));
    }
  }

  void _mostraTentativi({Tentativo? evidenzia}) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .78,
        child: SafeArea(
          top: false,
          child: Column(children: [
            ListTile(
              title: Text('Tentativi (${_p.tentativi.length})', style: serif(22)),
              trailing: IconButton(tooltip: 'Chiudi', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  for (final t in [if (evidenzia != null) evidenzia, ..._p.tentativi.reversed.where((t) => t != evidenzia)])
                    _RigaTentativo(
                      pista: evidenzia == t,
                      t: t,
                      ultimo: t == _p.tentativi.last,
                      onSegnala: () {
                        Navigator.pop(context);
                        _segnalaTentativo(t.parola, t.percentuale);
                      },
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// Idea 2: Aethra scrive una frase che parte dal tuo ultimo tentativo sbagliato
  /// e ti orienta verso la parola, senza svelarla.
  Future<void> _ponteDalTentativo() async {
    // con moderazione: al massimo 2 per partita, solo dal 2° tentativo e solo se il tentativo è a metà strada.
    // La parola-ponte la calcola il gioco con i suoi vettori (non la inventa Aethra): è sempre una parola vera
    // vicina sia al tentativo sia alla soluzione.
    if (_p.tentativi.length < 2 || _ponti.length >= 2) return;
    final t = _p.tentativi.last;
    if (_ponti.any((x) => x.$1 == t.parola) || t.percentuale < 12 || t.percentuale > 85) return;
    final e = widget.enigma;
    final escludi = {...e.forme, for (final x in _p.tentativi) x.parola};
    final w = widget.gioco.sasd.ponte(t.parola, e.parola, escludi: escludi);
    if (w == null || !mounted || _p.finita) return;
    if (!AehtraGioco.nonSvela(w, e.parola, e.forme) || !AehtraGioco.pulito(w)) return;
    final frase = t.percentuale >= 50
        ? '«${t.parola}» è vicinissima. Pensa a «$w»: sei a un passo.'
        : 'Da «${t.parola}» passa per «$w»: la strada è quella.';
    setState(() => _ponti.add((t.parola, frase)));
  }

  void _votaPonte(String tentativo, String frase, bool buono) {
    widget.gioco.feedback.aggiungi({
      'tipo': 'ponte_voto',
      'enigma': widget.enigma.id,
      'parola': widget.enigma.parola,
      'tentativo': tentativo,
      'frase': frase,
      'voto': buono ? 1 : -1,
    });
    if (!buono) setState(() => _ponti.removeWhere((x) => x.$1 == tentativo));
  }

  static const prezzoExtra = 30;

  /// Indizio extra oltre al quinto: con un gettone, un video (mai nel Daily) o con le monete.
  Future<void> _extra() async {
    if (!_p.altriExtra || _sbloccoInCorso) return;
    _sbloccoInCorso = true;
    try {
    final pr = widget.gioco.progressi;
    final daily = widget.modo == Modo.daily;
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => Padding(
        padding: const EdgeInsets.all(10),
        child: Pannello(
          raggio: 22,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Indizio extra', style: serif(22)),
            const SizedBox(height: 4),
            Text('Hai già tutti e 5 gli indizi. Sblocca un aiuto in più (${_p.extraSvelati + 1} di ${_p.indiziExtra.length}).',
                style: const TextStyle(color: kSmorto)),
            const SizedBox(height: 8),
            Text(_effettoPremio(extra: true), style: const TextStyle(color: kTesto)),
            const SizedBox(height: 14),
            if (!daily) ...[
              PulsanteOro('▶  Guarda un video', onTap: () => Navigator.pop(c, 'video')),
              const SizedBox(height: 10),
            ],
            if (pr.gettoni > 0) ...[
              PulsanteOro('🎟  Usa un gettone (ne hai ${pr.gettoni})', onTap: () => Navigator.pop(c, 'gettone')),
              const SizedBox(height: 10),
            ],
            PulsanteScuro(
              icona: Icons.stars_rounded,
              testo: 'Usa $prezzoExtra monete (ne hai ${pr.monete})',
              onTap: pr.monete >= prezzoExtra ? () => Navigator.pop(c, 'monete') : null,
            ),
            if (daily)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Nel Daily niente video: è uguale per tutti.', style: TextStyle(color: kSmorto, fontSize: 12.5)),
              ),
          ]),
        ),
      ),
    );
    if (!mounted || scelta == null || !_p.altriExtra) return;
    var ok = false;
    if (scelta == 'video') {
      ok = await widget.gioco.pubblicita.guarda();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Nessun video disponibile in questo momento, riprova tra poco.'), backgroundColor: Color(0xFF241C3A)));
      }
    } else if (scelta == 'gettone') {
      ok = await pr.usaGettone();
    } else {
      ok = await pr.spendi(prezzoExtra);
    }
    if (ok && mounted && _p.altriExtra) {
      setState(() {
        _p.mostraExtra();
        _indiceIndizio = _numeroIndizi - 1;
      });
    }
    } finally {
      _sbloccoInCorso = false;
    }
  }

  Future<bool> _conferma(String titolo, String testo, String si) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: const Color(0xFF1C1838),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBordoOro)),
          title: Text(titolo, style: serif(20)),
          content: Text(testo, style: const TextStyle(color: kSmorto)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
            SizedBox(width: 110, child: PulsanteOro(si, altezza: 42, dimensione: 15, onTap: () => Navigator.pop(c, true))),
          ],
        ),
      ) ??
      false;

  Future<void> _rivela() async {
    if (_p.finita) return;
    if (await _conferma('Sei sicuro?', 'La parola verrà rivelata e la partita non darà punti.', 'Rivela')) {
      setState(_p.arrenditi);
      await _concludi();
    }
  }

  bool _uscendo = false;
  bool get _daVotare => !_uscendo && !_p.finita && !widget.gioco.progressi.votiEnigmi.containsKey(widget.enigma.id);

  /// Uscita con Indietro (o lo scorrimento indietro): prima chiede 👍/👎 sull'enigma, se non l'ha già votato.
  Future<void> _esci() async {
    if (_daVotare && !await chiediVotoUscita(context, widget.gioco, widget.enigma)) return;
    await _chiudi();
  }

  /// Esce dalla schermata: prima ricostruisce, così il blocco dell'uscita (PopScope) sa che si può.
  Future<void> _chiudi([Object? risultato]) async {
    if (!mounted || _uscendo) return;
    _uscendo = true;
    setState(() {});
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop(risultato);
  }

  Future<void> _salta() async {
    if (_p.finita) return;
    final ok = _daVotare
        ? await chiediVotoUscita(context, widget.gioco, widget.enigma, esci: 'Salta')
        : await _conferma('Saltare l\'enigma?', 'Passi al prossimo senza scoprire la parola.', 'Salta');
    if (ok) {
      _p.arrenditi();
      await _concludi(mostraFine: false);
    }
  }

  void _vota(int i, bool buono) {
    if (_voti[i] == buono) return;
    setState(() => _voti[i] = buono);
    widget.gioco.feedback.aggiungi({
      'tipo': 'indizio_voto',
      'enigma': widget.enigma.id,
      'indizio': i + 1,
      'testo': widget.enigma.indizi[i],
      'voto': buono ? 1 : -1,
    });
  }

  String get _titolo => widget.titolo ?? switch (widget.modo) {
        Modo.filo => 'FILO TEMATICO',
        Modo.daily => 'DAILY',
        Modo.aehtra => 'NUOVO ENIGMA',
        Modo.classic => 'CLASSICA · ${_risolti + 1}',
      };

  @override
  Widget build(BuildContext context) {
    final ultimo = _p.tentativi.isEmpty ? null : _p.tentativi.last;
    final pr = widget.gioco.progressi;
    final schermo = MediaQuery.sizeOf(context);
    final compatta = schermo.height < 700;
    final misure = SchermataPartita.misurePartita(schermo.height - MediaQuery.paddingOf(context).vertical, ultimo != null);
    final diametroOrbe = math.min(compatta || schermo.width < 365 ? 82.0 : 112.0, misure.$1);
    final indizi = [
      for (var i = 0; i < _p.indiziVisibili; i++)
        _Indizio(numero: i + 1, testo: widget.enigma.indizi[i], recente: i == _numeroIndizi - 1,
          voto: _voti[i], onVoto: (b) => _vota(i, b)),
      for (var i = 0; i < _p.extraSvelati; i++)
        _Indizio(numero: _p.indiziTotali + i + 1, testo: _p.indiziExtra[i], recente: i == _p.extraSvelati - 1, extra: true),
    ];
    return PopScope(
      canPop: !_daVotare,
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) _esci();
      },
      child: Scaffold(
        backgroundColor: kInchiostro,
        body: ScieDito(
          scia: sceltaCosmetica(pr, 'scie'),
          child: Stack(fit: StackFit.expand, children: [
            Cosmo(scena: 'osservatorio', lettura: true, intensitaNebulosa: .1, 
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: LayoutBuilder(builder: (context, box) {
                    final campi = [
                      Row(children: [
                        _Indietro(onTap: _esci),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_titolo, style: serif(17, color: kOro), maxLines: 2, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 8),
                        if (_restano != null)
                          Text('⚡ ${_restano! ~/ 60}:${(_restano! % 60).toString().padLeft(2, '0')}',
                            style: TextStyle(color: _restano! <= 10 ? const Color(0xFFFF7A7A) : kOroChiaro, fontWeight: FontWeight.w800))
                        else
                          Monete(pr.monete, dimensione: 15),
                      ]),
                      if (widget.sopra != null) widget.sopra!,
                      const SizedBox(height: 6),
                      RiquadroAffinita(
                        diametro: diametroOrbe,
                        tentativi: _p.tentativi,
                        orbe: Stack(alignment:Alignment.center,children:[
                          OrbAffinita(percentuale: ultimo?.percentuale ?? 0, parola: ultimo?.parola,
                            dimensione: diametroOrbe, evento: _eventoVfx, sequenza: _sequenzaVfx),
                          if (_p.tentativi.length >= 2 && ultimo != null)
                            Positioned(bottom:1,child:_Variazione(key:ValueKey(ultimo.ordine),
                              delta:ultimo.percentuale-_p.tentativi[_p.tentativi.length-2].percentuale)),
                        ]),
                      ),
                      if (ultimo != null) _CaldoFreddo(pct: ultimo.percentuale, migliore: _p.classifica.first, apri: () => _mostraTentativi(evidenzia: _p.classifica.first)),
                      const SizedBox(height: 4),
                      _RulloIndizi(indizi: indizi, indice: _indiceIndizio, onRuota: _ruotaIndizio),
                      _Gemme(totali: _p.indiziTotali, accese: _p.indiziVisibili),
                      if (!_spento)
                        _Nastro(
                          commento: _commento ?? _benvenuto, chiave: _chiaveCommento,
                          spento: _spento, compatto: compatta,
                          umore: _commento != null && !_spento ? StatoVivo.parla : _p.risolta ? StatoVivo.felice : ultimo == null ? StatoVivo.riposo : StatoVivo.pensa,
                        ),
                      for (final t in _sussurri.reversed) _Sussurro(testo: t),
                      for (final (tentato, frase) in _ponti.reversed)
                        _Ponte(tentativo: tentato, frase: frase, onVoto: (b) => _votaPonte(tentato, frase, b)),
                      if (!_p.finita && _p.tentativi.length >= 3)
                        TextButton.icon(
                          onPressed: _chiedendo ? null : _sussurro,
                          icon: const Icon(Icons.auto_awesome, color: kCiano, size: 18),
                          label: Text(_chiedendo ? 'Aethra ci pensa…' : 'Chiedi un indizio ad Aethra · 30 🪙'),
                        ),
                    ];
                    final comandi = [
                      if (ultimo != null)
                        Row(children: [
                          Expanded(child: SizedBox(height: 40, child: ListView.separated(
                            scrollDirection: Axis.horizontal, reverse: true,
                            itemCount: _p.tentativi.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 6),
                            itemBuilder: (_, index) {
                              final t = _p.tentativi[_p.tentativi.length - 1 - index];
                              return Center(child: DecoratedBox(decoration: BoxDecoration(
                                color: const Color(0xF41B1932), borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: coloreAffinita(t.percentuale))),
                                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  child: Text('${t.parola} · ${formattaPct(t.percentuale)}',
                                    style: const TextStyle(color: kTesto, fontSize: 13)))));
                            },
                          ))),
                          IconButton(onPressed: _mostraTentativi, tooltip: 'Tutte le parole usate',
                            icon: const Icon(Icons.history, color: kOroChiaro)),
                        ]),
                      Row(children: [
                        Expanded(
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: const Color(0xFF110E26),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: _avviso != null ? kArancio : kBordoOro),
                            ),
                            child: Text(
                              _avviso ?? (_scritto.isEmpty ? (_corretta != null ? 'Corretta: $_corretta' : 'Inserisci una parola…') : _scritto),
                              maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: _avviso == null && (_scritto.isNotEmpty || _corretta == null) ? 16 : 13,
                                  color: _avviso != null ? kArancio : (_scritto.isEmpty && _corretta != null ? kCiano : kTesto)),
                            ),
                          ),
                        ),
                        if (_avviso != null && _sconosciuta != null)
                          IconButton(
                            tooltip: 'Segnala parola sconosciuta',
                            onPressed: () => _segnalaTentativo(_sconosciuta!, null),
                            icon: const Icon(Icons.flag_outlined),
                          ),

                      ]),
                      const SizedBox(height: 6),
                    Tastiera(
                      ampia: !compatta,
                      altezzaTasto: misure.$3,
                      attiva: !_p.finita,
                      onLettera: (l) => setState(() {
                        _avviso = null;
                        _corretta = null;
                        if (_scritto.length < 30) _scritto += l;
                      }),
                      onCancella: () => setState(() {
                        _avviso = null;
                        if (_scritto.isNotEmpty) _scritto = _scritto.substring(0, _scritto.length - 1);
                      }),
                      onInvio: _prova,
                      onDettata: (w) {
                        if (_p.finita || !mounted) return false;
                        setState(() {
                          _avviso = null;
                          _scritto = w;
                        });
                        _prova();
                        return !_p.finita;
                      },
                    ),
                      const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                          child: _p.altriIndizi || !_p.altriExtra
                              ? PulsanteScuro(
                                  icona: Icons.lightbulb_outline,
                                  testo: 'Indizio',
                                  evidenziato: _p.altriIndizi,
                                  onTap: _p.altriIndizi && !_p.finita ? _indizio : null)
                              : PulsanteScuro(
                                  icona: Icons.add_circle_outline,
                                  testo: pr.gettoni > 0 ? 'Extra · 🎟${pr.gettoni}' : 'Extra',
                                  evidenziato: true,
                                  onTap: !_p.finita ? _extra : null)),
                      const SizedBox(width: 8),
                      Expanded(child: PulsanteScuro(icona: Icons.visibility_outlined, testo: 'Rivela', onTap: _p.finita ? null : _rivela)),
                      if (widget.modo != Modo.daily) ...[
                        const SizedBox(width: 8),
                        Expanded(child: PulsanteScuro(icona: Icons.skip_next_outlined, testo: 'Salta', onTap: _p.finita ? null : _salta)),
                      ],
                    ]),
                      const SizedBox(height: 4),
                    ];
                    // Su display bassi o con testo molto ingrandito anche i comandi scorrono.
                    if (box.maxHeight < 460 || MediaQuery.textScalerOf(context).scale(14) > 21) {
                      return ListView(children: [...campi, ...comandi]);
                    }
                    return Column(children: [
                      Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 6), children: campi)),
                      ...comandi,
                    ]);
                  }),
                ),
              ),
            ),
            if (_p.tentativi.isEmpty)
              IgnorePointer(child: IngressoCosmetico(ingresso: sceltaCosmetica(pr, 'ingressi'))),
          ]),
        ),
      ),
    );
  }
}

class _RulloIndizi extends StatelessWidget {
  final List<Widget> indizi;
  final int indice;
  final ValueChanged<int> onRuota;

  const _RulloIndizi({required this.indizi, required this.indice, required this.onRuota});

  @override
  Widget build(BuildContext context) {
    if (indizi.isEmpty) return const SizedBox.shrink();
    final posizione = indice.clamp(0, indizi.length - 1);
    final attivo = indizi.length > 1;
    return GestureDetector(
      onVerticalDragEnd: attivo ? (gesto) {
        final v = gesto.primaryVelocity ?? 0;
        if (v.abs() > 30) onRuota(v < 0 ? 1 : -1);
      } : null,
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: 'Indizio precedente', onPressed: attivo ? () => onRuota(-1) : null,
            icon: const Icon(Icons.keyboard_arrow_down)),
          Semantics(liveRegion: true, child: Text('Indizio ${posizione + 1} di ${indizi.length}', style: const TextStyle(color: kCiano))),
          IconButton(tooltip: 'Indizio successivo', onPressed: attivo ? () => onRuota(1) : null,
            icon: const Icon(Icons.keyboard_arrow_up)),
        ]),
        ClipRect(child: ValueListenableBuilder<QualitaVfx>(
          valueListenable: GraficaVfx.qualita,
          builder: (context, qualita, _) {
            final riduci = MediaQuery.disableAnimationsOf(context) || qualita == QualitaVfx.eco;
            return AnimatedSwitcher(
              duration: riduci ? Duration.zero : const Duration(milliseconds: 280),
              transitionBuilder: (child, animazione) => AnimatedBuilder(
                animation: animazione,
                child: child,
                builder: (context, contenuto) {
                  final fase = 1 - animazione.value;
                  final verso = animazione.status == AnimationStatus.reverse ? -1.0 : 1.0;
                  final matrice = Matrix4.identity()
                    ..setEntry(3, 2, .002)
                    ..translate(0.0, verso * fase * 44)
                    ..rotateX(verso * fase * .9);
                  return Opacity(opacity: animazione.value, child: Transform(transform: matrice, alignment: Alignment.center, child: contenuto));
                },
              ),
              child: KeyedSubtree(key: ValueKey(posizione), child: indizi[posizione]),
            );
          },
        )),
      ]),
    );
  }
}

class _Indietro extends StatelessWidget {
  final VoidCallback onTap;
  const _Indietro({required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF8A7049)),
              color: const Color(0x55241C3A),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.arrow_back, color: kOroChiaro, size: 18),
              SizedBox(width: 6),
              Text('Indietro', style: TextStyle(color: kOroChiaro, fontSize: 16, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

/// Le gemme a rombo degli indizi (hintgems del web).
class _Gemme extends StatelessWidget {
  final int totali, accese;
  const _Gemme({required this.totali, required this.accese});
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < totali; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: i < accese ? null : const Color(0xFF201C38),
                  gradient: i < accese ? const LinearGradient(colors: [Color(0xFFB9A0FF), Color(0xFF5334A4)]) : null,
                  border: Border.all(color: i < accese ? const Color(0xFFE0CEFF) : const Color(0xFF8D7BA8)),
                  boxShadow: i < accese ? const [BoxShadow(color: Color(0xFFA581FF), blurRadius: 9)] : null,
                ),
              ),
            ),
          ),
      ]);
}

/// Frase di Aethra che parte da un tentativo sbagliato (idea 2).
class _Ponte extends StatelessWidget {
  final String tentativo, frase;
  final void Function(bool) onVoto;
  const _Ponte({required this.tentativo, required this.frase, required this.onVoto});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: const Color(0x2271E1F4),
          border: Border.all(color: kCiano.withValues(alpha: .6)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('SUGGERIMENTO · DA «${tentativo.toUpperCase()}»', style: const TextStyle(color: kCiano, fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Row(children: [
            Expanded(child: Text(frase, textAlign: TextAlign.right, style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.3, fontStyle: FontStyle.italic))),
            _Pollice(icona: Icons.thumb_up_alt_outlined, scelto: false, onTap: () => onVoto(true)),
            const SizedBox(width: 4),
            _Pollice(icona: Icons.thumb_down_alt_outlined, scelto: false, onTap: () => onVoto(false)),
          ]),
        ]),
      );
}

class _Sussurro extends StatelessWidget {
  final String testo;
  const _Sussurro({required this.testo});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: const Color(0x22B04DFF),
          border: Border.all(color: const Color(0x99C9A0FF)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          const Text('AETHRA TI SUSSURRA', style: TextStyle(color: Color(0xFFC9A0FF), fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(testo, textAlign: TextAlign.right, style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.3, fontStyle: FontStyle.italic)),
        ]),
      );
}

class _Indizio extends StatelessWidget {
  final int numero;
  final String testo;
  final bool recente;
  final bool extra;
  final bool? voto;
  final void Function(bool)? onVoto;
  const _Indizio({required this.numero, required this.testo, required this.recente, this.extra = false, this.voto, this.onVoto});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: recente ? [Color(0xFF283C72), Color(0xFF282052)] : [Color(0xFF242047), Color(0xFF18152D)]),
          border: Border.all(color: recente || extra ? kCiano.withValues(alpha: .8) : kBordoTasto),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(
              width: 30,
              child: Text(extra ? '+' : numero.toString().padLeft(2, '0'),
                  style: serif(17, color: extra ? kCiano : const Color(0xFFE8C68B), spacing: 0))),
          Expanded(
            child: Text(testo,
                style: TextStyle(fontSize: recente ? 17 : 15.5, height: 1.3, color: recente ? kTesto : const Color(0xFFDAD4EE))),
          ),
          if (onVoto != null) ...[
            _Pollice(icona: Icons.thumb_up_alt_outlined, scelto: voto == true, onTap: () => onVoto!(true)),
            const SizedBox(width: 4),
            _Pollice(icona: Icons.thumb_down_alt_outlined, scelto: voto == false, onTap: () => onVoto!(false)),
          ],
        ]),
      );
}

class _Pollice extends StatelessWidget {
  final IconData icona;
  final bool scelto;
  final VoidCallback onTap;
  const _Pollice({required this.icona, required this.scelto, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 38,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scelto ? kOro : const Color(0xFF3F3578)),
            color: scelto ? const Color(0x33E9C88D) : const Color(0xFF1B1738),
          ),
          child: Icon(icona, size: 17, color: scelto ? kOro : const Color(0xFFF6C76C)),
        ),
      );
}

class _RigaTentativo extends StatelessWidget {
  final Tentativo t;
  final bool ultimo, pista;
  final VoidCallback onSegnala;
  const _RigaTentativo({required this.t, required this.ultimo, this.pista = false, required this.onSegnala});
  @override
  Widget build(BuildContext context) {
    final col = coloreAffinita(t.percentuale);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2.5),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: pista ? const Color(0x885B4930) : ultimo ? const Color(0x553B2E7A) : const Color(0x33161230),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: ultimo ? col.withValues(alpha: .8) : const Color(0x403F3578)),
      ),
      child: Row(children: [
        if (pista) const Icon(Icons.star_rounded, color: kOro),
        Expanded(child: Text(t.parola, style: const TextStyle(fontSize: 17, color: kTesto))),
        const SizedBox(width: 8),
        Text(formattaPct(t.percentuale), style: TextStyle(color: col, fontWeight: FontWeight.w700)),
        IconButton(tooltip: 'Segnala valutazione', onPressed: onSegnala, icon: const Icon(Icons.flag_outlined, size: 19)),
      ]),
    );
  }
}

/// Le battute arrivano da destra, nel loro spazio riservato sotto l'orbe.
class _Nastro extends StatelessWidget {
  final Commento commento;
  final int chiave;
  final bool spento, compatto;
  final StatoVivo umore;
  const _Nastro({
    required this.commento,
    required this.chiave,
    required this.spento,
    required this.compatto,
    this.umore = StatoVivo.riposo,
  });

  @override
  Widget build(BuildContext context) {
    final riduciMovimento = MediaQuery.disableAnimationsOf(context);
    final ingresso = switch (commento.chi.id) {
      'nova' => const Offset(.12, .20),
      'loki' => const Offset(.30, -.08),
      'aehtra' => const Offset(.06, 0),
      _ => const Offset(.16, 0),
    };
    final isAethra = commento.chi.id == 'aehtra';
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compatto ? 57 : 70),
      child: AnimatedSwitcher(
        layoutBuilder: (corrente, _) => corrente ?? const SizedBox.shrink(),
        duration: riduciMovimento ? Duration.zero : const Duration(milliseconds: 420),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween(begin: riduciMovimento ? Offset.zero : ingresso, end: Offset.zero).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
            child: ScaleTransition(
              scale: Tween<double>(begin: riduciMovimento ? 1 : .96, end: 1).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack)),
              child: child,
            ),
          ),
        ),
        child: AnimatedOpacity(
          key: ValueKey(chiave),
          opacity: spento ? 0 : 1,
          duration: riduciMovimento ? Duration.zero : const Duration(milliseconds: 900),
          child: ExcludeSemantics(
            excluding: spento,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(begin: Alignment.centerRight, end: Alignment.centerLeft,
                  colors: isAethra
                    ? const [Color(0xDD46346D), Color(0xEE17152E)]
                    : const [Color(0xDD26385A), Color(0xEE17152E)]),
                border: Border.all(color: isAethra ? kOro : kCiano.withValues(alpha: .64), width: isAethra ? 1.2 : .8),
                boxShadow: [BoxShadow(color: isAethra ? const Color(0x667C57E8) : const Color(0x443D8FC0), blurRadius: 16)],
              ),
              child: Row(children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(commento.chi.nome, style: const TextStyle(fontSize: 12, color: kOro, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      '«${commento.frase}»',
                      textAlign: TextAlign.right,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: compatto ? 14 : 16, height: 1.2, color: kTesto, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kBordoOro, width: 1.2)),
                child: RitrattoVivo(id: commento.chi.id, cerchio: compatto ? 43 : 54, stato: umore, battuta: chiave + 1),
              ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sotto la percentuale: quanto si scotta (freddo → bollente) e il miglior tentativo finora.
class _CaldoFreddo extends StatelessWidget {
  final double pct;
  final Tentativo migliore;
  final VoidCallback apri;
  const _CaldoFreddo({required this.pct, required this.migliore, required this.apri});
  static (String, Color) etichetta(double p) => switch (p) {
        >= 90 => ('🔥 Bollente!', const Color(0xFFFF5A3C)),
        >= 75 => ('Caldissimo', const Color(0xFFFF8A3C)),
        >= 60 => ('Caldo', const Color(0xFFFFB347)),
        >= 45 => ('Tiepido', const Color(0xFFF6C76C)),
        >= 25 => ('Fresco', const Color(0xFF9FD8F0)),
        _ => ('❄️ Freddo', const Color(0xFF71C8F4)),
      };
  @override
  Widget build(BuildContext context) {
    final (t, c) = etichetta(pct);
    return Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
      Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 13)),
      TextButton(style: TextButton.styleFrom(visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap, minimumSize: const Size(44,30)),
        onPressed: apri, child: Text('Pista migliore · ${migliore.parola} ${formattaPct(migliore.percentuale)}',
          textAlign: TextAlign.center, style: const TextStyle(color: kOroChiaro, fontSize: 13))),
    ]);
  }
}

class _Variazione extends StatelessWidget {
  final double delta;
  const _Variazione({super.key,required this.delta});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween:Tween(begin:1.0,end:0.0),duration:const Duration(seconds:3),
    builder:(_,v,child)=>v==0?const SizedBox.shrink():Opacity(
      opacity:MediaQuery.disableAnimationsOf(context)?1:(v*6).clamp(0,1).toDouble(),child:child),
    child:DecoratedBox(decoration:BoxDecoration(color:kInchiostro,borderRadius:BorderRadius.circular(10)),
      child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),
        child:Text('${delta>=0?"+":"−"}${delta.abs().toStringAsFixed(1).replaceAll(".",",")} pt',
          style:const TextStyle(color:kOroChiaro,fontWeight:FontWeight.bold,fontSize:11)))));
}
