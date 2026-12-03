import 'dart:convert';
import 'package:motore_gioco/motore_gioco.dart';
import 'aehtra_gioco.dart';
import 'dati.dart';

/// Un indizio del giallo: vero se porta davvero al colpevole, falso se è una pista sbagliata.
class IndizioGiallo {
  final String testo;
  final bool vero;
  const IndizioGiallo(this.testo, this.vero);
}

/// Un capitolo del Detective: il racconto con una parola nascosta (___) da trovare
/// per sbloccare gli indizi del capitolo. Se [parola] è null il capitolo si legge subito.
class CapitoloCaso {
  final String testo;
  final String? parola;
  final String aiuto;
  final List<IndizioGiallo> indizi;
  const CapitoloCaso(this.testo, this.parola, this.aiuto, [this.indizi = const []]);
  String get svelato => parola == null ? testo : testo.replaceAll('___', parola!.toUpperCase());
}

class Sospettato {
  final String nome, ruolo;
  const Sospettato(this.nome, this.ruolo);
}

/// Il giallo intero (2/12/2026): sospettati, colpevole, movente e capitoli con indizi veri e falsi.
/// Gli indizi veri, tenuti tutti e senza piste false, formano [indizioFinale].
class Caso {
  /// Vuoto per i casi scritti al momento; «caso-N» per quelli preparati e approvati.
  final String id;
  final String titolo, intro, colpevole, movente, indizioFinale;
  final List<Sospettato> sospettati;
  final List<String> moventiFalsi;
  final List<CapitoloCaso> capitoli;
  const Caso(this.titolo, this.intro, this.capitoli,
      {this.id = '', this.sospettati = const [], this.colpevole = '', this.movente = '', this.moventiFalsi = const [], this.indizioFinale = ''});
  /// Un caso preparato da Surrexi e approvato dall'admin (da /api/casi). Le parole nascoste
  /// che il gioco non conosce non si possono valutare: quel capitolo si legge subito.
  static Caso? daJson(Map j, bool Function(String) conosce) {
    try {
      String s(Object? x) => (x ?? '').toString().trim();
      final capitoli = <CapitoloCaso>[];
      for (final c in j['capitoli'] as List? ?? const []) {
        var testo = s(c['testo']);
        String? parola = c['parola'] == null ? null : s(c['parola']).toLowerCase();
        if (parola != null && (!conosce(parola) || '___'.allMatches(testo).length != 1)) {
          testo = testo.replaceAll('___', parola);
          parola = null;
        }
        if (parola == null && testo.contains('___')) continue;
        capitoli.add(CapitoloCaso(testo, parola, parola == null ? '' : s(c['aiuto']), [
          for (final i in c['indizi'] as List? ?? const []) IndizioGiallo(s(i['testo']), i['vero'] == true),
        ]));
      }
      final sospettati = [for (final x in j['sospettati'] as List? ?? const []) Sospettato(s(x['nome']), s(x['ruolo']))];
      if (capitoli.length < 3 || sospettati.length < 3 || s(j['colpevole']).isEmpty) return null;
      return Caso(s(j['titolo']), s(j['intro']), capitoli,
          id: s(j['id']),
          sospettati: sospettati,
          colpevole: s(j['colpevole']),
          movente: s(j['movente']),
          moventiFalsi: [for (final m in j['moventiFalsi'] as List? ?? const []) s(m)],
          indizioFinale: s(j['finale']));
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id, 'titolo': titolo, 'intro': intro, 'colpevole': colpevole, 'movente': movente,
    'moventiFalsi': moventiFalsi, 'finale': indizioFinale,
    'sospettati': [for (final s in sospettati) {'nome': s.nome, 'ruolo': s.ruolo}],
    'capitoli': [for (final c in capitoli) {'testo': c.testo, 'parola': c.parola, 'aiuto': c.aiuto,
      'indizi': [for (final i in c.indizi) {'testo': i.testo, 'vero': i.vero}]}],
  };
  int get indiziVeri => capitoli.fold(0, (n, c) => n + c.indizi.where((i) => i.vero).length);
}

/// Contenuti creati dal vivo da Surrexi (idea 14 Enigma infinito, idea 13 Detective).
/// Tutto viene controllato prima di arrivare al giocatore: parola conosciuta dal gioco,
/// indizi che non la svelano, niente parole inadatte. Se Surrexi è spenta restituisce null.
class Creazioni {
  static final _parola = RegExp(r"^[a-zà-ÿ']{2,30}$");

