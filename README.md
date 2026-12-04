# Allusive

Il ramo di sviluppo e distribuzione è **main**. Qui convivono app mobile, gioco web e Worker.

[Build iPhone e gallerie di Allusive](https://github.com/Affinityla/Affinity/actions/workflows/build-gioco.yml)

| Componente | Percorso |
| --- | --- |
| Client Flutter condiviso per iOS, Android e web | `apps/gioco` |
| Schermate e componenti | `apps/gioco/lib/schermate`, `apps/gioco/lib/widget` |
| Motore Dart degli enigmi | `packages/motore_gioco` |
| Avvio e distribuzione web | `apps/gioco/web`, `gioco`, `index.html` |
| Worker, API e dati condivisi | `eco/worker_avventure.js` (ingresso Cloudflare), `worker.js`, `eco`, `wrangler.jsonc` |
| Prove Worker | `test` |

La compilazione mobile parte da GitHub Actions con `build-gioco`. Le modifiche all’app o al motore su `main` avviano le prove, la galleria e la compilazione iOS. Android si può selezionare nell’avvio manuale dello stesso workflow. L’artefatto iOS `Allusive-iOS` contiene `Allusive.ipa`. La pagina della compilazione identifica il commit di origine. Il numero di build combina la base nel pubspec e il numero progressivo del workflow.

Il workflow `Allusive Web` compila le schermate Flutter e aggiorna su `main` il runtime servito dal Worker alla radice del sito. Wrangler prepara le immagini, i suoni, i caratteri e gli archivi dagli stessi file sorgente usati per iOS.

Il client usa la libreria condivisa `aehtra_core` del repository Affinityla/Aehtra. Per il Worker si esegue `npm test` dalla radice. Il binding Cloudflare e le migrazioni dei dati sono configurati in `wrangler.jsonc`.
