"""Indicizza le definizioni dei sostantivi del dizionario di AFFINITY."""
import json
import re
from collections import Counter
from pathlib import Path

root = Path(__file__).resolve().parents[1]
vocabolario = (root / "apps/gioco/assets/dati/vocabolario.txt").read_text().splitlines()
comuni = set(vocabolario[:32000])
ignorate = set("""anche altre altri altro alcune alcuni avere ciascun colui come degli della
delle detto dice diversi dove erano essere forma genere loro molto nome ogni oltre parte
particolare possono possibile presso prima primo quale quali quando quasi quello questa
queste questi questo relativo senza significa simile sono sorta sotto specie spesso stato
sulla sulle tempo tipo tutti tutto viene volte""".split())
indice = {}
for file in sorted((root / "diz").glob("*.json")):
    dizionario = json.loads(file.read_text())
    if not isinstance(dizionario, dict):
        continue
    for parola, voci in dizionario.items():
        if parola not in comuni or len(parola) < 3 or not isinstance(voci, list):
            continue
        radici = set()
        for voce in voci:
            if not isinstance(voce, dict) or voce.get("p") != "noun":
                continue
            for senso in voce.get("s", [])[:2]:
                for frase in senso.get("g", [])[:1]:
                    for token in re.findall("[a-zàèìòùé]{4,}", frase.lower()):
                        if token not in ignorate and token != parola:
                            radici.add(re.sub("[aeio]$", "", token))
        if radici:
            indice[parola] = sorted(radici)
frequenze = Counter(r for v in indice.values() for r in v)
compatto = {p: " ".join(sorted(v, key=frequenze.get)[:10]) for p, v in indice.items()}
(root / "eco/lessico_rivali.json").write_text(json.dumps(compatto, ensure_ascii=False, separators=(",", ":")) + "\n")
