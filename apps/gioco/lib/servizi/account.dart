import 'dart:async';
import 'dart:convert';
import 'package:aehtra_core/aehtra_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dati.dart';

// Client ID OAuth di Google per il gioco Allusive (progetto Google Cloud/Firebase, bundle
// com.affinityla.affinity), tenuti volutamente separati da quelli di Aethra Lab.
// Da riempire con i client ID veri (Web e iOS) prima che il tasto Google compaia nel gioco.
const kGoogleWebClientId = '35793393749-5t2tdcm9to478h8kn50vk8h9tlpoan8r.apps.googleusercontent.com';
const kGoogleIosClientId = '35793393749-4i2ici3lrdvmfvk9urg3l8l2kncometa.apps.googleusercontent.com';

/// Account Allusive: registrazione, accesso, nickname e salvataggio dei progressi
/// sul server di Allusive (rotte /api/acc/ del worker, Durable Object «Utenti»).
/// Chi entra come ospite gioca solo sul telefono.
class Account {
  static const _k = 'affinity-account-v1';
  static final nickValido = RegExp(r'^[a-z0-9_.]{3,16}$');

  final SharedPreferences _p;
  final Server _s;
  final Progressi progressi;

  String? token;
  String nick = '', codice = '', email = '';
  bool admin = false;
  String? ultimoSalvataggio;

  /// Altri dati già presenti sull'account (per esempio quelli di un'altra versione del gioco): si conservano.
  Map<String, dynamic> _altri = {};
  Timer? _attesa;

  Account(this._p, this._s, this.progressi) {
    try {
      final j = jsonDecode(_p.getString(_k) ?? '{}') as Map<String, dynamic>;
      token = j['token'] as String?;
      nick = (j['nick'] as String?) ?? '';
      codice = (j['codice'] as String?) ?? '';
      email = (j['email'] as String?) ?? '';
      admin = j['admin'] == true;
      ultimoSalvataggio = j['ultimo'] as String?;
      _altri = (j['altri'] as Map<String, dynamic>?) ?? {};
    } catch (_) {}
    progressi.dopoSalvataggio = () {
      if (!registrato) return;
      _attesa?.cancel();
      _attesa = Timer(const Duration(seconds: 3), salvaSulServer);
    };
  }

  bool get registrato => token != null;

  // ---- economia sul server (dicembre 2026): quando il server la attiva, vale il suo saldo
  bool economiaAttiva = false;
  int? xpServer, ratingServer;
  static const _kCodaEco = 'affinity-coda-economia-v1';

  void _economia(Object? e) {
    if (e is! Map || e['monete'] is! num) return;
    economiaAttiva = true;
    progressi.monete = (e['monete'] as num).toInt();
    xpServer = (e['xp'] as num?)?.toInt();
    ratingServer = (e['rating'] as num?)?.toInt();
    if (xpServer != null && xpServer! > progressi.punti) progressi.punti = xpServer!;
  }

  /// Crea il saldo sul server (solo se il server ha attivato l'economia) dopo aver salvato i progressi.
  Future<void> avviaEconomia() async {
    if (!registrato) return;
    final (j, _) = await _chiama('economia-avvia', {});
    if (j != null && j['attivo'] == true) {
      _economia(j['saldo']);
      await progressi.salva();
    }
  }

  void applicaSaldo(Object? saldo) {
    if (!economiaAttiva || saldo is! Map || saldo['monete'] is! num) return;
    _economia(saldo);
    progressi.salva();
  }

  static String nuovaChiave() {
    final r = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$r-${(r.hashCode ^ identityHashCode(Object())).toUnsigned(32).toRadixString(36)}';
  }

  /// Un movimento di monete già fatto sul telefono: con l'economia attiva lo conferma il server
  /// (fisso, a tetto o spesa: decide il server) e il saldo del server sostituisce quello del telefono.
  /// Senza rete resta in coda con la stessa chiave: un nuovo invio non conta mai due volte.
  Future<void> movimento(String voce, int monete, {String? rif}) async {
    if (!economiaAttiva || !registrato) return;
    final dati = {'voce': voce, 'monete': monete, if (rif != null) 'rif': rif, 'chiave': nuovaChiave()};
    await _inviaEco('movimento', dati);
  }

