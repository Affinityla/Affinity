import '../servizi/disponibilita_aethra.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import '../servizi/voci_classica.dart';
import '../widget/cosmetici.dart';
import '../widget/costellazione_tentativi.dart';
import '../widget/scia_record.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/aehtra_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../servizi/qualita_vfx.dart';
import '../tema.dart';
import '../versione.dart';
import '../widget/ritratto_vivo.dart';
import '../widget/sigillo_stellare.dart';
import '../widget/avatar.dart';
import '../widget/orbi.dart';
import '../widget/vfx_cosmici.dart';
import '../widget/tastiera.dart';
import '../widget/voto_enigma.dart';
import 'fine.dart';
import 'sblocco_classica.dart';

/// L’indizio attivo e la cronologia dei tentativi condividono la schermata di gioco.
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
  final bool percorsoSolo;
  final Tentativo? pistaAllenamento;
  final bool allenamentoOffline;
  final Enigma enigma;
  final Modo modo;

  /// Titolo da mostrare al posto di quello della modalità (es. «FILO · 2/5», «SFIDA DI LOKI»).
  final String? titolo;
  final String? etichettaUscita, etichettaContinua;
  final bool avventura, classica;

  /// Riusa solo il layout Classica, senza abilitarne regole, ricompense o indizi.
  final bool graficaDuelloClassica;

  /// Chiamato a fine partita con il risultato (sfide tra amici, Detective…).
  final void Function(Partita p)? onFine;

  /// Lampo: tempo massimo; allo scadere l'enigma si chiude da solo.
  final Duration? limite;

  /// Dopo ogni tentativo (duello dal vivo: si manda il progresso all'avversario).
  final void Function(Partita p)? onMossa;

  /// Riquadro in più sotto il titolo (es. l'avversario del duello che gioca in diretta).
  final Widget? sopra;
  final Map<String,dynamic>? ripresaDuello;
  final void Function(Partita p)? salvaDuello;
  final ValueNotifier<bool>? duelloConcluso;
  final Future<Widget> Function(Partita p, VoidCallback tornaAllaHome, VoidCallback continua)? fineDuelloInPartita;
  const SchermataPartita(
      {super.key,
      required this.gioco, this.percorsoSolo = false, this.pistaAllenamento, this.allenamentoOffline = false,
      required this.enigma,
      required this.modo,
      this.titolo, this.etichettaUscita, this.etichettaContinua, this.avventura = false, this.classica = false,
      this.graficaDuelloClassica = false,
      this.onFine,
      this.limite,
      this.onMossa,
      this.ripresaDuello, this.salvaDuello, this.duelloConcluso, this.fineDuelloInPartita, this.sopra});
  @override
  State<SchermataPartita> createState() => _SchermataPartitaState();
}

class _SchermataPartitaState extends State<SchermataPartita> {
  late final Partita _p = Partita(widget.enigma, widget.gioco.sasd, modo: widget.modo, difficolta: widget.gioco.difficoltaDi(widget.enigma));
  final Map<int, bool> _voti = {};
  final _input = ValueNotifier<({String testo, String? avviso, String? correzione, String? sconosciuta})>(
    (testo: '', avviso: null, correzione: null, sconosciuta: null),
  );
  final _parolaRecord = GlobalKey();
  final _stellaRecord = GlobalKey();
  final _campoPartita = GlobalKey();
  double? _saltoRecord;
  int? _recordInScena;
  String? _motivoRecord;
  Timer? _timerRecord;
  EventoVfx? _eventoVfx;
  int _sequenzaVfx = 0;
  void _impulso(EventoVfx e) { _eventoVfx = e; _sequenzaVfx++; }

  bool _sbloccoInCorso = false;
  Timer? _pausaIndizio;
  final _vociClassica = VociClassica();
  final _segnalate = <String>{};


  /// Idea 16: indizi personali chiesti a Surrexi (30 monete l'uno).
  final List<String> _sussurri = [];
  bool _chiedendo = false, _aehtraCommenta = false;
  Commento? _commento;

  /// Dopo qualche secondo la battuta resta nel nastro ma più tenue, finché non arriva la prossima.
  bool _spento = false;
  static const _benvenuto = Commento(Personaggio.nova, 'Leggi l\'indizio e prova una parola: ti dico quanto sei vicino.');
  int _chiaveCommento = 0;

  Regista get _regista => widget.gioco.regista;
  int get _risolti => widget.gioco.progressi.risolti.length;

  /// Frasi di Surrexi che partono dai tentativi sbagliati (idea 2): (tentativo, frase).
  final List<(String, String)> _ponti = [];
  static int _partiteAperte = 0;

  /// Lampo: secondi rimasti (null se la partita non ha un limite).
  int? _restano;
  Timer? _orologio;

