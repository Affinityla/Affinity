import '../widget/sigillo_stellare.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/aehtra_gioco.dart';
import '../servizi/dati.dart';
import '../servizi/effetti.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/tastiera.dart';
import 'party_dati.dart';

/// Un partecipante della serata (si gioca su un solo telefono che passa di mano).
class GiocatoreParty {
  final String nome, ritratto;
  int punti = 0;
  bool scudo = false;
  String migliore = '';
  double migliorePct = 0;
  int bombe = 0, telepatia = 0;
  GiocatoreParty(this.nome, this.ritratto);

  void segna(String parola, double pct) {
    if (pct > migliorePct && pct < 100) {
      migliorePct = pct;
      migliore = parola;
    }
  }
}

/// Impostazioni della serata.
class ImpostazioniParty {
  List<GiocatoreParty> giocatori = [];
  List<String> round = ['classic', 'telepatia', 'bomba', 'caos', 'finale'];
  int secondi = 20;
  double difficolta = 0; // spostamento sul livello: -150 facile, 0 normale, +150 difficile
  bool afterDark = false;
  int intensita = 1;
  Set<String> categorie = {'confessioni', 'comiche', 'imbarazzo', 'provocazione'};
}

// ================================================================ impostazione

class SchermataParty extends StatefulWidget {
  final Gioco gioco;
  const SchermataParty({super.key, required this.gioco});
  @override
  State<SchermataParty> createState() => _SchermataPartyState();
}

class _SchermataPartyState extends State<SchermataParty> {
  final _imp = ImpostazioniParty();
  final _nomi = <TextEditingController>[TextEditingController(text: 'Giocatore 1'), TextEditingController(text: 'Giocatore 2')];
  final _ritratti = <String>[Ritratto.tutti[0].id, Ritratto.tutti[1 % Ritratto.tutti.length].id];

  static const _tuttiRound = [
    ('classic', 'Classic'),
    ('telepatia', 'Telepatia'),
    ('bomba', 'Bomba'),
    ('impostore', 'Impostore'),
    ('caos', 'Caos totale'),
    ('finale', 'Gran finale'),
  ];

  static const ritmi = [
    ('Rapido','arena',Icons.bolt_rounded,Color(0xFFFFC67E)),
    ('Cosmico','osservatorio',Icons.auto_awesome_rounded,Color(0xFF81E5FA)),
    ('Caos','carte',Icons.casino_rounded,Color(0xFFEEA6D8)),
  ];

  List<String> _roundPreset(String nome) => [
    if (nome!='Caos') ...['classic','telepatia'],
    if (nome!='Rapido') 'bomba',
    if (nome=='Cosmico' && _nomi.length>=3) 'impostore',
    if (nome!='Rapido') 'caos',
    'finale',
  ];
  bool _scelto(String nome) {
    final round=_roundPreset(nome);
    return _imp.secondi==(nome=='Rapido'?15:20) && _imp.round.length==round.length && round.every(_imp.round.contains);
  }
  void _preset(String nome) => setState(() {
    _imp.round=_roundPreset(nome);
    _imp.secondi=nome=='Rapido'?15:20;
  });

  @override
  void dispose() {
    for (final c in _nomi) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _afterDark(bool v) async {
    if (!v) {
      setState(() => _imp.afterDark = false);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        title: Text('After Dark · 18+', style: serif(21)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/studio/banner/afterdark.webp', height: 70, width: double.infinity, fit: BoxFit.cover),
          ),
          const SizedBox(height: 12),
          const Text(
              'Domande personali, confessioni e sfide un po\' audaci. Riservato a maggiorenni: confermate che tutti i giocatori hanno almeno 18 anni. '
              'Ognuno può sempre dire «passo» senza penalità.',
              style: TextStyle(color: kSmorto, height: 1.4)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No', style: TextStyle(color: kSmorto))),
          SizedBox(width: 150, child: PulsanteOro('Siamo tutti 18+', altezza: 42, dimensione: 14, onTap: () => Navigator.pop(c, true))),
        ],
      ),
    );
    if (ok == true) setState(() => _imp.afterDark = true);
  }

