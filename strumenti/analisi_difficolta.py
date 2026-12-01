#!/usr/bin/env python3
"""Analisi della difficoltà di ogni enigma del catalogo, SENZA partite.

Serve a dare un livello di partenza agli enigmi con meno di 10 partite
(al posto di «normale provvisorio"). Usa gli stessi dati dell'app nativa:
  vocabolario.txt  parole in ordine di frequenza (la prima è la più comune)
  vettori.bin      76.219 × 300 int8, una riga per parola del vocabolario
  enigmi.json      il catalogo

Quattro misure, ognuna da 0 (facile) a 1 (difficile):
  rarita     quanto è poco comune la risposta (posizione nel vocabolario, in scala log)
  distanza   quanto la risposta è lontana dagli indizi (1 - somiglianza media)
  fuorvianti quante parole sono più vicine agli indizi della risposta stessa (scala log)
  pochi      pochi indizi = meno aiuti
Punteggio = 0.55 rarita + 0.25 distanza + 0.10 fuorvianti + 0.10 pochi,
(fuorvianti pesa poco: i vettori confondono le parole che sono anche cognomi,
es. formica, merlo, castagna; le parole fuorvianti vere le danno le partite),
poi confrontato con tutto il catalogo (percentile):
  sotto 15 easy · sotto 50 normal · da 50 hard (mai expert o legendary senza partite:
  la frequenza delle parole viene dai giornali e fa sembrare rari animali facili come zebra).

Uso: python3 analisi_difficolta.py <cartella con i 3 file> contenuti/difficolta_analisi.json
"""
import json, math, re, sys
import numpy as np

cart, uscita = sys.argv[1], sys.argv[2]
voc = [r.rstrip("\n") for r in open(f"{cart}/vocabolario.txt", encoding="utf-8")]
N = len(voc)
V = np.frombuffer(open(f"{cart}/vettori.bin", "rb").read(), dtype=np.int8).reshape(N, 300).astype(np.float32)
V /= np.linalg.norm(V, axis=1, keepdims=True) + 1e-9
pos = {}
for i, w in enumerate(voc):
    pos.setdefault(w, i)
enigmi = json.load(open(f"{cart}/enigmi.json", encoding="utf-8"))["enigmi"]

VUOTE = set(voc[:300])  # le parole più comuni non dicono niente
CANDIDATI = 40000       # le risposte plausibili stanno tra le parole più usate
Vc = V[:CANDIDATI]


def parole(t):
    return [w for w in re.findall(r"[a-zàèéìòùA-ZÀÈÉÌÒÙ']+", t.lower()) if len(w) > 2 and w not in VUOTE and w in pos]


def vettore(ws):
    if not ws:
        return None
    v = V[[pos[w] for w in ws]].mean(0)
    return v / (np.linalg.norm(v) + 1e-9)


righe = {}
for e in enigmi:
    p = e["parola"].lower().strip()
    pezzi = [w for w in p.split() if w in pos]
    forme = {f.lower() for f in e.get("forme", [p])} | {p}
    rango = max((pos[w] for w in pezzi), default=N)
    rarita = min(1.0, math.log(rango + 2) / math.log(N))
    va = vettore(pezzi)
    indizi = e.get("indizi", [])
    if va is None:
        righe[p] = {"rarita": 1.0, "distanza": 1.0, "fuorvianti": 1.0, "pochi": 1.0}
        continue
    sim = [float(vettore(parole(x)) @ va) for x in indizi if vettore(parole(x)) is not None]
    distanza = 1 - (sum(sim) / len(sim) if sim else 0)
    centro = vettore([w for x in indizi for w in parole(x)])
    if centro is None:
        fuorv = 1.0
    else:
        s = Vc @ centro
        mia = float(va @ centro)
        davanti = sum(1 for i in np.nonzero(s > mia)[0] if voc[i] not in forme and voc[i] not in pezzi)
        fuorv = min(1.0, math.log(davanti + 1) / math.log(CANDIDATI))
    pochi = max(0.0, (5 - len(indizi)) / 4)
    righe[p] = {"rarita": round(rarita, 3), "distanza": round(distanza, 3), "fuorvianti": round(fuorv, 3), "pochi": round(pochi, 3)}

for r in righe.values():
    r["punteggio"] = round(0.55 * r["rarita"] + 0.25 * r["distanza"] + 0.10 * r["fuorvianti"] + 0.10 * r["pochi"], 4)
ordinati = sorted(righe, key=lambda k: righe[k]["punteggio"])
for i, k in enumerate(ordinati):
    pc = 100 * i / max(1, len(ordinati) - 1)
    righe[k]["percentile"] = round(pc, 1)
    righe[k]["livello"] = "easy" if pc < 15 else "normal" if pc < 50 else "hard"

json.dump({"versione": 1, "formula": "0.55 rarita + 0.25 distanza + 0.10 fuorvianti + 0.10 pochi; percentile <15 easy, <50 normal, altrimenti hard", "parole": righe},
          open(uscita, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
from collections import Counter
print(len(righe), "enigmi", Counter(r["livello"] for r in righe.values()))
for k in ordinati[:5] + ordinati[-5:]:
    print(k, righe[k])
