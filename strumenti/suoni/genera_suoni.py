"""Rigenera le due parti della colonna sonora e i sei segnali di gioco.
Uso: python3 strumenti/suoni/genera_suoni.py
Richiede numpy, scipy e ffmpeg. I campioni VSCO 2 CE (CC0) sono salvati in /tmp.
"""
import subprocess
import tempfile
from functools import lru_cache
from pathlib import Path
from urllib.parse import quote
from urllib.request import urlopen

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parents[2] / 'apps/gioco/assets/suoni'
CACHE = Path(tempfile.gettempdir()) / 'affinity-vsco-4403009'
SOURCE = 'https://raw.githubusercontent.com/sgossner/VSCO-2-CE/440300901dfe9275fd84e0b7763af1f8443ae62e/'
rng = np.random.default_rng(599)

# Le note sono scritte in altezza MIDI. Ogni strumento usa registrazioni in più registri.
BANK = {
    'piano': {n: f'Keys/Upright Nr1/UR1_{k}_pp_RR1.wav' for n,k in
              [(48,'C3'), (55,'G3'), (60,'C4'), (67,'G4'), (72,'C5')]},
    'arpa': {n: f'Strings/Harp/KSHarp_{k}_mf.wav' for n,k in
             [(55,'G3'), (62,'D4'), (69,'A4'), (72,'C5'), (76,'E5')]},
    'cello': {n: f'Strings/Cello Section/susvib/susvib_{k}_v1_1.wav' for n,k in
              [(36,'C1'), (40,'E1'), (43,'G1'), (50,'D2'), (57,'A2')]},
    'pizz': {n: f'Strings/Cello Section/pizzT/pizzT_{k}_v1_RR1.wav' for n,k in
             [(43,'G1'), (50,'D2'), (57,'A2')]},
    'legno': {i: f'VSCO 1 Percussion/varWood/log_drum/slitdrum0_ppp_{i}.wav' for i in [1,2,3]},
    'metallo': {1: 'VSCO 1 Percussion/varMetal/triangle/2/triangle2_hit_p.wav'},
}


@lru_cache(maxsize=24)
def campione(path):
    CACHE.mkdir(exist_ok=True)
    file = CACHE / path.replace('/', '-')
    if not file.exists():
        with urlopen(SOURCE + quote(path), timeout=35) as risposta:
            data = risposta.read()
        if data[:4] != b'RIFF':
            raise ValueError(path)
        file.write_bytes(data)
    raw = subprocess.check_output(['ffmpeg','-v','error','-i',str(file),'-ac','2','-ar',str(SR),'-f','f32le','-'])
    v = np.frombuffer(raw, '<f4').reshape(-1,2)
    attacco = np.flatnonzero(np.max(np.abs(v), axis=1) > np.max(np.abs(v)) * .012)[0]
    v = v[max(0, attacco - 500):]
    return v / max(.003, np.abs(v).max())


def suona(bus, quando, strumento, nota, durata, volume, pan=0, attacco=.009, coda=.24):
    radice = min(BANK[strumento], key=lambda k: abs(k-nota))
    v = campione(BANK[strumento][radice])
    passo = 2 ** ((nota-radice)/12)
    tempo = np.arange(min(round(durata*SR), int((len(v)-1)/passo))) / SR
    pos = tempo * SR * passo
    segnale = np.column_stack([np.interp(pos, np.arange(len(v)), canale) for canale in v.T])
    inv = np.minimum(1, tempo/attacco) * np.minimum(1, np.maximum(0,(tempo[-1]-tempo)/coda))
    segnale *= (inv*volume)[:,None] * np.sqrt([1-pan,1+pan])
    # Riporta le risonanze della chiusura all'inizio del loop.
    inizio = round(quando * SR) % len(bus)
    prima = min(len(bus)-inizio, len(segnale))
    bus[inizio:inizio+prima] += segnale[:prima]
    if prima < len(segnale):
        bus[:len(segnale)-prima] += segnale[prima:]


def stanza(bus, loop):
    # Prime riflessioni e coda diffusa, lasciando leggibile l'attacco originale.
    riverbero = np.zeros_like(bus)
    for tempo in [.031,.049,.079,.117,.164,.213,.297,.396,.533,.689,.84,1.08]:
        ritardo = int(SR*tempo)
        if ritardo >= len(bus):
            continue
        riflesso = np.roll(bus[:,::-1],ritardo,axis=0)
        if not loop:
            riflesso[:ritardo] = 0
        riverbero += riflesso * (.115*np.exp(-2.8*tempo))
    return bus + sosfilt(butter(2,3400,fs=SR,output='sos'),riverbero,axis=0)


def salva(nome, bus, loop=False):
    x = stanza(bus, loop).astype('<f4')
    if not loop:
        n = min(len(x), int(.09*SR))
        x[-n:] *= np.linspace(1,0,n)[:,None]
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',
        '-codec:a','libmp3lame','-b:a','128k' if loop else '112k',str(OUT/(nome+'.mp3'))],
        input=x.tobytes(),check=True)


