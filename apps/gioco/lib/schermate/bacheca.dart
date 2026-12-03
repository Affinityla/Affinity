import 'benvenuto.dart' show InvitoAccount;
import 'package:flutter/material.dart';
import '../servizi/dati.dart';
import '../servizi/premi.dart';
import '../tema.dart';

/// La bacheca della collezione Allusive: badge, medaglie e trofei che si vincono giocando.
/// Quelli non ancora vinti restano in ombra con la barra di quanto manca.
class SchermataBacheca extends StatelessWidget {
  final Gioco gioco;
  final int scheda;
  const SchermataBacheca({super.key, required this.gioco, this.scheda = 0});

  @override
  Widget build(BuildContext context) {
    final p = gioco.progressi;
    final vinti = premiBacheca.where((x) => x.vinto(p)).length;
    return DefaultTabController(
      length: 4,
      initialIndex: scheda,
      child: Scaffold(
        body: Cosmo(scena: 'castello',
          child: SafeArea(
            child: Column(children: [
              TestataScena(arte: 'cittadella', child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: kOroChiaro)),
                Expanded(child: Text('Bacheca', style: serif(24))),
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Text('$vinti/${premiBacheca.length}', style: const TextStyle(color: kOro, fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ])),
              const TabBar(
                indicatorColor: kOro,
                labelColor: kOroChiaro,
                unselectedLabelColor: kSmorto,
                dividerColor: Colors.transparent,
                tabs: [Tab(text: 'Badge'), Tab(text: 'Medaglie'), Tab(text: 'Trofei'), Tab(text: 'Ticket')],
              ),
              Expanded(
                child: TabBarView(children: [
                  _Griglia(p: p, premi: premiBadge),
                  _Griglia(p: p, premi: premiMedaglie),
                  _Griglia(p: p, premi: premiTrofei),
                  _TicketMondiali(gioco: gioco),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Griglia extends StatelessWidget {
  final Progressi p;
  final List<PremioStudio> premi;
  const _Griglia({required this.p, required this.premi});
  @override
  Widget build(BuildContext context) => GridView.count(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: .74,
        children: [for (final x in premi) _Tessera(p: p, x: x)],
      );
}

/// Immagine del premio: a colori se vinto, in ombra se no.
class ImmaginePremio extends StatelessWidget {
  final PremioStudio x;
  final bool vinto;
  final double dimensione;
  const ImmaginePremio({super.key, required this.x, required this.vinto, required this.dimensione});
  @override
  Widget build(BuildContext context) {
    final img = Image.asset(x.immagine, width: dimensione, height: dimensione, fit: BoxFit.contain);
    if (vinto) return img;
    return Opacity(
      opacity: .35,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          .3, .5, .1, 0, 0, //
          .3, .5, .1, 0, 0, //
          .3, .5, .1, 0, 0, //
          0, 0, 0, 1, 0,
        ]),
        child: img,
      ),
    );
  }
}

class _Tessera extends StatelessWidget {
  final Progressi p;
  final PremioStudio x;
  const _Tessera({required this.p, required this.x});
  @override
  Widget build(BuildContext context) {
    final vinto = x.vinto(p);
    return GestureDetector(
      onTap: () => mostraPremio(context, p, x),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xFF17132E),
          border: Border.all(color: vinto ? x.colore.withValues(alpha: .7) : const Color(0xFF3A3268)),
        ),
        child: Column(children: [
          Expanded(
            child: Stack(alignment: Alignment.center, children: [
              ImmaginePremio(x: x, vinto: vinto, dimensione: 86),
              if (!vinto) const Icon(Icons.lock_outline, color: kSmorto, size: 20),
            ]),
          ),
          Text(x.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: vinto ? kTesto : kSmorto, fontSize: 12.5)),
          const SizedBox(height: 4),
          if (vinto)
            Text(x.rarita, style: TextStyle(color: x.colore, fontSize: 10.5, fontWeight: FontWeight.w700))
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: LinearProgressIndicator(
                value: x.avanzamento(p),
                minHeight: 5,
                backgroundColor: const Color(0xFF2A2450),
                color: x.colore,
              ),
            ),
        ]),
      ),
    );
  }
}

const _mesi = ['gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'];

/// Il dettaglio di un premio: immagine grande, rarità, come si vince e quando l'hai vinto.
void mostraPremio(BuildContext context, Progressi p, PremioStudio x) {
  final vinto = x.vinto(p);
  final quando = p.premiStudio?[x.id];
  final d = quando == null ? null : DateTime.fromMillisecondsSinceEpoch(quando);
  showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      backgroundColor: Colors.transparent,
      child: Pannello(
        raggio: 22,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ImmaginePremio(x: x, vinto: vinto, dimensione: 170),
          const SizedBox(height: 8),
          Text(x.nome, textAlign: TextAlign.center, style: serif(24)),
          const SizedBox(height: 4),
          Text(x.rarita.toUpperCase(), style: TextStyle(color: x.colore, letterSpacing: 2, fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Text(x.come, textAlign: TextAlign.center, style: const TextStyle(color: kTesto, fontSize: 15)),
          const SizedBox(height: 8),
          if (vinto)
            Text(d == null ? 'Vinto' : 'Vinto il ${d.day} ${_mesi[d.month - 1]} ${d.year}', style: const TextStyle(color: kCiano, fontSize: 13))
          else
            Text('${x.valore(p).clamp(0, x.soglia)} / ${x.soglia}', style: const TextStyle(color: kSmorto, fontSize: 13)),
          const SizedBox(height: 12),
          PulsanteScuro(icona: Icons.close, testo: 'Chiudi', onTap: () => Navigator.pop(c)),
        ]),
      ),
    ),
  );
}

