import 'benvenuto.dart' show InvitoAccount;
import '../widget/pista_duello.dart';
import '../widget/costellazione_tentativi.dart';
import '../widget/sigillo_stellare.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/aehtra_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/tastiera.dart';
import 'negozio.dart' show Intestazione;
import 'rivali.dart';
import '../servizi/voci_classica.dart';
import 'partita.dart';

void _avviso(BuildContext context, String t, {bool errore = false}) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t),
      backgroundColor: errore ? const Color(0xFF5A1F2A) : const Color(0xFF241C3A),
    ));

// ---------------------------------------------------------------- idea 2: Lampo

/// Lampo: 90 secondi per enigma; più tempo avanzi, più monete di bonus. Si continua finché si vuole.
Future<void> giocaLampo(BuildContext context, Gioco g) async {
  const limite = Duration(seconds: 90);
  var avanti = true, serie = 0;
  while (avanti && context.mounted) {
    final e = g.enigmaPerTe(spostamento: -40);
    var bonus = 0;
    final r = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SchermataPartita(
        gioco: g,
        enigma: e,
        modo: Modo.classic,
        titolo: 'LAMPO${serie > 0 ? ' · ×${serie + 1}' : ''}',
        limite: limite,
        onFine: (p) {
          if (!p.risolta) return;
          bonus = ((limite.inSeconds - p.durata.inSeconds).clamp(0, 90) ~/ 3) + serie * 2;
          g.progressi.guadagna('lampo', bonus);
        },
      ),
    ));
    if (!context.mounted) return;
    if (bonus > 0) {
      serie++;
      _avviso(context, '⚡ Bonus lampo: +$bonus monete${serie > 1 ? ' · serie ×$serie' : ''}');
    } else {
      serie = 0;
    }
    avanti = r == true;
  }
}

// ---------------------------------------------------------------- idea 6: allenamento sui punti deboli

/// Allenamento: enigmi del tema in cui vai peggio, un po' sotto il tuo livello, per migliorare.
Future<void> giocaAllenamento(BuildContext context, Gioco g) async {
  final tema = g.temaDebole;
  if (tema == null) {
    _avviso(context, 'Gioca ancora qualche partita: poi capisco in che tema allenarti.');
  }
  var avanti = true;
  while (avanti && context.mounted) {
    final catalogo = g.catalogo.solo.map(g.catalogo.perId).whereType<Enigma>().where((e) => g.sasd.percentuali?.contiene(e.parola) == true).toList();
    final e = catalogo.isEmpty ? g.enigmaPerTe(tema: tema, spostamento: -80) :
        catalogo[DateTime.now().microsecondsSinceEpoch % catalogo.length];
    final r = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: e, modo: Modo.classic, titolo: 'ALLENAMENTO OFFLINE', allenamentoOffline:true),
    ));
    avanti = r == true;
  }
}

// ---------------------------------------------------------------- idea 3: parola al contrario

/// Al contrario: conosci la parola e scrivi tu gli indizi (una parola alla volta); Surrexi deve indovinarla.
class SchermataContrario extends StatefulWidget {
  final Gioco gioco;
  const SchermataContrario({super.key, required this.gioco});
  @override
  State<SchermataContrario> createState() => _SchermataContrarioState();
}

class _SchermataContrarioState extends State<SchermataContrario> {
  static const massimo = 5;
  late Enigma _e;
  final List<(String, List<String>)> _giri = [];
  String _scritto = '';
  String? _errore;
  bool _pensa = false, _vinto = false;

  Gioco get g => widget.gioco;

  @override
  void initState() {
    super.initState();
    _nuova();
  }

  void _nuova() {
    var e = g.enigmaPerTe(spostamento: -150);
    for (var i = 0; i < 20 && (!g.sasd.conosce(e.parola) || e.parola.contains(' ')); i++) {
      e = g.enigmaPerTe(spostamento: -150);
    }
    setState(() {
      _e = e;
      _giri.clear();
      _scritto = '';
      _errore = null;
      _vinto = false;
    });
  }

  bool get _finita => _vinto || _giri.length >= massimo;

  Future<void> _invia() async {
    final w = normalizza(_scritto.trim());
    if (w.isEmpty || _finita || _pensa) return;
    String radice(String x) => x.length <= 4 ? x : x.substring(0, x.length - 2);
    String? err;
    if (w.contains(' ')) {
      err = 'Una parola sola per indizio';
    } else if (!g.sasd.conosce(w)) {
      err = 'Non conosco «$w»: prova un\'altra parola';
    } else if (!AehtraGioco.nonSvela(w, _e.parola, _e.forme) || w.startsWith(radice(_e.parola)) || _e.parola.startsWith(radice(w))) {
      err = 'Troppo facile: non puoi usare la parola stessa!';
    } else if (_giri.any((x) => x.$1 == w)) {
      err = 'L\'hai già data';
    } else if (!AehtraGioco.pulito(w)) {
      err = 'Questa parola non va bene';
    }
    if (err != null) {
      setState(() => _errore = err);
      return;
    }
    setState(() {
      _pensa = true;
      _errore = null;
      _scritto = '';
    });
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final indizi = [..._giri.map((x) => x.$1), w];
    final ipotesi = g.sasd.indovina(indizi, quanti: 3, comuni: 16000);
    final forme = g.sasd.formeEsatte(_e);
    final trovata = ipotesi.take(_giri.length + 1 >= 3 ? 3 : 1).any((x) => forme.contains(x) || x == _e.parola);
    if (!mounted) return;
    setState(() {
      _giri.add((w, ipotesi));
      _pensa = false;
      _vinto = trovata;
    });
    if (trovata) {
      final premio = 40 - 6 * (_giri.length - 1);
      await g.progressi.guadagna('ipotesi', premio);
      Effetti.suono('trovata');
      Effetti.vibra(3);
      if (mounted) _avviso(context, 'Surrexi ha capito «${_e.parola}» con ${_giri.length} indizi: +$premio monete');
    } else if (_finita) {
      Effetti.suono('persa');
    } else {
      Effetti.vibra(1);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'osservatorio', 
          child: SafeArea(
            child: Column(children: [
              Intestazione(gioco: g, titolo: 'Al contrario'),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 8), children: [
                  Pannello(
                    child: Column(children: [
                      const Text('LA TUA PAROLA SEGRETA', style: TextStyle(color: kSmorto, letterSpacing: 2, fontSize: 11)),
                      const SizedBox(height: 4),
                      Text(_e.parola.toUpperCase(), style: serif(32)),
                      const SizedBox(height: 6),
                      Text('Scrivi un indizio alla volta (una parola). Surrexi prova a indovinare: hai $massimo indizi.',
                          textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, fontSize: 13.5, height: 1.35)),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < _giri.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B1738),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _vinto && i == _giri.length - 1 ? const Color(0xFF66E9AE) : const Color(0xFF3F3578)),
                      ),
                      child: Row(children: [
                        Text('${i + 1}', style: serif(18, color: kOro)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(_giri[i].$1, style: const TextStyle(color: kTesto, fontSize: 17, fontWeight: FontWeight.w600)),
                            Text(
                                _giri[i].$2.isEmpty
                                    ? 'Surrexi non ha idee…'
                                    : 'Surrexi pensa: ${_giri[i].$2.take(i + 1 >= 3 ? 3 : 1).join(', ')}',
                                style: const TextStyle(color: kCiano, fontSize: 14, fontStyle: FontStyle.italic)),
                          ]),
                        ),
                      ]),
                    ),
                  if (_pensa) const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator(color: kOro))),
                  if (_finita)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(children: [
                        Text(_vinto ? 'Surrexi ha indovinato!' : 'Surrexi non ci è arrivata',
                            style: serif(22, color: _vinto ? const Color(0xFF7BE0A0) : kOroChiaro)),
                        const SizedBox(height: 10),
                        PulsanteOro('Un\'altra parola', onTap: _nuova),
                      ]),
                    ),
                ]),
              ),
              if (!_finita) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    height: 52,
                    width: double.infinity,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                        color: const Color(0xFF110E26), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF8A7049))),
                    child: Text(_errore ?? (_scritto.isEmpty ? 'Indizio ${_giri.length + 1} di $massimo…' : _scritto),
                        style: TextStyle(
                            color: _errore != null ? kArancio : (_scritto.isEmpty ? const Color(0xFF8D86AB) : kTesto), fontSize: 18)),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                  child: Tastiera(
                    attiva: !_pensa,
                    onLettera: (l) => setState(() {
                      _errore = null;
                      if (_scritto.length < 24) _scritto += l;
                    }),
                    onCancella: () => setState(() {
                      _errore = null;
                      if (_scritto.isNotEmpty) _scritto = _scritto.substring(0, _scritto.length - 1);
                    }),
                    onInvio: _invia,
                  ),
                ),
              ],
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------- idea 4: duello dal vivo

