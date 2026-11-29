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
python3 aehtra_avvio.py >> /workspace/aehtra/avvio.log 2>&1
