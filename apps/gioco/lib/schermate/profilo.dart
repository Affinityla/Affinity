import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import '../widget/collezione.dart';
import '../widget/qr_amico.dart';
import '../widget/cosmetici.dart';
import '../widget/effetto_vittoria.dart';
import '../servizi/premi.dart';
import 'admin.dart';
import 'club.dart' show clubSalvato;
import '../widget/stemma.dart';
import 'bacheca.dart';
import 'benvenuto.dart';
import 'negozio.dart';
import 'prova.dart';
import 'impostazioni.dart';
import 'costellazione_personale.dart';
import 'modalita.dart';

/// Il profilo: avatar con cornice, nome e titolo, livello con barra, statistiche,
/// medaglie, personaggi sbloccati e ultime parole trovate.
class SchermataProfilo extends StatefulWidget {
  final Gioco gioco;
  const SchermataProfilo({super.key, required this.gioco});
  @override
  State<SchermataProfilo> createState() => _SchermataProfiloState();
}

class _SchermataProfiloState extends State<SchermataProfilo> {
  Gioco get g => widget.gioco;
  Progressi get pr => g.progressi;
  int _scheda = 0;

  static const _medaglie = [
    [1, 'Prima parola'],
    [10, 'Dieci connessioni'],
    [25, 'Cercatore'],
    [50, 'Cinquanta parole'],
    [100, 'Cento parole'],
    [250, 'Mente cosmica'],
  ];

  void _alBenvenuto() => Navigator.of(context).pushAndRemoveUntil(rottaBenvenuto(g), (_) => false);