/// Duello dal vivo: uno crea il duello e dà il codice, l'altro entra; stesso enigma, vince chi trova prima la parola.
class SchermataDuello extends StatefulWidget {
  final Gioco gioco;

  /// Dal tasto Gioca della Home: parte subito a cercare un avversario (1v1 classificata).
  final bool cercaSubito;

  /// Invita questo amico a un duello dal vivo e aspetta che accetti.
  final String? invita;

  /// Entra nel duello di un invito ricevuto (codice).
  final String? codiceInvito;
  final bool riprendi;

  static String chiaveRipresa(Gioco g) => 'duello-ripresa:${g.account.codice}';
  static Map<String,dynamic>? salvato(Gioco g) {
    if (!g.account.registrato) return null;
    final raw = g.prefs.getString(chiaveRipresa(g));
    if (raw == null) return null;
    try {
      final dati = jsonDecode(raw);
      if (dati is Map<String,dynamic> && dati['creato'] is int &&
          DateTime.now().millisecondsSinceEpoch - (dati['creato'] as int) < 3600000) return dati;
    } on FormatException { return null; }
    return null;
  }

  /// Duello interno del club: amichevole, non cambia il punteggio duelli.
  final bool amichevole;

  /// La Classica è online senza variazioni al rating classificata.
  final bool classificata;
  const SchermataDuello({super.key, required this.gioco, this.cercaSubito = false, this.invita, this.codiceInvito, this.riprendi = false, this.amichevole = false, this.classificata = true});
  @override
  State<SchermataDuello> createState() => _SchermataDuelloState();
}

class _SchermataDuelloState extends State<SchermataDuello> {
  final _duelloConcluso = ValueNotifier(false);
  bool _inArena = false;
  final _codice = TextEditingController();
  final _nickAmico = TextEditingController();
  Map<String, dynamic>? _d;
  Timer? _attesa;
  bool _occupato = false;

  /// Idea 14: ricerca di un avversario casuale (secondi passati), null se non si sta cercando.
  int? _cerca;
  int _ricercaId = 0;

  Gioco get g => widget.gioco;
  bool get _incontroCasuale => !widget.amichevole &&
      widget.invita == null && widget.codiceInvito == null;
  bool get _saltaLobby => _incontroCasuale && (widget.cercaSubito || widget.riprendi);