  void _inizia() {
    _imp.giocatori = [
      for (var i = 0; i < _nomi.length; i++)
        GiocatoreParty(_nomi[i].text.trim().isEmpty ? 'Giocatore ${i + 1}' : _nomi[i].text.trim().substring(0, math.min(14, _nomi[i].text.trim().length)),
            _ritratti[i]),
    ];
    final round = [for (final r in _tuttiRound) if (_imp.round.contains(r.$1)) r.$1];
    if (_imp.giocatori.length < 3) round.remove('impostore');
    if (round.isEmpty) round.add('classic');
    _imp.round = round;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => _Serata(gioco: widget.gioco, imp: _imp)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Cosmo(scena: 'lanterne', 
          child: SafeArea(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              ClipRRect(borderRadius:BorderRadius.circular(22),child:Stack(children:[
                Positioned.fill(child:Image.asset(kImgArte('lanterne'),fit:BoxFit.cover,alignment:const Alignment(0,-.25))),
                const Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(
                  begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0x35120D26),Color(0xED15132D)])))),
                Padding(padding:const EdgeInsets.fromLTRB(13,10,16,16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  IconButton(tooltip:'Indietro',onPressed:()=>Navigator.maybePop(context),
                      icon:const IconaAffinity(Icons.arrow_back_rounded,lato:34)),
                  const SizedBox(height:24),
                  Row(children:[const SigilloStellare(Emblema.festa,kOroChiaro,42),const SizedBox(width:10),
                    Expanded(child:Text('Party',style:serif(34,color:kOroChiaro)))]),
                  const SizedBox(height:3),
                  const Text('Da 2 a 6 giocatori su un solo telefono',style:TextStyle(color:kTesto)),
                ]))
              ])),
              const SizedBox(height:16),
              _SezioneParty(titolo:'Scegli il ritmo',emblema:Emblema.atlante,children:[
                LayoutBuilder(builder:(context,box) {
                  final colonne=MediaQuery.textScalerOf(context).scale(14)>20 ? 1 : 3;
                  return Wrap(spacing:6,runSpacing:6,children:[
                    for(final r in ritmi) SizedBox(width:(box.maxWidth-6*(colonne-1))/colonne,
                      child:_CartaRitmo(nome:r.$1,arte:r.$2,icona:r.$3,colore:r.$4,
                        scelto:_scelto(r.$1),tocca:()=>_preset(r.$1)))
                  ]);
                }),
              ]),
              _SezioneParty(titolo:'Giocatori',emblema:Emblema.festa,children:[
                LayoutBuilder(builder:(context,box) {
                  final colonne=MediaQuery.textScalerOf(context).scale(14)>22 ? 1 : 2;
                  return Wrap(spacing:8,runSpacing:8,children:[
                    for(var i=0;i<_nomi.length;i++) SizedBox(width:(box.maxWidth-8*(colonne-1))/colonne,
                      child:Container(decoration:BoxDecoration(borderRadius:BorderRadius.circular(14),
                        border:Border.all(color:const Color(0xFF554A69)),
                        gradient:const RadialGradient(center:Alignment.topCenter,radius:1.25,
                          colors:[Color(0xFF514161),Color(0xFF202039),Color(0xFF17172D)])),
                        child:Stack(children:[
                          Padding(padding:const EdgeInsets.fromLTRB(5,12,5,4),child:Column(children:[
                            Center(child:Tooltip(message:'Cambia ritratto di ${_nomi[i].text}',child:InkWell(
                              customBorder:const CircleBorder(),onTap:()=>setState(() {
                                final scelte=Ritratto.tutti;
                                final k=scelte.indexWhere((r)=>r.id==_ritratti[i]);
                                _ritratti[i]=scelte[(k+1)%scelte.length].id;
                              }),child:AvatarCornice(cornice:'nessuna',ritratto:_ritratti[i],dimensione:56)))),
                            TextField(controller:_nomi[i],maxLength:14,textAlign:TextAlign.center,
                              style:const TextStyle(color:kTesto,fontSize:14,fontWeight:FontWeight.w600),
                              decoration:InputDecoration(counterText:'',isDense:true,filled:false,
                                hintText:'Nome',contentPadding:const EdgeInsets.symmetric(vertical:9),
                                enabledBorder:InputBorder.none,
                                focusedBorder:const UnderlineInputBorder(borderSide:BorderSide(color:kCiano)))),
                          ])),
                          if(_nomi.length>2) Positioned(right:0,top:0,child:IconButton(
                            tooltip:'Rimuovi giocatore',icon:const Icon(Icons.close_rounded,size:16,color:kOroChiaro),
                            onPressed:()=>setState(() {
                              _nomi.removeAt(i).dispose(); _ritratti.removeAt(i);
                              if(_nomi.length<3) _imp.round.remove('impostore');
                            }))),
                        ])))
                  ]);
                }),
              if (_nomi.length < 6)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _nomi.add(TextEditingController(text: 'Giocatore ${_nomi.length + 1}'));
                    _ritratti.add(Ritratto.tutti[(_nomi.length * 3) % Ritratto.tutti.length].id);
                  }),
                  icon: const Icon(Icons.person_add_alt, color: kOroChiaro),
                  label: const Text('Aggiungi giocatore', style: TextStyle(color: kOroChiaro)),
                ),
              ]),
              _SezioneParty(titolo:'Round della serata',emblema:Emblema.arena,children:[
                LayoutBuilder(builder:(context,box) {
                  final colonne=box.maxWidth<240 || MediaQuery.textScalerOf(context).scale(14)>18 ? 1 : 2;
                  return Wrap(spacing:7,runSpacing:7,children:[
                    for (final (i,r) in _tuttiRound.indexed)
                      SizedBox(width:(box.maxWidth-(colonne-1)*7)/colonne,child:_SceltaRound(
                        nome:r.$2,icona:const [Icons.auto_stories_rounded,Icons.psychology_rounded,Icons.timer_rounded,
                          Icons.theater_comedy_rounded,Icons.casino_rounded,Icons.stars_rounded][i],
                        scelto:_imp.round.contains(r.$1),bloccato:r.$1=='impostore' && _nomi.length<3,
                        tocca:()=>setState(() {
                          if (!_imp.round.remove(r.$1)) _imp.round.add(r.$1);
                        }))),
                  ]);
                }),
                if (_nomi.length<3) const Padding(padding:EdgeInsets.only(top:8),
                  child:Text('Impostore si sblocca con 3 giocatori.',style:TextStyle(color:kSmorto,fontSize:12))),
              ]),
              _SezioneParty(titolo:'Regole del tavolo',emblema:Emblema.scudo,children:[
                Row(children:[
                  const Expanded(child:Text('Tempo per turno',style:TextStyle(color:kTesto))),
                  IconButton(tooltip:'Riduci di 5 secondi',onPressed:_imp.secondi<=10 ? null :
                    ()=>setState(()=>_imp.secondi-=5),icon:const Icon(Icons.remove_circle_outline_rounded)),
                  Text('${_imp.secondi} s',style:serif(20,color:kOroChiaro)),
                  IconButton(tooltip:'Aumenta di 5 secondi',onPressed:_imp.secondi>=40 ? null :
                    ()=>setState(()=>_imp.secondi+=5),icon:const Icon(Icons.add_circle_outline_rounded)),
                ]),
                const Divider(color:kBordoTasto),
                const Text('Difficoltà',style:TextStyle(color:kTesto)),
                Wrap(spacing:6,runSpacing:4,children:[
                  for (final (valore,nome) in const [(-150.0,'Facile'),(0.0,'Normale'),(150.0,'Difficile')])
                    ChoiceChip(label:Text(nome),selected:_imp.difficolta==valore,
                      onSelected:(_)=>setState(()=>_imp.difficolta=valore)),
                ]),
              ]),
              Material(
                color: const Color(0xFF1B1738),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF6B2D5C))),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  SwitchListTile(
                    value: _imp.afterDark,
                    activeColor: const Color(0xFFFF6FA8),
                    secondary: const IconaAffinity(Icons.nightlife_rounded,colore:Color(0xFFFF9EC7),lato:32),
                    title: const Text('After Dark · 18+', style: TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Verità o obbligo per chi va peggio', style: TextStyle(color: kSmorto, fontSize: 12.5)),
                    onChanged: _afterDark,
                  ),
                  if (_imp.afterDark)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Wrap(spacing: 8, children: [
                          for (final (v, t) in const [(1, 'Light'), (2, 'Hot'), (3, 'Extreme')])
                            ChoiceChip(
                              label: Text(t, style: const TextStyle(fontFamily: 'AffinitySans')),
                              selected: _imp.intensita == v,
                              showCheckmark: false,
                              selectedColor: const Color(0xFFFF6FA8),
                              backgroundColor: const Color(0xFF221C45),
                              labelStyle: TextStyle(color: _imp.intensita == v ? const Color(0xFF2A0F1F) : kTesto),
                              onSelected: (_) => setState(() => _imp.intensita = v),
                            ),
                        ]),
                        const SizedBox(height: 8),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (final (v, t) in const [
                            ('confessioni', 'Confessioni'),
                            ('comiche', 'Sfide comiche'),
                            ('imbarazzo', 'Imbarazzo'),
                            ('provocazione', 'Provocazione'),
                            ('contatto', 'Contatto fisico'),
                          ])
                            FilterChip(
                              label: Text(t, style: const TextStyle(fontFamily: 'AffinitySans')),
                              selected: _imp.categorie.contains(v),
                              showCheckmark: false,
                              selectedColor: const Color(0x66FF6FA8),
                              backgroundColor: const Color(0xFF221C45),
                              labelStyle: const TextStyle(color: kTesto, fontSize: 13),
                              onSelected: (s) => setState(() => s ? _imp.categorie.add(v) : _imp.categorie.remove(v)),
                            ),
                        ]),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: 18),
              Pannello(child: Row(children: [
                const Icon(Icons.route_outlined, color: kCiano, size: 25),
                const SizedBox(width: 10),
                Expanded(child: Text('${_nomi.length} giocatori · ${_imp.round.length} round · ${_imp.secondi}s per turno',
                    style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700))),
              ])),
              const SizedBox(height: 12),
              PulsanteOro('Inizia la serata', onTap: _inizia),
            ]),
          ),
        ),
      );
}

