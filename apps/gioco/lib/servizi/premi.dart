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

  String get immagine => 'assets/studio/$categoria/${id.split('_').last}.webp';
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
const _nomiAvatar = ['AETHRA · Origine', 'NYX · Origine', 'ATLAS · Origine', 'NOVA · Origine', 'ECHO · Origine', 'LOKI · Origine', 'AETHRA · Astrale', 'NYX · Astrale', 'ATLAS · Astrale', 'NOVA · Astrale', 'ECHO · Astrale', 'LOKI · Astrale', 'AETHRA · Eclisse', 'NYX · Eclisse', 'ATLAS · Eclisse', 'NOVA · Eclisse', 'ECHO · Eclisse', 'LOKI · Eclisse', 'AETHRA · Nebulosa', 'NYX · Nebulosa', 'ATLAS · Nebulosa', 'NOVA · Nebulosa', 'ECHO · Nebulosa', 'LOKI · Nebulosa', 'AETHRA · Ascensione', 'NYX · Ascensione', 'ATLAS · Ascensione', 'NOVA · Ascensione', 'ECHO · Ascensione', 'LOKI · Ascensione'];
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

final premiBadge = [
  for (var i = 0; i < 30; i++) PremioStudio('badge_${_n(i)}', 'badge', _nomi[i], _rarita[i], Misura.risolti, _sogliaBadge[i]),
  ..._studio6('badge', 'badge', _nomi6B, (_) => Misura.risolti, _rBadge),
];
final premiMedaglie = [
  for (var i = 0; i < 30; i++) PremioStudio('medaglia_${_n(i)}', 'medaglie', _nomi[i], _rarita[i], _medaglie[i].$1, _medaglie[i].$2),
  ..._studio6('medaglia', 'medaglie', _nomi6M, (i) => const [Misura.serie, Misura.perfetti, Misura.pochiIndizi][i % 3], _rMedaglie),
];
final premiTrofei = [
  for (var i = 0; i < 30; i++) PremioStudio('trofeo_${_n(i)}', 'trofei', _nomi[i], _rarita[i], _trofei[i].$1, _trofei[i].$2),
  ..._studio6('trofeo', 'trofei', _nomi6T, (_) => Misura.partite, _rTrofei),
];
final premiCornici = [
  for (var i = 0; i < 30; i++) PremioStudio('cornice_studio_${_n(i)}', 'cornici', _nomi[i], _rarita[i], Misura.livello, livelliStudio[i]),
  ..._studio6('cornice_studio', 'cornici', _nomi6C, (_) => Misura.livello, _rCornici),
];
final premiRitratti = [
  for (var i = 0; i < 30; i++) PremioStudio('ritratto_studio_${_n(i)}', 'avatar', _nomiAvatar[i], _rarita[i], Misura.livello, livelliStudio[i]),
  ..._studio6('ritratto_studio', 'avatar', _nomi6A, (_) => Misura.livello, _rRitratti),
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
  // pacchetto Studio 6
  SfondoProfilo('sp13', 'Cometa', 3, Color(0xFFFFE67F)),
  SfondoProfilo('sp14', 'Pulsar', 8, Color(0xFFFF99C8)),
  SfondoProfilo('sp15', 'Vortice', 15, Color(0xFF7FFFFF)),
  SfondoProfilo('sp16', 'Solstizio', 21, Color(0xFFA8B9FF)),
  SfondoProfilo('sp17', 'Equinozio', 27, Color(0xFFFFFFC6)),
  SfondoProfilo('sp18', 'Aurora boreale', 33, Color(0xFFFFFFFF)),
  SfondoProfilo('sp19', 'Meteora', 39, Color(0xFFDA9AFF)),
  SfondoProfilo('sp20', 'Andromeda', 44, Color(0xFFFF9E72)),
  SfondoProfilo('sp21', 'Cassiopea', 50, Color(0xFF9BF9FF)),
  SfondoProfilo('sp22', 'Lira', 56, Color(0xFFE8B2FF)),
  SfondoProfilo('sp23', 'Vega', 62, Color(0xFFFFE67F)),
  SfondoProfilo('sp24', 'Sirio', 68, Color(0xFFFF99C8)),
  SfondoProfilo('sp25', 'Polaris', 72, Color(0xFF7FFFFF)),
  SfondoProfilo('sp26', 'Antares', 78, Color(0xFFA8B9FF)),
  SfondoProfilo('sp27', 'Altair', 84, Color(0xFFFFFFC5)),
  SfondoProfilo('sp28', 'Deneb', 90, Color(0xFFFFFFFF)),
  SfondoProfilo('sp29', 'Betelgeuse', 95, Color(0xFFD99AFF)),
  SfondoProfilo('sp30', 'Costellazione', 99, Color(0xFFFF9E72)),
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
const _nomi6B = <(String, String)>[('Stella · Eclissi', 'Rara'), ('Connessione · Supernova', 'Rara'), ('Occhio · Zenit', 'Rara'), ('Fulmine · Nebulosa', 'Rara'), ('Corona · Quasar', 'Rara'), ('Clessidra · Alba', 'Rara'), ('Cristallo · Singolarità', 'Rara'), ('Cometa · Prisma', 'Rara'), ('Luna · Pulsar', 'Rara'), ('Infinito · Vortice', 'Rara'), ('Libro · Cometa', 'Rara'), ('Bersaglio · Equinozio', 'Rara'), ('Fiamma · Andromeda', 'Rara'), ('Scudo · Antares', 'Epica'), ('Chiave · Vega', 'Epica'), ('Pianeta · Lyra', 'Epica'), ('Cuore · Pegaso', 'Epica'), ('Ali · Fenice', 'Epica'), ('Portale · Astra', 'Epica'), ('Oracolo · Nadir', 'Epica'), ('Sole · Miraggio', 'Epica'), ('Onda · Oltre', 'Epica'), ('Montagna · Nexus', 'Epica'), ('Clava · Luce', 'Epica'), ('Labirinto · Iride', 'Epica'), ('Maschera · Corona', 'Epica'), ('Spirale · Marea', 'Epica'), ('Diamante · Tempesta', 'Epica'), ('Faro · Nova', 'Leggendaria'), ('Fenice · Aurora', 'Leggendaria'), ('Stella · Eclissi', 'Leggendaria'), ('Connessione · Supernova', 'Leggendaria'), ('Occhio · Zenit', 'Leggendaria'), ('Fulmine · Nebulosa', 'Leggendaria'), ('Corona · Quasar', 'Leggendaria'), ('Clessidra · Alba', 'Leggendaria'), ('Cristallo · Singolarità', 'Leggendaria'), ('Cometa · Prisma', 'Leggendaria'), ('Luna · Pulsar', 'Leggendaria'), ('Infinito · Vortice', 'Leggendaria'), ('Libro · Cometa', 'Leggendaria'), ('Bersaglio · Equinozio', 'Leggendaria'), ('Fiamma · Andromeda', 'Mitica'), ('Scudo · Antares', 'Mitica'), ('Chiave · Vega', 'Mitica'), ('Pianeta · Lyra', 'Mitica'), ('Cuore · Pegaso', 'Mitica'), ('Ali · Fenice', 'Mitica'), ('Portale · Astra', 'Mitica'), ('Oracolo · Nadir', 'Mitica'), ('Sole · Miraggio', 'Mitica'), ('Onda · Oltre', 'Mitica'), ('Montagna · Nexus', 'Mitica'), ('Clava · Luce', 'Mitica'), ('Labirinto · Iride', 'Mitica'), ('Maschera · Corona', 'Mitica'), ('Spirale · Marea', 'Infinity'), ('Diamante · Tempesta', 'Infinity'), ('Faro · Nova', 'Infinity'), ('Fenice · Aurora', 'Infinity'), ('Stella · Eclissi', 'Infinity'), ('Connessione · Supernova', 'Infinity'), ('Occhio · Zenit', 'Infinity'), ('Fulmine · Nebulosa', 'Infinity'), ('Corona · Quasar', 'Infinity'), ('Clessidra · Alba', 'Infinity'), ('Cristallo · Singolarità', 'Infinity'), ('Cometa · Prisma', 'Infinity'), ('Luna · Pulsar', 'Infinity'), ('Infinito · Vortice', 'Infinity')];
const _nomi6M = <(String, String)>[('Stella · Eclissi', 'Rara'), ('Connessione · Supernova', 'Rara'), ('Occhio · Zenit', 'Rara'), ('Fulmine · Nebulosa', 'Rara'), ('Corona · Quasar', 'Rara'), ('Clessidra · Alba', 'Rara'), ('Cristallo · Singolarità', 'Rara'), ('Cometa · Prisma', 'Rara'), ('Luna · Pulsar', 'Rara'), ('Infinito · Vortice', 'Rara'), ('Libro · Cometa', 'Rara'), ('Bersaglio · Equinozio', 'Rara'), ('Fiamma · Andromeda', 'Rara'), ('Scudo · Antares', 'Epica'), ('Chiave · Vega', 'Epica'), ('Pianeta · Lyra', 'Epica'), ('Cuore · Pegaso', 'Epica'), ('Ali · Fenice', 'Epica'), ('Portale · Astra', 'Epica'), ('Oracolo · Nadir', 'Epica'), ('Sole · Miraggio', 'Epica'), ('Onda · Oltre', 'Epica'), ('Montagna · Nexus', 'Epica'), ('Clava · Luce', 'Epica'), ('Labirinto · Iride', 'Epica'), ('Maschera · Corona', 'Epica'), ('Spirale · Marea', 'Epica'), ('Diamante · Tempesta', 'Epica'), ('Faro · Nova', 'Leggendaria'), ('Fenice · Aurora', 'Leggendaria'), ('Stella · Eclissi', 'Leggendaria'), ('Connessione · Supernova', 'Leggendaria'), ('Occhio · Zenit', 'Leggendaria'), ('Fulmine · Nebulosa', 'Leggendaria'), ('Corona · Quasar', 'Leggendaria'), ('Clessidra · Alba', 'Leggendaria'), ('Cristallo · Singolarità', 'Leggendaria'), ('Cometa · Prisma', 'Leggendaria'), ('Luna · Pulsar', 'Leggendaria'), ('Infinito · Vortice', 'Leggendaria'), ('Libro · Cometa', 'Leggendaria'), ('Bersaglio · Equinozio', 'Leggendaria'), ('Fiamma · Andromeda', 'Mitica'), ('Scudo · Antares', 'Mitica'), ('Chiave · Vega', 'Mitica'), ('Pianeta · Lyra', 'Mitica'), ('Cuore · Pegaso', 'Mitica'), ('Ali · Fenice', 'Mitica'), ('Portale · Astra', 'Mitica'), ('Oracolo · Nadir', 'Mitica'), ('Sole · Miraggio', 'Mitica'), ('Onda · Oltre', 'Mitica'), ('Montagna · Nexus', 'Mitica'), ('Clava · Luce', 'Mitica'), ('Labirinto · Iride', 'Mitica'), ('Maschera · Corona', 'Mitica'), ('Spirale · Marea', 'Infinity'), ('Diamante · Tempesta', 'Infinity'), ('Faro · Nova', 'Infinity'), ('Fenice · Aurora', 'Infinity'), ('Stella · Eclissi', 'Infinity'), ('Connessione · Supernova', 'Infinity'), ('Occhio · Zenit', 'Infinity'), ('Fulmine · Nebulosa', 'Infinity'), ('Corona · Quasar', 'Infinity'), ('Clessidra · Alba', 'Infinity'), ('Cristallo · Singolarità', 'Infinity'), ('Cometa · Prisma', 'Infinity'), ('Luna · Pulsar', 'Infinity'), ('Infinito · Vortice', 'Infinity')];
const _nomi6T = <(String, String)>[('Stella · Eclissi', 'Epica'), ('Connessione · Supernova', 'Epica'), ('Occhio · Zenit', 'Epica'), ('Fulmine · Nebulosa', 'Epica'), ('Corona · Quasar', 'Epica'), ('Clessidra · Alba', 'Leggendaria'), ('Cristallo · Singolarità', 'Leggendaria'), ('Cometa · Prisma', 'Leggendaria'), ('Luna · Pulsar', 'Leggendaria'), ('Infinito · Vortice', 'Leggendaria'), ('Libro · Cometa', 'Leggendaria'), ('Bersaglio · Equinozio', 'Leggendaria'), ('Fiamma · Andromeda', 'Leggendaria'), ('Scudo · Antares', 'Mitica'), ('Chiave · Vega', 'Mitica'), ('Pianeta · Lyra', 'Mitica'), ('Cuore · Pegaso', 'Mitica'), ('Ali · Fenice', 'Mitica'), ('Portale · Astra', 'Mitica'), ('Oracolo · Nadir', 'Mitica'), ('Sole · Miraggio', 'Mitica'), ('Onda · Oltre', 'Mitica'), ('Montagna · Nexus', 'Infinity'), ('Clava · Luce', 'Infinity'), ('Labirinto · Iride', 'Infinity'), ('Maschera · Corona', 'Infinity'), ('Spirale · Marea', 'Infinity'), ('Diamante · Tempesta', 'Infinity'), ('Faro · Nova', 'Infinity'), ('Fenice · Aurora', 'Infinity')];
const _nomi6C = <(String, String)>[('Stella · Eclissi', 'Epica'), ('Connessione · Supernova', 'Epica'), ('Occhio · Zenit', 'Epica'), ('Fulmine · Nebulosa', 'Epica'), ('Corona · Quasar', 'Epica'), ('Clessidra · Alba', 'Leggendaria'), ('Cristallo · Singolarità', 'Leggendaria'), ('Cometa · Prisma', 'Leggendaria'), ('Luna · Pulsar', 'Leggendaria'), ('Infinito · Vortice', 'Leggendaria'), ('Libro · Cometa', 'Leggendaria'), ('Bersaglio · Equinozio', 'Leggendaria'), ('Fiamma · Andromeda', 'Leggendaria'), ('Scudo · Antares', 'Mitica'), ('Chiave · Vega', 'Mitica'), ('Pianeta · Lyra', 'Mitica'), ('Cuore · Pegaso', 'Mitica'), ('Ali · Fenice', 'Mitica'), ('Portale · Astra', 'Mitica'), ('Oracolo · Nadir', 'Mitica'), ('Sole · Miraggio', 'Mitica'), ('Onda · Oltre', 'Mitica'), ('Montagna · Nexus', 'Infinity'), ('Clava · Luce', 'Infinity'), ('Labirinto · Iride', 'Infinity'), ('Maschera · Corona', 'Infinity'), ('Spirale · Marea', 'Infinity'), ('Diamante · Tempesta', 'Infinity'), ('Faro · Nova', 'Infinity'), ('Fenice · Aurora', 'Infinity')];
const _nomi6A = <(String, String)>[('AETHRA · Nebulosa', 'Rara'), ('NYX · Nebulosa', 'Rara'), ('ATLAS · Nebulosa', 'Rara'), ('NOVA · Nebulosa', 'Rara'), ('ECHO · Nebulosa', 'Rara'), ('LOKI · Quasar', 'Rara'), ('AETHRA · Quasar', 'Rara'), ('NYX · Quasar', 'Rara'), ('ATLAS · Quasar', 'Rara'), ('NOVA · Quasar', 'Rara'), ('ECHO · Quasar', 'Rara'), ('LOKI · Orione', 'Rara'), ('AETHRA · Orione', 'Rara'), ('NYX · Orione', 'Epica'), ('ATLAS · Orione', 'Epica'), ('NOVA · Orione', 'Epica'), ('ECHO · Orione', 'Epica'), ('LOKI · Alba', 'Epica'), ('AETHRA · Alba', 'Epica'), ('NYX · Alba', 'Epica'), ('ATLAS · Alba', 'Epica'), ('NOVA · Alba', 'Epica'), ('ECHO · Alba', 'Epica'), ('LOKI · Singolarità', 'Epica'), ('AETHRA · Singolarità', 'Epica'), ('NYX · Singolarità', 'Epica'), ('ATLAS · Singolarità', 'Epica'), ('NOVA · Singolarità', 'Epica'), ('ECHO · Singolarità', 'Leggendaria'), ('LOKI · Prisma', 'Leggendaria'), ('AETHRA · Prisma', 'Leggendaria'), ('NYX · Prisma', 'Leggendaria'), ('ATLAS · Prisma', 'Leggendaria'), ('NOVA · Prisma', 'Leggendaria'), ('ECHO · Prisma', 'Leggendaria'), ('LOKI · Infinity', 'Leggendaria'), ('AETHRA · Infinity', 'Leggendaria'), ('NYX · Infinity', 'Leggendaria'), ('ATLAS · Infinity', 'Leggendaria'), ('NOVA · Infinity', 'Leggendaria'), ('ECHO · Infinity', 'Leggendaria'), ('LOKI · Pulsar', 'Leggendaria'), ('AETHRA · Pulsar', 'Mitica'), ('NYX · Pulsar', 'Mitica'), ('ATLAS · Pulsar', 'Mitica'), ('NOVA · Pulsar', 'Mitica'), ('ECHO · Pulsar', 'Mitica'), ('LOKI · Vortice', 'Mitica'), ('AETHRA · Vortice', 'Mitica'), ('NYX · Vortice', 'Mitica'), ('ATLAS · Vortice', 'Mitica'), ('NOVA · Vortice', 'Mitica'), ('ECHO · Vortice', 'Mitica'), ('LOKI · Cometa', 'Mitica'), ('AETHRA · Cometa', 'Mitica'), ('NYX · Cometa', 'Mitica'), ('ATLAS · Cometa', 'Infinity'), ('NOVA · Cometa', 'Infinity'), ('ECHO · Cometa', 'Infinity'), ('LOKI · Solstizio', 'Infinity'), ('AETHRA · Solstizio', 'Infinity'), ('NYX · Solstizio', 'Infinity'), ('ATLAS · Solstizio', 'Infinity'), ('NOVA · Solstizio', 'Infinity'), ('ECHO · Solstizio', 'Infinity'), ('LOKI · Equinozio', 'Infinity'), ('AETHRA · Equinozio', 'Infinity'), ('NYX · Equinozio', 'Infinity'), ('ATLAS · Equinozio', 'Infinity'), ('NOVA · Equinozio', 'Infinity')];

// ── Pacchetto Studio 6: altri 270 premi, con traguardi lunghi per chi gioca tanto ──
// Ogni rarità ha un intervallo di soglie; i premi della stessa rarità lo coprono in ordine.

typedef _Intervalli = Map<String, (int, int)>;
const _Intervalli _rBadge = {'Rara': (60, 190), 'Epica': (220, 480), 'Leggendaria': (550, 1400), 'Mitica': (1600, 4500), 'Infinity': (5000, 10000)};
const _Intervalli _rTrofei = {'Epica': (600, 900), 'Leggendaria': (1100, 2200), 'Mitica': (2600, 5000), 'Infinity': (5500, 10000)};
const _Intervalli _rCornici = {'Epica': (42, 50), 'Leggendaria': (52, 66), 'Mitica': (68, 84), 'Infinity': (86, 99)};
const _Intervalli _rRitratti = {'Rara': (10, 30), 'Epica': (32, 50), 'Leggendaria': (52, 68), 'Mitica': (70, 86), 'Infinity': (88, 99)};
// medaglie: la soglia dipende anche dalla misura (serie, colpi perfetti, pochi indizi)
const _rMedaglieMisura = <Misura, _Intervalli>{
  Misura.serie: {'Rara': (8, 25), 'Epica': (28, 55), 'Leggendaria': (60, 120), 'Mitica': (130, 250), 'Infinity': (270, 365)},
  Misura.perfetti: {'Rara': (8, 30), 'Epica': (32, 70), 'Leggendaria': (80, 160), 'Mitica': (180, 350), 'Infinity': (400, 800)},
  Misura.pochiIndizi: {'Rara': (20, 90), 'Epica': (110, 240), 'Leggendaria': (260, 600), 'Mitica': (650, 1500), 'Infinity': (1600, 3000)},
};
const _Intervalli _rMedaglie = {};

int _tonda(double v) {
  final passo = v >= 1000 ? 50 : v >= 100 ? 10 : v >= 20 ? 5 : 1;
  return ((v / passo).round() * passo).clamp(1, 1 << 30);
}

List<PremioStudio> _studio6(String prefisso, String cartella, List<(String, String)> voci, Misura Function(int) misura, _Intervalli intervalli) {
  final out = <PremioStudio>[];
  for (var i = 0; i < voci.length; i++) {
    final (nome, rar) = voci[i];
    final m = misura(i);
    final tabella = intervalli.isEmpty ? _rMedaglieMisura[m]! : intervalli;
    final (lo, hi) = tabella[rar] ?? (1, 1);
    // posizione del premio tra quelli della stessa rarità (e, per le medaglie, della stessa misura)
    final stessi = [for (var j = 0; j < voci.length; j++) if (voci[j].$2 == rar && misura(j) == m) j];
    final k = stessi.indexOf(i), n = stessi.length;
    final v = n <= 1 ? lo.toDouble() : lo + (hi - lo) * k / (n - 1);
    out.add(PremioStudio('${prefisso}_${(31 + i).toString().padLeft(3, '0')}', cartella, nome, rar, m, _tonda(v)));
  }
  return out;
}