  @override
  void initState() {
    super.initState();
    final ripresa = widget.ripresaDuello;
    if (ripresa != null) {
      for (final t in (ripresa['parole'] as List? ?? const []).whereType<Map>()) {
        final parola = t['parola'], pct = t['affinita'];
        if (parola is String && pct is num && pct >= 0 && pct < 100) {
          _p.prova(parola, valutazione: Affinita(pct.toDouble(), parola));
        }
      }
      final indizi = (ripresa['indizi'] as int? ?? 1).clamp(1, _p.indiziTotali);
      while (_p.indiziVisibili < indizi) { _p.mostraIndizio(); }
      _p.extraSvelati = (ripresa['extra'] as int? ?? 0).clamp(0, _p.indiziExtra.length);
    }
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
    Effetti.avviaMusica();
    if (widget.classica) return;
    _partiteAperte++;
    // idea 28: se la parola è del campo di un personaggio, è lui a presentarsi e a guidare la partita
    final spec = _regista.inizia(widget.gioco.temaDi(widget.enigma), _risolti);
    if (spec != null) {
      Future<void>.delayed(const Duration(milliseconds: 1400), () {
        if (mounted && _p.tentativi.isEmpty) unawaited(_mostraConPrioritaAethra(spec));
      });
    } else if (_partiteAperte % 3 == 1) {
      // i personaggi ricordano le partite passate (idea 7): un saluto ogni tanto, non sempre
      Future<void>.delayed(const Duration(milliseconds: 1400), () {
        if (mounted && _p.tentativi.isEmpty) {
          final saluto = _saluto();
          if (saluto != null) unawaited(_mostraConPrioritaAethra(saluto));
        }
      });
    }
  }

