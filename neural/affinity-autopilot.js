/* AFFINITY Autopilot 0.1
 * Giro autonomo: la rete sceglie parole, ClueForge forma gli indizi, i bot verificatori li controllano,
 * gli enigmi che passano finiscono in coda per i giocatori; gli esiti delle partite insegnano alla rete
 * e correggono la scelta dei tipi di indizio. Tutto sul dispositivo, nessun testo inventato.
 * Livelli di fiducia di un enigma: 'unverified' (non verificato) -> 'bot_supported' (verificato dai bot) -> 'player_confirmed' (risolto e votato bene dai giocatori).
 */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityAutopilot = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'affinity-autopilot-v1';
  const lc = s => String(s || '').toLocaleLowerCase('it');
  const fold = s => lc(s).normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[^a-z]/g, '');
  const bucket = w => (fold(w).slice(0, 2) || '_').padEnd(2, '_');
  const today = () => new Date().toISOString().slice(0, 10);
  const hash = s => { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); } return (h >>> 0).toString(36); };

  function create(o) {
    const { net, puzzles, forge, CF } = o, base = o.base || 'diz/', store = o.storage, rng = o.rng || Math.random;
    const maxQueue = o.maxQueue || 60, dailyCap = Infinity; /* nessun limite: il cervello lavora sempre; quando la coda è piena scarta i più vecchi */ let maxRisk = o.maxRisk == null ? 0.4 : o.maxRisk;
    const getJson = o.getJson || (async url => { const r = await fetch(url); if (!r.ok) throw new Error('HTTP ' + r.status + ' ' + url); return r.json(); });
    let state = { v: 1, queue: [], done: {}, blacklist: [], recent: [], feedback: [], types: {}, stats: { made: 0, rejected: 0, played: 0, solved: 0, skipped: 0, clueCounts: [] }, daily: { day: today(), count: 0 } };
    try { const raw = store && store.getItem(KEY); if (raw) { const s = JSON.parse(raw); if (s && s.v === 1) state = Object.assign(state, s); } } catch (e) {}
    state.clueFb = state.clueFb || []; state.badClues = state.badClues || [];
    const save = () => { try { store && store.setItem(KEY, JSON.stringify(state)); } catch (e) {} };
    const ckey = t => lc(t).replace(/[^\p{L}]/gu, '');
    const badSet = () => new Set(state.badClues);
    /* pulizia: via dalla coda gli enigmi con indizi che i nuovi controlli di qualità scarterebbero */
    if (CF && CF.clueOk) { const n0 = state.queue.length; state.queue = state.queue.filter(q => (q.qv >= 3 || !(q.used || []).some(u => u && (u.type === 'vicini' || u.src === 'wordnet.iperonimo'))) && (q.p[4] || []).every((c, i) => CF.clueOk(q.used && q.used[i] && q.used[i].type, c, q.target, { net, badTexts: badSet() }))); if (state.queue.length !== n0) { state.stats.purged = (state.stats.purged || 0) + (n0 - state.queue.length); save(); } }
    let index = null, indexError = null; const buckets = new Map(); const existing = o.existingTargets || new Set();

    async function loadIndex() {
      if (index) return index; if (indexError) throw indexError;
      try { index = await getJson(base + 'index.json'); if (!Array.isArray(index) || !index.length) throw new Error('indice vuoto'); return index; }
      catch (e) { indexError = new Error('Dizionario non installato (' + e.message + ')'); throw indexError; }
    }
    async function entries(w) {
      const k = bucket(w); if (!buckets.has(k)) buckets.set(k, getJson(base + k + '.json').catch(() => ({})));
      const b = await buckets.get(k); const es = b[lc(w)] || [];
      // frasi vere imparate dai testi caricati: si aggiungono agli esempi del primo senso utile
      const ex = o.examples ? o.examples(w) : [];
      if (ex.length && es.length) { const c = JSON.parse(JSON.stringify(es)); const s0 = (c[0].s || [])[0]; if (s0) { s0.e = ex.concat(s0.e || []); return c; } }
      return es;
    }
    /** Valuta UN indizio. 'bad' -> l'IA studia una sostituzione (altro indizio vero dallo stesso dizionario, stesso posto, rischio minore). */
    async function rateClue(id, idx, verdict, why) {
      const q = state.queue.find(x => x.id === id); if (!q || !q.p[4][idx]) return { ok: false, reason: 'indizio non trovato' };
      const text = q.p[4][idx], type = q.used && q.used[idx] ? q.used[idx].type : 'altro';
      state.clueFb.push({ t: Date.now(), w: q.target, i: idx, type, text, v: verdict, why: why || null }); state.clueFb = state.clueFb.slice(-600);
      const T = state.types[type] || (state.types[type] = { n: 0, bad: 0, good: 0 }); T.n++;
      if (verdict === 'good') { T.good++; save(); return { ok: true, replaced: false }; }
      T.bad++; const k = ckey(text); if (!state.badClues.includes(k)) state.badClues.push(k); state.badClues = state.badClues.slice(-1500);
      const r = await replaceClue(q, idx, type); save(); return r;
    }
    async function replaceClue(q, idx, badType) {
      const es = (await entries(q.target)).filter(e => e && lc(e.w) === q.target && (e.p === 'noun' || e.p === 'adj'));
      const have = new Set(q.p[4].map(ckey)), used = q.used.map(u => u.type), prev = idx > 0 ? q.used[idx - 1].reveal : 0, next = idx < q.used.length - 1 ? q.used[idx + 1].reveal : 99;
      const all = []; for (const e of es) for (const c of CF.candidates(e, q.target, { net, puzzles, badTexts: badSet() })) if (!have.has(ckey(c.text))) all.push(c);
      let pool = all.filter(c => c.reveal >= prev - 0.5 && c.reveal <= next + 0.5); if (!pool.length) pool = all.filter(c => c.reveal >= prev - 2 && c.reveal <= next + 2);
      if (!pool.length) return { ok: false, replaced: false, reason: 'nessun indizio alternativo adatto in questa posizione' };
      const tw = typeWeights(); let best = null;
      for (const c of pool) {
        const clues = q.p[4].slice(); clues[idx] = c.text; let risk = 0.5; try { const r = puzzles && puzzles.assess(q.target, clues); if (r && r.risk != null) risk = r.risk; } catch (e) {}
        const dup = used.filter((t, i) => i !== idx && t === c.type).length;
        const sc = -risk * 4 + (tw[c.type] || 0) - dup * 0.6 + (c.type !== badType ? 0.5 : 0);
        if (!best || sc > best.sc) best = { sc, c, risk, clues };
      }
      const old = q.p[4][idx]; q.p[4][idx] = best.c.text; q.p[4] = q.p[4].slice(); q.used[idx] = { type: best.c.type, src: best.c.src, reveal: best.c.reveal }; q.risk = best.risk;
      (q.replaced = q.replaced || []).push({ i: idx, old, nuovo: best.c.text, tipo: best.c.type, t: Date.now() });
      return { ok: true, replaced: true, old, nuovo: best.c.text, tipo: best.c.type, risk: best.risk };
    }
    function typeWeights() {
      const out = {}; for (const [t, v] of Object.entries(state.types)) { if (v.n >= 5) out[t] = -1.2 * (v.bad / v.n) + 0.4 * (v.good / v.n); } return out;
    }
    function pick(idx) {
      const recent = state.recent.slice(-5);
      for (let tries = 0; tries < 60; tries++) {
        const r = idx[Math.floor(Math.pow(rng(), 1.5) * idx.length)];   // preferisce le voci più ricche, ma non solo
        const w = r[0]; const lw = lc(w);
        if (state.done[lw] || state.blacklist.includes(lw) || existing.has(lw) || state.queue.some(q => q.target === lw)) continue;
        if (net && net.id(lw) < 0) continue;
        if (recent.length && net && rng() < 0.5 && !recent.some(t => net.sim(lw, t) > 0.25)) continue;   // metà delle volte resta vicino a ciò che i giocatori hanno risolto
        return lw;
      }
      return null;
    }
    /** bot verificatori: ognuno controlla una cosa diversa e lascia una nota leggibile */
    function verify(p) {
      const checks = [];
      const add = (bot, ok, note) => checks.push({ bot, ok: !!ok, note });
      const target = p.target, clues = p.p[4];
      add('Sentinella', clues.every(c => !CF.leaks(c, target)), 'nessun indizio contiene la parola');
      let r = null; try { r = puzzles && puzzles.assess(target, clues); } catch (e) {}
      add('Cecchino', r && r.risk <= maxRisk && r.rank <= 300, r ? 'rischio ' + Math.round(r.risk * 100) + '%, posizione #' + r.rank : 'valutatore non disponibile');
      const types = new Set(p.used.map(u => u.type)); const rv = p.used.map(u => u.reveal);
      add('Cartografo', types.size >= 3 && rv.every((x, i) => i === 0 || x >= rv[i - 1]), types.size + ' tipi di indizio, progressione ' + (rv.every((x, i) => i === 0 || x >= rv[i - 1]) ? 'ordinata' : 'disordinata'));
      add('Archivista', !existing.has(target) && !state.done[target] && !state.queue.some(q => q.target === target), 'parola non ancora usata');
      add('Lessico', !net || net.id(target) >= 0, 'parola presente nel vocabolario della rete');
      return { ok: checks.every(c => c.ok), checks, assessment: r };
    }
    /** parole candidate che passano i filtri di base (non ancora usate, nel vocabolario della rete) */
    async function candidates(n, opt) {
      const idx = await loadIndex(), out = [], seen = new Set(); opt = opt || {};
      for (let tries = 0; tries < n * 30 && out.length < n; tries++) {
        const r = idx[Math.floor(Math.pow(rng(), opt.bias || 1.5) * idx.length)], lw = lc(r[0]);
        if (seen.has(lw) || state.done[lw] || state.blacklist.includes(lw) || existing.has(lw) || state.queue.some(q => q.target === lw)) continue;
        if (net && net.id(lw) < 0) continue; seen.add(lw); out.push({ w: lw, rich: r[1], rank: r[3] == null ? 999999 : r[3] });
      }
      return out;
    }
    const bump = (k, by) => { const b = state.stats.botRejects || (state.stats.botRejects = {}); b[k] = (b[k] || 0) + (by || 1); };
    /** costruisce un enigma per la parola SENZA metterlo in coda: {p, v, f} oppure {reason} */
    async function build(w) {
      const es = await entries(w);
      const f = forge(w, es, { net, puzzles, typeWeight: typeWeights(), autore: o.autore || null, badTexts: badSet() });
      if (!f.ok) return { reason: f.reason, target: w };
      const p = { autore: o.autore ? +o.autore.score(w, f.clues).toFixed(3) : null, id: 'auto-' + hash(w + f.clues.join('|')), target: w, p: ['auto-' + hash(w), 'rete', w, 'normal', f.clues, [w]], used: f.used, risk: f.risk, ts: Date.now(), source: 'clueforge_wikizionario', status: 'unverified' };
      const v = verify(p); p.checks = v.checks;
      return { p, v, f, target: w };
    }
    function reject(w, why, checks) { state.done[w] = Date.now(); state.stats.rejected++; if (checks) for (const c of checks) if (!c.ok) bump(c.bot); else bump('_ok'); save(); }
    function commit(p) { p.qv = 3; p.status = 'bot_supported'; p.madeAt = Date.now(); state.done[p.target] = p.madeAt; state.queue.push(p); while (state.queue.length > maxQueue) state.queue.shift(); state.stats.made++; save(); return p; }
    async function step() {
      if (state.daily.day !== today()) state.daily = { day: today(), count: 0 };
                  const idx = await loadIndex(); const w = pick(idx); if (!w) return { made: null, reason: 'nessuna parola disponibile' };
      state.daily.count++;
      const b = await build(w);
      if (!b.p) { reject(w); return { made: null, reason: b.reason, target: w }; }
      if (!b.v.ok) { reject(w, 0, b.v.checks); return { made: null, reason: 'bocciato da ' + b.v.checks.filter(c => !c.ok).map(c => c.bot).join(', '), target: w, checks: b.v.checks }; }
      return { made: commit(b.p) };
    }
    /** candidati scelti tra parole date (es. vicine a un enigma del catalogo), con gli stessi filtri di candidates() */
    async function candidatesFrom(words) {
      const idx = await loadIndex(); if (!idx._m) { const m = new Map(); for (const r of idx) m.set(lc(r[0]), r); try { Object.defineProperty(idx, '_m', { value: m }); } catch (e) {} }
      const out = [], seen = new Set();
      for (const w of words || []) { const lw = lc(w), r = idx._m && idx._m.get(lw); if (!r || seen.has(lw) || state.done[lw] || state.blacklist.includes(lw) || existing.has(lw) || state.queue.some(q => q.target === lw)) continue; if (net && net.id(lw) < 0) continue; seen.add(lw); out.push({ w: lw, rich: r[1], rank: r[3] == null ? 999999 : r[3] }); }
      return out;
    }
    const peek = () => state.queue[0] || null;
    const norm = s => fold(s);
    function matches(p, guess) {
      const g = norm(guess); if (!g) return false;
      return (p.p[5] || [p.target]).some(a => { const x = norm(a); return x === g || (x.length >= 4 && g.length >= 4 && x.replace(/[aeio]$/, '') === g.replace(/[aeio]$/, '')); });
    }
    /** esito di una partita: {solved, cluesUsed, ms, rating: 'bello'|'vago'|'sbagliato'|null} */
    function report(id, out) {
      const i = state.queue.findIndex(q => q.id === id); if (i < 0) return null;
      const p = state.queue.splice(i, 1)[0];
      state.stats.played++; if (out.solved) { state.stats.solved++; state.recent.push(p.target); state.recent = state.recent.slice(-10); state.stats.clueCounts.push(out.cluesUsed); state.stats.clueCounts = state.stats.clueCounts.slice(-30); } else state.stats.skipped++;
      const first = out.solved ? out.cluesUsed : 5;
      p.used.forEach((u, k) => { const t = state.types[u.type] || (state.types[u.type] = { n: 0, bad: 0, good: 0 }); t.n++; if (out.rating === 'vago' && k < 2) t.bad++; if (out.rating === 'sbagliato') t.bad++; if (out.rating === 'bello') t.good++; });
      if (out.rating) { state.feedback.push({ w: p.target, r: out.rating, c: out.cluesUsed || null, s: !!out.solved, t: Date.now() }); state.feedback = state.feedback.slice(-300); }
      if (out.rating === 'sbagliato' && !state.blacklist.includes(p.target)) state.blacklist.push(p.target);
      let learned = 0;
      if (out.solved && net && out.rating !== 'sbagliato') {
        const seen = new Set([p.target]);
        for (const c of p.p[4]) for (const tok of (lc(c).match(/\p{L}{4,}/gu) || [])) { if (learned >= 5 || seen.has(tok)) continue; seen.add(tok); const k = net.id(tok); if (k < 150 || net.edge(p.target, tok) || CF.leaks(tok, p.target)) continue; net.observe(p.target, tok, 1, 0.35); learned++; }
      }
      if (out.solved && out.rating === 'bello') p.status = 'player_confirmed';
      save(); return { learned, status: p.status, first };
    }
    const stats = () => ({ queue: state.queue.length, today: state.daily.count, dailyCap, maxQueue, made: state.stats.made, rejected: state.stats.rejected, played: state.stats.played, solved: state.stats.solved, skipped: state.stats.skipped, medianClues: (() => { const a = state.stats.clueCounts.slice().sort((x, y) => x - y); return a.length ? a[Math.floor(a.length / 2)] : null; })(), types: state.types, blacklisted: state.blacklist.length });
    const exportState = () => ({ stats: stats(), feedback: state.feedback, blacklist: state.blacklist, types: state.types, indizi: { valutazioni: state.clueFb, bocciati: state.badClues.length }, queue: state.queue.map(q => ({ target: q.target, clues: q.p[4], used: q.used, risk: q.risk, status: q.status, sostituiti: q.replaced || undefined, creato: q.madeAt || undefined })) });
    function start(opt) {
      opt = opt || {}; const every = opt.everyMs || 20000; let busy = false;
      const tick = async () => { if (busy || (typeof document !== 'undefined' && document.hidden)) return; busy = true; try { await step(); } catch (e) { if (opt.onError) opt.onError(e); } busy = false; };
      const t = setInterval(tick, every); setTimeout(tick, opt.firstMs || 4000); return () => clearInterval(t);
    }
    return { step, candidates, candidatesFrom, build, commit, reject, entries, rateClue, replaceClue, setMaxRisk: v => { maxRisk = v; }, getMaxRisk: () => maxRisk, peek, report, matches, stats, exportState, start, loadIndex, verify, get state() { return state; }, reset() { state = { v: 1, queue: [], done: {}, blacklist: [], recent: [], feedback: [], types: {}, stats: { made: 0, rejected: 0, played: 0, solved: 0, skipped: 0, clueCounts: [] }, daily: { day: today(), count: 0 } }; save(); } };
  }
  return { create, version: '0.2.0' };
});
