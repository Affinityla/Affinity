/* AFFINITY Neural Core 1.0.0
 * Rete neurale per l'IA interna di AFFINITY.
 *  - Encoder pre-addestrato (offline) che porta i vettori a 300 dimensioni in uno spazio di affinità a 64 dimensioni.
 *    I risultati sono nel file affinity-neural-emb.bin (una riga di 64 int8 per parola, stesso ordine del vocabolario del gioco).
 *  - Residui plastici per nodo: ogni parola può imparare un piccolo vettore r_w dalle partite (apprendimento online, solo sul dispositivo).
 *    Vettore effettivo: e_w = normalize(base_w + r_w).
 *  - propose(): suggerisce nuovi collegamenti tra nodi, sempre con status 'unverified'.
 * Funziona nel browser e in Node. Nessuna rete, nessuna chiave API.
 */
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.AffinityNeural = factory();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const D = 64;
  const STATE_VERSION = 1;

  function foldKey(s) { return String(s || '').normalize('NFC').toLowerCase().trim(); }

  function toB64(u8) { let o = ''; for (let i = 0; i < u8.length; i += 8192) o += String.fromCharCode.apply(null, u8.subarray(i, i + 8192)); return btoa(o); }

  function create(opts) {
    const words = opts.words.slice(), N0 = words.length; let N = N0; const ext = new Map(); // ext: lessico vivo (parole aggiunte a runtime)
    const meta = opts.meta || { scale: 200, dim: D };
    const SC = meta.scale || 200;
    const base = opts.emb instanceof Int8Array ? opts.emb : new Int8Array(opts.emb.buffer || opts.emb);
    if (base.length !== N0 * D) throw new Error('Embedding e vocabolario non coincidono: ' + base.length + ' vs ' + N * D);
    const index = new Map(); for (let i = 0; i < N0; i++) if (!index.has(words[i])) index.set(words[i], i);

    // --- lemmi (Morph-it): forma flessa -> lemma
    const lemmaOf = new Int32Array(N0).fill(-1);
    if (opts.lemma) { const L = new Uint32Array(opts.lemma.buffer ? opts.lemma.buffer.slice(opts.lemma.byteOffset, opts.lemma.byteOffset + opts.lemma.byteLength) : opts.lemma); for (let i = 0; i + 1 < L.length; i += 2) lemmaOf[L[i]] = L[i + 1]; }
    const lemmaIdx = i => i < N0 && lemmaOf[i] >= 0 ? lemmaOf[i] : i;

    // --- archi noti dal grafo di base (WordNet + geografia)
    const known = new Set(); const adj = new Map();
    const KM = N0 + 200000; const key = (a, b) => a < b ? a * KM + b : b * KM + a;
    if (opts.edges) {
      const ab = opts.edges.buffer ? opts.edges.buffer.slice(opts.edges.byteOffset, opts.edges.byteOffset + opts.edges.byteLength) : opts.edges;
      const nE = meta.edges || Math.floor(ab.byteLength / 9);
      const P = new Int32Array(ab, 0, nE * 2);
      for (let i = 0; i < nE; i++) { const a = P[2 * i], b = P[2 * i + 1]; known.add(key(a, b)); (adj.get(a) || adj.set(a, []).get(a)).push(b); (adj.get(b) || adj.set(b, []).get(b)).push(a); }
    }
    const extraKnown = typeof opts.isKnown === 'function' ? opts.isKnown : null; // (a,b)=>bool, per archi del gioco

    // --- candidati ammessi come proposta: lemmi alfabetici, non troppo rari, non parole funzionali
    const maxRank = opts.maxRank || 120000, minRank = opts.minRank || 150;
    const eligible = new Uint8Array(N0); const extElig = new Set();
    const alpha = /^[\p{L}][\p{L}'-]*$/u;
    for (let i = minRank; i < Math.min(N0, maxRank); i++) { if (lemmaOf[i] < 0 && words[i].length >= 3 && alpha.test(words[i])) eligible[i] = 1; }

    // --- residui plastici (sparsi)
    const resid = new Map();   // idx -> Float32Array(D)
    const counts = new Map();  // idx -> {pos,neg,last}
    const cfg = Object.assign({ tau: 0.07, lr: 0.012, negatives: 8, maxNorm: 0.6, decay: 0.0005, maxNodes: 30000, posCeiling: 0.8, negMargin: 0.2 }, opts.config || {});
    let seed = (opts.seed >>> 0) || 12345;
    const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };

    function baseVec(i, out) { if (i >= N0) { const e = ext.get(i); if (e) for (let k = 0; k < D; k++) out[k] = e.v[k] / SC; return out; } const o = i * D; for (let k = 0; k < D; k++) out[k] = base[o + k] / SC; return out; }
    function effVec(i, out) {
      baseVec(i, out); const r = resid.get(i);
      if (r) for (let k = 0; k < D; k++) out[k] += r[k];
      let n = 0; for (let k = 0; k < D; k++) n += out[k] * out[k]; n = Math.sqrt(n) || 1;
      for (let k = 0; k < D; k++) out[k] /= n; return out;
    }
    const tmpA = new Float32Array(D), tmpB = new Float32Array(D);
    function dot(a, b) { let s = 0; for (let k = 0; k < D; k++) s += a[k] * b[k]; return s; }
    function id(w) { if (typeof w === 'number') return w; const k = foldKey(w); let i = index.get(k); if (i === undefined) return -1; return lemmaIdx(i); }

    function sim(a, b) { const i = id(a), j = id(b); if (i < 0 || j < 0) return null; return dot(effVec(i, new Float32Array(D)), effVec(j, new Float32Array(D))); }
    function baseSim(a, b) { const i = id(a), j = id(b); if (i < 0 || j < 0) return null; const x = baseVec(i, new Float32Array(D)), y = baseVec(j, new Float32Array(D)); return dot(x, y) / (Math.sqrt(dot(x, x) * dot(y, y)) || 1); }

    // --- ricerca dei vicini (tutta la tabella, int8 -> float)
    function scoreAll(q) {
      const s = new Float32Array(N); s.fill(-9); const inv = 1 / SC;
      for (let i = 0; i < N0; i++) { if (!eligible[i]) { s[i] = -9; continue; } let acc = 0; const o = i * D; for (let k = 0; k < D; k++) acc += q[k] * base[o + k]; s[i] = acc * inv; }
      { const t = new Float32Array(D); for (const i of resid.keys()) if (i < N0 && eligible[i]) s[i] = dot(q, effVec(i, t)); for (const i of extElig) s[i] = dot(q, effVec(i, t)); }
      return s;
    }
    function topK(s, k, skip) {
      const idx = []; // selezione parziale semplice
      const heapI = [], heapS = [];
      for (let i = 0; i < N; i++) {
        const v = s[i]; if (v <= -9 || (skip && skip(i))) continue;
        if (heapI.length < k) { heapI.push(i); heapS.push(v); if (heapI.length === k) sortHeap(); }
        else if (v > heapS[k - 1]) { heapI[k - 1] = i; heapS[k - 1] = v; let j = k - 1; while (j > 0 && heapS[j] > heapS[j - 1]) { [heapS[j], heapS[j - 1]] = [heapS[j - 1], heapS[j]]; [heapI[j], heapI[j - 1]] = [heapI[j - 1], heapI[j]]; j--; } }
      }
      function sortHeap() { const o = heapI.map((x, n) => [x, heapS[n]]).sort((a, b) => b[1] - a[1]); for (let n = 0; n < o.length; n++) { heapI[n] = o[n][0]; heapS[n] = o[n][1]; } }
      if (heapI.length < k) sortHeap();
      return heapI.map((x, n) => ({ i: x, score: heapS[n] }));
    }
    function isKnown(a, b) { if (a >= N0 || b >= N0) return false; return known.has(key(a, b)) || (extraKnown ? !!extraKnown(words[a], words[b]) : false); }

    function neighborsExact(w, k, o) {
      o = o || {}; const i = id(w); if (i < 0) return [];
      const q = effVec(i, new Float32Array(D)); const s = scoreAll(q);
      const hits = topK(s, (k || 10), j => j === i || lemmaIdx(j) === i || (o.excludeKnown && isKnown(i, j)));
      return hits.slice(0, k || 10).map(h => ({ word: words[h.i], score: +h.score.toFixed(4), known: isKnown(i, h.i) }));
    }

    // --- INDICE VELOCE (IVF): le parole sono raggruppate in K regioni; per una ricerca si guardano solo le regioni più vicine
    //     (circa il 4% del vocabolario) invece di tutte. Parole imparate e nuove sono sempre controllate a parte.
    let ivf = null, NPROBE = 30, rev = 0; const memo = new Map(), stamp = new Int32Array(N0); let stampN = 0;
    function setIvf(cen, assign) {
      const K = cen.length / D, off = new Int32Array(K + 1);
      for (let i = 0; i < N0; i++) if (assign[i] < 65535) off[assign[i] + 1]++;
      for (let c = 0; c < K; c++) off[c + 1] += off[c];
      const lists = new Int32Array(off[K]), fill = off.slice(0, K);
      for (let i = 0; i < N0; i++) if (assign[i] < 65535) lists[fill[assign[i]]++] = i;
      ivf = { K, cen, off, lists }; memo.clear();
    }
    function buildIvf(K, iters, seed0) {
      K = K || 256; iters = iters || 8; let sd = (seed0 >>> 0) || 99;
      const rr = () => { sd = (sd * 1664525 + 1013904223) >>> 0; return sd / 4294967296; };
      const E = []; for (let i = 0; i < N0; i++) if (eligible[i]) E.push(i);
      const X = new Float32Array(E.length * D);
      for (let t = 0; t < E.length; t++) { const o = E[t] * D; let n = 0; for (let k = 0; k < D; k++) { const v = base[o + k]; X[t * D + k] = v; n += v * v; } n = Math.sqrt(n) || 1; for (let k = 0; k < D; k++) X[t * D + k] /= n; }
      const cen = new Float32Array(K * D);
      for (let c = 0; c < K; c++) { const t = Math.floor(rr() * E.length); for (let k = 0; k < D; k++) cen[c * D + k] = X[t * D + k]; }
      const asg = new Uint16Array(E.length);
      for (let it = 0; it < iters; it++) {
        for (let t = 0; t < E.length; t++) { let bc = 0, bs = -9; const xo = t * D; for (let c = 0; c < K; c++) { let a = 0; const co = c * D; for (let k = 0; k < D; k++) a += X[xo + k] * cen[co + k]; if (a > bs) { bs = a; bc = c; } } asg[t] = bc; }
        const sum = new Float32Array(K * D), cnt = new Int32Array(K);
        for (let t = 0; t < E.length; t++) { const c = asg[t]; cnt[c]++; for (let k = 0; k < D; k++) sum[c * D + k] += X[t * D + k]; }
        for (let c = 0; c < K; c++) { if (!cnt[c]) { const t = Math.floor(rr() * E.length); for (let k = 0; k < D; k++) cen[c * D + k] = X[t * D + k]; continue; } let n = 0; for (let k = 0; k < D; k++) n += sum[c * D + k] ** 2; n = Math.sqrt(n) || 1; for (let k = 0; k < D; k++) cen[c * D + k] = sum[c * D + k] / n; }
      }
      const assign = new Uint16Array(N0).fill(65535); for (let t = 0; t < E.length; t++) assign[E[t]] = asg[t];
      setIvf(cen, assign); return { cen, assign };
    }
    function exportIvf() { if (!ivf) return null; const K = ivf.K, assign = new Uint16Array(N0).fill(65535); for (let c = 0; c < K; c++) for (let p = ivf.off[c]; p < ivf.off[c + 1]; p++) assign[ivf.lists[p]] = c; const head = new Uint32Array([K, N0, D]); const out = new Uint8Array(12 + K * D * 4 + N0 * 2); out.set(new Uint8Array(head.buffer), 0); out.set(new Uint8Array(ivf.cen.buffer, ivf.cen.byteOffset, K * D * 4), 12); out.set(new Uint8Array(assign.buffer), 12 + K * D * 4); return out; }
    function importIvf(buf) { const u = buf instanceof Uint8Array ? buf : new Uint8Array(buf); const ab = u.buffer.slice(u.byteOffset, u.byteOffset + u.byteLength); const h = new Uint32Array(ab, 0, 3); if (h[1] !== N0 || h[2] !== D) return false; const K = h[0]; setIvf(new Float32Array(ab, 12, K * D), new Uint16Array(ab, 12 + K * D * 4, N0)); return true; }
    if (opts.ivf) { try { importIvf(opts.ivf); } catch (e) { ivf = null; } }

    function candidateScores(q, nprobe) {
      // quali regioni guardare: le nprobe con centroide più vicino alla domanda
      const K = ivf.K, cs = new Float32Array(K);
      for (let c = 0; c < K; c++) { let a = 0; const co = c * D; for (let k = 0; k < D; k++) a += q[k] * ivf.cen[co + k]; cs[c] = a; }
      const pick = []; for (let c = 0; c < K; c++) { if (pick.length < nprobe) { pick.push(c); pick.sort((x, y) => cs[y] - cs[x]); } else if (cs[c] > cs[pick[nprobe - 1]]) { pick[nprobe - 1] = c; pick.sort((x, y) => cs[y] - cs[x]); } }
      const idx = [], sc = []; const st = ++stampN; const inv = 1 / SC; const t = new Float32Array(D);
      for (const c of pick) for (let p = ivf.off[c]; p < ivf.off[c + 1]; p++) {
        const i = ivf.lists[p]; stamp[i] = st; let acc;
        if (resid.has(i)) acc = dot(q, effVec(i, t)); else { acc = 0; const o = i * D; for (let k = 0; k < D; k++) acc += q[k] * base[o + k]; acc *= inv; }
        idx.push(i); sc.push(acc);
      }
      for (const i of resid.keys()) if (i < N0 && eligible[i] && stamp[i] !== st) { idx.push(i); sc.push(dot(q, effVec(i, t))); }
      for (const i of extElig) { idx.push(i); sc.push(dot(q, effVec(i, t))); }
      return { idx, sc };
    }
    function neighbors(w, k, o) {
      o = o || {}; const i = id(w); if (i < 0) return [];
      if (!ivf || o.exact) return neighborsExact(w, k, o);
      k = k || 10; const np = o.nprobe || NPROBE, mk = i + '|' + k + '|' + (o.excludeKnown ? 1 : 0) + '|' + np;
      const hit = memo.get(mk); if (hit) return hit.map(x => Object.assign({}, x));
      const q = effVec(i, new Float32Array(D)), { idx, sc } = candidateScores(q, np);
      const bi = [], bs = [];
      for (let n = 0; n < idx.length; n++) {
        const j = idx[n], v = sc[n]; if (bi.length === k && v <= bs[k - 1]) continue;
        if (j === i || lemmaIdx(j) === i || (o.excludeKnown && isKnown(i, j))) continue;
        let p = bi.length < k ? bi.length : k - 1; if (bi.length < k) { bi.push(j); bs.push(v); } else { bi[p] = j; bs[p] = v; }
        while (p > 0 && bs[p] > bs[p - 1]) { const a = bs[p]; bs[p] = bs[p - 1]; bs[p - 1] = a; const b = bi[p]; bi[p] = bi[p - 1]; bi[p - 1] = b; p--; }
      }
      const out = bi.map((j, n) => ({ word: words[j], score: +bs[n].toFixed(4), known: isKnown(i, j) }));
      if (memo.size > 600) memo.clear(); memo.set(mk, out); return out.map(x => Object.assign({}, x));
    }
    /** una sola chiamata veloce per tutto ciò che la rete sa di una parola */
    function brain(w, o) {
      o = o || {}; const i = id(w); if (i < 0) return null;
      return { word: words[i], id: i, neighbors: neighbors(i, o.k || 24), linked: linked(i, o.kl || 12), learned: learned(i), isNew: i >= N0 };
    }
    function news(n) { const out = []; for (const [i, e] of ext) if (!quarSet.has(i)) out.push({ word: words[i], kind: 'nuova', at: e.born || 0 }); for (const [i, c] of counts) if (c.pos > 0 && i < N) out.push({ word: words[i], kind: 'appresa', at: c.last || 0, pos: c.pos }); out.sort((a, b) => b.at - a.at); return out.slice(0, n || 30); }
    function ivfInfo() { return ivf ? { K: ivf.K, nprobe: NPROBE, scanned: Math.round(ivf.lists.length * NPROBE / ivf.K), of: ivf.lists.length, cached: memo.size } : null; }
    function setProbe(n) { NPROBE = Math.max(1, n | 0); memo.clear(); }
    function bump() { rev++; memo.clear(); }

    // --- proposte di nuovi archi (sempre non verificati)
    function propose(w, k, o) {
      o = o || {}; const i = id(w); if (i < 0) return [];
      const minScore = o.minScore == null ? 0.6 : o.minScore;
      const hits = neighbors(i, (k || 5) * 4, { excludeKnown: true });
      const out = [];
      for (const h of hits) { if (h.score < minScore) break; if (sameStem(words[i], h.word)) continue; out.push({ a: words[i], b: h.word, score: h.score, source: 'neural_embedding', status: 'unverified', evidence: { model: 'affinity-neural-' + (meta.version || '1'), basis: resid.has(i) ? 'base+learned' : 'base', timesObserved: (counts.get(i) || { pos: 0 }).pos } }); if (out.length >= (k || 5)) break; }
      return out;
    }

    function sameStem(a, b) { if (Math.abs(a.length - b.length) > 1) return false; let p = 0; const m = Math.min(a.length, b.length); while (p < m && a[p] === b[p]) p++; return p >= Math.max(4, m - 1); }

    // --- apprendimento online sui residui
    function ensure(i) { let r = resid.get(i); if (!r) { if (resid.size >= cfg.maxNodes) evictOne(); r = new Float32Array(D); resid.set(i, r); } return r; }
    function evictOne() { let worst = -1, ws = Infinity; for (const [i, c] of counts) { const sc = c.pos + c.neg + (c.last || 0) * 1e-9; if (sc < ws && resid.has(i)) { ws = sc; worst = i; } } if (worst >= 0) { resid.delete(worst); counts.delete(worst); } }
    function bump(i, key) { const c = counts.get(i) || { pos: 0, neg: 0, last: 0 }; c[key]++; c.last = Date.now(); counts.set(i, c); }
    function gradStep(i, g, lr) { // g: gradiente rispetto al vettore normalizzato z_i; proiezione sul piano tangente e passo sul residuo
      const z = effVec(i, new Float32Array(D)); const r = ensure(i);
      const base_ = baseVec(i, new Float32Array(D)); let un = 0; for (let k = 0; k < D; k++) { const u = base_[k] + r[k]; un += u * u; } un = Math.sqrt(un) || 1;
      let gz = 0; for (let k = 0; k < D; k++) gz += g[k] * z[k];
      let rn = 0;
      for (let k = 0; k < D; k++) { const gu = (g[k] - gz * z[k]) / un; r[k] = r[k] * (1 - cfg.decay) - lr * gu; rn += r[k] * r[k]; }
      rn = Math.sqrt(rn); if (rn > cfg.maxNorm) { const f = cfg.maxNorm / rn; for (let k = 0; k < D; k++) r[k] *= f; }
    }
    function randomNode() { for (let t = 0; t < 50; t++) { const i = minRank + Math.floor(rnd() * Math.min(N0 - minRank, maxRank)); if (eligible[i]) return i; } return minRank; }

    /** outcome: 1 = associazione confermata (es. risposta corretta), 0 = respinta. weight: 0..2 */
    function observe(a, b, outcome, weight) {
      const i = id(a), j = id(b); if (i < 0 || j < 0 || i === j) return null;
      const w = weight == null ? 1 : Math.max(0, Math.min(2, weight));
      const za = effVec(i, new Float32Array(D)), zb = effVec(j, new Float32Array(D));
      const before = dot(za, zb);
      const ga = new Float32Array(D), gb = new Float32Array(D), lr = cfg.lr * w;
      if (outcome) {
        if (before >= cfg.posCeiling) { bump(i, 'pos'); bump(j, 'pos'); return { a: words[i], b: words[j], before: +before.toFixed(4), after: +before.toFixed(4), saturated: true }; }
        // InfoNCE: il vero partner contro K negativi casuali
        const K = cfg.negatives, negs = [], logits = [before / cfg.tau]; let mx = logits[0];
        for (let n = 0; n < K; n++) { const c = randomNode(); if (c === i || c === j) { n--; continue; } const zc = effVec(c, new Float32Array(D)); negs.push([c, zc]); const l = dot(za, zc) / cfg.tau; logits.push(l); if (l > mx) mx = l; }
        let Z = 0; const p = logits.map(l => { const e = Math.exp(l - mx); Z += e; return e; }).map(e => e / Z);
        // dL/dza = ((p0-1) zb + sum p_n zc)/tau ; dL/dzb = (p0-1) za / tau
        for (let k = 0; k < D; k++) { ga[k] = (p[0] - 1) * zb[k] / cfg.tau; gb[k] = (p[0] - 1) * za[k] / cfg.tau; }
        for (let n = 0; n < negs.length; n++) { const [c, zc] = negs[n]; const gc = new Float32Array(D); for (let k = 0; k < D; k++) { ga[k] += p[n + 1] * zc[k] / cfg.tau; gc[k] = p[n + 1] * za[k] / cfg.tau; } gradStep(c, gc, lr * 0.25); }
        bump(i, 'pos'); bump(j, 'pos');
      } else {
        // respinta: spinge solo se i due sono ancora troppo vicini (margine 0.2)
        const margin = cfg.negMargin; if (before > margin) { const g = Math.min(1, (before - margin) / 0.4) / cfg.tau; for (let k = 0; k < D; k++) { ga[k] = g * zb[k]; gb[k] = g * za[k]; } }
        bump(i, 'neg'); bump(j, 'neg');
      }
      gradStep(i, ga, lr); gradStep(j, gb, lr);
      const after = sim(i, j);
      return { a: words[i], b: words[j], before: +before.toFixed(4), after: +after.toFixed(4) };
    }

    /** Quarantena: parole inglesi/tecniche o dall'aspetto straniero non entrano nei vicini, nelle novità e nella mappa (restano nel file, ma isolate). */
    const FOREIGN = /[kwxyj]|th|ght|ough|ck|(?:ing|ness|ship|ment|ous|ly)$/;
    const quarOf = (w, src) => /^informatica.*-en$/.test(src || '') || FOREIGN.test(w);
    const quarSet = new Set();
    function sweepQuar() { quarSet.clear(); for (const [i, e] of ext) if (quarOf(words[i], e.src)) { quarSet.add(i); extElig.delete(i); } return quarSet.size; }
    /** Lessico vivo: aggiunge una parola nuova SENZA ricostruire il modello. Il vettore nasce dal contesto
     *  (media dei vettori delle parole con cui compare, pesata); poi affina con observe(). ctx: {parola: peso} o [parole]. */
    function addWord(w, ctx, o) {
      w = foldKey(w); if (!w || index.has(w) || !alpha.test(w) || w.length < 3 || quarOf(w, o && o.src)) return -1;
      const acc = new Float32Array(D), t = new Float32Array(D); let tot = 0;
      const items = Array.isArray(ctx) ? ctx.map(x => [x, 1]) : Object.entries(ctx || {});
      for (const [c, wt] of items) { const j = id(c); if (j < 0) continue; effVec(j, t); const rj = j < N0 ? j : 5000; if (rj < 500) continue; const f = Math.sqrt(wt) * Math.min(3, Math.log10(rj / 100)); for (let k = 0; k < D; k++) acc[k] += t[k] * f; tot += f; }
      if (tot <= 0) return -1; let n = 0; for (let k = 0; k < D; k++) n += acc[k] * acc[k]; n = Math.sqrt(n) || 1;
      const v = new Int8Array(D); for (let k = 0; k < D; k++) v[k] = Math.max(-127, Math.min(127, Math.round(acc[k] / n * SC)));
      const i = N++; words.push(w); index.set(w, i); ext.set(i, { v, born: Date.now(), src: (o && o.src) || null }); extElig.add(i); return i;
    }
    // --- persistenza (residui in int8, scala 1/100)
    function exportState() {
      const ids = [...resid.keys()]; const buf = new Int8Array(ids.length * D);
      ids.forEach((i, n) => { const r = resid.get(i); for (let k = 0; k < D; k++) buf[n * D + k] = Math.max(-127, Math.min(127, Math.round(r[k] * 100))); });
      const b64 = typeof Buffer !== 'undefined' ? Buffer.from(buf.buffer).toString('base64') : toB64(new Uint8Array(buf.buffer));
      const extOut = [...ext].sort((a, b) => a[0] - b[0]).map(([i, e]) => [words[i], toB64(new Uint8Array(e.v.buffer)), e.born, e.src]);
      return { v: STATE_VERSION, sig: meta.vocabSignature || null, ext: extOut, ids, r: b64, counts: ids.map(i => { const c = counts.get(i) || { pos: 0, neg: 0, last: 0 }; return [c.pos, c.neg, c.last]; }), savedAt: new Date().toISOString() };
    }
    /** merge=true: UNISCE allo stato esistente (nuove parole e residui solo dove l'utente non ha ancora imparato), senza perdere nulla. */
    function importState(s, merge) {
      if (!s || s.v !== STATE_VERSION || !Array.isArray(s.ids)) throw new Error('Stato non valido');
      if (s.sig && meta.vocabSignature && s.sig !== meta.vocabSignature) throw new Error('Stato creato con un vocabolario diverso');
      const dec = b64 => Uint8Array.from(atob(b64), c => c.charCodeAt(0));
      const raw = typeof Buffer !== 'undefined' ? Buffer.from(s.r, 'base64') : dec(s.r);
      const buf = new Int8Array(raw.buffer, raw.byteOffset, s.ids.length * D);
      if (!merge) { resid.clear(); counts.clear(); }
      const mapExt = new Map(); // indice nello stato -> indice qui
      (s.ext || []).forEach(([w, b64, born, src], n) => {
        const k = foldKey(w); let i = index.get(k);
        if (i === undefined) { i = N++; words.push(k); index.set(k, i); extElig.add(i); ext.set(i, { v: new Int8Array(dec(b64).buffer), born, src }); }
        else if (i >= N0 && !merge) ext.set(i, { v: new Int8Array(dec(b64).buffer), born, src });
        mapExt.set(N0 + n, i);
      });
      let added = 0;
      s.ids.forEach((i0, n) => { const i = i0 < N0 ? i0 : mapExt.get(i0); if (i === undefined || !(i >= 0 && i < N)) return; if (merge && resid.has(i)) return;
        const r = new Float32Array(D); for (let k = 0; k < D; k++) r[k] = buf[n * D + k] / 100; resid.set(i, r); const c = s.counts[n] || [0, 0, 0]; counts.set(i, { pos: c[0], neg: c[1], last: c[2] }); added++; });
      sweepQuar();
      return merge ? added : resid.size;
    }
    function reset() { resid.clear(); counts.clear(); }
    function stats() { let pos = 0, neg = 0; const nExt = ext.size; for (const c of counts.values()) { pos += c.pos; neg += c.neg; } return { vocab: N, eligible: eligible.reduce((a, b) => a + b, 0), knownEdges: known.size, learnedNodes: resid.size, newWords: nExt, positiveObservations: pos / 2, negativeObservations: neg / 2 }; }

    /** parole collegate nel grafo di base (WordNet + geografia), ordinate per affinità */
    function linked(w, k) { const i = id(w); if (i < 0) return []; const q = effVec(i, new Float32Array(D)), t = new Float32Array(D);
      return (adj.get(i) || []).filter(j => j !== i && j < N && words[j].length > 1 && /^[\p{L}][\p{L}'-]*$/u.test(words[j])).map(j => ({ word: words[j], score: +dot(q, effVec(j, t)).toFixed(4) })).sort((a, b) => b.score - a.score).slice(0, k || 12); }
    function edge(a, b) { const i = id(a), j = id(b); return i >= 0 && j >= 0 && known.has(key(i, j)); }
    function vector(w) { const i = id(w); return i < 0 ? null : effVec(i, new Float32Array(D)); }
    function learned(w) { const i = id(w); const c = i >= 0 ? counts.get(i) : null; return c ? { pos: c.pos, neg: c.neg } : { pos: 0, neg: 0 }; }
    { const _o = observe, _a = addWord, _i = importState, _r = reset;
      observe = function () { bump(); return _o.apply(this, arguments); };
      addWord = function () { bump(); return _a.apply(this, arguments); };
      importState = function () { bump(); return _i.apply(this, arguments); };
      reset = function () { bump(); return _r.apply(this, arguments); }; }
    return { news, brain, buildIvf, exportIvf, importIvf, ivfInfo, setProbe, neighborsExact, addWord, extWords: () => [...ext.keys()].filter(i => !quarSet.has(i)).map(i => words[i]), quarantined: () => quarSet.size, quarantineList: () => [...quarSet].map(i => words[i]), sweepQuar, sim, baseSim, neighbors, propose, observe, exportState, importState, reset, stats, id, linked, edge, vector, learned, word: i => words[i], config: cfg };
  }

  /** Carica da file (Node) o da URL (browser). */
  async function load(o) {
    const get = async (name) => {
      if (typeof process !== 'undefined' && process.versions && process.versions.node && !o.url) { const fs = require('fs'), p = require('path'); const b = fs.readFileSync(p.join(o.dir, name)); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); }
      const r = await fetch((o.url || '') + name); if (!r.ok) throw new Error('Impossibile caricare ' + name); return r.arrayBuffer();
    };
    if (!o.words) o.words = JSON.parse(new TextDecoder().decode(await get('affinity-neural-words.json')));
    const metaBuf = await get('affinity-neural-meta.json'); const meta = JSON.parse(new TextDecoder().decode(metaBuf));
    const [emb, edges, lemma] = await Promise.all([get('affinity-neural-emb.bin'), get('affinity-neural-edges.bin'), get('affinity-neural-lemma.bin')]);
    if (o.words.length !== meta.vocab) throw new Error('Il vocabolario del gioco (' + o.words.length + ') non coincide con quello del modello (' + meta.vocab + ')');
    let ivfBuf = null; try { ivfBuf = new Uint8Array(await get('affinity-neural-ivf.bin')); } catch (e) { ivfBuf = null; }
    return create(Object.assign({}, o, { meta, emb: new Int8Array(emb), edges: new Uint8Array(edges), lemma: new Uint8Array(lemma), ivf: ivfBuf }));
  }
  return { create, load, version: '1.0.0' };
});
