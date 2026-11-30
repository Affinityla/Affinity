#!/bin/bash
# Avvio automatico di Aehtra: da mettere nel "Container Start Command" del pod RunPod.
# Scarica sempre l'ultima versione degli script dal server, poi parte.
mkdir -p /workspace/aehtra/script
cd /workspace/aehtra/script || exit 1
S=${AFFINITY_URL:-https://affinity.sascau1607.workers.dev}
for f in aehtra_avvio.py aehtra_addestra.py aehtra_server.py; do
  curl -fsSL "$S/pod/$f" -o "$f.nuovo" && mv "$f.nuovo" "$f"
done
python3 -c "import fastapi, uvicorn" 2>/dev/null || pip install -q fastapi uvicorn
# Librerie per caricare il modello (su un pod nuovo l'ambiente Python riparte da zero:
# /workspace persiste, i pacchetti installati col pip no, vanno rimessi ogni volta).
# --upgrade su transformers: Qwen3.5 richiede una versione recente (la scheda del
# modello lo segnala esplicitamente), e qui ripartiamo comunque da un ambiente vuoto.
python3 -c "import transformers, accelerate, bitsandbytes, peft, sentencepiece" 2>/dev/null \
  || pip install -q --upgrade transformers accelerate bitsandbytes peft sentencepiece
python3 aehtra_avvio.py >> /workspace/aehtra/avvio.log 2>&1
