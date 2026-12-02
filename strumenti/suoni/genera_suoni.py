"""Genera i suoni e la musica ambient di AFFINITY (sintesi, nessun file di terzi).
Uso: python3 genera_suoni.py <cartella di uscita>   (serve ffmpeg per l'mp3)"""
import os, subprocess, sys, wave
import numpy as np

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "."


def env(n, a=0.005, r=0.3):
    t = np.arange(n) / SR
    e = np.minimum(1, t / a) * np.exp(-t / r)
    return e


def tono(f, dur, r=0.3, armoniche=(1, .35, .12)):
    n = int(SR * dur); t = np.arange(n) / SR
    s = sum(a * np.sin(2 * np.pi * f * (k + 1) * t) for k, a in enumerate(armoniche))
    return s * env(n, r=r)


def mix(*parti):
    n = max(len(p) + o for p, o in parti)
    out = np.zeros(n)
    for p, o in parti:
        out[o:o + len(p)] += p
    return out


def salva(nome, x, vol=0.6, bitrate="96k"):
    x = x / (np.max(np.abs(x)) + 1e-9) * vol
    w = os.path.join(OUT, nome + ".wav")
    with wave.open(w, "w") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR)
        f.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-b:a", bitrate, os.path.join(OUT, nome + ".mp3")], check=True)
    os.remove(w)


o = lambda s: int(SR * s)
# tasto / tentativo: un tocco morbido
salva("tocco", tono(880, .12, r=.04, armoniche=(1, .2)), vol=.35)
# tentativo freddo: nota bassa e breve
salva("freddo", tono(330, .25, r=.08), vol=.4)
# vicino: due note che salgono
salva("vicino", mix((tono(660, .3, r=.12), 0), (tono(990, .4, r=.15), o(.09))), vol=.5)
# trovata: arpeggio luminoso (do-mi-sol-do)
salva("trovata", mix(*[(tono(f, 1.2, r=.45), o(i * .09)) for i, f in enumerate([523.25, 659.25, 783.99, 1046.5])]), vol=.6)
# moneta: due campanelli acuti
salva("moneta", mix((tono(1318.5, .35, r=.1, armoniche=(1, .5, .2)), 0), (tono(1975.5, .5, r=.15, armoniche=(1, .4)), o(.07))), vol=.45)
# persa: nota che scende
n = o(.9); t = np.arange(n) / SR
salva("persa", np.sin(2 * np.pi * (440 - 160 * t) * t) * env(n, r=.35), vol=.35)


def pad(accordi, dur=32.0, luce=0.0):
    """Musica ambient in loop: accordi lenti con battimenti, il finale si ricollega all'inizio."""
    n = o(dur); t = np.arange(n) / SR; x = np.zeros(n)
    passo = dur / len(accordi)
    for i, acc in enumerate(accordi):
        c = np.clip(1 - np.abs((t - (i + .5) * passo) / passo), 0, 1) ** 1.5  # dissolvenza tra accordi
        c += np.clip(1 - np.abs((t - (i + .5) * passo + dur) / passo), 0, 1) ** 1.5
        c += np.clip(1 - np.abs((t - (i + .5) * passo - dur) / passo), 0, 1) ** 1.5
        for f in acc:
            for d in (-0.6, 0.6):
                x += c * (np.sin(2 * np.pi * (f + d) * t) + luce * .4 * np.sin(2 * np.pi * 2 * (f + d) * t))
    # scintillii lontani nella versione «calda»
    if luce > 0:
        rng = np.random.default_rng(7)
        for s in rng.uniform(0, dur - 2, 14):
            f = rng.choice([1046.5, 1174.7, 1318.5, 1568.0]); k = o(s); m = o(1.6)
            x[k:k + m] += .5 * tono(f, 1.6, r=.6, armoniche=(1,))
    return x


salva("musica_calma", pad([[110, 164.8, 220, 261.6], [98, 146.8, 196, 246.9], [87.3, 130.8, 174.6, 220], [98, 146.8, 196, 293.7]]), vol=.5, bitrate="64k")
salva("musica_calda", pad([[130.8, 196, 261.6, 329.6], [146.8, 220, 293.7, 370], [123.5, 185, 246.9, 311.1], [130.8, 196, 261.6, 392]], luce=1.0), vol=.5, bitrate="64k")
print("ok")
