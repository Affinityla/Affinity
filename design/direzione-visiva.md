# AFFINITY · Direzione visiva

Questa proposta parte dalla Home già vista, dal tema Flutter e dalle illustrazioni di AFFINITY. Le nove schermate illustrano la direzione da discutere prima dell’implementazione. Nomi dei giocatori, premi, prezzi e livelli sono esempi.

- [Home, Partita e Risultato](gioco.jpg)
- [Negozio, Profilo, Amici e online](giocatore.jpg)
- [Benvenuto, Avventura e Impostazioni](accesso-e-modalita.jpg)
- [Home a grandezza intera](../anteprima-home-affinity.jpg)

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
| Classica, Daily, Lampo, Allenamento e Infinito | Layout condiviso con modalità e progressi in alto, indizio corrente ciano, storico di tentativi e tastiera a tutta larghezza in fondo. I commenti dei bot compaiono da destra, con il ritratto sul bordo destro. Il timer Lampo resta in testata. Le percentuali mantengono cifre, testo e scala cromatica del gioco. |
| Avventura, mappa, Filo, Detective, minigiochi e prove | Un’illustrazione identifica il mondo o la modalità. Obiettivo e avanzamento precedono i dettagli. I livelli mostrano insieme icona e stato disponibile, completato o bloccato. |
| Duelli, Party, stanze e modalità online | Usano il layout partita con una fascia compatta per avversario o squadra, stato e turno. Ricerca, invito e riconnessione mostrano il prossimo passo accanto allo stato. |
| Risultato e progressi | Soluzione e premio in apertura, poi tentativi e scelta successiva. Le animazioni di vittoria restano brevi e seguono l’impostazione di qualità grafica. |
| Negozio, cosmetici e Studio VFX | L’offerta del giorno emerge con l’oro. Aiuti e premi usano righe compatte. Cornici, sfondi e avatar si mostrano con anteprime e indicano se sono posseduti o selezionati. Le opzioni di acquisto in prova restano riconoscibili. |
| Profilo, bacheca, diario e costellazione personale | Avatar, livello e avanzamento in apertura. Trofei e collezioni usano griglie. Cronologia e dettagli usano righe leggibili con date e valori. |
| Amici, social, club, posta, lega e stagione | Sfide aperte e messaggi da leggere precedono lo storico. Nelle classifiche, posizione, nome e punteggio sono allineati. I distintivi della stagione prendono colore da illustrazioni e ricompense. |
| Impostazioni, assistenza e amministrazione | Liste compatte e testi leggibili. Le azioni pericolose hanno conferma e conseguenza esplicita. Il pannello amministrativo usa la stessa palette con meno effetti e più spazio per stati e dati. |

## Stati da rifinire prima dello sviluppo

- **Caricamento e connessione.** Orbe o indicatore piccolo durante la ricerca. Messaggio chiaro e azione «Riprova» in caso di rete assente.
- **Contenuto vuoto o bloccato.** Testo concreto sul motivo. Pulsante solo quando il giocatore può fare qualcosa per procedere.
- **Feedback e leggibilità.** Stato scritto oltre al colore, testi senza bagliori, controlli raggiungibili anche con testo ingrandito e animazioni ridotte.
- **Da decidere insieme.** Intensità dei bagliori, quantità di illustrazioni nelle schermate secondarie e livello di dettaglio nei pulsanti. Le tavole sono il riferimento per questa scelta.
