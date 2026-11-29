#!/usr/bin/env python3
"""Prepara i dati leggeri per l'app AFFINITY nativa partendo dal gioco web (ramo main).

Uso: python3 prepara_dati_gioco.py CARTELLA_MAIN CARTELLA_USCITA [N_PAROLE]
"""
import base64, json, os, re, sys
import numpy as np

main, out = sys.argv[1], sys.argv[2]
N = int(sys.argv[3]) if len(sys.argv) > 3 else 80000
os.makedirs(out, exist_ok=True)
K = json.loads(''.join(open(f'{main}/data/knowledge.p0{i}.json').read() for i in range(1, 6)))
D = json.load(open(f'{main}/data/data.json'))
W = K['words']
V = np.frombuffer(base64.b64decode(K['vectors']), dtype=np.int8).reshape(len(W), K['dim']).astype(np.float32)

# 1. enigmi
daily = set(D.get('daily', []))
enigmi = []
for p in D['p']:
    enigmi.append({'id': p[0], 'parola': p[2], 'difficolta': p[3], 'indizi': p[4],
                   'forme': sorted({f.lower() for f in [p[2], *p[5]]}), 'daily': p[0] in daily})
json.dump({'enigmi': enigmi, 'daily': [x for x in D.get('daily', []) if any(e['id'] == x for e in enigmi)]},
          open(f'{out}/enigmi.json', 'w'), ensure_ascii=False, separators=(',', ':'))

# 2. vocabolario e vettori (le N parole più frequenti + tutte le forme degli enigmi)
scelte = list(range(min(N, len(W))))
gia = set(scelte)
VI = {w: i for i, w in enumerate(W)}
for e in enigmi:
    for f in e['forme']:
        i = VI.get(f)
        if i is not None and i not in gia:
            scelte.append(i); gia.add(i)
scelte = [i for i in scelte if re.fullmatch(r"[a-zàèéìòùáíóú']+", W[i]) and W[i] != "'"]
M = V[scelte]
M = M / np.maximum(np.linalg.norm(M, axis=1, keepdims=True), 1e-6)
Q = np.clip(np.round(M * 127), -127, 127).astype(np.int8)
Q.tofile(f'{out}/vettori.bin')
open(f'{out}/vocabolario.txt', 'w').write('\n'.join(W[i] for i in scelte))

# 3. relazioni per enigma (dal lessico WordNet usato dal gioco web)
ids_enigmi = {e['id'] for e in enigmi}
pathids = set()
for pid, d in K['paths'].items():
    if pid in ids_enigmi: pathids |= set(d)
rel = {}
for w, ids in K['lex'].items():
    ids = [i for i in ids if i in pathids]
    if not ids or not re.fullmatch(r"[a-zàèéìòù' ]+", w): continue
    for pid, d in K['paths'].items():
        if pid not in ids_enigmi: continue
        g = max((d.get(i, 0) for i in ids), default=0)
        if g > 0: rel.setdefault(pid, {})[w] = g
json.dump(rel, open(f'{out}/relazioni.json', 'w'), ensure_ascii=False, separators=(',', ':'))

# 4. plurali e sinonimi rigorosi
s = open(f'{main}/modules/m17.js').read()
coppie = re.findall(r'\["([a-zàèéìòù]+)","([a-zàèéìòù]+)"\]', s)
json.dump(coppie, open(f'{out}/plurali.json', 'w'), ensure_ascii=False, separators=(',', ':'))
sin = json.load(open(f'{main}/neural/affinity-sinonimi.json'))['A']
json.dump(sin, open(f'{out}/sinonimi.json', 'w'), ensure_ascii=False, separators=(',', ':'))

for f in sorted(os.listdir(out)):
    print(f, os.path.getsize(f'{out}/{f}'))
print('parole', len(scelte), 'enigmi', len(enigmi), 'con relazioni', len(rel))