def musica():
    # Otto frasi con respiri di lunghezze diverse. La parte calda risponde al piano sulle stesse armonie.
    durate = [8.4,8.0,9.0,8.6,8.0,9.1,8.5,9.4]
    armonie = [
        (38,[57,62,64,69]), (35,[54,59,62,66]), (43,[55,59,62,69]), (40,[55,59,64,66]),
        (38,[54,57,62,66]), (42,[54,57,61,64]), (43,[55,59,62,66]), (45,[52,57,62,64])]
    melodie = [[69,66,64], [62,61], [59,62,69], [67,66], [69,73,71], [69,64], [66,62,59], [64,62]]
    calma = np.zeros((round(sum(durate)*SR),2), np.float32)
    calda = np.zeros_like(calma)
    inizio = 0
    for i, (durata,(basso, accordo),frase) in enumerate(zip(durate,armonie,melodie)):
        suona(calma,inizio-.21,'cello',basso,5.9+rng.uniform(-.45,.65),.15,-.14,.92,1.15)
        suona(calma,inizio+.18,'piano',basso+12,4.6,.19,-.12)
        for t,nota,vel in zip([.73,2.38,4.21], frase, [.31,.23,.21]):
            suona(calma,inizio+t+rng.uniform(-.16,.19),'piano',nota,3.8,vel,.07)
        if i in (0,2,4,7):
            suona(calma,inizio+durata-1.42,'arpa',accordo[1],3.1,.105,.26)
        suona(calda,inizio+.36,'cello',accordo[0]-12,5.65,.21,.18,.81,1.06)
        for t,nota in zip([1.54,2.87,5.10,6.38], [accordo[0],accordo[2],accordo[3],accordo[1]]):
            suona(calda,inizio+t+rng.uniform(-.14,.16),'arpa',nota,3.1,rng.uniform(.14,.20),.22)
        inizio += durata
    salva('musica_calma',calma,True)
    salva('musica_calda',calda,True)


def effetti():
    # Le tre articolazioni brevi cambiano esecuzione e dinamica, mantenendo identificabile l'evento.
    for i in range(3):
        variante = '' if i == 0 else f'_{i+1}'
        for nome,durata in [('tocco',.34),('freddo',.74),('vicino',1.18)]:
            x = np.zeros((round(durata*SR),2),np.float32)
            if nome == 'tocco':
                suona(x,0,'legno',i+1,.16,.28,attacco=.002,coda=.07)
            if nome == 'freddo':
                suona(x,0,'pizz',[48,50,47][i],.60,.39,-.06,attacco=.004,coda=.22)
            if nome == 'vicino':
                suona(x,0,'arpa',[62,62,66][i],.83,.40,-.12)
                suona(x,[.16,.19,.14][i],'piano',[69,66,69][i],.86,.31,.16)
            salva(nome+variante,x)
    for nome,durata,note in [
        ('trovata',3.3,[(0,'cello',50,2.7,.21),(.03,'piano',62,2.3,.46),(.27,'arpa',69,2.0,.38),(.64,'piano',73,2.3,.37),(.70,'arpa',76,1.8,.18)]),
        ('moneta',1.04,[(0,'arpa',74,.72,.34),(.08,'metallo',1,.75,.22)]),
        ('persa',2.0,[(0,'piano',57,1.6,.34),(.34,'cello',50,1.5,.20)])]:
        x = np.zeros((round(durata*SR),2),np.float32)
        for t,strumento,nota,lung,vol in note:
            suona(x,t,strumento,nota,lung,vol)
        salva(nome,x)


def sblocco_classificata():
    """Partitura di 15 secondi legata ai tempi del richiamo e dei tre orbi."""
    bus = np.zeros((15 * SR, 2), np.float32)
    for t in [.36, 1.18]:
        suona(bus, t, 'pizz', 48, .62, .32, -.18)
        suona(bus, t + .032, 'legno', 1, .32, .19, .23)
    suona(bus, .03, 'cello', 38, 2.2, .22, -.2, .61, .38)
    suona(bus, 2.23, 'piano', 33, 3.5, .52)
    suona(bus, 2.26, 'pizz', 45, 1.1, .34, -.25)
    suona(bus, 3.18, 'cello', 45, 4.65, .25, .16, 1.2, .74)
    # L'arpa accelera con le orbite, poi lascia spazio ai tre richiami.
    for i, t in enumerate([3.62, 4.42, 5.09, 5.65, 6.09, 6.43, 6.72, 6.95, 7.14, 7.31, 7.46, 7.59]):
        suona(bus, t, 'arpa', [57, 62, 65, 69][i % 4], .85, .13 + .009 * i,
              .42 * np.sin(i * 1.8))
    for g, nota in enumerate([50, 57, 62]):
        t = 7.74 + 1.55 * g
        suona(bus, t, 'piano', nota, 2.25, .32, (g - 1) * .32)
        suona(bus, t + .07, 'arpa', nota + 12, 1.62, .22, (g - 1) * .25)
    suona(bus, 10.74, 'cello', 50, 3.9, .25, -.18, .66, 1.2)
    for t, nota in [(11.36, 62), (11.71, 66), (12.17, 69)]:
        suona(bus, t, 'piano', nota, 2.75, .30, .14)
    suona(bus, 12.22, 'metallo', 1, 1.55, .085, .32)
    suona(bus, 13.64, 'arpa', 74, 1.30, .22, -.26, coda=.58)
    salva('orbite_classificata', bus)


if __name__ == '__main__':
    musica()
    effetti()
    sblocco_classificata()