  /// Solo chi ha un account sceglie il nickname; l'ospite viene invitato a crearne uno.
  Future<void> _rinomina() async {
    if (!g.account.registrato) {
      _alBenvenuto();
      return;
    }
    final ctl = TextEditingController(text: g.account.nick);
    String? errore;
    var occupato = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, aggiorna) => AlertDialog(
          backgroundColor: const Color(0xFF1C1838),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBordoOro)),
          title: Text('Il tuo nickname', style: serif(20)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: ctl,
              maxLength: 16,
              autofocus: true,
              autocorrect: false,
              decoration: InputDecoration(
                prefixText: '@',
                helperText: 'Lettere minuscole, numeri, _ e .',
                filled: true,
                fillColor: const Color(0xFF110E26),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            if (errore != null) Text(errore!, style: const TextStyle(color: Color(0xFFFF9B9B), fontSize: 13)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
            SizedBox(
              width: 110,
              child: PulsanteOro(occupato ? '…' : 'Salva', altezza: 42, dimensione: 15, onTap: occupato
                  ? null
                  : () async {
                      aggiorna(() => occupato = true);
                      final e = await g.account.cambiaNick(ctl.text);
                      if (e == null) {
                        if (c.mounted) Navigator.pop(c, true);
                      } else {
                        aggiorna(() {
                          occupato = false;
                          errore = e;
                        });
                      }
                    }),
            ),
          ],
        ),
      ),
    );
    ctl.dispose();
    if (ok == true && mounted) setState(() {});
  }

  Future<void> _esci() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBordoOro)),
        title: Text('Esci dall\'account?', style: serif(20)),
        content: const Text('I tuoi progressi restano salvati sull\'account: li ritrovi quando rientri.',
            style: TextStyle(color: kSmorto)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Esci', style: TextStyle(color: kOro))),
        ],
      ),
    );
    if (si != true) return;
    await g.account.esci();
    if (mounted) _alBenvenuto();
  }

  /// Cancellazione dell'account (Apple la richiede): doppia conferma, poi tutto sparisce dal server.
  Future<void> _elimina() async {
    final scritto = TextEditingController();
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, aggiorna) => AlertDialog(
          backgroundColor: const Color(0xFF1C1838),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFFF8A8A))),
          title: Text('Eliminare l\'account?', style: serif(20)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
                'Account, progressi, monete, amici, club e classifiche vengono cancellati dal server per sempre. Non si può annullare. '
                'I backup notturni si cancellano da soli entro 7 giorni.',
                style: TextStyle(color: kSmorto, height: 1.35)),
            const SizedBox(height: 10),
            const Text('Per confermare scrivi ELIMINA:', style: TextStyle(color: kTesto)),
            TextField(
              controller: scritto,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(color: kTesto),
              onChanged: (_) => aggiorna(() {}),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
            TextButton(
              onPressed: scritto.text.trim().toUpperCase() == 'ELIMINA' ? () => Navigator.pop(c, true) : null,
              child: const Text('Elimina per sempre', style: TextStyle(color: Color(0xFFFF8A8A))),
            ),
          ],
        ),
      ),
    );
    scritto.dispose();
    if (si != true) return;
    final e = await g.account.eliminaAccount();
    if (!mounted) return;
    if (e != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e)));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Account eliminato.')));
    _alBenvenuto();
  }

  Future<void> _salvaOra() async {
    final ok = await g.account.salvaSulServer();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Progressi salvati sull\'account.' : 'Nessuna connessione: riprovo più tardi.'),
    ));
  }

  static String _quando(String? iso) {
    if (iso == null) return 'non ancora';
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return iso;
    String due(int n) => n.toString().padLeft(2, '0');
    return '${due(d.day)}/${due(d.month)}/${d.year} alle ${due(d.hour)}:${due(d.minute)}';
  }

  Widget _rigaAccount(IconData icona, String etichetta, String valore) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Icon(icona, color: kViola, size: 18),
          const SizedBox(width: 10),
          Text(etichetta, style: const TextStyle(color: kSmorto, fontSize: 13.5)),
          const Spacer(),
          Flexible(
            child: Text(valore,
                textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTesto, fontSize: 13.5)),
          ),
        ]),
      );

  Widget _account() {
    final a = g.account;
    if (!a.registrato) {
      return Pannello(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(children: [
            Icon(Icons.person_outline, color: kOro),
            SizedBox(width: 8),
            Text('Stai giocando come ospite', style: TextStyle(color: kTesto, fontSize: 15.5, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 6),
          const Text('Crea un account per scegliere il tuo nickname e non perdere i progressi. Quelli fatti finora passano all\'account.',
              style: TextStyle(color: kSmorto, fontSize: 13.5, height: 1.35)),
          const SizedBox(height: 12),
          PulsanteOro('Crea account o entra', altezza: 46, dimensione: 16, onTap: _alBenvenuto),
        ]),
      );
    }
    return Pannello(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _rigaAccount(Icons.alternate_email, 'Nickname', '@${a.nick}'),
        _rigaAccount(Icons.mail_outline, 'Email', a.email),
        _rigaAccount(Icons.qr_code_2, 'Codice giocatore', a.codice),
        if (a.codice.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              onPressed: () => mostraQrAmico(context, codice: a.codice, nick: a.nick),
              icon: const Icon(Icons.qr_code_2, color: kOroChiaro),
              label: const Text('Il mio QR per gli amici', style: TextStyle(color: kOroChiaro, fontSize: 15)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF8A7049)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        _rigaAccount(Icons.cloud_done_outlined, 'Ultimo salvataggio', _quando(a.ultimoSalvataggio)),
        if (a.admin) ...[
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataAdmin(gioco: g)));
                if (mounted) setState(() {});
              },
              child: Ink(
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(colors: [Color(0xFF3B2A78), Color(0xFF6A3FB0)]),
                  border: Border.all(color: kViola),
                ),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.admin_panel_settings_outlined, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Pannello admin', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: PulsanteOro('Salva ora', altezza: 44, dimensione: 15, onTap: _salvaOra)),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                side: const BorderSide(color: Color(0xFF8A7049)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _esci,
              child: const Text('Esci', style: TextStyle(color: kOroChiaro, fontSize: 15, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: _elimina,
            child: const Text('Elimina account', style: TextStyle(color: Color(0xFFFF8A8A), fontSize: 13.5)),
          ),
        ),
      ]),
    );
  }

  SfondoProfilo get _sfondoProfilo => sfondiProfilo.firstWhere((x) => x.id == pr.sfondoProfilo, orElse: () => sfondiProfilo.first);

  Widget _sezione(String t) => TitoloIllustrato(t, arte: 'atlante');


  @override
  Widget build(BuildContext context) {
    final trovate = pr.risolti.length;
    final statistiche = [
      ['Parole trovate', '$trovate', Icons.auto_awesome],
      ['Partite giocate', '${pr.partite}', Icons.sports_esports_outlined],
      ['Vittorie', '${pr.percentualeVittorie}%', Icons.emoji_events_outlined],
      ['Media tentativi', pr.mediaTentativi == 0 ? '—' : pr.mediaTentativi.toStringAsFixed(1).replaceAll('.', ','), Icons.ads_click],
      ['Al primo colpo', '${pr.perfetti}', Icons.bolt],
      ['Serie Daily', '${pr.serieDaily} · rec. ${pr.recordSerie}', Icons.local_fire_department_outlined],
    ];
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'passaporto',
        intensitaNebulosa: .38,
        accento: kViola,
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Profilo'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: kBordoOro),
                    color: kPannello,
                    image: DecorationImage(image: AssetImage(_sfondoProfilo.immagine), fit: BoxFit.cover, colorFilter: const ColorFilter.mode(Color(0xA3091226), BlendMode.srcATop)),
                  ),
                  child: Column(children: [
                    Row(children: [
                      AuraCosmetica(
                        aura: sceltaCosmetica(pr, 'aure'),
                        dimensione: 84,
                        child: Stack(clipBehavior: Clip.none, children: [
                          AvatarCornice(cornice: pr.cornice, ritratto: pr.ritratto, dimensione: 84, vivo: true),
                          // cornice con stemma (negozio del club)
                          if (clubSalvato(g) case final cl? when (cl['acquisti'] as List? ?? const []).contains('cornice_stemma'))
                            Positioned(
                                right: -6,
                                bottom: -6,
                                child: Stemma(dati: cl['stemma'] as Map?, dimensione: 34, animato: (cl['acquisti'] as List).contains('stemma_animato'))),
                        ]),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          GestureDetector(
                            onTap: _rinomina,
                            child: Row(children: [
                              Flexible(
                                  child: Text(g.account.registrato ? '@${g.account.nick}' : 'Ospite',
                                      overflow: TextOverflow.ellipsis, style: serif(24, spacing: .02))),
                              const SizedBox(width: 6),
                              Icon(g.account.registrato ? Icons.edit_outlined : Icons.person_add_alt, size: 16, color: kSmorto),
                            ]),
                          ),
                          if (pr.titolo.isNotEmpty) Text(pr.titolo, style: TextStyle(color: coloreTitolo(pr.titolo) ?? kCiano, fontSize: 13.5)),
                          const SizedBox(height: 2),
                          Row(children: [
                            Image.asset(kImgEmblema(pr.gradoIndice), width: 26, height: 26),
                            const SizedBox(width: 6),
                            Flexible(child: Text('${pr.grado} · Livello ${pr.livello}', style: const TextStyle(color: kOro, fontWeight: FontWeight.w600))),
                          ]),
                          if (pr.provaDisponibile)
                            GestureDetector(
                              onTap: () async {
                                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataProva(gioco: g)));
                                if (mounted) setState(() {});
                              },
                              child: Text('Prova per ${pr.prossimoGrado} disponibile ›',
                                  style: const TextStyle(color: kCiano, fontSize: 12.5, fontWeight: FontWeight.w700)),
                            )
                          else if (pr.prossimoGrado != null)
                            Text(
                                pr.livello >= pr.livelloProssimoGrado!
                                    ? 'Prova per ${pr.prossimoGrado}: riprovi domani'
                                    : 'Prova per ${pr.prossimoGrado} al livello ${pr.livelloProssimoGrado}',
                                style: const TextStyle(color: kSmorto, fontSize: 12)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: pr.progressoLivello,
                        minHeight: 9,
                        color: kCiano,
                        backgroundColor: const Color(0x22FFFFFF),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(children: [
                      Text('${pr.punti} XP', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                      const Spacer(),
                      Text('${pr.puntiAlProssimo} XP al livello ${pr.livello + 1}', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                    ]),
                    if (_scheda == 1) ...[
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _Capsula(figlio: Monete(pr.monete, dimensione: 16), etichetta: 'monete')),
                      const SizedBox(width: 8),
                      Expanded(child: _Capsula(figlio: Text('${pr.perfetti}', style: serif(18, spacing: 0)), etichetta: 'perfetti')),
                      const SizedBox(width: 8),
                      Expanded(child: _Capsula(figlio: Text('${pr.recordSerie}', style: serif(18, spacing: 0)), etichetta: 'record serie')),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: _Capsula(
                          figlio: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.confirmation_number_outlined, color: kCiano, size: 18),
                            const SizedBox(width: 6),
                            Text('${pr.gettoni}', style: serif(18, spacing: 0)),
                          ]),
                          etichetta: 'gettoni indizio')),
                      const SizedBox(width: 8),
                      Expanded(child: _Capsula(
                          figlio: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.shield_outlined, color: Color(0xFFFF9E40), size: 18),
                            const SizedBox(width: 6),
                            Text('${pr.scudi}', style: serif(18, spacing: 0)),
                          ]),
                          etichetta: 'scudi serie')),
                      const SizedBox(width: 8),
                      Expanded(child: _Capsula(
                          figlio: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.insights, color: kOro, size: 18),
                            const SizedBox(width: 6),
                            Text('${pr.livelloOnesto}', style: serif(18, spacing: 0)),
                          ]),
                          etichetta: 'abilità enigmi')),
                    ]),
                    ],
                  ]),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final (i, titolo, icona) in const [
                      (0, 'Panoramica', Icons.person_outline),
                      (1, 'Statistiche', Icons.insights_outlined),
                      (2, 'Collezione', Icons.auto_awesome_outlined),
                      (3, 'Account', Icons.manage_accounts_outlined),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(titolo, style: const TextStyle(fontFamily: 'AffinitySans')),
                          avatar: Icon(icona, size: 17, color: _scheda == i ? const Color(0xFF21132A) : kCiano),
                          selected: _scheda == i,
                          showCheckmark: false,
                          selectedColor: kOro,
                          backgroundColor: const Color(0xFF211B48),
                          labelStyle: TextStyle(color: _scheda == i ? const Color(0xFF21132A) : kTesto, fontWeight: FontWeight.w700),
                          onSelected: (_) => setState(() => _scheda = i),
                        ),
                      ),
                  ]),
                ),
                if (_scheda == 0) ...[
                const SizedBox(height: 10),
                Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kViola),
                      image: immagineNebulosa(),
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.auto_awesome, color: kCiano),
                      title: Text('Costellazione personale', style: serif(17, spacing: .02)),
                      subtitle: Text('${pr.risolti.length} stelle accese', style: const TextStyle(color: kTesto)),
                      trailing: const Icon(Icons.chevron_right, color: kOroChiaro),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CostellazionePersonale(gioco: g))),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  tileColor: const Color(0xFF1B1738),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFF3F3578))),
                  leading: const Icon(Icons.tune, color: kOro),
                  title: const Text('Suoni, musica, notte e notifiche', style: TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right, color: kOroChiaro),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataImpostazioni(gioco: g))),
                ),
                const SizedBox(height: 8),
                ListTile(
                  tileColor: const Color(0xFF1B1738),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFF3F3578))),
                  leading: const Icon(Icons.history, color: kOro),
                  title: const Text('Storico partite', style: TextStyle(color: kTesto, fontWeight: FontWeight.w600)),
                  subtitle: Text('${pr.storico.length} partite registrate', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                  trailing: const Icon(Icons.chevron_right, color: kOroChiaro),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataStorico(gioco: g))),
                ),
                ],
                if (_scheda == 3) ...[
                _sezione('Account'),
                _account(),
                ],
                if (_scheda == 1) ...[
                _sezione('Statistiche'),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  mainAxisExtent: 82 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 3.0),
                  children: [
                    for (final s in statistiche)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                            colors: [Color(0xC9342A64), Color(0xF01B1738), Color(0xF20F102A)]),
                          border: Border.all(color: const Color(0x88D8B978), width: .9),
                          boxShadow: const [BoxShadow(color: Color(0x333C9CC8), blurRadius: 12, offset: Offset(0, 4))],
                        ),
                        child: Row(children: [
                          Icon(s[2] as IconData, color: kCiano, size: 22, shadows: const [Shadow(color: Color(0xAA70E8FF), blurRadius: 10)]),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s[1] as String, style: serif(18, color: kOroTitolo, spacing: 0)),
                              Text(s[0] as String, style: const TextStyle(color: kSmorto, fontSize: 12)),
                            ]),
                          ),
                        ]),
                      ),
                  ],
                ),
                ],
                if (_scheda == 2) ...[
                _sezione('Medaglie'),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: .82,
                  children: [
                    for (var i = 0; i < _medaglie.length; i++)
                      _Medaglia(
                        immagine: 'assets/grafica/medaglie/medaglia_${i + 1}.png',
                        nome: _medaglie[i][1] as String,
                        soglia: _medaglie[i][0] as int,
                        trovate: trovate,
                      ),
                  ],
                ),
                _sezione('Collezione AFFINITY'),
                _CartaCollezione(
                  p: pr,
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataBacheca(gioco: g)));
                    if (mounted) setState(() {});
                  },
                ),
                _sezione('Personalizza profilo'),
                _Personalizza(p: pr, onCambia: () async {
                  applicaAspetto(pr);
                  await pr.salva();
                  if (mounted) setState(() {});
                }),
                _sezione('Bacheca · coppe e traguardi'),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: .72,
                  children: [for (final t in Trofeo.tutti) _CartaTrofeo(t: t, vinto: t.vinto(pr))],
                ),
                _sezione('Personaggi'),
                SizedBox(
                  height: 132,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final p in Personaggio.tutti)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _CartaPersonaggio(p: p, sbloccato: trovate >= p.sblocco),
                      ),
                  ]),
                ),
                if (pr.ultime.isNotEmpty) ...[
                  _sezione('Ultime parole trovate'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final w in pr.ultime)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          color: const Color(0xFF241C4A),
                          border: Border.all(color: const Color(0xFF4E4392)),
                        ),
                        child: Text(w, style: const TextStyle(color: kTesto, fontSize: 14)),
                      ),
                  ]),
                ],
                const SizedBox(height: 18),
                PulsanteOro('Vai al negozio', onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchermataNegozio(gioco: g)));
                  if (mounted) setState(() {});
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

