"""Classificazione a mano delle 390 parole del catalogo di AFFINITY (1/12/2026).
Produce categorie.json: tassonomia (categoria -> sottocategorie), regole per Surrexi,
casi difficili spiegati e l'assegnazione di ogni parola."""
import json, sys

T = {
 "Geografia": {
  "Paesi del mondo": "argentina australia brasile canada cina cuba egitto francia germania giappone grecia india italia kenya madagascar messico russia spagna svizzera islanda",
  "Città del mondo": "atene berlino istanbul lisbona londra madrid mosca parigi pechino sydney tokyo vienna",
  "Città italiane": "firenze milano napoli roma torino venezia",
  "Isole e penisole": "arcipelago isola penisola sardegna sicilia groenlandia hawaii",
  "Fiumi": "danubio fiume nilo po reno senna tamigi tevere estuario",
  "Mari, laghi e oceani": "atlantico mediterraneo oceano pacifico lago marea",
  "Montagne e vulcani": "alpi appennini dolomiti etna everest himalaya montagna vesuvio vulcano ghiacciaio",
  "Deserti, foreste e paesaggi": "amazzonia antartide deserto duna foresta grotta sahara cascata stalattite",
  "Carte e orientamento": "mappa bussola bandiera",
 },
 "Storia": {
  "Antico Egitto": "",
  "Antica Roma": "colosseo pompei",
  "Grecia antica": "",
  "Medioevo": "",
  "Storia moderna": "",
 },
 "Arte e cultura": {
  "Libri e scrittura": "biblioteca dizionario libro romanzo poesia lettera traduzione",
  "Arte e spettacolo": "pittura scultura fotografia museo teatro",
  "Musica e strumenti": "chitarra musica orchestra pianoforte sassofono tamburo tromba violino violoncello dissonanza",
 },
 "Scienza": {
  "Spazio e astronomia": "buco_nero cometa eclissi giove luna marte saturno satellite razzo telescopio",
  "Fisica": "attrito densità entropia equilibrio gravità inerzia magnete prisma eco ombra",
  "Chimica ed elementi": "acqua atomo carbonio idrogeno ossigeno ferro oro rame evaporazione osmosi",
  "Corpo umano": "cuore polmone pelle scheletro sonno",
  "Biologia": "fotosintesi metamorfosi omeostasi simbiosi",
  "Scienze della Terra": "terremoto",
  "Strumenti scientifici": "barometro microscopio termometro bilancia",
 },
 "Natura": {
  "Animali di casa e della fattoria": "cane gatto cavallo coniglio",
  "Animali selvatici": "camaleonte canguro castoro elefante ghepardo giraffa gorilla leopardo orso rinoceronte riccio scimpanzé scoiattolo serpente tartaruga zebra rana pipistrello",
  "Uccelli": "pappagallo pinguino nido",
  "Animali del mare": "aragosta calamaro delfino granchio medusa polpo",
  "Insetti e piccoli animali": "ape coccinella farfalla formica libellula lumaca ragno ragnatela zanzara",
  "Piante e fiori": "bambù cactus fungo girasole larice orchidea quercia",
  "Cielo e meteo": "alba arcobaleno fulmine ghiaccio nebbia neve nuvola pioggia tornado vento",
 },
 "Cibo e cucina": {
  "Frutta": "anguria castagna ciliegia fragola lampone limone melone oliva pompelmo uva",
  "Verdura": "aglio broccolo carota cavolfiore cipolla lattuga melanzana patata peperone pomodoro sedano",
  "Piatti italiani": "frittata lasagna risotto spaghetti",
  "Dolci e colazione": "biscotto caffè cioccolato gelato miele torta yogurt latte",
  "Ingredienti": "burro farina formaggio lievito riso uovo pane",
  "In cucina": "coltello forchetta frullatore imbuto padella pentola tazza bicchiere bottiglia",
 },
 "Casa e oggetti": {
  "Mobili e stanze": "divano letto sedia tavolo tappeto tenda scala finestra cuscino specchio lampada campanello ascensore",
  "Oggetti di tutti i giorni": "bottone candela cerniera chiave lucchetto ombrello orologio portafoglio sveglia valigia zaino forbici gomma penna lavagna francobollo",
  "Bagno e pulizia": "asciugamano pettine sapone spazzolino spugna rubinetto",
  "Elettrodomestici": "frigorifero lavatrice aspirapolvere",
  "Attrezzi": "cacciavite martello pinza",
  "Vestiti e accessori": "cappello guanto sciarpa occhiali borsa",
 },
 "Tecnologia": {
  "Computer e internet": "algoritmo modem mouse password router stampante tastiera schermo",
  "Telefoni, audio e video": "altoparlante batteria caricabatterie cuffie fotocamera microfono proiettore telecomando telefono drone",
 },
 "Trasporti e viaggi": {
  "Su strada": "autobus automobile bicicletta camion trattore semaforo ponte",
  "Treni e funivie": "metropolitana stazione tram treno funivia",
  "In aria": "aereo aeroporto elicottero paracadute",
  "In acqua": "ancora canoa faro nave sottomarino",
 },
 "Sport e giochi": {
  "Sport di squadra": "calcio pallavolo rugby arbitro",
  "Sport individuali": "arrampicata atletica ciclismo ginnastica nuoto pattinaggio scherma sci tennis",
  "Giochi": "altalena aquilone puzzle scacchi",
 },
 "Persone e mestieri": {
  "Mestieri": "architetto archivista astronauta bibliotecario calzolaio cuoco fisioterapista insegnante notaio pompiere",
  "Luoghi di lavoro": "ospedale",
 },
 "Mente ed emozioni": {
  "Emozioni": "gelosia invidia nostalgia paura rabbia solitudine sorpresa vergogna speranza empatia",
  "Qualità e valori": "coraggio curiosità fiducia libertà pazienza",
  "Idee e pensiero": "ambivalenza catarsi epistemologia euristica paradosso memoria",
 },
}

