import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';
import 'negozio.dart';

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

  static const _medaglie = [
    [1, 'Prima parola'],
    [10, 'Dieci connessioni'],
    [25, 'Cercatore'],
    [50, 'Cinquanta parole'],
    [100, 'Cento parole'],
    [250, 'Mente cosmica'],
  ];

  Future<void> _rinomina() async {
    final ctl = TextEditingController(text: pr.nome);
    final n = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1838),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: kBordoOro)),
        title: Text('Il tuo nome', style: serif(20)),
        content: TextField(
          controller: ctl,
          maxLength: 20,
          autofocus: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF110E26),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla', style: TextStyle(color: kSmorto))),
          SizedBox(width: 110, child: PulsanteOro('Salva', altezza: 42, dimensione: 15, onTap: () => Navigator.pop(c, ctl.text.trim()))),
        ],
      ),
    );
    ctl.dispose();
    if (n != null && n.isNotEmpty) {
      pr.nome = n;
      await pr.salva();
      setState(() {});
    }
  }

  Widget _sezione(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 8), child: Text(t, style: serif(20, spacing: .03)));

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
      body: Cosmo(
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Profilo'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
                Pannello(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    Row(children: [
                      AvatarCornice(cornice: pr.cornice, dimensione: 84),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          GestureDetector(
                            onTap: _rinomina,
                            child: Row(children: [
                              Flexible(child: Text(pr.nome, overflow: TextOverflow.ellipsis, style: serif(24, spacing: .02))),
                              const SizedBox(width: 6),
                              const Icon(Icons.edit_outlined, size: 16, color: kSmorto),
                            ]),
                          ),
                          if (pr.titolo.isNotEmpty) Text(pr.titolo, style: const TextStyle(color: kCiano, fontSize: 13.5)),
                          const SizedBox(height: 2),
                          Text('${pr.grado} · Livello ${pr.livello}', style: const TextStyle(color: kOro, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: pr.progressoLivello,
                        minHeight: 9,
                        color: kOro,
                        backgroundColor: const Color(0x22FFFFFF),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(children: [
                      Text('${pr.punti} punti', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                      const Spacer(),
                      Text('${pr.puntiAlProssimo} al livello ${pr.livello + 1}', style: const TextStyle(color: kSmorto, fontSize: 12.5)),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: _Capsula(figlio: Monete(pr.monete, dimensione: 16), etichetta: 'monete')),
                      const SizedBox(width: 8),
                      Expanded(child: _Capsula(figlio: Text('${pr.perfetti}', style: serif(18, spacing: 0)), etichetta: 'perfetti')),
                      const SizedBox(width: 8),
                      Expanded(child: _Capsula(figlio: Text('${pr.recordSerie}', style: serif(18, spacing: 0)), etichetta: 'record serie')),
                    ]),
                  ]),
                ),
                _sezione('Statistiche'),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 2.3,
                  children: [
                    for (final s in statistiche)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B1738),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF3F3578)),
                        ),
                        child: Row(children: [
                          Icon(s[2] as IconData, color: kViola, size: 22),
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
          Text(sbloccato ? p.carattere.split(',').first : 'a ${p.sblocco} parole',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kSmorto, fontSize: 10.5)),
        ]),
      );
}