  void _esitoRemoto() {
    if (!mounted || _uscendo || _p.finita || widget.duelloConcluso?.value != true) return;
    final rotta = ModalRoute.of(context);
    if (rotta == null || !rotta.isActive) return;
    Navigator.of(context).popUntil((r) => r == rotta);
    if (widget.fineDuelloInPartita != null) {
      _p.arrenditi();
      unawaited(_mostraFineDuello());
    } else {
      _chiudi();
    }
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
    _timerRecord?.cancel();
    widget.duelloConcluso?.removeListener(_esitoRemoto);
    Effetti.vicinanza(0);
    _orologio?.cancel();
    _timerCommento?.cancel();
    _pausaIndizio?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _sussurro() async {
    final g = widget.gioco, pr = g.progressi, e = widget.enigma;
    if (_chiedendo || _p.finita) return;
    if (pr.monete < 30) {
      _avvisaInput('Servono 30 monete per un indizio di Surrexi');
      return;
    }
    if (widget.classica) {
      if (_sbloccoInCorso) return;
      _sbloccoInCorso = true;
      try {
        final ok = await _conferma('Chiedere un indizio a Surrexi?', 'Spendi 30 monete se ricevi un indizio.', 'Chiedi');
        if (!mounted || !ok || _p.finita || pr.monete < 30) return;
      } finally {
        _sbloccoInCorso = false;
      }
    }
    setState(() => _chiedendo = true);
    final visti = [for (var i = 0; i < _p.indiziVisibili; i++) e.indizi[i], ..._sussurri];
    final tentati = [for (final t in _p.classifica.take(5)) t.parola];
    String? t = await g.aehtra.chiedi(
        'Sei Surrexi e conduci un gioco di parole. Il giocatore deve indovinare la parola «${e.parola}». '
        'Indizi già visti: ${visti.join(' / ')}. Parole già provate: ${tentati.join(', ')}. '
        'Scrivi UN indizio nuovo e diverso, al massimo 14 parole, in italiano, senza scrivere la parola né parole con la stessa radice. '
        'Rispondi solo con l\'indizio.',
        massimo: 60,
        attesa: const Duration(seconds: 10),
        temperatura: .7);
    if (t != null) t = testoDellaGuida(t);
    if (t != null && !AehtraGioco.nonSvela(t, e.parola, e.forme)) t = null;
    if (t == null && tentati.isNotEmpty) {
      // senza Surrexi: una parola ponte calcolata dal gioco tra il tentativo migliore e la soluzione
      final ponte = g.sasd.ponte(tentati.first, e.parola, escludi: {...tentati});
      if (ponte != null) t = 'Da «${tentati.first}» passa per «$ponte».';
    }
    if (!mounted) return;
    setState(() {
      _chiedendo = false;
      if (t == null) {
        _avvisaInput('Surrexi ora non risponde: nessuna moneta spesa');
      } else {
        pr.monete -= 30;
        pr.movimentoMonete?.call('spesa:indizio-aethra', 30, null);
        _sussurri.add(t);
        _impulso(EventoVfx.indizio);
      }
    });
    if (t != null) {
      _mostra(Commento(Personaggio.aehtra, t));
      await pr.salva();
    }
  }

  final List<Commento> _codaCommenti = [];
  Timer? _timerCommento;

  /// Un solo personaggio parla alla volta. Surrexi può prendere il turno e gli altri
  /// commenti attendono in coda, così le battute non si coprono a vicenda.
  /// Surrexi ha due secondi per rispondere, con il backoff già gestito dal servizio.
  /// Le risposte relative a un tentativo o a indizi superati vengono scartate.
  Future<void> _mostraConPrioritaAethra(Commento fallback, [Esito? esito]) async {
    final aehtra = widget.gioco.aehtra;
    if (!aehtra.forseAccesa || _aehtraCommenta) {
      _mostra(fallback);
      return;
    }
    _aehtraCommenta = true;
    final turno = _p.tentativi.length, indizi = _p.indiziVisibili;
    String? frase;
    try {
      final tentativo = esito?.tentativo;
      frase = await aehtra.chiedi(
        'Sei Surrexi, guida del gioco Allusive. Rispondi con una sola battuta naturale in italiano, massimo 14 parole. '
        '${tentativo == null ? "La partita sta iniziando: invitalo a leggere gli indizi." : "Ha provato «${tentativo.parola}» con affinità ${formattaPct(tentativo.percentuale)}."} '
        'Indizi già visibili: ${widget.enigma.indizi.take(_p.indiziVisibili).join(' / ')}. '
        '${esito?.tipo == TipoEsito.risolto ? 'Ha trovato la parola: congratulati con una frase personale.' : 'Commenta la direzione o incoraggialo con un suggerimento indiretto.'} '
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
    if (!mounted || _uscendo || turno != _p.tentativi.length || indizi != _p.indiziVisibili) return;
    if (frase != null && frase.isNotEmpty &&
        AehtraGioco.nonSvela(frase, widget.enigma.parola, widget.enigma.forme)) {
      _mostra(Commento(Personaggio.aehtra, testoDellaGuida(frase)));
    } else {
      _mostra(fallback);
    }
  }

  void _mostra(Commento? c) {
    if (c == null || !mounted || _uscendo) return;
    _codaCommenti.removeWhere((m) => m.chi.id == c.chi.id);
    if (_commento != null && !_spento) {
      // Finisci la frase corrente. Le risposte di Surrexi precedono gli altri bot.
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
    _timerCommento?.cancel();
    final lettura = (2400 + c.frase.length * 38).clamp(3800, 8500);
    _timerCommento = Timer(Duration(milliseconds: lettura), () {
      if (!mounted || _uscendo || chiave != _chiaveCommento) return;
      if (_codaCommenti.isNotEmpty) {
        final prossimo = _codaCommenti.removeAt(0);
        _visualizzaCommento(prossimo);
      } else {
        setState(() => _spento = true);
      }
    });
  }

  void _avvisaInput(String avviso) {
    final (:testo, :correzione, avviso: _, sconosciuta: _) = _input.value;
    _input.value = (testo: testo, avviso: avviso, correzione: correzione, sconosciuta: null);
  }

  void _lettera(String lettera) {
    if (_p.finita) return;
    final testo = _input.value.testo;
    _input.value = (testo: testo.length < 30 ? testo + lettera : testo, avviso: null, correzione: null, sconosciuta: null);
  }

  void _cancella() {
    if (_p.finita) return;
    final (:testo, :correzione, avviso: _, sconosciuta: _) = _input.value;
    _input.value = (testo: testo.isEmpty ? testo : testo.substring(0, testo.length - 1), avviso: null, correzione: correzione, sconosciuta: null);
  }

  String? _sessioneAffinita;
  bool _taraturaStorica = false;

  Future<Affinita> _valutaTentativo(String parola) async {
    final g = widget.gioco;
    if (widget.allenamentoOffline || widget.pistaAllenamento != null) return g.sasd.valuta(widget.enigma, parola);
    if (!g.affinitaPrivataAttiva || !g.account.registrato ||
        widget.modo != Modo.classic || !(g.catalogo.base.any((e) => e.id == widget.enigma.id) ||
          g.catalogo.extra.any((e) => e.id == widget.enigma.id)) ||
        _taraturaStorica) return g.valutaEnigma(widget.enigma, parola);
    final (j, _) = await g.account.acc('affinita-tentativo', {
      'enigma':widget.enigma.id,'parola':parola,
      if (_sessioneAffinita != null) 'sessione':_sessioneAffinita,
    });
    if (j?['privata'] == true) {
      _sessioneAffinita = j!['sessione'] as String?;
      return Affinita((j['punteggio'] as num?)?.toDouble(), parola.toLowerCase(), esatta:j['esatta'] == true);
    }
    if (j?['privata'] == false) {
      _taraturaStorica = true;
      return g.valutaEnigma(widget.enigma, parola);
    }
    return Affinita(null, parola, datiMancanti:true);
  }

  bool _valutando = false;
  Future<void> _prova() async {
    final inviato = _input.value;
    final t = inviato.testo.trim();
    if (t.isEmpty || _valutando || _p.finita) return;
    _valutando = true;
    final a = await _valutaTentativo(t);
    _valutando = false;
    if (!mounted || _p.finita) return;
    if (a.datiMancanti) {
      if (_input.value == inviato) _avvisaInput('Percentuali non disponibili per questa parola. Riprova tra poco.');
      return;
    }
    final recordPrima = _p.tentativi.isEmpty ? null : _p.migliore;
    final e = _p.prova(t, valutazione: a);
    if (e.tipo == TipoEsito.valido || e.tipo == TipoEsito.risolto) _codaCommenti.clear();
    if (e.tipo == TipoEsito.sconosciuta) widget.gioco.segnaSconosciuta(t);
    if (_p.finita || _input.value == inviato) {
      final correzione = e.correttaDa != null && e.tentativo != null
          ? '«${e.correttaDa}» → ${e.tentativo!.parola}' : null;
      final sconosciuta = e.tipo == TipoEsito.sconosciuta ? t : null;
      final avviso = switch (e.tipo) {
        TipoEsito.ripetuto => '«${e.tentativo!.parola}» l\'hai già provata',
        TipoEsito.sconosciuta => 'Non conosco «$t»: prova un\'altra parola',
        _ => null,
      };
      _input.value = (testo: '', avviso: avviso, correzione: correzione, sconosciuta: sconosciuta);
    }
    if (e.tentativo case final tentativo? when e.tipo == TipoEsito.valido || e.tipo == TipoEsito.risolto) {
      final delta = recordPrima == null ? null : tentativo.percentuale - recordPrima;
      _timerRecord?.cancel();
      setState(() {
        _saltoRecord = delta != null && delta > 0 ? delta : null;
        _motivoRecord = _p.risolta ? null : _saltoRecord != null
            ? a.legame ?? a.motivo ?? 'Nuovo record'
            : recordPrima == null ? a.legame : null;
        _recordInScena = _saltoRecord != null || _p.risolta ? tentativo.ordine : null;
        if (_p.risolta) {
          _impulso(_p.tentativi.length == 1 && _p.indiziUsati == 1 ? EventoVfx.perfetto : EventoVfx.soluzione);
        } else if (_saltoRecord != null) {
          _impulso(EventoVfx.vicino);
        }
      });
      if (_motivoRecord != null || _saltoRecord != null) {
        _timerRecord = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() { _motivoRecord = null; _saltoRecord = null; });
        });
      }
    }
    if (e.tipo == TipoEsito.risolto) {
      Effetti.vibra(3);
      Effetti.suono('trovata');
    } else if (e.tipo == TipoEsito.valido) {
      final pct = e.tentativo!.percentuale;
      Effetti.vibra(pct >= 70 ? 2 : 1);
      Effetti.suono(pct >= 60 ? 'vicino' : 'freddo');
    }
    if (_p.classifica.isNotEmpty) Effetti.vicinanza(_p.classifica.first.percentuale);
    if (widget.classica) {
      final voce = _vociClassica.dopo(_p, e);
      if (voce != null) _visualizzaCommento(voce);
    } else {
      final intervento = _regista.dopo(_p, e, risolti: _risolti);
      if (intervento != null) unawaited(_mostraConPrioritaAethra(intervento, e));
    }
    if (e.tipo == TipoEsito.valido || e.tipo == TipoEsito.risolto) {
      widget.salvaDuello?.call(_p);
      widget.onMossa?.call(_p);
    }
    if (_p.finita) await _concludi();
  }

  Ricompensa? _premioSblocco;
  bool _conclusioneAvviata = false;
  bool _attendeEsitoDuello = false;
  Widget? _finaleDuello;

  Future<void> _mostraFineDuello() async {
    final prepara = widget.fineDuelloInPartita;
    if (prepara == null || !mounted || _attendeEsitoDuello || _finaleDuello != null) return;
    setState(() => _attendeEsitoDuello = true);
    final finale = await prepara(_p, () => unawaited(_chiudi(true)), () => unawaited(_chiudi(false)));
    if (!mounted) return;
    setState(() {
      _attendeEsitoDuello = false;
      _finaleDuello = finale;
    });
  }

  Future<void> _concludi({bool mostraFine = true}) async {
    if (_conclusioneAvviata) return;
    _conclusioneAvviata = true;
    _timerCommento?.cancel();
    _codaCommenti.clear();
    final sbloccata = widget.percorsoSolo && _p.risolta &&
        await widget.gioco.risoltoInSolo(_p.enigma, _p.tentativi.last.parola, tentativi: _p.tentativi);
    final r = widget.pistaAllenamento != null || widget.allenamentoOffline ? const Ricompensa() : await widget.gioco.fine(_p, avventura: widget.avventura);
    widget.onFine?.call(_p);
    if (!_p.risolta) Effetti.suono('persa');
    Effetti.vicinanza(0);
    if (!mounted) return;
    if (widget.fineDuelloInPartita != null) {
      await _mostraFineDuello();
      return;
    }
    if (!mostraFine || widget.duelloConcluso != null) {
      await _chiudi(true);
      return;
    }
    if (sbloccata) {
      setState(() => _premioSblocco = r);
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final prossimo = await mostraFineGioco(context, _p, widget.gioco, r, uscita: widget.etichettaUscita, continua: widget.etichettaContinua,
        commento: widget.classica ? VociClassica.finale(_p) : null, percorsoSolo: widget.percorsoSolo,
        senzaPremi: widget.pistaAllenamento != null || widget.allenamentoOffline,
        salvaRivincita: !widget.allenamentoOffline && widget.pistaAllenamento == null &&
            widget.modo == Modo.classic && widget.onFine == null);
    if (!mounted) return;
    await _chiudi(prossimo);
  }

  String? get _dettaglioIndizio {
    if (!widget.classica || !_p.altriIndizi || _p.finita) return null;
    final prima = _p.anteprimaPremio(), dopo = _p.anteprimaPremio(indiziInPiu: 1);
    return 'Base al prossimo tentativo\n${prima.punti} → ${dopo.punti} punti\n${prima.monete} → ${dopo.monete} monete';
  }

  String _effettoPremio({bool extra = false}) {
    final prima = _p.anteprimaPremio();
    final dopo = _p.anteprimaPremio(indiziInPiu: extra ? 0 : 1, extraInPiu: extra ? 1 : 0);
    return 'Se trovi la parola al prossimo tentativo, il premio base passa da '
        '${prima.punti} a ${dopo.punti} punti e da ${prima.monete} a ${dopo.monete} monete.';
  }

  Future<void> _indizio() async {
    if (!_p.altriIndizi || _p.finita || _sbloccoInCorso) return;
    if (widget.classica) {
      _sbloccoInCorso = true;
      _pausaIndizio = Timer(kDoubleTapTimeout, () => _sbloccoInCorso = false);
      _vociClassica.nuovoIndizio();
      setState(() {
        _p.mostraIndizio();
        widget.salvaDuello?.call(_p);
        _impulso(EventoVfx.indizio);
      });
      Effetti.suono('tocco');
      return;
    }
    _sbloccoInCorso = true;
    try {
      final confermato = await _conferma('Sbloccare un indizio?', _effettoPremio(), 'Sblocca');
      if (!mounted || !confermato || !_p.altriIndizi || _p.finita) return;
      setState(() {
        _p.mostraIndizio();
        widget.salvaDuello?.call(_p);
        _impulso(EventoVfx.indizio);
      });
      Effetti.suono('tocco');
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
        'testo': 'Valutazione Allusive. Enigma ${widget.enigma.id}. Tentativo: «$parola». Esito: $valutazione.',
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

  /// Idea 2: Surrexi scrive una frase che parte dal tuo ultimo tentativo sbagliato
  /// e ti orienta verso la parola, senza svelarla.
  Future<void> _ponteDalTentativo() async {
    // con moderazione: al massimo 2 per partita, solo dal 2° tentativo e solo se il tentativo è a metà strada.
    // La parola-ponte la calcola il gioco con i suoi vettori (non la inventa Surrexi): è sempre una parola vera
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
      ok = await widget.gioco.guardaVideoPremio();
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
        widget.salvaDuello?.call(_p);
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
    final duello = widget.duelloConcluso != null;
    final ok = await _conferma(duello ? 'Abbandonare il duello?' : 'Sei sicuro?',
      duello ? 'Con la resa concedi il duello all’avversario. Vedrai la soluzione quando il server confermerà il risultato.'
             : 'La parola verrà rivelata e la partita non darà punti.', duello ? 'Abbandona' : 'Rivela');
    if (ok && mounted && !_uscendo && !_p.finita) {
      setState(_p.arrenditi);
      await _concludi();
    }
  }

  bool _uscendo = false;
  bool get _daVotare => !_uscendo && !_p.finita && !widget.gioco.progressi.votiEnigmi.containsKey(widget.enigma.id);

  /// Uscita con Indietro (o lo scorrimento indietro): prima chiede 👍/👎 sull'enigma, se non l'ha già votato.
  Future<void> _esci() async {
    if (_attendeEsitoDuello || _finaleDuello != null) return;
    if (_daVotare && !await chiediVotoUscita(context, widget.gioco, widget.enigma)) return;
    if (widget.fineDuelloInPartita != null && mounted && !_p.finita) {
      setState(_p.arrenditi);
      await _concludi();
    } else {
      await _chiudi();
    }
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
    final premio = _premioSblocco;
    if (premio != null) {
      final g = widget.gioco;
      return SbloccoClassica(
        parole: g.semiCostellazioniSolo,
        onCerca: () => _chiudi(true),
        onHome: () => _chiudi(false),
        onRiepilogo: () async {
          final cerca = await mostraFineGioco(context, _p, g, premio, continua: 'Cerca un avversario', percorsoSolo: true);
          if (mounted) await _chiudi(cerca);
        },
      );
    }
    final ultimo = _p.tentativi.isEmpty ? null : _p.tentativi.last;
    final pr = widget.gioco.progressi;
    final migliore = _p.tentativi.isEmpty ? null : _p.tentativi.reduce(
      (record, t) => t.percentuale > record.percentuale ? t : record,
    );
    final tentativiInVista = [
      if (ultimo != null) ultimo,
      if (migliore != null && migliore != ultimo) migliore,
      ..._p.tentativi.reversed.where((t) => t != migliore && t != ultimo),
    ];
    final schermo = MediaQuery.sizeOf(context);
    final compatta = schermo.height < 700;
    final misure = SchermataPartita.misurePartita(schermo.height - MediaQuery.paddingOf(context).vertical, ultimo != null);
    final diametroOrbe = math.min(compatta || schermo.width < 365 ? 82.0 : 112.0, misure.$1);
    final duello = widget.duelloConcluso != null;
    final aspettoClassico = widget.classica || (duello && widget.graficaDuelloClassica);
    final indizi = [
      for (var i = 0; i < _p.indiziVisibili; i++)
        _Indizio(numero: i + 1, testo: widget.enigma.indizi[i], recente: i == _p.indiziVisibili - 1 && _p.extraSvelati == 0,
          voto: _voti[i], onVoto: (b) => _vota(i, b)),
      for (var i = 0; i < _p.extraSvelati; i++)
        _Indizio(numero: _p.indiziTotali + i + 1, testo: _p.indiziExtra[i], recente: i == _p.extraSvelati - 1, extra: true),
    ];
    return PopScope(
      canPop: !_daVotare && (widget.fineDuelloInPartita == null || _uscendo),
      onPopInvokedWithResult: (fatto, _) {
        if (!fatto) _esci();
      },
      child: Scaffold(
        backgroundColor: kInchiostro,
        body: ScieDito(
          scia: sceltaCosmetica(pr, 'scie'),
          child: Stack(key: _campoPartita, fit: StackFit.expand, children: [
            Cosmo(scena: 'osservatorio', lettura: true, intensitaNebulosa: .1, sfondoAnimato: false,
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
                        impulso: _recordInScena,
                        ancoraRecord: _stellaRecord,
                        risolta: _p.risolta,
                        orbe: Stack(alignment:Alignment.center,children:[
                          OrbAffinita(percentuale: migliore?.percentuale ?? 0, parola: migliore?.parola,
                            dimensione: diametroOrbe, evento: _eventoVfx, sequenza: _sequenzaVfx,
                            nucleoAnimato: false),
                          if (_saltoRecord case final delta?)
                            Positioned(bottom: 1, child: _Variazione(key: ValueKey(_recordInScena), delta: delta)),
                        ]),
                      ),
                      if (migliore != null) _CaldoFreddo(motivo: _motivoRecord, migliore: migliore, apri: () => _mostraTentativi(evidenzia: migliore)),
                      if (widget.pistaAllenamento case final pista?)
                        Text('☆ Da superare · ${pista.parola.isEmpty ? 'Prima prova' : pista.parola} · ${formattaPct(pista.percentuale)}',
                          style: const TextStyle(color:kSmorto), maxLines:1, overflow:TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      if (!duello && indizi.isNotEmpty) _FasciaIndizi(indizi: indizi),
                      _Gemme(totali: _p.indiziTotali, accese: _p.indiziVisibili),
                      if (duello && aspettoClassico && !_p.finita && !_spento && _commento != null)
                        _Nastro(commento: _commento!, chiave: _chiaveCommento, spento: false,
                            compatto: compatta, umore: StatoVivo.parla),
                      if (!aspettoClassico && !_spento)
                        _Nastro(
                          commento: _commento ?? _benvenuto, chiave: _chiaveCommento,
                          spento: _spento, compatto: compatta,
                          umore: _commento != null && !_spento ? StatoVivo.parla : _p.risolta ? StatoVivo.felice : ultimo == null ? StatoVivo.riposo : StatoVivo.pensa,
                        ),
                      if (_sussurri.isNotEmpty || _ponti.isNotEmpty)
                        ExpansionTile(
                          title: const Text('Suggerimenti raccolti', style: TextStyle(color: kCiano, fontSize: 13)),
                          children: [
                            for (final t in _sussurri.reversed) _Sussurro(testo: t),
                            for (final (tentato, frase) in _ponti.reversed)
                              _Ponte(tentativo: tentato, frase: frase, onVoto: (b) => _votaPonte(tentato, frase, b)),
                          ],
                        ),
                      if (aethraDisponibile && !_p.finita && _p.tentativi.length >= 3)
                        TextButton.icon(
                          onPressed: _chiedendo ? null : _sussurro,
                          icon: const Icon(Icons.auto_awesome, color: kCiano, size: 18),
                          label: Text(_chiedendo ? 'Surrexi ci pensa…' : 'Chiedi un indizio a Surrexi · 30 🪙'),
                        ),
                    ];
                    final comandi = [
                      if (widget.classica && !duello)
                        SizedBox(
                          height: math.max(compatta ? 57.0 : 70.0, MediaQuery.textScalerOf(context).scale(16) * 3.6 + 8),
                          child: !_p.finita && !_spento && _commento != null
                            ? _Nastro(commento: _commento!, chiave: _chiaveCommento, spento: false,
                                compatto: compatta, umore: StatoVivo.parla)
                            : null,
                        ),
                      if (duello && indizi.isNotEmpty) _FasciaIndizi(indizi: indizi),
                      if (ultimo != null)
                        Row(children: [
                          Expanded(child: SizedBox(height: 40, child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _p.tentativi.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 6),
                            itemBuilder: (_, index) {
                              final t = tentativiInVista[index];
                              return Center(child: Tooltip(
                                message: t == migliore ? 'Migliore parola' : t == ultimo ? 'Ultima parola' : 'Tentativo ${t.ordine}',
                                child: Material(
                                  key: t == migliore ? _parolaRecord : null,
                                  color: t == migliore ? const Color(0xFF3B3046) : const Color(0xFF1B1932),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(color: t == migliore ? kOro : coloreAffinita(t.percentuale),
                                      width: t == ultimo ? 1.5 : .8)),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => _mostraTentativi(evidenzia: t),
                                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                                        if (t == migliore) ...[
                                          const Icon(Icons.star_rounded, color: kOro, size: 15),
                                          const SizedBox(width: 4),
                                        ],
                                        Text('${t == ultimo ? 'Ultimo · ' : ''}${t.parola} · ${formattaPct(t.percentuale)}',
                                          style: const TextStyle(color: kTesto, fontSize: 13)),
                                      ])),
                                  ),
                                ),
                              ));
                            },
                          ))),
                          IconButton(onPressed: _mostraTentativi, tooltip: 'Tutte le parole usate',
                            icon: const Icon(Icons.history, color: kOroChiaro)),
                        ]),
                      ValueListenableBuilder(
                        valueListenable: _input,
                        builder: (context, input, _) {
                          final (:testo, :avviso, :correzione, :sconosciuta) = input;
                          final mostraCorrezione = testo.isEmpty && correzione != null;
                          return Row(children: [
                            Expanded(child: Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              alignment: Alignment.centerLeft,
                              decoration: BoxDecoration(
                                color: const Color(0xFF110E26),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: avviso != null ? kArancio : kBordoOro),
                              ),
                              child: Text(
                                avviso ?? (mostraCorrezione ? 'Corretta: $correzione' : testo.isEmpty ? 'Inserisci una parola…' : testo),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: avviso == null && !mostraCorrezione ? 16 : 13,
                                  color: avviso != null ? kArancio : mostraCorrezione ? kCiano : kTesto,
                                ),
                              ),
                            )),
                            if (sconosciuta != null)
                              IconButton(
                                tooltip: 'Segnala parola sconosciuta',
                                onPressed: () => _segnalaTentativo(sconosciuta, null),
                                icon: const Icon(Icons.flag_outlined),
                              ),
                          ]);
                        },
                      ),
                      const SizedBox(height: 6),
                      RepaintBoundary(child: Tastiera(
                        ampia: !compatta,
                        altezzaTasto: misure.$3,
                        attiva: !_p.finita,
                        onLettera: _lettera,
                        onCancella: _cancella,
                        onInvio: _prova,
                        onDettata: (parola) {
                          if (!mounted || _p.finita) return false;
                          if (!_valutando) {
                            _input.value = (testo: parola, avviso: null, correzione: null, sconosciuta: null);
                            _prova();
                          }
                          return true;
                        },
                      )),
                      const SizedBox(height: 6),
                    Row(children: [
                      Expanded(
                          flex: aspettoClassico ? 2 : 1,
                          child: _p.altriIndizi || !_p.altriExtra
                              ? PulsanteScuro(
                                  icona: Icons.lightbulb_outline,
                                  testo: 'Indizio',
                                  dettaglio: _dettaglioIndizio,
                                  evidenziato: _p.altriIndizi,
                                  onTap: _p.altriIndizi && !_p.finita ? _indizio : null)
                              : PulsanteScuro(
                                  icona: Icons.add_circle_outline,
                                  testo: pr.gettoni > 0 ? 'Extra · 🎟${pr.gettoni}' : 'Extra',
                                  evidenziato: true,
                                  onTap: !_p.finita ? _extra : null)),
                      const SizedBox(width: 8),
                      Expanded(child: PulsanteScuro(icona: duello ? Icons.logout_rounded : Icons.visibility_outlined, testo: duello ? 'Abbandona' : 'Rivela', onTap: _p.finita ? null : _rivela)),
                      if (widget.modo != Modo.daily && !duello) ...[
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
            if (_saltoRecord != null && !_p.finita)
              Positioned.fill(child: SciaRecord(
                key: ValueKey(_recordInScena), campo: _campoPartita,
                parola: _parolaRecord, stella: _stellaRecord,
              )),
            if (_p.tentativi.isEmpty)
              IgnorePointer(child: IngressoCosmetico(ingresso: sceltaCosmetica(pr, 'ingressi'))),
            if (_attendeEsitoDuello || _finaleDuello != null)
              const ModalBarrier(dismissible: false, color: Color(0x78100D22)),
            if (_attendeEsitoDuello)
              const Center(child: CircularProgressIndicator(color: kOro)),
            if (_finaleDuello case final finale?)
              Positioned.fill(child: finale),
          ]),
        ),
      ),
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

/// Frase di Surrexi che parte da un tentativo sbagliato (idea 2).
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
          const Text('SURREXI TI SUSSURRA', style: TextStyle(color: Color(0xFFC9A0FF), fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(testo, textAlign: TextAlign.right, style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.3, fontStyle: FontStyle.italic)),
        ]),
      );
}