class _Capsula extends StatelessWidget {
  final Widget figlio;
  final String etichetta;
  const _Capsula({required this.figlio, required this.etichetta});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: const Color(0x55110E26),
          border: Border.all(color: const Color(0xFF3F3578)),
        ),
        child: Column(children: [figlio, Text(etichetta, style: const TextStyle(color: kSmorto, fontSize: 11))]),
      );
}

class _CartaTrofeo extends StatelessWidget {
  final Trofeo t;
  final bool vinto;
  const _CartaTrofeo({required this.t, required this.vinto});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1738),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: vinto ? kBordoOro : const Color(0xFF2E2860)),
        ),
        child: Column(children: [
          Expanded(
            child: Opacity(
              opacity: vinto ? 1 : .3,
              child: ColorFiltered(
                colorFilter: vinto
                    ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                    : const ColorFilter.matrix([.33, .33, .33, 0, 0, .33, .33, .33, 0, 0, .33, .33, .33, 0, 0, 0, 0, 0, 1, 0]),
                child: Image.asset(t.immagine, fit: BoxFit.contain),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(t.nome, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: TextStyle(color: vinto ? kTesto : kSmorto, fontSize: 11.5, fontWeight: FontWeight.w600)),
          Text(vinto ? (t.coppa ? 'vinta' : 'ottenuta') : t.come,
              maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: TextStyle(color: vinto ? kOro : const Color(0xFF7D76A0), fontSize: 10, height: 1.2)),
        ]),
      );
}

class _Medaglia extends StatelessWidget {
  final String immagine, nome;
  final int soglia, trovate;
  const _Medaglia({required this.immagine, required this.nome, required this.soglia, required this.trovate});
  @override
  Widget build(BuildContext context) {
    final presa = trovate >= soglia;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1738),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: presa ? kBordoOro : const Color(0xFF2E2860)),
      ),
      child: Column(children: [
        Expanded(
          child: Opacity(
            opacity: presa ? 1 : .28,
            child: ColorFiltered(
              colorFilter: presa
                  ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                  : const ColorFilter.matrix([.33, .33, .33, 0, 0, .33, .33, .33, 0, 0, .33, .33, .33, 0, 0, 0, 0, 0, 1, 0]),
              child: Image.asset(immagine, fit: BoxFit.contain),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: presa ? kTesto : kSmorto, fontSize: 11.5)),
        Text(presa ? 'ottenuta' : '$trovate/$soglia', style: TextStyle(color: presa ? kOro : const Color(0xFF7D76A0), fontSize: 11)),
      ]),
    );
  }
}

