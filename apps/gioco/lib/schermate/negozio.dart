import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../servizi/acquisti.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/avatar.dart';

/// Il negozio: monete gratis con un video, pacchetti di monete, cornici, titoli e AFFINITY Plus.
class SchermataNegozio extends StatefulWidget {
  final Gioco gioco;
  const SchermataNegozio({super.key, required this.gioco});
  @override
  State<SchermataNegozio> createState() => _SchermataNegozioState();
}

class _SchermataNegozioState extends State<SchermataNegozio> {
  static const premioVideo = 25;
  bool _occupato = false;
  Gioco get g => widget.gioco;
  Progressi get pr => g.progressi;

  void _avviso(String t) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t), backgroundColor: const Color(0xFF241C3A), behavior: SnackBarBehavior.floating));

  Future<void> _video() async {
    if (_occupato || pr.videoRimasti == 0) return;
    setState(() => _occupato = true);
    final ok = await g.pubblicita.guarda();
    if (ok) {
      await pr.contaVideo();
      await pr.aggiungiMonete(premioVideo);
      HapticFeedback.mediumImpact();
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
    setState(() => _occupato = true);
    final n = await g.acquisti.compra(p);
    if (n > 0) {
      await pr.aggiungiMonete(n);
      HapticFeedback.mediumImpact();
      _avviso('+$n monete!');
    }
    if (mounted) setState(() => _occupato = false);
  }

  Future<void> _cornice(Cornice c) async {
    if (pr.posseduti.contains(c.id)) {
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

  Widget _sezione(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
        child: Text(t, style: serif(21, spacing: .03)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(
        child: SafeArea(
          child: Column(children: [
            Intestazione(gioco: g, titolo: 'Negozio'),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                // video gratis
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
                _sezione('Pacchetti di monete'),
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
                        child: Text('Modalità prova: nessun pagamento reale finché AFFINITY non è sull\'App Store.',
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
                  childAspectRatio: .92,
                  children: [for (final p in Acquisti.pacchetti) _CartaPacchetto(p: p, onTap: () => _compra(p))],
                ),
                _sezione('Cornici avatar'),
                SizedBox(
                  height: 150,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final c in Cornice.tutte)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _Oggetto(
                          anteprima: AvatarCornice(cornice: c.id, dimensione: 62),
                          nome: c.nome,
                          stato: pr.cornice == c.id
                              ? 'In uso'
                              : pr.posseduti.contains(c.id)
                                  ? 'Indossa'
                                  : '${c.prezzo}',
                          prezzo: !pr.posseduti.contains(c.id),
                          attivo: pr.cornice == c.id,
                          onTap: () => _cornice(c),
                        ),
                      ),
                  ]),
                ),
                _sezione('Titoli'),
                for (final t in Titolo.tutti)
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
                _sezione('AFFINITY Plus'),
                Pannello(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.workspace_premium, color: kOro, size: 28),
                      const SizedBox(width: 10),
                      Text('AFFINITY Plus', style: serif(22)),
                    ]),
                    const SizedBox(height: 10),
                    for (final v in const [
                      'Filo tematico, Detective ed Enigma infinito',
                      'Archivio di tutti i Daily passati',
                      'Niente video: indizi extra senza pubblicità',
                      '300 monete in regalo ogni mese',
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          const Icon(Icons.check_circle, color: kCiano, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text(v, style: const TextStyle(color: kTesto, fontSize: 14.5))),
                        ]),
                      ),
                    const SizedBox(height: 12),
                    const PulsanteOro('Disponibile con l\'uscita sugli store', dimensione: 14),
                  ]),
                ),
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
            const Icon(Icons.stars_rounded, color: kOro, size: 40),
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
  final bool prezzo, attivo;
  final VoidCallback onTap;
  const _Oggetto(
      {required this.anteprima, required this.nome, required this.stato, required this.prezzo, required this.attivo, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 108,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1738),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: attivo ? kOro : const Color(0xFF3F3578)),
          ),
          child: Column(children: [
            anteprima,
            const SizedBox(height: 6),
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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Container(
          padding: const EdgeInsets.only(bottom: 8),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x45D5AF6A)))),
          child: Row(children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.of(context).pop(),
                child: Ink(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF8A7049)),
                    color: const Color(0x55241C3A),
                  ),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.arrow_back, color: kOroChiaro, size: 18),
                    SizedBox(width: 6),
                    Text('Indietro', style: TextStyle(color: kOroChiaro, fontSize: 16, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(titolo, style: serif(22), overflow: TextOverflow.ellipsis)),
            Monete(gioco.progressi.monete, dimensione: 16),
          ]),
        ),
      );
}
