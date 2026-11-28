# AFFINITY Neural Core 1.0

Rete neurale per l'IA interna di AFFINITY. Gira solo sul dispositivo, senza server, chiavi API o costi.

## Come funziona
1. **Encoder pre-addestrato** (offline): porta i vettori a 300 dimensioni del gioco in uno spazio di affinità a 64 dimensioni, addestrato con 114.079 collegamenti di WordNet 3.0 (sinonimi, iperonimi, parte-di, ecc.) e di geografia (città → paese → continente).
2. **Residuo plastico per nodo**: ogni parola può imparare un piccolo vettore dalle partite. Vettore effettivo = normalizza(base + residuo). Il modello base non cambia mai.
3. **Proposte**: `propose(parola)` suggerisce nuovi legami, sempre con `status: 'unverified'`. Diventano affidabili solo se le partite li confermano.

## Risultati misurati (archi nascosti, ranking tra 30.399 nodi)
| | Hits@10 | MRR |
|---|---|---|
| Vettori grezzi (baseline) | 0,166 | 0,096 |
| Rete, parole già nel grafo | 0,465 | 0,278 |
| Rete, parole mai viste in training | 0,208 | 0,101 |

Per le parole nuove il miglioramento è modesto: la rete le capisce meglio dei vettori grezzi, ma non fa miracoli.

## File
- `affinity-neural.js` modulo (browser e Node)
- `affinity-neural-emb.bin` 197.672 parole × 64 int8 (12,6 MB)
- `affinity-neural-words.json`, `-edges.bin`, `-lemma.bin`, `-weights.bin`, `-meta.json`
- `affinity-neural-bridge.js` collega il modulo a `NeuralMemory.observe` del gioco
- `affinity-neural-puzzles.js` + `affinity-neural-clue-pca128.bin` valutatore di enigmi (vedi sotto)
- `mappa-neurale.html` mappa a rete con gesture (vedi sotto)
- `test_neural.js`, `test_puzzles.js` test (`node test_neural.js`)

## Uso
```js
const net = await AffinityNeural.load({ url: './neural/' });
net.neighbors('gatto', 8);        // vicini
net.propose('gatto', 5);          // nuovi legami non verificati
net.observe('gatto','micio',1,1); // 1 = confermato, 0 = respinto
localStorage.x = JSON.stringify(net.exportState());
```

## Limiti
- Il ponte con il gioco è provato solo con una simulazione in Node, non nel gioco reale.
- Con un solo giocatore la crescita è lenta; la ripetizione di conferme è limitata da un tetto di saturazione.
- Il vocabolario del gioco deve restare identico (controllo di firma integrato).
- Licenze dei dati: WordNet 3.0, Morph-it (LGPL), Natural Earth (pubblico dominio), GeoNames (CC BY).

## Valutatore di enigmi (sostituisce il collaudo continuo dei bot)
`AffinityPuzzles.assess(bersaglio, 5 indizi)` stima in un solo passo se un enigma sarà troppo difficile o ambiguo, senza far giocare i bot.
Mostra anche come cambia la posizione del bersaglio indizio dopo indizio e quali parole "rivali" competono con lui.
`AffinityPuzzles.refine(bersaglio, candidati)` sceglie e ordina 5 indizi tra molti candidati.

**Come è stato validato:** sui risultati reali dei tuoi bot (342 enigmi, 84 con almeno 3 sconfitte su 5).
- AUC 0,853 in JS (0,845 in validazione incrociata). Segnalando il 20% di enigmi più rischiosi si trova il 56% dei fallimenti (precisione 69%, contro 25% a caso).
- I vettori originali a 300 dimensioni fanno leggermente meglio (AUC 0,887) ma pesano 59 MB; qui si usa una versione compressa a 128 dimensioni.
- Lo spazio della rete di affinità, da solo, predice peggio (AUC 0,783): è addestrato su relazioni tra parole, non tra frasi e parola.
- Il rischio imita i bot: non misura la difficoltà per una persona.
- `refine` non peggiora il rischio stimato, ma sugli enigmi reali non l'ha migliorato (0,183 → 0,183 su 19 casi). Va considerato sperimentale.
- Non ancora collegato a `ClueCraft` / alla fabbrica dei bot dentro il gioco.

## Mappa neurale (gesture)
Apri `mappa-neurale.html` tramite il tuo server locale, con la cartella `neural/` accanto al gioco, ad esempio `http://127.0.0.1:8000/neural/mappa-neurale.html`. Aprendola come file non funziona, perché carica i dati con `fetch`.
- **Trascina** per spostare la mappa, **pizzica** per ingrandire (rotella del mouse sul computer).
- **Tocca** una parola: si evidenziano i suoi legami e si apre il pannello con i collegamenti noti e le proposte della rete.
- **✓ / ✕** sulle proposte: conferma o scarta. Il ✓ fa imparare il legame alla rete (salvato sul dispositivo); il ✕ lo nasconde.
- **Doppio tocco** su una parola: la mappa si ricentra su di lei. **Doppio tocco sul vuoto** o ◎: ricentra. **Tieni premuto** un nodo per spostarlo. **‹** torna indietro.
- Linee piene = legami del grafo di base o confermati da te; tratteggiate = proposte della rete, non verificate. I colori sono gruppi di parole simili.
- Provata in Chrome con schermo da telefono e tocchi simulati. Non provata su un iPhone o un Android veri.