class _CartaPersonaggio extends StatelessWidget {
  final Personaggio p;
  final bool sbloccato;
  const _CartaPersonaggio({required this.p, required this.sbloccato});
  @override
  Widget build(BuildContext context) => Container(
        width: 96,
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1B1738),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sbloccato ? kBordoOro : const Color(0xFF2E2860)),
        ),
        child: Column(children: [
          Expanded(
            child: Stack(alignment: Alignment.center, children: [
              Opacity(opacity: sbloccato ? 1 : .25, child: Image.asset(kImgPersonaggio(p.id, 'base'), fit: BoxFit.contain)),
              if (!sbloccato) const Icon(Icons.lock_outline, color: kSmorto),
            ]),
          ),
          Text(p.nome, style: serif(13, color: sbloccato ? kOro : kSmorto, spacing: .1)),
          Text(sbloccato ? (p.campo.isEmpty ? p.carattere.split(',').first : p.campo) : 'a ${p.sblocco} parole',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kSmorto, fontSize: 10.5)),
        ]),
      );
}


/// Riquadro che apre la bacheca: quanti premi hai e gli ultimi vinti.
class _CartaCollezione extends StatelessWidget {
  final Progressi p;
  final VoidCallback onTap;
  const _CartaCollezione({required this.p, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final vinti = [for (final x in premiBacheca) if (x.vinto(p)) x];
    final ultimi = [...vinti]..sort((a, b) => (p.premiStudio?[b.id] ?? 0).compareTo(p.premiStudio?[a.id] ?? 0));
    final mostra = ultimi.isEmpty ? premiBacheca.take(4).toList() : ultimi.take(4).toList();
    return GestureDetector(
      onTap: onTap,
      child: Pannello(
        child: Row(children: [
          for (final x in mostra)
            Padding(padding: const EdgeInsets.only(right: 4), child: ImmaginePremio(x: x, vinto: x.vinto(p), dimensione: 48)),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${vinti.length}/${premiBacheca.length}', style: serif(22)),
              const Text('badge, medaglie e trofei', style: TextStyle(color: kSmorto, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: kOro),
        ]),
      ),
    );
  }
}

/// Titoli, sfondi del profilo ed effetti di vittoria: si sbloccano salendo di livello.
class _Personalizza extends StatelessWidget {
  final Progressi p;
  final VoidCallback onCambia;
  const _Personalizza({required this.p, required this.onCambia});

  Widget _riga(List<Widget> figli, double altezza) => SizedBox(
        height: altezza,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: figli.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => figli[i],
        ),
      );

  void _bloccato(BuildContext context, int livello) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('Si sblocca al livello $livello (ora sei al ${p.livello})')));

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Sfondo del profilo', style: TextStyle(color: kSmorto, fontSize: 13)),
        const SizedBox(height: 6),
        _riga([
          for (final s in [...sfondiProfilo]..sort((a, b) => a.livello.compareTo(b.livello)))
            GestureDetector(
              onTap: () {
                if (p.livello < s.livello) return _bloccato(context, s.livello);
                p.sfondoProfilo = s.id;
                onCambia();
              },
              child: Container(
                width: 62,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.sfondoProfilo == s.id ? kCiano : s.colore.withValues(alpha: .5), width: p.sfondoProfilo == s.id ? 2 : 1),
                  image: DecorationImage(image: AssetImage(s.immagine), fit: BoxFit.cover),
                ),
                alignment: Alignment.bottomCenter,
                padding: const EdgeInsets.only(bottom: 4),
                child: p.livello < s.livello
                    ? Text('Liv. ${s.livello}', style: const TextStyle(color: kSmorto, fontSize: 10.5))
                    : Text(s.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kTesto, fontSize: 10.5)),
              ),
            ),
        ], 100),
        const SizedBox(height: 12),
        const Text('Effetto di vittoria', style: TextStyle(color: kSmorto, fontSize: 13)),
        const SizedBox(height: 6),
        _riga([
          for (final e in cosmetici['effetti']!)
            _Pillola(
              testo: p.livello < e.livello ? 'Liv. ${e.livello}' : e.nome,
              colore: e.colore,
              scelto: cosmetico('effetti', p.effetto).id == e.id,
              bloccato: p.livello < e.livello,
              onTap: () {
                if (p.livello < e.livello) return _bloccato(context, e.livello);
                p.effetto = e.id;
                onCambia();
                _anteprima(context, e, 'effetti');
              },
            ),
        ], 36),
        for (final (cat, nome) in _categorie) ...[
          const SizedBox(height: 12),
          Text(nome, style: const TextStyle(color: kSmorto, fontSize: 13)),
          const SizedBox(height: 6),
          _riga([
            _Pillola(
              testo: 'Nessuna',
              colore: kSmorto,
              scelto: p.cosmetiche[cat] == null,
              bloccato: false,
              onTap: () {
                p.cosmetiche = {...p.cosmetiche}..remove(cat);
                onCambia();
              },
            ),
            for (final c in cosmetici[cat]!)
              _Pillola(
                testo: p.livello < c.livello ? 'Liv. ${c.livello}' : c.nome,
                colore: c.colore,
                scelto: p.cosmetiche[cat] == c.id,
                bloccato: p.livello < c.livello,
                onTap: () {
                  if (p.livello < c.livello) return _bloccato(context, c.livello);
                  p.cosmetiche = {...p.cosmetiche, cat: c.id};
                  onCambia();
                  _anteprima(context, c, cat);
                },
              ),
          ], 36),
        ],
        const SizedBox(height: 12),
        const Text('Titoli del cammino', style: TextStyle(color: kSmorto, fontSize: 13)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in cosmetici['titoli']!)
            _Pillola(
              testo: p.livello < t.livello ? '${t.nome} · liv. ${t.livello}' : t.nome,
              colore: t.colore,
              scelto: p.titolo == t.nome,
              bloccato: p.livello < t.livello,
              onTap: () {
                if (p.livello < t.livello) return _bloccato(context, t.livello);
                p.titolo = p.titolo == t.nome ? '' : t.nome;
                onCambia();
              },
            ),
        ]),
      ]);

  static const _categorie = [
    ('aure', 'Aura attorno all\'avatar'),
    ('vittorie', 'Scritta di vittoria'),
    ('ingressi', 'Ingresso in partita'),
    ('scie', 'Scia del dito in partita'),
    ('sfere', 'Colore dell\'orbe Gioca'),
    ('temi', 'Tema del cosmo'),
  ];

  /// Un'anteprima veloce di quello che si è appena scelto.
  void _anteprima(BuildContext context, Cosmetico c, String cat) {
    if (cat == 'temi' || cat == 'sfere') return; // si vedono subito nella Home
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x99000000),
      builder: (d) => GestureDetector(
        onTap: () => Navigator.pop(d),
        child: Material(
          color: Colors.transparent,
          child: Stack(fit: StackFit.expand, children: [
            Center(
              child: switch (cat) {
                'aure' => AuraCosmetica(aura: c, dimensione: 120, child: AvatarCornice(cornice: p.cornice, ritratto: p.ritratto, dimensione: 120, vivo: true)),
                'vittorie' => TitoloVittoria(testo: 'VITTORIA', stile: serif(40), vittoria: c),
                'scie' => ScieDito(
                    scia: c,
                    child: Container(
                      width: 300,
                      height: 300,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: c.colore.withValues(alpha: .6))),
                      child: const Text('Trascina il dito qui', style: TextStyle(color: kTesto)),
                    )),
                _ => Text(c.nome, style: serif(30, color: c.colore)),
              },
            ),
            if (cat == 'effetti') Positioned.fill(child: EffettoVittoriaAnimato.di(c, centroY: .42)),
            if (cat == 'ingressi') IngressoCosmetico(ingresso: c),
            const Positioned(
                left: 0, right: 0, bottom: 60, child: Text('Tocca per chiudere', textAlign: TextAlign.center, style: TextStyle(color: kSmorto))),
          ]),
        ),
      ),
    );
  }
}

class _Pillola extends StatelessWidget {
  final String testo;
  final Color colore;
  final bool scelto, bloccato;
  final VoidCallback onTap;
  const _Pillola({required this.testo, required this.colore, required this.scelto, required this.bloccato, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: scelto ? colore.withValues(alpha: .25) : const Color(0xFF1B1738),
            border: Border.all(color: scelto ? colore : (bloccato ? const Color(0xFF3A3268) : colore.withValues(alpha: .5))),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (bloccato) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.lock_outline, size: 13, color: kSmorto)),
            Text(testo, style: TextStyle(color: bloccato ? kSmorto : kTesto, fontSize: 12.5)),
          ]),
        ),
      );
}
