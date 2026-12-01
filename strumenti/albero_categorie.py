"""Albero delle categorie di AFFINITY (bozza 1/12/2026, da approvare da Andrei).

Livelli: Categoria > Area > Tema > Dettaglio. Il dettaglio c'è solo dove serve.
Etichette trasversali per ogni enigma: Luogo e Epoca.
Uso: python3 albero_categorie.py  → scrive contenuti/albero.json e stampa l'albero in markdown.
"""
import json
import sys

LUOGHI = ["Italia", "Europa", "Africa", "Asia", "Americhe", "Oceania", "Mondo intero", "Spazio"]
EPOCHE = ["Preistoria", "Antichità", "Medioevo", "Età moderna", "Ottocento", "Novecento", "Oggi"]

# Ogni nodo: "Nome": {figli} oppure "Nome": [dettagli] oppure "Nome": None (foglia)
ALBERO = {
    "Geografia": {
        "Italia": {"Regioni e città": ["Capoluoghi", "Borghi e città d'arte"], "Fiumi e laghi d'Italia": None,
                   "Monti e vulcani d'Italia": None, "Isole e coste d'Italia": None},
        "Europa": {"Paesi e capitali d'Europa": None, "Città europee": None, "Fiumi e catene d'Europa": None},
        "Mondo": {"Paesi del mondo": ["Africa", "Asia", "Americhe", "Oceania"], "Grandi città del mondo": None,
                  "Bandiere e simboli": None},
        "Natura della Terra": {"Fiumi": None, "Mari, laghi e oceani": None, "Montagne e vulcani": None,
                               "Deserti e foreste": None, "Isole e penisole": None},
        "Orientarsi": {"Carte e mappe": None, "Punti cardinali e confini": None},
    },
    "Storia": {
        "Preistoria": {"Uomini della preistoria": None, "Dinosauri e fossili": None},
        "Antichità": {"Antico Egitto": ["Faraoni", "Piramidi e templi", "Vita sul Nilo"],
                      "Mesopotamia e Persia": None,
                      "Grecia antica": ["Città e guerre", "Filosofi e scienziati", "Olimpiadi e teatro"],
                      "Antica Roma": ["Imperatori e generali", "Monumenti", "Vita quotidiana", "Esercito"],
                      "Popoli antichi": ["Etruschi", "Celti", "Fenici"]},
        "Medioevo": {"Castelli e cavalieri": None, "Comuni e signorie": None, "Crociate": None,
                     "Vichinghi": None, "Monasteri e cattedrali": None},
        "Età moderna": {"Esploratori e scoperte": None, "Rinascimento": None, "Rivoluzioni": None,
                        "Re, regine e imperi": None},
        "Ottocento e Novecento": {"Risorgimento": None, "Rivoluzione industriale": None,
                                  "Guerre mondiali": None, "Conquiste dello spazio": None},
    },
    "Miti e religioni": {
        "Mitologie antiche": {"Dei greci e romani": None, "Eroi e mostri del mito": None,
                              "Dei egizi": None, "Mitologia nordica": None},
        "Religioni del mondo": {"Luoghi sacri": None, "Feste religiose": None, "Simboli e riti": None},
        "Leggende e folklore": {"Creature fantastiche": None, "Leggende italiane": None, "Fiabe classiche": None},
    },
    "Arte e cultura": {
        "Arti visive": {"Pittura": ["Tecniche e colori", "Grandi pittori"], "Scultura": None,
                        "Architettura": ["Stili", "Monumenti famosi"], "Fotografia": None},
        "Letteratura": {"Libri e scrittura": None, "Poesia": None, "Grandi autori": None, "Personaggi classici": None},
        "Musica": {"Strumenti": ["A corde", "A fiato", "A percussione", "A tastiera"], "Generi musicali": None,
                   "Opera e teatro musicale": None, "Note e teoria": None},
        "Spettacolo": {"Teatro": None, "Cinema": None, "Danza": None, "Circo": None},
    },
    "Lingua e parole": {
        "Grammatica": {"Parti del discorso": None, "Punteggiatura": None},
        "Modi di dire": {"Proverbi": None, "Espressioni italiane": None},
        "Parole speciali": {"Parole straniere in italiano": None, "Parole antiche": None, "Dialetti": None},
        "Comunicare": {"Scrittura e alfabeti": None, "Posta e messaggi": None},
    },
    "Scienza": {
        "Spazio": {"Sistema solare": ["Pianeti", "Sole e Luna"], "Stelle e galassie": None,
                   "Esplorazione spaziale": None},
        "Fisica": {"Forze e movimento": None, "Luce e suono": None, "Elettricità e magnetismo": None,
                   "Energia e calore": None},
        "Chimica": {"Elementi": None, "Materiali e sostanze": None, "Reazioni": None},
        "Corpo umano": {"Organi": None, "Ossa e muscoli": None, "Sensi": None, "Salute e medicina": None},
        "Biologia": {"Cellule e vita": None, "Evoluzione": None},
        "Scienze della Terra": {"Rocce e minerali": None, "Terremoti e vulcani": None, "Ghiacci e acque": None},
        "Matematica": {"Numeri": None, "Forme e geometria": None, "Misure": None},
        "Strumenti scientifici": None,
    },
    "Natura": {
        "Animali": {"Mammiferi": ["Domestici", "Della fattoria", "Selvatici"], "Uccelli": None,
                    "Animali del mare": None, "Rettili e anfibi": None, "Insetti e piccoli animali": None},
        "Piante": {"Alberi": None, "Fiori": None, "Erbe e piante": None, "Funghi": None},
        "Cielo e meteo": {"Fenomeni del cielo": None, "Tempo e stagioni": None},
        "Ambienti": {"Bosco e montagna": None, "Mare e costa": None, "Giungla e savana": None, "Poli e ghiacci": None},
        "Ecologia": {"Riciclo e rifiuti": None, "Energia pulita": None},
    },
    "Cibo e cucina": {
        "Cucina italiana": {"Primi piatti": None, "Secondi e contorni": None, "Pizza e pane": None,
                            "Specialità regionali": None},
        "Cucine del mondo": {"Asia": None, "Americhe": None, "Europa": None},
        "Ingredienti": {"Frutta": None, "Verdura": None, "Spezie ed erbe": None, "Formaggi e salumi": None,
                        "Cereali e legumi": None},
        "Dolci e colazione": {"Dolci italiani": None, "Gelati e dessert": None, "Colazione": None},
        "Bevande": {"Caffè e tè": None, "Bevande fredde": None},
        "In cucina": {"Utensili": None, "Modi di cucinare": None, "A tavola": None},
    },
    "Casa e oggetti": {
        "Casa": {"Stanze": None, "Mobili": None, "Bagno e pulizia": None},
        "Oggetti di tutti i giorni": {"In tasca e in borsa": None, "Scuola e ufficio": None, "Giocattoli": None},
        "Elettrodomestici": None,
        "Attrezzi e fai da te": None,
        "Moda": {"Vestiti": None, "Scarpe e accessori": None, "Gioielli": None, "Tessuti": None},
    },
    "Tecnologia": {
        "Computer e internet": {"Hardware": None, "Software e app": None, "Rete e social": None},
        "Telefoni, audio e video": None,
        "Invenzioni": {"Invenzioni antiche": None, "Invenzioni moderne": None},
        "Robot e intelligenza artificiale": None,
        "Energia e macchine": None,
    },
    "Trasporti e viaggi": {
        "Su strada": {"Auto e moto": None, "Bici": None, "Strade e segnali": None},
        "Su rotaia": None,
        "In aria": {"Aerei": None, "Aeroporti": None},
        "In acqua": {"Navi e barche": None, "Porti": None},
        "Viaggiare": {"Vacanze": None, "Alberghi e valigie": None, "Monumenti da visitare": None},
    },
    "Sport e giochi": {
        "Sport di squadra": {"Calcio": None, "Basket e pallavolo": None, "Altri sport di squadra": None},
        "Sport individuali": {"Atletica": None, "Sport d'acqua": None, "Sport invernali": None,
                              "Sport di combattimento": None, "Tennis e racchette": None},
        "Grandi eventi": {"Olimpiadi": None, "Campionati": None},
        "Giochi": {"Giochi da tavolo": None, "Carte e dadi": None, "Giochi all'aperto": None, "Videogiochi": None},
    },
    "Persone e società": {
        "Mestieri": {"Mestieri di una volta": None, "Professioni di oggi": None, "Mestieri artigiani": None},
        "Luoghi di lavoro": None,
        "Famiglia e vita": {"Famiglia e parentela": None, "Età della vita": None, "Feste e ricorrenze": None},
        "Città e comunità": {"Edifici pubblici": None, "Negozi": None, "Leggi e governo": None},
        "Soldi ed economia": None,
    },
    "Mente ed emozioni": {
        "Emozioni": {"Emozioni positive": None, "Emozioni difficili": None},
        "Carattere": {"Qualità e valori": None, "Difetti": None},
        "Pensiero": {"Idee e conoscenza": None, "Memoria e sogni": None, "Logica ed enigmi": None},
    },
}