  /// Partita finita: il server calcola monete e XP (una sola volta per enigma).
  Future<void> partitaEsito(Map<String, dynamic> dati) async {
    if (!economiaAttiva || !registrato) return;
    await _inviaEco('partita-esito', dati);
  }

  Future<void> _inviaEco(String rotta, Map<String, dynamic> dati) async {
    await svuotaCodaEconomia();
    final (j, e) = await _chiama(rotta, dati);
    if (e == _senzaRete) {
      final coda = _p.getStringList(_kCodaEco) ?? [];
      coda.add(jsonEncode({'r': rotta, 'd': dati}));
      await _p.setStringList(_kCodaEco, coda.length > 200 ? coda.sublist(coda.length - 200) : coda);
    } else if (j != null) {
      applicaSaldo(j['saldo']);
    }
  }

  Future<void> svuotaCodaEconomia() async {
    final coda = _p.getStringList(_kCodaEco) ?? [];
    if (coda.isEmpty || token == null) return;
    var i = 0;
    for (; i < coda.length; i++) {
      final m = jsonDecode(coda[i]) as Map<String, dynamic>;
      final (j, e) = await _chiama(m['r'] as String, (m['d'] as Map).cast<String, dynamic>());
      if (e == _senzaRete) break;
      if (j != null) applicaSaldo(j['saldo']);
    }
    await _p.setStringList(_kCodaEco, coda.sublist(i));
  }
  Map<String, String> get auth => token == null ? const {} : {'authorization': 'Bearer $token'};

  Future<void> _ricorda() => _p.setString(
      _k,
      jsonEncode({
        'token': token,
        'nick': nick,
        'codice': codice,
        'email': email,
        'admin': admin,
        'ultimo': ultimoSalvataggio,
        'altri': _altri,
      }));

  /// Risposta del server, oppure un errore leggibile.
  Future<(Map<String, dynamic>?, String?)> _chiama(String rotta, Map<String, dynamic>? dati) => _richiesta('/api/acc/$rotta', dati);

  /// Rotte dell'account (amici, sfide, inviti, lega…): /api/acc/...
  Future<(Map<String, dynamic>?, String?)> acc(String rotta, [Map<String, dynamic>? dati]) => _chiama(rotta, dati);

  static const _kCoda = 'affinity-coda-v1';
  static const _senzaRete = 'Nessuna connessione con il server. Riprova tra poco.';

  /// Idea 37: come [acc], ma se manca la rete la chiamata resta in coda (sul telefono) e parte appena torna la connessione.
  /// Prima di ogni nuova chiamata prova a svuotare la coda.
  Future<void> accInCoda(String rotta, Map<String, dynamic> dati) async {
    await svuotaCoda();
    final (_, e) = await _chiama(rotta, {...dati, 'quando': DateTime.now().toUtc().toIso8601String()});
    if (e == _senzaRete) {
      final coda = _p.getStringList(_kCoda) ?? [];
      coda.add(jsonEncode({'r': rotta, 'd': {...dati, 'quando': DateTime.now().toUtc().toIso8601String()}}));
      await _p.setStringList(_kCoda, coda.length > 60 ? coda.sublist(coda.length - 60) : coda);
    }
  }

  /// Manda le chiamate rimaste in coda senza rete (si ferma alla prima che fallisce ancora per la rete).
  Future<int> svuotaCoda() async {
    final coda = _p.getStringList(_kCoda) ?? [];
    if (coda.isEmpty || token == null) return coda.length;
    var i = 0;
    for (; i < coda.length; i++) {
      final m = jsonDecode(coda[i]) as Map<String, dynamic>;
      final (_, e) = await _chiama(m['r'] as String, (m['d'] as Map).cast<String, dynamic>());
      if (e == _senzaRete) break;
    }
    await _p.setStringList(_kCoda, coda.sublist(i));
    return coda.length - i;
  }

  /// Idea 97: chiede il codice per una password nuova (arriva per email).
  Future<String?> recupera(String email) async => (await _chiama('recupera', {'email': email.trim()})).$2;