// ================================================================ la serata (sequenza dei round)

class _SezioneParty extends StatelessWidget {
  final String titolo;
  final Emblema emblema;
  final List<Widget> children;
  const _SezioneParty({required this.titolo,required this.emblema,required this.children});
  @override
  Widget build(BuildContext context) => Container(
    margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.fromLTRB(14,12,14,14),
    decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),border:Border.all(color:kBordoOro),
      gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF242744),Color(0xFF13162E),Color(0xFF211934)])),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[SigilloStellare(emblema,kOroChiaro,29),const SizedBox(width:9),
        Expanded(child:Text(titolo,style:serif(21,color:kOroChiaro)))]),
      const SizedBox(height:10),...children]));
}

class _CartaRitmo extends StatelessWidget {
  final String nome,arte;
  final IconData icona;
  final Color colore;
  final bool scelto;
  final VoidCallback tocca;
  const _CartaRitmo({required this.nome,required this.arte,required this.icona,required this.colore,required this.scelto,required this.tocca});
  @override
  Widget build(BuildContext context) => Semantics(button:true,selected:scelto,
    child:Material(color:kInchiostro,clipBehavior:Clip.antiAlias,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13),side:BorderSide(color:scelto?colore:kBordoOro,width:scelto?2:1)),
      borderOnForeground:true,
      child:InkWell(onTap:tocca,child:Stack(children:[
        Positioned.fill(child:Image.asset(kImgArte(arte),fit:BoxFit.cover)),
        const Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(
          begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0x18141632),Color(0xFF131329)])))),
        Padding(padding:const EdgeInsets.fromLTRB(5,8,5,8),child:Column(children:[
          Align(alignment:Alignment.centerRight,child:Icon(scelto?Icons.check_circle:Icons.circle_outlined,
            color:scelto?colore:kSmorto,size:14)),const SizedBox(height:14),
          IconaAffinity(icona,colore:colore,lato:27),const SizedBox(height:5),
          FittedBox(fit:BoxFit.scaleDown,child:Text(nome,maxLines:1,style:const TextStyle(color:kTesto,fontSize:14,fontWeight:FontWeight.w700))),
        ])),
      ]))));
}

class _SceltaRound extends StatelessWidget {
  final String nome;
  final IconData icona;
  final bool scelto,bloccato;
  final VoidCallback tocca;
  const _SceltaRound({required this.nome,required this.icona,required this.scelto,required this.bloccato,required this.tocca});
  @override
  Widget build(BuildContext context) => Semantics(button:true,selected:scelto,enabled:!bloccato,
    child:Material(color:scelto?const Color(0xFF29354B):const Color(0xFF17182C),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(11),side:BorderSide(color:scelto?kBordoOro:const Color(0xFF49445B))),
      child:InkWell(onTap:bloccato?null:tocca,child:Padding(padding:const EdgeInsets.symmetric(vertical:11,horizontal:6),
        child:Row(children:[Icon(icona,color:scelto?kOroChiaro:kSmorto,size:16),const SizedBox(width:4),
          Expanded(child:Text(nome,style:TextStyle(fontSize:13,color:scelto?kTesto:kSmorto))),
          Icon(bloccato?Icons.lock_outline:scelto?Icons.check_rounded:Icons.add_rounded,size:14,color:scelto?kCiano:kSmorto)])))));
}

class _Serata extends StatefulWidget {
  final Gioco gioco;
  final ImpostazioniParty imp;
  const _Serata({required this.gioco, required this.imp});
  @override
  State<_Serata> createState() => _SerataState();
}

class _SerataState extends State<_Serata> {
  int _round = 0;
  bool _presentazione = true, _classifica = false;
  final _rnd = math.Random();

  ImpostazioniParty get imp => widget.imp;
  String get _tipo => imp.round[_round];

  Enigma _enigma({double extra = 0}) {
    var e = widget.gioco.enigmaPerTe(spostamento: imp.difficolta + extra);
    for (var i = 0; i < 10 && e.parola.contains(' '); i++) {
      e = widget.gioco.enigmaPerTe(spostamento: imp.difficolta + extra);
    }
    return e;
  }

  void _fineRound() => setState(() => _classifica = true);

  void _prossimo() {
    if (_round + 1 >= imp.round.length) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => _Podio(gioco: widget.gioco, imp: imp)));
      return;
    }
    setState(() {
      _round++;
      _presentazione = true;
      _classifica = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget corpo;
    if (_presentazione) {
      final p = presentazioni[_tipo]!;
      corpo = _Annuncio(
        sopra: 'ROUND ${_round + 1} DI ${imp.round.length}',
        titolo: p.$1,
        testo: p.$2,
        pulsante: 'Via!',
        banner: _tipo == 'classic' ? 'classica' : _tipo,
        onTap: () => setState(() => _presentazione = false),
      );
    } else if (_classifica) {
      corpo = _Classifica(imp: imp, ultimo: _round + 1 >= imp.round.length, onAvanti: _prossimo);
    } else {
      corpo = switch (_tipo) {
        'telepatia' => _RoundTelepatia(key: ValueKey('t$_round'), gioco: widget.gioco, imp: imp, onFine: _fineRound, rnd: _rnd),
        'bomba' => _RoundBomba(key: ValueKey('b$_round'), gioco: widget.gioco, imp: imp, enigma: _enigma(), onFine: _fineRound, rnd: _rnd),
        'impostore' => _RoundImpostore(key: ValueKey('i$_round'), gioco: widget.gioco, imp: imp, enigma: _enigma(extra: -100), onFine: _fineRound, rnd: _rnd),
        'caos' => _RoundClassic(key: ValueKey('c$_round'), gioco: widget.gioco, imp: imp, enigma: _enigma(), onFine: _fineRound, caos: true, rnd: _rnd, nuovo: _enigma),
        'finale' => _RoundClassic(key: ValueKey('f$_round'), gioco: widget.gioco, imp: imp, enigma: _enigma(extra: 120), onFine: _fineRound, finale: true, rnd: _rnd, nuovo: _enigma),
        _ => _RoundClassic(key: ValueKey('k$_round'), gioco: widget.gioco, imp: imp, enigma: _enigma(), onFine: _fineRound, rnd: _rnd, nuovo: _enigma),
      };
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (fatto, _) async {
        if (fatto) return;
        final esci = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: const Color(0xFF1C1838),
            title: Text('Chiudere la serata?', style: serif(20)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Continua', style: TextStyle(color: kSmorto))),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Chiudi', style: TextStyle(color: kOroChiaro))),
            ],
          ),
        );
        if (esci == true && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(body: Cosmo(scena: 'lanterne', 
        accento: switch (_tipo) {
          'telepatia' => const Color(0xFF9562FF), 'bomba' => const Color(0xFFFF7438),
          'impostore' => const Color(0xFFDC385E), 'caos' => const Color(0xFFB660EA),
          'finale' => kOro, _ => kCiano,
        },
        child: SafeArea(child: corpo))),
    );
  }
}