# Dove vanno le sottocategorie vecchie (versione 1, quella dell'app 1.16.0) nel nuovo albero
VECCHIE = {
    ("Geografia", "Paesi del mondo"): ["Geografia", "Mondo", "Paesi del mondo"],
    ("Geografia", "Città del mondo"): ["Geografia", "Mondo", "Grandi città del mondo"],
    ("Geografia", "Città italiane"): ["Geografia", "Italia", "Regioni e città"],
    ("Geografia", "Isole e penisole"): ["Geografia", "Natura della Terra", "Isole e penisole"],
    ("Geografia", "Fiumi"): ["Geografia", "Natura della Terra", "Fiumi"],
    ("Geografia", "Mari, laghi e oceani"): ["Geografia", "Natura della Terra", "Mari, laghi e oceani"],
    ("Geografia", "Montagne e vulcani"): ["Geografia", "Natura della Terra", "Montagne e vulcani"],
    ("Geografia", "Deserti, foreste e paesaggi"): ["Geografia", "Natura della Terra", "Deserti e foreste"],
    ("Geografia", "Carte e orientamento"): ["Geografia", "Orientarsi", "Carte e mappe"],
    ("Storia", "Antico Egitto"): ["Storia", "Antichità", "Antico Egitto"],
    ("Storia", "Antica Roma"): ["Storia", "Antichità", "Antica Roma"],
    ("Storia", "Grecia antica"): ["Storia", "Antichità", "Grecia antica"],
    ("Storia", "Medioevo"): ["Storia", "Medioevo"],
    ("Storia", "Storia moderna"): ["Storia", "Età moderna"],
    ("Arte e cultura", "Libri e scrittura"): ["Arte e cultura", "Letteratura", "Libri e scrittura"],
    ("Arte e cultura", "Arte e spettacolo"): ["Arte e cultura", "Arti visive"],
    ("Arte e cultura", "Musica e strumenti"): ["Arte e cultura", "Musica", "Strumenti"],
    ("Scienza", "Spazio e astronomia"): ["Scienza", "Spazio"],
    ("Scienza", "Fisica"): ["Scienza", "Fisica"],
    ("Scienza", "Chimica ed elementi"): ["Scienza", "Chimica"],
    ("Scienza", "Corpo umano"): ["Scienza", "Corpo umano"],
    ("Scienza", "Biologia"): ["Scienza", "Biologia"],
    ("Scienza", "Scienze della Terra"): ["Scienza", "Scienze della Terra"],
    ("Scienza", "Strumenti scientifici"): ["Scienza", "Strumenti scientifici"],
    ("Natura", "Animali di casa e della fattoria"): ["Natura", "Animali", "Mammiferi"],
    ("Natura", "Animali selvatici"): ["Natura", "Animali", "Mammiferi", "Selvatici"],
    ("Natura", "Uccelli"): ["Natura", "Animali", "Uccelli"],
    ("Natura", "Animali del mare"): ["Natura", "Animali", "Animali del mare"],
    ("Natura", "Insetti e piccoli animali"): ["Natura", "Animali", "Insetti e piccoli animali"],
    ("Natura", "Piante e fiori"): ["Natura", "Piante"],
    ("Natura", "Cielo e meteo"): ["Natura", "Cielo e meteo"],
    ("Cibo e cucina", "Frutta"): ["Cibo e cucina", "Ingredienti", "Frutta"],
    ("Cibo e cucina", "Verdura"): ["Cibo e cucina", "Ingredienti", "Verdura"],
    ("Cibo e cucina", "Piatti italiani"): ["Cibo e cucina", "Cucina italiana"],
    ("Cibo e cucina", "Dolci e colazione"): ["Cibo e cucina", "Dolci e colazione"],
    ("Cibo e cucina", "Ingredienti"): ["Cibo e cucina", "Ingredienti"],
    ("Cibo e cucina", "In cucina"): ["Cibo e cucina", "In cucina"],
    ("Casa e oggetti", "Mobili e stanze"): ["Casa e oggetti", "Casa"],
    ("Casa e oggetti", "Oggetti di tutti i giorni"): ["Casa e oggetti", "Oggetti di tutti i giorni"],
    ("Casa e oggetti", "Bagno e pulizia"): ["Casa e oggetti", "Casa", "Bagno e pulizia"],
    ("Casa e oggetti", "Elettrodomestici"): ["Casa e oggetti", "Elettrodomestici"],
    ("Casa e oggetti", "Attrezzi"): ["Casa e oggetti", "Attrezzi e fai da te"],
    ("Casa e oggetti", "Vestiti e accessori"): ["Casa e oggetti", "Moda"],
    ("Tecnologia", "Computer e internet"): ["Tecnologia", "Computer e internet"],
    ("Tecnologia", "Telefoni, audio e video"): ["Tecnologia", "Telefoni, audio e video"],
    ("Trasporti e viaggi", "Su strada"): ["Trasporti e viaggi", "Su strada"],
    ("Trasporti e viaggi", "Treni e funivie"): ["Trasporti e viaggi", "Su rotaia"],
    ("Trasporti e viaggi", "In aria"): ["Trasporti e viaggi", "In aria"],
    ("Trasporti e viaggi", "In acqua"): ["Trasporti e viaggi", "In acqua"],
    ("Sport e giochi", "Sport di squadra"): ["Sport e giochi", "Sport di squadra"],
    ("Sport e giochi", "Sport individuali"): ["Sport e giochi", "Sport individuali"],
    ("Sport e giochi", "Giochi"): ["Sport e giochi", "Giochi"],
    ("Persone e mestieri", "Mestieri"): ["Persone e società", "Mestieri"],
    ("Persone e mestieri", "Luoghi di lavoro"): ["Persone e società", "Luoghi di lavoro"],
    ("Mente ed emozioni", "Emozioni"): ["Mente ed emozioni", "Emozioni"],
    ("Mente ed emozioni", "Qualità e valori"): ["Mente ed emozioni", "Carattere", "Qualità e valori"],
    ("Mente ed emozioni", "Idee e pensiero"): ["Mente ed emozioni", "Pensiero"],
}