  static Map<String, dynamic>? _json(String? t) {
    if (t == null) return null;
    final i = t.indexOf('{'), k = t.lastIndexOf('}');
    if (i < 0 || k <= i) return null;
    try {
      return jsonDecode(t.substring(i, k + 1)) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// Caratteri di altre scritture (cinese, giapponese, coreano, cirillico, arabo…): il modello a volte
  /// ne infila qualcuno in mezzo all'italiano (es. «oggetto首选»).
  static final _altreScritture = RegExp(r'[\u0400-\u04FF\u0590-\u06FF\u3040-\u30FF\u3400-\u9FFF\uAC00-\uD7AF\uFF00-\uFFEF]');

  static bool _ok(String testo) => testo.trim().isNotEmpty && AehtraGioco.pulito(testo) && !_altreScritture.hasMatch(testo);

  /// Toglie i trattini bassi messi come corsivo (_parola_) lasciando solo lo spazio vuoto ___ del caso.
  static String _pulisciCapitolo(String t) {
    t = t.replaceAll(RegExp(r'_{3,}'), '\u0000');
    t = t.replaceAllMapped(RegExp(r'_+([^_\s][^_]*?)_+'), (m) => ' ${m[1]} ').replaceAll('_', ' ');
    return t.replaceAll('\u0000', '___').replaceAll(RegExp(r' {2,}'), ' ').trim();
  }

  /// Idea 14: un enigma nuovo sul tema scelto dal giocatore.
  static Future<Enigma?> enigmaSu(Gioco g, String tema, Set<String> evita) async {
    for (var prova = 0; prova < 2; prova++) {
      final t = await g.aehtra.chiedi(
        'Sei Surrexi, l\'autrice degli enigmi di Allusive. Crea UN enigma in italiano sul tema «$tema». '
        'Scegli una parola sola, senza articolo (anche un nome di luogo o di persona)${evita.isEmpty ? '' : ' diversa da: ${evita.take(30).join(', ')}'}. '
        'Scrivi 5 indizi, dal più vago al più preciso: frasi eleganti da enigma, mai etichette, e nessun indizio contiene la parola o una sua parte. '
        'Rispondi SOLO con JSON {"parola": "...", "indizi": ["...", "...", "...", "...", "..."], "forme": ["singolare", "plurale"]}.',
        massimo: 600,
        attesa: const Duration(seconds: 45),
        temperatura: .9,
        forza: true,
      );
      final j = _json(t);
      if (j == null) {
        if (g.aehtra.ultimoStato != 200) return null;
        continue;
      }
      final parola = (j['parola'] ?? '').toString().trim().toLowerCase();
      final indizi = [for (final x in j['indizi'] as List? ?? const []) x.toString().trim()];
      final forme = {parola, for (final x in j['forme'] as List? ?? const []) x.toString().trim().toLowerCase()};
      if (!_parola.hasMatch(parola) || evita.contains(parola) || !g.sasd.conosce(parola) || indizi.length != 5) continue;
      // Andrei 30/11: niente limiti di lunghezza; restano indizio non vuoto, niente parole inadatte e parola non svelata
      if (indizi.any((i) => !_ok(i) || !AehtraGioco.nonSvela(i, parola, forme))) continue;
      if (!_ok(parola)) continue;
      return Enigma(
        id: 'inf-${DateTime.now().millisecondsSinceEpoch}',
        parola: parola,
        indizi: indizi,
        forme: forme.toList(),
        autore: 'aehtra',
        tema: tema,
      );
    }
    return null;
  }

  static const _kGiocati = 'detective_casi_giocati';

  /// Un caso preparato da Surrexi, approvato dall'admin e non ancora giocato su questo telefono.
  /// null se non ce ne sono (o il server non risponde): allora resta il caso scritto al momento.
  static Future<Caso?> casoPronto(Gioco g) async {
    try {
      final r = await g.server.get('/api/casi');
      if (r.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final giocati = (g.prefs.getStringList(_kGiocati) ?? const []).toSet();
      for (final x in j['casi'] as List? ?? const []) {
        if (x is! Map || giocati.contains(x['id'])) continue;
        final c = Caso.daJson(x, g.sasd.conosce);
        if (c != null) return c;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> segnaGiocato(Gioco g, String id) async {
    if (id.isEmpty) return;
    final l = g.prefs.getStringList(_kGiocati) ?? <String>[];
    if (!l.contains(id)) await g.prefs.setStringList(_kGiocati, [...l, id]);
  }

  static bool _nomina(String testo, String nome) {
    final n = nome.trim().split(RegExp(r'\s+')).first.toLowerCase();
    if (n.length < 2) return false;
    return RegExp("(?<![a-zà-ÿ])${RegExp.escape(n)}(?![a-zà-ÿ])").hasMatch(testo.toLowerCase());
  }

  /// Idea 13, versione giallo (2/12/2026): Surrexi decide prima colpevole, movente e indizi,
  /// poi scrive 4 capitoli. Ogni capitolo nasconde una parola (che sblocca gli indizi) e
  /// porta 2-3 indizi, veri o falsi: il giocatore tiene quelli giusti e accusa il colpevole.
  static Future<Caso?> caso(Gioco g, String tema) async {
    for (var prova = 0; prova < 2; prova++) {
      final t = await g.aehtra.chiedi(
        'Sei Surrexi e scrivi un giallo per il gioco Allusive, adatto a tutti, ambientato in «$tema». '
        'Scrivi SOLO in italiano semplice: niente parole inglesi, niente caratteri di altre lingue, niente corsivi o simboli. '
        'Prima decidi chi è il colpevole, perché l\'ha fatto e quali indizi lo tradiscono; poi scrivi la storia. '
        'Dai: un titolo; un\'introduzione di due frasi sul mistero; 4 sospettati con nome italiano diverso e un ruolo breve; '
        'il nome del colpevole (uno dei 4); il movente vero in una frase; 2 moventi falsi ma credibili. '
        'Poi 4 capitoli in ordine. Ogni capitolo ha 3 frasi di racconto in cui UNA parola chiave (un sostantivo comune, diversa negli altri capitoli) '
        'è sostituita da tre trattini bassi ___ una volta sola, la parola chiave, un aiuto breve su quella parola che non la contiene, '
        'e 2 o 3 indizi: brevi osservazioni del detective, ognuna con "vero": true se porta davvero al colpevole, false se è una pista falsa che fa sospettare un altro. '
        'In tutto almeno 4 indizi veri e 3 falsi. Nessun indizio vero contiene il nome del colpevole: solo insieme permettono di capire chi è. '
        'Infine "finale": una o due frasi che uniscono gli indizi veri e indicano il colpevole senza nominarlo. '
        'Rispondi SOLO con JSON {"titolo": "...", "intro": "...", "sospettati": [{"nome": "...", "ruolo": "..."}], "colpevole": "...", '
        '"movente": "...", "moventi_falsi": ["...", "..."], "capitoli": [{"testo": "...", "parola": "...", "aiuto": "...", '
        '"indizi": [{"testo": "...", "vero": true}]}], "finale": "..."}.',
        massimo: 2300,
        attesa: const Duration(seconds: 170),
        temperatura: .7,
        forza: true,
      );
      final j = _json(t);
      if (j == null) {
        if (g.aehtra.ultimoStato != 200) return null;
        continue;
      }
      String s(Object? x) => (x ?? '').toString().trim();
      final titolo = s(j['titolo']), intro = s(j['intro']);
      final sospettati = <Sospettato>[];
      for (final x in j['sospettati'] as List? ?? const []) {
        if (x is! Map) continue;
        final nome = s(x['nome']), ruolo = s(x['ruolo']);
        if (nome.isEmpty || nome.length > 30 || !_ok(nome) || sospettati.any((y) => y.nome.toLowerCase() == nome.toLowerCase())) continue;
        sospettati.add(Sospettato(nome, _ok(ruolo) ? ruolo : ''));
      }
      final colpevoleScritto = s(j['colpevole']).toLowerCase();
      final colpevole = sospettati.where((x) => x.nome.toLowerCase() == colpevoleScritto || _nomina(colpevoleScritto, x.nome)).firstOrNull;
      if (sospettati.length < 3 || colpevole == null) continue;
      final movente = s(j['movente']);
      final moventiFalsi = [for (final x in j['moventi_falsi'] as List? ?? const []) if (_ok(s(x)) && s(x) != movente) s(x)];
      final capitoli = <CapitoloCaso>[];
      final viste = <String>{};
      for (final c in j['capitoli'] as List? ?? const []) {
        if (c is! Map) continue;
        var testo = _pulisciCapitolo(s(c['testo']));
        String? parola = s(c['parola']).toLowerCase();
        final aiuto = s(c['aiuto']);
        if (!_ok(testo)) continue;
        // La parola nascosta è un di più: se non torna, il capitolo si legge senza.
        final parolaOk = '___'.allMatches(testo).length == 1 && _parola.hasMatch(parola) && !viste.contains(parola) &&
            g.sasd.conosce(parola) && _ok(aiuto) && AehtraGioco.nonSvela(testo.replaceAll('___', ''), parola, [parola]) &&
            AehtraGioco.nonSvela(aiuto, parola, [parola]);
        if (parolaOk) {
          viste.add(parola);
        } else {
          if (testo.contains('___')) {
            if (!_parola.hasMatch(parola)) continue;
            testo = testo.replaceAll('___', parola);
          }
          parola = null;
        }
        final indizi = <IndizioGiallo>[];
        for (final x in c['indizi'] as List? ?? const []) {
          if (x is! Map) continue;
          final it = s(x['testo']);
          final vero = x['vero'] == true || s(x['vero']).toLowerCase() == 'true';
          if (!_ok(it) || (vero && _nomina(it, colpevole.nome))) continue;
          indizi.add(IndizioGiallo(it, vero));
        }
        capitoli.add(CapitoloCaso(testo, parola, parolaOk ? aiuto : '', indizi.take(3).toList()));
      }
      final tutti = [for (final c in capitoli) ...c.indizi];
      if (capitoli.length < 3 || tutti.where((i) => i.vero).length < 3 || tutti.where((i) => !i.vero).length < 2) continue;
      if (!_ok(titolo) || !_ok(intro)) continue;
      var finale = s(j['finale']);
      if (!_ok(finale) || _nomina(finale, colpevole.nome)) {
        finale = 'Messi insieme: ${[for (final i in tutti.where((i) => i.vero)) i.testo.replaceAll(RegExp(r'[.!]+$'), '')].join('; ')}.';
      }
      return Caso(titolo, intro, capitoli.take(5).toList(),
          sospettati: sospettati.take(5).toList(),
          colpevole: colpevole.nome,
          movente: _ok(movente) ? movente : '',
          moventiFalsi: moventiFalsi.take(2).toList(),
          indizioFinale: finale);
    }
    return null;
  }
}
