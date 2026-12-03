/* AFFINITY — rete neurale linguistica (1.36): perceptron a più strati che prevede la parola successiva.
   Addestrata (discesa del gradiente, Adam) sulle frasi lette da Surrexi; pesi in int8. Usata al posto dei trigrammi per comporre frasi. */
(function (root, f) { if (typeof module === 'object' && module.exports) module.exports = f(); else root.AffinityNLM = f(); })(typeof self !== 'undefined' ? self : this, function () {
  async function create(base) {
    const meta = await (await fetch(base + 'affinity-nlm.json')).json();
    const buf = await (await fetch(base + 'affinity-nlm.bin?v=' + (meta.v || 1))).arrayBuffer();
    const { V, C, d, H, vocab } = meta; let o = 0;
    const E = new Int8Array(buf, o, V * d); o += V * d;
    const W1 = new Int8Array(buf, o, C * d * H); o += C * d * H;
    const W2 = new Int8Array(buf, o, H * V); o += H * V;
    const b1 = new Float32Array(buf.slice(o, o + 4 * H)); o += 4 * H;
    const b2 = new Float32Array(buf.slice(o, o + 4 * V));
    const CAP = new Set(meta.cap || []), ELI = /^(l|un|dell|all|dall|nell|sull|quest|quell|c|d|m|t|s|v|n|bell|sant|nessun|ch|com|dov|cos|tutt|anch|mezz)'$/;
    const sE = meta.sE, s1 = meta.s1, s2 = meta.s2, idx = new Map(vocab.map((w, i) => [w, i]));
    const pw2 = new Float32Array(V * 0); // (non usato)
    function logits(ctx) {
      const x = new Float32Array(C * d);
      for (let c = 0; c < C; c++) { const t = ctx[c], b = t * d; for (let j = 0; j < d; j++) x[c * d + j] = E[b + j] * sE; }
      const h = new Float32Array(H);
      for (let k = 0; k < H; k++) h[k] = b1[k];
      for (let i = 0; i < C * d; i++) { const xi = x[i] * s1; if (xi === 0) continue; const r = i * H; for (let k = 0; k < H; k++) h[k] += xi * W1[r + k]; }
      for (let k = 0; k < H; k++) h[k] = Math.tanh(h[k]);
      const lg = new Float32Array(V); for (let v = 0; v < V; v++) lg[v] = b2[v];
      for (let k = 0; k < H; k++) { const hk = h[k] * s2, r = k * V; for (let v = 0; v < V; v++) lg[v] += hk * W2[r + v]; }
      return lg;
    }
    const PUNCT = new Set(['.', ',', ';', ':', '?', '!']);
    let prev = ''; function detok(ts) { let s = '', pv = ''; for (let i = 0; i < ts.length; i++) { let t = ts[i]; if (CAP.has(t.replace(/'$/, ''))) t = t.charAt(0).toUpperCase() + t.slice(1); if (PUNCT.has(t)) s += t; else s += (s && !ELI.test(pv.toLowerCase()) ? ' ' : '') + t; pv = t; } s = s.replace(/\s+/g, ' ').trim(); return s.charAt(0).toUpperCase() + s.slice(1); }
    function sample(lg, temp, topk, ban, bias) {
      const ids = []; let mx = -1e9;
      for (let v = 4; v < V; v++) { if (ban.has(v)) continue; let l = lg[v] + (bias && bias.get(v) || 0); lg[v] = l; ids.push(v); }
      ids.sort((a, b) => lg[b] - lg[a]); const top = ids.slice(0, topk); mx = lg[top[0]];
      const ps = top.map(v => Math.exp((lg[v] - mx) / temp)); let z = ps.reduce((a, b) => a + b, 0), r = Math.random() * z;
      for (let i = 0; i < top.length; i++) { r -= ps[i]; if (r <= 0) return top[i]; } return top[0];
    }
    const lse = lg => { let m = -1e9; for (let v = 0; v < V; v++) if (lg[v] > m) m = lg[v]; let z = 0; for (let v = 0; v < V; v++) z += Math.exp(lg[v] - m); return m + Math.log(z); };
    /** sceglie l'inizio più naturale per la parola data: articolo + parola (il gatto, la casa, l'amico…) */
    function opening(sid) {
      const base = new Array(C).fill(1), l0 = logits(base), z0 = lse(l0); let best = null, bs = -1e9;
      const direct = l0[sid] - z0; best = [sid]; bs = direct - 1.0;
      for (const a of ['il', 'la', 'un', 'una', 'lo', "l'", 'i', 'le', 'gli']) { const ai = idx.get(a); if (ai == null) continue; const c = base.slice(1).concat([ai]), l1 = logits(c); const sc = (l0[ai] - z0) + (l1[sid] - lse(l1)); if (sc > bs) { bs = sc; best = [ai, sid]; } }
      return best;
    }
    /** compone una frase; seed = parola che deve comparire. Ritorna {text, hasSeed} oppure null */
    function speak(seed, opt) {
      opt = opt || {}; const temp = opt.temp || 0.75, topk = opt.topk || 12, sid = seed != null ? idx.get(String(seed).toLowerCase()) : null;
      const pre = (sid != null && sid >= 4) ? opening(sid) : [];
      for (let tries = 0; tries < 6; tries++) {
        let ctx = new Array(C).fill(1), out = [], ban = new Set([0, 1, 3]); const hasSeed = pre.length > 0;
        for (const t of pre) { out.push(t); ctx.push(t); ctx.shift(); }
        for (let step = out.length; step < 24; step++) {
          const lg = logits(ctx);
          const early = out.length < 2;
          const bn = new Set(ban); if (early) { bn.add(2); for (const p of PUNCT) { const i = idx.get(p); if (i != null) bn.add(i); } }
          const last = out.length ? out[out.length - 1] : null; if (last != null && PUNCT.has(vocab[last])) for (const p of PUNCT) { const i = idx.get(p); if (i != null) bn.add(i); }
          if (!early && !(last != null && PUNCT.has(vocab[last])) && out.length < 4) bn.add(2);
          const y = sample(lg, temp, topk, bn, null);
          if (y === 2) break;
          out.push(y); ctx.push(y); ctx.shift();
          if (/^[.?!]$/.test(vocab[y]) && out.length >= 4) break;
        }
        const ts = out.map(i => vocab[i]); const w = ts.filter(t => !PUNCT.has(t));
        if (w.length < 4 || !/^[.?!]$/.test(ts[ts.length - 1])) continue;
        if (new Set(w).size < w.length * 0.75) continue;
        return { text: detok(ts), hasSeed, nlm: true };
      }
      return null;
    }
    /** log-probabilità media per parola di una frase (per ordinare candidati) */
    function score(text) {
      const ts = (String(text).toLowerCase().match(/[a-zà-ÿ]+'?|[.,;:?!]/g) || []); const ctx = new Array(C).fill(1); let s = 0, n = 0;
      for (const t of ts.concat(['</s>'])) { const y = t === '</s>' ? 2 : (idx.has(t) ? idx.get(t) : 3), lg = logits(ctx); let mx = -1e9; for (let v = 0; v < V; v++) if (lg[v] > mx) mx = lg[v]; let z = 0; for (let v = 0; v < V; v++) z += Math.exp(lg[v] - mx); s += lg[y] - mx - Math.log(z); n++; ctx.push(y); ctx.shift(); }
      return s / Math.max(1, n);
    }
    return { speak, score, vocabSize: V, meta };
  }
  return { create };
});
