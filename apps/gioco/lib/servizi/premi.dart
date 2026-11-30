import 'package:flutter/material.dart';
import 'dati.dart';
import 'stagioni.dart';

// Collezione AFFINITY Studio: 30 badge, 30 medaglie, 30 trofei (si vincono giocando),
// 30 cornici e 30 ritratti (si sbloccano col livello, i meno rari anche in negozio),
// più titoli, sfondi ed effetti di vittoria del pacchetto Studio 4.
// Lo sblocco si calcola dai progressi veri (salvati sul server con l'account).

/// Le misure dei progressi che fanno vincere un premio.
enum Misura { risolti, serie, perfetti, pochiIndizi, partite, grado, stagioni, livello }

/// Rarità in ordine, con il colore.
const rarita = ['Comune', 'Non comune', 'Rara', 'Epica', 'Leggendaria', 'Mitica', 'Infinity'];
Color coloreDiRarita(String r) => switch (r) {
      'Non comune' => const Color(0xFF7BE0A4),
      'Rara' => const Color(0xFF71E1F4),
      'Epica' => const Color(0xFFB98BFF),
      'Leggendaria' => const Color(0xFFFFC857),
      'Mitica' => const Color(0xFFFF6FA8),
      'Infinity' => const Color(0xFFE9EDFF),
      _ => const Color(0xFFC0BBDA),
    };

class PremioStudio {
  final String id, categoria, nome, rarita;
  final Misura misura;
  final int soglia;
  const PremioStudio(this.id, this.categoria, this.nome, this.rarita, this.misura, this.soglia);

  String get immagine => 'assets/studio/$categoria/${id.substring(id.length - 2)}.webp';
  Color get colore => coloreDiRarita(rarita);

  /// Quanto manca: il valore attuale della misura.
  int valore(Progressi p) => valoreMisura(p, misura);
  bool vinto(Progressi p) => valore(p) >= soglia;
  double avanzamento(Progressi p) => (valore(p) / soglia).clamp(0, 1).toDouble();

  String get come => switch (misura) {
        Misura.risolti => soglia == 1 ? 'Risolvi il tuo primo enigma' : 'Risolvi $soglia enigmi',
        Misura.serie => soglia == 1 ? 'Risolvi il Daily' : 'Daily risolto $soglia giorni di fila',
        Misura.perfetti => soglia == 1 ? 'Un colpo perfetto (primo tentativo, primo indizio)' : '$soglia colpi perfetti',
        Misura.pochiIndizi => 'Risolvi $soglia enigmi con al massimo 2 indizi',
        Misura.partite => 'Gioca $soglia partite',
        Misura.grado => 'Raggiungi il grado ${Progressi.gradi[soglia].$2}',
        Misura.stagioni => soglia == 1 ? 'Completa il pass di una stagione' : 'Completa il pass in $soglia stagioni',
        Misura.livello => 'Raggiungi il livello $soglia',
      };
}

int valoreMisura(Progressi p, Misura m) => switch (m) {
      Misura.risolti => p.vittorie,
      Misura.serie => p.recordSerie,
      Misura.perfetti => p.perfetti,
      Misura.pochiIndizi => p.risoltiConPoco,
      Misura.partite => p.partite,
      Misura.grado => p.gradoIndice,
      Misura.stagioni => _stagioniComplete(p),
      Misura.livello => p.livello,
    };

int _stagioniComplete(Progressi p) {
  var n = p.archivioStagioni.where((s) => p.stagioneN != s['n'] && ((s['livello'] ?? 0) as num) >= 20).length;
  if (Stagioni.livello(p.stagionePS) >= 20) n++;
  return n;
}

const _nomi = ['Prima connessione', 'Cartografo', 'Sesto senso', 'Fulmine', 'Corona astrale', 'Signore del tempo', 'Cristallo', 'Viaggiatore', 'Luna segreta', 'Eternità', 'Archivista', 'Precisione', 'Fiamma', 'Guardiano', 'Scopritore', 'Orbitante', 'Empatia', 'Ascensione', 'Portale', 'Oracolo', 'Aurora', 'Marea', 'Vetta', 'Titano', 'Stratega', 'Maschera', 'Caos', 'Diamante', 'Faro', 'Fenice'];
const _nomiAvatar = ['AEHTRA · Origine', 'NYX · Origine', 'ATLAS · Origine', 'NOVA · Origine', 'ECHO · Origine', 'LOKI · Origine', 'AEHTRA · Astrale', 'NYX · Astrale', 'ATLAS · Astrale', 'NOVA · Astrale', 'ECHO · Astrale', 'LOKI · Astrale', 'AEHTRA · Eclisse', 'NYX · Eclisse', 'ATLAS · Eclisse', 'NOVA · Eclisse', 'ECHO · Eclisse', 'LOKI · Eclisse', 'AEHTRA · Nebulosa', 'NYX · Nebulosa', 'ATLAS · Nebulosa', 'NOVA · Nebulosa', 'ECHO · Nebulosa', 'LOKI · Nebulosa', 'AEHTRA · Ascensione', 'NYX · Ascensione', 'ATLAS · Ascensione', 'NOVA · Ascensione', 'ECHO · Ascensione', 'LOKI · Ascensione'];
const _rarita = ['Comune', 'Comune', 'Comune', 'Comune', 'Comune', 'Non comune', 'Non comune', 'Non comune', 'Non comune', 'Non comune', 'Rara', 'Rara', 'Rara', 'Rara', 'Rara', 'Epica', 'Epica', 'Epica', 'Epica', 'Epica', 'Leggendaria', 'Leggendaria', 'Leggendaria', 'Leggendaria', 'Leggendaria', 'Mitica', 'Mitica', 'Infinity', 'Infinity', 'Infinity'];

