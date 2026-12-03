import 'dart:math' as math;
import 'partita.dart';

/// Un personaggio che commenta i tentativi.
class Personaggio {
  final String id;
  final String nome;
  final String carattere;

  /// Enigmi risolti necessari per sbloccarlo (idea 29).
  final int sblocco;

  /// Idea 28: il suo campo (in breve) e i temi delle parole che conosce meglio.
  final String campo;
  final List<String> temi;
  const Personaggio(this.id, this.nome, this.carattere, {this.sblocco = 0, this.campo = '', this.temi = const []});

  /// Surrexi è la voce principale, ma non entra tra gli specialisti automatici: il client
  /// la consulta per prima solo se il suo servizio è già disponibile.
  static const aehtra = Personaggio('aehtra', 'SURREXI', 'guida attenta, luminosa e curiosa', campo: 'connessioni tra le parole');

  static const nova = Personaggio('nova', 'NOVA', 'calda e incoraggiante', campo: 'scienza e cielo', temi: [
    'Idee della scienza e del pensiero', 'Vulcani, vette e pianeti', 'Cielo, luce e orientamento', 'Tecnologia di casa', 'Volare in alto',
  ]);
  static const atlas = Personaggio('atlas', 'ATLAS', 'analitico e preciso', campo: 'luoghi e viaggi', temi: [
    'Paesi e terre del mondo', 'Grandi città', 'Viaggi e grandi distanze', 'Mezzi di trasporto', 'Fiumi e acque', 'Montagna e neve',
  ]);
  static const loki = Personaggio('loki', 'LOKI', 'ironico, il rivale', campo: 'sport e cose di casa', temi: [
    'Sport', 'Mestieri', 'Oggetti di tutti i giorni', 'Bagno e pulizia', 'Mobili e stanze',
  ]);
  static const nyx = Personaggio('nyx', 'NYX', 'enigmatica e riflessiva', sblocco: 10, campo: 'emozioni e natura', temi: [
    'Emozioni e sentimenti', 'Libri e cultura', 'Savana e foreste', 'Piccole creature', 'Animali di casa e del bosco',
  ]);
  static const echo = Personaggio('echo', 'ECHO', 'rielabora le tue parole', sblocco: 25, campo: 'musica e cucina', temi: [
    'Musica e strumenti', 'Colazione e cose dolci', 'Verdure e cucina', "Sapori di mare e d'estate",
  ]);
  static const tutti = [nova, atlas, loki, nyx, echo];

  /// Lo specialista del tema, se è già sbloccato.
  static Personaggio? specialista(String? tema, int risolti) {
    if (tema == null) return null;
    for (final p in tutti) {
      if (p.temi.contains(tema) && risolti >= p.sblocco) return p;
    }
    return null;
  }
}

class Commento {
  final Personaggio chi;
  final String frase;
  const Commento(this.chi, this.frase);
}

/// Il regista: sceglie se, chi e cosa commentare (dietro c'è Surrexi, invisibile al giocatore).
class Regista {
  final math.Random _rnd;
  final Set<String> _usate = {};
  int _silenzio = 0;

  /// Idea 28: lo specialista della partita in corso (se la parola è del suo campo).
  Personaggio? specialista;

  Regista({math.Random? rnd}) : _rnd = rnd ?? math.Random();

  /// Da chiamare a inizio partita: se il tema è del campo di un personaggio, è lui a guidarla.
  Commento? inizia(String? tema, int risolti) {
    _silenzio = 0;
    specialista = Personaggio.specialista(tema, risolti);
    final s = specialista;
    if (s == null) return null;
    return Commento(s, _scegli([
      switch (s.id) {
        'nova' => 'Partiamo da ciò che osservi. Cosa suggerisce il primo indizio?',
        'atlas' => 'Cerchiamo un punto fermo nel primo indizio: luogo, direzione o distanza?',
        'loki' => 'Comincio dalle cose di tutti i giorni. Tu da dove parti?',
        'nyx' => 'Quale immagine ti lascia il primo indizio?',
        _ => 'Leggi il primo indizio ad alta voce. Quale parola ti viene in mente?',
      },
    ]));
  }

  List<Personaggio> disponibili(int risolti) => Personaggio.tutti.where((p) => risolti >= p.sblocco).toList();

  String _scegli(List<String> frasi) {
    final libere = frasi.where((f) => !_usate.contains(f)).toList();
    final f = (libere.isEmpty ? frasi : libere)[_rnd.nextInt((libere.isEmpty ? frasi : libere).length)];
    _usate.add(f);
    if (_usate.length > 40) _usate.remove(_usate.first);
    return f;
  }

  String _pct(double p) => p.toStringAsFixed(2).replaceAll('.', ',');