  @override
  void dispose() {
    _duelloConcluso.dispose();
    _attesa?.cancel();
    _orologio?.cancel();
    if (_cerca != null && _d != null) g.account.acc('duello-annulla', {'codice': _d!['codice']});
    _codice.dispose();
    _nickAmico.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.riprendi) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _riprendi());
      return;
    }
    if (widget.cercaSubito && g.account.registrato) {
      _cerca = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _cerca != null) unawaited(_cercaAvversario());
      });
    }
    if (widget.invita != null && g.account.registrato) WidgetsBinding.instance.addPostFrameCallback((_) => _invita(widget.invita!));
    if (widget.codiceInvito != null && g.account.registrato) {
      _codice.text = widget.codiceInvito!;
      WidgetsBinding.instance.addPostFrameCallback((_) => _entra());
    }
  }

  /// Secondi passati da quando si cerca (solo per il timer a schermo).
  int _secondi = 0;
  Timer? _orologio;

  Future<void> _cercaAvversario() async {
    if (!mounted || !g.account.registrato || _inArena) return;
    final ricerca = ++_ricercaId;
    final account = g.account;
    _orologio?.cancel();
    _secondi = 0;
    _orologio = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _cerca == null) {
        t.cancel();
        return;
      }
      setState(() => _secondi++);
    });
    setState(() => _cerca = 0);
    await g.sincronizzaPercorso();
    if (!mounted || _cerca == null || ricerca != _ricercaId) return;
    final (j, err) = await g.account.acc(widget.classificata ? 'duello-cerca' : 'duello-classica-cerca', {'enigma': g.enigmaDuello(classificata: widget.classificata).id, 'elo': g.progressi.livelloOnesto, if (!widget.classificata) 'classificata': false});
    if (!mounted || _cerca == null || ricerca != _ricercaId) {
      final codice = j?['duello']?['codice'];
      if (codice != null) await account.acc('duello-annulla', {'codice': codice});
      return;
    }
    if (err != null) {
      setState(() => _cerca = null);
      _avviso(context, err, errore: true);
      return;
    }
    final d = Map<String, dynamic>.from(j!['duello'] as Map);
    if (d['iniziato'] == true) {
      setState(() => _cerca = null);
      _gioca(d);
      return;
    }
    setState(() => _d = d);
    var leggendo = false;
    final intervallo = Duration(seconds: widget.classificata ? 2 : 1);
    _attesa = Timer.periodic(intervallo, (t) async {
      if (leggendo) return;
      leggendo = true;
      final (s, errore) = await account.acc('duello-stato', {'codice': d['codice']});
      leggendo = false;
      if (!mounted || !t.isActive || ricerca != _ricercaId || _cerca == null) return;
      final x = s?['duello'];
      if (x is Map && x['iniziato'] == true) {
        t.cancel();
        setState(() => _cerca = null);
        _gioca(Map<String, dynamic>.from(x));
      } else if (_secondi >= 30) {
        t.cancel();
        await account.acc('duello-annulla', {'codice': d['codice']});
        if (!mounted || ricerca != _ricercaId) return;
        setState(() { _cerca = null; _d = null; });
        _avviso(context, errore ?? 'Nessun avversario disponibile. Puoi riprovare la ricerca.');
      }
    });
  }

  Future<void> _crea() async {
    setState(() => _occupato = true);
    final (j, err) = await g.account.acc('duello-crea', {'enigma': g.enigmaDuello(classificata: true).id});
    if (!mounted) return;
    setState(() => _occupato = false);
    if (err != null) {
      _avviso(context, err, errore: true);
      return;
    }
    setState(() => _d = Map<String, dynamic>.from(j!['duello'] as Map));
    // aspetta che l'altro entri, poi parte
    _attesa = Timer.periodic(const Duration(seconds: 2), (_) async {
      final (s, _) = await g.account.acc('duello-stato', {'codice': _d!['codice']});
      if (!mounted || s == null) return;
      final d = Map<String, dynamic>.from(s['duello'] as Map);
      if (d['iniziato'] == true) {
        _attesa?.cancel();
        _gioca(d);
      }
    });
  }

  /// Invita un amico: l'invito gli compare nell'app; il duello parte quando accetta (al massimo 3 minuti).
  Future<void> _invita(String nick, {String? ritorno, String? precedente}) async {
    setState(() => _occupato = true);
    var enigma = g.enigmaDuello(classificata: ritorno == null && !widget.amichevole).id;
    if (enigma == precedente) enigma = g.catalogo.classica.firstWhere((id) => id != precedente);
    final (j, err) = await g.account.acc(ritorno == null ? 'duello-invita' : 'duello-rivincita', {
      'nick': nick, 'enigma': enigma, if (ritorno != null) 'codice': ritorno, if (widget.amichevole) 'amichevole': true});

    if (!mounted) return;
    setState(() => _occupato = false);
    if (err != null) {
      _avviso(context, err, errore: true);
      return;
    }
    if (j?['ricevuto'] == true) {
      _codice.text = j!['duello']['codice'].toString();
      await _entra();
      return;
    }
    if (j?['duello']?['iniziato'] == true) {
      await _gioca(Map<String,dynamic>.from(j!['duello'] as Map));
      return;
    }
    _secondi = 0;
    setState(() => _d = Map<String, dynamic>.from(j!['duello'] as Map));
    final codiceInvitato = _d!['codice'];
    _attesa?.cancel();
    _attesa = Timer.periodic(const Duration(seconds: 2), (t) async {
      if (!mounted || !t.isActive) {
        t.cancel();
        return;
      }
      setState(() => _secondi += 2);
      final (s, _) = await g.account.acc('duello-stato', {'codice': codiceInvitato});
      if (!mounted || !t.isActive || s == null) return;
      final d = Map<String, dynamic>.from(s['duello'] as Map);
      if (d['iniziato'] == true) {
        t.cancel();
        _gioca(d);
      } else if (d['rifiutato'] == true || _secondi >= 180) {
        t.cancel();
        setState(() => _d = null);
        _avviso(context, d['rifiutato'] == true ? '@$nick ha rifiutato il duello' : '@$nick non ha risposto all\'invito', errore: true);
      }
    });
  }

  Future<void> _entra() async {
    final c = _codice.text.trim();
    if (c.length != 4) {
      _avviso(context, 'Il codice ha 4 cifre', errore: true);
      return;
    }
    setState(() => _occupato = true);
    final (j, err) = await g.account.acc('duello-entra', {'codice': c});
    if (!mounted) return;
    setState(() => _occupato = false);
    if (err != null) {
      _avviso(context, err, errore: true);
      return;
    }
    _gioca(Map<String, dynamic>.from(j!['duello'] as Map));
  }

  Future<void> _riprendi() async {
    final dati = SchermataDuello.salvato(g);
    if (dati == null) return;
    final (j, errore) = await g.account.acc('duello-stato', {'codice':dati['codice']});
    if (!mounted) return;
    if (j == null) {
      _avviso(context, errore ?? 'Duello temporaneamente non disponibile.', errore:true);
      Navigator.pop(context);
      return;
    }
    final d = Map<String,dynamic>.from(j['duello'] as Map);
    if (d['creato'] != dati['creato'] || d['enigma'] != dati['enigma']) {
      await g.prefs.remove(SchermataDuello.chiaveRipresa(g));
      if (mounted) { _avviso(context,'Il duello è scaduto.'); Navigator.pop(context); }
      return;
    }
    Future<void> riepilogoRipresa(Map stato) async {
      final e = g.catalogo.perId(d['enigma'].toString());
      if (!mounted) return;
      final home = await _riepilogo(stato['vincitore'].toString(), soluzione: e?.parola);
      await g.prefs.remove(SchermataDuello.chiaveRipresa(g));
      if (!mounted) return;
      if (home == true) {
        _tornaAllaHome();
      } else if (home == false && _incontroCasuale) {
        await _cercaAvversario();
      }
    }
    if ((d['vincitore'] ?? '').toString().isNotEmpty) {
      await riepilogoRipresa(d);
      return;
    }
    if (dati['resaInAttesa'] == true) {
      final (r, _) = await g.account.acc('duello-mossa',{'codice':d['codice'],'arreso':true});
      if (!mounted) return;
      final stato = r?['duello'];
      if (stato is Map && (stato['vincitore'] ?? '').toString().isNotEmpty) {
        await riepilogoRipresa(stato);
      } else {
        final home = await _riepilogo('');
        if (mounted && home == true) _tornaAllaHome();
      }
      return;
    }
    final parole = (dati['parole'] as List? ?? const []).whereType<Map>();
    if (parole.isNotEmpty) {
      final ultima = parole.last;
      final risolta = ultima['affinita'] == 100;
      final (r, errore) = await g.account.acc('duello-mossa', {
        'codice':d['codice'], 'best':parole.map((t) => t['affinita'] as num).reduce((a,b) => a>b?a:b),
        'tentativi':parole.length, 'risolta':risolta, if (risolta) 'parola':ultima['parola'],
      });
      if (!mounted) return;
      if (r == null) {
        _avviso(context, errore ?? 'Invio da recuperare. Rientra nel duello.', errore:true);
        Navigator.pop(context);
        return;
      }
      if ((r['duello']?['vincitore'] ?? '').toString().isNotEmpty) {
        await riepilogoRipresa(r['duello'] as Map);
        return;
      }
    }
    await _gioca(d, ripresa:dati);
  }

  Future<void> _gioca(Map<String, dynamic> d, {Map<String,dynamic>? ripresa}) async {
    final e = g.catalogo.perId(d['enigma'].toString());
    if (e == null) {
      _avviso(context, 'Non hai ancora questo enigma: aggiorna il gioco e riprova.', errore: true);
      return;
    }
    final codice = d['codice'].toString();
    if (_inArena) return;
    _inArena = true;
    _attesa?.cancel();
    String? vincitore;
    var risolta = false;
    final classica = !widget.classificata && !widget.amichevole && (d['invitato'] ?? '') == '';
    final chiave = SchermataDuello.chiaveRipresa(g);
    final base = {'codice':codice,'creato':d['creato'],'enigma':e.id,
      'classificata':widget.classificata,'amichevole':widget.amichevole};
    if (ripresa == null && d['creato'] != null) await g.prefs.setString(chiave,jsonEncode(base));
    if (!mounted) return;
    Commento? commentoFinale;
    List<Tentativo> tentativi = const [];
    Map<String,dynamic> stato = d;
    Future<void> invii = Future.value();
    _duelloConcluso.value = false;
    String esitoFinale = '';
    Future<Widget> preparaFinale(Partita p, VoidCallback esci, VoidCallback continua) async {
      if (p.tentativi.isNotEmpty) tentativi = p.tentativi;
      risolta = risolta || p.risolta;
      await invii;
      if (!risolta && vincitore == null && (stato['vincitore'] ?? '').toString().isEmpty) {
        if (d['creato'] != null) {
          final salvato = SchermataDuello.salvato(g) ?? base;
          await g.prefs.setString(chiave,jsonEncode({...salvato,'resaInAttesa':true}));
        }
        final (j, _) = await g.account.acc('duello-mossa', {'codice': codice, 'arreso': true});
        if (j?['duello'] case final Map ultimo) stato = Map<String,dynamic>.from(ultimo);
      }
      if (!mounted) return const SizedBox.shrink();
      final nome = (stato['avversario'] as Map?)?['nick']?.toString();
      final esito = (vincitore ?? stato['vincitore'] ?? '').toString();
      if (classica && g.vittorieClassiche < 10 && esito.isNotEmpty && esito.toLowerCase() == g.account.nick.toLowerCase()) {
        await g.sincronizzaPercorso();
        if (!mounted) return const SizedBox.shrink();
      }
      final serie = stato['serie'] as Map?;
      final mioNick = (stato['io'] as Map?)?['nick'];
      final mie = ((serie?['io'] as num?)?.toInt() ?? 0) + (esito == mioNick ? 1 : 0);
      final sue = ((serie?['rivale'] as num?)?.toInt() ?? 0) + (esito == nome ? 1 : 0);
      esitoFinale = esito;
      return _pannelloFineDuello(esito, soluzione: e.parola, onHome: esci, onContinua: continua,
        dettagli: (serie != null || tentativi.isNotEmpty || commentoFinale != null)
          ? Column(mainAxisSize:MainAxisSize.min,children:[
        if (serie != null && esito.isNotEmpty)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(
            mie == sue ? '$mie–$sue, siete pari' : mie > sue ? '$mie–$sue per te' : '$sue–$mie per @$nome',
            style: serif(22, color: kOroChiaro), textAlign: TextAlign.center)),
        if (tentativi.isNotEmpty) CostellazioneFinale(tentativi: tentativi, spiega: (parola) => g.sasd.percentuali?.spiegaLegame(e.id, e.parola, parola)),
        if (commentoFinale case final c?) Text('${c.chi.nome} · «${c.frase}»', style: const TextStyle(color: kOroChiaro)),
      ]) : null);
    }
    final home = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
      builder: (_) => SchermataPartita(
        gioco: g,
        enigma: e,
        modo: Modo.classic,
        titolo: 'DUELLO · @${(d['avversario'] as Map?)?['nick'] ?? '…'}'.toUpperCase(),
        classica: classica,
        graficaDuelloClassica: widget.classificata,
        ripresaDuello: ripresa,
        salvaDuello: (p) {
          if (d['creato'] != null) g.prefs.setString(chiave,jsonEncode({...base,
            'indizi':p.indiziUsati,'extra':p.extraSvelati,'parole':[
              for (final t in p.tentativi) {'parola':t.parola,'affinita':t.percentuale},
            ]}));
        },
        duelloConcluso: _duelloConcluso,
        fineDuelloInPartita: preparaFinale,
        sopra: _BarraDuello(gioco: g, codice: codice, iniziale: d, onEsito: (ultimo) {
          stato = ultimo; vincitore = ultimo['vincitore']?.toString();
          _duelloConcluso.value = true;
        }),
        onMossa: (p) {
          final t = p.tentativi.lastOrNull;
          if (t == null) return;
          tentativi = p.tentativi;
          final dati = {'codice':codice,'best':p.migliore,'tentativi':p.tentativi.length,'risolta':p.risolta,if(p.risolta)'parola':t.parola};
          invii = invii.then((_) async {
            final (j, _) = await g.account.acc('duello-mossa', dati);
            if (j?['duello'] case final Map ultimo) stato = Map<String,dynamic>.from(ultimo);
          });
        },
        onFine: (p) {
          risolta = p.risolta;
          if (classica) commentoFinale = VociClassica.finale(p);
        },
      ),
    ));
    _inArena = false;
    if (!mounted) return;
    setState(() => _d = null);
    if (esitoFinale.isNotEmpty) await g.prefs.remove(chiave);
    if (!mounted) return;
    if (home == true) {
      _tornaAllaHome();
    } else if (home == false && esitoFinale.isNotEmpty && _incontroCasuale) {
      await _cercaAvversario();
    }
  }

  void _tornaAllaHome() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<bool?> _riepilogo(String esito, {String? soluzione}) {
    var chiuso = false;
    void chiudi(BuildContext c, bool home) {
      if (chiuso) return;
      chiuso = true;
      Navigator.pop(c, home);
    }
    return showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (c) => PopScope(canPop: false,
        child: _pannelloFineDuello(esito, soluzione: soluzione,
          onHome: () => chiudi(c, true), onContinua: () => chiudi(c, false))),
    );
  }

  Widget _pannelloFineDuello(String esito,
      {String? soluzione, Widget? dettagli, required VoidCallback onHome, required VoidCallback onContinua}) {
    final confermato = esito.isNotEmpty;
    final vinto = confermato && esito != '-' &&
        esito.toLowerCase() == g.account.nick.toLowerCase();
    final titolo = !confermato ? 'Risultato in attesa di conferma'
        : esito == '-' ? 'Nessun vincitore'
        : vinto ? 'Hai vinto il duello' : 'Hai perso il duello';
    return SafeArea(
          key: const ValueKey('risultato-duello'),
          top: false,
          minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: FractionallySizedBox(
            heightFactor: .78,
            alignment: Alignment.bottomCenter,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                child: Pannello(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: SigilloStellare(Emblema.arena, kOroChiaro, 44)),
                      const SizedBox(height: 8),
                      Text(titolo, style: serif(25, color: kOroChiaro), textAlign: TextAlign.center),
                      if (confermato && !vinto && esito != '-')
                        Text('Vince @$esito', textAlign: TextAlign.center, style: const TextStyle(color: kSmorto)),
                      const SizedBox(height: 14),
                      if (confermato && soluzione != null) ...[
                        const Text('La parola era', style: TextStyle(color: kSmorto), textAlign: TextAlign.center),
                        Text(soluzione.toUpperCase(), style: serif(28, color: kOroChiaro), textAlign: TextAlign.center),
                      ],
                      if (!confermato)
                        const Text('La soluzione comparirà quando il server confermerà il risultato. Puoi riaprire il duello dalla Home.',
                          textAlign: TextAlign.center),
                      if (confermato && dettagli != null)
                        ExpansionTile(
                          title: const Text('Vedi dettagli'),
                          tilePadding: EdgeInsets.zero,
                          children: [dettagli],
                        ),
                      const SizedBox(height: 14),
                      Row(children: [
                        Expanded(child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: kOroChiaro,
                            minimumSize: const Size(0, 50),
                            side: const BorderSide(color: kBordoOro),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: onHome,
                          child: const FittedBox(fit: BoxFit.scaleDown, child: Text('HOME')),
                        )),
                        const SizedBox(width: 8),
                        Expanded(child: PulsanteOro('CONTINUA', dimensione: 15, onTap: confermato ? onContinua : null)),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'anfiteatro', 
          child: SafeArea(
            child: Column(children: [
              Intestazione(gioco: g, titolo: widget.amichevole ? 'Duello amichevole' : widget.classificata ? 'Duello classificato' : 'Duello classico online'),
              Expanded(
                child: ListView(
                  key: PageStorageKey(widget.amichevole ? 'lobby-amichevole' : widget.classificata ? 'lobby-classificata' : 'lobby-classica'),
                  padding: const EdgeInsets.all(16), children: [
                  if (!g.account.registrato) ...[
                    _ArenaDuello(amichevole: widget.amichevole, classificata: widget.classificata, abilita: g.progressi.livelloOnesto),
                    const SizedBox(height: 12),
                    InvitoAccount(g, widget.amichevole ? 'Accedi per invitare un amico al duello.' : 'Accedi per cercare un avversario e giocare un duello online.'),
                  ]
                  else if (_cerca != null) ...[
                    Pannello(
                      child: Column(children: [
                        const SizedBox(height: 6),
                        const CircularProgressIndicator(color: kOro),
                        const SizedBox(height: 14),
                        Text('Cerco un avversario del tuo livello…', style: serif(19)),
                        const SizedBox(height: 4),
                        Text('${_secondi ~/ 60}:${(_secondi % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(color: kOroChiaro, fontSize: 22, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                        const SizedBox(height: 10),
                        TextButton(
                            onPressed: () {
                              _attesa?.cancel();
                              ++_ricercaId;
                              if (_d != null) g.account.acc('duello-annulla', {'codice': _d!['codice']});
                              setState(() {
                                _cerca = null;
                                _d = null;
                              });
                            },
                            child: const Text('Annulla', style: TextStyle(color: kOroChiaro))),
                      ]),
                    ),
                  ] else if (_d != null && (_d!['invitato'] ?? '').toString().isNotEmpty) ...[
                    // invito a un amico: si aspetta che accetti
                    Pannello(
                      child: Column(children: [
                        const SizedBox(height: 6),
                        const CircularProgressIndicator(color: kOro),
                        const SizedBox(height: 14),
                        Text('Ho invitato @${_d!['invitato']}', style: serif(20)),
                        const SizedBox(height: 4),
                        const Text('Aspetto che accetti: il duello parte appena entra.', textAlign: TextAlign.center, style: TextStyle(color: kSmorto)),
                        const SizedBox(height: 8),
                        Text('${_secondi ~/ 60}:${(_secondi % 60).toString().padLeft(2, '0')}',
                            style: const TextStyle(color: kOroChiaro, fontSize: 22, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
                        const SizedBox(height: 8),
                        TextButton(
                            onPressed: () {
                              _attesa?.cancel();
                              setState(() => _d = null);
                            },
                            child: const Text('Annulla', style: TextStyle(color: kOroChiaro))),
                      ]),
                    ),
                  ] else if (_d != null) ...[
                    Pannello(
                      child: Column(children: [
                        const Text('DAI QUESTO CODICE AL TUO AVVERSARIO', style: TextStyle(color: kSmorto, letterSpacing: 1.6, fontSize: 11)),
                        const SizedBox(height: 8),
                        Text(_d!['codice'].toString(), style: serif(54, spacing: .3)),
                        const SizedBox(height: 10),
                        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kOro)),
                          SizedBox(width: 10),
                          Text('Aspetto che entri…', style: TextStyle(color: kTesto)),
                        ]),
                        const SizedBox(height: 6),
                        Text(widget.classificata ? 'Trova la parola prima del tuo avversario.' : 'Classica 1v1: 20 monete a partita risolta e 15 in più a chi vince, entro il limite giornaliero.',
                            textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 13)),
                      ]),
                    ),
                  ] else if (_saltaLobby) ...[
                    Pannello(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Ricerca avversario', style: serif(21)),
                        const SizedBox(height: 8),
                        const Text('La ricerca è terminata. Puoi riprovare o tornare alla Home.',
                          style: TextStyle(color: kSmorto)),
                        const SizedBox(height: 16),
                        PulsanteOro('Riprova la ricerca', onTap: _cercaAvversario),
                        TextButton(onPressed: _tornaAllaHome, child: const Text('HOME')),
                      ],
                    )),
                  ] else ...[
                    _ArenaDuello(amichevole: widget.amichevole, classificata: widget.classificata, abilita: g.progressi.livelloOnesto),
                    const SizedBox(height: 18),
                    Pannello(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (!widget.amichevole) ...[
                          Text(widget.classificata ? 'Sfida classificata' : 'Sfida classica', style: serif(21)),
                          const SizedBox(height: 6),
                          Text(widget.classificata ? 'Prima cerchiamo un giocatore, poi un rivale simulato. Il risultato conta per il rating di entrambi.' : 'Cerchiamo prima un giocatore. Dopo cinque secondi può entrare un rivale simulato del circuito.',
                              style: TextStyle(color: kSmorto, height: 1.35)),
                          const SizedBox(height: 12),
                          if (!widget.classificata && g.vittorieClassiche < 10)
                            Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(
                              '${g.vittorieClassiche}/10 vittorie per la Classificata. Conta anche un enigma risolto contro un rivale del circuito.',
                              style: const TextStyle(color: kOroChiaro))),
                          _occupato ? const SizedBox() : PulsanteOro('Cerca avversario', onTap: _cercaAvversario),
                          const SizedBox(height: 22),
                        ],
                        Text('Sfida un amico', style: serif(21)),
                        const SizedBox(height: 6),
                        if (widget.amichevole) ...[
                          const Text('Invita un amico o un membro del tuo club. Questa partita non modifica la classifica.'),
                          TextField(controller: _nickAmico, autocorrect: false, decoration: const InputDecoration(labelText: 'Nickname del giocatore')),
                          const SizedBox(height: 12),
                          PulsanteOro('Invita al duello', onTap: _occupato ? null : () {
                            final nick = _nickAmico.text.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
                            if (nick.isEmpty) { _avviso(context, 'Inserisci il nickname del giocatore.'); return; }
                            _invita(nick);
                          }),
                        ] else ...[
                          const Text('Create il duello, giocate lo stesso enigma nello stesso momento e vedete in diretta quanto è vicino l\'altro.',
                              style: TextStyle(color: kSmorto, height: 1.35)),
                          const SizedBox(height: 12),
                          _occupato ? const Center(child: CircularProgressIndicator(color: kOro)) : PulsanteOro('Crea un duello', onTap: _crea),
                        ],
                      ]),
                    ),
                    const SizedBox(height: 14),
                    Pannello(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text('Hai un codice?', style: serif(21)),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _codice,
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          textAlign: TextAlign.center,
                          style: serif(30, spacing: .3),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: '0000',
                            hintStyle: const TextStyle(color: kSmorto),
                            filled: true,
                            fillColor: const Color(0xCC110E26),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        PulsanteOro('Entra nel duello', onTap: _occupato ? null : _entra),
                      ]),
                    ),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Arena centrale: la scelta del duello resta leggibile anche prima del matchmaking.
class _ArenaDuello extends StatelessWidget {
  final bool amichevole, classificata;
  final int abilita;
  const _ArenaDuello({required this.classificata, required this.amichevole, required this.abilita});

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minHeight: 105 + MediaQuery.textScalerOf(context).scale(140)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF482381), Color(0xFF18295C), Color(0xFF30144D)],
          ),
          border: Border.all(color: kOroChiaro, width: 1.4),
          boxShadow: const [BoxShadow(color: Color(0x775F32B0), blurRadius: 28, spreadRadius: 2)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Stack(children: [
            Positioned.fill(child: Image.asset(kImgArte('anfiteatro'), fit: BoxFit.cover)),
            const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Color(0xBD101225), Color(0x42161A35), Color(0xDE101225)])))),
            const Positioned(top: -55, right: -25, child: _DuelloAnello(dimensione: 210)),
            const Positioned(bottom: -80, left: -45, child: _DuelloAnello(dimensione: 220)),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                Text(amichevole ? 'ARENA AMICHEVOLE' : classificata ? 'ARENA CLASSIFICATA' : 'ARENA CLASSICA',
                    style: const TextStyle(color: kCiano, letterSpacing: 2.4, fontSize: 11, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _Duellante(emblema: Emblema.scudo, nome: 'TU', colore: kOroChiaro),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: .5, end: 1),
                    duration: const Duration(milliseconds: 900),
                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [Color(0xFFFFF1BC), Color(0xFFDF8B45), Color(0xFF613084)]),
                        boxShadow: [BoxShadow(color: Color(0xAADD9BFF), blurRadius: 24, spreadRadius: 3)],
                      ),
                      child: const SigilloStellare(Emblema.arena, kOroChiaro, 46),
                    ),
                  ),
                  _Duellante(emblema: Emblema.scudo, nome: 'RIVALE', colore: kCiano),
                ]),
                const SizedBox(height: 12),
                Text('Stesso enigma · una sola parola vincente', style: serif(17, color: kTesto), textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(amichevole ? 'Sfida fra amici · nessun punto classificata' : 'Abilità attuale $abilita · sfida in tempo reale',
                    style: const TextStyle(color: kOroChiaro, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
      );
}

class _DuelloAnello extends StatelessWidget {
  final double dimensione;
  const _DuelloAnello({required this.dimensione});
  @override
  Widget build(BuildContext context) => Container(
        width: dimensione,
        height: dimensione,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x668DEAFF), width: 2),
            boxShadow: const [BoxShadow(color: Color(0x443DD3FF), blurRadius: 24)]),
      );
}

