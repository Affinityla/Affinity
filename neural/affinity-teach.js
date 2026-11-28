/* AFFINITY · Insegnamento: la rete impara da testi caricati sul dispositivo.
 * 1) memoria di frasi vere per le parole del gioco (usate come indizi "Completa la frase")
 * 2) associazioni: parole che compaiono vicine -> net.observe (poche, peso piccolo, solo le più significative)
 * 3) modello del linguaggio a trigrammi (con ripiego su bigrammi) per comporre frasi, che impara anche dal feedback
 * Tutto locale, nessun modello esterno. Onestà: è un modello piccolo; la qualità cresce con la quantità di testo. */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityTeach = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'affinity-teach-v1';
  const STOP = new Set('il lo la i gli le un uno una di a da in con su per tra fra e o ma che chi cui non si se ci è sono ha hanno del dello della dei degli delle al allo alla ai agli alle dal dallo dalla dai dagli dalle nel nello nella nei negli nelle sul sullo sulla sui sugli sulle come più meno molto anche era erano fu essere stato stata aveva avere questo questa quello quella suo sua loro mio mia tuo tua sì no ne lui lei noi voi io tu mi ti vi li lo la'.split(' '));
  const TOK = /[\p{L}]+(?:['’][\p{L}]+)?/gu;
  const lc = s => String(s).toLocaleLowerCase('it');
  const splitSentences = t => String(t).replace(/\s+/g, ' ').split(/(?<=[.!?…»"”])\s+(?=[A-ZÀ-ÝÈ«"“'(])/).map(s => s.trim()).filter(Boolean);
  function create(o) {
    const net = o.net, store = o.storage, rnd = o.rng || Math.random;
    const cap = Object.assign({ perWord: 8, ngram: 400000, pairsPerRun: 250, window: 4 }, o.caps || {});
    let S = { v: 1, ex: {}, tri: {}, bi: {}, uni: {}, starts: {}, bad: {}, st: { sentences: 0, tokens: 0, texts: 0, observed: 0, pairs: 0, feedback: 0, last: 0 } };
    const toks = s => (s.match(TOK) || []).map(lc);
    const inVocab = w => w.length >= 4 && !STOP.has(w) && net && net.id(w) >= 0;
    const HO = (o, k) => Object.prototype.hasOwnProperty.call(o, k);
    const bump = (m, k, n) => { if (k === '__proto__') return; m[k] = (HO(m, k) ? m[k] : 0) + (n || 1); };
    function prune() {
      for (const name of ['tri', 'bi']) {
        const m = S[name]; let size = Object.keys(m).length; if (size <= cap.ngram) continue;
        for (let thr = 1; size > cap.ngram * 0.7 && thr < 6; thr++) for (const k of Object.keys(m)) if (m[k] <= thr) { delete m[k]; size--; }
      }
    }
    function learnSentence(s, w, man) {
      const t = toks(s); if (man ? (t.length < 2 || t.length > 400) : (t.length < 5 || t.length > 40)) return false;
      w = w || 1; const seq = ['<s>', '<s>'].concat(t, ['</s>']);
      bump(S.starts, t[0], w);
      for (let i = 2; i < seq.length; i++) { bump(S.tri, seq[i - 2] + ' ' + seq[i - 1] + ' ' + seq[i], w); bump(S.bi, seq[i - 1] + ' ' + seq[i], w); bump(S.uni, seq[i], w); }
      S.st.tokens += t.length; return true;
    }
    const goodShape = (s, man, ml) => man ? s.length >= 3 && !/https?:|www\./.test(s) : s.length >= (ml || 40) && s.length <= 170 && !/[\[\]_*]|https?:|www\./.test(s) && (s.match(/\d/g) || []).length <= 2;
    function remember(s, ws) {
      for (const w of ws) { if (w === '__proto__') continue; const l = HO(S.ex, w) ? S.ex[w] : (S.ex[w] = []); if (l.length < cap.perWord && !l.includes(s)) l.push(s); }
    }
    /** impara da un testo. Restituisce statistiche della sessione. onProgress(0..1) opzionale */
    async function teach(text, opt) {
      opt = opt || {}; const sents = splitSentences(text), pair = new Map(), uni = new Map(); let ok = 0;
      for (let i = 0; i < sents.length; i++) {
        const s = sents[i]; if (!goodShape(s, opt.manual || opt.wide, opt.minLen)) continue;
        if (!opt.noLM && !learnSentence(s, opt.weight || (opt.manual ? 3 : 1), opt.manual || opt.wide)) continue; ok++;
        const ws = [...new Set(toks(s).filter(inVocab))]; if (ws.length) remember(s, ws);
        const all = toks(s), seq = [];
        all.forEach((w, p) => { if (inVocab(w)) seq.push([w, p]); });
        for (let a = 0; a < seq.length; a++) { uni.set(seq[a][0], (uni.get(seq[a][0]) || 0) + 1); for (let b = a + 1; b < seq.length && seq[b][1] - seq[a][1] <= cap.window + 3; b++) if (seq[a][0] !== seq[b][0] && seq[b][1] - seq[a][1] >= 3) { const x = seq[a][0], y = seq[b][0], k = x < y ? x + '|' + y : y + '|' + x; pair.set(k, (pair.get(k) || 0) + 1); } }
        if (opt.onProgress && i % 500 === 0) { opt.onProgress(i / sents.length); await new Promise(r => setTimeout(r, 0)); }
      }
      // lessico vivo: parole mai viste che ricorrono almeno 'minNew' volte entrano nella rete (vettore dal contesto)
      let newW = 0;
      if (net && net.addWord && !opt.dryRun) {
        const cnt = new Map(), ctx = new Map(), MIN = opt.minNew || 2, alpha = /^[\p{L}][\p{L}-]{3,24}$/u, okw = w => /[aeiouyàèéìòù]/.test(w) && !/(.)\1\1/.test(w) && !/^[bcdfghjklmnpqrstvwxz]{4}/.test(w);
        for (const s of sents) { if (!goodShape(s, opt.manual || opt.wide, opt.minLen)) continue; const all = toks(s);
          all.forEach((w, p) => { if (!alpha.test(w) || !okw(w) || net.id(w) >= 0) return; cnt.set(w, (cnt.get(w) || 0) + 1);
            let m = ctx.get(w); if (!m) { if (cnt.get(w) > 400) return; ctx.set(w, m = {}); }
            for (let q = Math.max(0, p - 5); q < Math.min(all.length, p + 6); q++) if (q !== p && net.id(all[q]) >= 0 && all[q].length > 2) m[all[q]] = (m[all[q]] || 0) + 1; }); }
        for (const [w, c] of cnt) if (c >= MIN && net.addWord(w, ctx.get(w), { src: opt.src || 'testo' }) >= 0) newW++;
      }
      // associazioni significative (PMI) -> rete
      const total = [...uni.values()].reduce((a, b) => a + b, 0) || 1, cand = [];
      for (const [k, c] of pair) { if (c < (opt.minPair || 3)) continue; const [a, b] = k.split('|'); const pmi = Math.log((c * total) / ((uni.get(a) || 1) * (uni.get(b) || 1))); if (pmi > 2.5) cand.push([a, b, c, pmi]); }
      cand.sort((x, y) => y[3] * Math.log(1 + y[2]) - x[3] * Math.log(1 + x[2]));
      let obs = 0; if (net && !opt.dryRun) for (const [a, b, c] of cand.slice(0, cap.pairsPerRun)) { if (net.observe(a, b, 1, 0.1)) obs++; }
      if (opt.manual) S.st.manual = (S.st.manual || 0) + ok; prune(); S.st.sentences += ok; S.st.texts++; S.st.observed += obs; S.st.pairs += cand.length; S.st.last = Date.now(); S.st.newWords = (S.st.newWords || 0) + newW;
      if (!opt.noSave) save();
      return { newWords: newW, sentences: ok, pairsFound: cand.length, observed: obs, topPairs: cand.slice(0, 8).map(x => x[0] + '–' + x[1]) };
    }
    /** accetta testo libero, JSONL (campi frasi / e / text) o file .part gzip già decompressi */
    async function teachAny(raw, opt) {
      raw = String(raw); const lines = raw.split('\n'); let json = 0, texts = [];
      if (lines.length > 1 && lines[0].trim().startsWith('{')) {
        for (const ln of lines) { if (!ln.trim()) continue; try { const e = JSON.parse(ln); json++; const arr = [].concat(e.frasi || [], e.e || [], e.text || []); if (!arr.length && e.s) for (const s of e.s) arr.push(...(s.e || [])); texts.push(arr.join(' ')); } catch (_) { } }
      }
      return teach(json > 5 ? texts.join('\n') : raw, opt);
    }
    // ---- generazione
    /* indice dei trigrammi, ricostruito solo quando il modello cambia: prima ogni parola generata scorreva TUTTE le chiavi (secondi di attesa sul telefono) */
    let TI = null, tiSig = '', tiAt = 0;
    function triIndex() {
      if (TI && Date.now() - tiAt < 4000) return TI;
      const sig = Object.keys(S.tri).length + ':' + (S.st.feedback || 0) + ':' + (S.st.sentences || 0); if (TI && sig === tiSig) { tiAt = Date.now(); return TI; }
      const fwd = new Map(), back = new Map(), byw = new Map();
      for (const k in S.tri) { const p = k.split(' '); if (p.length !== 3) continue; const v = S.tri[k], f = p[0] + ' ' + p[1], b = p[1] + ' ' + p[2];
        let x = fwd.get(f); if (!x) fwd.set(f, x = []); x.push([p[2], v]); let y = back.get(b); if (!y) back.set(b, y = []); y.push([p[0], v]);
        for (const w of p) { let z = byw.get(w); if (!z) byw.set(w, z = []); if (z.length < 400) z.push(k); } }
      TI = { fwd, back, byw }; tiSig = sig; tiAt = Date.now(); return TI;
    }
    function nextTok(a, b, temp, avoid) {
      const cands = (triIndex().fwd.get(a + ' ' + b) || []).slice(); const pre = a + ' ' + b + ' ';
      if (!cands.length) for (const k in S.bi) if (k.startsWith(b + ' ')) cands.push([k.slice(b.length + 1), S.bi[k] * 0.5]);
      const use = cands.filter(c => !(avoid && avoid.has(c[0])) && !S.bad[c[0]]); if (!use.length) return null;
      let sum = 0; const w = use.map(c => { const x = Math.pow(c[1], 1 / (temp || 0.8)); sum += x; return x; });
      let r = rnd() * sum; for (let i = 0; i < use.length; i++) { r -= w[i]; if (r <= 0) return use[i][0]; } return use[use.length - 1][0];
    }
    function prevTok(b, c, temp) {
      const cands = (triIndex().back.get(b + ' ' + c) || []).slice(); const suf = ' ' + b + ' ' + c;
      const use = cands.filter(x => x[0] !== '<s>' || true); if (!use.length) return null;
      let sum = 0; const w = use.map(x => { const v = Math.pow(x[1], 1 / (temp || 0.8)); sum += v; return v; });
      let r = rnd() * sum; for (let i = 0; i < use.length; i++) { r -= w[i]; if (r <= 0) return use[i][0]; } return use[use.length - 1][0];
    }
    /** compone una frase che contiene la parola data (estende avanti e indietro da un trigramma che la contiene) */
    function speak(seed, opt) {
      opt = opt || {}; seed = seed ? lc(seed) : null; const keys = S.st.sentences || Object.keys(S.tri).length ? [1] : []; if (!keys.length) return null;
      const lvl = Math.max(0, Math.min(12, S.st.livello || 0)), target = Math.min(12, 6 + lvl * 1.6), CONN = /^(che|perché|quando|mentre|anche|ma|però|dove|come|poiché|se|quindi|così|ma)$/;
      let best = null, hits = null;
      if (seed) { hits = triIndex().byw.get(seed) || []; if (!hits.length) return null; } // una sola scansione per chiamata (prima era una per tentativo: lento su telefono)
      for (let tries = 0; tries < (opt.tries || 8 + lvl * 2); tries++) {
        let out;
        if (seed) {
          const h = hits[Math.floor(rnd() * hits.length)].split(' '); out = h.slice();
          for (let n = 0; n < 24 && out[out.length - 1] !== '</s>'; n++) { const t = nextTok(out[out.length - 2] || '<s>', out[out.length - 1], opt.temp, null); if (!t) { out.push('</s>'); break; } out.push(t); }
          for (let n = 0; n < 24 && out[0] !== '<s>'; n++) { const t = prevTok(out[0], out[1], opt.temp); if (!t) { out.unshift('<s>'); break; } out.unshift(t); }
        } else { out = ['<s>', '<s>']; for (let n = 0; n < 28; n++) { const t = nextTok(out[out.length - 2], out[out.length - 1], opt.temp, null); if (!t) { out.push('</s>'); break; } out.push(t); if (t === '</s>') break; } }
        const words = out.filter(x => x !== '<s>' && x !== '</s>'); if (words.length < 5 || words.length > 24) continue;
        const closed = out[out.length - 1] === '</s>' && out[0] === '<s>' || out[0] === '<s>';
        const conn = words.slice(1, -1).some(w => CONN.test(w)) ? 1 : 0; // più la rete cresce, più apprezza le frasi lunghe e articolate (con connettivi)
        const score = (closed ? 1 : 0) + (1 - Math.min(1, Math.abs(words.length - target) / target)) + conn * 0.5 * Math.min(1, lvl / 6) + rnd() * 0.3;
        if (!best || score > best.score) best = { score, words };
      }
      if (!best) return null; const txt = best.words.join(' ').replace(/(\p{L}) ?' ?(\p{L})/gu, "$1'$2");
      return { text: txt[0].toLocaleUpperCase('it') + txt.slice(1) + '.', hasSeed: seed ? best.words.includes(seed) : null, experimental: true, livello: lvl };
    }
    /** feedback: frase buona = rinforza i trigrammi, cattiva = li indebolisce */
    function feedback(sentence, good) {
      TI = null;
      const t = toks(sentence), seq = ['<s>', '<s>'].concat(t, ['</s>']);
      for (let i = 2; i < seq.length; i++) { const k = seq[i - 2] + ' ' + seq[i - 1] + ' ' + seq[i]; if (good) S.tri[k] = (S.tri[k] || 0) + 3; else if (S.tri[k]) { S.tri[k] = Math.max(0, S.tri[k] - 3); if (!S.tri[k]) delete S.tri[k]; } }
      S.st.feedback++; save();
    }
    /** carica la conoscenza di base (preparata in anticipo) se l'utente non ha ancora insegnato nulla */
    async function loadBase(url) {
      try {
        const r = await fetch(url); if (!r.ok) return false; const b = await r.json(); if (!b || b.v !== 1) return false;
        if (b.parts) { const dir = url.replace(/[^\/]*$/, ''), q = (url.match(/\?.*$/) || [''])[0]; b.ex = b.ex || {}; for (const f of b.parts) { const rp = await fetch(dir + f + q); if (!rp.ok) return false; Object.assign(b.ex, (await rp.json()).ex); } delete b.parts; }
        const ver = (b.st && b.st.baseVer) || 'b1';
        if (S.st.texts === 0 && !S.st.base) { S = b; S.st.base = true; S.st.baseVer = ver; save(); return true; }
        if (S.st.baseVer === ver) return false;
        // base più nuova: UNIONE con ciò che l'utente ha già insegnato (nulla si perde)
        for (const k of ['tri', 'bi', 'starts']) { const m = S[k] || (S[k] = {}); for (const x in b[k] || {}) m[x] = Math.max(HO(m, x) ? m[x] : 0, b[k][x]); }
        for (const w in b.ex || {}) { const l = HO(S.ex, w) ? S.ex[w] : (S.ex[w] = []); for (const e of b.ex[w]) if (l.length < cap.perWord && !l.includes(e)) l.push(e); }
        S.st.base = true; S.st.baseVer = ver; S.st.sentences = Math.max(S.st.sentences, (b.st && b.st.sentences) || 0); prune(); save(); return true;
      } catch (_) { return false; }
    }
    /** Tatoeba (frasi italiane vere, CC BY 2.0 FR): un pezzo per aggiornamento. Ogni pezzo nuovo viene letto una volta sola:
     *  la rete osserva le coppie di parole che stanno insieme (legami di contesto → indizi «incrocio»/«vicini» e percentuali) e il modello di frasi impara l'ordine delle parole. */
    async function learnTatoeba(manifestUrl, onProgress) {
      try {
        const r = await fetch(manifestUrl); if (!r.ok) return { done: 0 }; const m = await r.json(), dir = manifestUrl.replace(/[^\/]*$/, ''), q = (manifestUrl.match(/\?.*$/) || [''])[0];
        const done = S.st.tat || (S.st.tat = []); let n = 0, obs = 0;
        for (const f of m.pieces || []) {
          if (done.includes(f)) continue; const rp = await fetch(dir + f + q); if (!rp.ok) continue; const b = await rp.json(), L = b.sentences || [];
          for (let i = 0; i < L.length; i += 5000) { const x = await teach(L.slice(i, i + 5000).join('\n'), Object.assign({ noSave: true, minNew: 1e9, minPair: 2, minLen: 16 }, (m.peso && m.peso[f]) ? { wide: true, weight: m.peso[f] } : {})); obs += (x && x.observed) || 0; if (onProgress) onProgress(f, Math.min(1, (i + 5000) / L.length)); await new Promise(r2 => setTimeout(r2, 0)); }
          done.push(f); n++; save(); if (net && net.save) { try { net.save(); } catch (_) {} }
        }
        if (m.livello && (S.st.livello || 0) < m.livello) { S.st.livello = m.livello; save(); }
        return { done: n, observed: obs, total: done.length, livello: S.st.livello || 0 };
      } catch (_) { return { done: 0 }; }
    }
    const knows = x => { x = String(x || '').trim(); for (const w of toks(x)) if (HO(S.ex, w) && S.ex[w].includes(x)) return true; return false; };
    const examples = w => (HO(S.ex, lc(w)) ? S.ex[lc(w)] : []).slice();
    function save() { try { store && store.setItem(KEY, JSON.stringify(S)); } catch (_) { } }
    function load() { try { const x = JSON.parse(store.getItem(KEY) || 'null'); if (x && x.v === 1) S = x; } catch (_) { } return S.st; }
    const stats = () => Object.assign({}, S.st, { words: Object.keys(S.ex).length, trigrams: Object.keys(S.tri).length, seenWords: Object.keys(S.uni || {}).length });
    const reset = () => { S = { v: 1, ex: {}, tri: {}, bi: {}, uni: {}, starts: {}, bad: {}, st: { sentences: 0, tokens: 0, texts: 0, observed: 0, pairs: 0, feedback: 0, last: 0 } }; save(); };
    const exportState = () => JSON.parse(JSON.stringify({ ex: S.ex, st: S.st }));
    if (store) load();
    const importFull = b => { if (!b || b.v !== 1) return false; S = b; return true; };
    return { importFull, teach, teachAny, loadBase, exportFull: () => JSON.parse(JSON.stringify(S)), speak, feedback, knows, examples, learnTatoeba, stats, reset, save, exportState, splitSentences, version: '0.2.0' };
  }
  return { create };
});
