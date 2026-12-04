import 'package:flutter/foundation.dart' show kIsWeb;
import '../servizi/disponibilita_aethra.dart';
import 'package:flutter/material.dart';
import '../servizi/effetti.dart';
import '../servizi/acquisti.dart';
import '../servizi/dati.dart';
import '../servizi/premi.dart';
import '../tema.dart';
import '../widget/vfx_cosmici.dart' show ApparizioneCosmica;
import '../widget/collezione.dart';
import '../widget/avatar.dart';
import '../widget/orbi.dart';
import '../widget/tastiera.dart';
import 'espansioni.dart';

/// Il negozio: monete gratis, offerta del giorno, aiuti (gettoni e scudi), pacchetti di monete,
/// cornici con rarità, ritratti, titoli e Allusive Plus.
class SchermataNegozio extends StatefulWidget {
  final Gioco gioco;
  const SchermataNegozio({super.key, required this.gioco});
  @override
  State<SchermataNegozio> createState() => _SchermataNegozioState();
}

class _SchermataNegozioState extends State<SchermataNegozio> {
  static const premioVideo = 25;
  bool _occupato = false;
  @override
  void initState() {
    super.initState();
    g.acquistiPlus.carica();
  }

  Gioco get g => widget.gioco;
  Progressi get pr => g.progressi;

