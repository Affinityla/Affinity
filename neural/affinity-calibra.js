/* AFFINITY · Calibratore delle percentuali (v2)
   Tre livelli, dal più solido al più adattivo:
   1) MAPPA UMANA (facoltativa, neural/affinity-calibra-map.json): regressione isotonica addestrata sulle valutazioni
      di persone (vedi build/tools/fit_calibra.js). Se manca, si usa solo lo spareggio con la rete (8%).
   2) SPAREGGIO CON LA RETE: mescola poco la similarità continua della rete, così parole diverse non restano tutte
      sullo stesso valore. I valori ≥95 restano stabili.
   3) DATI DI GIOCO (raccolta + segnalazioni): per ogni coppia (soluzione, parola) conta quante volte la parola è stata
      scritta e se subito dopo la partita si è chiusa. Test statistico (z) contro il comportamento atteso per quella
      percentuale: suspects() elenca le coppie da far valutare a una persona. La correzione automatica per coppia
      (EMPIRICAL) è SPENTA di serie: in simulazione, con i dati di una piccola/media community, aggiungeva rumore
      (servono >1000 osservazioni per coppia per ±3 punti). Va accesa solo se la validazione sulle valutazioni umane migliora.
   Difese: un dispositivo conta al massimo 2 volte per coppia (niente gonfiaggio), le partite con 4-5 indizi pesano la metà,
   i contatori si dimezzano oltre 400 osservazioni (si adatta nel tempo), mai 0, mai 100, mai oltre 99,9.
   Stabilità: si usa la tabella caricata all'avvio, quindi nessuna percentuale cambia durante una sessione. */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.AffinityCalibra = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'affinity-calibra-v2';
  const C = { W_NET: 0.08, MIN_N: 8, MAX_ADJ: 6, PRIOR: 10, HIT1: 1, HIT2: 0.4, DEV_CAP: 2, DECAY_AT: 400, BUCKET_MIN: 40, MIN_SLOPE: 0.0025, EMPIRICAL: false, SUSPECT_N: 20, FLOOR: 6 };
  const env = { net: null, store: null };
  let timer = null;
  function store() {
    if (env.store) return env.store;
    try { if (typeof localStorage !== 'undefined') return localStorage; } catch (e) {}
    return null;
  }
  function netSim(a, b) {
    const n = env.net || (typeof AffinityNeuralNet !== 'undefined' ? AffinityNeuralNet : null);
    if (!n || typeof n.sim !== 'function') return null;
    try { const x = n.sim(a, b); return isFinite(x) ? x : null; } catch (e) { return null; }
  }
  // pairs: "t|w" -> [n, veloci, miei] (n e veloci possono essere frazionari: peso 0,5) ; bucket: decina -> [n, veloci]
  let data = { v: 2, pairs: {}, bucket: {} };
  let snap = { pairs: {}, bucket: {} };
  let MAP = null;                                    // { pts:[[x,y]...], beta, m }

  const bk = s => String(Math.min(9, Math.max(0, Math.floor(s / 10))));
  const key = (t, w) => String(t).toLowerCase() + '|' + String(w).toLowerCase();
  const clamp = (x, a, b) => Math.max(a, Math.min(b, x));

  function load() {
    try { const s = store(); const j = s && JSON.parse(s.getItem(KEY) || 'null'); if (j && j.v === 2) data = j; } catch (e) {}
    snap = { pairs: JSON.parse(JSON.stringify(data.pairs)), bucket: JSON.parse(JSON.stringify(data.bucket)) };
    curve = buildCurve(snap.bucket);
  }
  /* curva "probabilità di chiudere subito" in funzione della percentuale mostrata, monotona (isotonica) */
  let curve = null;
  function buildCurve(bucket) {
    const pts = [];
    for (let b = 0; b < 10; b++) { const g = bucket[String(b)]; if (g && g[0] >= C.BUCKET_MIN) pts.push({ x: b * 10 + 5, n: g[0], s: g[1] }); }
    if (pts.length < 3) return null;
    const bl = [];
    for (const q of pts) {
      bl.push({ n: q.n, s: q.s, x0: q.x, x1: q.x });
      while (bl.length > 1 && bl[bl.length - 2].s / bl[bl.length - 2].n > bl[bl.length - 1].s / bl[bl.length - 1].n) {
        const b2 = bl.pop(), a2 = bl.pop(); bl.push({ n: a2.n + b2.n, s: a2.s + b2.s, x0: a2.x0, x1: b2.x1 });
      }
    }
    const P = [];
    for (const b3 of bl) { const h = b3.s / b3.n; P.push([b3.x0, h]); if (b3.x1 !== b3.x0) P.push([b3.x1, h]); }
    if (P[P.length - 1][1] - P[0][1] < C.MIN_SLOPE * (P[P.length - 1][0] - P[0][0])) return null;   // poca dinamica: non fidarsi
    return P;
  }
  const H = x => { const P = curve; if (x <= P[0][0]) return P[0][1]; for (let i = 1; i < P.length; i++) if (x <= P[i][0]) { const a = P[i - 1], b = P[i]; return b[0] === a[0] ? b[1] : a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]); } return P[P.length - 1][1]; };
  function Hinv(h) {     // inversa: da probabilità a percentuale (solo tratti con pendenza utile)
    const P = curve; if (h <= P[0][1]) return P[0][0]; if (h >= P[P.length - 1][1]) return P[P.length - 1][0];
    for (let i = 1; i < P.length; i++) { const a = P[i - 1], b = P[i]; if (h <= b[1]) return b[1] === a[1] ? (a[0] + b[0]) / 2 : a[0] + (b[0] - a[0]) * (h - a[1]) / (b[1] - a[1]); }
    return P[P.length - 1][0];
  }
  function save() {
    if (timer) return;
    timer = setTimeout(function () { timer = null; try { const s = store(); if (s) s.setItem(KEY, JSON.stringify(data)); } catch (e) {} }, 400);
  }
  function setMap(m) {
    if (m && Array.isArray(m.pts) && m.pts.length >= 2 && m.pts.every(p => p.length === 2 && isFinite(p[0]) && isFinite(p[1]))) {
      MAP = { pts: m.pts.slice().sort((a, b) => a[0] - b[0]), beta: +m.beta || 0, m: +m.m || 0 }; return true;
    }
    MAP = null; return false;
  }
  function interp(x) {
    const P = MAP.pts;
    if (x <= P[0][0]) return P[0][1];
    for (let i = 1; i < P.length; i++) if (x <= P[i][0]) {
      const a = P[i - 1], b = P[i]; return b[0] === a[0] ? b[1] : a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]);
    }
    return P[P.length - 1][1];
  }

  /* corregge una percentuale già calcolata dal gioco */
  function adjust(p, w, s) {
    if (s === null || s === undefined || !isFinite(s) || s <= 0 || s >= 100) return s;
    let v = s;
    const x = netSim(p[2], w);
    if (MAP) {
      v = interp(s);
      if (x !== null && MAP.beta) v += MAP.beta * (x * 100 - MAP.m);
    } else if (x !== null && s < 95) {
      v = (1 - C.W_NET) * v + C.W_NET * Math.max(0, x * 100);
    }
    const st = snap.pairs[key(p[2], w)];
    if (C.EMPIRICAL && st && st[0] >= C.MIN_N && curve) {
      const h0 = H(s);                                              // probabilità attesa per questa percentuale
      const post = (st[1] + C.PRIOR * h0) / (st[0] + C.PRIOR);      // stima bayesiana della probabilità della coppia
      v += clamp(Hinv(post) - s, -C.MAX_ADJ, C.MAX_ADJ);            // percentuale "coerente" con quanto la parola chiude le partite
    }
    if (!MAP) v = Math.max(0, (v - C.FLOOR) * 100 / (100 - C.FLOOR));      // la scala parte da 0: le parole senza legame stanno vicino a 0
    return clamp(Math.round(v * 100) / 100, 0, 99.99);
  }

  /* registra un round concluso: tries = [[parola, percentuale], ...]; opts: {solved, hints} */
  function round(p, tries, solved, hints) {
    if (!p || !Array.isArray(tries) || !tries.length) return;
    const last = tries.length - 1, wgt = (hints | 0) >= 4 ? 0.5 : 1;
    tries.forEach(function (t, i) {
      const w = t[0], s = t[1];
      if (s === null || s === undefined || s >= 100) return;
      const k = key(p[2], w), a = data.pairs[k] || (data.pairs[k] = [0, 0, 0, 0]);
      if (a[2] >= C.DEV_CAP) return;                         // un dispositivo pesa al massimo DEV_CAP volte
      const d = last - i, fast = solved ? (d === 1 ? C.HIT1 : d === 2 ? C.HIT2 : 0) : 0;
      a[0] += wgt; a[1] += fast * wgt; a[2] += 1; a[3] = (a[3] || 0) + s * wgt;
      if (a[0] > C.DECAY_AT) { a[0] /= 2; a[1] /= 2; a[3] /= 2; }
      const b = bk(s), g = data.bucket[b] || (data.bucket[b] = [0, 0]);
      g[0] += wgt; g[1] += fast * wgt;
      if (g[0] > C.DECAY_AT * 50) { g[0] /= 2; g[1] /= 2; }
    });
    save();
  }
  /* coppie la cui capacità di chiudere la partita si discosta in modo significativo dall'atteso: da far valutare */
  function suspects(k) {
    if (!curve) return [];
    const out = [];
    for (const key2 in snap.pairs) {
      const a = snap.pairs[key2]; if (a[0] < C.SUSPECT_N || !a[3]) continue;
      const shown = a[3] / a[0], h0 = Math.min(0.95, Math.max(0.01, H(shown)));
      const z = (a[1] - a[0] * h0) / Math.sqrt(a[0] * h0 * (1 - h0));
      const i2 = key2.indexOf('|');
      out.push({ t: key2.slice(0, i2), w: key2.slice(i2 + 1), n: +a[0].toFixed(1), mostrata: +shown.toFixed(1), attesa: +h0.toFixed(3), osservata: +(a[1] / a[0]).toFixed(3), z: +z.toFixed(2), verso: z > 0 ? 'più alta di così' : 'più bassa di così' });
    }
    out.sort((x, y) => Math.abs(y.z) - Math.abs(x.z));
    return out.slice(0, k || 20);
  }
  function report() {
    const ps = Object.values(data.pairs);
    return { pairs: ps.length, eligible: ps.filter(a => a[0] >= C.MIN_N).length, mappaUmana: !!MAP, bucket: data.bucket, config: C };
  }
  function exportData() { return JSON.parse(JSON.stringify(data)); }
  // unione additiva di dati aggregati (Lab → gioco): somma n e veloci; "miei" non si somma
  function importData(d) {
    if (!d || d.v !== 2) return false;
    for (const k in d.pairs) { const a = data.pairs[k] || (data.pairs[k] = [0, 0, 0, 0]); a[0] += d.pairs[k][0]; a[1] += d.pairs[k][1]; a[3] = (a[3] || 0) + (d.pairs[k][3] || 0); }
    for (const k in d.bucket) { const a = data.bucket[k] || (data.bucket[k] = [0, 0]); a[0] += d.bucket[k][0]; a[1] += d.bucket[k][1]; }
    save(); return true;
  }
  function loadMap(url) {
    if (typeof fetch !== 'function') return Promise.resolve(false);
    return fetch(url || 'neural/affinity-calibra-map.json').then(r => r.ok ? r.json() : null).then(setMap).catch(() => false);
  }
  load();
  return { adjust, round, suspects, report, export: exportData, import: importData, setMap, loadMap, _env: env, _reload: load, _snap: () => snap, _cfg: C, KEY };
});
