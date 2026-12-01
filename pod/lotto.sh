#!/bin/bash
# Addestramento a lotto di Aethra (1/12/2026): dati verificati + coda del pod.
# Fa tutto da solo e scrive l'andamento in /workspace/lotto_stato.txt
B=/workspace/aehtra; D=$B/lotto; S=${AFFINITY_URL:-https://affinity.sascau1607.workers.dev}; ST=/workspace/lotto_stato.txt
UA="Mozilla/5.0 (X11; Linux x86_64) AehtraPod/1.0"
mkdir -p $D; cd $B/script
# la chiave del server si prende da Aehtra già accesa, così anche il primo messaggio arriva al server
TP=$(pgrep -f 'uvicorn aehtra_server:app' | head -1); [ -n "$TP" ] && export $(tr '\0' '\n' < /proc/$TP/environ | grep -E '^AFFINITY_TOKEN=' | head -1)
# l'andamento va anche sul server: il disco del pod si cancella se il pod si ferma (1/12/2026)
dico() { echo "$(date +%H:%M:%S) $*" >> $ST; curl -s -m 15 -A "$UA" -X POST "$S/api/aehtra/lotto-stato?k=$(python3 -c 'import os,urllib.parse;print(urllib.parse.quote(os.environ.get("AFFINITY_TOKEN","")))')" -H 'content-type: application/json' -d "$(python3 -c 'import json,sys;print(json.dumps({"riga":sys.argv[1]}))' "$(date +%H:%M:%S) $*")" > /dev/null 2>&1 || true; }
# PEZZO=aethra_01 -> impara solo quel file (+ 100 esempi dei pezzi già fatti, per non dimenticarli)
if [ -n "$PEZZO" ]; then dico "inizio pezzo $PEZZO"; else : > $ST; dico "inizio"; fi
for f in aehtra_addestra.py aehtra_valuta.py aehtra_server.py; do curl -fsSL "$S/pod/$f" -o "$f.nuovo" && mv "$f.nuovo" "$f"; done
# I dati non stanno più nella repo pubblica: si caricano a mano in /workspace/dati_privati (*.jsonl; prova.jsonl = prova esclusa)
PRIV=/workspace/dati_privati
ls $PRIV/*.jsonl > /dev/null 2>&1 || { dico "ERRORE: nessun dato in $PRIV"; exit 1; }
cp $PRIV/prova.jsonl $D/prova.jsonl 2>/dev/null; cat $PRIV/prova_quotidiano.jsonl >> $D/prova.jsonl 2>/dev/null # esame di uso comune, mai addestrato
if [ -n "$PEZZO" ]; then
  [ -s $PRIV/$PEZZO.jsonl ] || { dico "ERRORE: manca $PRIV/$PEZZO.jsonl"; exit 1; }
  cp $PRIV/$PEZZO.jsonl $D/nuovi.jsonl; [ -s $D/fatti.jsonl ] && shuf -n 100 $D/fatti.jsonl > $D/ripasso.jsonl || : > $D/ripasso.jsonl
else cat $(ls $PRIV/*.jsonl | grep -v '/prova.jsonl$' | grep -v '/prova_quotidiano.jsonl$') > $D/nuovi.jsonl; : > $D/ripasso.jsonl; fi
grep -q "tok = getattr" aehtra_addestra.py || { dico "ERRORE: script vecchio"; exit 1; }
# la coda del pod si mette da parte, così il ciclo automatico non parte insieme
Q=$B/feedback/esempi_da_imparare.jsonl
[ -s $Q ] && cat $Q >> $D/coda.jsonl && : > $Q
cat $D/nuovi.jsonl $D/ripasso.jsonl > $D/dati.jsonl
# la coda del pod NON si impara senza controllo (regola: dati verificati prima). CODA=1 per includerla.
if [ "${CODA:-0}" = "1" ]; then [ -s $D/coda.jsonl ] && cat $D/coda.jsonl >> $D/dati.jsonl
else [ -s $D/coda.jsonl ] && cat $D/coda.jsonl >> $B/coda_da_verificare.jsonl; : > $D/coda.jsonl; fi
dico "esempi: $(wc -l < $D/nuovi.jsonl) verificati + $(wc -l < $D/ripasso.jsonl) di ripasso + $(wc -l < $D/coda.jsonl 2>/dev/null || echo 0) dalla coda (totale $(wc -l < $D/dati.jsonl))"
# tiene sveglio il pod (si spegne dopo un'ora senza chat)
( while true; do curl -s -m 60 -A "$UA" -X POST "$S/api/aehtra/chat" -H 'content-type: application/json' -d '{"messages":[{"role":"user","content":"ciao"}],"max_tokens":3}' > /dev/null; sleep 900; done ) &
SVEGLIA=$!
[ -f $D/esito_prima.json ] || { python3 aehtra_valuta.py $D/prova.jsonl $D/esito_prima.json >> $D/log.txt 2>&1; dico "prima: $(tail -1 $D/log.txt)"; }
PID=$(pgrep -f 'uvicorn aehtra_server:app' | head -1)
if [ -n "$PID" ]; then tr '\0' '\n' < /proc/$PID/environ | grep -E '^(MODELLO|ADATTATORE|AFFINITY_TOKEN|MODELLO_HF|HF_[A-Z_]*)=' > $D/envs; fi
ENVS=$(tr '\n' ' ' < $D/envs)
echo "$ENVS" | grep -q AFFINITY_TOKEN || { dico "ERRORE: variabili di Aehtra non trovate, non tocco nulla"; kill $SVEGLIA; exit 1; }
A=$B/adattatore
export $(echo $ENVS | tr ' ' '\n' | grep -E '^(MODELLO|MODELLO_HF|HF_|AFFINITY_TOKEN)' | xargs) 
export MODELLO=${MODELLO:-Qwen/Qwen3.5-9B} ADATTATORE=$A DATI=$D/dati.jsonl EPOCHE=${EPOCHE:-2}
# 16 GB liberi non bastano (visto l'1/12): durante l'addestramento Aehtra resta spenta
riavvia() { pkill -f 'uvicorn aehtra_server:app'; sleep 8; nohup env $ENVS ADATTATORE=$A python3 -m uvicorn aehtra_server:app --host 0.0.0.0 --port 8000 >> $B/server.log 2>&1 &
  for i in $(seq 1 90); do sleep 10; curl -s -m 5 127.0.0.1:8000/salute | grep -q '"pronto":true' && return 0; done; return 1; }
# copia di sicurezza dell'adattatore attuale: si rimette se il nuovo va peggio o non parte (1/12/2026)
rm -rf $A.precedente; [ -d $A ] && cp -r $A $A.precedente && dico "copia dell'adattatore attuale fatta"
rimetti() { rm -rf $A.scartato; mv $A $A.scartato 2>/dev/null; [ -d $A.precedente ] && cp -r $A.precedente $A; }
# GPU grande (>= 40 GB liberi nel complesso): Aehtra resta accesa durante l'addestramento e si addestra senza checkpointing
MEM=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -1)
if [ "${MEM:-0}" -ge 60000 ]; then export GC=0; dico "GPU da ${MEM} MB: Aehtra resta accesa"
else pkill -f 'uvicorn aehtra_server:app'; sleep 8; dico "Aehtra spenta per addestrare"; fi
[ -f $D/prova8_ok ] || PROVA=8 python3 aehtra_addestra.py >> $D/log.txt 2>&1 || { dico "ERRORE nella prova a 8 passi: $(tail -3 $D/log.txt | tr '\n' ' ' | cut -c1-300)"; cat $D/coda.jsonl >> $Q 2>/dev/null; rm -f $D/coda.jsonl; riavvia; dico "Aehtra riaccesa senza modifiche"; kill $SVEGLIA; exit 1; }
touch $D/prova8_ok; dico "parto${PEZZO:+ con $PEZZO}"
python3 aehtra_addestra.py >> $D/log.txt 2>&1
if [ $? -ne 0 ] || [ ! -f $A/adapter_config.json ]; then dico "ERRORE in addestramento: $(tail -3 $D/log.txt | tr '\n' ' ' | cut -c1-300)"; cat $D/coda.jsonl >> $Q 2>/dev/null; rm -f $D/coda.jsonl; riavvia; dico "Aehtra riaccesa senza modifiche"; kill $SVEGLIA; exit 1; fi
dico "addestramento finito: $(grep passo $D/log.txt | tail -1)"
if riavvia; then
  python3 aehtra_valuta.py $D/prova.jsonl $D/esito_dopo.json >> $D/log.txt 2>&1; dico "dopo: $(tail -1 $D/log.txt)"
  P=$(python3 -c "import json;print(json.load(open('$D/esito_prima.json'))['somma'])"); N2=$(python3 -c "import json;print(json.load(open('$D/esito_dopo.json'))['somma'])")
  # esame doppio (1/12/2026): anche le domande di uso comune non devono calare di più di 3
  Q1=$(python3 -c "import json;print(json.load(open('$D/esito_prima.json')).get('quotidiano',0))"); Q2=$(python3 -c "import json;print(json.load(open('$D/esito_dopo.json')).get('quotidiano',0))")
  # ogni esame resta salvato con il suo nome, per vedere quali domande cambiano
  mkdir -p $D/esami; T=$(date +%m%d_%H%M); cp $D/esito_prima.json $D/esami/${T}_${PEZZO:-lotto}_prima.json; cp $D/esito_dopo.json $D/esami/${T}_${PEZZO:-lotto}_dopo.json
  [ "${Q1:-0}" -gt 0 ] && dico "uso comune: $Q1 -> $Q2"
  if [ "$N2" -lt "$((P-3))" ] || [ "${Q2:-0}" -lt "$((${Q1:-0}-3))" ]; then dico "${PEZZO:+$PEZZO }PEGGIORATA ($P -> $N2): rimetto l'adattatore di prima"; rimetti; riavvia; dico "tornata alla versione di prima"
  else dico "${PEZZO:+$PEZZO }TENUTA ($P -> $N2)"; cp $D/esito_dopo.json $D/esito_prima.json; [ -n "$PEZZO" ] && cat $D/nuovi.jsonl >> $D/fatti.jsonl; ( cd $B/script && ADATTATORE=$A python3 aehtra_adattatore.py salva "lotto $(date +%d/%m) ${PEZZO:-01-05} $P -> $N2" >> $D/log.txt 2>&1 && dico "adattatore nuovo salvato sul server" || dico "ATTENZIONE: adattatore non salvato sul server" ); cat $D/coda.jsonl >> $B/feedback/esempi_imparati.jsonl 2>/dev/null; cat $D/nuovi.jsonl >> $B/feedback/esempi_imparati.jsonl; rm -f $D/coda.jsonl; fi
else dico "ERRORE: Aehtra non riparte con l'adattatore nuovo, rimetto quello di prima"; rimetti; riavvia; fi
kill $SVEGLIA; dico "FINE${PEZZO:+ pezzo $PEZZO}"
