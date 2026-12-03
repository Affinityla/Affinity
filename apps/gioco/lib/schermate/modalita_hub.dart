import 'package:flutter/material.dart';
import 'package:motore_gioco/motore_gioco.dart';
import '../servizi/dati.dart';
import '../tema.dart';
import '../widget/portale_affinity.dart';
import 'avventura.dart';
import 'bacheca.dart';
import 'categorie.dart';
import 'costellazione_personale.dart';
import 'detective.dart';
import 'diario.dart';
import 'filo.dart';
import 'mappa.dart';
import 'minigiochi.dart';
import 'infinito.dart';
import 'modalita.dart' show SchermataParole, SchermataContrario, giocaAllenamento, giocaLampo;
import 'partita.dart';

/// Catalogo intero delle modalità: Daily, solitaria, minigiochi e collezione.
class SchermataModalita extends StatefulWidget {
  final Gioco gioco;
  final bool soloFocus;
  const SchermataModalita({super.key, required this.gioco, this.soloFocus = false});
  @override
  State<SchermataModalita> createState() => _SchermataModalitaState();
}

class _SchermataModalitaState extends State<SchermataModalita> {
  Gioco get g => widget.gioco;
  double get _w => ((MediaQuery.sizeOf(context).width - 48) / 2).clamp(95, 310).toDouble();

  Future<void> _partita(Enigma enigma, {Modo modo = Modo.classic, String? titolo, bool classica = false}) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SchermataPartita(gioco: g, enigma: enigma, modo: modo, titolo: titolo, classica: classica),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _daily() async {
    final e = await g.dailyDiOggi();
    if (!mounted) return;
    if (e == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Daily non disponibile in questo momento. Riprova tra poco.')));
      return;
    }
    if (g.progressi.dailyFatta(g.oggiDaily)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La Daily di oggi è già completata.')));
      return;
    }
    await _partita(e, modo: Modo.daily, titolo: 'DAILY');
  }

  Future<void> _settimana() async {
    final e = await g.enigmaSettimana();
    if (!mounted) return;
    if (e == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Questa settimana non ci sono ancora enigmi dei giocatori.')));
      return;
    }
    await _partita(e, titolo: 'ENIGMA DELLA SETTIMANA · @${e.autore == 'aehtra' ? 'Surrexi' : e.autore}');
  }

