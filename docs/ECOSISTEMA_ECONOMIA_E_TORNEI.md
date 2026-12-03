# Economia, espansioni, proposte e tornei: contratto del Worker (versione server 2)

Questo file aggiorna il contratto del PR #3 (`docs/ECOSISTEMA_ECONOMIA_E_TORNEI.md` nella repo dell'app) con quello che il Worker fa davvero. Dove i nomi dell'app beta e del primo contratto erano diversi, il Worker accetta entrambi. Le differenze sono elencate alla fine, insieme ai cambi da fare nell'app.

Il codice sta in `eco/config.js` (regole e calcoli), `eco/ledger.js` (registro), `eco/raccolta.js` (espansioni e proposte) e `eco/utenti.js` (saldo, acquisti, tornei). Le prove sono in `test/eco.test.mjs` e si lanciano con `npm test`.

## Interruttore delle scritture

Tutte le operazioni che muovono monete partono **spente** (`cfg:eco.scritture = false`). In questo stato:

- le letture funzionano e `GET /api/acc/economia` confronta il salvataggio del telefono con quello che diventerebbe il saldo del server;
- acquisti, iscrizioni a pagamento, creazione di tornei pubblici e `partita-esito` rispondono **503** con `{errore, attivo:false}`;
- il Party (costo zero) si può già creare e giocare;
- i duelli calcolano l'Elo come prima (K=32, chiave `de:`).

Si accende solo dall'admin, con `POST /api/gestione/economia {scritture:true, conferma:"ATTIVA", nota}`. Ogni accensione o spegnimento resta nell'audit con nome dell'admin e ora. **Da accendere solo dopo la verifica completa sul server vero.**

## Tre numeri distinti

| Valore | Dove | Scende? | Si muove con |
| --- | --- | --- | --- |
| Monete | `eco:<id>.monete` | sì, solo con addebiti confermati | partite, acquisti, tornei, regali |
| XP | `eco:<id>.xp` | mai | partite (una volta per enigma) |
| Rating classificata | `eco:<id>.rating` (+ copia in `de:<id>` per la classifica) | sì | solo duelli classificati tra persone |

L'«abilità enigmi» calcolata sul telefono (`elo` locale) resta un numero tecnico. Non diventa mai rating classificata.

## Registro movimenti (ledger)

- Ogni movimento è una riga `mv:<id>:<n>` con tipo, monete, XP, saldo dopo, riferimento e nota.
- Ogni movimento ha una **chiave unica** (`lk:<chiave>`). La stessa chiave inviata due volte non ripete l'effetto e restituisce il primo esito.
- Saldo, riga e chiave si scrivono nella **stessa transazione**. Un addebito che porterebbe il saldo sotto zero non scrive niente (HTTP 402).

| Operazione | Chiave |
| --- | --- |
| Migrazione | `mig:<utente>` |
| Partita | `partita:<utente>:<id partita>`; l'XP ha in più `xp:<utente>:<enigma>` |
| Acquisto espansione | `acq:<utente>:<pacchetto>` |
| Creazione torneo | `tc:<utente>:<torneo>` |
| Iscrizione | `tq:<utente>:<torneo>:<n° iscrizione>` |
| Rimborso quota | `rq:<utente>:<torneo>:<n° iscrizione>` |
| Rimborso creazione | `rc:<creatore>:<torneo>` |
| Premio | `tp:<utente>:<torneo>` |
| Regalo | `regalo:<utente>:<id regalo>`, oppure la chiave passata (es. `premio-proposta:<enigma>:<utente>`) |
| Duello classificato | `rt:<utente>:duello:<codice>:<inizio>` |

## Migrazione (nessuna perdita, nessun doppio accredito)

1. Il saldo del server nasce alla **prima operazione di scrittura** del giocatore, una sola volta (chiave `mig:<id>`).
2. Le monete vengono copiate da `d:<id>.dati.nativa.monete` e l'XP da `nativa.punti`, quindi il livello non cambia.
3. Il rating viene copiato da `de:<id>` solo se esiste, perché lo scrive il server dopo i duelli e quindi ha un'origine verificabile. Altrimenti si parte da 1000, con `ratingVerificato:false`, così l'app può spiegare la nuova stagione.
4. Il salvataggio originale `d:<id>` non viene **mai** modificato dalla migrazione.
5. **App 1.16.0**: non manda l'intestazione `x-economia`, quindi `salva`, `io` e i regali funzionano esattamente come prima.
6. **App nuova**: manda `x-economia: 2` su `salva`. Il server sostituisce `monete` con il saldo del server e porta `punti` almeno all'XP del server. `GET /api/acc/io` restituisce anche `economia: {monete, xp, rating, duelliClassificati}`.
7. Regali (premi admin, proposta approvata, inviti, duelli): se le scritture sono attive e il giocatore ha già il saldo sul server, vengono accreditati nel registro e arrivano nella Posta con `accreditato:true`. L'app nuova **non** deve aggiungerli una seconda volta.