  void _avviso(String t) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t), backgroundColor: const Color(0xFF241C3A), behavior: SnackBarBehavior.floating));

  Future<void> _video() async {
    if (_occupato || pr.videoRimasti == 0) return;
    setState(() => _occupato = true);
    final ok = await g.guardaVideoPremio();
    if (ok) {
      await pr.contaVideo();
      await pr.aggiungiMonete(premioVideo, 'video');
      Effetti.vibra(2);
    Effetti.suono('moneta');
      _avviso('+$premioVideo monete!');
    } else {
      _avviso('Nessun video disponibile in questo momento, riprova tra poco.');
    }
    if (mounted) setState(() => _occupato = false);
  }

  Future<void> _compra(Pacchetto p) async {
    if (_occupato) return;
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBordoOro)),
        title: Text('${p.totale} monete', style: serif(22)),
        content: Text(
          g.acquisti.modalitaProva
              ? 'Modalità prova: ricevi le monete senza nessun pagamento. Il prezzo vero (${p.prezzo}) si attiverà con l\'uscita sull\'App Store.'
              : 'Confermi l\'acquisto a ${p.prezzo}?',
          style: const TextStyle(color: kSmorto),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
          SizedBox(width: 120, child: PulsanteOro('Compra', altezza: 42, dimensione: 15, onTap: () => Navigator.pop(c, true))),
        ],
      ),
    );
    if (si != true) return;
    if (g.account.economiaAttiva) {
      // i pacchetti di monete arriveranno con la verifica degli acquisti sul server
      _avviso('I pacchetti di monete arriveranno presto.');
      return;
    }
    setState(() => _occupato = true);
    final n = await g.acquisti.compra(p);
    if (n > 0) {
      pr.monete += n; // solo senza economia sul server (prima viene bloccato)
      await pr.salva();
      Effetti.vibra(2);
    Effetti.suono('moneta');
      _avviso('+$n monete!');
    }
    if (mounted) setState(() => _occupato = false);
  }

  Future<void> _provaCosmetico({
    required String nome,
    required Widget scena,
    required Future<void> Function() usa,
    int? prezzo,
    String? requisito,
  }) async {
    final scelta = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(nome, style: serif(23)),
            const Text('Anteprima', style: TextStyle(color: kCiano)),
            const SizedBox(height: 12),
            IgnorePointer(child: scena),
            const SizedBox(height: 12),
            if (requisito != null) Text(requisito, style: const TextStyle(color: kSmorto))
            else
              PulsanteOro(prezzo == null ? 'Usa' : 'Sblocca · $prezzo monete',
                onTap: prezzo == null || pr.monete >= prezzo ? () => Navigator.pop(context, true) : null,
                dimensione: 15),
            if (prezzo != null && pr.monete < prezzo)
              Text('Ti mancano ${prezzo - pr.monete} monete.', style: const TextStyle(color: kSmorto)),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Chiudi anteprima')),
          ]),
        ),
      ),
    );
    if (mounted && scelta == true) await usa();
  }

  Widget _provaAvatar({required String cornice, required String ritratto}) => Pannello(
        opaco: true,
        child: Row(children: [
          AvatarCornice(cornice: cornice, ritratto: ritratto, dimensione: 86, vivo: true),
          const SizedBox(width: 14),
          Expanded(child: Text(g.account.registrato ? '@${g.account.nick}' : 'Ospite', style: serif(21))),
        ]),
      );

  Widget _provaOrbe(SkinOrbe skin) => Pannello(
        opaco: true,
        child: Center(child: OrbGioca(dimensione: 125, trama: skin.trama, titolo: 'CLASSICA', sotto: 'ONLINE · 1 CONTRO 1', onTap: null)),
      );

  Widget _provaSfondo(SfondoGioco sfondo) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(image: DecorationImage(image: AssetImage(sfondo.anteprima), fit: BoxFit.cover)),
          child: Tastiera(attiva: false, onLettera: (_) {}, onCancella: () {}, onInvio: () {}),
        ),
      );

  Future<void> _cornice(Cornice c) async {
    if (pr.posseduti.contains(c.id) || c.prezzo == 0) {
      pr.cornice = c.id;
      await pr.salva();
    } else if (await pr.spendi(c.prezzo)) {
      pr.posseduti.add(c.id);
      pr.cornice = c.id;
      await pr.salva();
      _avviso('Cornice «${c.nome}» sbloccata');
    } else {
      _avviso('Ti servono ${c.prezzo - pr.monete} monete in più');
    }
    setState(() {});
  }

  /// Cornici e ritratti Studio: tuoi col livello; i meno rari si possono anche comprare prima.
  Future<void> _studio(PremioStudio x, {required bool cornice}) async {
    void usa() {
      if (cornice) {
        pr.cornice = x.id;
      } else {
        pr.ritratto = x.id;
      }
    }

    if (premioPosseduto(pr, x)) {
      usa();
      await pr.salva();
    } else if (prezzoStudio(x.rarita) case final prezzo?) {
      if (await pr.spendi(prezzo)) {
        pr.posseduti.add(x.id);
        usa();
        await pr.salva();
        _avviso('«${x.nome}» sbloccato');
      } else {
        _avviso('Ti servono ${prezzo - pr.monete} monete in più, o arriva al livello ${x.soglia}');
      }
    } else {
      _avviso('${x.rarita}: si sblocca solo al livello ${x.soglia}');
    }
    setState(() {});
  }

  String _statoStudio(PremioStudio x, bool inUso) {
    if (inUso) return 'In uso';
    if (premioPosseduto(pr, x)) return 'Usa';
    final prezzo = prezzoStudio(x.rarita);
    return prezzo == null ? 'Liv. ${x.soglia}' : '$prezzo';
  }

  Future<void> _titolo(Titolo t) async {
    if (pr.posseduti.contains(t.id)) {
      pr.titolo = pr.titolo == t.testo ? '' : t.testo;
      await pr.salva();
    } else if (await pr.spendi(t.prezzo)) {
      pr.posseduti.add(t.id);
      pr.titolo = t.testo;
      await pr.salva();
      _avviso('Titolo «${t.testo}» sbloccato');
    } else {
      _avviso('Ti servono ${t.prezzo - pr.monete} monete in più');
    }
    setState(() {});
  }

  Future<void> _ritratto(Ritratto r) async {
    if (r.prezzo == 0 || pr.posseduti.contains(r.id)) {
      pr.ritratto = r.id;
      await pr.salva();
    } else if (await pr.spendi(r.prezzo)) {
      pr.posseduti.add(r.id);
      pr.ritratto = r.id;
      await pr.salva();
      _avviso('Ritratto ${r.nome} sbloccato');
    } else {
      _avviso('Ti servono ${r.prezzo - pr.monete} monete in più');
    }
    setState(() {});
  }

  /// Skin dell'orbe e sfondi: si comprano una volta, poi si scelgono quando si vuole.
  Future<void> _aspetto(String id, int prezzo, String nome, void Function() usa) async {
    if (prezzo == 0 || pr.posseduti.contains(id)) {
      usa();
    } else if (await pr.spendi(prezzo)) {
      pr.posseduti.add(id);
      usa();
      _avviso('$nome sbloccato');
    } else {
      _avviso('Ti servono ${prezzo - pr.monete} monete in più');
      return;
    }
    applicaAspetto(pr);
    await pr.salva();
    setState(() {});
  }

  Widget _riga(List<Widget> figli) => SizedBox(
        height: 90 + MediaQuery.textScalerOf(context).scale(80),
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final f in figli) Padding(padding: const EdgeInsets.only(right: 10), child: f),
        ]),
      );

  String _stato(String id, int prezzo, bool inUso) => inUso
      ? 'In uso'
      : pr.posseduti.contains(id) || prezzo == 0
          ? 'Usa'
          : '$prezzo';

  static const maxScudi = Progressi.maxScudi;

  Future<void> _aiuto({int gettoni = 0, int scudi = 0, required int prezzo}) async {
    if (scudi > 0 && pr.scudi + scudi > maxScudi) {
      _avviso('Puoi tenere al massimo $maxScudi scudi');
      return;
    }
    if (!await pr.spendi(prezzo)) {
      _avviso('Ti servono ${prezzo - pr.monete} monete in più');
      return;
    }
    pr.gettoni += gettoni;
    pr.scudi += scudi;
    await pr.salva();
    Effetti.vibra(2);
    Effetti.suono('moneta');
    _avviso(gettoni > 0 ? '+$gettoni gettoni indizio' : 'Scudo serie pronto');
    setState(() {});
  }

  static const _idEsploratore = 'pacchetto_esploratore';

  Future<void> _esploratore() async {
    if (pr.offerte.contains(_idEsploratore)) return;
    if (!await pr.spendi(250)) {
      _avviso('Ti servono ${250 - pr.monete} monete in più');
      return;
    }
    pr.offerte.add(_idEsploratore);
    pr.gettoni += 5;
    pr.scudi = (pr.scudi + 1).clamp(0, maxScudi);
    pr.posseduti.add('aurora');
    await pr.salva();
    Effetti.vibra(2);
    Effetti.suono('moneta');
    _avviso('Pacchetto Esploratore sbloccato!');
    setState(() {});
  }

  /// Offerta del giorno: una cornice che non hai, scontata del 40%, diversa ogni giorno.
  (Cornice, int)? get _offertaDelGiorno {
    final candidate = [for (final c in Cornice.tutte) if (c.prezzo > 0 && !pr.posseduti.contains(c.id)) c];
    if (candidate.isEmpty) return null;
    final oggi = DateTime.now();
    final n = DateTime(oggi.year, oggi.month, oggi.day).millisecondsSinceEpoch ~/ 86400000;
    final c = candidate[n % candidate.length];
    return (c, (c.prezzo * .6).round());
  }

  Future<void> _compraOfferta(Cornice c, int prezzo) async {
    if (await pr.spendi(prezzo)) {
      pr.posseduti.add(c.id);
      pr.cornice = c.id;
      await pr.salva();
      Effetti.vibra(2);
    Effetti.suono('moneta');
      _avviso('Cornice «${c.nome}» sbloccata a $prezzo monete');
    } else {
      _avviso('Ti servono ${prezzo - pr.monete} monete in più');
    }
    setState(() {});
  }

  Widget _rigaAiuto({required IconData icona, required List<Color> colori, required String titolo, required String testo, required int prezzo, required VoidCallback onTap}) =>
      Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1738),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF3F3578)),
        ),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: LinearGradient(colors: colori)),
            child: Icon(icona, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titolo, style: const TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w700)),
              Text(testo, style: const TextStyle(color: kSmorto, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFF2A2260),
                border: Border.all(color: const Color(0xFF4E4392)),
              ),
              child: Monete(prezzo, dimensione: 14),
            ),
          ),
        ]),
      );

  int _reparto = 0;

  Widget _sezione(String t) => TitoloIllustrato(t, arte: 'emporio');
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'emporio', 
        intensitaNebulosa: .58,
        accento: kViola,
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Shop'),
            SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                for (final (i, nome) in const ['Vetrina', 'Aiuti', 'Aspetto', aethraDisponibile ? 'Monete e Plus' : 'Monete'].indexed)
                  Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(
                    selected: _reparto == i, label: Text(nome, style: const TextStyle(fontFamily: 'AffinitySans')), onSelected: (_) => setState(() => _reparto = i))),
              ])),
            Expanded(
              child: ListView(key: PageStorageKey(_reparto), padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                if (_reparto == 0) ...[
                if (_offertaDelGiorno case (final c, final prezzo)) ...[
                  _sezione('Offerta del giorno'),
                  ApparizioneCosmica(
                    child: GestureDetector(
                      onTap: () => _provaCosmetico(
                        nome: 'Cornice ${c.nome}',
                        scena: _provaAvatar(cornice: c.id, ritratto: pr.ritratto),
                        prezzo: prezzo,
                        usa: () => _compraOfferta(c, prezzo),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: kOroChiaro, width: 1.4),
                          image: immagineNebulosa(tinta: const Color(0x8A211543)),
                          boxShadow: const [BoxShadow(color: Color(0x66E9C88D), blurRadius: 19)],
                        ),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('Cornice ${c.nome}', style: serif(22, spacing: .02)),
                              const SizedBox(height: 4),
                              Text('${c.rarita} · 40% di sconto', style: const TextStyle(color: kTesto, fontSize: 13)),
                              const SizedBox(height: 10),
                              Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                                Text('${c.prezzo}',
                                    style: const TextStyle(color: kSmorto, decoration: TextDecoration.lineThrough, fontSize: 14)),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    gradient: const LinearGradient(colors: [Color(0xAA704B30), Color(0xAA523744)]),
                                    border: Border.all(color: kOro),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    child: Monete(prezzo, dimensione: 17),
                                  ),
                                ),
                              ]),
                            ]),
                          ),
                          const SizedBox(width: 10),
                          DecoratedBox(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: Color(0xA6A28BFF), blurRadius: 22, spreadRadius: 4)],
                            ),
                            child: AvatarCornice(cornice: c.id, ritratto: pr.ritratto, dimensione: 88),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ],
                EspansioniNegozio(gioco: g),
                if (!kIsWeb) ...[
                _sezione('Premi'),
                Pannello(
                  child: Row(children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(colors: [Color(0xFF8A5CFF), Color(0xFFB04DFF)]),
                      ),
                      child: const Icon(Icons.play_circle_outline, color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Monete gratis', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: kTesto)),
                        Text('Guarda un video: +$premioVideo monete · ${pr.videoRimasti} su ${Progressi.videoAlGiorno} oggi',
                            style: const TextStyle(fontSize: 13, color: kSmorto)),
                      ]),
                    ),
                    SizedBox(
                      width: 84,
                      child: PulsanteOro('Guarda', altezza: 42, dimensione: 15, onTap: pr.videoRimasti > 0 && !_occupato ? _video : null),
                    ),
                  ]),
                ),
                ],
                ],
                if (_reparto == 1) ...[
                _sezione('Aiuti'),
                if (!pr.offerte.contains(_idEsploratore))
                  GestureDetector(
                    onTap: _esploratore,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 5),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: kCiano.withValues(alpha: .7)),
                        gradient: const LinearGradient(colors: [Color(0xFF10324A), Color(0xFF1B1738)]),
                      ),
                      child: Row(children: [
                        const Text('🧭', style: TextStyle(fontSize: 38)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Pacchetto Esploratore', style: serif(18, spacing: .02)),
                            const Text('5 gettoni indizio + 1 scudo serie + cornice Aurora · una volta sola',
                                style: TextStyle(color: kSmorto, fontSize: 12.5)),
                          ]),
                        ),
                        Monete(250, dimensione: 16),
                      ]),
                    ),
                  ),
                _rigaAiuto(
                  icona: Icons.confirmation_number_outlined,
                  colori: const [Color(0xFF2FC6E6), Color(0xFF3B6BFF)],
                  titolo: '3 gettoni indizio',
                  testo: 'Un indizio extra senza video · ne hai ${pr.gettoni}',
                  prezzo: 75,
                  onTap: () => _aiuto(gettoni: 3, prezzo: 75),
                ),
                _rigaAiuto(
                  icona: Icons.local_activity_outlined,
                  colori: const [Color(0xFF7A5CFF), Color(0xFF2FC6E6)],
                  titolo: '10 gettoni indizio',
                  testo: 'Il pacco grande: risparmi 50 monete',
                  prezzo: 200,
                  onTap: () => _aiuto(gettoni: 10, prezzo: 200),
                ),
                _rigaAiuto(
                  icona: Icons.shield_outlined,
                  colori: const [Color(0xFFFF9E40), Color(0xFFE2463B)],
                  titolo: 'Scudo serie',
                  testo: 'Salva la serie Daily se salti un giorno · ${pr.scudi}/$maxScudi',
                  prezzo: 120,
                  onTap: () => _aiuto(scudi: 1, prezzo: 120),
                ),
                ],
                if (_reparto == 2) ...[
                _sezione('Skin dell\'orbe'),
                _riga([
                  for (final k in SkinOrbe.tutte)
                    _Oggetto(
                      anteprima: k.id == 'classico'
                          ? ClipOval(child: Image.asset(k.trama, width: 70, height: 70, fit: BoxFit.cover))
                          : Image.asset(k.immagine, width: 80, height: 70, fit: BoxFit.contain),
                      nome: k.nome,
                      stato: _stato(k.id, k.prezzo, pr.skin == k.id),
                      prezzo: !pr.posseduti.contains(k.id) && k.prezzo > 0,
                      attivo: pr.skin == k.id,
                      onTap: () => _provaCosmetico(
                        nome: 'Orbe ${k.nome}', scena: _provaOrbe(k),
                        prezzo: k.prezzo > 0 && !pr.posseduti.contains(k.id) ? k.prezzo : null,
                        usa: () => _aspetto(k.id, k.prezzo, 'Skin ${k.nome}', () => pr.skin = k.id),
                      ),
                    ),
                ]),
                _sezione('Sfondi'),
                _riga([
                  for (final f in SfondoGioco.tutti)
                    _Oggetto(
                      anteprima: ClipRRect(
                          borderRadius: BorderRadius.circular(10), child: Image.asset(f.anteprima, width: 52, height: 76, fit: BoxFit.cover)),
                      nome: f.nome,
                      stato: _stato(f.id, f.prezzo, pr.sfondo == f.id),
                      prezzo: !pr.posseduti.contains(f.id) && f.prezzo > 0,
                      attivo: pr.sfondo == f.id,
                      onTap: () => _provaCosmetico(
                        nome: 'Sfondo ${f.nome}', scena: _provaSfondo(f),
                        prezzo: f.prezzo > 0 && !pr.posseduti.contains(f.id) ? f.prezzo : null,
                        usa: () => _aspetto(f.id, f.prezzo, 'Sfondo ${f.nome}', () => pr.sfondo = f.id),
                      ),
                    ),
                ]),
                _sezione('Cornici avatar'),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 100 + MediaQuery.textScalerOf(context).scale(78),
                  children: [
                    for (final c in Cornice.tutte)
                      _Oggetto(
                        anteprima: AvatarCornice(cornice: c.id, ritratto: pr.ritratto, dimensione: 70),
                        nome: c.nome,
                        rarita: c.rarita,
                        coloreRarita: c.coloreRarita,
                        stato: pr.cornice == c.id
                            ? 'In uso'
                            : pr.posseduti.contains(c.id) || c.prezzo == 0
                                ? 'Indossa'
                                : '${c.prezzo}',
                        prezzo: !pr.posseduti.contains(c.id) && c.prezzo > 0,
                        attivo: pr.cornice == c.id,
                        onTap: () => _provaCosmetico(
                          nome: 'Cornice ${c.nome}', scena: _provaAvatar(cornice: c.id, ritratto: pr.ritratto),
                          prezzo: c.prezzo > 0 && !pr.posseduti.contains(c.id) ? c.prezzo : null,
                          usa: () => _cornice(c),
                        ),
                      ),
                  ],
                ),
                _sezione('Cornici Studio'),
                SizedBox(
                  height: 90 + MediaQuery.textScalerOf(context).scale(80),
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final x in premiCornici)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _Oggetto(
                          anteprima: AvatarCornice(cornice: x.id, ritratto: pr.ritratto, dimensione: 64),
                          nome: x.nome,
                          rarita: x.rarita,
                          coloreRarita: x.colore,
                          stato: _statoStudio(x, pr.cornice == x.id),
                          prezzo: !premioPosseduto(pr, x) && prezzoStudio(x.rarita) != null,
                          attivo: pr.cornice == x.id,
                          onTap: () => _provaCosmetico(
                            nome: x.nome, scena: _provaAvatar(cornice: x.id, ritratto: pr.ritratto),
                            prezzo: premioPosseduto(pr, x) ? null : prezzoStudio(x.rarita),
                            requisito: !premioPosseduto(pr, x) && prezzoStudio(x.rarita) == null ? 'Si sblocca al livello ${x.soglia}' : null,
                            usa: () => _studio(x, cornice: true),
                          ),
                        ),
                      ),
                  ]),
                ),
                _sezione('Ritratti dei personaggi'),
                SizedBox(
                  height: 90 + MediaQuery.textScalerOf(context).scale(80),
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final x in premiRitratti)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _Oggetto(
                          anteprima: AvatarCornice(cornice: pr.cornice, ritratto: x.id, dimensione: 64),
                          nome: x.nome,
                          rarita: x.rarita,
                          coloreRarita: x.colore,
                          stato: _statoStudio(x, pr.ritratto == x.id),
                          prezzo: !premioPosseduto(pr, x) && prezzoStudio(x.rarita) != null,
                          attivo: pr.ritratto == x.id,
                          onTap: () => _provaCosmetico(
                            nome: x.nome, scena: _provaAvatar(cornice: pr.cornice, ritratto: x.id),
                            prezzo: premioPosseduto(pr, x) ? null : prezzoStudio(x.rarita),
                            requisito: !premioPosseduto(pr, x) && prezzoStudio(x.rarita) == null ? 'Si sblocca al livello ${x.soglia}' : null,
                            usa: () => _studio(x, cornice: false),
                          ),
                        ),
                      ),
                  ]),
                ),
                _sezione('Ritratti'),
                SizedBox(
                  height: 90 + MediaQuery.textScalerOf(context).scale(80),
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final r in Ritratto.tutti)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _Oggetto(
                          anteprima: AvatarCornice(cornice: pr.cornice, ritratto: r.id, dimensione: 70),
                          nome: r.nome,
                          stato: pr.ritratto == r.id
                              ? 'In uso'
                              : pr.posseduti.contains(r.id) || r.prezzo == 0
                                  ? 'Usa'
                                  : '${r.prezzo}',
                          prezzo: !pr.posseduti.contains(r.id) && r.prezzo > 0,
                          attivo: pr.ritratto == r.id,
                          onTap: () => _provaCosmetico(
                            nome: r.nome, scena: _provaAvatar(cornice: pr.cornice, ritratto: r.id),
                            prezzo: r.prezzo > 0 && !pr.posseduti.contains(r.id) ? r.prezzo : null,
                            usa: () => _ritratto(r),
                          ),
                        ),
                      ),
                  ]),
                ),
                _sezione('Titoli'),
                for (final t in [...Titolo.premi.where((t) => pr.posseduti.contains(t.id)), ...Titolo.tutti])
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1738),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: pr.titolo == t.testo ? kOro : const Color(0xFF3F3578)),
                    ),
                    child: Row(children: [
                      Expanded(child: Text(t.testo, style: serif(16, color: kOroTitolo, spacing: .02))),
                      GestureDetector(
                        onTap: () => _titolo(t),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: const Color(0xFF2A2260),
                            border: Border.all(color: const Color(0xFF4E4392)),
                          ),
                          child: pr.posseduti.contains(t.id)
                              ? Text(pr.titolo == t.testo ? 'In uso' : 'Usa', style: const TextStyle(color: kTesto, fontWeight: FontWeight.w600))
                              : Monete(t.prezzo, dimensione: 14),
                        ),
                      ),
                    ]),
                  ),
                ],
                if (_reparto == 3) ...[
                _sezione('Pacchetti di monete'),
                if (kIsWeb) const Pannello(child: Text('I pacchetti di monete si acquistano nell’app mobile. Con il tuo account puoi usare le stesse monete anche qui.')) else ...[
                if (g.acquisti.modalitaProva)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: const Color(0x2271E1F4),
                      border: Border.all(color: const Color(0x6671E1F4)),
                    ),
                    child: const Row(children: [
                      Icon(Icons.science_outlined, color: kCiano, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('Modalità prova: nessun pagamento reale finché Allusive non è sull\'App Store.',
                            style: TextStyle(color: kCiano, fontSize: 12.5)),
                      ),
                    ]),
                  ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 195 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0),
                  children: [for (final p in Acquisti.pacchetti) _CartaPacchetto(p: p, onTap: () => _compra(p))],
                ),
                ],
                if (aethraDisponibile) ...[
                _sezione('Allusive Plus'),
                Pannello(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.workspace_premium, color: kOro, size: 28),
                      const SizedBox(width: 10),
                      Text('Allusive Plus', style: serif(22)),
                    ]),
                    const SizedBox(height: 10),
                    const Row(children: [
                      Icon(Icons.check_circle, color: kCiano, size: 18),
                      SizedBox(width: 8),
                      Expanded(child: Text('Surrexi inclusa con 50 messaggi al giorno', style: TextStyle(color: kTesto, fontSize: 14.5))),
                    ]),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: g.acquistiPlus,
                      builder: (context, _) {
                        final plus = g.acquistiPlus;
                        final prodotto = plus.prodotto;
                        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          if (plus.attivo)
                            const Text('Abbonamento attivo', style: TextStyle(color: kCiano))
                          else if (plus.occupato)
                            const Text('In attesa della conferma…', style: TextStyle(color: kSmorto))
                          else if (prodotto != null) ...[
                            PulsanteOro('Abbonati · ${prodotto.price}/mese', dimensione: 14, onTap: plus.compra),
                            const SizedBox(height: 8),
                            const Text('Rinnovo mensile. Gestisci o annulla l’abbonamento dalle impostazioni dell’App Store.',
                              style: TextStyle(color: kSmorto)),
                          ] else
                            const Text('Disponibilità dell’abbonamento da App Store.', style: TextStyle(color: kSmorto)),
                          if (plus.ripristinabile && !plus.attivo)
                            TextButton(onPressed: plus.occupato ? null : plus.ripristina, child: const Text('Ripristina acquisti')),
                          if (plus.avviso case final avviso?)
                            Text(avviso, style: const TextStyle(color: kOroChiaro)),
                        ]);
                      },
                    ),
                  ]),
                ),
                ] else
                  ListenableBuilder(listenable: g.acquistiPlus, builder: (context, _) {
                    final plus = g.acquistiPlus;
                    if (!plus.ripristinabile) return const SizedBox.shrink();
                    return Column(children: [
                      TextButton(onPressed: plus.occupato ? null : plus.ripristina, child: const Text('Ripristina acquisti')),
                      if (plus.avviso case final avviso?) Text(avviso),
                    ]);
                  }),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _CartaPacchetto extends StatelessWidget {
  final Pacchetto p;
  final VoidCallback onTap;
  const _CartaPacchetto({required this.p, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.etichetta != null ? kOro : kBordoOro),
            gradient: const LinearGradient(
                begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xEB222041), Color(0xF2100E24), Color(0xE821153C)]),
          ),
          child: Column(children: [
            SizedBox(
              height: 18,
              child: p.etichetta == null
                  ? null
                  : Text(p.etichetta!.toUpperCase(), style: const TextStyle(color: kCiano, fontSize: 10.5, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
            ),
            const Spacer(),
            const SizedBox.square(dimension: 40, child: CustomPaint(painter: MonetaCosmica())),
            const SizedBox(height: 4),
            Text('${p.monete}', style: serif(24, spacing: 0)),
            Text(p.bonus > 0 ? '+${p.bonus} in regalo' : 'monete', style: const TextStyle(color: kSmorto, fontSize: 12)),
            const Spacer(),
            PulsanteOro(p.prezzo, altezza: 36, dimensione: 15, onTap: onTap),
          ]),
        ),
      );
}

