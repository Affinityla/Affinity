#!/bin/bash
# Avvio automatico di Aehtra: da mettere nel "Container Start Command" del pod RunPod.
# Scarica sempre l'ultima versione degli script dal server, poi parte.
mkdir -p /workspace/aehtra/script
cd /workspace/aehtra/script || exit 1
S=${AFFINITY_URL:-https://affinity.sascau1607.workers.dev}
for f in aehtra_avvio.py aehtra_addestra.py aehtra_server.py aehtra_voce.py; do
  curl -fsSL "$S/pod/$f" -o "$f.nuovo" && mv "$f.nuovo" "$f"
done
python3 -c "import fastapi, uvicorn" 2>/dev/null || pip install -q fastapi uvicorn
# Librerie per caricare il modello (su un pod nuovo l'ambiente Python riparte da zero:
# /workspace persiste, i pacchetti installati col pip no, vanno rimessi ogni volta).
# --upgrade su transformers: Qwen3.5 richiede una versione recente (la scheda del
# modello lo segnala esplicitamente), e qui ripartiamo comunque da un ambiente vuoto.
python3 -c "import transformers, accelerate, bitsandbytes, peft, sentencepiece" 2>/dev/null \
  || pip install -q --upgrade transformers accelerate bitsandbytes peft sentencepiece
# La voce di Aehtra (Qwen3-TTS) in un ambiente separato: qwen-tts vuole
# transformers==4.57.3, che romperebbe il modello di Aehtra (Qwen3.5). Gira in
# sottofondo e non rallenta l'avvio della chat; l'ambiente resta in /workspace,
# quindi l'installazione lunga si fa solo la prima volta su ogni pod.
(
  # Prima si aspetta che Aehtra sia pronta (porta 8000): così l'installazione
  # della voce non le ruba banda e CPU mentre scarica e carica il modello.
  for i in $(seq 1 360); do curl -fs -m 5 http://127.0.0.1:8000/salute | grep -q '"pronto":true' && break; sleep 10; done
  V=/workspace/aehtra/venv-voce
  command -v sox >/dev/null 2>&1 || (apt-get update -qq && apt-get install -y -qq sox libsox-fmt-all) >/dev/null 2>&1
  [ -x "$V/bin/python" ] || python3 -m venv "$V"
  "$V/bin/python" -c "import qwen_tts, fastapi, uvicorn, hf_transfer" 2>/dev/null \
    || "$V/bin/pip" install -q qwen-tts fastapi uvicorn hf_transfer
  exec "$V/bin/python" aehtra_voce.py
) >> /workspace/aehtra/voce.log 2>&1 &
python3 aehtra_avvio.py >> /workspace/aehtra/avvio.log 2>&1