  @override
  Widget build(BuildContext context) {
    final nuovo = g.catalogo.nuovoAehtra(g.progressi.risolti);
    final dailyFatta = g.progressi.dailyFatta(g.oggiDaily);
    return Scaffold(
      backgroundColor: kInchiostro,
      body: Cosmo(scena: 'atlante', child: SafeArea(child: Column(children: [
        TestataScena(arte: 'atlante', child: Row(children: [
          IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded, color: kOroChiaro)),
          Expanded(child: Text(widget.soloFocus ? 'Solo Mode' : 'Modalità', style: serif(23, color: kOroTitolo))),
          Padding(padding: const EdgeInsets.only(right: 16), child: Text('${g.catalogo.totale} enigmi',
            style: const TextStyle(color: kCiano, fontSize: 11.5, fontWeight: FontWeight.w700))),
        ])),
        Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            child: GestureDetector(
              onTap: dailyFatta ? null : _daily,
              child: Container(
                height: 126,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(21),
                  border: Border.all(color: dailyFatta ? const Color(0xFF7169A3) : kOroChiaro, width: 1.3),
                  image: const DecorationImage(image: AssetImage('assets/grafica/arte/orizzonte.webp'), fit: BoxFit.cover),
                  boxShadow: const [BoxShadow(color: Color(0x665946A8), blurRadius: 18, offset: Offset(0, 7))],
                ),
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(21),
                    gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight,
                      colors: [Color(0xE70D0B24), Color(0xB10D0B24), Color(0x440D0B24)])),
                  child: Row(children: [
                    const Icon(Icons.wb_twilight_rounded, color: Color(0xFFFFDE8B), size: 38),
                    const SizedBox(width: 13),
                    Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('DAILY', style: serif(22, color: kOroChiaro, spacing: .12)),
                      Text(dailyFatta ? 'Completata · serie di ${g.progressi.serieDaily} giorni' : 'La stessa parola per tutta la community',
                        style: const TextStyle(color: kTesto, fontSize: 12.5)),
                    ])),
                    Icon(dailyFatta ? Icons.check_circle : Icons.play_circle_fill_rounded,
                      color: dailyFatta ? const Color(0xFF8EE6B0) : kOroChiaro, size: 30),
                  ]),
                ),
              ),
            ),
          ),
          // Riordino (2/12/2026): poche modalità principali in evidenza; le varianti della
          // Classica e i minigiochi restano tutti, ma raccolti in sezioni da aprire.
          SezionePortale(titolo: 'Modalità principali', figli: [
            CartaPortale(titolo: 'Classica', descrizione: 'Indovina la parola', icona: Icons.blur_circular_rounded, accento: kOroChiaro, larghezza: _w,
              immagine: 'assets/studio/banner/classica.webp', onTap: () => _partita(g.enigmaDuello(), classica: true)),
            CartaPortale(titolo: 'Detective', descrizione: 'Un giallo di Surrexi: trova il colpevole', icona: Icons.manage_search_rounded, accento: const Color(0xFFFFA86A), larghezza: _w,
              immagine: 'assets/studio/banner/impostore.webp', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataDetective(gioco: g)))),
            CartaPortale(titolo: 'Avventura', descrizione: 'Mondi e costellazioni', icona: Icons.explore_rounded, accento: const Color(0xFF8FE5BE), larghezza: _w,
              immagine: 'assets/grafica/arte/avventura.webp', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataAvventura(gioco: g)))),
            CartaPortale(titolo: 'Infinito', descrizione: 'Scegli un tema e continua', icona: Icons.all_inclusive_rounded, accento: const Color(0xFFBBA6FF), larghezza: _w,
              immagine: 'assets/studio/banner/infinity.webp', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataInfinito(gioco: g)))),
          ]),
          _SezioneApribile(titolo: 'Altri modi di giocare', descrizione: 'Categorie, Lampo, Allenamento e altro', figli: [
            CartaPortale(titolo: 'Categorie', descrizione: '${g.categorie.tassonomia.length} argomenti', icona: Icons.category_rounded, accento: kCiano, larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataCategorie(gioco: g)))),
            if (nuovo != null)
              CartaPortale(titolo: 'Nuovi enigmi', descrizione: 'Appena creati da Surrexi', icona: Icons.auto_awesome, accento: const Color(0xFFC9AEFF), larghezza: _w,
                onTap: () => _partita(nuovo, modo: Modo.aehtra, titolo: 'SURREXI')),
            CartaPortale(titolo: 'Lampo', descrizione: '90 secondi · serie e bonus', icona: Icons.bolt_rounded, accento: const Color(0xFFFFD978), larghezza: _w,
              onTap: () => giocaLampo(context, g)),
            CartaPortale(titolo: 'Allenamento', descrizione: g.temaDebole ?? 'Rinforza i tuoi punti deboli', icona: Icons.fitness_center_rounded, accento: const Color(0xFF8FE5BE), larghezza: _w,
              onTap: () => giocaAllenamento(context, g)),
            CartaPortale(titolo: 'Enigma della settimana', descrizione: 'Creato da un giocatore', icona: Icons.star_rounded, accento: const Color(0xFFFFC2E8), larghezza: _w,
              onTap: _settimana),
            CartaPortale(titolo: 'Al contrario', descrizione: 'Dai gli indizi: Surrexi indovina', icona: Icons.swap_horiz_rounded, accento: const Color(0xFFC7AEFF), larghezza: _w,
              immagine: 'assets/studio/banner/telepatia.webp', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataContrario(gioco: g)))),
          ]),
          _SezioneApribile(titolo: 'Minigiochi', descrizione: 'Filo, Catena, Intruso, Ponte, Ordina, Svela', figli: [
            CartaPortale(titolo: 'Filo', descrizione: 'Scopri il tema nascosto', icona: Icons.linear_scale_rounded, accento: kCiano, larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataFilo(gioco: g)))),
            CartaPortale(titolo: 'Catena', descrizione: '60 secondi', icona: Icons.link_rounded, accento: kCiano, larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataCatena(gioco: g)))),
            CartaPortale(titolo: 'Intruso', descrizione: 'Trova chi non c’entra', icona: Icons.person_search_rounded, accento: const Color(0xFFFFA86A), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataIntruso(gioco: g)))),
            CartaPortale(titolo: 'Ponte', descrizione: 'Collega due parole', icona: Icons.alt_route_rounded, accento: const Color(0xFFBBA6FF), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataPonte(gioco: g)))),
            CartaPortale(titolo: 'Ordina', descrizione: 'Metti in ordine le affinità', icona: Icons.format_list_numbered_rounded, accento: const Color(0xFFFFD978), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataOrdina(gioco: g)))),
            CartaPortale(titolo: 'Svela', descrizione: 'Scopri l’immagine nascosta', icona: Icons.grid_view_rounded, accento: const Color(0xFF8FE5BE), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataSvela(gioco: g)))),
          ]),
          SezionePortale(titolo: 'Esplora e collezione', figli: [
            CartaPortale(titolo: 'Mappa', descrizione: 'Esplora le parole della community', icona: Icons.public_rounded, accento: const Color(0xFF8FE5BE), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataMappa(gioco: g)))),
            CartaPortale(titolo: 'Costellazione personale', descrizione: 'Il tuo universo di parole', icona: Icons.auto_awesome, accento: const Color(0xFF8DDCF2), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CostellazionePersonale(gioco: g)))),
            CartaPortale(titolo: 'Bacheca', descrizione: 'Premi e traguardi', icona: Icons.workspace_premium_rounded, accento: kOroChiaro, larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataBacheca(gioco: g)))),
            CartaPortale(titolo: 'Parole', descrizione: 'La tua raccolta personale', icona: Icons.collections_bookmark_rounded, accento: kCiano, larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataParole(gioco: g)))),
            CartaPortale(titolo: 'Costellazioni', descrizione: 'Temi e connessioni', icona: Icons.auto_awesome_rounded, accento: const Color(0xFFC9AEFF), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataCostellazioni(gioco: g)))),
            CartaPortale(titolo: 'Diario di Surrexi', descrizione: 'Ricordi di gioco', icona: Icons.menu_book_rounded, accento: const Color(0xFFFFC2E8), larghezza: _w,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchermataDiario(gioco: g)))),
          ]),
        ])),
      ]))),
    );
  }
}

/// Sezione del catalogo chiusa di base: il titolo con il conteggio, e le carte solo se la apri.
class _SezioneApribile extends StatefulWidget {
  final String titolo, descrizione;
  final List<Widget> figli;
  const _SezioneApribile({required this.titolo, required this.descrizione, required this.figli});
  @override
  State<_SezioneApribile> createState() => _SezioneApribileState();
}

class _SezioneApribileState extends State<_SezioneApribile> {
  bool _aperta = false;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _aperta = !_aperta),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xCC15122C),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kBordoOro),
          ),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${widget.titolo} · ${widget.figli.length}', style: serif(18, color: kOroTitolo)),
              const SizedBox(height: 2),
              Text(widget.descrizione, style: const TextStyle(color: kSmorto, fontSize: 12)),
            ])),
            AnimatedRotation(turns: _aperta ? .5 : 0, duration: const Duration(milliseconds: 200),
              child: const Icon(Icons.expand_more_rounded, color: kOroChiaro)),
          ]),
        ),
      ),
      if (_aperta) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: widget.figli),
      ],
    ]),
  );
}
