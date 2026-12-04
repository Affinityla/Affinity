import 'package:flutter/foundation.dart' show kIsWeb;
import '../widget/marchio.dart';
import '../widget/google_web_stub.dart' if (dart.library.js_interop) '../widget/google_web.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../servizi/account.dart' show kGoogleWebClientId;
import '../servizi/dati.dart';
import '../tema.dart';
import 'home.dart';

enum _Fase { scelta, crea, entra }

/// Dopo il caricamento: crea un account, entra con il tuo, oppure gioca come ospite.
class SchermataBenvenuto extends StatefulWidget {
  final Gioco gioco;
  const SchermataBenvenuto({super.key, required this.gioco});
  @override
  State<SchermataBenvenuto> createState() => _SchermataBenvenutoState();
}

class _SchermataBenvenutoState extends State<SchermataBenvenuto> {
  Gioco get g => widget.gioco;
  var _fase = _Fase.scelta;
  final _nick = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _invito = TextEditingController();
  String? _errore, _statoNick, _erroreGoogle;
  bool _nickOk = false, _occupato = false, _vedi = false, _googleOccupato = false;

  @override
  void dispose() {
    _nick.dispose();
    _email.dispose();
    _password.dispose();
    _invito.dispose();
    super.dispose();
  }

  void _vai(_Fase f) => setState(() {
        _fase = f;
        _errore = null;
      });

  void _apriHome() => Navigator.of(context).pushAndRemoveUntil(PageRouteBuilder(
        pageBuilder: (_, __, ___) => SchermataHome(gioco: g),
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
        transitionDuration: const Duration(milliseconds: 450),
      ), (_) => false);

  Future<void> _ospite() async {
    if (!g.account.registrato) {
      await g.prefs.remove('affinity-prima-sfida');
      g.progressi.nome = 'Ospite';
      await g.progressi.salva();
    }
    if (mounted) _apriHome();
  }

  Future<void> _google([String? tokenWeb]) async {
    if (_googleOccupato) return;
    setState(() {
      _googleOccupato = true;
      _erroreGoogle = null;
    });
    final e = tokenWeb == null ? await g.account.accediConGoogle() : await g.account.accediConTokenGoogle(tokenWeb);
    if (!mounted) return;
    setState(() => _googleOccupato = false);
    if (e == null && g.account.registrato) {
      _apriHome();
    } else {
      setState(() => _erroreGoogle = e);
    }
  }

  Future<void> _verificaNick() async {
    final n = _nick.text.trim().toLowerCase();
    if (n.isEmpty) return;
    setState(() => _statoNick = 'Controllo…');
    final e = await g.account.controllaNick(n);
    if (!mounted || _nick.text.trim().toLowerCase() != n) return;
    setState(() {
      _nickOk = e == null;
      _statoNick = e ?? 'Libero!';
    });
  }

