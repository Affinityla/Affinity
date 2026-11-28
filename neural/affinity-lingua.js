/* AFFINITY Lingua 0.1.0 — il modello di linguaggio neurale di AFFINITY (addestrato da zero sui testi italiani con licenza aperta).
 * Architettura: contesto di 5 parole -> embedding (partiti dai vettori della rete) -> strato nascosto -> classe della parola -> parola nella classe.
 * Serve a: comporre frasi, giudicare quanto una frase suona italiana (log-probabilità per parola). Limite onesto: modello piccolo (~7 milioni di pesi),
 * frasi brevi e a volte imprecise; non ragiona e non conosce fatti che non ha letto. */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityLingua = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const TOK = /[a-zàèéìòùáíóú]+'|[a-zàèéìòùáíóú]+|[.,;:?!]/g;
  function create(meta, vocab, bin, o) {
    o = o || {}; const { N, D, H, C, V } = meta, buf = bin instanceof ArrayBuffer ? bin : bin.buffer.slice(bin.byteOffset, bin.byteOffset + bin.byteLength);
    const T = {}; for (const t of meta.tensors) { const n = t.shape[0] * t.shape[1], q = new Int8Array(buf, t.qo, n), ns = t.pc ? t.shape[1] : 1, s = new Float32Array(buf.slice(t.so, t.so + ns * 4)); T[t.n] = { q, s, pc: t.pc, r: t.shape[0], c: t.shape[1] }; }
    const bias = new Float32Array(buf.slice(meta.bias, meta.bias + (H + C + V) * 4)), b1 = bias.subarray(0, H), bc = bias.subarray(H, H + C), bo = bias.subarray(H + C);
    const order = meta.order, starts = meta.starts, pos = new Int32Array(V); order.forEach((w, i) => pos[w] = i);
    const idx = new Map(vocab.map((w, i) => [w, i])), UNK = 3, rng = o.rng || Math.random;
    const E = T.E, W1 = T.W1, Wc = T.Wc, Wo = T.Wo;
    function hidden(ctx) { // ctx: N id
      const h = new Float32Array(H); for (let j = 0; j < H; j++) h[j] = b1[j];
      for (let p = 0; p < N; p++) { const eo = ctx[p] * D, base = p * D; for (let d = 0; d < D; d++) { const x = E.q[eo + d] * E.s[0]; if (!x) continue; const ro = (base + d) * H; for (let j = 0; j < H; j++) h[j] += x * W1.q[ro + j] * W1.s[j]; } }
      for (let j = 0; j < H; j++) h[j] = Math.tanh(h[j]); return h;
    }
    function softmax(z) { let m = -1e9; for (const v of z) if (v > m) m = v; let s = 0; const p = new Float32Array(z.length); for (let i = 0; i < z.length; i++) { p[i] = Math.exp(z[i] - m); s += p[i]; } for (let i = 0; i < p.length; i++) p[i] /= s; return p; }
    function classProbs(h) { const z = new Float32Array(C); for (let c = 0; c < C; c++) { let a = 0; for (let j = 0; j < H; j++) a += h[j] * Wc.q[j * C + c]; z[c] = a * Wc.s[c] + bc[c]; } return softmax(z); }
    function wordProbs(h, c) { const s = starts[c], e = starts[c + 1], z = new Float32Array(e - s); for (let k = s; k < e; k++) { let a = 0; for (let j = 0; j < H; j++) a += h[j] * Wo.q[j * V + k]; z[k - s] = a * Wo.s[k] + bo[k]; } return softmax(z); }
    function sample(p, temp, top) { let ix = [...p.keys()]; if (top && ix.length > top) { ix.sort((a, b) => p[b] - p[a]); ix = ix.slice(0, top); } const w = ix.map(i => Math.pow(p[i], 1 / (temp || 0.8))); let s = w.reduce((a, b) => a + b, 0), r = rng() * s; for (let i = 0; i < ix.length; i++) { r -= w[i]; if (r <= 0) return ix[i]; } return ix[ix.length - 1]; }
    function step(ctx, temp, avoid) {
      const h = hidden(ctx), pc = classProbs(h); let c, w, g = 0;
      do { c = sample(pc, temp, 12); const pw = wordProbs(h, c); w = order[starts[c] + sample(pw, temp, 25)]; g++; } while (((avoid && avoid.has(w)) || w === UNK || w === 0 || w === 1) && g < 8);
      return w;
    }
    const tok = s => (String(s).toLowerCase().match(TOK) || []).map(w => idx.has(w) ? idx.get(w) : UNK);
    /** logprob media per parola di una frase: più alta = più naturale */
    function score(text) {
      const t = tok(text); if (t.length < 2) return -9; const ids = [1, 1, 1, 1, 1].concat(t, [2]); let tot = 0, n = 0;
      for (let i = N; i < ids.length; i++) { const h = hidden(ids.slice(i - N, i)), pc = classProbs(h), y = ids[i], c = starts.findIndex((s, k) => k < C && pos[y] >= s && pos[y] < starts[k + 1]), pw = wordProbs(h, c); tot += Math.log(pc[c] + 1e-9) + Math.log(pw[pos[y] - starts[c]] + 1e-9); n++; }
      return tot / n;
    }
    function detok(ws) { let s = ws.join(' ').replace(/ ([.,;:?!])/g, '$1').replace(/' /g, "'"); return s.charAt(0).toUpperCase() + s.slice(1); }
    /** compone una frase; con seed la frase parte da quella parola (o da un articolo + parola) */
    function generate(seed, opt) {
      opt = opt || {}; const temp = opt.temp || 0.6, maxLen = opt.max || 22; let best = null;
      for (let tries = 0; tries < (opt.tries || 14); tries++) {
        const out = []; let ctx = [1, 1, 1, 1, 1];
        if (seed) { const s = String(seed).toLowerCase(), sid = idx.get(s); if (sid === undefined) return null; const art = [[], ['il'], ['la'], ['un'], ['una'], ['nel'], ['questa'], ['il', 'nostro']][Math.floor(rng() * 8)]; for (const a of art.concat([s])) { const i = idx.get(a); if (i === undefined) continue; ctx = ctx.slice(1).concat([i]); out.push(i); } }
        const used = new Set(out);
        for (let n = 0; n < maxLen; n++) { const w = step(ctx, temp, n > 2 ? used : null); if (w === 2) break; out.push(w); used.add(w); ctx = ctx.slice(1).concat([w]); if (out.length > 5 && vocab[w] === '.') break; }
        const ws = out.map(i => vocab[i]); if (ws.length < 5 || ws.includes('<unk>') || ['il','la','nel','di','del','della','un','una','in','e','che'].includes(ws[ws.length - 2])) continue; if (!/[.?!]$/.test(ws[ws.length - 1])) ws.push('.');
        const text = detok(ws), sc = score(text) + (seed && ws.includes(String(seed).toLowerCase()) ? 0.3 : 0) + Math.min(ws.length, 14) * 0.02;
        if (!best || sc > best.score) best = { text, score: sc };
      }
      return best;
    }
    return { generate, score, tok, hasWord: w => idx.has(String(w).toLowerCase()), vocabSize: V, version: '0.1.0', params: meta.params || null };
  }
  async function load(o) {
    o = o || {}; const get = async n => { if (typeof process !== 'undefined' && process.versions && process.versions.node && !o.url) { const fs = require('fs'), p = require('path'); const b = fs.readFileSync(p.join(o.dir, n)); return n.endsWith('.json') ? JSON.parse(b.toString('utf8')) : b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); } const r = await fetch((o.url || '') + n); if (!r.ok) throw new Error('Impossibile caricare ' + n); return n.endsWith('.json') ? r.json() : r.arrayBuffer(); };
    const j = await get('affinity-lingua.json'), bin = await get('affinity-lingua.bin'); return create(j.meta, j.vocab, bin, o);
  }
  return { create, load, version: '0.1.0' };
});
