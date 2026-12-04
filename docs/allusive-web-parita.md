# Allusive: anteprima Flutter Web
Si riusano tema, schermate, asset e logica dell'app iPhone. Non è un porting di moduli
della vecchia pagina HTML. Sul desktop l'app rimane grande come lo schermo di un telefono.
## Anteprima
`cd apps/gioco && bash tool/build_web.sh /app/`. La compilazione richiede Flutter
stable e l'accesso in sola lettura alla dipendenza aehtra_core già usata dalla CI.
Un artefatto della CI non è un deploy. Per la prova, servire build/web sotto /app/
da un'origine di staging che renda disponibili sullo stesso dominio le API previste.
## Accesso e dati
Le chiamate web usano la stessa origine; nessun token admin nel client. Il pannello
rimane quello Flutter e le operazioni continuano a usare l'account autenticato di
Allusive e la verifica dei ruoli lato server. Verificare su staging che un utente
normale non veda il pannello e riceva un diniego dalle API di gestione.
Sul web usare l'accesso esistente via email o nickname; Google web, annunci
premiati, notifiche locali e acquisti in-app nativi non sono attivi in questa anteprima.
Niente premi finti e niente acquisti simulati nel browser.
## Prima di spostare il traffico
Verificare su Safari mobile e Chrome la Home, Solo e Duello, accesso admin, lettura
delle bozze e moderazione su dati di prova. Verificare salvataggio e ripresa account,
layout su desktop, limiti degli asset, backend compatibile su tutte le route, collegamenti
di invito, accesso con Google web ed eventuali servizi web per notifiche e acquisti.
Lasciare la pagina pubblica attuale online finché non è superata questa verifica.
