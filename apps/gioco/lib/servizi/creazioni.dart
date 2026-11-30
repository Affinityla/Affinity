import 'dart:convert';
import 'package:motore_gioco/motore_gioco.dart';
import 'aehtra_gioco.dart';
import 'dati.dart';

/// Un capitolo del Detective: un testo con una parola nascosta (___) e un indizio.
class CapitoloCaso {
  final String testo, parola, indizio;
  const CapitoloCaso(this.testo, this.parola, this.indizio);
  Map<String, dynamic> toJson() => {'testo': testo, 'parola': parola, 'indizio': indizio};
}

class Caso {
  final String titolo, intro;
  final List<CapitoloCaso> capitoli;
  const Caso(this.titolo, this.intro, this.capitoli);
}

/// Contenuti creati dal vivo da Aethra (idea 14 Enigma infinito, idea 13 Detective).
/// Tutto viene controllato prima di arrivare al giocatore: parola conosciuta dal gioco,
/// indizi che non la svelano, niente parole inadatte. Se Aethra è spenta restituisce null.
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
        'Sei Aethra, l\'autrice degli enigmi di AFFINITY. Crea UN enigma in italiano sul tema «$tema». '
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

  /// Idea 13: un caso del Detective con 5 parole-chiave; ognuna sblocca il pezzo dopo.
  static Future<Caso?> caso(Gioco g, String tema) async {
    for (var prova = 0; prova < 2; prova++) {
      final t = await g.aehtra.chiedi(
        'Sei Aethra e scrivi un breve caso giallo per il gioco AFFINITY, adatto a tutti, ambientato nel tema «$tema». '
        'Scrivi SOLO in italiano semplice: niente parole inglesi, niente caratteri cinesi o di altre lingue, niente corsivi o simboli. '
        'Dai un titolo, un\'introduzione di due frasi e 5 capitoli in ordine, che raccontano una storia sola con un colpevole alla fine. '
        'Ogni capitolo ha 2 o 3 frasi in cui UNA parola chiave (un sostantivo comune, diverso negli altri capitoli) è sostituita '
        'da tre trattini bassi ___ , una volta sola; poi la parola chiave e un indizio breve su quella parola che non la contiene. '
        'Rispondi SOLO con JSON {"titolo": "...", "intro": "...", "capitoli": [{"testo": "...", "parola": "...", "indizio": "..."}]}.',
        massimo: 1100,
        attesa: const Duration(seconds: 60),
        temperatura: .7,
        forza: true,
      );
      final j = _json(t);
      if (j == null) {
        if (g.aehtra.ultimoStato != 200) return null;
        continue;
      }
      final titolo = (j['titolo'] ?? '').toString().trim(), intro = (j['intro'] ?? '').toString().trim();
      final capitoli = <CapitoloCaso>[];
      final viste = <String>{};
      for (final c in j['capitoli'] as List? ?? const []) {
        if (c is! Map) continue;
        final testo = _pulisciCapitolo((c['testo'] ?? '').toString()), parola = (c['parola'] ?? '').toString().trim().toLowerCase();
        final indizio = (c['indizio'] ?? '').toString().trim();
        if ('___'.allMatches(testo).length != 1 || !_parola.hasMatch(parola) || viste.contains(parola) || !g.sasd.conosce(parola)) continue;
        if (!_ok(testo) || !_ok(indizio) || !AehtraGioco.nonSvela(testo.replaceAll('___', ''), parola, [parola])) continue;
        if (!AehtraGioco.nonSvela(indizio, parola, [parola])) continue;
        viste.add(parola);
        capitoli.add(CapitoloCaso(testo, parola, indizio));
      }
      if (capitoli.length >= 4 && _ok(titolo) && _ok(intro)) return Caso(titolo.isEmpty ? 'Il caso di $tema' : titolo, intro, capitoli.take(5).toList());
    }
    return null;
  }
}
