# Struttura dell'app nativa di AFFINITY

```
packages/aehtra_core/   il cervello di Aehtra, senza schermate (Dart puro)
  lib/src/aehtra.dart     Aehtra: risponde con il suo modello; senza collegamento memoria → piccola rete
  lib/src/modello.dart    il modello di Aehtra (Qwen3-8B affinato) sul server RunPod, API compatibile OpenAI
  lib/src/memoria.dart    ciò che ha imparato (stesse chiavi della 0.3: nulla si perde)
  lib/src/nlm.dart        rete linguistica int8 (gira in un isolate)
  lib/src/contenuti.dart  file aggiornati dal server con controllo sha256
  lib/src/server.dart     server Cloudflare (contenuti scaricabili)
  lib/src/archivio.dart   dove salvare (telefono, oppure memoria per i test)
  test/                   prove automatiche, girano a ogni push
apps/lab/               l'app di oggi: chat per far crescere Aehtra
  lib/schermate/          chat e bolle
  lib/servizi/avvio.dart  collega Aehtra al telefono
  lib/tema.dart           colori
apps/gioco/             (prossimo) il gioco per i giocatori, IA invisibile
```

Regole:
- Le schermate non decidono niente: chiedono ad Aehtra (`rispondi`, `aggiornaFile`).
- Il Maestro non c'è più: Aehtra È il modello Qwen affinato. L'indirizzo del server si imposta toccando il titolo della chat.
- Bot e personaggi andranno in `aehtra_core`, sotto Aehtra.
- Il Gioco userà lo stesso `aehtra_core` in sola lettura.
- GitHub Actions: prima le prove (`verifica`), poi Android e iOS. Le Release si creano solo dal ramo `app-nativa`.
