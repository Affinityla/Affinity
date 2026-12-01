# Economia, classificate, espansioni e tornei — contratto per il Worker

Questo documento definisce il comportamento da implementare nel Worker quando il codice server sarà disponibile. Le schermate Flutter sono già predisposte per leggere dati reali. Nessun acquisto o torneo nuovo deve essere simulato sul telefono.

## Tre numeri distinti

| Valore | Uso | Fonte autorevole | Può scendere? |
| --- | --- | --- | --- |
| Monete | Cosmetici, aiuti, espansioni, iscrizioni e creazione tornei | Saldo e registro movimenti server | Sì, solo per transazioni confermate |
| XP | Livello e progressione personale | Eventi di partita validati dal server; migrazione dai punti esistenti | No |
| Rating classificata | Abbinamento e classifica dei duelli | Esiti di duelli validati dal server | Sì |

L'abilità di gioco stimata dalle partite in solitaria resta un quarto numero tecnico per scegliere enigmi e avversari simili. Non deve essere chiamata "rating classificata". Le leaderboard stagionali non sommano monete o XP: usano il rating o i punti torneo, secondo l'etichetta.

## Accrediti

Una partita risolta accredita XP e monete direttamente nel riepilogo della partita. L'XP per un enigma si riceve una sola volta; una rivincita non riaccredita. Il Daily può dare un bonus giornaliero separato una sola volta per data del server. I premi di duelli, leghe e tornei arrivano nel saldo con una riga di cronologia e un avviso visivo, senza passare dalla Posta. La Posta contiene soltanto comunicazioni.

Le richieste di accredito contengono un identificatore stabile di partita o torneo. Il Worker usa una chiave unica per rendere ogni accredito idempotente. Il client non sceglie mai importo, vincitore o posizione in classifica. Le operazioni di acquisto, iscrizione e premio aggiornano registro e saldo in una sola transazione. Una schermata può mostrare "in attesa di conferma" ma non anticipa monete o proprietà.

### Parametri iniziali da bilanciare con i dati reali

- XP partita: usare il punteggio attuale del motore come base, con limite e diminuzione monotona quando aumentano tentativi e indizi. Il record esistente si conserva come XP migrata.
- Monete partita: mantenere inizialmente la formula attuale. Le missioni giornaliere pongono un limite ai guadagni ripetibili.
- Rating duello: Elo con K=32 nei primi 20 duelli, K=20 dopo, aspettativa basata sul rating avversario. Abbandono dopo l'inizio vale sconfitta. Duelli amichevoli, Party e partite contro bot non cambiano rating.
- Un torneo a punteggio assegna punti torneo dalla qualità di enigmi uguali per tutti. Un torneo a eliminazione usa confronti diretti e un tabellone server. Nessun giocatore vede la soluzione prima del proprio turno.

Questi valori sono configurazione versionata del server; non sono prezzi pubblicati nell'app finché non vengono approvati.

## Espansioni di Aethra

Taglie iniziali: piccolo 5 enigmi, medio 10, grande 20. Un pool conta solo enigmi che hanno superato la revisione admin, non sono già pubblicati gratis, non sono assegnati ad altri pacchetti, hanno soluzione e cinque indizi validi. Un job automatico può preparare una bozza quando il pool raggiunge la soglia. L'admin può avviare lo stesso job dal pannello. La bozza resta privata; l'admin controlla titolo, contenuto, prezzo e pubblicazione. Solo lo stato `pronto` appare nello Shop.

`GET /api/acc/espansioni` restituisce `{pacchetti:[{id,taglia,titolo,descrizione,prezzoMonete,stato,possiede,enigmi}]}`. Per un non proprietario `enigmi` contiene soltanto il conteggio o metadati senza parola/indizi; per il proprietario include i dati completi. Aggiornare la UI Flutter affinché accetti un campo `numeroEnigmi` e non dipenda dalla lunghezza della lista privata. `POST /api/acc/espansione-acquista` prende solo `id`, verifica saldo e stato, scala monete e registra la proprietà in una transazione. Non rimborsa automaticamente un pacchetto già giocato; errori di pubblicazione richiedono un flusso di assistenza.

`GET /api/gestione/espansioni` restituisce `{disponibili:{piccolo:n,medio:n,grande:n},pacchetti:[...]}`. `POST /api/gestione/espansioni-genera` prende `taglia`, crea solo una bozza e restituisce il suo ID. Aggiungere rotte per revisione e pubblicazione, con audit dell'admin. Se la generazione Aethra fallisce, conservare la bozza e gli enigmi liberi.

## Proposte dei giocatori

Il Worker salva ogni proposta come `in_attesa_admin` e non la invia ad Aethra automaticamente. L'admin vede testo e autore, decide se inviare ad Aethra, pubblicare dopo revisione o scartare. Ogni rifiuto richiede un motivo. Motivi pronti dell'app: ambiguità, progressione degli indizi, fatti errati, duplicato, contenuti inadatti, lingua. Il server conserva autore, proposta originale, motivazione, revisione di Aethra e decisione finale. L'autore vede lo stato e la motivazione senza dati privati dell'admin.

L'app attuale usa le rotte `gestione/enigmi`, `gestione/rifai` e `gestione/elimina`. La garanzia "prima di Aethra" richiede il cambio della coda del Worker, non soltanto un filtro nella schermata.