class _Duellante extends StatelessWidget {
  final Emblema emblema;
  final String nome;
  final Color colore;
  const _Duellante({required this.emblema, required this.nome, required this.colore});
  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF191439), border: Border.all(color: colore, width: 2),
              boxShadow: [BoxShadow(color: colore.withValues(alpha: .5), blurRadius: 18)]),
          padding: const EdgeInsets.all(11), child: SigilloStellare(emblema, colore, 44),
        ),
        const SizedBox(height: 5),
        Text(nome, style: TextStyle(color: colore, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.8)),
      ]);
}

/// Sopra la partita: l'avversario in diretta (aggiornato ogni 2 secondi).
class _BarraDuello extends StatefulWidget {
  final Gioco gioco;
  final String codice;
  final Map<String, dynamic> iniziale;
  final ValueChanged<Map<String,dynamic>> onEsito;
  const _BarraDuello({required this.gioco, required this.codice, required this.iniziale, required this.onEsito});
  @override
  State<_BarraDuello> createState() => _BarraDuelloState();
}

class _BarraDuelloState extends State<_BarraDuello> {
  Timer? _t;
  Map<String, dynamic>? _d;
  @override
  void initState() {
    super.initState();
    _d = widget.iniziale;
    _leggi();
    _t = Timer.periodic(const Duration(seconds: 2), (_) => _leggi());
  }

