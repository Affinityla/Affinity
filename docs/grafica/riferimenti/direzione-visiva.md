# AFFINITY · Direzione visiva

Questa proposta parte dalla Home già vista, dal tema Flutter e dalle illustrazioni di AFFINITY. Le nove schermate illustrano la direzione da discutere prima dell’implementazione. Nomi dei giocatori, premi, prezzi e livelli sono esempi.

- [Home, Partita e Risultato](gioco.jpg)
- [Negozio, Profilo, Amici e online](giocatore.jpg)
- [Benvenuto, Avventura e Impostazioni](accesso-e-modalita.jpg)
- [Home a grandezza intera](home.jpg)

## Le costellazioni delle parole

Nella Partita, ogni tentativo è una stella con la sua parola e la percentuale di affinità. Le stelle più vicine alla parola nascosta mostrano i tentativi più affini. Il punto interrogativo resta visibile fino alla soluzione. Nel Risultato si illumina la parola trovata e si vede il percorso verso di essa. Il Profilo riprende questa grafica nella Costellazione personale, con esempi di parole scoperte.

La nebulosa originale, in viola, magenta e ciano, è più visibile nelle schermate illustrate e nel Negozio. Le superfici dietro ai testi rimangono opache quanto basta per leggerli. Nel Negozio le anteprime mostrano l’oggetto stesso, con esempi tratti dalle cornici, dagli orbi e dagli sfondi del progetto.

Nella tavola della Partita, la fila più lunga occupa la larghezza utile del campo e i tasti passano da 44 a 46 punti nel mockup. Il tasto di cancellazione è più largo e i commenti dei bot restano allineati a destra.

## Colori, caratteri e pulsanti

| Elemento | Proposta |
| --- | --- |
| Fondo | Blu notte `#09091A` con gradiente verso il viola profondo. La cornice cosmica è più presente in Home, Benvenuto e Avventura. |
| Oro | `#E9C88D` sui titoli e sui riconoscimenti. Gradiente da `#FFF2C0` a `#D49437` sulle azioni principali, con testo scuro. |
| Viola | `#A28BFF` su bordi e icone. Superfici viola sature sui tasti secondari, con testo chiaro. |
| Ciano | `#71E1F4` per l’indizio corrente, i controlli attivi e l’avanzamento. |
| Testo e stati | Testo `#F8F3FF`, secondario `#C0BBDA`. Verde per risolto o completato, rosa per le azioni distruttive. Gli stati hanno anche un’etichetta o un’icona. |
| Tipografia | Georgia sui titoli e sul logo, carattere di sistema per azioni, testo, valori e tastiera. |
| Pulsanti | Oro per l’azione principale, viola per le alternative, icona con etichetta per gli accessi rapidi. Tasti attivi più luminosi, tasti premuti con variazione breve del riempimento, tasti disabilitati con motivo leggibile quando serve. |
| Dimensioni | Area di tocco iOS di almeno 44 pt. Margini laterali indicativi di 16 pt, spazi principali di 8, 12 e 16 pt. Testo e colonne si adattano allo schermo e all’ingrandimento caratteri. |

## Regole per le altre schermate

| Famiglia | Come si applica |
| --- | --- |
| Accesso, intro e tutorial | L’entrata usa il logo e le tre scelte già presenti. I moduli hanno un’azione principale, etichette sempre visibili e un errore vicino al campo. Nel tutorial, un indizio o un gesto alla volta. |
| Home, Daily, missioni e ruota | Orbe «GIOCA», Classica in solo dorata, Daily illustrato e accessi rapidi viola e ciano. Il Daily mostra chiaramente quando è completato. La Ruota usa l’oro sul premio e sul comando di giro. |
| Classica, Daily, Lampo, Allenamento e Infinito | Layout condiviso con modalità e progressi in alto, indizio corrente ciano, tentativi disposti in una costellazione e tastiera a tutta larghezza in fondo. I commenti dei bot compaiono da destra, con il ritratto sul bordo destro. Il timer Lampo resta in testata. Le percentuali mantengono cifre, testo e scala cromatica del gioco. |
| Avventura, mappa, Filo, Detective, minigiochi e prove | Un’illustrazione identifica il mondo o la modalità. Obiettivo e avanzamento precedono i dettagli. I livelli mostrano insieme icona e stato disponibile, completato o bloccato. |
| Duelli, Party, stanze e modalità online | Usano il layout partita con una fascia compatta per avversario o squadra, stato e turno. Ricerca, invito e riconnessione mostrano il prossimo passo accanto allo stato. |
| Risultato e progressi | Soluzione e premio in apertura, poi tentativi e scelta successiva. Le animazioni di vittoria restano brevi e seguono l’impostazione di qualità grafica. |
| Negozio, cosmetici e Studio VFX | L’offerta del giorno emerge con l’oro sul fondo nebulosa e mostra l’oggetto. Aiuti e premi usano righe compatte. Cornici, sfondi e avatar si mostrano con anteprime e indicano se sono posseduti o selezionati. Le opzioni di acquisto in prova restano riconoscibili. |
| Profilo, bacheca, diario e costellazione personale | Avatar, livello e avanzamento in apertura. Trofei e collezioni usano griglie. Cronologia e dettagli usano righe leggibili con date e valori. |
| Amici, social, club, posta, lega e stagione | Sfide aperte e messaggi da leggere precedono lo storico. Nelle classifiche, posizione, nome e punteggio sono allineati. I distintivi della stagione prendono colore da illustrazioni e ricompense. |
| Impostazioni, assistenza e amministrazione | Liste compatte e testi leggibili. Le azioni pericolose hanno conferma e conseguenza esplicita. Il pannello amministrativo usa la stessa palette con meno effetti e più spazio per stati e dati. |

## Stati da rifinire prima dello sviluppo

- **Caricamento e connessione.** Orbe o indicatore piccolo durante la ricerca. Messaggio chiaro e azione «Riprova» in caso di rete assente.
- **Contenuto vuoto o bloccato.** Testo concreto sul motivo. Pulsante solo quando il giocatore può fare qualcosa per procedere.
- **Feedback e leggibilità.** Stato scritto oltre al colore, testi senza bagliori, controlli raggiungibili anche con testo ingrandito e animazioni ridotte.
- **Da decidere insieme.** Intensità dei bagliori, quantità di illustrazioni nelle schermate secondarie e livello di dettaglio nei pulsanti. Le tavole sono il riferimento per questa scelta.