  /// Imposta la password nuova con il codice ricevuto, ed entra.
  Future<String?> reimposta({required String email, required String codice, required String password}) async {
    final (j, e) = await _chiama('reimposta', {'email': email.trim(), 'codice': codice.trim(), 'password': password});
    if (e != null) return e;
    token = j!['token'] as String;
    _profilo(j['profilo'] as Map<String, dynamic>);
    _riprendi(j['salvataggio']);
    await _ricorda();
    await progressi.salva();
    return null;
  }

  /// Pannello admin dell'app (solo account con il ruolo admin): /api/gestione/...
  Future<(Map<String, dynamic>?, String?)> gestione(String rotta, [Map<String, dynamic>? dati]) =>
      _richiesta('/api/gestione/$rotta', dati);

  /// Idea 1: un enigma scritto dal giocatore va all'admin (se approvato entra nel gioco, +50 monete all'autore).
  Future<(Map<String, dynamic>?, String?)> proponiEnigma(String parola, List<String> indizi) =>
      _richiesta('/api/enigma-proponi', {'parola': parola, 'indizi': indizi});

  /// Una rotta del server fuori da /api/acc/ (con la sessione dell'account), per esempio la chat con Surrexi.
  Future<(Map<String, dynamic>?, String?)> richiestaLibera(String percorso, Map<String, dynamic>? dati) => _richiesta(percorso, dati);

  Future<(Map<String, dynamic>?, String?)> _richiesta(String percorso, Map<String, dynamic>? dati, {Map<String, String> extra = const {}}) async {
    try {
      final h = {...auth, ...extra};
      final r = dati == null
          ? await _s.get(percorso, intestazioni: h, attesa: const Duration(seconds: 20))
          : await _s.post(percorso, dati, intestazioni: h, attesa: const Duration(seconds: 20));
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      if (r.statusCode >= 400 || j['errore'] != null) return (null, (j['errore'] ?? 'Errore del server.').toString());
      return (j, null);
    } catch (_) {
      return (null, _senzaRete);
    }
  }

  void _profilo(Map<String, dynamic> p) {
    nick = (p['nick'] ?? '').toString();
    codice = (p['codice'] ?? '').toString();
    email = (p['email'] ?? '').toString();
    admin = p['admin'] == true;
    progressi.nome = nick;
  }

  /// Controlla se un nickname è libero. Restituisce null se va bene, altrimenti il motivo.
  Future<String?> controllaNick(String n) async {
    n = n.trim().toLowerCase();
    if (!nickValido.hasMatch(n)) return 'Da 3 a 16 caratteri: lettere minuscole, numeri, _ e .';
    final (j, e) = await _chiama('nick?n=${Uri.encodeQueryComponent(n)}', null);
    if (e != null) return e;
    return j!['libero'] == true ? null : 'Nickname già preso, scegline un altro.';
  }

  /// Crea un account nuovo. I progressi fatti da ospite passano all'account.
  Future<String?> registra({required String email, required String password, required String nick, String invito = ''}) async {
    final n = nick.trim().toLowerCase();
    final (j, e) =
        await _chiama('registra', {'email': email.trim(), 'password': password, 'nick': n, 'nome': n, if (invito.trim().isNotEmpty) 'invito': invito.trim()});
    if (e != null) return e;
    token = j!['token'] as String;
    _altri = {};
    _profilo(j['profilo'] as Map<String, dynamic>);
    await _ricorda();
    await progressi.salva();
    await salvaSulServer();
    return null;
  }

  /// Entra con email (o nickname) e password, e riprende i progressi salvati sull'account.
  Future<String?> entra({required String chi, required String password}) async {
    final (j, e) = await _chiama('entra', {'chi': chi.trim(), 'password': password});
    if (e != null) return e;
    token = j!['token'] as String;
    _profilo(j['profilo'] as Map<String, dynamic>);
    _riprendi(j['salvataggio']);
    await _ricorda();
    await progressi.salva();
    return null;
  }

  /// Accesso/registrazione con Google: verifica l'id_token sul server (rotta /api/acc/google),
  /// che crea l'account al primo accesso o collega quello già esistente con la stessa email.
  Future<String?> accediConGoogle() async {
    final google = GoogleSignIn(
      scopes: const ['email'],
      clientId: kGoogleIosClientId.isNotEmpty ? kGoogleIosClientId : null,
      serverClientId: kGoogleWebClientId.isNotEmpty ? kGoogleWebClientId : null,
    );
    GoogleSignInAccount? conto;
    try {
      conto = await google.signIn();
    } catch (_) {
      return 'Accesso con Google non riuscito.';
    }
    if (conto == null) return null; // annullato dall'utente
    final auth = await conto.authentication;
    final idToken = auth.idToken;
    if (idToken == null) return 'Accesso con Google non riuscito.';
    return accediConTokenGoogle(idToken);
  }