  bool _legge = false;
  Future<void> _leggi() async {
    if (_legge) return;
    _legge = true;
    try {
      final (j, _) = await widget.gioco.account.acc('duello-stato', {'codice':widget.codice});
      if (!mounted || j?['duello'] is! Map) return;
      final d = Map<String,dynamic>.from(j!['duello'] as Map);
      setState(() => _d = d);
      if ((d['vincitore'] ?? '').toString().isNotEmpty) {
        _t?.cancel(); widget.onEsito(d);
      }
    } finally { _legge = false; }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = _d?['avversario'] as Map?;
    final vincitore = (_d?['vincitore'] ?? '').toString();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF37263A), Color(0xFF17162F), Color(0xFF163544)]),
        borderRadius: BorderRadius.circular(14), border: Border.all(color: kBordoOro)),
      child: Column(children: [
        InkWell(onTap: a?['simulato'] == true ? () => mostraProfiloRivale(context, widget.gioco, a!) : null,
          child: PistaDuello(mio: ((_d?['io'] as Map?)?['best'] as num?)?.toDouble() ?? 0,
          vinteIo: ((_d?['serie'] as Map?)?['io'] as num?)?.toInt(),
          vinteRivale: ((_d?['serie'] as Map?)?['rivale'] as num?)?.toInt(),
          altro: (a?['best'] as num?)?.toDouble(), rivale: a == null ? 'In attesa…' : a['simulato'] == true ? '@${a['nick']} · Circuito' : '@${a['nick']}')),
        if (vincitore.isNotEmpty || a?['arreso'] == true)
          Text(vincitore == '-' ? 'Nessun vincitore' : vincitore.isNotEmpty ? 'Vince @$vincitore' : 'Il rivale si è arreso',
            style: const TextStyle(color: kOroChiaro)),
      ]),
    );
  }
}