def percorsi(nodo, base=()):
    """Tutti i percorsi validi dell'albero (ogni nodo è una destinazione possibile)."""
    out = []
    if isinstance(nodo, dict):
        for k, v in nodo.items():
            out.append(base + (k,))
            out += percorsi(v, base + (k,))
    elif isinstance(nodo, list):
        out += [base + (x,) for x in nodo]
    return out


def markdown():
    righe = []

    def giu(nodo, liv):
        if isinstance(nodo, dict):
            for k, v in nodo.items():
                if liv == 0:
                    righe.append(f"\n### {k}")
                else:
                    extra = f" → {' · '.join(v)}" if isinstance(v, list) else ""
                    righe.append("  " * (liv - 1) + f"- {k}{extra}")
                    if isinstance(v, list):
                        continue
                giu(v, liv + 1)
    giu(ALBERO, 0)
    return "\n".join(righe)


if __name__ == "__main__":
    tutti = percorsi(ALBERO)
    for vecchia, nuova in VECCHIE.items():
        assert tuple(nuova) in tutti, (vecchia, nuova)
    conta = {"categorie": len(ALBERO), "aree": sum(1 for p in tutti if len(p) == 2),
             "temi": sum(1 for p in tutti if len(p) == 3), "dettagli": sum(1 for p in tutti if len(p) == 4)}
    if len(sys.argv) > 1:
        json.dump({"versione": 2, "albero": ALBERO, "luoghi": LUOGHI, "epoche": EPOCHE,
                   "vecchie": {" > ".join(k): v for k, v in VECCHIE.items()}}, open(sys.argv[1], "w"), ensure_ascii=False, indent=1)
    print(conta)
    print(markdown())
