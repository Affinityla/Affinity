import 'package:flutter/material.dart';
import 'cosmetici.dart' show sceltaCosmetica;
import '../servizi/dati.dart';
import '../servizi/premi.dart';
import '../servizi/stagioni.dart';
import '../tema.dart';
import 'premio_laterale.dart';
import 'sblocco_raro.dart';

/// Skin dell'orbe dell'affinità (si comprano nel negozio).
class SkinOrbe {
  final String id, nome;
  final int prezzo;
  const SkinOrbe(this.id, this.nome, this.prezzo);

  /// Immagine intera (per il negozio) e trama rotonda (dentro l'orbe).
  String get immagine => id == 'classico' ? kImgSfondo : 'assets/grafica/skin/$id.webp';
  String get trama => id == 'classico' ? kImgSfondo : 'assets/grafica/skin/${id}_trama.webp';

  static const tutte = [
    SkinOrbe('classico', 'Orizzonte', 0),
    SkinOrbe('orbe_nebulosa', 'Nebulosa', 250),
    SkinOrbe('orbe_aurora', 'Aurora', 300),
    SkinOrbe('orbe_galassia', 'Galassia', 400),
    SkinOrbe('orbe_ghiaccio', 'Cristallo', 450),
    SkinOrbe('orbe_buco_nero', 'Buco nero', 550),
    SkinOrbe('orbe_sole', 'Sole d\'oro', 650),
  ];
  static SkinOrbe per(String id) => tutte.firstWhere((s) => s.id == id, orElse: () => tutte.first);
}

/// Sfondi del gioco (dietro a tutte le schermate).
class SfondoGioco {
  final String id, nome;
  final int prezzo;
  const SfondoGioco(this.id, this.nome, this.prezzo);
  String? get immagine => id == 'classico' ? null : 'assets/grafica/sfondi/$id.jpg';
  String get anteprima => immagine ?? kImgSfondo;

  static const tutti = [
    SfondoGioco('classico', 'Cosmo', 0),
    SfondoGioco('sfondo_orizzonte', 'Orizzonte', 300),
    SfondoGioco('sfondo_aurora', 'Aurora', 400),
    SfondoGioco('sfondo_nebulosa', 'Nebulosa', 500),
  ];
  static SfondoGioco per(String id) => tutti.firstWhere((s) => s.id == id, orElse: () => tutti.first);
}

/// Applica la skin e lo sfondo scelti (orbe e Cosmo li leggono da [Aspetto]).
void applicaAspetto(Progressi pr) {
  Aspetto.orbe = SkinOrbe.per(pr.skin).trama;
  Aspetto.sfondo = SfondoGioco.per(pr.sfondo).immagine;
  Aspetto.tema = sceltaCosmetica(pr, 'temi')?.colore;
  Aspetto.sfera = sceltaCosmetica(pr, 'sfere')?.colore;
}

/// L'emblema del grado (dal più basso al più alto, come [Progressi.gradi]).
const _emblemi = [
  'recluta', 'apprendista', 'esploratore', 'cercatore', 'associatore',
  'stratega', 'maestro', 'gran_maestro', 'mente_cosmica', 'leggenda', 'infinity',
];
String kImgEmblema(int gradoIndice) => 'assets/grafica/emblemi/grado_${_emblemi[gradoIndice.clamp(0, _emblemi.length - 1)]}.webp';

/// Annuncia con un banner laterale i trofei appena vinti (uno dopo l'altro).
Future<void> annunciaTrofei(BuildContext context, Progressi p) async {
  final vinti = [for (final t in Trofeo.tutti) if (t.vinto(p)) t];
  if (p.trofeiVisti == null) {
    p.trofeiVisti = {for (final t in vinti) t.id};
    await p.salva();
    return;
  }
  final nuovi = [for (final t in vinti) if (!p.trofeiVisti!.contains(t.id)) t];
  final studio = await _premiStudioNuovi(p);
  if (nuovi.isEmpty && studio.isEmpty) return;
  p.trofeiVisti!.addAll(nuovi.map((t) => t.id));
  await p.salva();
  for (final t in nuovi) {
    if (!context.mounted) return;
    PremioLaterale.mostra(context, titolo: t.coppa ? 'Nuova coppa!' : 'Nuova medaglia!', testo: t.nome, immagine: t.immagine);
    await Future<void>.delayed(const Duration(milliseconds: 3900));
  }
  // i rari (Epica e oltre) a schermo intero, al massimo 2; gli altri col banner, al massimo 3:
  // il resto si vede nella bacheca
  final rari = [for (final x in studio) if (rarita.indexOf(x.rarita) >= 3) x];
  for (final x in rari.take(2)) {
    if (!context.mounted) return;
    await mostraSbloccoRaro(context, x);
  }
  for (final x in studio.where((x) => !rari.contains(x)).take(3)) {
    if (!context.mounted) return;
    PremioLaterale.mostra(context, titolo: _titoloStudio(x), testo: '${x.nome} · ${x.rarita}', immagine: x.immagine);
    await Future<void>.delayed(const Duration(milliseconds: 3900));
  }
}

