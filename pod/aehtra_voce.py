"""
La voce di Aehtra (30/11/2026): sintesi vocale con Qwen3-TTS, in un ambiente
Python separato (/workspace/aehtra/venv-voce), perché il pacchetto qwen-tts
richiede transformers==4.57.3, troppo vecchio per il modello di Aehtra
(Qwen3.5). Gira solo in locale sul pod (127.0.0.1:8001); il server di Aehtra
(aehtra_server.py) le passa le richieste da /v1/audio/speech.

La voce è sempre la stessa su tutti i pod:
1. se il sito ha il campione di riferimento (/pod/voce_aehtra.wav + .txt), si
   usa quello;
2. altrimenti, la prima volta, la si "disegna" con il modello VoiceDesign da
   una descrizione e la si salva in /workspace/aehtra/voce (si può poi
   scaricare da /riferimento.wav e mettere nel repo, così vale per tutti i pod);
3. poi il modello Base la clona per ogni frase (design-then-clone, il metodo
   consigliato dagli autori per una voce di personaggio costante).

Espone: POST /parla {testo}  -> audio WAV
        GET  /stato          -> pronta / errore / modello
        GET  /riferimento.wav e /riferimento.txt
"""
import io
import os
import threading
import time
import urllib.request

import numpy as np
import soundfile as sf
import torch
from fastapi import FastAPI, Response
from pydantic import BaseModel

SERVER = os.environ.get("AFFINITY_URL", "https://affinity.sascau1607.workers.dev")
CARTELLA = os.environ.get("AEHTRA_DIR", "/workspace/aehtra") + "/voce"
RIF_WAV = CARTELLA + "/riferimento.wav"
RIF_TXT = CARTELLA + "/riferimento.txt"
LINGUA = "Italian"

DESCRIZIONE_VOCE = (
    "Voce femminile giovane e calda, italiana senza accento straniero, chiara e naturale. "
    "Tono gentile, curioso e un po' giocoso, con un filo di mistero. "
    "Ritmo fluido e scorrevole, pronuncia nitida, nessuna esitazione."
)
TESTO_RIFERIMENTO = (
    "Ciao, sono Aehtra. Mi piace scoprire i legami nascosti tra le parole: "
    "a volte sono evidenti, altre volte bisogna cercarli con un po' di fantasia. "
    "Allora, da dove vuoi cominciare?"
)

app = FastAPI()
_stato = {"pronta": False, "errore": None, "modello": None, "origineVoce": None}
_blocco = threading.Lock()
_modello = None
_prompt = None


def _log(*a):
    print(time.strftime("%H:%M:%S"), "[voce]", *a, flush=True)


def _scarica_riferimento():
    """Prova a prendere dal sito il campione di voce condiviso da tutti i pod."""
    try:
        os.makedirs(CARTELLA, exist_ok=True)
        wav = urllib.request.urlopen(SERVER + "/pod/voce_aehtra.wav", timeout=20).read()
        txt = urllib.request.urlopen(SERVER + "/pod/voce_aehtra.txt", timeout=20).read().decode("utf-8").strip()
        if len(wav) < 10000 or not txt:
            return False
        with open(RIF_WAV, "wb") as f:
            f.write(wav)
        with open(RIF_TXT, "w", encoding="utf-8") as f:
            f.write(txt)
        return True
    except Exception as e:
        _log("Nessun campione di voce sul sito:", e)
        return False


def _disegna_riferimento():
    """Crea la voce di Aehtra da una descrizione (una volta sola per pod)."""
    from qwen_tts import Qwen3TTSModel

    _log("Disegno la voce con VoiceDesign…")
    m = Qwen3TTSModel.from_pretrained(
        "Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa"
    )
    wavs, sr = m.generate_voice_design(text=TESTO_RIFERIMENTO, language=LINGUA, instruct=DESCRIZIONE_VOCE)
    os.makedirs(CARTELLA, exist_ok=True)
    sf.write(RIF_WAV, wavs[0], sr)
    with open(RIF_TXT, "w", encoding="utf-8") as f:
        f.write(TESTO_RIFERIMENTO)
    del m
    torch.cuda.empty_cache()


def _aspetta_aehtra():
    """La voce parte solo quando il modello di Aehtra è già caricato: così
    misura la memoria GPU davvero libera e non gliela ruba (pod da 16 GB)."""
    for _ in range(240):  # fino a 40 minuti
        try:
            import json
            j = json.loads(urllib.request.urlopen("http://127.0.0.1:8000/salute", timeout=5).read())
            if j.get("pronto"):
                return
        except Exception:
            pass
        time.sleep(10)


def _carica():
    global _modello, _prompt
    try:
        _aspetta_aehtra()
        if _scarica_riferimento():
            _stato["origineVoce"] = "sito"
        elif os.path.isfile(RIF_WAV) and os.path.isfile(RIF_TXT):
            _stato["origineVoce"] = "pod"
        else:
            _disegna_riferimento()
            _stato["origineVoce"] = "disegnata ora"
        from qwen_tts import Qwen3TTSModel

        # Modello grande se c'è posto accanto a quello di Aehtra, altrimenti il piccolo.
        libera_gb = torch.cuda.mem_get_info()[0] / (1024 ** 3)
        nome = "Qwen/Qwen3-TTS-12Hz-1.7B-Base" if libera_gb > 9 else "Qwen/Qwen3-TTS-12Hz-0.6B-Base"
        _log(f"Memoria GPU libera {libera_gb:.1f} GB: carico {nome}")
        _modello = Qwen3TTSModel.from_pretrained(nome, device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa")
        with open(RIF_TXT, encoding="utf-8") as f:
            testo_rif = f.read().strip()
        _prompt = _modello.create_voice_clone_prompt(ref_audio=RIF_WAV, ref_text=testo_rif, x_vector_only_mode=False)
        _stato.update(pronta=True, errore=None, modello=nome)
        _log("Voce pronta.")
    except Exception as e:
        _stato.update(pronta=False, errore=str(e)[:500])
        _log("Errore:", e)


class Richiesta(BaseModel):
    testo: str


@app.get("/stato")
def stato():
    return _stato


@app.get("/riferimento.wav")
def riferimento_wav():
    if not os.path.isfile(RIF_WAV):
        return Response(status_code=404)
    with open(RIF_WAV, "rb") as f:
        return Response(f.read(), media_type="audio/wav")


@app.get("/riferimento.txt")
def riferimento_txt():
    if not os.path.isfile(RIF_TXT):
        return Response(status_code=404)
    with open(RIF_TXT, encoding="utf-8") as f:
        return Response(f.read(), media_type="text/plain; charset=utf-8")


@app.post("/parla")
def parla(req: Richiesta):
    if not _stato["pronta"]:
        return Response('{"errore":"La voce si sta ancora caricando."}', status_code=503, media_type="application/json")
    testo = " ".join(req.testo.split())[:600]
    if not testo:
        return Response(status_code=400)
    with _blocco:  # una frase alla volta sulla GPU
        wavs, sr = _modello.generate_voice_clone(text=testo, language=LINGUA, voice_clone_prompt=_prompt)
    audio = np.asarray(wavs[0], dtype=np.float32)
    buf = io.BytesIO()
    sf.write(buf, audio, sr, format="WAV", subtype="PCM_16")
    return Response(buf.getvalue(), media_type="audio/wav")


if __name__ == "__main__":
    import uvicorn

    threading.Thread(target=_carica, daemon=True).start()
    uvicorn.run(app, host="127.0.0.1", port=8001, log_level="warning")