// ================================================================ pezzi comuni

class _Annuncio extends StatelessWidget {
  final String sopra, titolo, testo, pulsante;
  final VoidCallback onTap;
  final Widget? extra;
  /// Banner del round (pacchetto Studio): sta in cima al riquadro, sotto la conduttrice.
  final String? banner;
  const _Annuncio(
      {required this.sopra, required this.titolo, required this.testo, required this.pulsante, required this.onTap, this.extra, this.banner});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Pannello(
            raggio: 24,
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(alignment: Alignment.bottomCenter, children: [
                if (banner != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 34),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset('assets/studio/banner/$banner.webp', height: 86, width: double.infinity, fit: BoxFit.cover),
                    ),
                  ),
                Image.asset(kImgPersonaggio('aehtra', 'base'), height: 120),
              ]),
              const SizedBox(height: 8),
              Text(sopra, style: const TextStyle(color: kSmorto, letterSpacing: 2, fontSize: 11)),
              const SizedBox(height: 4),
              Text(titolo, textAlign: TextAlign.center, style: serif(28)),
              const SizedBox(height: 10),
              Text('«$testo»',
                  textAlign: TextAlign.center, style: const TextStyle(color: kTesto, fontSize: 16, fontStyle: FontStyle.italic, height: 1.4)),
              if (extra != null) ...[const SizedBox(height: 12), extra!],
              const SizedBox(height: 18),
              PulsanteOro(pulsante, onTap: onTap),
            ]),
          ),
        ),
      );
}

/// «Passa il telefono a …»: nasconde quello che non deve vedere chi prende il telefono.
class _Passa extends StatelessWidget {
  final GiocatoreParty a;
  final String? nota;
  final VoidCallback onPronto;
  const _Passa({required this.a, required this.onPronto, this.nota});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('PASSA IL TELEFONO A', style: TextStyle(color: kSmorto, letterSpacing: 2, fontSize: 12)),
            const SizedBox(height: 14),
            AvatarCornice(cornice: 'nessuna', ritratto: a.ritratto, dimensione: 110),
            const SizedBox(height: 10),
            Text(a.nome, style: serif(32)),
            if (nota != null) ...[
              const SizedBox(height: 8),
              Text(nota!, textAlign: TextAlign.center, style: const TextStyle(color: kSmorto, height: 1.35)),
            ],
            const SizedBox(height: 22),
            PulsanteOro('Sono ${a.nome}, vai', onTap: onPronto),
          ]),
        ),
      );
}

/// Barra del tempo del turno (si ferma da sola allo scadere).
class _Tempo extends StatefulWidget {
  final int secondi;
  final VoidCallback onScaduto;
  final bool nascosto;
  const _Tempo({super.key, required this.secondi, required this.onScaduto, this.nascosto = false});
  @override
  State<_Tempo> createState() => _TempoState();
}

class _TempoState extends State<_Tempo> {
  late int _resta = widget.secondi;
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _resta--);
      if (_resta <= 3 && _resta > 0) Effetti.vibra(1);
      if (_resta <= 0) {
        t.cancel();
        widget.onScaduto();
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.nascosto
      ? const Text('💣 tic… tac…', style: TextStyle(color: Color(0xFFFF9B9B), fontSize: 18, fontWeight: FontWeight.w800))
      : Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                  value: (_resta / widget.secondi).clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: _resta <= 5 ? const Color(0xFFFF7A7A) : kOro,
                  backgroundColor: const Color(0x33FFFFFF)),
            ),
          ),
          const SizedBox(width: 10),
          Text('${math.max(0, _resta)} s', style: TextStyle(color: _resta <= 5 ? const Color(0xFFFF7A7A) : kOroChiaro, fontWeight: FontWeight.w800)),
        ]);
}

/// Casella di testo + tastiera del gioco.
class _Scrivi extends StatefulWidget {
  final String suggerimento;
  final void Function(String parola) onInvio;
  const _Scrivi({required this.suggerimento, required this.onInvio});
  @override
  State<_Scrivi> createState() => _ScriviState();
}

class _ScriviState extends State<_Scrivi> {
  String _t = '';
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          height: 50,
          width: double.infinity,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
              color: const Color(0xFF110E26), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFF8A7049))),
          child: Text(_t.isEmpty ? widget.suggerimento : _t, style: TextStyle(color: _t.isEmpty ? const Color(0xFF8D86AB) : kTesto, fontSize: 18)),
        ),
        const SizedBox(height: 8),
        Tastiera(
          onLettera: (l) => setState(() {
            if (_t.length < 24) _t += l;
          }),
          onCancella: () => setState(() {
            if (_t.isNotEmpty) _t = _t.substring(0, _t.length - 1);
          }),
          onInvio: () {
            final w = _t.trim();
            if (w.isEmpty) return;
            setState(() => _t = '');
            widget.onInvio(w);
          },
        ),
      ]);
}