class _FasciaIndizi extends StatelessWidget {
  final List<_Indizio> indizi;
  const _FasciaIndizi({required this.indizi});

  @override
  Widget build(BuildContext context) {
    final ultimo = indizi.last;
    final statico = MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context) || GraficaVfx.qualita.value == QualitaVfx.eco;
    return Row(children: [
      Expanded(child: ClipRect(child: AnimatedSwitcher(
        duration: statico ? Duration.zero : const Duration(milliseconds: 250),
        transitionBuilder: (child, animazione) => AnimatedBuilder(
          animation: animazione, child: child,
          builder: (_, faccia) {
            final uscente = animazione.status == AnimationStatus.reverse;
            final angolo = (1 - animazione.value) * (uscente ? -1 : 1) * math.pi / 2;
            return IgnorePointer(ignoring: uscente, child: ExcludeSemantics(excluding: uscente,
              child: Transform(alignment: uscente ? Alignment.topCenter : Alignment.bottomCenter,
                transform: Matrix4.identity()..setEntry(3, 2, .002)..rotateX(angolo),
                child: FractionalTranslation(
                  translation: Offset(0, (uscente ? -1 : 1) * (1 - animazione.value) * .55),
                  child: faccia))));
          }),
        child: KeyedSubtree(key: ValueKey(ultimo.numero), child: ultimo),
      ))),
      IconButton(tooltip: 'Indizi già letti', icon: SigilloStellare(Emblema.atlante, indizi.length < 2 ? kSmorto : kOroChiaro, 31),
        onPressed: indizi.length < 2 ? null : () => showModalBottomSheet<void>(
          context: context, showDragHandle: true, isScrollControlled: true,
          builder: (context) => SafeArea(child: ListView(shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            children: [Text('Indizi già letti', style: serif(22)), ...indizi.reversed])),
        )),
    ]);
  }
}