// Badge: enigmi risolti, sempre di più.
const _sogliaBadge = [1, 3, 5, 10, 15, 25, 35, 50, 65, 80, 100, 125, 150, 175, 200, 250, 300, 350, 400, 500, 600, 750, 900, 1000, 1250, 1500, 2000, 2500, 3000, 4000];

// Medaglie: serie del Daily, colpi perfetti e enigmi con pochi indizi, sempre più difficili.
const _medaglie = <(Misura, int)>[
  (Misura.serie, 1), (Misura.perfetti, 1), (Misura.serie, 3), (Misura.pochiIndizi, 5), (Misura.perfetti, 3),
  (Misura.serie, 5), (Misura.perfetti, 5), (Misura.pochiIndizi, 15), (Misura.serie, 7), (Misura.perfetti, 10),
  (Misura.serie, 10), (Misura.pochiIndizi, 30), (Misura.perfetti, 15), (Misura.serie, 14), (Misura.pochiIndizi, 50),
  (Misura.perfetti, 25), (Misura.serie, 21), (Misura.pochiIndizi, 75), (Misura.perfetti, 35), (Misura.serie, 30),
  (Misura.pochiIndizi, 100), (Misura.perfetti, 50), (Misura.serie, 45), (Misura.pochiIndizi, 150), (Misura.perfetti, 75),
  (Misura.serie, 60), (Misura.pochiIndizi, 250),
  (Misura.perfetti, 150), (Misura.serie, 100), (Misura.pochiIndizi, 500),
];

// Trofei: partite giocate, gradi raggiunti e stagioni completate.
const _trofei = <(Misura, int)>[
  (Misura.partite, 5), (Misura.partite, 10), (Misura.grado, 1), (Misura.partite, 25), (Misura.partite, 50),
  (Misura.grado, 2), (Misura.partite, 75), (Misura.partite, 100), (Misura.grado, 3), (Misura.partite, 150),
  (Misura.stagioni, 1), (Misura.partite, 250), (Misura.grado, 4), (Misura.partite, 350), (Misura.grado, 5),
  (Misura.partite, 500), (Misura.stagioni, 2), (Misura.grado, 6), (Misura.partite, 750), (Misura.grado, 7),
  (Misura.partite, 1000), (Misura.stagioni, 3), (Misura.grado, 8), (Misura.partite, 1500), (Misura.grado, 9),
  (Misura.stagioni, 5), (Misura.partite, 2500),
  (Misura.grado, 10), (Misura.partite, 4000), (Misura.stagioni, 10),
];

/// Livello che sblocca la cornice o il ritratto Studio numero i (0..29).
const livelliStudio = [2, 3, 4, 5, 6, 8, 10, 12, 14, 16, 18, 20, 23, 26, 29, 32, 35, 38, 41, 44, 48, 52, 56, 60, 65, 70, 80, 90, 95, 99];

/// Prezzo in negozio per rarità (Leggendaria, Mitica e Infinity solo col livello: null).
int? prezzoStudio(String r) => switch (r) { 'Comune' => 150, 'Non comune' => 250, 'Rara' => 400, 'Epica' => 650, _ => null };

String _n(int i) => (i + 1).toString().padLeft(2, '0');

final premiBadge = [for (var i = 0; i < 30; i++) PremioStudio('badge_${_n(i)}', 'badge', _nomi[i], _rarita[i], Misura.risolti, _sogliaBadge[i])];
final premiMedaglie = [
  for (var i = 0; i < 30; i++) PremioStudio('medaglia_${_n(i)}', 'medaglie', _nomi[i], _rarita[i], _medaglie[i].$1, _medaglie[i].$2)
];
final premiTrofei = [for (var i = 0; i < 30; i++) PremioStudio('trofeo_${_n(i)}', 'trofei', _nomi[i], _rarita[i], _trofei[i].$1, _trofei[i].$2)];
final premiCornici = [
  for (var i = 0; i < 30; i++) PremioStudio('cornice_studio_${_n(i)}', 'cornici', _nomi[i], _rarita[i], Misura.livello, livelliStudio[i])
];
final premiRitratti = [
  for (var i = 0; i < 30; i++) PremioStudio('ritratto_studio_${_n(i)}', 'avatar', _nomiAvatar[i], _rarita[i], Misura.livello, livelliStudio[i])
];