REGOLE = [
 "Ogni parola va in UNA sola categoria e UNA sola sottocategoria, scelte dall'elenco.",
 "Decide il senso che hanno gli indizi, non il primo significato della parola: «mosca» con indizi sulla Piazza Rossa è Geografia > Città del mondo, non un insetto; «ancora» con indizi sulla nave è Trasporti > In acqua.",
 "Si guarda cosa È la cosa, non dove la si trova: «ascensore» è un pezzo della casa (Mobili e stanze), non un trasporto; «telescopio» sta con lo Spazio perché serve solo a guardare il cielo.",
 "Un luogo con un nome proprio va in Geografia anche se è famoso per la storia (Egitto, Grecia sono Paesi del mondo). Va in Storia solo se esiste soprattutto come luogo storico (Pompei, Colosseo).",
 "Le isole che sono anche uno Stato (Madagascar, Islanda) vanno tra i Paesi; le isole che non sono Stati (Sardegna, Groenlandia, Hawaii) tra Isole e penisole.",
 "Se una parola sta bene in due posti, vince quello più preciso: «ghiacciaio» va con le montagne, «vesuvio» con i vulcani e non con le Città italiane.",
 "Un mestiere va in Persone e mestieri anche se legato a un altro tema (astronauta, cuoco, arbitro escluso: l'arbitro va con lo sport di squadra perché senza partita non esiste).",
 "Le parole astratte: le emozioni (si provano) in Emozioni; i pregi e i valori (si hanno o si difendono) in Qualità e valori; i concetti da studio o da ragionamento in Idee e pensiero.",
 "Fenomeni: quelli del cielo e del tempo atmosferico in Cielo e meteo; quelli che si spiegano con una legge (attrito, eco, ombra) in Fisica; quelli della Terra solida in Scienze della Terra.",
 "Se nessuna sottocategoria va bene, NON forzare: proponi una sottocategoria nuova dentro la categoria giusta, con un nome breve (2-4 parole). L'admin la approva prima che compaia nel gioco.",
 "Mai creare categorie nuove senza approvazione; le sottocategorie vuote (Antico Egitto, Grecia antica, Medioevo, Storia moderna) servono proprio a essere riempite con enigmi nuovi.",
]

