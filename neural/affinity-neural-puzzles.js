/* AFFINITY Neural Puzzles 1.0.0
 * Valuta e migliora gli enigmi (5 indizi → parola) con UNA sola passata, senza far giocare i bot.
 *  - assess(target, clues): stima il rischio che un enigma sia troppo difficile/ambiguo (>=3 bot su 5 che perdono),
 *    mostra come migliora il rango della parola indizio dopo indizio e quali "rivali" competono col bersaglio.
 *  - refine(target, candidates): sceglie e ordina 5 indizi tra molti candidati minimizzando il rischio stimato.
 * Il modello di rischio è una regressione logistica su 2 misure (rango e margine sul rivale migliore) addestrata
 * sui risultati reali dei bot NOVA/ATLAS/LOGOS/NEXUS/OMEGA (342 enigmi, 84 con >=3 sconfitte). AUC in validazione incrociata 0,845.
 * Funziona nel browser e in Node. Nessuna rete.
 */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityPuzzles = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const D = 128, ROWS = 120000, MIN_RANK = 150;

  function create(o) {
    const words = o.words, N = words.length, SC = Float32Array.from(o.scale), pca = o.pca, risk = o.risk;
    const index = new Map(); for (let i = 0; i < N; i++) if (!index.has(words[i])) index.set(words[i], i);
    const lemmaOf = new Int32Array(N).fill(-1);
    if (o.lemma) { const u8 = o.lemma, L = new Uint32Array(u8.buffer.slice(u8.byteOffset, u8.byteOffset + u8.byteLength)); for (let i = 0; i + 1 < L.length; i += 2) lemmaOf[L[i]] = L[i + 1]; }
    const lem = i => lemmaOf[i] >= 0 ? lemmaOf[i] : i;
    const alpha = /^[\p{L}][\p{L}\p{N}_'-]*$/u;
    const cand = []; for (let i = MIN_RANK; i < Math.min(N, ROWS); i++) if (lem(i) === i && words[i].length >= 3 && alpha.test(words[i])) cand.push(i);
    const candPos = new Map(cand.map((w, p) => [w, p]));
    const invNorm = new Float32Array(cand.length);
    cand.forEach((w, p) => { let s = 0; const b = w * D; for (let k = 0; k < D; k++) { const v = pca[b + k] / SC[k]; s += v * v; } invNorm[p] = 1 / (Math.sqrt(s) || 1); });
    const logN = Math.log(N);

    function textVec(text) {
      const v = new Float32Array(D); let n = 0;
      const t = String(text || '').replace(/^[^·]*·\s*/, '').toLowerCase().match(/[\p{L}]{3,}/gu) || [];
      for (const tok of t) { let i = index.get(tok); if (i === undefined) continue; i = lem(i); if (i < MIN_RANK || i >= ROWS) continue; const w = Math.log(i + 1) / logN, b = i * D; for (let k = 0; k < D; k++) v[k] += w * pca[b + k] / SC[k]; n++; }
      return { v, n };
    }
    function dotAll(q) { // coseno (non normalizzato su q) con tutti i candidati
      const out = new Float32Array(cand.length), qs = new Float32Array(D); for (let k = 0; k < D; k++) qs[k] = q[k] / SC[k];
      for (let p = 0; p < cand.length; p++) { const b = cand[p] * D; let s = 0; for (let k = 0; k < D; k++) s += qs[k] * pca[b + k]; out[p] = s * invNorm[p]; }
      return out;
    }
    const norm = v => { let s = 0; for (let k = 0; k < v.length; k++) s += v[k] * v[k]; return Math.sqrt(s); };
    function sameStem(a, b) { if (Math.abs(a.length - b.length) > 1) return false; let p = 0; const m = Math.min(a.length, b.length); while (p < m && a[p] === b[p]) p++; return p >= Math.max(4, m - 1); }
    function targetPos(target) { let i = index.get(String(target).toLowerCase()); if (i === undefined) return -1; i = lem(i); const p = candPos.get(i); return p === undefined ? -1 : p; }
    function stats(scores, tp) {
      const t = scores[tp]; let rank = 1, best = -9, bestJ = -1;
      for (let p = 0; p < scores.length; p++) { if (p === tp) continue; const s = scores[p]; if (s > t) rank++; if (s > best) { best = s; bestJ = p; } }
      return { rank, margin: t - best, score: t };
    }
    function riskOf(logRank, margin) { const w = risk.w, z1 = (logRank - risk.mu[0]) / risk.sd[0], z2 = (margin - risk.mu[1]) / risk.sd[1]; return 1 / (1 + Math.exp(-(w[0] + w[1] * z1 + w[2] * z2))); }

    /** Valuta un enigma. clues: array di 5 stringhe. */
    function assess(target, clues) {
      const tp = targetPos(target); if (tp < 0) return { error: 'bersaglio fuori vocabolario' };
      const cum = new Float32Array(D), ranks = [], margins = []; let tokens = 0, last = null;
      for (const c of clues) {
        const { v, n } = textVec(c); tokens += n; for (let k = 0; k < D; k++) cum[k] += v[k];
        const nn = norm(cum); if (!nn) { ranks.push(null); margins.push(null); continue; }
        const q = new Float32Array(D); for (let k = 0; k < D; k++) q[k] = cum[k] / nn;
        const sc = dotAll(q); last = sc; const s = stats(sc, tp); ranks.push(s.rank); margins.push(+s.margin.toFixed(4));
      }
      if (!last) return { error: 'indizi senza parole riconosciute' };
      const fr = ranks[ranks.length - 1], fm = margins[margins.length - 1], r = riskOf(Math.log10(fr), fm);
      const rivals = []; const order = [...last.keys()].filter(p => p !== tp).sort((a, b) => last[b] - last[a]);
      for (const p of order) { const w = words[cand[p]]; if (sameStem(w, String(target).toLowerCase())) continue; rivals.push({ word: w, score: +last[p].toFixed(4) }); if (rivals.length >= 5) break; }
      const progressive = ranks.every((x, i) => i === 0 || x === null || ranks[i - 1] === null || x <= ranks[i - 1] * 1.5);
      return { risk: +r.toFixed(3), verdict: r >= 0.5 ? 'rischioso' : r >= 0.3 ? 'incerto' : 'ok', rank: fr, margin: fm, ranks, margins, rivals, progressive, tokens };
    }

    /** Sceglie e ordina `count` indizi tra i candidati minimizzando il rischio stimato. */
    function refine(target, candidates, opts) {
      opts = opts || {}; const count = opts.count || 5, tp = targetPos(target);
      if (tp < 0) return { error: 'bersaglio fuori vocabolario' };
      const items = [...new Set(candidates.map(String))].map(text => { const { v, n } = textVec(text); return { text, v, n }; }).filter(x => x.n > 0).slice(0, opts.maxCandidates || 18);
      if (items.length < count) return { error: 'candidati insufficienti', available: items.length };
      const generic = /elementi distintivi|appartengo a questa categoria|termine associato|descrizione sintetica|voce del lessico/i;
      items.forEach(x => { const n = norm(x.v) || 1, q = x.v.map(a => a / n); x.alone = stats(dotAll(q), tp).rank; });
      // scarta indizi generici o vaghi: la loro posizione da soli è tra le peggiori (evita di "barare" con parole molto comuni)
      const sorted = items.map(x => x.alone).sort((a, b) => a - b), cut = sorted[Math.max(count, Math.floor(sorted.length * 0.65)) - 1];
      for (let i = items.length - 1; i >= 0; i--) if (generic.test(items[i].text) || (items.length > count && items[i].alone > cut && items.filter(x => x.alone <= cut).length >= count)) items.splice(i, 1);
      if (items.length < count) return { error: 'candidati insufficienti dopo il filtro', available: items.length };
      items.forEach(x => { x.dots = dotAll(x.v); });                 // dot lineari: la somma si somma
      const chosen = []; const cum = new Float32Array(D), dsum = new Float32Array(cand.length);
      const evalSet = () => { const nn = norm(cum); if (!nn) return -9; const sc = new Float32Array(cand.length); for (let p = 0; p < sc.length; p++) sc[p] = dsum[p] / nn; return stats(sc, tp).margin; };
      for (let step = 0; step < count; step++) {
        let best = null, bm = -Infinity;
        for (const it of items) {
          if (chosen.includes(it)) continue;
          // evita ridondanza: troppe parole in comune con un indizio già scelto
          const red = chosen.some(c => overlap(c.text, it.text) > 0.6); if (red) continue;
          for (let k = 0; k < D; k++) cum[k] += it.v[k]; for (let p = 0; p < dsum.length; p++) dsum[p] += it.dots[p];
          const m = evalSet();
          for (let k = 0; k < D; k++) cum[k] -= it.v[k]; for (let p = 0; p < dsum.length; p++) dsum[p] -= it.dots[p];
          if (m > bm) { bm = m; best = it; }
        }
        if (!best) break; chosen.push(best); for (let k = 0; k < D; k++) cum[k] += best.v[k]; for (let p = 0; p < dsum.length; p++) dsum[p] += best.dots[p];
      }
      if (chosen.length < count) return { error: 'candidati troppo simili tra loro' };
      // ordine: dal meno rivelatore (rango peggiore da solo) al più rivelatore
      chosen.sort((a, b) => b.alone - a.alone);
      const clues = chosen.map(c => c.text); return Object.assign({ clues }, assess(target, clues));
    }
    function overlap(a, b) { const f = t => new Set((String(t).replace(/^[^·]*·\s*/, '').toLowerCase().match(/[\p{L}]{4,}/gu) || [])); const x = f(a), y = f(b); let c = 0; for (const w of x) if (y.has(w)) c++; return c / Math.max(1, Math.min(x.size, y.size)); }

    return { assess, refine, candidates: cand.length };
  }

  async function load(o) {
    const get = async name => {
      if (typeof process !== 'undefined' && process.versions && process.versions.node && !o.url) { const fs = require('fs'), p = require('path'); const b = fs.readFileSync(p.join(o.dir, name)); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength); }
      const r = await fetch((o.url || '') + name); if (!r.ok) throw new Error('Impossibile caricare ' + name); return r.arrayBuffer();
    };
    const words = o.words || JSON.parse(new TextDecoder().decode(await get('affinity-neural-words.json')));
    const meta = JSON.parse(new TextDecoder().decode(await get('affinity-neural-meta.json')));
    const [pca, lemma] = await Promise.all([get('affinity-neural-clue-pca128.bin'), get('affinity-neural-lemma.bin')]);
    return create({ words, pca: new Int8Array(pca), lemma: new Uint8Array(lemma), scale: meta.puzzles.scale, risk: meta.puzzles.risk });
  }
  return { create, load, version: '1.0.0' };
});