/// Penitenza di After Dark: verità o obbligo per chi va peggio (si può sempre passare).
Future<void> penitenza(BuildContext context, ImpostazioniParty imp, GiocatoreParty g, math.Random rnd) async {
  if (!imp.afterDark) return;
  if (g.scudo) {
    g.scudo = false;
    return;
  }
  final verita = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF2A1430),
      title: Text('${g.nome}: verità o obbligo?', style: serif(20, color: const Color(0xFFFFB3D1))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Verità', style: TextStyle(color: Color(0xFFFFB3D1), fontSize: 16))),
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Obbligo', style: TextStyle(color: Color(0xFFFFB3D1), fontSize: 16))),
      ],
    ),
  );
  if (verita == null || !context.mounted) return;
  final mazzo = carteAfterDark.where((c) => c.verita == verita && c.intensita <= imp.intensita && imp.categorie.contains(c.categoria)).toList();
  if (mazzo.isEmpty) return;
  final carta = mazzo[rnd.nextInt(mazzo.length)];
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF2A1430),
      title: Text(verita ? 'Verità' : 'Obbligo', style: serif(22, color: const Color(0xFFFFB3D1))),
      content: Text(carta.testo, style: const TextStyle(color: kTesto, fontSize: 17, height: 1.4)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Passo', style: TextStyle(color: kSmorto))),
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Fatto!', style: TextStyle(color: Color(0xFFFFB3D1), fontSize: 16))),
      ],
    ),
  );
}

// ================================================================ Classic / Caos totale / Gran finale

class _RoundClassic extends StatefulWidget {
  final Gioco gioco;
  final ImpostazioniParty imp;
  final Enigma enigma;
  final VoidCallback onFine;
  final bool caos, finale;
  final math.Random rnd;
  final Enigma Function() nuovo;
  const _RoundClassic(
      {super.key,
      required this.gioco,
      required this.imp,
      required this.enigma,
      required this.onFine,
      required this.rnd,
      required this.nuovo,
      this.caos = false,
      this.finale = false});
  @override
  State<_RoundClassic> createState() => _RoundClassicState();
}

class _RoundClassicState extends State<_RoundClassic> {
  late Enigma _e = widget.enigma;
  int _turno = 0, _giro = 0, _chiave = 0;
  bool _passa = true, _finito = false, _invertito = false, _bonus75 = false;
  EventoCaos _evento = EventoCaos.nessuno;
  final List<(String, String, double)> _risposte = [];
  String? _esito;

  List<GiocatoreParty> get _g => widget.imp.giocatori;
  GiocatoreParty get _chi => _g[_turno];
  int get _indizi => math.min(_e.indizi.length, 1 + _giro);

  void _nuovoTurno() {
    _evento = widget.caos ? EventoCaos.values[widget.rnd.nextInt(EventoCaos.values.length)] : EventoCaos.nessuno;
    if (_evento == EventoCaos.invertito) _invertito = !_invertito;
    if (_evento == EventoCaos.scudo) _chi.scudo = true;
    if (_evento == EventoCaos.cambioEnigma) {
      _e = widget.nuovo();
      _risposte.clear();
      _giro = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _nuovoTurno();
  }

  int get _secondi => _evento == EventoCaos.tempoDimezzato ? math.max(5, widget.imp.secondi ~/ 2) : widget.imp.secondi;

  bool _valutando = false;
  Future<void> _risposta(String? parola) async {
    if (_finito || _passa || _valutando) return;
    _valutando = true;
    final a = parola == null ? null : await widget.gioco.valutaEnigma(_e, parola);
    _valutando = false;
    if (!mounted || _finito || _passa) return;
    final pct = a?.percentuale ?? 0;
    var punti = (pct / 10).round();
    String esito;
    if (parola == null) {
      esito = 'Tempo scaduto!';
      punti = 0;
    } else if (a?.percentuale == null) {
      esito = 'Non conosco «$parola»';
      punti = 0;
    } else {
      esito = '«${a!.parola}» · ${formattaPct(pct)}';
      _chi.segna(a.parola, pct);
      _risposte.insert(0, (_chi.nome, a.parola, pct));
    }
    final primo = ([..._g]..sort((x, y) => y.punti.compareTo(x.punti))).first;
    switch (_evento) {
      case EventoCaos.doppio:
        punti *= 2;
      case EventoCaos.jackpot when pct >= 70:
        punti += 150;
      case EventoCaos.soglia when pct < 50:
        punti = 0;
      case EventoCaos.ruba when pct >= 60 && primo != _chi:
        primo.punti -= 30;
        punti += 30;
      case EventoCaos.rimonta when _g.every((x) => x.punti >= _chi.punti):
        punti *= 3;
      case EventoCaos.sfida when primo != _chi:
        if (pct >= primo.migliorePct) {
          punti += 50;
        } else {
          primo.punti += 50;
        }
      default:
        break;
    }
    if (widget.finale) {
      punti *= 2;
      if (pct >= 75 && !_bonus75) {
        _bonus75 = true;
        punti += 200;
        esito += ' · bonus 200!';
      }
    }
    final risolto = a?.esatta == true;
    if (risolto) {
      punti += widget.finale ? 300 : 100;
      esito = '${_chi.nome} ha trovato «${_e.parola}»! +${widget.finale ? 300 : 100}';
      Effetti.suono('trovata');
      Effetti.vibra(3);
    } else if (pct >= 60) {
      Effetti.suono('vicino');
    }
    _chi.punti += punti;
    setState(() {
      _esito = '$esito  (+$punti)';
      if (risolto) _finito = true;
    });
    if (risolto) return;
    // giro successivo
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() {
      final passo = _invertito ? -1 : 1;
      _turno = (_turno + passo) % _g.length;
      if (_turno < 0) _turno += _g.length;
      if (_turno == 0) _giro++;
      if (_giro >= (widget.finale ? 6 : 5)) {
        _finito = true;
        _esito = 'Nessuno l\'ha trovata: era «${_e.parola}»';
        return;
      }
      _esito = null;
      _passa = true;
      _chiave++;
      _nuovoTurno();
    });
  }

  Future<void> _chiudi() async {
    if (widget.imp.afterDark) {
      final ultimo = ([..._g]..sort((x, y) => x.migliorePct.compareTo(y.migliorePct))).first;
      if (ultimo.migliorePct < 60) await penitenza(context, widget.imp, ultimo, widget.rnd);
    }
    widget.onFine();
  }