class _TicketMondiali extends StatefulWidget {
  final Gioco gioco;
  const _TicketMondiali({required this.gioco});
  @override
  State<_TicketMondiali> createState() => _TicketMondialiState();
}

class _TicketMondialiState extends State<_TicketMondiali> {
  late var carica = widget.gioco.account.acc('collezione-mondiale');
  @override
  Widget build(BuildContext context) {
    if (!widget.gioco.account.registrato) return InvitoAccount(widget.gioco, 'Accedi per vedere i tuoi ticket mondiali.');
    return FutureBuilder(future: carica, builder: (context, snap) {
      if (!snap.hasData && !snap.hasError) return const Center(child: CircularProgressIndicator());
      final dati = snap.data?.$1;
      if (dati == null) return ErroreCaricamento(snap.data?.$2 ?? 'Impossibile caricare i ticket mondiali.', riprova: () => setState(() => carica = widget.gioco.account.acc('collezione-mondiale')));
      final tickets = (dati['biglietti'] as List? ?? const []).whereType<Map>();
      return ListView(padding: const EdgeInsets.all(16), children: [
        if (tickets.isEmpty) const Pannello(child: Text('Vinci la finale del circuito per conquistare il tuo primo ticket mondiale.')),
        for (final t in tickets) Pannello(child: ExpansionTile(
          leading: const Icon(Icons.workspace_premium, color:kOroChiaro),
          title: Text('Ticket mondiale · ${t['nome']}',style:serif(18)),
          subtitle: Text('Finale del circuito · ${_data(t['data'])}\n${t['usatoPer'] == null ? 'Disponibile' : 'Usato per il Mondiale'}'),
          children: [for (final g in (t['podio'] as List? ?? const []).whereType<Map>())
            ListTile(title:Text("${g['posizione']}° · ${g['nick']}"), trailing:Text("${g['punti'] ?? 0} punti"))])),
      ]);
    });
  }
  String _data(dynamic valore) {
    final d = DateTime.tryParse(valore.toString())?.toLocal();
    return d == null ? 'Data non disponibile' : '${d.day}/${d.month}/${d.year}';
  }
}
