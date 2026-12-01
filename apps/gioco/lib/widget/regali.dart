import 'package:flutter/material.dart';
import '../servizi/account.dart';
import '../tema.dart';
import 'avatar.dart';
import 'collezione.dart';
import '../servizi/posta.dart';

String _nomeOggetto(String id) {
  for (final c in Cornice.tutte) {
    if (c.id == id) return 'Cornice «${c.nome}»';
  }
  for (final t in [...Titolo.tutti, ...Titolo.premi]) {
    if (t.id == id) return 'Titolo «${t.testo}»';
  }
  for (final r in Ritratto.tutti) {
    if (r.id == id) return 'Ritratto ${r.nome}';
  }
  for (final t in Trofeo.tutti) {
    if (t.id == id) return '🏆 ${t.nome}';
  }
  return id;
}

/// Finestra «Regalo da AFFINITY» con tutto quello che è arrivato.
Future<void> mostraRegali(BuildContext context, List<Regalo> regali) {
  final monete = regali.fold<int>(0, (s, r) => s + r.monete);
  final gettoni = regali.fold<int>(0, (s, r) => s + r.gettoni);
  final scudi = regali.fold<int>(0, (s, r) => s + r.scudi);
  final punti = regali.fold<int>(0, (s, r) => s + r.punti);
  final soloMessaggi = monete + scudi + punti + regali.fold<int>(0, (s, r) => s + r.gettoni) == 0 && regali.every((r) => r.oggetto.isEmpty);
  final oggetti = [for (final r in regali) if (r.oggetto.isNotEmpty) _nomeOggetto(r.oggetto)];
  final messaggi = [for (final r in regali) if (r.messaggio.isNotEmpty) r.messaggio];
  return showDialog<void>(
    context: context,
    builder: (c) => Dialog(
      backgroundColor: Colors.transparent,
      child: Pannello(
        raggio: 22,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(soloMessaggi ? '✉️' : '🎁', style: const TextStyle(fontSize: 54)),
          const SizedBox(height: 6),
          Text(soloMessaggi ? 'Un messaggio per te' : (regali.length == 1 ? 'Un regalo per te!' : '${regali.length} regali per te!'), style: serif(24)),
          const SizedBox(height: 4),
          const Text('da AFFINITY', style: TextStyle(color: kSmorto)),
          const SizedBox(height: 16),
          if (monete > 0) Monete(monete, dimensione: 26),
          if (punti > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('✨ +$punti punti', style: const TextStyle(color: kOroChiaro, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          if (gettoni > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('🎟 $gettoni gettoni indizio', style: const TextStyle(color: kCiano, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          if (scudi > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('🛡 $scudi ${scudi == 1 ? 'scudo' : 'scudi'} serie',
                  style: const TextStyle(color: Color(0xFFFFB566), fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          for (final o in oggetti)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(o, style: const TextStyle(color: kCiano, fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          for (final m in messaggi)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('«$m»',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kTesto, fontSize: 15, fontStyle: FontStyle.italic, height: 1.35)),
            ),
          const SizedBox(height: 18),
          PulsanteOro('Grazie!', altezza: 46, dimensione: 16, onTap: () => Navigator.pop(c)),
        ]),
      ),
    ),
  );
}

/// Un regalo diventa una lettera della Posta (già accreditato: si legge quando si vuole).
Lettera letteraDaRegalo(Regalo r) {
  final cose = [
    if (r.punti > 0) '+${r.punti} punti',
    if (r.gettoni > 0) '${r.gettoni} gettoni indizio',
    if (r.scudi > 0) '${r.scudi} ${r.scudi == 1 ? 'scudo' : 'scudi'} serie',
    if (r.oggetto.isNotEmpty) _nomeOggetto(r.oggetto),
  ];
  final solo = r.monete == 0 && cose.isEmpty;
  return Lettera(
    id: 'regalo-${r.id}',
    tipo: solo ? 'avviso' : 'regalo',
    titolo: solo ? 'Un messaggio da AFFINITY' : 'Un regalo da AFFINITY',
    testo: [
      if (r.messaggio.isNotEmpty) '«${r.messaggio}»',
      if (cose.isNotEmpty) 'Ricevuto: ${cose.join(' · ')}.' else if (!solo) 'Già aggiunto al tuo saldo.',
    ].join('\n'),
    monete: r.monete,
  );
}