  Future<void> _invia() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _occupato = true;
      _errore = null;
    });
    final String? e;
    if (_fase == _Fase.crea) {
      if (_password.text.length < 8) {
        e = 'La password deve avere almeno 8 caratteri.';
      } else {
        e = await g.account.registra(email: _email.text, password: _password.text, nick: _nick.text, invito: _invito.text);
      }
    } else {
      e = await g.account.entra(chi: _email.text, password: _password.text);
    }
    if (!mounted) return;
    setState(() {
      _occupato = false;
      _errore = e;
    });
    if (e == null) _apriHome();
  }

  /// Idea 97: codice di 6 cifre via email, poi password nuova.
  Future<void> _recupera() async {
    final email = TextEditingController(text: _email.text.contains('@') ? _email.text : '');
    final codice = TextEditingController(), nuova = TextEditingController();
    var inviato = false, occupato = false;
    String? messaggio;
    final entrato = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: const Color(0xFF1B1738),
          title: Text(inviato ? 'Controlla la posta' : 'Password dimenticata', style: const TextStyle(color: kTesto, fontSize: 18)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: email,
                enabled: !inviato,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: kTesto),
                decoration: const InputDecoration(labelText: 'Email dell\'account')),
            if (inviato) ...[
              TextField(
                  controller: codice,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: kTesto),
                  decoration: const InputDecoration(labelText: 'Codice di 6 cifre')),
              TextField(
                  controller: nuova,
                  obscureText: true,
                  style: const TextStyle(color: kTesto),
                  decoration: const InputDecoration(labelText: 'Nuova password (almeno 8 caratteri)')),
            ],
            if (messaggio != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(messaggio!, style: const TextStyle(color: Color(0xFFFF9B9B), fontSize: 13)),
              ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla')),
            TextButton(
              onPressed: occupato
                  ? null
                  : () async {
                      set(() => occupato = true);
                      final String? e;
                      if (!inviato) {
                        e = await g.account.recupera(email.text);
                        set(() {
                          occupato = false;
                          messaggio = e;
                          if (e == null) inviato = true;
                        });
                      } else {
                        e = await g.account.reimposta(email: email.text, codice: codice.text, password: nuova.text);
                        set(() {
                          occupato = false;
                          messaggio = e;
                        });
                        if (e == null && c.mounted) Navigator.pop(c, true);
                      }
                    },
              child: Text(inviato ? 'Cambia password' : 'Mandami il codice'),
            ),
          ],
        ),
      ),
    );
    email.dispose();
    codice.dispose();
    nuova.dispose();
    if (entrato == true && mounted) _apriHome();
  }

  InputDecoration _stile(String etichetta, IconData icona, {Widget? fine, String? aiuto, Color? coloreAiuto}) => InputDecoration(
        labelText: etichetta,
        labelStyle: const TextStyle(color: kSmorto),
        prefixIcon: Icon(icona, color: kOro, size: 20),
        suffixIcon: fine,
        helperText: aiuto,
        helperStyle: TextStyle(color: coloreAiuto ?? kSmorto, fontSize: 12.5),
        filled: true,
        fillColor: const Color(0xCC110E26),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF4E4392))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kOro, width: 1.5)),
      );

  Widget _logo() => Column(children: [
        const MarchioAffinity(altezza: 86),
        const SizedBox(height: 16),
        const MarchioAffinity(altezza: 34, scritta: true),
        const SizedBox(height: 6),
      ]);

  Widget _scelta() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Benvenuto', textAlign: TextAlign.center, style: serif(24)),
        const SizedBox(height: 6),
        const Text(
          'Con un account scegli il tuo nickname e i progressi restano salvati, anche se cambi telefono.',
          textAlign: TextAlign.center,
          style: TextStyle(color: kSmorto, fontSize: 14, height: 1.35),
        ),
        const SizedBox(height: 18),
        PulsanteOro('Crea account', onTap: () => _vai(_Fase.crea)),
        const SizedBox(height: 10),
        _PulsanteBordo('Ho già un account', onTap: () => _vai(_Fase.entra)),
        if (kGoogleWebClientId.isNotEmpty) ...[
          const SizedBox(height: 10),
          if (kIsWeb) pulsanteGoogleWeb(_google) else _PulsanteBordo('Continua con Google', icona: Icons.g_mobiledata_rounded, onTap: _googleOccupato ? null : _google),
          if (_googleOccupato) const Padding(padding: EdgeInsets.only(top: 8), child: Center(child: CircularProgressIndicator())),
          if (_erroreGoogle != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_erroreGoogle!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF8A8A), fontSize: 13)),
            ),
        ],
        const SizedBox(height: 14),
        TextButton(
          onPressed: Navigator.canPop(context) ? () => Navigator.pop(context) : _ospite,
          child: Text(Navigator.canPop(context) ? 'Torna al gioco' : 'Entra come ospite', style: const TextStyle(color: kOroChiaro, fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        const Text(kIsWeb ? 'Da ospite i progressi si salvano in questo browser.' : 'Da ospite i progressi restano solo su questo telefono.',
            textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 12.5)),
      ]);

  Widget _modulo() {
    final crea = _fase == _Fase.crea;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        IconButton(onPressed: _occupato ? null : () => _vai(_Fase.scelta), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
        Expanded(child: Text(crea ? 'Crea il tuo account' : 'Entra', style: serif(22))),
      ]),
      const SizedBox(height: 10),
      if (crea) ...[
        Focus(
          onFocusChange: (f) {
            if (!f) _verificaNick();
          },
          child: TextField(
            controller: _nick,
            maxLength: 16,
            autocorrect: false,
            textCapitalization: TextCapitalization.none,
            style: const TextStyle(color: kTesto, fontSize: 16),
            onChanged: (_) => setState(() {
              _statoNick = null;
              _nickOk = false;
            }),
            decoration: _stile('Nickname', Icons.alternate_email,
                aiuto: _statoNick ?? 'Il nome che vedranno gli altri giocatori',
                coloreAiuto: _statoNick == null ? null : (_nickOk ? const Color(0xFF7BE0A0) : const Color(0xFFFF9B9B)),
                fine: _nickOk ? const Icon(Icons.check_circle, color: Color(0xFF7BE0A0)) : null),
          ),
        ),
        const SizedBox(height: 6),
      ],
      TextField(
        controller: _email,
        keyboardType: crea ? TextInputType.emailAddress : TextInputType.text,
        autocorrect: false,
        style: const TextStyle(color: kTesto, fontSize: 16),
        decoration: _stile(crea ? 'Email' : 'Email o nickname', Icons.mail_outline),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _password,
        obscureText: !_vedi,
        style: const TextStyle(color: kTesto, fontSize: 16),
        onSubmitted: (_) => _invia(),
        decoration: _stile('Password', Icons.lock_outline,
            aiuto: crea ? 'Almeno 8 caratteri' : null,
            fine: IconButton(
              onPressed: () => setState(() => _vedi = !_vedi),
              icon: Icon(_vedi ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: kSmorto),
            )),
      ),
      if (crea) ...[
        const SizedBox(height: 12),
        TextField(
          controller: _invito,
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(color: kTesto, fontSize: 16),
          decoration: _stile('Codice di un amico (facoltativo)', Icons.card_giftcard,
              aiuto: 'AFF-… · dopo 5 partite ricevete 100 monete a testa'),
        ),
      ],
      if (!crea)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _occupato ? null : _recupera,
            child: const Text('Password dimenticata?', style: TextStyle(color: kSmorto, fontSize: 13.5)),
          ),
        ),
      if (_errore != null) ...[
        const SizedBox(height: 12),
        Text(_errore!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFF9B9B), fontSize: 14)),
      ],
      const SizedBox(height: 18),
      _occupato
          ? const Center(child: SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 2.4, color: kOro)))
          : PulsanteOro(crea ? 'Crea account' : 'Entra', onTap: _invia),
      if (crea)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(alignment: WrapAlignment.center, children: [
            const Text('Creando l\'account accetti i ', style: TextStyle(color: kSmorto, fontSize: 12.5)),
            GestureDetector(
              onTap: () => launchUrl(Uri.parse('https://affinity.sascau1607.workers.dev/legale/termini.html'), mode: LaunchMode.inAppBrowserView),
              child: const Text('termini d\'uso', style: TextStyle(color: kCiano, fontSize: 12.5, decoration: TextDecoration.underline)),
            ),
            const Text(' e leggi l\'', style: TextStyle(color: kSmorto, fontSize: 12.5)),
            GestureDetector(
              onTap: () => launchUrl(Uri.parse('https://affinity.sascau1607.workers.dev/legale/privacy.html'), mode: LaunchMode.inAppBrowserView),
              child: const Text('informativa privacy', style: TextStyle(color: kCiano, fontSize: 12.5, decoration: TextDecoration.underline)),
            ),
          ]),
        ),
      const SizedBox(height: 10),
      TextButton(
        onPressed: _occupato ? null : () => _vai(crea ? _Fase.entra : _Fase.crea),
        child: Text(crea ? 'Hai già un account? Entra' : 'Non hai un account? Creane uno',
            style: const TextStyle(color: kOroChiaro, fontSize: 14.5)),
      ),
      if (crea)
        const Text('La password viene salvata cifrata sul server di Allusive: nessuno può leggerla.',
            textAlign: TextAlign.center, style: TextStyle(color: kSmorto, fontSize: 12)),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kInchiostro,
        resizeToAvoidBottomInset: true,
        body: Cosmo(scena: 'osservatorio', 
          intensitaNebulosa: .56,
          accento: kViola,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(children: [
                    if (_fase == _Fase.scelta && Navigator.canPop(context))
                      const Align(alignment: Alignment.centerLeft, child: BackButton()),
                    if (_fase == _Fase.scelta) ...[_logo(), const SizedBox(height: 30)] else const SizedBox(height: 8),
                    Pannello(
                      padding: const EdgeInsets.all(20),
                      raggio: 22,
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        child: _fase == _Fase.scelta ? _scelta() : _modulo(),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Pulsante con solo il bordo dorato.
class _PulsanteBordo extends StatelessWidget {
  final String testo;
  final VoidCallback? onTap;
  final IconData? icona;
  const _PulsanteBordo(this.testo, {required this.onTap, this.icona});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kOro, width: 1.3),
              color: const Color(0x55241C3A),
            ),
            child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 38), child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icona != null) ...[Icon(icona, color: kOroChiaro, size: 20), const SizedBox(width: 8)],
                  Flexible(child: Text(testo, textAlign: TextAlign.center, style: const TextStyle(color: kOroChiaro, fontSize: 17, fontWeight: FontWeight.w700))),
                ],
              ),
            )),
          ),
        ),
      );
}

class InvitoAccount extends StatelessWidget {
  final Gioco gioco;
  final String testo;
  const InvitoAccount(this.gioco, this.testo, {super.key});

  @override
  Widget build(BuildContext context) => MessaggioScena(
    icona: Icons.account_circle_outlined,
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(testo, style: const TextStyle(color: kTesto, height: 1.35)),
      TextButton(onPressed: () => Navigator.push(context, rottaBenvenuto(gioco)), child: const Text('Accedi o crea account')),
    ]),
  );
}

/// Usato da altre schermate per riportare al benvenuto (dopo «Esci dall'account»).
Route<void> rottaBenvenuto(Gioco g) => MaterialPageRoute(builder: (_) => SchermataBenvenuto(gioco: g));