  Future<String?> accediConTokenGoogle(String idToken) async {
    final (j, e) = await _chiama('google', {'credential': idToken});
    if (e != null) return e;
    token = j!['token'] as String;
    _profilo(j['profilo'] as Map<String, dynamic>);
    if (j['nuovo'] == true) {
      // account nuovo: i progressi da ospite sul telefono migrano sul nuovo account.
      _altri = {};
      await _ricorda();
      await progressi.salva();
      await salvaSulServer();
    } else {
      _riprendi(j['salvataggio']);
      await _ricorda();
      await progressi.salva();
    }
    return null;
  }

  /// Usa i progressi dell'account se sono più avanti di quelli sul telefono.
  void _riprendi(Object? salvataggio) {
    if (salvataggio is! Map) return;
    final d = salvataggio['dati'];
    if (d is! Map) return;
    _altri = Map<String, dynamic>.from(d)..remove('nativa');
    final n = d['nativa'];
    if (n is Map<String, dynamic>) {
      // vale la copia più recente: così un salvataggio vecchio sull'account non riporta indietro
      // il telefono (per esempio il premio dei 7 giorni appena ritirato)
      final suo = (n['aggiornato'] as num? ?? 0).toInt();
      final piuRecente = suo > 0 ? suo > progressi.aggiornato : ((n['punti'] ?? 0) as int) > progressi.punti;
      if (piuRecente || _p.getBool('allusive-web-ripristino') == true) {
        final mio = nick;
        final accesso = progressi.accessoUltimo, serie = progressi.accessoSerie, daily = progressi.ultimaDaily;
        progressi.applica(n);
        progressi.nome = mio;
        // i giorni già ritirati/giocati non si perdono mai
        if (accesso != null && (progressi.accessoUltimo == null || accesso.compareTo(progressi.accessoUltimo!) > 0)) {
          progressi.accessoUltimo = accesso;
          progressi.accessoSerie = serie;
        }
        if (daily != null && (progressi.ultimaDaily == null || daily.compareTo(progressi.ultimaDaily!) > 0)) progressi.ultimaDaily = daily;
      }
    }
    ultimoSalvataggio = salvataggio['quando']?.toString();
  }

  /// Aggiorna profilo e progressi dal server (all'avvio).
  Future<void> aggiorna() async {
    if (!registrato) return;
    final (j, e) = await _chiama('io', null);
    if (e != null) {
      if (e.contains('Sessione')) await _dimentica();
      return;
    }
    if (j == null || j['profilo'] is! Map<String, dynamic>) return;
    _profilo(j['profilo'] as Map<String, dynamic>);
    _riprendi(j['salvataggio']);
    _economia(j['economia']);
    await _ricorda();
    if (_p.containsKey('allusive-web-ripristino')) await _p.remove('allusive-web-ripristino');
    await progressi.salva();
    if (!economiaAttiva) {
      await salvaSulServer();
      await avviaEconomia();
    } else {
      await svuotaCodaEconomia();
    }
  }

  /// Ritira i regali mandati dalla pagina admin (monete, cornici, titoli) e li aggiunge ai progressi.
  static const _kRitirati = 'affinity-regali-ritirati';