DIFFICILI = {
 "mosca": "Città del mondo: gli indizi parlano della capitale russa, non dell'insetto.",
 "ancora": "In acqua: è l'attrezzo della nave, non l'avverbio.",
 "egitto": "Paesi del mondo: è uno Stato di oggi; i suoi enigmi sull'antichità vanno invece in Storia > Antico Egitto.",
 "pompei": "Antica Roma: esiste soprattutto come città romana sepolta dal Vesuvio.",
 "colosseo": "Antica Roma: monumento romano, anche se sta a Roma.",
 "madagascar": "Paesi del mondo: è un'isola ma anche uno Stato.",
 "islanda": "Paesi del mondo: isola e Stato.",
 "acqua": "Chimica ed elementi: gli indizi parlano della molecola e del solvente, non del bagno.",
 "eco": "Fisica: suono riflesso.",
 "ombra": "Fisica: zona senza luce dietro un corpo.",
 "memoria": "Idee e pensiero: funzione della mente, non organo del corpo.",
 "sonno": "Corpo umano: è uno stato fisico del corpo.",
 "ponte": "Su strada: serve ad attraversare, sta con le strade.",
 "ascensore": "Mobili e stanze: è una parte dell'edificio, non un mezzo di trasporto.",
 "telescopio": "Spazio e astronomia: serve solo a guardare il cielo (il microscopio invece è uno Strumento scientifico).",
 "razzo": "Spazio e astronomia: porta nello spazio.",
 "astronauta": "Mestieri: è una persona e un lavoro.",
 "arbitro": "Sport di squadra: esiste solo dentro la partita.",
 "ghiacciaio": "Montagne e vulcani: sta sulle montagne; il ghiaccio invece è in Cielo e meteo.",
 "terremoto": "Scienze della Terra: fenomeno della Terra solida, non del cielo.",
 "bussola": "Carte e orientamento: strumento per orientarsi, insieme a mappa e bandiera.",
 "bandiera": "Carte e orientamento: simbolo di un Paese.",
 "nido": "Uccelli: gli indizi dicono dove gli uccelli depongono le uova.",
 "dissonanza": "Musica e strumenti: termine musicale.",
 "drone": "Telefoni, audio e video: oggetto elettronico con telecamera.",
 "faro": "In acqua: guida le navi.",
 "marea": "Mari, laghi e oceani: movimento del mare.",
 "ospedale": "Luoghi di lavoro: dove lavorano medici e infermieri.",
 "lavagna": "Oggetti di tutti i giorni: oggetto di scuola.",
}

parole = {}
for c, subs in T.items():
    for s, ws in subs.items():
        for w in ws.split():
            w = w.replace("_", " ")
            if w in parole:
                sys.exit(f"doppione: {w} in {parole[w]} e {c}/{s}")
            parole[w] = [c, s]

catalogo = {x["parola"] for x in json.load(open(sys.argv[1]))["enigmi"]}
manca, extra = catalogo - set(parole), set(parole) - catalogo
if manca or extra:
    sys.exit(f"mancano: {sorted(manca)}  in più: {sorted(extra)}")

out = {
 "versione": 1,
 "aggiornato": "2026-12-01",
 "tassonomia": {c: list(subs) for c, subs in T.items()},
 "regole": REGOLE,
 "casi_difficili": DIFFICILI,
 "parole": dict(sorted(parole.items())),
}
json.dump(out, open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
from collections import Counter
print(len(parole), "parole;", Counter(v[0] for v in parole.values()).most_common())