  /// Commento dopo un tentativo, o null se è meglio restare in silenzio.
  Commento? dopo(Partita p, Esito e, {int risolti = 0}) {
    final t = e.tentativo;
    if (t == null) return null;
    final ok = disponibili(risolti).map((x) => x.id).toSet();
    final w = t.parola, pct = t.percentuale, n = p.tentativi.length;
    final prec = p.classifica.where((x) => x.parola != w).map((x) => x.parola).toList();

    // Ogni battuta resta alla voce per cui è stata scritta.
    Commento c(Personaggio chi, List<String> frasi) =>
        Commento(chi, _scegli(frasi));

    if (e.tipo == TipoEsito.risolto) {
      _silenzio = 0;
      if (n <= 2) {
        return c(Personaggio.atlas, ['Al primo colpo o quasi: ragionamento pulito.', 'Traiettoria perfetta, nessuna deviazione.', n == 1 ? 'Un tentativo. Hai colto subito il legame.' : 'Due tentativi per trovare il legame.']);
      }
      if (n >= 12 && ok.contains('loki')) {
        return c(Personaggio.loki, ['Mi hai battuto sulla pazienza. Bella rimonta.', 'Lungo il giro, ma la meta è tua.', 'Me lo segno: al tentativo $n hai trovato la parola.']);
      }
      return c(Personaggio.nova, ['Eccola! L\'hai trovata.', 'Sapevo che ci saresti arrivato.', 'Che bel momento: «$w» era proprio lei.', 'Bravo, il filo era giusto.']);
    }

    _silenzio++;
    final notevole = e.salto >= 15 || e.combo >= 2 || pct >= 70 || (pct < 10 && n >= 4) || _silenzio >= 3;
    if (!notevole || _rnd.nextDouble() < .25) return null;
    _silenzio = 0;

    if (ok.contains('echo') && prec.isNotEmpty && pct >= 30 && _rnd.nextDouble() < .3) {
      final altra = prec.first;
      return c(Personaggio.echo, ['Rileggi «$w» e «$altra» insieme agli indizi: quale collegamento torna?', 'Tra «$altra» e «$w», quale si accorda meglio con gli indizi?', 'Riparti dalle tue parole: «$w» e «$altra».']);
    }
    if (ok.contains('nyx') && pct >= 40 && pct < 70 && _rnd.nextDouble() < .3) {
      return c(Personaggio.nyx, ['«$w» suggerisce un oggetto, un luogo o una sensazione?', 'Ripensa a «$w» attraverso gli indizi già aperti.', 'Ripensa a «$w»: a cosa ti fa pensare il primo indizio?']);
    }
    if (e.salto >= 15 && prec.isNotEmpty) {
      return c(Personaggio.atlas, ['Salto di ${_pct(e.salto)} punti: direzione corretta.', '${_pct(pct)}%: stai restringendo il campo.', 'Con «$w» guadagni ${_pct(e.salto)} punti di affinità.']);
    }
    if (e.combo >= 2) {
      return c(Personaggio.nova, ['${e.combo + 1} passi di fila sempre più vicini!', 'Continua così, ogni parola ti avvicina.', 'Stai seguendo una scia, non mollarla.']);
    }
    if (pct >= 85) {
      return c(Personaggio.nova, ['Scotta! Sei a un passo.', 'Ci sei quasi, la senti?', 'Bollente. Forse ti manca solo la forma giusta.']);
    }
    if (pct >= 70) {
      return c(Personaggio.atlas, ['Zona calda. Confronta «$w» con ciascun indizio.', 'Il valore è alto: verifica funzione, materiale e contesto.', '${_pct(pct)}%: sei nel quartiere giusto.']);
    }
    if (ok.contains('loki')) {
      return c(Personaggio.loki, [
        if (pct < 25) '«$w» rimane al ${_pct(pct)}%. Io cambierei pista.',
        if (prec.isNotEmpty) 'Io rimetterei «${prec.first}» accanto al primo indizio. Cosa hanno in comune?',
        'Prova a usare «$w» in una frase. Quale altra parola salta fuori?',
      ]);
    }
    return null;
  }

  /// Commento quando il giocatore chiede un indizio.
  Commento indizio(int numero) {
    final chi = specialista ?? Personaggio.atlas;
    final frasi = switch (chi.id) {
      'nova' => ['Indizio $numero aperto. Proviamo a collegarlo agli altri.', 'Una nuova traccia: quale parola ti viene in mente?'],
      'loki' => ['Indizio $numero. Ora vediamo cosa ne fai.', 'Una traccia in più: sorprendimi con la prossima parola.'],
      'nyx' => ['Indizio $numero: quale immagine aggiunge?', 'Rileggi gli indizi insieme. Cosa condividono?'],
      'echo' => ['Leggi ad alta voce il nuovo indizio: a cosa lo associ?', 'Indizio $numero. Quale delle tue parole torna alla mente?'],
      _ => ['Indizio $numero aperto. Confrontalo con le parole già provate.', 'Nuovo dato: verifica quali ipotesi sono ancora compatibili.'],
    };
    return Commento(chi, _scegli(frasi));
  }
}