  Future<List<Regalo>> ritiraRegali() async {
    if (!registrato) return const [];
    final (j, e) = await _chiama('regali', null);
    if (e != null) return const [];
    final tutti = <Regalo>[];
    for (final x in j!['regali'] as List? ?? const []) {
      try {
        tutti.add(Regalo.daJson(Map<String, dynamic>.from(x as Map)));
      } catch (_) {}
    }
    if (tutti.isEmpty) return const [];
    // regali già ritirati su questo telefono: non si danno né si mostrano una seconda volta
    final ritirati = (_p.getStringList(_kRitirati) ?? const <String>[]).toSet();
    final nuovi = [for (final r in tutti) if (!ritirati.contains(r.id)) r];
    ritirati.addAll(nuovi.map((r) => r.id));
    await _p.setStringList(_kRitirati, ritirati.toList().length > 300 ? ritirati.toList().sublist(ritirati.length - 300) : ritirati.toList());
    // conferma subito al server (anche quelli vecchi, se la conferma precedente non era arrivata)
    await _chiama('regali-ok', {'ids': [for (final r in tutti) r.id]});
    if (nuovi.isEmpty) return const [];
    for (final r in nuovi) {
      if (!r.accreditato) progressi.monete += r.monete;
      progressi.punti += r.punti;
      progressi.gettoni += r.gettoni;
      progressi.scudi = (progressi.scudi + r.scudi).clamp(0, Progressi.maxScudi);
      if (r.oggetto.isNotEmpty) progressi.posseduti.add(r.oggetto);
    }
    await progressi.salva();
    await salvaSulServer();
    return nuovi;
  }

  /// Manda i progressi all'account.
  Future<bool> salvaSulServer() async {
    if (_p.getBool('allusive-web-ripristino') == true) return false;
    _attesa?.cancel();
    if (!registrato) return false;
    final (_, e) = await _richiesta('/api/acc/salva', {
      'dati': {..._altri, 'nativa': progressi.toJson()}
    }, extra: economiaAttiva ? const {'x-economia': '2'} : const {});
    if (e != null) return false;
    ultimoSalvataggio = DateTime.now().toUtc().toIso8601String();
    await _ricorda();
    return true;
  }

  /// Cambia nickname (solo per gli account registrati).
  Future<String?> cambiaNick(String n) async {
    n = n.trim().toLowerCase();
    if (!nickValido.hasMatch(n)) return 'Da 3 a 16 caratteri: lettere minuscole, numeri, _ e .';
    final (j, e) = await _chiama('profilo', {'nick': n, 'nome': n});
    if (e != null) return e;
    _profilo(j!['profilo'] as Map<String, dynamic>);
    await _ricorda();
    await progressi.salva();
    return null;
  }

  /// Esce dall'account: i progressi restano salvati sul server, il telefono torna ospite.
  Future<void> esci() async {
    await salvaSulServer();
    await _chiama('esci', {});
    await _dimentica();
    progressi.applica({});
    progressi.nome = 'Ospite';
    await progressi.salva();
  }

  /// Cancella l'account dal server (e i progressi del telefono): non si può annullare.
  Future<String?> eliminaAccount() async {
    final (_, e) = await _chiama('elimina-account', {'conferma': 'ELIMINA'});
    if (e != null) return e;
    for (final suffisso in ['solo','vittorie','risposte']) {
      await _p.remove('affinity-percorso-$codice-$suffisso');
    }
    await _dimentica();
    await _p.remove(_kCoda);
    progressi.applica({});
    progressi.nome = 'Ospite';
    await progressi.salva();
    return null;
  }

  Future<void> _dimentica() async {
    token = null;
    nick = codice = email = '';
    admin = false;
    _altri = {};
    ultimoSalvataggio = null;
    await _p.remove(_k);
    if (_p.containsKey('allusive-web-ripristino')) await _p.remove('allusive-web-ripristino');
  }
}

/// Un regalo arrivato dalla pagina admin.
class Regalo {
  final String id, oggetto, messaggio;
  final int monete, gettoni, scudi, punti;

  /// Monete già messe nel saldo del server: il telefono non le aggiunge una seconda volta.
  final bool accreditato;
  const Regalo(this.id, this.monete, this.oggetto, this.messaggio, {this.gettoni = 0, this.scudi = 0, this.punti = 0, this.accreditato = false});
  factory Regalo.daJson(Map<String, dynamic> j) => Regalo(
        j['id'].toString(),
        (j['monete'] as num? ?? 0).toInt(),
        (j['oggetto'] ?? '').toString(),
        (j['messaggio'] ?? '').toString(),
        gettoni: (j['gettoni'] as num? ?? 0).toInt(),
        scudi: (j['scudi'] as num? ?? 0).toInt(),
        punti: (j['punti'] as num? ?? 0).toInt(),
        accreditato: j['accreditato'] == true,
      );
}