class _Oggetto extends StatelessWidget {
  final Widget anteprima;
  final String nome, stato;
  final String? rarita;
  final Color? coloreRarita;
  final bool prezzo, attivo;
  final VoidCallback onTap;
  const _Oggetto(
      {required this.anteprima,
      required this.nome,
      required this.stato,
      required this.prezzo,
      required this.attivo,
      required this.onTap,
      this.rarita,
      this.coloreRarita});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 108,
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1738),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: attivo ? kOro : (coloreRarita ?? const Color(0xFF3F3578)).withValues(alpha: attivo ? 1 : .55)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [(coloreRarita ?? kViola).withValues(alpha: .33), const Color(0xFF231940)],
            ),
          ),
          child: Column(children: [
            anteprima,
            const Spacer(),
            if (rarita != null)
              Text(rarita!.toUpperCase(),
                  style: TextStyle(color: coloreRarita, fontSize: 9.5, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
            Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTesto, fontSize: 13)),
            const SizedBox(height: 4),
            prezzo
                ? Monete(int.tryParse(stato) ?? 0, dimensione: 13)
                : Text(stato, style: TextStyle(color: attivo ? kOro : kCiano, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

/// Intestazione comune: «Indietro», titolo e monete.
class Intestazione extends StatelessWidget {
  final Gioco gioco;
  final String titolo;
  const Intestazione({super.key, required this.gioco, required this.titolo});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
    child: TestataScena(arte: context.findAncestorWidgetOfExactType<Cosmo>()?.scena ?? 'osservatorio',
      child: Row(children: [
        IconButton(tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: kOroChiaro, size: 19)),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(titolo, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: serif(21, spacing: .025)))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Monete(gioco.progressi.monete, dimensione: 15)),
      ]),
    ),
  );
}