  @override
  Widget build(BuildContext context) {
    if (_finito) {
      return _Annuncio(
          sopra: widget.finale ? 'GRAN FINALE' : (widget.caos ? 'CAOS TOTALE' : 'CLASSIC'),
          titolo: _e.parola.toUpperCase(),
          testo: _esito ?? '',
          pulsante: 'Classifica',
          onTap: _chiudi);
    }
    if (_passa) {
      final ev = descrizioneCaos[_evento]!;
      return _Passa(
        a: _chi,
        nota: widget.caos ? '⚡ ${ev.$1}: ${ev.$2}' : null,
        onPronto: () => setState(() => _passa = false),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Column(children: [
        Row(children: [
          Text(widget.finale ? 'GRAN FINALE' : widget.caos ? 'CAOS' : 'CLASSIC', style: serif(17, color: kOro)),
          const Spacer(),
          Text('Tocca a ${_chi.nome}', style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700)),
        ]),
        if (widget.caos && _evento != EventoCaos.nessuno)
          Text('⚡ ${descrizioneCaos[_evento]!.$1}', style: const TextStyle(color: Color(0xFFFFC46B), fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        _Tempo(key: ValueKey(_chiave), secondi: _secondi, onScaduto: () => _risposta(null)),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(children: [
            for (var i = 0; i < _indizi; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${i + 1}. ${_e.indizi[i]}', style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.3)),
              ),
            if (_esito != null) Text(_esito!, style: const TextStyle(color: kCiano, fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            for (final r in _risposte.take(8))
              Text('${r.$1}: ${r.$2} · ${formattaPct(r.$3)}', style: const TextStyle(color: kSmorto, fontSize: 13.5)),
          ]),
        ),
        _Scrivi(suggerimento: 'La tua parola…', onInvio: (w) => _risposta(w)),
      ]),
    );
  }
}

// ================================================================ Telepatia

class _RoundTelepatia extends StatefulWidget {
  final Gioco gioco;
  final ImpostazioniParty imp;
  final VoidCallback onFine;
  final math.Random rnd;
  const _RoundTelepatia({super.key, required this.gioco, required this.imp, required this.onFine, required this.rnd});
  @override
  State<_RoundTelepatia> createState() => _RoundTelepatiaState();
}

class _RoundTelepatiaState extends State<_RoundTelepatia> {
  late final String _tema;
  final Map<GiocatoreParty, String> _risposte = {};
  int _turno = 0;
  bool _passa = true;
  String? _errore;
  Map<GiocatoreParty, int>? _punti;

  List<GiocatoreParty> get _g => widget.imp.giocatori;

  @override
  void initState() {
    super.initState();
    final temi = [...temiTelepatia, if (widget.imp.afterDark) ...temiAfterDark];
    _tema = temi[widget.rnd.nextInt(temi.length)];
  }

  bool _valutando = false;
  Future<void> _risposta(String w) async {
    if (_passa || _valutando) return;
    final p = normalizza(w);
    if (!widget.gioco.sasd.conosce(p)) {
      setState(() => _errore = 'Non conosco «$p»: prova un’altra parola');
      return;
    }
    _valutando = true;
    final g = widget.gioco;
    final punti = <GiocatoreParty, double>{};
    for (final precedente in _risposte.entries) {
      final a = await g.valutaEnigma(g.perParola(precedente.value), p);
      if (!mounted) return;
      if (a.percentuale == null) {
        setState(() { _valutando = false; _errore = 'Confronto non disponibile. Riprova tra poco.'; });
        return;
      }
      punti[precedente.key] = a.percentuale!;
    }
    final attuale = _g[_turno];
    _somme[attuale] = 0;
    for (final voce in punti.entries) {
      _somme[attuale] = _somme[attuale]! + voce.value;
      _somme[voce.key] = _somme[voce.key]! + voce.value;
    }
    _valutando = false;
    _risposte[_g[_turno]] = p;
    setState(() {
      _errore = null;
      _turno++;
      _passa = true;
      if (_turno >= _g.length) _calcola();
    });
  }

  final _somme = <GiocatoreParty, double>{};
  void _calcola() {
    _punti = {};
    for (final a in _g) {
      final p = (_somme[a]! / (_g.length - 1)).round();
      final identiche = _g.where((b) => b != a && _risposte[b] == _risposte[a]).length;
      _punti![a] = p + identiche * 50;
      a.punti += _punti![a]!;
      a.telepatia += _punti![a]!;
    }
  }

  Future<void> _chiudi() async {
    final ultimo = _punti!.entries.reduce((x, y) => x.value <= y.value ? x : y).key;
    await penitenza(context, widget.imp, ultimo, widget.rnd);
    widget.onFine();
  }

  @override
  Widget build(BuildContext context) {
    if (_punti != null) {
      final ord = _punti!.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return _Annuncio(
        sopra: 'TELEPATIA',
        titolo: 'Le vostre menti…',
        testo: _tema,
        pulsante: 'Classifica',
        onTap: _chiudi,
        extra: Column(children: [
          for (final e in ord)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text('${e.key.nome}: ${_risposte[e.key]}', style: const TextStyle(color: kTesto, fontSize: 15.5))),
                Text('+${e.value}', style: const TextStyle(color: kOro, fontWeight: FontWeight.w800)),
              ]),
            ),
        ]),
      );
    }
    if (_passa) {
      return _Passa(a: _g[_turno], nota: 'Gli altri non guardano: la tua parola è segreta.', onPronto: () => setState(() => _passa = false));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Column(children: [
        Text('TELEPATIA', style: serif(17, color: kOro)),
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: Text(_tema, textAlign: TextAlign.center, style: serif(24, color: kOroTitolo)),
          ),
        ),
        if (_errore != null) Text(_errore!, style: const TextStyle(color: kArancio)),
        _Scrivi(suggerimento: 'La prima parola che pensi…', onInvio: _risposta),
      ]),
    );
  }
}

// ================================================================ Bomba

class _RoundBomba extends StatefulWidget {
  final Gioco gioco;
  final ImpostazioniParty imp;
  final Enigma enigma;
  final VoidCallback onFine;
  final math.Random rnd;
  const _RoundBomba({super.key, required this.gioco, required this.imp, required this.enigma, required this.onFine, required this.rnd});
  @override
  State<_RoundBomba> createState() => _RoundBombaState();
}

class _RoundBombaState extends State<_RoundBomba> {
  static const _soglie = [40, 50, 65, 75, 85, 90];
  int _turno = 0, _passaggi = 0, _bombe = 0, _chiave = 0;
  bool _passa = true, _esplosa = false;
  late int _miccia;
  String? _esito;

  List<GiocatoreParty> get _g => widget.imp.giocatori;
  int get _soglia => _soglie[math.min(_passaggi, _soglie.length - 1)];

  @override
  void initState() {
    super.initState();
    _turno = widget.rnd.nextInt(_g.length);
    _miccia = 25 + widget.rnd.nextInt(30);
  }

  bool _valutando = false;
  Future<void> _risposta(String w) async {
    if (_esplosa || _passa || _valutando) return;
    _valutando = true;
    final a = await widget.gioco.valutaEnigma(widget.enigma, w);
    _valutando = false;
    if (!mounted || _esplosa || _passa) return;
    final pct = a.percentuale ?? 0;
    if (a.percentuale != null) _g[_turno].segna(a.parola, pct);
    if (pct >= _soglia || a.esatta) {
      Effetti.suono('vicino');
      _g[_turno].punti += 20;
      setState(() {
        _esito = '«${a.parola}» ${formattaPct(pct)}: la bomba passa!';
        _passaggi++;
        _turno = (_turno + 1) % _g.length;
        _passa = true;
      });
    } else {
      Effetti.vibra(1);
      setState(() => _esito = a.percentuale == null ? 'Non conosco «$w»' : '«${a.parola}» ${formattaPct(pct)}: serve almeno $_soglia%');
    }
  }