## Tornei online

Due formati: **a punteggio** e **a eliminazione**. Tipo `pubblico` oppure `party`. I tornei pubblici possono essere creati dal sistema o dai giocatori. Il creatore sceglie un numero partecipanti fra i valori consentiti dal server. Il server calcola e mostra prima della conferma costo di creazione, quota di ingresso, montepremi, numero di premiati e ripartizione. L'iscrizione e la creazione scalano monete solo sul server. Il montepremi è riservato in escrow al momento della creazione o coperto da budget di sistema. Se il torneo viene annullato, il server rimborsa con operazione idempotente.

Il Party con amici non ha montepremi né quota di ingresso; può avere un costo di creazione solo se annunciato esplicitamente prima della conferma. Nessuna classifica Party influenza il rating.

`GET /api/acc/tornei` restituisce regole di costo versionate e lista paginata di tornei, ciascuno con formato, capienza, posti occupati, stato, quota, montepremi, premiati e iscrizione. `POST /api/acc/torneo-preventivo` accetta formato, capienza e visibilità e restituisce costo, montepremi e nonce a scadenza breve. `POST /api/acc/torneo-crea` accetta solo il nonce e conferma il costo in una transazione. `POST /api/acc/torneo-preventivo-iscrizione` restituisce quota e nonce per un torneo; `torneo-unisciti` accetta id e nonce. `torneo-unisciti`, `torneo-stato`, `torneo-mossa` e `torneo-risultato` gestiscono la partita online. Il server sceglie enigmi, cronometro, turni, tabellone, punteggio e distribuzione dei premi. Riconnessione, timeout, abbandono e pari merito devono avere regole pubbliche e testate.

## Migrazione

1. Aggiungere al Worker registro saldi, XP, rating classificata, proprietà espansioni e tornei con chiavi uniche e audit.
2. Migrare i punti esistenti a XP senza azzerare livelli. Copiare l'Elo duelli esistente nel rating classificata soltanto se la sua origine è verificabile; altrimenti iniziare da un valore neutro e spiegare la nuova stagione.
3. Esporre rotte in modalità lettura e confrontare risposte con i saldi attuali.
4. Attivare scritture con feature flag e idempotenza, verificare doppi invii e riconnessioni.
5. Attivare acquisti e tornei solo dopo prove end to end con due account, un admin, annullamenti e saldo insufficiente.


## Circuito annuale e dirette pubbliche

La qualificazione ricorrente è una per giocatore per settimana secondo il calendario UTC del server; non sono ammessi ingressi duplicati nella stessa settimana. Il primo classificato riceve un ticket settimanale. Quattro ticket validi sbloccano l'iscrizione alla finale del circuito. Il primo della finale riceve il ticket d'ingresso al Mondiale e 30 giorni senza pubblicità; il secondo riceve 7 giorni senza pubblicità; il terzo 3 giorni. L'eventuale montepremi del Mondiale resta non configurato finché l'amministratore non lo definisce.

I ticket e gli abbonamenti senza pubblicità sono entitlements server, non valori modificabili dal client. Ogni iscrizione, risultato e premio deve essere idempotente, legato a un identificatore stabile e registrato in audit. Il client mostra ticket e stato solo dalla risposta del server.

Il catalogo dei tornei può includere `partite_live`, con ID opaco, partecipanti pubblici e formato. Dopo aver concluso la propria partita, il giocatore può aprire una diretta testuale. `GET /api/acc/torneo-spettatore?partita=<id>` restituisce solo eventi pubblici già confermati: giocatore, tentativo, affinità e turno. Non restituisce parola obiettivo, indizi non ancora svelati, dati privati o mosse non validate. La risposta indica anche quando la partita è terminata. Il client può aggiornare la vista ogni pochi secondi e interrompe la richiesta quando la pagina si chiude.

Per l'annuale, `GET /api/acc/tornei` include `circuito_annuale` (ticket, stato di accesso, turno e premi approvati) e `partite_live`. Il Worker applica una sola iscrizione settimanale, verifica il possesso dei quattro ticket per la finale e accredita le ricompense in una singola transazione. Finché questa API non è attiva, la schermata Flutter spiega il formato ma non inventa saldi, iscrizioni o premi.


La modalità Classica online usa `POST /api/acc/duello-classica-cerca`: abbina giocatori come la Classificata ma crea una partita amichevole. La partita non modifica Elo/rating e non assegna punti di classifica. Il Worker deve salvare il tipo di partita nell'oggetto duello; `duello-mossa` si comporta di conseguenza, anche su riconnessioni e abbandoni. La ricerca Classificata continua a usare `duello-cerca`.


### Turni di parola dei personaggi

Il Regista del motore decide quando serve una reazione e sceglie un personaggio coerente con tema, tentativo e affinità. Il client consulta Aethra per prima solo se l'ultima sua risposta in sessione è stata positiva; non prova ad accendere il pod da solo. Aethra ha un timeout breve e il testo viene controllato contro la parola obiettivo e le sue forme. Se non risponde o il testo non passa il controllo, il commento locale del Regista va in coda e parla un personaggio alla volta. La coda conserva gli altri commenti; le battute di Aethra possono prendere il turno con priorità.
