import 'dart:math' as math;
import 'dart:io';
import 'package:motore_gioco/motore_gioco.dart';
import 'package:test/test.dart';

const dati = '../../apps/gioco/assets/dati';

void main() {
  late Sasd sasd;
  late Catalogo cat;

  setUpAll(() {
    sasd = Sasd.daDati(
      vocabolario: File('$dati/vocabolario.txt').readAsStringSync(),
      vettori: File('$dati/vettori.bin').readAsBytesSync(),
      archivioPercentuali: File('$dati/affinita.bin').readAsBytesSync(),
      motiviAffinita: File('$dati/motivi_affinita.gz').readAsBytesSync(),
      plurali: File('$dati/plurali.json').readAsStringSync(),
      sinonimi: File('$dati/sinonimi.json').readAsStringSync(),
    );
    cat = Catalogo.daJson(File('$dati/enigmi.json').readAsStringSync());
  });

  Enigma per(String parola) => cat.base.firstWhere((e) => e.parola == parola);
  test('un tentativo in più non aumenta il premio a parità di indizi', () {
    final p = Partita(per('candela'), sasd);
    final senzaTentativi = p.anteprimaPremio();
    for (var n = 0; n < 25; n++) {
      final prima = p.anteprimaPremio();
      p.tentativi.add(Tentativo('parola$n', 60 + n.toDouble(), n + 1));
      final dopo = p.anteprimaPremio();
      expect(dopo.punti, lessThanOrEqualTo(prima.punti));
      expect(dopo.monete, lessThanOrEqualTo(prima.monete));
    }
    expect(p.anteprimaPremio(indiziInPiu: 1).punti, lessThan(senzaTentativi.punti));
    expect(p.anteprimaPremio(extraInPiu: 1).monete, lessThan(p.anteprimaPremio().monete));
  });

  double pct(String parola, String t) => sasd.valuta(per(parola), t).percentuale!;

  test('I legami mostrati sono editoriali e specifici per il significato', () {
    final candela = per('candela');
    expect(sasd.valuta(candela, 'stoppino').legame, 'Hai trovato una sua parte');
    expect(sasd.valuta(candela, 'cera').legame, contains('materiale'));
    expect(sasd.valuta(per('bicchiere'), 'calice').legame, contains('tipo più specifico'));
    expect(sasd.valuta(candela, 'oceano').legame, isNull);
    expect(sasd.valuta(candela, 'candela').legame, isNull);
    const altro = Enigma(id: 'altro-significato', parola: 'candela', indizi: []);
    expect(sasd.valuta(altro, 'stoppino').legame, isNull);
  });

  test('catalogo completo', () {
    expect(cat.base.length, 390);
    expect(sasd.parole, greaterThan(70000));
  });

  test('100% per parola, plurale e maiuscole. Un refuso non risolve', () {
    expect(pct('candela', 'candela'), 100);
    expect(pct('candela', 'Candele '), 100);
    expect(sasd.valuta(per('candela'), 'candla').percentuale, isNull);
    expect(sasd.valuta(per('candela'), 'candla').parola, 'candla');
  });

  test('Le equivalenze seguono il significato degli indizi', () {
    expect(pct('automobile', 'auto'), 100);
    expect(pct('sedia', 'seggiola'), 100);
    expect(pct('mosca', 'mosche'), lessThan(5));
    expect(sasd.valuta(per('candela'), 'can1dela').esatta, isFalse);
    expect(pct('calcio', 'pallone'), greaterThan(pct('calcio', 'metallo')));
  });

  test('sinonimi rigorosi valgono, i quasi-sinonimi no', () {
    const auto = Enigma(id: 'x', parola: 'automobile', indizi: ['a', 'b', 'c'], forme: ['automobile', 'automobili']);
    expect(sasd.valuta(auto, 'auto').percentuale, 100);
    const gatto = Enigma(id: 'y', parola: 'gatto', indizi: ['a', 'b', 'c'], forme: ['gatto', 'gatti']);
    expect(sasd.valuta(gatto, 'micio').percentuale, lessThan(100));
  });

  test('«case» non è il plurale di «caso»', () {
    const caso = Enigma(id: 'z', parola: 'caso', indizi: ['a', 'b', 'c'], forme: ['caso', 'casi']);
    expect(sasd.valuta(caso, 'casi').percentuale, 100);
    expect(sasd.valuta(caso, 'case').esatta, isFalse);
    expect(sasd.formeEsatte(caso), isNot(contains('case')));
  });

  test('le percentuali seguono il significato, come nel gioco web', () {
    final lampada = pct('candela', 'lampada'), auto = pct('candela', 'automobile');
    print('candela→lampada $lampada · candela→automobile $auto · bicchiere→bottiglia ${pct('bicchiere', 'bottiglia')} · '
        'bicchiere→montagna ${pct('bicchiere', 'montagna')}');
    expect(lampada, inInclusiveRange(50, 80));
    expect(auto, lessThan(20));
    expect(pct('bicchiere', 'bottiglia'), greaterThan(pct('bicchiere', 'montagna') + 30));
    expect(pct('bicchiere', 'tazza'), greaterThan(40));
  });

  test('parole sconosciute', () {
    expect(sasd.valuta(per('candela'), 'qzxwt').percentuale, isNull);
  });

  test('partita: tentativi, ripetuti, punteggio e stelle', () {
    final p = Partita(per('candela'), sasd);
    expect(p.prova('automobile').tipo, TipoEsito.valido);
    expect(p.prova('automobile').tipo, TipoEsito.ripetuto);
    expect(p.prova('qzxwt').tipo, TipoEsito.sconosciuta);
    final e = p.prova('lampada');
    expect(e.salto, greaterThan(20));
    expect(e.combo, 1);
    p.mostraIndizio();
    expect(p.indiziVisibili, 2);
    final r = p.prova('candele');
    expect(r.tipo, TipoEsito.risolto);
    expect(p.finita, isTrue);
    expect(p.indiziUsati, 2);
    expect(p.indiziVisibili, 5);
    expect(p.punti, greaterThan(50));
    expect(p.stelle, 3);
    expect(p.classifica.first.percentuale, 100);
  });

  test('daily uguale per tutti nello stesso giorno', () {
    expect(cat.daily(DateTime(2026, 12, 1, 8)).id, cat.daily(DateTime(2026, 12, 1, 23)).id);
    expect(cat.daily(DateTime(2026, 12, 1)).id, isNot(cat.daily(DateTime(2026, 12, 2)).id));
  });

  test('enigmi di Surrexi: doppioni scartati', () {
    final n = cat.aggiungiAehtra([
      Enigma.daJson({'id': 'aehtra-1', 'parola': 'astronave', 'indizi': ['a', 'b', 'c', 'd', 'e'], 'autore': 'aehtra'}),
      Enigma.daJson({'id': 'aehtra-2', 'parola': 'candela', 'indizi': ['a', 'b', 'c', 'd', 'e']}),
    ]);
    expect(n, 1);
    expect(cat.nuovoAehtra({})!.parola, 'astronave');
  });

  test('il regista commenta la soluzione', () {
    final p = Partita(per('candela'), sasd);
    final c = Regista().dopo(p, p.prova('candela'));
    expect(c, isNotNull);
    expect(c!.frase, isNotEmpty);
  });

  test('indizi extra e monete', () {
    final p = Partita(per('candela'), sasd);
    expect(p.altriExtra, isFalse);
    for (var i = 0; i < 4; i++) {
      p.mostraIndizio();
    }
    expect(p.altriExtra, isTrue);
    p.mostraExtra();
    expect(p.indiziExtra.first, 'La parola ha 7 lettere.');
    expect(p.indiziExtra[1], 'Inizia con «C».');
    p.prova('candela');
    expect(p.monete, 10); // 1 tentativo, 5 indizi = 20 monete, dimezzate per l'extra
    expect(p.stelle, 1);
  });

  test('filo tematico', () {
    final temi = ['mare', 'casa', 'sport', 'cibo'];
    final cat = [
      for (final t in temi)
        for (var i = 0; i < 6; i++) Enigma(id: '$t$i', parola: '$t$i', indizi: const ['a', 'b', 'c'], tema: t),
    ];
    final f = Filo.crea(cat, (e) => e.tema, {}, rnd: math.Random(3))!;
    expect(f.enigmi.length, 5);
    expect(f.enigmi.every((e) => e.tema == f.tema), isTrue);
    expect(f.scelte.length, 4);
    expect(f.scelte.contains(f.tema), isTrue);
    expect(f.puoIndovinare, isFalse);
    f.registra(true);
    f.registra(true);
    expect(f.puoIndovinare, isTrue);
    expect(f.indovina(f.tema), isTrue);
    expect(f.puoIndovinare, isFalse);
    for (var i = 0; i < 3; i++) {
      f.registra(true);
    }
    expect(f.finito, isTrue);
    expect(f.bonus, Filo.bonusIpotesi[2]! + Filo.bonusCompleto);
  });

  test('il commento mantiene la personalità del personaggio anche con uno specialista', () {
    final regista = Regista(rnd: math.Random(4));
    regista.inizia('Sport', 0);
    final partita = Partita(per('candela'), sasd);
    final commento = regista.dopo(partita, partita.prova('candela'));
    expect(commento?.chi.id, 'atlas');
  });

  test('specialità dei personaggi', () {
    expect(Personaggio.specialista('Grandi città', 0)?.id, 'atlas');
    expect(Personaggio.specialista('Musica e strumenti', 3), isNull); // ECHO non ancora sbloccato
    expect(Personaggio.specialista('Musica e strumenti', 30)?.id, 'echo');
    final r = Regista();
    expect(r.inizia('Sport', 0)?.chi.id, 'loki');
    expect(r.indizio(2).chi.id, 'loki');
    expect(r.inizia(null, 0), isNull);
    expect(r.indizio(2).chi.id, 'atlas');
  });

  test('refusi: distanza pesata sugli errori della tastiera', () {
    expect(distanzaTastiera('pizaz', 'pizza'), .5); // lettere invertite
    expect(distanzaTastiera('pallla', 'palla'), .5); // doppia di troppo
    expect(distanzaTastiera('farfala', 'farfalla'), .5); // doppia mancante
    expect(distanzaTastiera('telefomo', 'telefono'), .5); // tasto vicino (m-n)
    expect(distanzaTastiera('telefaso', 'telefono'), 2); // due lettere qualsiasi
    expect(tastiVicini('q', 'w'), isTrue);
    expect(tastiVicini('q', 'p'), isFalse);
  });

  test('refusi: correzione automatica solo se sicura', () {
    expect(sasd.correzioneSicura('bicchere'), 'bicchiere');
    expect(sasd.correzioneSicura('telefomo'), 'telefono');
    expect(sasd.correzioneSicura('elefnate'), 'elefante');
    expect(sasd.correzioneSicura('piza'), isNull); // pisa, pizza, pila: non si indovina
    expect(sasd.correzioneSicura('ciao'), isNull); // già una parola vera
    expect(sasd.correzioneSicura('xqzw'), isNull);
  });

  test('refusi: la partita mostra la correzione e non la applica a parole vere', () {
    final e = cat.base.firstWhere((x) => x.parola != 'bicchiere' && x.parola != 'telefono');
    final p = Partita(e, sasd);
    final a = p.prova('telefomo');
    expect(a.tipo, TipoEsito.valido);
    expect(a.tentativo!.parola, 'telefono');
    expect(a.correttaDa, 'telefomo');
    final b = p.prova('ciao');
    expect(b.correttaDa, isNull);
    final c = p.prova('xqzwk');
    expect(c.tipo, TipoEsito.sconosciuta);
  });

  test('parole approvate dall\'admin valgono come quelle conosciute', () {
    final e = cat.base.first;
    expect(sasd.valuta(e, 'zzqanguria').percentuale, isNull);
    sasd.impostaEquivalenze({'zzqanguria': 'telefono', 'ciao': 'telefono', 'zzqx': 'parolainesistentezz'});
    final a = sasd.valuta(e, 'zzqanguria');
    expect(a.percentuale, sasd.valuta(e, 'telefono').percentuale);
    expect(a.parola, 'zzqanguria');
    expect(sasd.valuta(e, 'ciao').parola, 'ciao'); // una parola vera non si sostituisce
    expect(sasd.conosce('zzqx'), isFalse); // destinazione sconosciuta: ignorata
    sasd.impostaEquivalenze({});
  });

  test('i punti seguono la difficoltà vera quando c\'è', () {
    final e = cat.base.firstWhere((x) => x.difficolta == 'normal');
    final a = Partita(e, sasd), b = Partita(e, sasd, difficolta: 'hard');
    expect(a.difficoltaPunti, 'normal');
    expect(b.difficoltaPunti, 'hard');
    expect(b.fattoriPunti.base, 2 * a.fattoriPunti.base);
  });
}