  Future<void> _esplodi() async {
    if (_esplosa) return;
    Effetti.vibra(3);
    Effetti.suono('persa');
    final chi = _g[_turno];
    if (!chi.scudo) chi.punti -= 50;
    chi.bombe++;
    setState(() {
      _esplosa = true;
      _esito = '💥 BOOM! La bomba è esplosa in mano a ${chi.nome}${chi.scudo ? ' (lo scudo lo salva)' : ' · −50'}';
    });
    await penitenza(context, widget.imp, chi, widget.rnd);
  }

  void _avanti() {
    _bombe++;
    if (_bombe >= 3) {
      widget.onFine();
      return;
    }
    setState(() {
      _esplosa = false;
      _passaggi = 0;
      _miccia = 25 + widget.rnd.nextInt(30);
      _esito = null;
      _passa = true;
      _chiave++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_esplosa) {
      return _Annuncio(
          sopra: 'BOMBA ${_bombe + 1} DI 3',
          titolo: '💥',
          testo: '${_esito ?? ''}\nLa parola era «${widget.enigma.parola}».',
          pulsante: _bombe >= 2 ? 'Classifica' : 'Nuova bomba',
          onTap: _avanti);
    }
    return Stack(children: [
      // la miccia brucia anche mentre il telefono passa di mano
      Positioned(
          left: 0, right: 0, top: 0, child: Center(child: _Tempo(key: ValueKey('m$_chiave'), secondi: _miccia, nascosto: true, onScaduto: _esplodi))),
      if (_passa)
        _Passa(a: _g[_turno], nota: _esito ?? 'Hai la bomba! Serve almeno $_soglia% per passarla.', onPronto: () => setState(() => _passa = false))
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 30, 12, 8),
          child: Column(children: [
            Text('💣 ${_g[_turno].nome} · serve $_soglia%', style: serif(19, color: const Color(0xFFFF9B9B))),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(children: [
                for (var i = 0; i < math.min(widget.enigma.indizi.length, 2 + _passaggi ~/ 2); i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('${i + 1}. ${widget.enigma.indizi[i]}', style: const TextStyle(color: kTesto, fontSize: 15.5, height: 1.3)),
                  ),
                if (_esito != null) Text(_esito!, style: const TextStyle(color: kCiano, fontWeight: FontWeight.w700)),
              ]),
            ),
            _Scrivi(suggerimento: 'Veloce!', onInvio: _risposta),
          ]),
        ),
    ]);
  }
}

// ================================================================ Impostore

class _RoundImpostore extends StatefulWidget {
  final Gioco gioco;
  final ImpostazioniParty imp;
  final Enigma enigma;
  final VoidCallback onFine;
  final math.Random rnd;
  const _RoundImpostore({super.key, required this.gioco, required this.imp, required this.enigma, required this.onFine, required this.rnd});
  @override
  State<_RoundImpostore> createState() => _RoundImpostoreState();
}

enum _FaseImp { mostra, associa, vota, rivela, indovina, fine }

class _RoundImpostoreState extends State<_RoundImpostore> {
  late final GiocatoreParty _impostore = widget.imp.giocatori[widget.rnd.nextInt(widget.imp.giocatori.length)];
  _FaseImp _fase = _FaseImp.mostra;
  int _turno = 0;
  bool _passa = true, _visto = false;
  final Map<GiocatoreParty, String> _assoc = {};
  final Map<GiocatoreParty, int> _voti = {};
  String? _errore, _esito;

  List<GiocatoreParty> get _g => widget.imp.giocatori;
  String get _parola => widget.enigma.parola;

  void _avanti() {
    setState(() {
      _turno++;
      _passa = true;
      _visto = false;
      _errore = null;
      if (_turno >= _g.length) {
        _turno = 0;
        _fase = switch (_fase) { _FaseImp.mostra => _FaseImp.associa, _FaseImp.associa => _FaseImp.vota, _ => _FaseImp.rivela };
        if (_fase == _FaseImp.rivela) _rivela();
      }
    });
  }

  void _associa(String w) {
    final p = normalizza(w);
    if (!widget.gioco.sasd.conosce(p)) {
      setState(() => _errore = 'Non conosco «$p»');
      return;
    }
    if (!AehtraGioco.nonSvela(p, _parola, widget.enigma.forme)) {
      setState(() => _errore = 'Non puoi dire la parola!');
      return;
    }
    _assoc[_g[_turno]] = p;
    _avanti();
  }

  void _vota(GiocatoreParty v) {
    _voti[v] = (_voti[v] ?? 0) + 1;
    _avanti();
  }

  bool _preso = false;
  void _rivela() {
    final max = _voti.values.fold<int>(0, math.max);
    final piuVotati = [for (final e in _voti.entries) if (e.value == max) e.key];
    _preso = piuVotati.length == 1 && piuVotati.first == _impostore;
    if (_preso) {
      for (final x in _g) {
        if (x != _impostore) x.punti += 50;
      }
      _esito = 'Preso! ${_impostore.nome} era l\'impostore. Ora può salvarsi indovinando la parola.';
    } else {
      _impostore.punti += 100;
      _esito = 'L\'impostore era ${_impostore.nome} e l\'ha fatta franca! +100';
    }
  }

  void _indovina(String w) {
    final a = widget.gioco.sasd.valuta(widget.enigma, w);
    if (a.esatta) {
      _impostore.punti += 100;
      _esito = '${_impostore.nome} ha indovinato «$_parola»: +100!';
    } else {
      _esito = '«${a.parola}» non è la parola: era «$_parola».';
    }
    setState(() => _fase = _FaseImp.fine);
  }

  Future<void> _chiudi() async {
    if (_preso) await penitenza(context, widget.imp, _impostore, widget.rnd);
    widget.onFine();
  }

