import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/barra_affinita.dart';
import '../widget/personaggio.dart';
import '../widget/tastiera.dart';
import 'fine.dart';

/// La partita a tutto schermo (idea 41): indizi in alto, barra e tentativi al centro,
/// tastiera fissa in basso. Niente da scorrere per scrivere.
class SchermataPartita extends StatefulWidget {
  final Gioco gioco;
  final Enigma enigma;
  final Modo modo;
  const SchermataPartita({super.key, required this.gioco, required this.enigma, required this.modo});
  @override
  State<SchermataPartita> createState() => _SchermataPartitaState();
}

class _SchermataPartitaState extends State<SchermataPartita> {
  late final Partita _p = Partita(widget.enigma, widget.gioco.sasd, modo: widget.modo);
  final _rnd = math.Random();
  String _scritto = '';
  String? _avviso;
  Commento? _commento;
  bool _destra = false;
  int _chiaveCommento = 0;

  Regista get _regista => widget.gioco.regista;
  int get _risolti => widget.gioco.progressi.risolti.length;

  void _mostra(Commento? c) {
    if (c == null) return;
    setState(() {
      _commento = c;
      _destra = _rnd.nextBool();
      _chiaveCommento++;
    });
    final chiave = _chiaveCommento;
    Future<void>.delayed(const Duration(milliseconds: 4500), () {
      if (mounted && chiave == _chiaveCommento) setState(() => _commento = null);
    });
  }

  Future<void> _prova() async {
    final t = _scritto.trim();
    if (t.isEmpty) return;
    final e = _p.prova(t);
    setState(() {
      _avviso = switch (e.tipo) {
        TipoEsito.ripetuto => '«${e.tentativo!.parola}» l\'hai già provata',
        TipoEsito.sconosciuta => 'Non conosco «$t»: prova un\'altra parola',
        _ => null,
      };
      if (e.tipo != TipoEsito.sconosciuta) _scritto = '';
    });
    if (e.tipo == TipoEsito.risolto) {
      HapticFeedback.heavyImpact();
    } else if (e.tipo == TipoEsito.valido && e.tentativo!.percentuale >= 70) {
      HapticFeedback.mediumImpact();
    } else if (e.tipo == TipoEsito.valido) {
      HapticFeedback.lightImpact();
    }
    _mostra(_regista.dopo(_p, e, risolti: _risolti));
    if (_p.finita) await _concludi();
  }

  Future<void> _concludi() async {
    await widget.gioco.fine(_p);
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final prossimo = await mostraFine(context, _p, widget.gioco);
    if (!mounted) return;
    Navigator.of(context).pop(prossimo);
  }

  void _indizio() {
    if (!_p.altriIndizi || _p.finita) return;
    setState(_p.mostraIndizio);
    _mostra(_regista.indizio(_p.indiziVisibili));
  }