## Partite

`POST /api/acc/partita-esito {partita, enigma, tentativi, indizi, secondi, risolta, extraSvelati?}`

- `partita` è un ID stabile generato dall'app, di almeno 6 caratteri. Ogni altro campo d'importo inviato dal client viene ignorato.
- **Monete**: la stessa tabella tentativi × indizi del motore (da 20 a 32, dimezzata con lettere svelate). Al massimo 60 partite e 600 monete al giorno dalle sole partite.
- **XP**: 100 − 15 per ogni indizio oltre il primo − 3 per ogni tentativo oltre il primo (al massimo −30 per i tentativi), con un minimo di 30. Il primo completamento di ciascun enigma accredita sia XP sia monete.
- Risposta: `{ok, duplicato, monete, xp, saldo}`.

Una Classica tra due persone conclusa con una soluzione verificata accredita 20 monete a ciascuno e altre 15 al vincitore. Il tetto di 600 monete al giorno comprende questi accrediti. Il bonus Daily vale 40 monete, le tre missioni valgono 20 ciascuna e l’obiettivo settimanale del club vale 150 per membro. La Classificata usa il rating del server per gli abbinamenti e applica K=32 nei primi dieci duelli e K=20 nei successivi.

Per simulare trenta giorni di premi con tre frequenze di gioco eseguire `node strumenti/simula-economia.mjs`.

## Espansioni di Surrexi

- **Pool**: enigmi che l'admin approva con `POST /api/gestione/enigma {id, stato:"ok", destinazione:"espansioni"}`. La destinazione si sceglie **solo al momento dell'approvazione**: un enigma già gratuito non diventa mai di un'espansione (409). Gli enigmi riservati non compaiono in `/api/enigmi` (né nuova né vecchia versione), nel Daily né nei tornei.
- Il record `q:` resta identico, compresi gli eventi per Surrexi all'approvazione. Riserva (`ris:`) e assegnazione (`pa:`) stanno in chiavi separate.
- **Taglie**: piccolo 5, medio 10, grande 20. Prezzi di partenza: 150, 280 e 500 monete, modificabili sulla bozza fra 10 e 5000.
- **Generazione**: solo se gli enigmi liberi bastano, altrimenti 409 e nessuna modifica. Varia le categorie e parte dai più vecchi. Crea sempre una **bozza**, mai un pacchetto pubblicato.
- **Job automatico**: si accende con `POST /api/gestione/espansioni-auto {auto:true}` e gira con la sveglia della Raccolta ogni 15 minuti. Crea al massimo una bozza per taglia, solo con il pool sufficiente e solo se non ce n'è già una aperta.
- **Rotte admin**, tutte con audit del nome dell'admin:
  - `GET /api/gestione/espansioni` → `{disponibili:{piccolo,medio,grande}, enigmiLiberi, pacchetti, auto, taglie, prezzi}`
  - `POST /api/gestione/espansioni-genera {taglia}` → `{ok, id, pacchetto}`
  - `POST /api/gestione/espansione-modifica {id, titolo?, descrizione?, prezzoMonete?, togli?:[ids], completa?:true}`
  - `POST /api/gestione/espansione-pubblica {id}`: controlla che il numero di enigmi sia giusto e che siano ancora approvati.
  - `POST /api/gestione/espansione-ritira {id, motivo}`: una bozza viene scartata e libera i suoi enigmi; un pacchetto pubblicato esce dallo Shop, ma chi l'ha comprato lo tiene.