/// Tutti i premi che si vincono giocando (bacheca) e quelli col livello (cornici, ritratti).
final premiBacheca = [...premiBadge, ...premiMedaglie, ...premiTrofei];
final premiTutti = [...premiBacheca, ...premiCornici, ...premiRitratti];

/// Un premio Studio di cornici o ritratti è tuo se l'hai comprato o se hai il livello.
bool premioPosseduto(Progressi p, PremioStudio x) => p.posseduti.contains(x.id) || x.vinto(p);

// ── Pacchetto Studio 4: titoli, sfondi del profilo, effetti di vittoria (col livello) ──

class TitoloStudio {
  final String id, testo;
  final int livello;
  const TitoloStudio(this.id, this.testo, this.livello);
}

const titoliStudio = [
  TitoloStudio('ts01', 'Esploratore', 1), TitoloStudio('ts02', 'Cartografo astrale', 5),
  TitoloStudio('ts03', 'Custode delle parole', 9), TitoloStudio('ts04', 'Mente acuta', 13),
  TitoloStudio('ts05', 'Tessitore di nessi', 18), TitoloStudio('ts06', 'Viandante cosmico', 22),
  TitoloStudio('ts07', 'Visionario', 27), TitoloStudio('ts08', 'Voce dell\'oracolo', 31),
  TitoloStudio('ts09', 'Maestro delle affinità', 36), TitoloStudio('ts10', 'Sentinella delle stelle', 40),
  TitoloStudio('ts11', 'Architetto mentale', 45), TitoloStudio('ts12', 'Custode del vuoto', 50),
  TitoloStudio('ts13', 'Anima di cristallo', 54), TitoloStudio('ts14', 'Leggenda astrale', 59),
  TitoloStudio('ts15', 'Erede delle nebulose', 63), TitoloStudio('ts16', 'Sovrano dei nodi', 68),
  TitoloStudio('ts17', 'Cosmo vivente', 72), TitoloStudio('ts18', 'Infinity', 77),
];

class SfondoProfilo {
  final String id, nome;
  final int livello;
  final Color colore;
  const SfondoProfilo(this.id, this.nome, this.livello, this.colore);
  String get immagine => 'assets/studio/profilo/$id.webp';
}

const sfondiProfilo = [
  SfondoProfilo('sp01', 'Aurora', 1, Color(0xFF8B5CF6)), SfondoProfilo('sp02', 'Eclissi', 6, Color(0xFFD45B93)),
  SfondoProfilo('sp03', 'Supernova', 12, Color(0xFFFFAC54)), SfondoProfilo('sp04', 'Abisso', 18, Color(0xFF3763D4)),
  SfondoProfilo('sp05', 'Zenit', 24, Color(0xFFE8C77B)), SfondoProfilo('sp06', 'Nebulosa', 30, Color(0xFFD78AFF)),
  SfondoProfilo('sp07', 'Quasar', 36, Color(0xFF7EE9FF)), SfondoProfilo('sp08', 'Orione', 42, Color(0xFFEF8CBD)),
  SfondoProfilo('sp09', 'Alba', 48, Color(0xFFFFD38D)), SfondoProfilo('sp10', 'Singolarità', 54, Color(0xFFA4A1FF)),
  SfondoProfilo('sp11', 'Prisma', 60, Color(0xFF72F0DA)), SfondoProfilo('sp12', 'Infinity', 66, Color(0xFFE9EDFF)),
];

class EffettoVittoria {
  final String id, nome;
  final int livello;
  final Color colore;
  const EffettoVittoria(this.id, this.nome, this.livello, this.colore);
  static EffettoVittoria per(String id) => effettiVittoria.firstWhere((e) => e.id == id, orElse: () => effettiVittoria.first);
}

const effettiVittoria = [
  EffettoVittoria('e1', 'Aurora', 1, Color(0xFF8B5CF6)), EffettoVittoria('e2', 'Eclissi', 9, Color(0xFFD45B93)),
  EffettoVittoria('e3', 'Supernova', 18, Color(0xFFFFAC54)), EffettoVittoria('e4', 'Abisso', 27, Color(0xFF3763D4)),
  EffettoVittoria('e5', 'Zenit', 36, Color(0xFFE8C77B)), EffettoVittoria('e6', 'Nebulosa', 45, Color(0xFFD78AFF)),
  EffettoVittoria('e7', 'Quasar', 54, Color(0xFF7EE9FF)), EffettoVittoria('e8', 'Orione', 63, Color(0xFFEF8CBD)),
];