  Future<void> _menu() async {
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kNotte2,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.flag_outlined, color: kArancio),
              title: const Text('Arrenditi e scopri la parola'),
              onTap: () => Navigator.pop(c, 'resa')),
          ListTile(
              leading: const Icon(Icons.home_outlined, color: kAzzurro),
              title: const Text('Torna alla home'),
              onTap: () => Navigator.pop(c, 'home')),
        ]),
      ),
    );
    if (!mounted || scelta == null) return;
    if (scelta == 'home') {
      Navigator.of(context).pop();
      return;
    }
    final sicuro = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kNotte2,
        title: const Text('Sei sicuro?'),
        content: const Text('La parola verrà rivelata e la partita non darà punti.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Rivela')),
        ],
      ),
    );
    if (sicuro == true) {
      setState(_p.arrenditi);
      await _concludi();
    }
  }

  String get _titolo => switch (widget.modo) {
        Modo.daily => 'DAILY',
        Modo.aehtra => 'NUOVO ENIGMA',
        Modo.classic => 'CLASSIC',
      };

  @override
  Widget build(BuildContext context) {
    final ultimo = _p.tentativi.isEmpty ? null : _p.tentativi.last;
    final lista = _p.classifica;
    return Scaffold(
      body: Cosmo(
        opacita: .55,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            // barra in alto
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
              child: Row(children: [
                IconButton(icon: const Icon(Icons.close), onPressed: _menu),
                Expanded(
                  child: Column(children: [
                    Text(_titolo, style: const TextStyle(letterSpacing: 3, fontSize: 13, color: kOro, fontWeight: FontWeight.w700)),
                    Text('${widget.enigma.nomeDifficolta} · ${_p.tentativi.length} tentativi',
                        style: const TextStyle(fontSize: 12, color: Colors.white54)),
                  ]),
                ),
                IconButton(
                  tooltip: 'Nuovo indizio',
                  icon: Icon(Icons.lightbulb_outline, color: _p.altriIndizi ? kOro : Colors.white24),
                  onPressed: _p.altriIndizi ? _indizio : null,
                ),
              ]),
            ),
            // indizi
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(children: [
                for (var i = 0; i < _p.indiziTotali; i++)
                  if (i < _p.indiziVisibili)
                    _Indizio(numero: i + 1, testo: widget.enigma.indizi[i])
                  else if (i == _p.indiziVisibili)
                    _IndizioBloccato(numero: i + 1, onTap: _indizio),
              ]),
            ),
            // barra affinità + tentativi
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: BarraAffinita(percentuale: ultimo?.percentuale ?? 0, parola: ultimo?.parola),
            ),
            Expanded(
              child: Stack(children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 110),
                  children: [
                    for (final t in lista)
                      RigaTentativo(parola: t.parola, percentuale: t.percentuale, ordine: t.ordine, ultimo: identical(t, ultimo)),
                  ],
                ),
                // il personaggio che commenta spunta in basso, sopra la parola, e poi sparisce
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      transitionBuilder: (c, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                              position: Tween(begin: Offset(_destra ? .15 : -.15, 0), end: Offset.zero).animate(a), child: c)),
                      child: _commento == null
                          ? const SizedBox.shrink()
                          : Container(
                              key: ValueKey(_chiaveCommento),
                              padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [Color(0xF00D1020), Color(0x000D1020)]),
                              ),
                              child: PersonaggioCheParla(commento: _commento!, destra: _destra),
                            ),
                    ),
                  ),
                ),
              ]),
            ),
            // parola che si sta scrivendo
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xCC0B0A1C),
              child: Column(children: [
                if (_avviso != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(_avviso!, style: const TextStyle(color: kArancio, fontSize: 13)),
                  ),
                Text(_scritto.isEmpty ? 'Scrivi una parola…' : _scritto.toUpperCase(),
                    style: TextStyle(
                        fontSize: 24,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w600,
                        color: _scritto.isEmpty ? Colors.white30 : Colors.white)),
              ]),
            ),
            Tastiera(
              attiva: !_p.finita,
              onLettera: (l) => setState(() {
                _avviso = null;
                if (_scritto.length < 30) _scritto += l;
              }),
              onCancella: () => setState(() {
                _avviso = null;
                if (_scritto.isNotEmpty) _scritto = _scritto.substring(0, _scritto.length - 1);
              }),
              onInvio: _prova,
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom, child: const ColoredBox(color: Color(0xE60B0A1C))),
          ]),
        ),
      ),
    );
  }
}

class _Indizio extends StatelessWidget {
  final int numero;
  final String testo;
  const _Indizio({required this.numero, required this.testo});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 500),
        builder: (c, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: child)),
        child: Container(
          margin: const EdgeInsets.only(top: 5),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: kVela,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kAzzurro.withValues(alpha: .35)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$numero', style: const TextStyle(color: kAzzurro, fontWeight: FontWeight.w700)),
            const SizedBox(width: 10),
            Expanded(child: Text(testo, style: const TextStyle(fontSize: 14.5, height: 1.25))),
          ]),
        ),
      );
}

class _IndizioBloccato extends StatelessWidget {
  final int numero;
  final VoidCallback onTap;
  const _IndizioBloccato({required this.numero, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kBordo),
          ),
          child: Row(children: [
            const Icon(Icons.lock_outline, size: 16, color: Colors.white38),
            const SizedBox(width: 10),
            Text('Indizio $numero · tocca per svelarlo', style: const TextStyle(color: Colors.white38, fontSize: 13)),
          ]),
        ),
      );
}