- **Giocatore**:
  - `GET /api/acc/espansioni` → `{pacchetti:[{id, taglia, titolo, descrizione, prezzoMonete, stato:"pronto", numeroEnigmi, versione, categorie, difficolta, possiede, enigmi}], saldo}`. Per chi non possiede il pacchetto, `enigmi` è `[]`: nessuna parola, nessun indizio, nessun ID.
  - `POST /api/acc/espansione-acquista {id}`: il prezzo lo legge il server. Addebito e proprietà (`own:<id>:<pacchetto>`) avvengono in una transazione. Risposta `{ok, gia, pacchetto, enigmi:[{id, parola, indizi, difficolta, categoria, sottocategoria, forme?}], saldo}`. Errori: 402 saldo insufficiente, 409 non in vendita, 503 scritture spente.

## Proposte dei giocatori

- `POST /api/enigma-proponi` (rotta di sempre) mette la proposta in una **coda separata** `pr:` con stato `in_attesa_admin`. Non entra in `q:` e il pod non la vede.
- **Admin, rotte nuove**:
  - `GET /api/gestione/proposte?filtro=in_attesa_admin|tutte|rifiutata|…` → `{proposte, conta, motivi}`
  - `POST /api/gestione/proposta-decidi {id, azione:"approva"|"invia_aethra"|"rifiuta"|"cancella", motivoCodice?, motivo?}`
  - Codici dei motivi: `ambiguita`, `progressione`, `fatti`, `duplicato`, `inadatto`, `lingua`, `altro`.
- **Admin, rotte di sempre**: funzionano anche con gli ID `prop-N`, quindi la schermata attuale dell'app continua a funzionare.

  | Rotta | Effetto sulla proposta |
  | --- | --- |
  | `gestione/enigmi` | le mostra in testa, con `proposta:true` |
  | `gestione/enigma` con stato `ok` | approva |
  | `gestione/enigma` con stato `no` | rifiuta (serve il motivo) |
  | `gestione/rifai` | invia a Surrexi |
  | `gestione/elimina` | rifiuta (serve il motivo) |

- **Approva**: crea l'enigma `q:` approvato e dà +50 monete all'autore una sola volta.
- **Invia a Surrexi**: crea l'enigma e chiama lo stesso `rifaiEnigma` di prima. Quando torna, l'admin decide con le rotte di sempre e la proposta segue l'esito.
- **Rifiuta**: il motivo è obbligatorio. La proposta **non arriva a Surrexi**: niente eventi, niente `qErrori`.
- Restano salvati la proposta originale, ogni decisione con l'admin e l'ora, la motivazione, l'enigma collegato e la decisione finale.
- **Autore**:
  - `GET /api/acc/proposte` → stato (`in_attesa_admin`, `in_revisione_aethra`, `in_attesa_admin_dopo_aethra`, `approvata`, `rifiutata`, `cancellata`), motivo pubblico e cronologia **senza** il nome dell'admin.
  - `POST /api/acc/proposta-ritira {id}`: solo finché l'admin non ha deciso.

## Tornei online

Regole versionate (`ECO_VERSIONE = 2`):

| | Capienze | Costo creazione | Quota |
| --- | --- | --- | --- |
| Pubblico a punteggio | 8 / 16 / 32 / 64 | 200 / 250 / 350 / 500 | 20 / 100 / 25 / 25 |
| Pubblico a eliminazione | 8 / 16 / 32 | 200 / 250 / 350 | 25 / 100 / 30 |
| Party a punteggio | 4 / 6 / 8 | 0 | 0 |
| Party a eliminazione | 4 / 8 | 0 | 0 |

**Montepremi e premi**

- Montepremi = quote raccolte − 10% di commissione (arrotondata per difetto). Le quote restano in escrow nel torneo fino alla fine.
- Premiati e ripartizione:

  | Formato e capienza | Premiati | Ripartizione |
  | --- | --- | --- |
  | Punteggio 8 / 16 | 3 | 50 / 30 / 20 |
  | Punteggio 32 | 5 | 35 / 25 / 18 / 12 / 10 |
  | Punteggio 64 | 8 | 30 / 20 / 14 / 10 / 8 / 7 / 6 / 5 |
  | Eliminazione | 4 | 50 / 30 / 10 / 10 (i due semifinalisti sono terzi a pari merito) |

- Con meno partecipanti si usa la ripartizione più corta. Il resto degli arrotondamenti va al primo. La somma dei premi è sempre uguale al montepremi.
- Il creatore paga il costo di creazione e **non** è iscritto in automatico a un torneo pubblico: se vuole giocare, si iscrive come gli altri. Al Party è iscritto in automatico.

**Rotte**

