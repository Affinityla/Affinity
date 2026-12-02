# AFFINITY

Il ramo di sviluppo e distribuzione è **main**. Qui convivono app mobile, gioco web e Worker.

[Scarica AFFINITY per iPhone](https://github.com/Affinityla/Affinity/releases/latest) · [Guarda le schermate Flutter](docs/grafica/Interfaccia-AFFINITY.webp) · [Apri le compilazioni e le gallerie](https://github.com/Affinityla/Affinity/actions/workflows/build-gioco.yml)

| Componente | Percorso |
| --- | --- |
| App Flutter per iOS e Android | `apps/gioco` |
| Schermate e componenti | `apps/gioco/lib/schermate`, `apps/gioco/lib/widget` |
| Motore Dart degli enigmi | `packages/motore_gioco` |
| Gioco web, contenuti e moduli | `index.html`, `contenuti`, `modules` |
| Worker, API e dati condivisi | `eco/worker_avventure.js` (ingresso Cloudflare), `worker.js`, `eco`, `wrangler.jsonc` |
| Prove Worker | `test` |

La compilazione mobile parte da GitHub Actions con `build-gioco`. Le modifiche all’app o al motore su `main` avviano le prove, la galleria e la compilazione iOS. Android si può selezionare nell’avvio manuale dello stesso workflow. La release iOS contiene `AFFINITY.ipa` e identifica il commit di origine. Il numero di build combina la base nel pubspec e il numero progressivo del workflow.

Il client usa la libreria condivisa `aehtra_core` del repository Affinityla/Aehtra. Per il Worker si esegue `npm test` dalla radice. Il binding Cloudflare e le migrazioni dei dati sono configurati in `wrangler.jsonc`.
