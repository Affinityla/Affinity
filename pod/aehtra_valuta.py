#!/usr/bin/env python3
"""Prova di Aethra su enigmi mai visti in addestramento (1/12/2026).
Uso: aehtra_valuta.py prova.jsonl esito.json  — chiede al server locale di
indovinare la parola dai 5 indizi e conta le risposte giuste per lingua; in
più salva tre risposte di chat libera in italiano, da rileggere a mano."""
import json, re, sys, unicodedata, urllib.request

def norm(s):
    s = unicodedata.normalize("NFD", str(s).lower().replace("ß", "ss"))
    return re.sub(r"[^a-z0-9]+", " ", "".join(c for c in s if unicodedata.category(c) != "Mn")).strip()

def chiedi(msgs, max_tokens=40, temperature=0.0):
    corpo = json.dumps({"messages": msgs, "max_tokens": max_tokens, "temperature": temperature}).encode()
    rq = urllib.request.Request("http://127.0.0.1:8000/v1/chat/completions", data=corpo, headers={"content-type": "application/json"})
    return json.loads(urllib.request.urlopen(rq, timeout=120).read())["choices"][0]["message"]["content"]

righe = [json.loads(r) for r in open(sys.argv[1]) if r.strip()]
giuste, totale, json_ok, sbagli = {}, {}, 0, []
for r in righe:
    l = r["lingua"]; totale[l] = totale.get(l, 0) + 1
    try:
        t = chiedi(r["messages"])
    except Exception as e:
        t = "ERRORE " + str(e)[:80]
    m = re.search(r'"parola"\s*:\s*"([^"]*)"', t)
    json_ok += bool(m)
    risposta = m.group(1) if m else t
    if norm(risposta) in {norm(f) for f in r["forme"]}:
        giuste[l] = giuste.get(l, 0) + 1
    else:
        sbagli.append([l, r["forme"][0], t[:80]])
chat = {}
for d in ["Ciao, chi sei?", "Dammi un indizio, uno solo, per la parola «faro».", "Qual è la capitale della Francia? Rispondi in una frase."]:
    try:
        chat[d] = chiedi([{"role": "user", "content": d}], 120, 0.3)
    except Exception as e:
        chat[d] = "ERRORE " + str(e)[:80]
esito = {"giuste": giuste, "totale": totale, "somma": sum(giuste.values()), "su": len(righe), "json_valido": json_ok, "sbagli": sbagli[:40], "chat": chat}
json.dump(esito, open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
print(esito["somma"], "su", esito["su"])
