# Struttura dell'app nativa di AFFINITY

```
packages/aehtra_core/   il cervello di Aehtra, senza schermate (Dart puro)
  lib/src/aehtra.dart     Aehtra: decide come rispondere (memoria → rete → Maestro)
  lib/src/memoria.dart    ciò che ha imparato (stesse chiavi della 0.3: nulla si perde)
  lib/src/nlm.dart        rete linguistica int8 (gira in un isolate)
  lib/src/contenuti.dart  file aggiornati dal server con controllo sha256
  lib/src/server.dart     Maestro, lezioni, contenuti
  lib/src/archivio.dart   dove salvare (telefono, oppure memoria per i test)
  test/                   prove automatiche, girano a ogni push
apps/lab/               l'app di oggi: chat per far crescere Aehtra
  lib/schermate/          chat e bolle
  lib/servizi/avvio.dart  collega Aehtra al telefono
  lib/tema.dart           colori
apps/gioco/             (prossimo) il gioco per i giocatori, IA invisibile
```

Regole:
- Le schermate non decidono niente: chiedono ad Aehtra (`rispondi`, `scaricaLezioni`, `aggiornaFile`).
- Bot e personaggi andranno in `aehtra_core`, sotto Aehtra.
- Il Gioco userà lo stesso `aehtra_core` in sola lettura.
- Quando arriverà il modello affinato (Qwen), cambia solo `aehtra_core`; Aehtra non si elimina.
- GitHub Actions: prima le prove (`verifica`), poi Android e iOS. Le Release si creano solo dal ramo `app-nativa`.