// ---------------------------------------------------------------- idea 1: enigmi dei giocatori

/// Crea un enigma: parola + 5 indizi dal più difficile al più facile. L'admin lo approva; se entra nel gioco +50 monete.
class SchermataCreaEnigma extends StatefulWidget {
  final Gioco gioco;
  const SchermataCreaEnigma({super.key, required this.gioco});
  @override
  State<SchermataCreaEnigma> createState() => _SchermataCreaEnigmaState();
}

class _SchermataCreaEnigmaState extends State<SchermataCreaEnigma> {
  final _parola = TextEditingController();
  final _indizi = List.generate(5, (_) => TextEditingController());
  bool _invio = false;

  @override
  void dispose() {
    _parola.dispose();
    for (final c in _indizi) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _manda() async {
    final g = widget.gioco;
    final parola = normalizza(_parola.text.trim());
    final indizi = [for (final c in _indizi) c.text.trim()];
    String? err;
    if (!g.account.registrato) {
      err = 'Serve un account per proporre enigmi.';
    } else if (parola.isEmpty || !g.sasd.conosce(parola)) {
      err = 'Non conosco la parola «$parola»: scegline un\'altra.';
    } else if (indizi.any((t) => t.isEmpty)) {
      err = 'Scrivi tutti e 5 gli indizi.';
    } else if (indizi.any((t) => !AehtraGioco.nonSvela(t, parola, const []))) {
      err = 'Un indizio contiene la parola: riscrivilo.';
    } else if (indizi.any((t) => !AehtraGioco.pulito(t)) || !AehtraGioco.pulito(parola)) {
      err = 'C\'è una parola che non va bene.';
    }
    if (err != null) {
      _avviso(context, err, errore: true);
      return;
    }
    setState(() => _invio = true);
    final (_, e) = await g.account.proponiEnigma(parola, indizi);
    if (!mounted) return;
    setState(() => _invio = false);
    if (e != null) {
      _avviso(context, e, errore: true);
      return;
    }
    _avviso(context, 'Inviato! Se l\'admin lo approva entra nel gioco con il tuo nome e ricevi 50 monete.');
    _parola.clear();
    for (final c in _indizi) {
      c.clear();
    }
  }

  InputDecoration _stile(String t) => InputDecoration(
        labelText: t,
        labelStyle: const TextStyle(color: kSmorto),
        filled: true,
        fillColor: const Color(0xCC110E26),
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kOro)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'osservatorio', 
          child: SafeArea(
            child: Column(children: [
              Intestazione(gioco: widget.gioco, titolo: 'Crea un enigma'),
              Expanded(
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  const Text(
                      'Scegli una parola e scrivi 5 indizi, dal più difficile (il primo) al più facile (l\'ultimo, quasi una definizione). '
                      'Non usare la parola negli indizi.',
                      style: TextStyle(color: kSmorto, height: 1.4)),
                  const SizedBox(height: 14),
                  TextField(controller: _parola, style: const TextStyle(color: kTesto, fontSize: 18), decoration: _stile('La parola segreta')),
                  const SizedBox(height: 12),
                  for (var i = 0; i < 5; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: _indizi[i],
                        maxLength: 160,
                        maxLines: 2,
                        minLines: 1,
                        style: const TextStyle(color: kTesto),
                        decoration: _stile('Indizio ${i + 1}${i == 0 ? ' · il più difficile' : i == 4 ? ' · il più facile' : ''}'),
                      ),
                    ),
                  _invio ? const Center(child: CircularProgressIndicator(color: kOro)) : PulsanteOro('Manda all\'admin', onTap: _manda),
                  const SizedBox(height: 8),
                  if (widget.gioco.account.registrato)
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataMieProposte(gioco: widget.gioco))),
                      icon: const Icon(Icons.history_edu_rounded, color: kOroChiaro),
                      label: const Text('Le mie proposte', style: TextStyle(color: kOroChiaro)),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------- le mie proposte (dicembre 2026)

/// Stato delle proposte inviate: l'admin le legge prima che arrivino a Surrexi; il motivo del rifiuto è visibile.
class SchermataMieProposte extends StatefulWidget {
  final Gioco gioco;
  const SchermataMieProposte({super.key, required this.gioco});
  @override
  State<SchermataMieProposte> createState() => _SchermataMieProposteState();
}

class _SchermataMieProposteState extends State<SchermataMieProposte> {
  List<Map<String, dynamic>>? _lista;
  String? _errore;

  static const _stati = {
    'in_attesa_admin': ('In attesa dell\'admin', kCiano),
    'in_revisione_aethra': ('Surrexi la sta migliorando', kOroChiaro),
    'in_attesa_admin_dopo_aethra': ('Migliorata da Surrexi: decide l\'admin', kOroChiaro),
    'approvata': ('Approvata: è nel gioco', Color(0xFF66E9AE)),
    'rifiutata': ('Non approvata', Color(0xFFFF5C7A)),
    'cancellata': ('Ritirata', kSmorto),
  };

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    if (!widget.gioco.account.registrato) return;
    final (j, e) = await widget.gioco.account.acc('proposte');
    if (!mounted) return;
    setState(() {
      _errore = e;
      _lista = e != null ? null : [for (final x in j?['proposte'] as List? ?? const []) Map<String, dynamic>.from(x as Map)];
    });
  }

  Future<void> _ritira(Map<String, dynamic> p) async {
    final (_, e) = await widget.gioco.account.acc('proposta-ritira', {'id': p['id']});
    if (!mounted) return;
    _avviso(context, e ?? 'Proposta ritirata.', errore: e != null);
    _carica();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'osservatorio', 
          child: SafeArea(
            child: Column(children: [
              Intestazione(gioco: widget.gioco, titolo: 'Le mie proposte'),
              Expanded(
                child: !widget.gioco.account.registrato
                    ? InvitoAccount(widget.gioco, 'Accedi per seguire la revisione dei tuoi enigmi.')
                    : _lista == null
                    ? Center(child: _errore != null ? ErroreCaricamento(_errore!, riprova: _carica) : const CircularProgressIndicator(color: kOro))
                    : RefreshIndicator(
                        color: kOro,
                        onRefresh: _carica,
                        child: ListView(padding: const EdgeInsets.all(16), children: [
                          if (_lista!.isEmpty) const Text('Non hai ancora proposto enigmi.', style: TextStyle(color: kSmorto)),
                          for (final p in _lista!)
                            Pannello(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('«${p['parola']}»', style: serif(19)),
                                Text((_stati[p['stato']] ?? (p['stato'].toString(), kSmorto)).$1,
                                    style: TextStyle(color: (_stati[p['stato']] ?? ('', kSmorto)).$2, fontWeight: FontWeight.w800)),
                                if ((p['motivo'] ?? '').toString().isNotEmpty)
                                  Text('Motivo: ${p['motivo']}', style: const TextStyle(color: kTesto, height: 1.35)),
                                const SizedBox(height: 4),
                                for (final (i, t) in (p['indizi'] as List? ?? const []).indexed)
                                  Text('${i + 1}. $t', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                                if (p['stato'] == 'in_attesa_admin')
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(onPressed: () => _ritira(p), child: const Text('Ritira', style: TextStyle(color: kSmorto))),
                                  ),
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

// ---------------------------------------------------------------- idea 5: collezione di parole

/// Tutte le parole che hai trovato, divise per tema, con quante ne mancano.
class SchermataParole extends StatelessWidget {
  final Gioco gioco;
  const SchermataParole({super.key, required this.gioco});

  @override
  Widget build(BuildContext context) {
    final g = gioco;
    final perTema = <String, List<Enigma>>{};
    for (final e in g.catalogo.tutti) {
      perTema.putIfAbsent(g.temaDi(e) ?? 'Varie', () => []).add(e);
    }
    final temi = perTema.keys.toList()
      ..sort((a, b) {
        double q(String t) => perTema[t]!.where((e) => g.progressi.risolti.contains(e.id)).length / perTema[t]!.length;
        return q(b).compareTo(q(a));
      });
    final trovate = g.catalogo.tutti.where((e) => g.progressi.risolti.contains(e.id)).length;
    // idea 30: album delle parole rare (difficoltà da «expert» in su)
    final rari = {for (final e in g.catalogo.tutti) if (Progressi.valoreDifficolta(g.difficoltaDi(e)) >= 1300) e.id};
    final rariPresi = rari.where(g.progressi.risolti.contains).length;
    // idea 29: badge di maestria per tema
    int medaglia(String t) {
      final l = perTema[t]!, q = l.where((e) => g.progressi.risolti.contains(e.id)).length / l.length;
      return q >= 1 ? 3 : q >= .6 ? 2 : q >= .25 ? 1 : 0;
    }
    final medaglie = [for (final t in temi) medaglia(t)];
    return Scaffold(
      body: Cosmo(scena: 'osservatorio', 
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Le tue parole'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 20), children: [
                Text('$trovate parole trovate su ${g.catalogo.tutti.length}', style: serif(19)),
                const SizedBox(height: 4),
                Text('💎 Parole rare: $rariPresi su ${rari.length}   ·   🥇 ${medaglie.where((m) => m == 3).length}  🥈 ${medaglie.where((m) => m == 2).length}  🥉 ${medaglie.where((m) => m == 1).length}',
                    style: const TextStyle(color: kOroChiaro)),
                const Text('Maestria: bronzo al 25% del tema, argento al 60%, oro al 100%. Le parole rare brillano in viola.',
                    style: TextStyle(color: kSmorto, fontSize: 12.5)),
                const SizedBox(height: 10),
                for (final (i, t) in temi.indexed) _Tema(tema: t, enigmi: perTema[t]!, risolti: g.progressi.risolti, rari: rari, medaglia: medaglie[i]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Tema extends StatelessWidget {
  final String tema;
  final List<Enigma> enigmi;
  final Set<String> risolti, rari;
  final int medaglia;
  const _Tema({required this.tema, required this.enigmi, required this.risolti, this.rari = const {}, this.medaglia = 0});
  @override
  Widget build(BuildContext context) {
    final presiE = [for (final e in enigmi) if (risolti.contains(e.id)) e]..sort((a, b) => a.parola.compareTo(b.parola));
    final presi = [for (final e in presiE) e.parola];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1738),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: presi.length == enigmi.length ? kBordoOro : const Color(0xFF3F3578)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (medaglia > 0) MedagliaPodio(4-medaglia,lato:22),
          Expanded(child: Text(tema, style: serif(17, color: kOroTitolo, spacing: .02))),
          Text('${presi.length}/${enigmi.length}', style: const TextStyle(color: kOro, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: presi.length / enigmi.length, minHeight: 5, color: kOro, backgroundColor: const Color(0x33FFFFFF)),
        ),
        if (presi.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final e in presiE)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: rari.contains(e.id) ? const Color(0x55B04DFF) : const Color(0x33E9C88D),
                  border: rari.contains(e.id) ? Border.all(color: const Color(0xFFC9A0FF)) : null,
                ),
                child: Text(rari.contains(e.id) ? '💎 ${e.parola}' : e.parola,
                    style: TextStyle(color: rari.contains(e.id) ? const Color(0xFFE6D2FF) : kOroChiaro, fontSize: 13)),
              ),
          ]),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------- idea 7: storico partite

/// Le ultime 150 partite, dalla più recente.
class SchermataStorico extends StatelessWidget {
  final Gioco gioco;
  const SchermataStorico({super.key, required this.gioco});

  static const _modi = {'classic': 'Classica', 'daily': 'Daily', 'aehtra': 'Nuovi', 'filo': 'Filo'};

  @override
  Widget build(BuildContext context) {
    final l = gioco.progressi.storico;
    return Scaffold(
      body: Cosmo(scena: 'osservatorio', 
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: gioco, titolo: 'Storico partite'),
            Expanded(
              child: l.isEmpty
                  ? const MessaggioScena(child: Text('Ancora nessuna partita registrata.', style: TextStyle(color: kSmorto)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: l.length,
                      itemBuilder: (_, i) {
                        final x = l[i];
                        final vinta = x['r'] == true;
                        final quando = (x['q'] ?? '').toString().replaceFirst('T', ' ');
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B1738),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: vinta ? const Color(0x667BE0A0) : const Color(0x44FF9B9B)),
                          ),
                          child: Row(children: [
                            Icon(vinta ? Icons.check_circle_outline : Icons.cancel_outlined,
                                color: vinta ? const Color(0xFF7BE0A0) : const Color(0xFFFF9B9B)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(x['p'].toString().toUpperCase(), style: serif(17, spacing: .08)),
                                Text(
                                    '${_modi[x['m']] ?? x['m']} · ${x['i']} indizi · ${x['t']} tentativi · ${x['s']} s'
                                    '${vinta ? '' : ' · arrivato al ${x['b'] ?? 0}%'}',
                                    style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                              ]),
                            ),
                            Text(quando.length >= 16 ? '${quando.substring(8, 10)}/${quando.substring(5, 7)}\n${quando.substring(11, 16)}' : quando,
                                textAlign: TextAlign.right, style: const TextStyle(color: kSmorto, fontSize: 11.5)),
                          ]),
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