  Widget _elencoAssociazioni() => Column(children: [
        for (final e in _assoc.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text('${e.key.nome}: ${e.value}', style: const TextStyle(color: kTesto, fontSize: 16)),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final chi = _g[_turno];
    switch (_fase) {
      case _FaseImp.rivela:
        return _Annuncio(
          sopra: 'IMPOSTORE',
          titolo: _preso ? 'Scoperto!' : 'Fatta franca!',
          testo: _esito!,
          pulsante: _preso ? 'Passa il telefono all\'impostore' : 'Classifica',
          onTap: () => _preso ? setState(() => _fase = _FaseImp.indovina) : widget.onFine(),
        );
      case _FaseImp.indovina:
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Text('${_impostore.nome}, qual era la parola?', style: serif(21)),
            const SizedBox(height: 10),
            Expanded(child: SingleChildScrollView(child: _elencoAssociazioni())),
            _Scrivi(suggerimento: 'La parola segreta…', onInvio: _indovina),
          ]),
        );
      case _FaseImp.fine:
        return _Annuncio(sopra: 'IMPOSTORE', titolo: _parola.toUpperCase(), testo: _esito!, pulsante: 'Classifica', onTap: _chiudi);
      default:
        break;
    }
    if (_passa) {
      return _Passa(
        a: chi,
        nota: switch (_fase) {
          _FaseImp.mostra => 'Guarda il tuo ruolo senza farlo vedere.',
          _FaseImp.associa => 'Scrivi un\'associazione con la parola.',
          _ => 'Vota in segreto chi è l\'impostore.',
        },
        onPronto: () => setState(() => _passa = false),
      );
    }
    switch (_fase) {
      case _FaseImp.mostra:
        final imp = chi == _impostore;
        return _Annuncio(
          sopra: 'IL TUO RUOLO',
          titolo: _visto ? (imp ? 'Sei l\'impostore' : _parola.toUpperCase()) : 'Tocca per vedere',
          testo: _visto
              ? (imp ? 'Non conosci la parola: ascolta gli altri e fingi.' : 'Questa è la parola. Non farti scoprire dall\'impostore.')
              : 'Assicurati che nessuno guardi.',
          pulsante: _visto ? 'Fatto, passa avanti' : 'Mostra',
          onTap: () => _visto ? _avanti() : setState(() => _visto = true),
        );
      case _FaseImp.associa:
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Text('${chi.nome}, la tua associazione', style: serif(20)),
            const SizedBox(height: 8),
            Expanded(child: SingleChildScrollView(child: _elencoAssociazioni())),
            if (_errore != null) Text(_errore!, style: const TextStyle(color: kArancio)),
            _Scrivi(suggerimento: 'Una parola…', onInvio: _associa),
          ]),
        );
      default:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text('${chi.nome}, chi è l\'impostore?', style: serif(21)),
            const SizedBox(height: 10),
            _elencoAssociazioni(),
            const SizedBox(height: 14),
            for (final x in _g)
              if (x != chi)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PulsanteOro(x.nome, altezza: 46, dimensione: 16, onTap: () => _vota(x)),
                ),
          ]),
        );
    }
  }
}

// ================================================================ classifica e podio

class _Classifica extends StatelessWidget {
  final ImpostazioniParty imp;
  final bool ultimo;
  final VoidCallback onAvanti;
  const _Classifica({required this.imp, required this.ultimo, required this.onAvanti});
  @override
  Widget build(BuildContext context) {
    final ord = [...imp.giocatori]..sort((a, b) => b.punti.compareTo(a.punti));
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Pannello(
          raggio: 22,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Classifica', style: serif(26)),
            const SizedBox(height: 10),
            for (var i = 0; i < ord.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(width: 30, child: Text('${i + 1}°', style: const TextStyle(color: kOroChiaro, fontWeight: FontWeight.w700))),
                  AvatarCornice(cornice: 'nessuna', ritratto: ord[i].ritratto, dimensione: 34),
                  const SizedBox(width: 10),
                  Expanded(child: Text(ord[i].nome, style: const TextStyle(color: kTesto, fontSize: 16))),
                  Text('${ord[i].punti}', style: serif(18, color: kOro)),
                ]),
              ),
            const SizedBox(height: 14),
            PulsanteOro(ultimo ? 'Il podio!' : 'Prossimo round', onTap: onAvanti),
          ]),
        ),
      ),
    );
  }
}

class _Podio extends StatelessWidget {
  final Gioco gioco;
  final ImpostazioniParty imp;
  const _Podio({required this.gioco, required this.imp});
  @override
  Widget build(BuildContext context) {
    final ord = [...imp.giocatori]..sort((a, b) => b.punti.compareTo(a.punti));
    final migliore = [...imp.giocatori]..sort((a, b) => b.migliorePct.compareTo(a.migliorePct));
    final telepate = [...imp.giocatori]..sort((a, b) => b.telepatia.compareTo(a.telepatia));
    final bombarolo = [...imp.giocatori]..sort((a, b) => b.bombe.compareTo(a.bombe));
    Effetti.suono('trovata');
    return Scaffold(
      body: Cosmo(scena: 'lanterne', 
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.all(18), children: [
            Text('🏆', textAlign: TextAlign.center, style: const TextStyle(fontSize: 60)),
            Text('Vince ${ord.first.nome}!', textAlign: TextAlign.center, style: serif(30)),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final (pos, h) in [(1, 90.0), (0, 130.0), (2, 70.0)])
                if (pos < ord.length)
                  Expanded(
                    child: Column(children: [
                      AvatarCornice(cornice: 'nessuna', ritratto: ord[pos].ritratto, dimensione: pos == 0 ? 74 : 56),
                      Text(ord[pos].nome, style: const TextStyle(color: kTesto, fontWeight: FontWeight.w700)),
                      Text('${ord[pos].punti}', style: const TextStyle(color: kOro)),
                      const SizedBox(height: 4),
                      Container(
                        height: h,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                          color: [const Color(0xFFE9C88D), const Color(0xFFC9CCE0), const Color(0xFFD09A6A)][pos].withValues(alpha: .35),
                          border: Border.all(color: kBordoOro),
                        ),
                        alignment: Alignment.center,
                        child: Text('${pos + 1}', style: serif(30)),
                      ),
                    ]),
                  ),
            ]),
            const SizedBox(height: 18),
            Pannello(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (migliore.first.migliore.isNotEmpty)
                  Text('✨ Miglior risposta: «${migliore.first.migliore}» di ${migliore.first.nome} (${formattaPct(migliore.first.migliorePct)})',
                      style: const TextStyle(color: kTesto, height: 1.5)),
                if (telepate.first.telepatia > 0) Text('🧠 Mente telepatica: ${telepate.first.nome}', style: const TextStyle(color: kTesto, height: 1.5)),
                if (bombarolo.first.bombe > 0) Text('💣 Calamita per bombe: ${bombarolo.first.nome}', style: const TextStyle(color: kTesto, height: 1.5)),
                for (var i = 0; i < ord.length; i++) Text('${i + 1}° ${ord[i].nome} · ${ord[i].punti} punti', style: const TextStyle(color: kSmorto, height: 1.5)),
              ]),
            ),
            const SizedBox(height: 16),
            PulsanteOro('Fine serata (+30 monete)', onTap: () async {
              await gioco.progressi.guadagna('party-fine', 30);
              if (context.mounted) Navigator.of(context).pop();
            }),
          ]),
        ),
      ),
    );
  }
}