- `GET /api/acc/tornei` → `{regole:{visibilita:{formato:{capienza:costo}}}, capienze, capienzePer, dettaglio, regoleGioco, scritture, versione, tornei:[…]}`. Mostra i pubblici attivi e i miei, compresi quelli conclusi di recente. I Party si vedono solo da chi è iscritto.
- `POST /api/acc/torneo-preventivo {formato, visibilita, capienza}` → `{costo, quota, montepremi, premiati, premi, commissione, versione, nonce, scade}`. Il nonce è firmato HMAC, vale 2 minuti ed è legato a utente e valori.
- `POST /api/acc/torneo-crea {preventivo}` (si accetta anche `nonce`): verifica firma, utente e scadenza, **ricalcola** i valori e li confronta con il preventivo. Poi addebita e crea il torneo in una transazione. Lo stesso nonce inviato più volte restituisce lo stesso torneo e lo addebita una sola volta.
- `POST /api/acc/torneo-preventivo-iscrizione {id, codice?}` → `{quota, montepremiAttuale, montepremiMassimo, premi, nonce, scade}`.
- `POST /api/acc/torneo-unisciti {id, preventivo}`: nella stessa transazione controlla posti e quota, addebita, aggiunge all'escrow e iscrive. Non si supera mai la capienza, nemmeno con richieste insieme.
- `GET|POST /api/acc/torneo-stato {id | codice}`, `POST /api/acc/torneo-risultato {id}`.
- `POST /api/acc/torneo-mossa {id, indice?, azione:"apri"|"indizio"|"prova"|"arrenditi", parola?}`: la risposta la confronta il server (maiuscole, accenti e spazi ignorati). L'indice serve solo nel formato a punteggio.
- `POST /api/acc/torneo-esci {id}`: prima dell'inizio esci e la quota torna. Dopo l'inizio è un abbandono: resti in classifica con quello che hai fatto e la quota non torna.
- `POST /api/acc/torneo-annulla {id}`: il creatore può annullare solo finché non c'è nessun altro iscritto, e il costo gli torna.
- `POST /api/gestione/torneo-annulla {id, motivo}`: l'admin annulla in ogni momento prima della fine e rimborsa tutto, quote e creazione, una sola volta.

**Regole di gioco**, restituite anche in `regoleGioco` e verificate dai test:

- **Avvio**: il torneo parte appena è pieno. Dopo 24 ore parte con almeno 4 iscritti; con meno viene annullato e tutti, creatore compreso, sono rimborsati.
- **Enigmi**: li sceglie il server fra gli approvati gratuiti, escludendo riservati e Daily. Restano nascosti: la soluzione si vede solo dopo aver finito il proprio enigma.
- **Punteggio**: 5 enigmi uguali per tutti, da giocare in ordine, 120 secondi per enigma dal momento in cui lo apri.
  - Punti: 100 − 15 per ogni indizio extra (minimo 20), più 10 sotto i 60 secondi. Una risposta data in meno di 4 secondi vale 0.
  - Classifica: punti, poi enigmi risolti, poi tempo totale. Se tutto è uguale è pari merito: i premi delle posizioni occupate si dividono e il resto va a chi si è iscritto prima.
  - Il torneo finisce quando tutti hanno finito o alla scadenza: 5 × 120 secondi più 30 minuti.
- **Eliminazione**: tabellone a potenza di due, con i bye distribuiti, sorteggio fatto dal server.
  - In ogni sfida c'è lo stesso enigma per i due giocatori. Vince chi lo risolve; poi chi ha usato meno indizi, meno tentativi, meno tempo.
  - In caso di pari pieno si gioca uno spareggio, al massimo 3, e solo se restano enigmi per i turni successivi. Poi passa chi si è iscritto prima.
  - Scadenza della sfida: 120 secondi più 45 di riconnessione. Chi non apre l'enigma perde. Se mancano entrambi passa chi si è iscritto prima.
- **Riconnessione**: rientrando ritrovi lo stato, ma il tempo non si ferma.
- **Tempi**: la sveglia del Durable Object Utenti passa ogni 30 secondi finché ci sono tornei attivi. Ogni lettura fa avanzare il torneo, in modo idempotente.
- **Party**: niente quota, niente montepremi, rating invariato. Si entra solo con il codice di 6 caratteri.

## Admin: economia