String _titoloStudio(PremioStudio x) => switch (x.categoria) {
      'badge' => 'Nuovo badge!',
      'medaglie' => 'Nuova medaglia!',
      'trofei' => 'Nuovo trofeo!',
      'cornici' => 'Nuova cornice!',
      _ => 'Nuovo ritratto!',
    };

/// Segna con la data i premi Studio appena vinti. La prima volta li segna tutti senza annunciarli.
Future<List<PremioStudio>> _premiStudioNuovi(Progressi p) async {
  final ora = DateTime.now().millisecondsSinceEpoch;
  final vinti = [for (final x in premiTutti) if (x.vinto(p)) x];
  if (p.premiStudio == null) {
    p.premiStudio = {for (final x in vinti) x.id: ora};
    await p.salva();
    return const [];
  }
  final nuovi = [for (final x in vinti) if (!p.premiStudio!.containsKey(x.id)) x];
  for (final x in nuovi) {
    p.premiStudio![x.id] = ora;
  }
  // i più rari per primi
  nuovi.sort((a, b) => rarita.indexOf(b.rarita).compareTo(rarita.indexOf(a.rarita)));
  return nuovi;
}

/// Coppe e medaglie della bacheca: si vincono giocando.
class Trofeo {
  final String id, nome, come;
  final bool coppa;
  final bool Function(Progressi) vinto;
  const Trofeo(this.id, this.nome, this.come, this.vinto, {this.coppa = false});
  String get immagine => 'assets/grafica/${coppa ? 'coppe' : 'medaglie'}/$id.webp';

  /// Stagioni (passate o in corso) in cui il pass è arrivato almeno a [livelli].
  static int _stagioni(Progressi p, int livelli) {
    var n = p.archivioStagioni.where((s) => p.stagioneN != s['n'] && ((s['livello'] ?? 0) as num) >= livelli).length;
    if (Stagioni.livello(p.stagionePS) >= livelli) n++;
    return n;
  }

  static bool _stagione(Progressi p, int livelli) => _stagioni(p, livelli) > 0;

  static final tutti = <Trofeo>[
    Trofeo('coppa_lega_oro', 'Coppa d\'oro', '1° posto nella lega della settimana', (p) => p.posseduti.contains('coppa_lega_oro'), coppa: true),
    Trofeo('coppa_lega_argento', 'Coppa d\'argento', '2° posto nella lega della settimana', (p) => p.posseduti.contains('coppa_lega_argento'),
        coppa: true),
    Trofeo('coppa_lega_bronzo', 'Coppa di bronzo', '3° posto nella lega della settimana', (p) => p.posseduti.contains('coppa_lega_bronzo'),
        coppa: true),
    Trofeo('coppa_torneo', 'Coppa del torneo', 'Sul podio del torneo del weekend', (p) => p.posseduti.contains('coppa_torneo'), coppa: true),
    Trofeo('coppa_daily_7', 'Luna dei 7 giorni', 'Daily risolto 7 giorni di fila', (p) => p.recordSerie >= 7, coppa: true),
    Trofeo('coppa_stagione', 'Coppa delle stagioni', 'Pass completato in 2 stagioni', (p) => _stagioni(p, 20) >= 2, coppa: true),
    Trofeo('coppa_campione', 'Coppa del campione', 'Diventa Leggenda di Allusive', (p) => p.gradoIndice >= Progressi.gradi.length - 1,
        coppa: true),
    Trofeo('medaglia_prima_parola', 'Prima parola', 'Risolvi il tuo primo enigma', (p) => p.vittorie >= 1),
    Trofeo('medaglia_perfetto', 'Colpo perfetto', 'Indovina al primo tentativo col primo indizio', (p) => p.perfetti >= 1),
    Trofeo('medaglia_serie_30', 'Fiamma dei 30', 'Daily risolto 30 giorni di fila', (p) => p.recordSerie >= 30),
    Trofeo('medaglia_filo', 'Filo d\'oro', 'Vinci 100 partite', (p) => p.vittorie >= 100),
    Trofeo('medaglia_detective', 'Detective', 'Risolvi 25 enigmi con al massimo 2 indizi', (p) => p.risoltiConPoco >= 25),
    Trofeo('medaglia_amicizia', 'Amicizia', 'Gioca una sfida con un amico', (p) => p.posseduti.contains('medaglia_amicizia')),
    Trofeo('medaglia_stagione_bronzo', 'Stagione · bronzo', 'Livello 5 del pass di una stagione', (p) => _stagione(p, 5)),
    Trofeo('medaglia_stagione_argento', 'Stagione · argento', 'Livello 12 del pass di una stagione', (p) => _stagione(p, 12)),
    Trofeo('medaglia_stagione_oro', 'Stagione · oro', 'Pass di una stagione completato', (p) => _stagione(p, 20)),
  ];
}
