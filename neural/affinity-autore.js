/* AFFINITY Autore 0.1.0 — la IA centrale impara a giudicare un enigma (un insieme di indizi per una parola).
 * Modello: regressione logistica su ~16 caratteristiche misurate con la rete neurale (somiglianza indizio–parola, progressione,
 * ridondanza, indizi generici, perdite della soluzione…). Si addestra da sola su: enigmi scritti a mano nel gioco (positivi),
 * versioni rovinate degli stessi (negativi), voti umani dei semi; poi continua a imparare dai tuoi voti bello / vago / sbagliato.
 * Il generatore (ClueForge) propone molte combinazioni; l'Autore sceglie. Limite onesto: non scrive frasi nuove, sceglie e ordina quelle che esistono. */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityAutore = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'affinity-autore-v1';
  const GEN = new Set('cosa qualcosa tipo genere forma parte essere puo può spesso alcuni alcune molto piccolo grande diverso diverse varie vari usato usata viene vengono serve'.split(' '));
  const NF = 20;
  const NAMES = ['bias', 'simMedia', 'simUltimo', 'simPrimo', 'pendenza', 'monotonia', 'simMin', 'primoTroppoChiaro', 'lunghMedia', 'lunghVar', 'brevi', 'rarita', 'sovrapposizione', 'generici', 'perdite', 'fuoriTema', 'ultimoDefinisce', 'paroleChiave', 'indiziConAgganci', 'fluidita'];
  const tokens = s => (String(s).toLowerCase().match(/[a-zà-ù]{4,}/g) || []);
  const stem = w => w.slice(0, Math.max(4, w.length - 2));
  function create(o) {
    const net = o.net, lingua = o.lingua || null, st = o.storage, rng = o.rng || Math.random;
    let M = { v: 1, w: new Array(NF).fill(0), n: 0, trained: 0, hist: [], eval: null };
    try { const x = JSON.parse(st && st.getItem(KEY) || 'null'); if (x && x.v === 1 && x.w.length === NF) M = x; } catch (e) {}
    const save = () => { try { st && st.setItem(KEY, JSON.stringify(M)); } catch (e) {} };
    const sig = x => 1 / (1 + Math.exp(-Math.max(-30, Math.min(30, x))));
    function meanVec(ws) { let acc = null, n = 0; for (const w of ws) { const v = net.vector(w); if (!v) continue; if (!acc) acc = new Float32Array(v.length); for (let k = 0; k < v.length; k++) acc[k] += v[k]; n++; } if (!n) return null; let nn = 0; for (const x of acc) nn += x * x; nn = Math.sqrt(nn) || 1; for (let k = 0; k < acc.length; k++) acc[k] /= nn; return acc; }
    const cos = (a, b) => { let s = 0; for (let k = 0; k < a.length; k++) s += a[k] * b[k]; return s; };
    function features(target, clues) {
      const tv = net.vector(target), tl = tokens(target), tstem = tl.map(stem); const n = clues.length;
      const sims = [], lens = [], rar = [], tops = []; let hit = 0; let gen = 0, leak = 0, off = 0; const sets = [];
      for (const c of clues) {
        const t = tokens(c), ws = String(c).split(/\s+/).length; lens.push(ws); sets.push(new Set(t));
        const mv = meanVec(t), s = mv && tv ? cos(mv, tv) : 0; sims.push(s);
        const ws2 = t.map(w => { const v = net.vector(w); return v && tv && !GEN.has(w) ? cos(v, tv) : 0; }).sort((a, b) => b - a), top = ((ws2[0] || 0) + (ws2[1] || 0)) / 2; tops.push(top); if (ws2[0] > 0.3) hit++; if (s < 0.08) off++;
        for (const w of t) { if (GEN.has(w)) gen++; const i = net.id(w); if (i >= 0) rar.push(Math.log10(2 + i)); if (tstem.some(x => stem(w) === x || w.startsWith(x))) leak++; }
      }
      const mean = a => a.reduce((x, y) => x + y, 0) / (a.length || 1);
      let up = 0, pr = 0; for (let i = 0; i < n; i++) for (let j = i + 1; j < n; j++) { pr++; if (sims[j] >= sims[i]) up++; }
      let ov = 0, op = 0; for (let i = 0; i < n; i++) for (let j = i + 1; j < n; j++) { let a = 0; for (const x of sets[i]) if (sets[j].has(x)) a++; ov += a / (Math.max(1, Math.min(sets[i].size, sets[j].size))); op++; }
      const ml = mean(lens), vl = Math.sqrt(mean(lens.map(x => (x - ml) ** 2)));
      return [1, mean(sims), sims[n - 1] || 0, sims[0] || 0, (sims[n - 1] || 0) - (sims[0] || 0), pr ? up / pr : 0.5, Math.min(...sims), (sims[0] || 0) > 0.55 ? 1 : 0, ml / 10, vl / 10, lens.filter(x => x < 5).length / n, mean(rar) / 5, op ? ov / op : 0, gen / n, leak / n, off / n, (sims[n - 1] || 0) > (sims[0] || 0) + 0.05 ? 1 : 0, mean(tops) * 2, hit / n, lingua ? Math.max(-1, Math.min(1, 1 + mean(clues.map(c => lingua.score(c))) / 6)) : 0];
    }
    const score = (target, clues) => { try { return sig(features(target, clues).reduce((a, x, i) => a + x * M.w[i], 0)); } catch (e) { return 0.5; } };
    function sgd(X, Y, W, epochs, lr, l2) {
      for (let e = 0; e < epochs; e++) for (let k = 0; k < X.length; k++) { const i = Math.floor(rng() * X.length), p = sig(X[i].reduce((a, x, j) => a + x * M.w[j], 0)), g = (p - Y[i]) * (W ? W[i] : 1); for (let j = 0; j < NF; j++) M.w[j] -= lr * (g * X[i][j] + (j ? l2 * M.w[j] : 0)); }
    }
    function auc(X, Y) { const s = X.map(x => sig(x.reduce((a, v, j) => a + v * M.w[j], 0))); let c = 0, t = 0; for (let i = 0; i < s.length; i++) if (Y[i] === 1) for (let j = 0; j < s.length; j++) if (Y[j] === 0) { t++; c += s[i] > s[j] ? 1 : s[i] === s[j] ? 0.5 : 0; } return t ? c / t : 0.5; }
    /** addestra da enigmi scritti a mano: pos = [{target, clues, rating?}] ; crea da solo i negativi rovinando gli enigmi */
    function pretrain(pos, opt) {
      opt = opt || {}; const X = [], Y = [], W = [], G = [];
      const swap = i => { let j; do { j = Math.floor(rng() * pos.length); } while (j === i); return pos[j]; };
      pos.forEach((p, i) => {
        const cl = p.clues.slice(0, 5); if (cl.length < 4) return; const g = i % 5, wt = p.rating != null ? Math.max(0.2, p.rating / 10) : 1;
        const good = p.rating == null || p.rating >= 6;
        X.push(features(p.target, cl)); Y.push(good ? 1 : 0); W.push(good ? wt : 1); G.push(g);
        const o2 = swap(i); const mix = cl.map((c, k) => k % 2 ? c : o2.clues[k % o2.clues.length]); X.push(features(p.target, mix)); Y.push(0); W.push(1); G.push(g);  // indizi di altre parole
        const sh = cl.slice().reverse(); X.push(features(p.target, sh)); Y.push(0); W.push(0.7); G.push(g);                                              // ordine rovesciato
        const lk = cl.slice(); lk[0] = 'È ' + p.target + ' in persona.'; X.push(features(p.target, lk)); Y.push(0); W.push(1); G.push(g);                // soluzione svelata
        const gn = cl.map((c, k) => k < 3 ? ['È una cosa che si usa spesso.', 'Può essere di vari tipi.', 'Ha una forma particolare.'][k] : c); X.push(features(p.target, gn)); Y.push(0); W.push(1); G.push(g); // indizi generici
      });
      const tr = [], trY = [], trW = [], te = [], teY = []; X.forEach((x, i) => { if (G[i] === 0) { te.push(x); teY.push(Y[i]); } else { tr.push(x); trY.push(Y[i]); trW.push(W[i]); } });
      M.w = new Array(NF).fill(0); sgd(tr, trY, trW, opt.epochs || 400, 0.05, 0.002);
      const a = auc(te, teY), ok = te.filter((x, i) => (sig(x.reduce((s, v, j) => s + v * M.w[j], 0)) > 0.5) === (teY[i] === 1)).length / te.length;
      M.eval = { auc: +a.toFixed(3), acc: +ok.toFixed(3), test: te.length, train: tr.length };
      sgd(X, Y, W, opt.epochs || 400, 0.03, 0.002); M.trained = X.length; save(); return M.eval;
    }
    /** voto umano: label 1 = bello, 0 = vago/sbagliato. Un passo di discesa, più forte per le prime volte. */
    function learn(target, clues, label, weight) {
      const x = features(target, clues.slice(0, 5)), p = sig(x.reduce((a, v, j) => a + v * M.w[j], 0)), g = (p - label) * (weight || 1) * 0.5;
      for (let j = 0; j < NF; j++) M.w[j] -= 0.05 * (g * x[j] + (j ? 0.002 * M.w[j] : 0));
      M.n++; M.hist.push({ t: Date.now(), target, label, before: +p.toFixed(3) }); if (M.hist.length > 60) M.hist.shift(); save(); return { before: p, after: score(target, clues) };
    }
    function explain() { return NAMES.map((n, i) => [n, +M.w[i].toFixed(2)]).filter(x => x[0] !== 'bias').sort((a, b) => Math.abs(b[1]) - Math.abs(a[1])).slice(0, 5); }
    function init(b) { if (b && b.w && b.w.length === NF && !M.trained && !M.n) { M.w = b.w.slice(); M.trained = b.trained || 1; M.eval = b.eval || null; save(); return true; } return false; }
    return { init, score, features, pretrain, learn, explain, get model() { return M; }, names: NAMES };
  }
  return { create, version: '0.1.0' };
});