`GET|POST /api/gestione/economia {scritture?, conferma?, nota?, nick?}` → `{scritture, audit, versione, tornei attivi con escrow, giocatore:{saldo, anteprima, cronologia}}`

## Differenze rispetto al primo contratto e cambi da fare nell'app

| Prima | Ora | Cosa fare nell'app |
| --- | --- | --- |
| `torneo-crea` / `torneo-unisciti` con `nonce` | Si accettano sia `preventivo` (come fa l'app beta) sia `nonce` | niente |
| `enigmi` dei non proprietari = conteggio | `enigmi: []` più `numeroEnigmi`, `categorie`, `difficolta` | mostrare `numeroEnigmi` |
| Capienze uniche | `capienze` (pubbliche) più `capienzePer[visibilita][formato]` | per il Party usare `capienzePer.party` (4, 6, 8 a punteggio; 4, 8 a eliminazione) |
| Iscrizione al Party | Serve `codice` in `torneo-preventivo-iscrizione` | campo codice nella pagina Tornei |
| — | Nuove: `torneo-mossa`, `torneo-stato`, `torneo-risultato`, `torneo-esci`, `torneo-annulla` | schermata di gioco del torneo |
| Monete solo sul telefono | `partita-esito` con ID stabile; `salva` con `x-economia: 2`; saldo da `io.economia` | collegare dopo l'accensione |
| Regali sempre aggiunti dal telefono | `accreditato:true` = già nel saldo del server | non sommarli due volte |
| — | `gestione/espansione-modifica`, `-pubblica`, `-ritira`, `espansioni-auto`, `gestione/enigma` con `destinazione:"espansioni"` | pulsanti nel pannello admin |
| Proposte nella coda di Surrexi | Coda separata; `gestione/proposte`, `proposta-decidi`; `acc/proposte`, `acc/proposta-ritira` | pagina «Le mie proposte» |
| 503 | `{errore, attivo:false}` finché le scritture sono spente | messaggio «in arrivo» |

## Cosa non tocca

- Non tocca gli eventi di addestramento (`e:`), le lezioni (`l:`), `qErrori`, `qEliminati`, export, feedback, adattatore e file del pod.
- Gli enigmi di Surrexi (`q:`) restano identici. Le uniche nuove scritture su `q:` sono le proposte approvate o inviate a Surrexi dall'admin, come succedeva prima.
- Rotte del pod invariate: `enigmi?tutti=1`, `enigmi-da-rivedere`, `enigmi-rivisto`, `fb/eventi`.

## Aggiornamento 1/12/2026 sera: rotte per la Home nuova e i tornei

| Rotta | Stato | Note |
| --- | --- | --- |
| `POST /api/acc/duello-classica-cerca` | **attiva** | Classica online: coda separata da `duello-cerca`, duello salvato con `amichevole: true`. Il rating classificato non cambia (nemmeno con abbandoni e riconnessioni). `duello-annulla` toglie da entrambe le code. |
| `GET /api/acc/tornei` → `partite_live` | **attiva** | Tornei pubblici in corso: `{id, giocatori: ["@nick"…], formato}`. Nessuna parola né indizio. |
| `GET\|POST /api/acc/torneo-spettatore {partita}` | **attiva** | `{torneo, turno, eventi: [{giocatore, tentativo}], finita, stato, risultato?}`. Mostra solo eventi già convalidati dal server: enigmi finiti con i punti, sfide decise. Chi gioca nello stesso torneo la vede solo dopo aver finito la propria partita (409 prima). Il campo `affinita` non c'è, perché le percentuali dei tentativi non sono convalidate dal server. |
| `GET /api/acc/tornei` → `circuito_annuale` | **in preparazione** | Il campo manca finché il server non gestisce le qualificazioni settimanali (una per giocatore a settimana), i ticket, la finale con 4 ticket e i premi senza pubblicità. L'app mostra il formato ma non inventa ticket o premi. |

Per il circuito annuale servono queste rotte, tutte idempotenti e con audit:
- `circuito-stato`: ticket settimanali e mondiali e stato d'accesso;
- `circuito-iscrivi {settimana}`: una iscrizione per giocatore a settimana;
- `circuito-finale-iscrivi`: verifica dei 4 ticket;
- premi accreditati in un'unica transazione: ticket mondiale, 30, 7 e 3 giorni senza pubblicità come diritto del server (`noads:<id>` con scadenza).

Il montepremi del Mondiale resta da definire.