class _Indizio extends StatelessWidget {
  final int numero;
  final String testo;
  final bool recente;
  final bool extra;
  final bool? voto;
  final void Function(bool)? onVoto;
  const _Indizio({required this.numero, required this.testo, required this.recente, this.extra = false, this.voto, this.onVoto});

  Future<void> _valuta(BuildContext context) => showModalBottomSheet<void>(
    context: context, showDragHandle: true, isScrollControlled: true,
    builder: (context) => SafeArea(child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Indizio $numero', style: serif(23)),
        const SizedBox(height: 12),
        Text(testo, style: const TextStyle(color: kTesto, fontSize: 17, height: 1.4)),
        const SizedBox(height: 20),
        const Text('Ti aiuta a trovare la parola?', style: TextStyle(color: kSmorto)),
        const SizedBox(height: 10),
        Wrap(spacing: 12, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: () { Navigator.pop(context); onVoto!(true); },
            icon: const Icon(Icons.thumb_up_alt_outlined), label: const Text('Indizio chiaro')),
          OutlinedButton.icon(
            onPressed: () { Navigator.pop(context); onVoto!(false); },
            icon: const Icon(Icons.thumb_down_alt_outlined), label: const Text('Da migliorare')),
        ]),
      ]),
    )),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Material(
      color: recente ? const Color(0xFF25395B) : const Color(0xFF191D32),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: recente ? kCiano : const Color(0x554D587B),
          width: recente ? 1.2 : .7)),
      child: Semantics(
        label: extra ? 'Indizio extra $numero' : 'Indizio $numero',
        hint: onVoto == null ? null : 'Tocca per leggere e valutare',
        child: InkWell(
          onTap: onVoto == null ? null : () => _valuta(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 25, child: Text(extra ? '+' : numero.toString().padLeft(2, '0'),
                style: const TextStyle(color: kCiano, fontWeight: FontWeight.w800, fontSize: 13, height: 1.4))),
              Expanded(child: Text(testo, style: TextStyle(
                fontSize: 14.5, height: 1.35,
                color: recente ? kTesto : const Color(0xFFDAD4EE),
                fontWeight: recente ? FontWeight.w600 : FontWeight.w400))),
              if (onVoto != null) ...[
                const SizedBox(width: 6),
                Icon(voto == true ? Icons.thumb_up_alt_rounded
                  : voto == false ? Icons.thumb_down_alt_rounded : Icons.more_horiz_rounded,
                  size: 16, color: voto == null ? kSmorto : kCiano),
              ],
            ]),
          ),
        ),
      ),
    ),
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
      'atlas' => const Offset(.10, 0),
      'nyx' => const Offset(.08, .12),
      'echo' => const Offset(.20, .06),
      _ => const Offset(.16, 0),
    };
    final isAethra = commento.chi.id == 'aehtra';
    final accento = switch (commento.chi.id) {
      'nova' => const Color(0xFFFFC97E), 'atlas' => kCiano,
      'loki' => const Color(0xFFFF9DBB), 'nyx' => kViola,
      'echo' => const Color(0xFF91E0BB), _ => kOro,
    };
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
                border: Border.all(color: accento.withValues(alpha: .8), width: isAethra ? 1.2 : .8),
                boxShadow: [BoxShadow(color: isAethra ? const Color(0x667C57E8) : const Color(0x443D8FC0), blurRadius: 16)],
              ),
              child: Row(children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${commento.chi.nome} · ${commento.chi.campo}',
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 11, color: accento, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      '«${commento.frase}»',
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: compatto ? 14 : 16, height: 1.2, color: kTesto, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kBordoOro, width: 1.2)),
                child: RitrattoVivo(id: commento.chi.id, cerchio: compatto ? 43 : 54, stato: umore,
                  parlaPer: (2400 + commento.frase.length * 38).clamp(3800, 8500) / 1000,
                  battuta: chiave + 1),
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
  final Tentativo migliore;
  final VoidCallback apri;
  final String? motivo;
  const _CaldoFreddo({this.motivo, required this.migliore, required this.apri});
  @override
  Widget build(BuildContext context) {
    final (t, c) = temperaturaAffinita(migliore.percentuale);
    final messaggio = motivo == null
        ? 'Record · ${migliore.parola} · ${formattaPct(migliore.percentuale)} · $t'
        : '${migliore.parola} · $motivo';
    return SizedBox(height: math.max(30, MediaQuery.textScalerOf(context).scale(13) * 1.5),
      child: Semantics(liveRegion: motivo != null, child: TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        onPressed: apri, child: Text(messaggio, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: motivo != null ? kOroChiaro : c, fontWeight: FontWeight.w700, fontSize: 13)),
      )));

  }
}

class _Variazione extends StatelessWidget {
  final double delta;
  const _Variazione({super.key,required this.delta});
  @override
  Widget build(BuildContext context) {
    final etichetta = DecoratedBox(
      decoration: BoxDecoration(color: kInchiostro, borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          '+${delta.toStringAsFixed(2).replaceAll(".", ",")} punti',
          style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.bold, fontSize: 11),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context) || GraficaVfx.qualita.value == QualitaVfx.eco) return etichetta;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1.0, end: 0.0),
      duration: const Duration(seconds: 3),
      builder: (_, v, child) => v == 0 ? const SizedBox.shrink() : Opacity(
        opacity: (v * 6).clamp(0, 1).toDouble(),
        child: child,
      ),
      child: etichetta,
    );
  }
}
