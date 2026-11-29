import 'dart:math' as math;
import 'partita.dart';

/// Un personaggio che commenta i tentativi.
class Personaggio {
  final String id;
  final String nome;
  final String carattere;

  /// Enigmi risolti necessari per sbloccarlo (idea 29).
  final int sblocco;
  const Personaggio(this.id, this.nome, this.carattere, {this.sblocco = 0});

  static const nova = Personaggio('nova', 'NOVA', 'calda e incoraggiante');
  static const atlas = Personaggio('atlas', 'ATLAS', 'analitico e preciso');
  static const loki = Personaggio('loki', 'LOKI', 'ironico, il rivale');
  static const nyx = Personaggio('nyx', 'NYX', 'enigmatica e riflessiva', sblocco: 10);
  static const echo = Personaggio('echo', 'ECHO', 'rielabora le tue parole', sblocco: 25);
  static const tutti = [nova, atlas, loki, nyx, echo];
}

class Commento {
  final Personaggio chi;
  final String frase;
  const Commento(this.chi, this.frase);
}

/// Il regista: sceglie se, chi e cosa commentare (dietro c'è Aehtra, invisibile al giocatore).
class Regista {
  final math.Random _rnd;
  final Set<String> _usate = {};
  int _silenzio = 0;

  Regista({math.Random? rnd}) : _rnd = rnd ?? math.Random();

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

    Commento c(Personaggio chi, List<String> frasi) => Commento(chi, _scegli(frasi));

    if (e.tipo == TipoEsito.risolto) {
      _silenzio = 0;
      if (n <= 2) {
        return c(Personaggio.atlas, ['Al primo colpo o quasi: ragionamento pulito.', 'Traiettoria perfetta, nessuna deviazione.', 'Due mosse. Difficile fare meglio.']);
      }
      if (n >= 12 && ok.contains('loki')) {
        return c(Personaggio.loki, ['Ce l\'hai fatta. Finalmente, direi.', 'Lungo il giro, ma la meta è tua.', 'Pensavo di vederti arrendere. Mi sbagliavo.']);
      }
      return c(Personaggio.nova, ['Eccola! L\'hai trovata.', 'Sapevo che ci saresti arrivato.', 'Che bel momento: «$w» era proprio lei.', 'Bravo, il filo era giusto.']);
    }

    _silenzio++;
    final notevole = e.salto >= 15 || e.combo >= 2 || pct >= 70 || (pct < 10 && n >= 4) || _silenzio >= 3;
    if (!notevole || _rnd.nextDouble() < .25) return null;
    _silenzio = 0;

    if (ok.contains('echo') && prec.isNotEmpty && pct >= 30 && _rnd.nextDouble() < .3) {
      final altra = prec.first;
      return c(Personaggio.echo, ['«$w»… risuona accanto a «$altra».', 'Sento l\'eco di «$altra» dentro «$w».', '«$w», «$altra»: le tue parole si stanno parlando.']);
    }
    if (ok.contains('nyx') && pct >= 40 && pct < 70 && _rnd.nextDouble() < .3) {
      return c(Personaggio.nyx, ['Non guardare la parola, guarda la sua ombra.', 'Ci sei vicino, ma da un\'altra porta.', 'Quello che cerchi ha un nome più semplice di quanto pensi.']);
    }
    if (e.salto >= 15 && prec.isNotEmpty) {
      return c(Personaggio.atlas, ['Salto di ${_pct(e.salto)} punti: direzione corretta.', '${_pct(pct)}%: stai restringendo il campo.', 'Questa mossa vale più delle precedenti messe insieme.']);
    }
    if (e.combo >= 2) {
      return c(Personaggio.nova, ['${e.combo + 1} passi di fila sempre più vicini!', 'Continua così, ogni parola ti avvicina.', 'Stai seguendo una scia, non mollarla.']);
    }
    if (pct >= 85) {
      return c(Personaggio.nova, ['Scotta! Sei a un passo.', 'Ci sei quasi, la senti?', 'Bollente. Forse ti manca solo la forma giusta.']);
    }
    if (pct >= 70) {
      return c(Personaggio.atlas, ['Zona calda. Cerca un sinonimo più preciso.', 'Il concetto è quello, manca la parola esatta.', '${_pct(pct)}%: sei nel quartiere giusto.']);
    }
    if (ok.contains('loki')) {
      return c(Personaggio.loki, ['«$w»? Coraggioso. Sbagliato, ma coraggioso.', 'Fredda come l\'inverno. Riprova.', 'Interessante strada. Peccato porti altrove.', 'Forse un altro indizio non ti farebbe male.']);
    }
    return null;
  }

  /// Commento quando il giocatore chiede un indizio.
  Commento indizio(int numero) => Commento(
      Personaggio.atlas, _scegli(['Indizio $numero: leggilo due volte.', 'Nuovo dato in arrivo. Aggiorna l\'ipotesi.', 'Più indizi, meno punti: usali con giudizio.']));
}
