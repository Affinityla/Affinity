/* AFFINITY Progetta 0.1.0 — la rete consulta esempi di codice e riprogetta i propri parametri.
 *  - Codice: biblioteca di funzioni reali (MIT) con ricerca per parole italiane o inglesi. Non scrive codice nuovo: mostra come è fatto e da dove viene.
 *  - Progettista: prova configurazioni diverse della propria rete (passo di apprendimento, temperatura, negativi) su esperimenti
 *    controllati, tiene la migliore e annota perché. Ogni prova è reversibile (stato salvato e ripristinato).
 * Limite onesto: modifica i propri parametri, non il proprio codice. */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityProgetta = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const IT2EN = { ordinare: 'sort', ordinamento: 'sort', ordina: 'sort', cercare: 'search', ricerca: 'search', cerca: 'search', lista: 'list', liste: 'list', grafo: 'graph', grafi: 'graph', albero: 'tree', alberi: 'tree', primo: 'prime', primi: 'prime', fattoriale: 'factorial', massimo: 'max maximum', minimo: 'min minimum', somma: 'sum', media: 'mean average', stringa: 'string', stringhe: 'string', pila: 'stack', coda: 'queue', ricorsione: 'recursion recursive', ricorsivo: 'recursive', matrice: 'matrix', matrici: 'matrix', numero: 'number', numeri: 'numbers', binaria: 'binary', binario: 'binary', hash: 'hash', crittografia: 'cipher encryption', cifrario: 'cipher', cifratura: 'cipher', rete: 'neural network', neurale: 'neural', neurone: 'neuron', gradiente: 'gradient', derivata: 'derivative', percorso: 'path shortest', cammino: 'path', distanza: 'distance', palindromo: 'palindrome', anagramma: 'anagram', fibonacci: 'fibonacci', mcd: 'gcd greatest common divisor', divisore: 'divisor gcd', potenza: 'power', radice: 'sqrt root', ordinata: 'sorted', inversa: 'reverse inverse', inverti: 'reverse', contare: 'count', conta: 'count', unire: 'merge', fusione: 'merge', bolle: 'bubble', rapido: 'quick', inserimento: 'insertion', selezione: 'selection', apprendimento: 'learning', automatico: 'machine', classificazione: 'classification', regressione: 'regression', dinamica: 'dynamic', programmazione: 'programming', zaino: 'knapsack', sudoku: 'sudoku', labirinto: 'maze', scacchi: 'chess', regine: 'queens', hanoi: 'hanoi', conversione: 'convert conversion', base: 'base', decimale: 'decimal', romano: 'roman', temperatura: 'temperature' };
  const STOP = new Set('come fare fai faccio scrivi scrivere scrivimi mostrami mostra codice programma funzione algoritmo esempio python con per una uno gli del della dei delle che nel nella sul sulla the how write show code function program example di un il lo la le e a da in'.split(' '));
  const tok = s => (String(s).toLowerCase().replace(/[_\-/]/g, ' ').match(/[a-zà-ù0-9]{2,}/g) || []);
  const split = s => s.replace(/([a-z])([A-Z])/g, '$1 $2');

  function codice(items) {
    const idx = new Map(), N = items.length, docs = items.map(it => { const t = tok(split(it.n)).concat(tok(it.t), tok(it.d)); const w = new Map(); for (const x of t) w.set(x, (w.get(x) || 0) + 1); for (const x of tok(split(it.n))) w.set(x, (w.get(x) || 0) + 2); return w; });
    docs.forEach((w, i) => { for (const x of w.keys()) { let l = idx.get(x); if (!l) idx.set(x, l = []); l.push(i); } });
    function expand(q) { const out = []; for (const t of tok(q)) { if (STOP.has(t)) continue; out.push(t); if (IT2EN[t]) out.push(...IT2EN[t].split(' ')); } return out; }
    function cerca(q, k) {
      const qs = expand(q); if (!qs.length) return []; const sc = new Map();
      for (const t of qs) { const l = idx.get(t); if (!l) continue; const idf = Math.log(1 + N / l.length); for (const i of l) sc.set(i, (sc.get(i) || 0) + idf * (1 + Math.log(docs[i].get(t)))); }
      return [...sc].sort((a, b) => b[1] - a[1]).slice(0, k || 3).map(([i, s]) => Object.assign({ score: +s.toFixed(2) }, items[i]));
    }
    return { cerca, size: N, expand };
  }

  function progettista(o) {
    const net = o.net, rng = o.rng || Math.random, store = o.storage, KEY = 'affinity-progetta-v1';
    let S = { v: 1, log: [], best: null, runs: 0 };
    try { const x = JSON.parse(store && store.getItem(KEY) || 'null'); if (x && x.v === 1) S = x; } catch (e) {}
    if (S.best) Object.assign(net.config, S.best.cfg);
    const save = () => { try { store && store.setItem(KEY, JSON.stringify(S)); } catch (e) {} };
    function pairs(n) { const P = []; let guard = 0; while (P.length < n && guard++ < n * 60) { const w = net.word(300 + Math.floor(rng() * 25000)); const l = net.linked(w, 4); if (l.length && net.id(l[0].word) >= 0) P.push([w, l[0].word]); } return P; }
    /** esperimento: insegna coppie vere, misura quanto si avvicinano (apprendimento) e quanto si muovono coppie di controllo (danno) */
    function trial(cfg, train, hold, ctrl) {
      const saved = net.exportState(), old = Object.assign({}, net.config); Object.assign(net.config, cfg);
      const mean = L => L.reduce((a, [x, y]) => a + (net.sim(x, y) || 0), 0) / L.length;
      const h0 = mean(hold), c0 = mean(ctrl), t0 = mean(train);
      for (let r = 0; r < 4; r++) for (const [a, b] of train) net.observe(a, b, 1, 1);
      const learn = mean(train) - t0, gen = mean(hold) - h0, drift = Math.abs(mean(ctrl) - c0);
      net.importState(saved); Object.assign(net.config, old);
      return { learn, gen, drift, score: learn + 2 * gen - 3 * drift };
    }
    /** prova `n` configurazioni a caso attorno alla corrente e adotta la migliore se batte quella attuale di un margine reale */
    function riprogetta(n) {
      n = n || 8; const train = pairs(60), hold = pairs(60), ctrl = []; for (let i = 0; i < 60; i++) { const a = net.word(300 + Math.floor(rng() * 25000)), b = net.word(300 + Math.floor(rng() * 25000)); ctrl.push([a, b]); }
      const cur = { tau: net.config.tau, lr: net.config.lr, negatives: net.config.negatives, maxNorm: net.config.maxNorm };
      const pick = a => a[Math.floor(rng() * a.length)], res = [{ cfg: cur, r: trial(cur, train, hold, ctrl), cur: true }];
      for (let i = 0; i < n; i++) { const c = { tau: pick([0.05, 0.07, 0.1]), lr: pick([0.006, 0.012, 0.02, 0.03]), negatives: pick([4, 8, 16]), maxNorm: pick([0.4, 0.6, 0.8]) }; res.push({ cfg: c, r: trial(c, train, hold, ctrl) }); }
      res.sort((a, b) => b.r.score - a.r.score); const win = res[0], base = res.find(x => x.cur), adopt = !win.cur && win.r.score > base.r.score + 0.01;
      if (adopt) { Object.assign(net.config, win.cfg); S.best = { cfg: win.cfg, score: win.r.score, at: Date.now() }; }
      S.runs++; const msg = (adopt ? 'Ho cambiato i miei parametri: ' + JSON.stringify(win.cfg) + ' (punteggio ' + base.r.score.toFixed(3) + ' → ' + win.r.score.toFixed(3) + ').' : 'Ho provato ' + n + ' configurazioni: la mia attuale resta la migliore (' + base.r.score.toFixed(3) + ').') + ' Apprendimento ' + win.r.learn.toFixed(3) + ', su coppie non insegnate ' + win.r.gen.toFixed(3) + ', danno alle altre ' + win.r.drift.toFixed(3) + '.';
      S.log.push({ t: Date.now(), adopt, msg }); if (S.log.length > 30) S.log.shift(); save();
      return { adopted: adopt, text: msg, tried: res.length, best: win.cfg, scores: res.map(x => +x.r.score.toFixed(3)) };
    }
    return { riprogetta, log: () => S.log.slice(), get state() { return S; } };
  }
  return { codice, progettista, version: '0.1.0' };
});
