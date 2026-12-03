"""Indicizza evidenze del corpus italiano e archi tipizzati per il Worker AFFINITY."""
import base64
import collections
import gzip
import hashlib
import itertools
import json
import math
import re
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
def leggi(nome):
    return json.loads((ROOT / nome).read_bytes())

dati = ROOT / 'apps/gioco/assets/dati'
parole = (dati / 'vocabolario.txt').read_text().split('\n')
catalogo = leggi('apps/gioco/assets/dati/enigmi.json')
extra = {e['parola'] for e in catalogo['enigmi'] + catalogo['classicaExtra']}
revisioni = leggi('eco/revisione_catalogo.json')
extra.update(e['parola'] for e in revisioni)
editor = leggi('eco/legami_editoriali.json')
for gruppo in editor['situazioni'] + editor['categorie']:
    extra.update(gruppo)
for w,legami in editor['relazioni'].items():
    extra.update([w, *legami])
for parola, vicine in editor['vicinanzeSolo'].items():
    extra.update([parola, *vicine])
for e in catalogo['enigmi'] + catalogo['classicaExtra']:
    extra.update(e['forme'])
# Il dizionario mobile è un sottoinsieme del modello di gioco originale a 300 dimensioni.
knowledge = json.loads(b''.join(p.read_bytes() for p in sorted((ROOT/'data').glob('knowledge.p*.json'))))
all_words = {w:i for i,w in enumerate(knowledge['words'])}
for e in catalogo['enigmi'] + revisioni:
    for clue in e.get('indizi') or []:
        extra.update(w for w in re.findall(r'[^\W\d_]+',clue.lower()) if w in all_words)
full_vec = base64.b64decode(knowledge['vectors'])
del knowledge
indice = {w: i for i, w in enumerate(parole)}
indice.update((w, len(parole) + i) for i, w in enumerate(sorted(extra - indice.keys())))
nomi = list(indice)
gruppi = collections.defaultdict(set)
# Ogni coppia ha quattro voti indipendenti, ciascuno da 0 a 100.
evidenze = collections.defaultdict(dict)
def voto(a, b, tipo, valore):
    if a == b or a not in indice or b not in indice:
        return
    i,j = indice[a],indice[b]
    for x,y in [(i,j),(j,i)]:
        parti = evidenze[x].setdefault(y,bytearray(4))
        parti[tipo] = max(parti[tipo], valore)

# Frequenza di co-occorrenza per frase, attenuata per coppie osservate una sola volta.
freq = collections.Counter()
coppie = collections.Counter()
stop = set(leggi('neural/affinity-neural-words.json')[:175])
for nome in leggi('neural/affinity-tatoeba.json')['pieces']:
    for frase in leggi('neural/' + nome)['sentences']:
        ids = sorted({indice[w] for w in re.findall(r'[^\W\d_]+', frase.lower()) if len(w)>2 and w not in stop and w in indice})
        freq.update(ids)
        coppie.update(itertools.combinations(ids, 2))
for (a,b),n in coppie.items():
    if n < 2:
        continue
    forza = n / math.sqrt(freq[a]*freq[b])
    voto(nomi[a],nomi[b],0,min(100, round(100 * math.sqrt(forza) * n/(n+1))))
del coppie
# WordNet + geografia: il tipo dell'arco, mai la distanza vettoriale, decide il segnale.
words = leggi('neural/affinity-neural-words.json')
meta = leggi('neural/affinity-neural-meta.json')
raw = (ROOT / 'neural/affinity-neural-edges.bin').read_bytes()
for i, (a,b) in enumerate(struct.iter_unpack('<II',raw[:meta['edges']*8])):
    x,y = words[a],words[b]
    tipo = meta['edgeTypes'][raw[meta['edges']*8+i]]
    if tipo in ('holo','cause','geo','entail'):
        voto(x,y,1,100)
    if tipo == 'hyper':
        voto(x,y,2,85)
        voto(x,y,3,65)
        gruppi[y].add(x)
    if tipo in ('syn','similar','verbgroup','also'):
        voto(x,y,3,{'syn':100,'similar':85,'verbgroup':70,'also':45}[tipo])
for membri in gruppi.values():
    if 2 <= len(membri) <= 64:
        for x,y in itertools.combinations(membri,2): voto(x,y,2,75)
cat = leggi('apps/gioco/assets/dati/categorie.json')['parole']
for (x,c),(y,d) in itertools.combinations(cat.items(),2):
    if c[0] == d[0]: voto(x,y,2,100 if c == d else 45)
for g in editor['situazioni']:
    for x,y in itertools.combinations(g,2): voto(x,y,0,85)
for g in editor['categorie']:
    for x,y in itertools.combinations(g,2):
        voto(x,y,2,100)
for x,legami in editor['relazioni'].items():
    for y in legami: voto(x,y,1,100)

# Valutazione delle singole coppie nei dieci enigmi iniziali. Le motivazioni
# editoriali spiegano i legami; il motore applica gli stessi cinque pesi.
for parola, vicine in editor['vicinanzeSolo'].items():
    for altra, (contesto, relazione, categoria, somiglianza, _motivo) in vicine.items():
        for tipo, valore in enumerate((contesto, relazione, categoria, somiglianza)):
            voto(parola, altra, tipo, valore)

# Nei lemmi polisemici gli indizi stabiliscono il significato in gioco. Gli archi
# di un'altra accezione non costituiscono evidenza per le prime quattro dimensioni.
for x, estranei in editor['altriSignificati'].items():
    for y in estranei:
        if x in indice and y in indice:
            evidenze[indice[x]].pop(indice[y], None)
            evidenze[indice[y]].pop(indice[x], None)

out=ROOT/'data/affinita'
out.mkdir(exist_ok=True)
(out/'extra.json').write_text(json.dumps(nomi[len(parole):],ensure_ascii=False))
with (out/'vettori-extra.bin').open('wb') as file:
    for w in nomi[len(parole):]:
        i = all_words.get(w)
        file.write(bytes(300) if i is None else full_vec[i*300:i*300+300])
# File statici piccoli: per una nuova soluzione il Worker legge un solo frammento.
for shard in range(64):
    righe={}
    for i in range(shard,len(nomi),64):
        if i not in evidenze: continue
        righe[nomi[i]]=[n for j,parts in sorted(evidenze[i].items())
                         for n in (j, int.from_bytes(parts,'little'))]
    raw=json.dumps(righe,separators=(',',':'),ensure_ascii=False).encode()
    (out/f'{shard}.gz').write_bytes(gzip.compress(raw,compresslevel=6,mtime=0))

# Invalida anche le righe già scaricate se cambiano pesi, corpus o vettori.
firma = hashlib.sha256()
for path in [dati/'vocabolario.txt', dati/'vettori.bin', out/'extra.json',
             out/'vettori-extra.bin', ROOT/'eco/affinita.js', *sorted(out.glob('*.gz'))]:
    firma.update(hashlib.sha256(path.read_bytes()).digest())
(out/'versione.json').write_text(json.dumps({'firma': firma.hexdigest()}))
