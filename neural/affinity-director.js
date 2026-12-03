/* AFFINITY · Direttore
 * Ragiona sopra rete, memoria di frasi e bot, e li guida. Non è un modello di linguaggio: è un decisore che
 *  - osserva ciò che sta accadendo (coda, bocciature per bot, giudizi dei giocatori),
 *  - sceglie una STRATEGIA con un bandito (UCB1) che impara quali strategie producono enigmi che i giocatori apprezzano,
 *  - prova più candidati con la rete (forgia gli indizi, li fa valutare ai bot, confronta il rischio) e tiene il migliore,
 *  - si corregge da solo (soglia di rischio, parole da evitare) e spiega ogni decisione in italiano.
 * Con ask() risponde a domande usando matematica esatta, dizionario, rete e frasi lette; mostra sempre come ci è arrivato.
 */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityDirector = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'affinity-director-v1';
  const lc = s => String(s || '').toLocaleLowerCase('it');
  const pct = x => Math.round(x * 100) + '%';
  const clamp01 = x => Math.max(0, Math.min(1, x));
  const STRATS = {
    vicino:   'parole vicine a quelle che i giocatori hanno risolto (la rete fa da bussola)',
    lontano:  'parole lontane da tutto ciò che è già stato fatto (esplorazione)',
    insegnato:'parole su cui la rete ha letto più frasi vere (indizi più solidi)',
    ricco:    'voci molto ricche del dizionario (più tipi di indizio possibili)',
    comuni:   'parole d\'uso comune, né banali né rare (per frequenza nei testi italiani)'
  };

  function create(o) {
    const { ap, net, teach, math, CF } = o, codice = o.codice, sapere = o.sapere, autore = o.autore, lingua = o.lingua, prog = o.progettista, store = o.storage, rng = o.rng || Math.random, now = o.now || Date.now;
    const gram = o.grammar || null, cost = (o.costruttore && o.costruttore.m) || null, K = o.candidates || 10, TOP = o.top || 4;
    let S = { v: 1, arms: {}, thoughts: [], cycles: 0, bots: {}, adjust: { riskCuts: 0 }, last: null, study: {}, learnedCat: {}, dial: { map: {}, bad: [], kindBad: {}, kindGood: {}, style: { n: 0, w: 0, low: 0, nop: 0 } } };
    for (const k of Object.keys(STRATS)) S.arms[k] = { n: 0, r: 0 };
    try { const raw = store && store.getItem(KEY); if (raw) { const x = JSON.parse(raw); if (x && x.v === 1) S = Object.assign(S, x); } } catch (e) {}
    for (const k of Object.keys(STRATS)) S.arms[k] = S.arms[k] || { n: 0, r: 0 };
    S.study = S.study || {}; S.learnedCat = S.learnedCat || {}; S.dial = S.dial || {}; S.memo = S.memo || []; S.facts = S.facts || []; S.heard = S.heard || []; S.idee = S.idee || []; S.owner = S.owner || null; S.unlockUntil = S.unlockUntil || 0; S.fails = S.fails || { n: 0, at: 0 }; S.dial.dom = Object.assign({ tot: 0, trovate: 0, vuote: 0, memo: 0, tipi: {} }, S.dial.dom || {}); S.dial.gram = Object.assign({ q: 0, an: 0, top: {}, pick: 0, pen0: 0, penSum: 0, scored: 0 }, S.dial.gram || {});
    S.dial = S.dial || { map: {}, bad: [], kindBad: {}, kindGood: {}, style: { n: 0, w: 0, low: 0, nop: 0 } }; S.dial.gens = S.dial.gens || []; S.dial.cnt = S.dial.cnt || { ask: 0, gen: 0, genNew: 0, genGood: 0, genBad: 0, fixes: 0, clar: 0 };
    const save = () => { try { store && store.setItem(KEY, JSON.stringify(S)); } catch (e) {} };
    const think = (kind, text) => { if (kind === 'diagnosi' && S.thoughts.slice(-12).some(t => t.text === text)) return; S.thoughts.push({ t: now(), kind, text }); if (S.thoughts.length > 80) S.thoughts = S.thoughts.slice(-80); };

    /* ---------- 1. osservare ---------- */
    function observe() {
      const st = ap.stats(), s = ap.state, fb = (s.feedback || []).slice(-30);
      const share = k => fb.length ? fb.filter(f => f.r === k).length / fb.length : 0;
      const br = (s.stats.botRejects || {}), totalRej = Object.entries(br).filter(([k]) => k !== '_ok').reduce((a, [, v]) => a + v, 0);
      return { st, fb: fb.length, vago: share('vago'), sbagliato: share('sbagliato'), bello: share('bello'), br, totalRej,
        rejRate: st.made + st.rejected ? st.rejected / (st.made + st.rejected) : 0 };
    }

    /* ---------- 2. diagnosticare e correggersi ---------- */
    function diagnose(ob) {
      const notes = [];
      if (ob.fb >= 5 && ob.vago > 0.3) {
        const cur = ap.getMaxRisk(); if (cur > 0.22) { ap.setMaxRisk(Math.max(0.22, +(cur - 0.05).toFixed(2))); S.adjust.riskCuts++; notes.push('I giocatori trovano vaghi il ' + pct(ob.vago) + ' degli enigmi: abbasso la soglia di rischio accettato a ' + pct(ap.getMaxRisk()) + '.'); }
      } else if (ob.fb >= 8 && ob.vago < 0.1 && ob.bello > 0.5) {
        const cur = ap.getMaxRisk(); if (cur < 0.4) { ap.setMaxRisk(+(cur + 0.03).toFixed(2)); notes.push('Gli enigmi piacciono (' + pct(ob.bello) + ' «bello»): rilasso un po\' la soglia di rischio a ' + pct(ap.getMaxRisk()) + ' per avere più varietà.'); }
      }
      if (ob.sbagliato > 0.15 && ob.fb >= 6) notes.push('Il ' + pct(ob.sbagliato) + ' dei giudizi dice «sbagliato»: privilegio le voci con più fonti (strategia «ricco»).');
      const top = Object.entries(ob.br).filter(([k]) => k !== '_ok').sort((a, b) => b[1] - a[1])[0];
      if (top && ob.totalRej >= 8 && top[1] / ob.totalRej > 0.5) notes.push(top[0] + ' boccia più di metà dei candidati (' + top[1] + ' su ' + ob.totalRej + '): è il collo di bottiglia, ne tengo conto nella scelta.');
      return notes;
    }

    /* ---------- 3. scegliere la strategia (UCB1) ---------- */
    function chooseStrategy(ob) {
      const tot = Object.values(S.arms).reduce((a, x) => a + x.n, 0) + 1; let best = null, bv = -1;
      for (const [k, a] of Object.entries(S.arms)) {
        const mean = a.n ? a.r / a.n : 0.5, bonus = Math.sqrt(2 * Math.log(tot) / (a.n + 1)), prior = (k === 'ricco' && ob.sbagliato > 0.15) ? 0.2 : 0;
        const v = mean + 0.6 * bonus + prior; if (v > bv) { bv = v; best = k; }
      }
      return best;
    }
    function scoreCandidate(c, strat, ctx) {
      const w = c.w; let sc = 0, why = '';
      const ex = teach ? teach.examples(w).length : 0;
      if (strat === 'vicino') { let m = 0, near = ''; for (const t of ctx.recent) { const s = net.sim(w, t) || 0; if (s > m) { m = s; near = t; } } sc = m; why = near ? 'vicino a «' + near + '» (' + m.toFixed(2) + ')' : 'nessun riferimento recente'; }
      else if (strat === 'lontano') { let m = 0; for (const t of ctx.anchors) { const s = net.sim(w, t) || 0; if (s > m) m = s; } sc = 1 - m; why = 'la parola più vicina già fatta è a ' + m.toFixed(2); }
      else if (strat === 'insegnato') { sc = Math.min(1, ex / 6); why = ex + ' frasi vere lette'; }
      else if (strat === 'comuni') { const lr = Math.log10((c.rank || 999999) + 1); sc = clamp01(1 - Math.abs(lr - 3.9) / 1.6); why = 'frequenza #' + (c.rank >= 999999 ? '?' : c.rank); }
      else { sc = Math.min(1, (c.rich || 0) / 12); why = 'ricchezza della voce ' + (c.rich || 0); }
      return { sc: sc + 0.05 * Math.min(1, ex / 6), why };
    }

    /* ---------- 3b. studiare il catalogo principale (ogni ciclo, a rotazione su tutto il catalogo) ---------- */
    function studyCatalog() {
      S.study = S.study || {}; S.learnedCat = S.learnedCat || {};
      let cat = []; try { cat = (o.catalog && o.catalog()) || []; } catch (e) {}
      cat = cat.filter(p => Array.isArray(p) && Array.isArray(p[4]) && p[4].length >= 3);
      if (!cat.length) return null;
      // 360°: il meno studiato per primo (parità: a caso), così il giro copre tutto il catalogo
      const min = Math.min.apply(null, cat.map(p => S.study[p[0]] || 0)), pool = cat.filter(p => (S.study[p[0]] || 0) === min);
      const p = pool[Math.floor(rng() * pool.length)]; S.study[p[0]] = (S.study[p[0]] || 0) + 1;
      // impara dall'enigma già approvato (una volta sola) e da altri due a caso: sono esempi positivi
      const learnIds = [p].concat(cat.sort(() => rng() - 0.5).slice(0, 2));
      let learned = 0; if (autore && autore.learn) for (const q of learnIds) { if (S.learnedCat[q[0]]) continue; try { autore.learn(q[2], q[4], 1, 0.5); S.learnedCat[q[0]] = 1; learned++; } catch (e) {} }
      let nb = []; try { if (net && net.id(p[2]) >= 0) nb = net.neighbors(p[2], 40).map(x => x.word); } catch (e) {}
      return { p, nb, learned, total: cat.length, studied: Object.keys(S.study).length };
    }

    /* ---------- 4. un ciclo di pensiero ---------- */
    async function cycle() {
      S.cycles++; const ob = observe(), st = ob.st;
      for (const n of diagnose(ob)) think('diagnosi', n);
      const strat = chooseStrategy(ob);
      const done = Object.keys(ap.state.done);
      const ctx = { recent: (ap.state.recent || []).slice(-6), anchors: done.slice(-40) };
      const pool = await ap.candidates(K * 3);
      const stud = studyCatalog(); let seeded = [];
      if (stud) {
        if (ap.candidatesFrom && stud.nb.length) { try { seeded = await ap.candidatesFrom(stud.nb); } catch (e) {} }
        think('studio', 'Studio il catalogo: «' + stud.p[2] + '» (' + stud.studied + '/' + stud.total + ' enigmi già studiati)' + (stud.learned ? ', imparo da ' + stud.learned + ' enigmi approvati' : '') + '. ' + (seeded.length ? 'Parole vicine ancora libere: ' + seeded.slice(0, 5).map(c => c.w).join(', ') + '.' : 'Nessuna parola vicina libera, passo oltre.'));
        for (const c of seeded.slice(0, 3)) { c.fromCat = stud.p[2]; if (!pool.some(x => x.w === c.w)) pool.push(c); }
      }
      if (!pool.length) { think('stallo', 'Non trovo candidati nuovi nel dizionario.'); save(); return { made: null }; }
      let ranked = pool.map(c => Object.assign(c, scoreCandidate(c, strat, ctx), c.fromCat ? { why: 'ispirata a «' + c.fromCat + '» del catalogo' } : {})).sort((a, b) => b.sc - a.sc);
      const top = ranked.slice(0, TOP), insp = ranked.find(c => c.fromCat);
      if (insp && !top.includes(insp)) top[top.length - 1] = insp; // almeno un candidato ispirato al catalogo entra sempre in gara
      ranked = top;
      think('piano', 'Strategia «' + strat + '»: ' + STRATS[strat] + '. Valuto ' + ranked.length + ' candidati su ' + pool.length + ': ' + ranked.map(c => c.w + ' (' + c.why + ')').join('; ') + '.');
      const tried = [];
      for (const c of ranked) {
        const b = await ap.build(c.w);
        if (!b.p) { ap.reject(c.w); tried.push({ w: c.w, ok: false, why: b.reason }); continue; }
        if (!b.v.ok) { ap.reject(c.w, 0, b.v.checks); const bad = b.v.checks.filter(x => !x.ok); for (const x of bad) { S.bots[x.bot] = S.bots[x.bot] || { ok: 0, no: 0 }; S.bots[x.bot].no++; } tried.push({ w: c.w, ok: false, why: 'bocciato da ' + bad.map(x => x.bot).join(', ') }); continue; }
        for (const x of b.v.checks) { S.bots[x.bot] = S.bots[x.bot] || { ok: 0, no: 0 }; S.bots[x.bot].ok++; }
        tried.push({ w: c.w, ok: true, risk: b.p.risk, p: b.p });
      }
      const good = tried.filter(t => t.ok).sort((a, b) => a.risk - b.risk);
      for (const t of tried.filter(t => !t.ok)) think('scarto', '«' + t.w + '» scartata: ' + t.why + '.');
      ap.state.daily.count += tried.length;
      if (!good.length) { S.arms[strat].n++; S.arms[strat].r += 0; think('esito', 'Nessun candidato è passato: la strategia «' + strat + '» perde punti.'); save(); return { made: null, strat }; }
      const win = good[0].p; win.arm = strat; ap.commit(win);
      S.arms[strat].n++; S.arms[strat].r += 0.4;
      if (good.length > 1) think('scelta', 'Tra ' + good.length + ' enigmi validi scelgo «' + win.target + '» perché ha il rischio più basso (' + pct(win.risk) + ' contro ' + good.slice(1).map(g => g.w + ' ' + pct(g.risk)).join(', ') + ').');
      else think('scelta', 'Scelgo «' + win.target + '» (rischio ' + pct(win.risk) + '), unico candidato passato.');
      think('indizi', 'Indizi di «' + win.target + '»: ' + win.used.map(u => u.type).join(' → ') + '. Verificato da ' + win.checks.map(c => c.bot).join(', ') + '.');
      S.last = { target: win.target, strat, t: now() }; save();
      return { made: win, strat };
    }

    /* ---------- 5. imparare dai giocatori ---------- */
    function onReport(p, out) {
      if (autore && p && p.p && out.rating) { try { const lab = out.rating === 'bello' ? 1 : 0, w = out.rating === 'sbagliato' ? 1.5 : 1, r0 = autore.learn(p.target, p.p[4], lab, w); think('apprendimento', 'Ho imparato dal giudizio «' + out.rating + '» su «' + p.target + '»: il mio punteggio per quell\'enigma passa da ' + r0.before.toFixed(2) + ' a ' + r0.after.toFixed(2) + '.'); } catch (e) {} }
      const arm = p && p.arm; if (!arm || !S.arms[arm]) return;
      const r = out.rating === 'bello' ? 1 : out.rating === 'sbagliato' ? 0 : out.rating === 'vago' ? 0.2 : out.solved ? 0.6 : 0.3;
      S.arms[arm].r += r - 0.4; // il ciclo aveva già accreditato 0.4
      think('feedback', '«' + p.target + '» (strategia «' + arm + '»): ' + (out.rating ? 'giudizio «' + out.rating + '»' : out.solved ? 'risolto' : 'non risolto') + ' → la strategia ' + (r >= 0.6 ? 'sale' : 'scende') + '.');
      save();
    }
    const report = (id, out) => { const p = ap.state.queue.find(q => q.id === id); const r = ap.report(id, out); onReport(p, out); return r; };

    /* ---------- 6. rispondere ---------- */
    const NUMQ = /\d|\b(quanto fa|radice|primo|divisori|mcm|mcd|per cento|%|al quadrato|al cubo|in lettere|pari o dispari)\b/;
    const fold = s => lc(s).normalize('NFD').replace(/[̀-ͯ]/g, '');
    const toks = q => (lc(q).match(/[a-zàèéìòù]+/g) || []);
    function lemmaOf(w) { return net && net.id(w) >= 0 ? w : null; }
    async function defOf(w) {
      const es = ap && ap.entries ? await ap.entries(w).catch(() => []) : []; if (!es || !es.length) return null;
      const e = es[0], out = []; const sn = (e.s || [])[0];
      if (sn && sn.g && sn.g[0]) out.push(sn.g[0].replace(/\.$/, ''));
      const g0 = fold(out[0] || ''); const facts = (e.facts || []).map(f => f.t).filter(t => !g0.includes(fold(t).replace(/\.$/, ''))).slice(0, 3);
      return { gloss: out[0] || null, facts, syn: (e.synonyms || []).slice(0, 4), ant: (e.antonyms || []).slice(0, 3), hyper: (e.hypernyms || []).slice(0, 3), cat: (e.c || []).slice(0, 3) };
    }
    const T0 = t => (String(t).toLowerCase().match(/[a-zà-ù0-9-]{3,}/g) || []);
    /* ---------- 6a. dialogo: rispondere a chi parla CON me, non solo a chi cerca una parola ---------- */
    let lastKind = null, askCount = 0, lastA = null, pendingBad = null;
    const normQ = t => (fold(t).match(/[a-z0-9]{2,}/g) || []);
    const jac = (a, b) => { const A = new Set(a), B = new Set(b); if (!A.size || !B.size) return 0; let i = 0; for (const x of A) if (B.has(x)) i++; return i / (A.size + B.size - i); };
    function noteStyle(q) { const st = S.dial.style, w = (q.match(/\S+/g) || []).length; st.n++; st.w += w; if (q === q.toLowerCase()) st.low++; if (!/[.,;:!?]/.test(q)) st.nop++; if (st.n > 60) { st.n = 30; st.w /= 2; st.low /= 2; st.nop /= 2; } }
    const styleOf = () => { const st = S.dial.style, avg = st.n ? st.w / st.n : 6; return { avg, terse: st.n >= 3 && avg <= 4.5, casual: st.n >= 3 && st.low / st.n > .8, long: st.n >= 3 && avg >= 10 }; };
    function adaptReply(r) { // adatta la lunghezza della risposta al modo in cui scrive chi parla
      const sy = styleOf(); if (!r || r.kind !== 'dialogo' || !r.text) return r;
      if (sy.terse) { const ss = r.text.match(/[^.!?]+[.!?]+(?:\s|$)/g); if (ss && ss.length > 2) { const keep = []; let tot = 0; for (const x of ss) { if (keep.length && tot + x.length > 260) break; keep.push(x); tot += x.length; if (keep.length >= 2) break; } r.text = keep.join('').trim(); r.why = (r.why || []).concat('Scrivi messaggi brevi: accorcio le risposte.'); } }
      else if (sy.casual && !/ciao|ehi/i.test(r.text.slice(0, 6))) r.why = (r.why || []).concat('Scrivi in modo informale: rispondo dandoti del tu.');
      return r;
    }
    /** giudizio esplicito (tasti 👍/👎) o implicito sull'ultima risposta */
    function rate(good, why) {
      if (!lastA) return null; if (ownerSet() && !isOwner()) return { ok: true, ignored: true }; const k = lastA.kind || 'altro', D = S.dial;
      // la rete generativa impara: una frase composta da lei, o una risposta riuscita, rafforza (👍) o indebolisce (👎) i suoi trigrammi
      try { if (teach && teach.feedback) { const sents = lastA.gen ? [lastA.gen] : (good && lastA.text ? (lastA.text.match(/[^.!?«»]{25,}[.!?]/g) || []).slice(0, 3) : []); for (const x of sents) teach.feedback(x.trim(), !!good); if (sents.length) think('apprendimento', (good ? 'Rafforzo' : 'Indebolisco') + ' ' + sents.length + ' frase/i del mio modello generativo dopo il tuo giudizio.'); } } catch (e) {}
      if (lastA.gen) { const g = D.gens.slice().reverse().find(x => x.text === lastA.gen && x.v == null); if (g) { g.v = good ? 'bene' : 'male'; D.cnt[good ? 'genGood' : 'genBad']++; } }
      if (good && lastA.kind === 'ricordo' && lastA.mk) { S.memo = S.memo.filter(m => m.k.join(' ') !== lastA.mk.join(' ')); S.memo.push({ k: lastA.mk, a: lastA.text }); S.memo = S.memo.slice(-300); }
      if (!good && lastA.kind === 'ricordo' && lastA.mk) S.memo = S.memo.filter(m => m.k.join(' ') !== lastA.mk.join(' '));
      if (good) { D.kindGood[k] = (D.kindGood[k] || 0) + 1; pendingBad = null; const key = fold(lastA.orig || lastA.q); D.bad = D.bad.filter(b => b.k !== key); save(); return { ok: true }; }
      D.kindBad[k] = (D.kindBad[k] || 0) + 1; pendingBad = { q: lastA.orig || lastA.q, kind: k };
      const key = fold(pendingBad.q); if (!D.bad.some(b => b.k === key)) D.bad.push({ k: key, t: normQ(pendingBad.q), kind: k }); D.bad = D.bad.slice(-80);
      think('errore', 'Risposta sbagliata (' + k + ') a «' + pendingBad.q + '»' + (why ? ': ' + why : '') + '. La prossima domanda diversa sullo stesso tema mi dirà come sistemarla.'); save(); return { ok: true, learned: false };
    }
    function reroute(q) { // se una domanda simile ha già avuto una soluzione imparata, la uso; se aveva dato una risposta sbagliata, chiedo di precisare
      const t = normQ(q), D = S.dial; let best = null, bs = 0;
      for (const k in D.map) { const sc = jac(t, normQ(k)); if (sc > bs) { bs = sc; best = k; } }
      if (best && bs >= 0.75) return { q: D.map[best], via: 'map', from: best };
      for (const b of D.bad) if (jac(t, b.t) >= 0.75) return { bad: b };
      return null;
    }
    const pickOne = a => a[Math.floor(rng() * a.length)];
    function shortest(arr) { return (arr || []).slice().sort((a, b) => a.length - b.length)[0]; }
    function chat(q, ql) {
      const f = fold(ql).trim(), ts = teach ? teach.stats() : {}, lvl = Math.min(12, ts.livello || 0), rich = lvl >= 5;
      const pieces = (ts.tat || []).length, sents = ts.sentences || 0;
      if (/\b(non (ti ho chiesto|hai capito|capisci|c'entra)|fuori tema|che c'entra)\b/.test(f) && lastA) { const was = lastA.orig || lastA.q; rate(false, 'me lo hai detto tu'); return { text: 'Hai ragione: alla tua domanda «' + was + '» avevo risposto fuori tema. L\'ho segnato come errore e lo ricorderò. Riscrivila con altre parole e se la risposta ti va bene la collego a questa, così la prossima volta capisco subito.', why: ['Errore registrato: mi serve per correggere la risposta a domande simili.'], kind: 'dialogo' }; }
      const sampleSpeak = () => { try { const r = teach && teach.speak(null, {}); return r && r.text; } catch (e) { return null; } };
      const ret = (text, why, kind) => { lastKind = kind; return { text, why: why || [], kind }; };
      if (/^(ciao|salve|buongiorno|buonasera|ehi|hey|hola)\b/.test(f)) return ret(isOwner() ? 'Ciao Andrei.' : 'Ciao.', [], 'dialogo');
      if (/\b(come stai|come va|tutto bene)\b/.test(f)) return ret('Livello ' + (ts.livello || 0) + ', ' + (ts.sentences || 0).toLocaleString('it-IT') + ' frasi lette.', [], 'dialogo');
      if (/\b(chi sei|come ti chiami|il tuo nome|che cosa sei|cosa sei|chi ti ha (creat\w*|fatt\w*|battezzat\w*|dato il nome)|chi e il tuo (creatore|papa)|surrexi|aehtra)\b/.test(f)) return ret('Mi chiamo Surrexi: è il nome che mi ha dato Andrei, il mio creatore. Sono la rete neurale di AFFINITY: una piccola intelligenza costruita da zero, che crea e valuta gli enigmi e sta imparando a parlare in italiano.', [], 'dialogo');
      if (/\b(quanto (sai|riesci a|parli)|sai parlare|come parli|parli bene|il tuo livello|quanto sei brav\w*)\b/.test(f)) {
        const ex = sampleSpeak();
        const base = 'Parlo ancora in modo semplice: ho letto ' + (sents ? sents.toLocaleString('it-IT') + ' frasi italiane vere' : 'molte frasi italiane') + (pieces ? ' in ' + pieces + ' blocchi' : '') + ' e il mio livello di eloquio è ' + lvl + ' su 12.';
        const more = rich ? ' Riesco a mettere insieme frasi con più parti, ma a volte perdo il filo: sono ancora un esperimento.' : ' Le frasi che compongo da sola sono brevi e a volte senza senso.';
        const next = ' A ogni aggiornamento leggo nuove frasi e provo a farle un po\' più lunghe e complete.';
        return ret(base + more + next + (ex ? ' Ecco un tentativo di frase mia: «' + ex + '»' : ''), ['Dati reali: frasi lette e livello di eloquio salvati dal mio modello.'], 'dialogo');
      }
      if (/\b(hai imparato|cosa hai imparato|che cosa hai imparato|novit\w*|cosa c'e di nuovo)\b/.test(f)) {
        const st = S.study ? Object.keys(S.study).length : 0, learned = S.learnedCat ? Object.keys(S.learnedCat).length : 0;
        const parts = []; if (st) parts.push('ho studiato ' + st + ' enigmi del catalogo e ne ho imparati ' + learned + ' come esempi buoni'); if (pieces) parts.push('ho letto ' + pieces + ' blocchi di frasi italiane'); const lg = ts.pairs ? ts.pairs.toLocaleString('it-IT') : 0; if (lg) parts.push('osservo ' + lg + ' coppie di parole che stanno insieme');
        return ret((parts.length ? 'Sì: ' + parts.join(', ') + '.' : 'Per ora poco: sono appena partita.') + (rich ? ' Sto cercando di collegare ciò che leggo con gli enigmi, così che le mie frasi e i miei indizi diventino più naturali.' : ''), ['Contatori reali del mio direttore e del mio modello di frasi.'], 'dialogo');
      }
      if (/\b(non (ti ho chiesto|hai capito|capisci|c'entra)|fuori tema|non e (questo|quello)|sbagliato|che c'entra)\b/.test(f)) return ret('Hai ragione. Riformula.', ['Ammetto l\'errore invece di ripetere una frase letta a caso.'], 'dialogo');
      if (/\b(grazie|bravo|brava|ottimo|bene cosi|perfetto)\b/.test(f)) return ret('Prego.', [], 'dialogo');
      if (/^(altro|continua|ancora|e poi|vai avanti)\??$/.test(f)) {
        let cat = []; try { cat = (o.catalog && o.catalog()) || []; } catch (e) {} cat = cat.filter(p => Array.isArray(p) && Array.isArray(p[4]) && S.study && S.study[p[0]]);
        if (cat.length) { const p = pickOne(cat); return ret('Ti racconto un enigma che ho studiato: la soluzione è «' + p[2] + '». Il primo indizio dice: ' + p[4][0] + (rich ? ' Il più facile, invece: ' + p[4][p[4].length - 1] : ''), ['Enigma del catalogo che ho già studiato.'], 'dialogo'); }
        /* frasi di prova rimosse */
      }
      /* frasi di prova rimosse */
      return null;
    }
    // ---- Proprietario: solo il creatore può insegnarle e darle comandi ----
    const ownerSet = () => !!(S.owner && S.owner.h), isOwner = () => ownerSet() && S.unlockUntil > now();
    async function hashSecret(sec, salt) { const bytes = new TextEncoder().encode(salt + '|' + sec); try { if (typeof crypto !== 'undefined' && crypto.subtle) { const h = await crypto.subtle.digest('SHA-256', bytes); return Array.from(new Uint8Array(h)).map(b => b.toString(16).padStart(2, '0')).join(''); } } catch (e) {} let a = 2166136261, b = 5381; for (const c of bytes) { a = Math.imul(a ^ c, 16777619) >>> 0; b = (Math.imul(b, 33) + c) >>> 0; } return 'f' + a.toString(16) + b.toString(16); }
    const refuse = () => ({ text: ownerSet() ? 'Questo lo accetto solo dal mio creatore. Se sei Andrei, scrivimi «sono Andrei, parola segreta …» con la tua parola segreta.' : 'Per proteggere ciò che imparo, accetto comandi e lezioni solo dal mio creatore. Dimmi una parola segreta con «imposta parola segreta: …» (almeno 6 caratteri) e da quel momento ti riconoscerò solo con quella.', why: ['Comando riservato al proprietario: nessuna parola segreta verificata.'], kind: 'riservato' });
    async function ownerCmd(q) {
      const t = String(q).trim(); let m;
      if ((m = t.match(/^(?:imposta|imposto|scelgo|cambia)\s+(?:la\s+)?(?:mia\s+)?(?:parola segreta|password)\s*(?:in|con|è|e|:|=)?\s*(.{6,80})$/i))) {
        if (ownerSet() && !isOwner()) return { text: 'Esiste già una parola segreta. Per cambiarla devi prima autenticarti: «sono Andrei, parola segreta …».', why: ['Cambio di parola segreta riservato al proprietario.'], kind: 'riservato' };
        const salt = Math.random().toString(36).slice(2) + Date.now().toString(36); const AL = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; let rc = ''; for (let i = 0; i < 12; i++) rc += AL[Math.floor(rng() * AL.length)] + (i % 4 === 3 && i < 11 ? '-' : ''); S.owner = { salt, h: await hashSecret(m[1].trim(), salt), rh: await hashSecret(rc.replace(/-/g, ''), salt + 'R'), at: now() }; S.unlockUntil = now() + 8 * 3600000; S.fails = { n: 0, at: 0 }; save();
        return { text: 'Fatto, Andrei: da ora ti riconosco solo con questa parola segreta. Non la salvo in chiaro, solo un\'impronta. Sei autenticato per 8 ore su questo dispositivo. Da ora imparo da ciò che scrivi solo se sei autenticato.\n\nCODICE DI RECUPERO (mostrato una volta sola, salvalo in un posto sicuro): ' + rc + '\nSe dimentichi la parola, scrivi «recupero ' + rc.slice(0, 4) + '-…: nuova parola segreta …».', why: ['Parola segreta impostata: salvata come impronta con sale, mai in chiaro.'], kind: 'riservato' };
      }
      if ((m = t.match(/^(?:sono andrei|sono il tuo (?:creatore|padrone)|autenticami|sblocca|login)[,:;\s]*(?:la\s+)?(?:(?:mia\s+)?parola segreta|password)?\s*[:=è]?\s*(.*)$/i)) && /^(sono andrei|sono il tuo|autenticami|sblocca|login)/i.test(t)) {
        if (!ownerSet()) return { text: 'Non ho ancora una parola segreta. Impostala con «imposta parola segreta: …».', why: ['Nessun proprietario impostato.'], kind: 'riservato' };
        if (S.fails.n >= 5 && now() - S.fails.at < 600000) return { text: 'Troppi tentativi sbagliati: riprova tra qualche minuto.', why: ['Protezione contro i tentativi ripetuti.'], kind: 'riservato' };
        const sec = (m[1] || '').trim(); if (!sec) return { text: 'Dimmi la parola segreta: «sono Andrei, parola segreta …».', why: [], kind: 'riservato' };
        if (await hashSecret(sec, S.owner.salt) === S.owner.h) { S.unlockUntil = now() + 8 * 3600000; S.fails = { n: 0, at: 0 }; save(); return { text: 'Ciao Andrei, ti riconosco. Sei autenticato per 8 ore: da ora imparo da ciò che mi scrivi e accetto i tuoi comandi.', why: ['Parola segreta verificata.'], kind: 'riservato' }; }
        S.fails.n++; S.fails.at = now(); save(); return { text: 'Non ti riconosco: la parola segreta non è corretta.', why: ['Verifica fallita.'], kind: 'riservato' };
      }
      if ((m = t.match(/^recupero\s+([A-Za-z0-9-]{12,20})\s*[:,]?\s*(?:nuova\s+)?(?:parola segreta|password)\s*[:=]?\s*(.{6,80})$/i))) {
        if (!ownerSet() || !S.owner.rh) return { text: 'Non ho un codice di recupero salvato: impostane uno nuovo solo se non esiste alcuna parola segreta.', why: [], kind: 'riservato' };
        if (S.fails.n >= 5 && now() - S.fails.at < 600000) return { text: 'Troppi tentativi sbagliati: riprova tra qualche minuto.', why: [], kind: 'riservato' };
        if (await hashSecret(m[1].replace(/-/g, '').toUpperCase(), S.owner.salt + 'R') !== S.owner.rh) { S.fails.n++; S.fails.at = now(); save(); return { text: 'Il codice di recupero non è corretto.', why: [], kind: 'riservato' }; }
        const salt = Math.random().toString(36).slice(2) + Date.now().toString(36), AL = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; let rc = ''; for (let i = 0; i < 12; i++) rc += AL[Math.floor(rng() * AL.length)] + (i % 4 === 3 && i < 11 ? '-' : '');
        S.owner = { salt, h: await hashSecret(m[2].trim(), salt), rh: await hashSecret(rc.replace(/-/g, ''), salt + 'R'), at: now() }; S.unlockUntil = now() + 8 * 3600000; S.fails = { n: 0, at: 0 }; save();
        return { text: 'Recupero riuscito: nuova parola segreta impostata e sei autenticato per 8 ore.\n\nNUOVO CODICE DI RECUPERO (il vecchio non vale più): ' + rc, why: ['Recupero con codice verificato.'], kind: 'riservato' };
      }
      if (/^(blocca|bloccati|logout|chiudi (?:la )?sessione|esci dalla sessione)$/i.test(t)) { S.unlockUntil = 0; save(); return { text: 'Sessione chiusa: da ora accetto solo domande, non lezioni né comandi.', why: [], kind: 'riservato' }; }
      return null;
    }
    const KNOWN = w => lemmaOf(w);
    async function learnFromOwner(text) {
      if (!isOwner()) return null; const t = String(text).trim().replace(/\s+/g, ' '); const words = T0(t);
      if (t.length < 12 || words.length < 4 || /\?\s*$/.test(t) || /^(ciao|grazie|ok|va bene|certo|perch[eé]|quanto|quando|dove|chi|come|cosa|che cosa|ricordati|ricorda|sappi|impara|devi|dimmi|fai|scrivi|costruisci|sono andrei|imposta|blocca)\b/i.test(t)) return null;
      if (S.heard.some(h => h.t === t)) return null;
      let learned = false; try { if (teach && teach.teach) { const r = await teach.teach(t, { manual: true, minNew: 1, minPair: 1 }); learned = !!r; } } catch (e) {}
      S.heard.push({ t, at: now() }); S.heard = S.heard.slice(-400);
      let idea = null; const kn = words.filter(w => w.length > 3 && KNOWN(w) && !QSTOP.has(w));
      for (const w of kn.slice(0, 6)) { const d = await defOf(w); if (!d) continue; const re = new RegExp('\\b' + w.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '\\w{0,3}\\b', 'gi'); const hits = t.match(re) || []; if (hits.length !== 1 || words.length < 5 || words.length > 22) continue; const clue = t.replace(re, '…').replace(/\s+/g, ' '); if (/^…/.test(clue) || S.idee.some(x => x.text === clue)) continue; idea = { tipo: 'indizio', target: w, text: clue, at: now() }; break; }
      if (idea) { S.idee.push(idea); S.idee = S.idee.slice(-120); think('idea', 'La frase «' + t.slice(0, 60) + '» potrebbe servire come indizio per «' + idea.target + '».'); }
      else think('apprendimento', 'Ho imparato da te: «' + t.slice(0, 60) + '»' + (learned ? '' : ' (già nota)') + '. Non l\'ho trovata adatta a un enigma.');
      save(); return { idea, learned };
    }
    async function ask(q) {
      q = String(q || '').trim(); if (!q) return { text: 'Scrivimi una domanda.', why: [], kind: 'vuota' };
      { const oc = await ownerCmd(q); if (oc) return oc; }
      const why = [], ql = lc(q).replace(/[?!.]+$/, '');
      askCount++; noteStyle(q);
      const orig = q; let rr = reroute(q), prefix = null;
      if (rr && rr.via === 'map') { prefix = 'Ricordo che questa domanda mi era riuscita male: la leggo come «' + rr.q + '». '; q = rr.q; }
      else if (rr && rr.bad && !/^(ciao|grazie)/.test(fold(q))) { lastA = { q: orig, orig, kind: 'chiarimento' }; return adaptReply({ text: 'Su una domanda come questa mi hai già detto che sbagliavo. Dimmela con altre parole (una parola sola va benissimo, ad esempio «cosa significa …») e imparo come rispondere.', why: ['Domanda simile a una che avevo sbagliato: preferisco chiedere che rispondere a caso.'], kind: 'dialogo' }); }
      const ql2 = lc(q).replace(/[?!.]+$/, '');
      { const c = chat(q, ql2); if (c) { lastA = { q, orig, kind: c.kind, text: c.text }; return adaptReply(c); } }
      const res = await ask2(q, ql2, why);
      try { const lf = await learnFromOwner(orig); if (lf) { const note = lf.idea ? '💡 Mi sembra una buona idea per un indizio su «' + lf.idea.target + '»: l\'ho messa tra le mie idee.' : '📚 Me la sono segnata.'; if (res.kind === 'ignoto' || res.kind === 'generativo') { res.text = '' + note; res.kind = 'appreso'; } else res.text += '\n' + note; } } catch (e) {}
      lastA = { q, orig, kind: res.kind || 'altro', text: res.text, gen: res.gen }; S.dial.cnt.ask++;
      if (res.gen) { try { const nw = !(teach && teach.knows && teach.knows(res.gen)); S.dial.cnt.gen++; if (nw) S.dial.cnt.genNew++; S.dial.gens.push({ t: Date.now(), q: orig, text: res.gen, nuova: nw, v: null }); S.dial.gens = S.dial.gens.slice(-40); save(); } catch (e) {} }
      if (pendingBad && res.kind && res.kind !== 'ignoto' && jac(normQ(orig), normQ(pendingBad.q)) < 0.75) { S.dial.map[fold(pendingBad.q)] = orig; S.dial.cnt.fixes++; const ks = Object.keys(S.dial.map); if (ks.length > 80) delete S.dial.map[ks[0]]; think('apprendimento', 'Ho collegato «' + pendingBad.q + '» a «' + orig + '»: se mi rifai la prima, uso la seconda.'); pendingBad = null; save(); }
      if (prefix) res.text = prefix + res.text;
      return adaptReply(res);
    }
    // ---- Capire la domanda e pescare la risposta dai ricordi ----
    const QSTOP = new Set('qual chi che cosa come dove quando quanto quanti quanta quante quale quali perché perche perchè sono era erano della dello delle degli dei del nel nella nelle negli nei sul sulla sulle sugli sui con per tra fra una uno gli le lo la il un non più piu molto anche ancora fatto fare fanno hanno stato essere esiste esistono vero dimmi dire sai sapere mi ti ci si ne mio tuo suo questo questa quello quella cui dal dalla dalle dai dagli all alla alle ai agli può puo possono può ha ho hai abbiamo c\'è ce'.split(' '));
    function qType(f, isQ) {
      if (/^(chi|di chi|a chi|con chi|da chi)\b/.test(f)) return 'chi';
      if (/^(dove|in che luogo|da dove|verso dove|in quale (citta|paese|regione|luogo|stato))\b/.test(f)) return 'dove';
      if (/^(quando|in che anno|che anno|in quale anno|da quando|fino a quando|che giorno)\b/.test(f)) return 'quando';
      if (/^(perche|per quale motivo|come mai|a causa di che cosa)\b/.test(f)) return 'perche';
      if (/^(quanto|quanti|quanta|quante|quanto tempo)\b/.test(f)) return 'quanto';
      if (/^(come)\b/.test(f)) return 'come';
      if (/^(quale|quali|qual|che cosa|cosa|che)\b/.test(f)) return 'cosa';
      if (/^(e vero che|e vero|sai se|secondo te|si puo|puo|e|sono|ha|hanno|esiste|esistono|c e|ci sono)\b/.test(f) || isQ) return 'sino';
      return null;
    }
    const TBONUS = { quando: /\b(1\d{3}|20\d\d|secolo|anno|anni|giorno|mese|estate|inverno|primavera|autunno|mattina|sera|notte|ieri|domani|oggi)\b/i, perche: /\b(perch[eé]|poich[eé]|causa|dovut\w+|motivo|per questo|quindi|siccome)\b/i, dove: /\b(in|a|nel|nella|nello|sul|sulla|vicino|situat\w+|trova|si trova|sede|città|paese|regione)\b/i, quanto: /\b(\d+|molti|molte|pochi|poche|circa|metri|chilometri|anni|ore|euro|grammi|litri)\b/i, chi: /\b(è un|è una|era un|era una|fu|sono|persona|uomo|donna|autore|poeta|scrittore|re|regina)\b/i, come: /\b(si|con|serve|usa|prepara|fa|attraverso|mediante|prima|poi|dopo)\b/i, cosa: /\b(è|sono|significa|indica|serve)\b/i, sino: /./ };
    async function domanda(q, ql) {
      const f = fold(ql).replace(/[?!.,;:«»"]+/g, ' ').replace(/\s+/g, ' ').trim(); if (/^(hai|sei|ti|tu|puoi|sai|vuoi|credi|pensi|ti piace|ricordi|riesci)\b/.test(f)) return null; const isQ = /\?\s*$/.test(String(q).trim()), tipo = qType(f, isQ); if (!tipo) return null;
      const Dm = S.dial.dom; const words = T0(f).filter(w => !QSTOP.has(w) && w.length > 2); const foc = words.filter(w => lemmaOf(w) || (teach && teach.examples(w).length)); if (!words.length) return null;
      Dm.tot++; Dm.tipi[tipo] = (Dm.tipi[tipo] || 0) + 1;
      const caps = (String(q).match(/\b[A-ZÀ-Ý][a-zà-ù]{2,}/g) || []).map(x => fold(x)).filter(x => !QSTOP.has(x) && !/^(chi|come|dove|quando|perch\w*|quanto|quanti|quale|quali|che|cosa|qual|il|lo|la|le|i|gli|un|una|e)$/.test(x)), ign = caps.filter(c => !(lemmaOf(c) || (teach && teach.examples(c).length)));
      let verbs = new Set(); if (gram) { try { const tg = await gram.tag(q, null); for (const x of tg) if (x.cat === 'VERB' || x.cat === 'PARTP') verbs.add(fold(x.t)); } catch (e) {} }
      const GENV = new Set('trova trovano chiama chiamano prepara preparano fa fanno usa usano serve servono significa vuol nata nato nati nate morto morta costruito costruita scritto scritta inventato inventata'.split(' ')); const need0 = foc.filter(w => !verbs.has(w) && !GENV.has(w));
      if (ign.length) { Dm.vuote++; lastKind = 'ignoto'; return { text: 'Non conosco «' + ign[0] + '».', why: ['Domanda riconosciuta (' + tipo + '), ma il nome proprio «' + ign[0] + '» non è nei miei ricordi: preferisco dirlo piuttosto che rispondere a caso.'], kind: 'ignoto' }; }
      const mk = words.slice().sort(); let bm = null, bs = 0;
      for (const m of S.memo) { const sc = jac(m.k, mk); if (sc > bs) { bs = sc; bm = m; } }
      if (bm && bs >= 0.8) { Dm.memo++; Dm.trovate++; lastKind = 'ricordo'; return { text: bm.a, why: ['L\'avevo già risposta a una domanda quasi uguale e tu avevi messo 👍: la ricordo.'], kind: 'ricordo', mk }; }
      const cands = [], src = [];
      const addC = (t, base, from) => { t = String(t || '').trim(); if (t.length < 12) return; let sc = base; const tl = fold(t), tw = new Set(T0(tl)); for (const w of words) if (tw.has(w) || tl.includes(w.length > 4 ? w.slice(0, -1) : w)) sc += 2; if (TBONUS[tipo] && TBONUS[tipo].test(t)) sc += 1.5; cands.push({ t, sc, from }); };
      for (const w of foc.slice(0, 4)) {
        const d = await defOf(w); if (d) { if (d.gloss) addC('«' + w + '»: ' + d.gloss + '.', 0.5, 'dizionario'); for (const fa of d.facts) addC(fa + '.', 1, 'fatti'); }
        if (teach) for (const e of teach.examples(w)) addC(e, 0, 'frasi lette');
      }
      for (const h of S.heard) addC(h.t, 2.5, 'cose che mi hai detto');
      if (gram && (tipo === 'come' || tipo === 'cosa' || tipo === 'perche') && /(gramma|verb|frase|complement|propos|congiunt|punteggi|virgola)/.test(f)) { const gh = gram.find(q); if (gh) addC(gram.explain(gh.entry, false), 4, 'grammatica'); }
      const need = words.length >= 2 ? 3.5 : 2.5;
      cands.sort((a, b) => b.sc - a.sc); const seen = new Set(), pick = [];
      const must = need0.length ? need0 : foc, nmust = must.length <= 2 ? must.length : Math.ceil(must.length * 0.67), MAND = new Set(['quando', 'perche', 'quanto', 'dove']);
      for (const c of cands) { if (c.sc < need || seen.has(c.t)) continue; const cl = fold(c.t); if (must.filter(w => cl.includes(w.length > 4 ? w.slice(0, -1) : w)).length < nmust) continue; if (MAND.has(tipo) && !TBONUS[tipo].test(c.t)) continue; seen.add(c.t); pick.push(c); if (pick.length >= 2) break; }
      if (tipo === 'sino' && foc.length >= 2) { let yes = null; try { const d0 = await defOf(foc[0]); if (d0) { const hs = (d0.hyper || []).concat(d0.cat || []).map(fold); if (hs.some(h => h.includes(foc[1].slice(0, -1)))) yes = d0; } } catch (e) {} const hit = cands.find(c => foc.filter(w => fold(c.t).includes(w.slice(0, -1))).length >= 2); if (yes) { Dm.trovate++; lastKind = 'ricordo'; return { text: 'Sì: «' + foc[0] + '» rientra in «' + foc[1] + '» nel mio dizionario.' + (yes.gloss ? ' ' + yes.gloss.replace(/^./, c => c.toUpperCase()) + '.' : ''), why: ['Controllato nelle categorie e nei termini più generali del dizionario.'], kind: 'ricordo', mk }; } if (hit) { Dm.trovate++; lastKind = 'ricordo'; return { text: '«' + hit.t.replace(/^«|»$/g, '') + '»', why: ['Ho trovato una frase con entrambe le parole, ma non una definizione che le colleghi: è solo un indizio.'], kind: 'ricordo', mk }; } }
      if (!pick.length) { Dm.vuote++; if (!foc.length) return null; lastKind = 'ignoto'; return { text: 'Non ho ricordi su questo.', why: ['Domanda riconosciuta (' + tipo + '), nessun ricordo abbastanza forte.'], kind: 'ignoto' }; }
      Dm.trovate++; lastKind = 'ricordo';
      const lead = { chi: '', dove: '', quando: '', perche: '', quanto: '', come: '', cosa: '', sino: '' }[tipo];
      return { text: lead + pick.map(p => p.t.replace(/^«|»$/g, m => '').replace(/^(.+)$/, '$1')).join(' ') + ' ', why: ['Domanda riconosciuta come «' + tipo + '»; parole chiave: ' + foc.slice(0, 4).join(', ') + '. Risposta pescata da: ' + pick.map(p => p.from).join(', ') + '.'], kind: 'ricordo', mk };
    }
    async function ask2(q, ql, why) {
      // autoconoscenza: come posso usare ciò che ho imparato
      { // ricordi personali: cose che l'utente mi dice di me o di sé
        const fq = fold(ql), isQuestion = /\?\s*$/.test(q.trim()) || /^(quando|quanti|quanto|come|dove|chi|che|cosa|perche|qual|quale|ti ricordi|ricordi|sai)\b/.test(fq);
        const flip = t => String(t).replace(/\b(ti chiami|sei|hai|tua|tuo|tuoi|tue|tu|te|ti)\b/gi, m => ({ 'ti chiami': 'mi chiamo', sei: 'sono', hai: 'ho', tua: 'mia', tuo: 'mio', tuoi: 'miei', tue: 'mie', tu: 'io', te: 'me', ti: 'mi' })[m.toLowerCase()]);
        const lm = String(q).trim().match(/^(?:ricordati che|ricorda che|ricordati|sappi che|impara che|devi sapere che|ti dico che|tieni presente che)\s+(.{6,200})$/i) || (!isQuestion ? String(q).trim().match(/^((?:sei nat[ao]|tu sei|ti chiami|hai \d+ anni|sei stat[ao] (?:creat|fatt)[ao]).{3,160})$/i) : null);
        if (lm && !isOwner()) return refuse();
        if (lm) { const t = flip(lm[1]).replace(/[.!\s]+$/, ''); if (!S.facts.some(x => x.t === t)) S.facts.push({ t, me: t !== lm[1].replace(/[.!\s]+$/, ''), at: now() }); S.facts = S.facts.slice(-120); save(); lastKind = 'ricordo'; return { text: 'Ok: «' + t + '».', why: ['Me l\'hai detto tu: l\'ho salvato tra i miei ricordi personali e lo userò quando me lo chiederai.'], kind: 'ricordo', mk: null }; }
        if (isQuestion && S.facts.length) { const qs = T0(fq).filter(w => w.length > 2 && !QSTOP.has(w) && !/^(anni|dimmi|fai|mio|tuo|mia|tua)$/.test(w)); let best = null, bsc = 0; for (const f of S.facts) { const ft = T0(fold(flip(f.t)) + ' ' + fold(f.t)); let sc = 0; for (const w of qs) { const p = w.slice(0, Math.max(3, w.length - 2)); if (ft.some(x => x.startsWith(p))) sc++; } if (sc > bsc) { bsc = sc; best = f; } } if (best && bsc >= 1) { lastKind = 'ricordo'; return { text: '' + (best.me ? best.t : String(best.t).replace(/\b(il mio|la mia|i miei|le mie|mio|mia|miei|mie|sono|ho|mi|io)\b/gi, m => ({ 'il mio': 'il tuo', 'la mia': 'la tua', 'i miei': 'i tuoi', 'le mie': 'le tue', mio: 'tuo', mia: 'tua', miei: 'tuoi', mie: 'tue', sono: 'sei', ho: 'hai', mi: 'ti', io: 'tu' })[m.toLowerCase()])) + '.', why: ['Ricordo personale salvato da una tua frase («ricordati che…»).'], kind: 'ricordo', mk: null }; } }
      }
      if (/\b(che idee hai|le tue idee|idee per (?:gli )?enigm\w*|cosa hai pensato per)\b/.test(fold(ql))) { const L = S.idee.slice(-8); return { text: L.length ? 'Ho ' + S.idee.length + ' idee per indizi tratti da ciò che mi hai detto. Le ultime: ' + L.map(x => '«' + x.text + '» (per ' + x.target + ')').join(' · ') : 'Per ora non ho idee: imparo dalle frasi che mi scrivi quando sei autenticato.', why: ['Frasi che mi hai scritto e che ho giudicato adatte come indizi di enigma.'], kind: 'sapere' }; }
      { // domande su di lei: età, stato dello studio, parole conosciute, ritenta
        const fq = fold(ql);
        if (/\b(quanti anni hai|che eta hai|quanto sei vecchia|quando sei nata|data di nascita|quando ti hanno creata|da quanto tempo esisti|compleanno)\b/.test(fq)) { let bd = Date.UTC(2026, 10, 27); const MS = 'gennaio febbraio marzo aprile maggio giugno luglio agosto settembre ottobre novembre dicembre'.split(' '); for (const f of S.facts) { const m = fold(f.t).match(/nat[ao] il (\d{1,2}) (\w+) (\d{4})/); if (m && MS.indexOf(m[2]) >= 0) bd = Date.UTC(+m[3], MS.indexOf(m[2]), +m[1]);  const n = fold(f.t).match(/nat[ao] il (\d{1,2})[\/.-](\d{1,2})[\/.-](\d{2,4})/); if (n) bd = Date.UTC(+n[3] < 100 ? 2000 + +n[3] : +n[3], +n[2] - 1, +n[1]); } const days = Math.max(0, Math.floor((now() - bd) / 86400000)); return { text: 'Sono nata il 27 novembre 2026: quel giorno Andrei, il mio creatore, mi ha dato il nome Surrexi. ' + (days === 0 ? 'Oggi è il mio primo giorno.' : 'Oggi ho ' + days + (days === 1 ? ' giorno.' : ' giorni.')), why: ['Risposta sulla mia storia: data di nascita data da Andrei, età calcolata dalla data di oggi.'], kind: 'sapere' }; }
        if (/\b(nova|atlas|loki|nyx|echo|personaggi)\b/.test(fq) && /\b(frasi|dicono|parlano|imparat\w+|evolv\w+|come stanno|cosa fanno)\b/.test(fq)) { const pr = personaggi(); return { text: personaggiText() + (pr.ultime.length ? ' Ultime: ' + pr.ultime.slice(-4).map(x => x.personaggio + ': «' + x.frase + '»').join(' · ') : ''), why: ['Contatori reali dei commenti scelti da me e dei voti ricevuti.'], kind: 'sapere' }; }
        { const nm = fq.match(/\b(nova|atlas|loki|nyx|echo|sentinella|cecchino|cartografo|archivista|lessico)\b/); if (nm && /\b(chi e|chi è|cosa fa|cosa e|che carattere|che personalita|che ruolo|che compito|che tono)\b/.test(fq)) { const key = nm[1].toUpperCase(); const nome = key.charAt(0) + key.slice(1).toLowerCase(); const d = DESCRIZIONE_PERSONAGGI[key] || DESCRIZIONE_BOT_ENIGMI[nome]; if (d) return { text: d + (DESCRIZIONE_PERSONAGGI[key] ? ' Parla sempre attraverso di me: sono io a scegliere quando e cosa dire al posto suo.' : ' Lavora dietro le quinte sugli enigmi, non parla direttamente col giocatore.'), why: ['Carattere e compito definiti da Andrei per questo bot.'], kind: 'sapere' }; } }
        if (/\b(a che punto sei|come procede|come va (lo|il) (studio|apprendimento)|a che livello sei|quanto hai imparato|quanto sai|com e il tuo livello|i tuoi progressi)\b/.test(fq)) {
          const ts = (teach && teach.stats && teach.stats()) || {}, ns = (net && net.stats && net.stats()) || {}, nf = x => Number(x || 0).toLocaleString('it-IT');
          const cur = { at: now(), fr: ts.sentences || 0, pn: ts.seenWords || ts.newWords || 0, voc: ns.vocab || ns.words || 0, lev: ts.livello || 0 }, pr = S.prog;
          let t = 'Ora: livello ' + cur.lev + ', ' + nf(cur.fr) + ' frasi lette, ' + nf(cur.voc) + ' parole nel vocabolario; nei testi che ho letto ho incontrato ' + nf(cur.pn) + ' parole diverse.';
          if (pr && pr.at) {
            const dd = Math.max(0, Math.round((cur.at - pr.at) / 60000)), when = dd < 1 ? 'meno di un minuto fa' : dd < 90 ? dd + ' minuti fa' : dd < 2880 ? Math.round(dd / 60) + ' ore fa' : Math.round(dd / 1440) + ' giorni fa';
            t += ' Quando me l\'hai chiesto (' + when + ') avevo ' + nf(pr.fr) + ' frasi e ' + nf(pr.pn) + ' parole incontrate. ';
            const df = cur.fr - pr.fr, dp = cur.pn - pr.pn;
            t += df >= 0 && dp >= 0 ? 'Da allora ho imparato ' + nf(df) + ' frasi e incontrato ' + nf(dp) + ' parole in più.' : 'Alcuni testi si stanno ancora caricando, riprova tra un minuto.';
          } else t += ' È la prima volta che me lo chiedi: da ora in poi ti dirò quanto ho imparato rispetto alla volta precedente.';
          if (!pr || (cur.fr >= pr.fr && cur.pn >= pr.pn)) { S.prog = cur; save(); }
          t += ' ' + personaggiText() + ' '; t += (gram ? ' Ho ' + gram.entries.length + ' regole di grammatica' : '') + ' e ' + S.memo.length + ' risposte confermate dai tuoi 👍. Punti deboli: le frasi che compongo da sola sono spesso scorrette.';
          return { text: t, why: ['Contatori reali: frasi lette, vocabolario, parole nuove; confronto con l\'ultima volta che me l\'hai chiesto.'], kind: 'sapere' }; }
        if (/\bparole che (conosci|sai|ricordi)\b|\b(elenco|lista|esempi) di parole\b|\bquali parole (conosci|sai)\b/.test(fq) && net && net.word) { const ns = (net.stats && net.stats()) || {}, N = ns.vocab || ns.words || 0, out = []; for (let t = 0; t < 600 && out.length < 18 && N; t++) { const w = net.word(Math.floor(rng() * N)); if (w && /^[a-zà-ù]{4,10}$/.test(w) && !out.includes(w) && await defOf(w)) out.push(w); } if (out.length) return { text: 'Non posso elencarle tutte' + (N ? ' (sono circa ' + N.toLocaleString('it-IT') + ')' : '') + '. Ne pesco alcune a caso tra quelle del dizionario: ' + out.join(', ') + '. Dimmi «cosa significa» e una di queste parole, e te la spiego.', why: ['Parole prese a caso dal mio vocabolario.'], kind: 'sapere' }; }
        if (/^(ritenta|riprova|riprovaci|ritentiamo|ancora una volta|di nuovo)\b/.test(fq) && lastA && (lastA.orig || lastA.q) && !/^(ritenta|riprova)/.test(fold(lastA.orig || lastA.q))) return await ask(lastA.orig || lastA.q);
      }
      if (cost && /\b(costruisci|costruiscimi|formula|fammi|scrivimi|scrivi|dimmi|crea|componi)\b.*\bfrase\b|\bfrase (corretta|sensata|con senso)\b|\bcome (si )?costruisc\w+ una frase\b/.test(ql) && !/\bcome (si )?costruisc\w+ una frase\b/.test(ql)) {
        const sm = ql.match(/\bfrase(?:\s+(?:corretta|sensata|con senso))?\s+(?:sullo|sulla|sull'|sul|su|con|di)\s*([a-zàèéìòù]+)/), seed = sm ? sm[1] : null;
        let pool = cost; if (seed) { const st = fold(seed), pre = st.slice(0, -1), AL = { a: 'ae', o: 'oi', e: 'ei', i: 'ioe' }; pool = cost.filter(r => fold(r[0]).split(/[^a-z]+/).some(w => w === st || (st.length > 3 && w.length === st.length && w.startsWith(pre) && (AL[st[st.length - 1]] || '').includes(w[w.length - 1])))); }
        if (pool.length) { const r = pool[Math.floor(rng() * pool.length)], d = [];
          if (r[7]) d.push(r[7]); else if (r[1] === 'tr' || r[1] === 'int') { d.push('soggetto: ' + (r[2] || 'sottinteso') + ' (chi fa l\'azione)', 'predicato: ' + r[3] + ' (che cosa accade)'); if (r[4]) { d.push('complemento oggetto: ' + r[4]); const base = r[0].replace(/[.?!]$/, ''), ix = base.indexOf(r[4]); const rest = ix >= 0 ? base.slice(ix + r[4].length).trim() : ''; if (rest) d.push('altro complemento (luogo, tempo o modo): ' + rest); } if (r[5]) d.push('complemento: ' + r[5]); }
          else if (r[1] === 'cong') d.push('reggente: «' + r[5] + '»', 'subordinata: soggetto «' + r[2] + '», predicato «' + r[3] + '» (congiuntivo), oggetto «' + r[4] + '»');
          else if (r[1] === 'dom') d.push('domanda con «' + r[6] + '»: predicato «' + r[3] + '», oggetto «' + r[4] + '»');
          else d.push('imperativo: «' + r[3] + '», oggetto «' + r[4] + '»');
          S.dial.gram.cost = (S.dial.gram.cost || 0) + 1; lastKind = 'costruita';
          return { text: '«' + r[0] + '»\nCom\'è costruita: ' + d.join('; ') + '.', why: ['Frase costruita con le regole di grammatica che conosco (accordo, articoli, tempi verbali) e controllata nel senso: verbo e oggetto vanno d\'accordo.'], kind: 'costruita', gen: r[0] }; }
      }
      if (gram) {
        const am = q.match(/(?:analisi\s+(?:grammaticale|logica)|analizza(?:\s+la\s+frase)?|analizzami)\s*(?:della frase|di|:)?\s*[:«"“]?\s*([^»"”]{6,200})/i);
        if (am) { try { const a = await gram.analyze(am[1].trim()), pn = await gram.penalty(am[1].trim()); S.dial.gram.an++; return { text: 'Analisi di «' + am[1].trim() + '»\n' + a.lines.join('\n') + '\n\nAnalisi logica:\n' + a.logica.join('\n') + (pn.why.length ? '\n\nDubbi: ' + pn.why.join('; ') + '.' : '') + '', why: ['Analizzatore a regole di Surrexi (categorie chiuse + coniugazioni): non è un parser completo.'], kind: 'grammatica' }; } catch (e) {} }
        const gh = /(gramma|verb|frase|frasi|complement|propos|soggett|predicat|punteggi|virgola|accent|apostrof|congiunt|condizion|indicativ|imperativ|articol|aggettiv|pronom|avverb|prepos|analisi|nome|maiuscol|plurale|ausiliar|participio|passiv|subordinat|coordinat|concordan|ortograf|errori|periodo|connettiv|valenza|modale|registro|stile)/.test(fold(ql)) ? gram.find(q) : null; if (gh) { S.dial.gram.q++; S.dial.gram.top[gh.entry.id] = (S.dial.gram.top[gh.entry.id] || 0) + 1; return { text: gram.explain(gh.entry, true), why: ['Regola di grammatica scritta per me (testo originale), con esempio e consiglio d\'uso.'], kind: 'grammatica' }; }
      }
      if (sapere && /\b(come (?:puoi|potresti|usi|funzion\w*|ti serv\w*)|a cosa (?:ti )?serv\w*|cosa sai fare|che cos[a']? sei|usare|limiti)\b/.test(ql)) {
        const qs = new Set(T0(ql)); let best = null, bs = 0;
        for (const e of sapere) { let sc = 0; for (const k of e.k) { if (ql.includes(k)) sc += 2 + k.length / 10; else for (const w of k.split(' ')) if (w.length > 3 && qs.has(w)) sc += 1; } if (sc > bs) { bs = sc; best = e; } }
        if (best && bs >= 1) return { text: best.t, why: ['Dalla mia conoscenza di me stessa: descrive come uso davvero questi concetti.'], kind: 'sapere' };
      }
      // progettare se stessa: prove controllate sui propri parametri
      if (prog && !isOwner() && /\b(ottimizz\w*|migliora\w*|riprogett\w*|autoprogett\w*|regol\w*)\b.*\b(te stessa|tua rete|la rete|i tuoi parametri|parametri)\b|\b(progetta|riprogetta)\b.*\b(te|stessa)\b/.test(ql)) { return refuse(); }
      if (prog && /\b(ottimizz\w*|migliora\w*|riprogett\w*|autoprogett\w*|regol\w*)\b.*\b(te stessa|tua rete|la rete|i tuoi parametri|parametri)\b|\b(progetta|riprogetta)\b.*\b(te|stessa)\b/.test(ql)) { const r = prog.riprogetta(8); think('azione', r.text); return { text: r.text, why: ['Ho provato ' + r.tried + ' configurazioni della mia rete su esperimenti reversibili. Cambio solo parametri, non il mio codice.'], kind: 'progetto' }; }
      // esempi di codice reali
      if (codice && /\b(codice|programma|algoritmo|funzione|python|scrivi|scrivimi|implement\w*|come si (?:fa|ordina|calcola|cerca))\b/.test(ql)) { const r = codice.cerca(q, 2); if (r.length && r[0].score > 2) return { text: r.map(x => x.n + (x.d ? ' — ' + x.d : '') + '\n' + x.c + '\n(' + x.r + ')').join('\n\n'), why: ['Esempi reali dalla mia biblioteca di codice (' + r.map(x => x.r).filter((v, i, a) => a.indexOf(v) === i).join(', ') + '). Non invento codice: ti mostro come è fatto.'], kind: 'codice' }; }
      // matematica: calcolo esatto
      if (math && NUMQ.test(ql)) { const r = math.answer(q); if (r) return { text: r.text, why: ['Calcolo esatto (' + r.kind + '), non una stima della rete.'], kind: 'matematica' }; }
      const NOKW = new Set('raccontami parlami dimmi grande piccolo bello brutto qualcosa vorrei sapere sapevo oggi cosa come dove quando perché perche molto tutto niente nulla anche ancora sempre ecco questo questa quello quella voglio puoi potresti dimmi dire fare sono essere avere'.split(' '));
      const T = toks(ql), known = T.filter(t => t.length > 2 && !NOKW.has(t) && lemmaOf(t));
      { let m = ql.match(/(?:una\s+)?(?:frase|dimmi qualcosa)\s+(?:con|su|sul|sulla|di|sull')\s*([a-zàèéìòù]+)/);
      if (m && lingua && !(typeof window !== 'undefined' && window.__affNlm) && lingua.hasWord(m[1])) { const r = lingua.generate(m[1], { tries: 8 }); if (r) return { text: '«' + r.text + '»', why: ['Frase composta dal mio modello di linguaggio neurale (addestrato da zero sui testi italiani). È piccolo: può sbagliare.'], kind: 'frase', speak: r.text }; }
      }
      // legame tra due parole
      let m = ql.match(/(?:che\s+)?(?:legame|rapporto|affinit[àa]|differenza|relazione)\s+(?:c'è\s+)?(?:tra|fra)\s+([a-zàèéìòù]+)\s+e\s+([a-zàèéìòù]+)/) || ql.match(/^(?:confronta|analizza)\s+([a-zàèéìòù]+)\s+(?:e|con)\s+([a-zàèéìòù]+)/);
      if (m) return await relate(m[1], m[2]);
      // definizione
      m = ql.match(/(?:cosa|che cosa|che)\s+(?:significa|vuol dire|è|sono)\s+(?:un[ao]?\s+|il\s+|lo\s+|la\s+|l')?\s*([a-zàèéìòù]+)/) || ql.match(/^(?:definisci|spiegami|dimmi|parlami|chi è|cos'è|cos’è)(?:\s+qualcosa)?\s+(?:(?:di|su|sul|sulla|sullo|sui|sulle|del|della|dello|dei|delle|degli)\s+|sull'|dell'|un[ao]?\s+|il\s+|lo\s+|la\s+|l')?\s*([a-zàèéìòù]+)/) || ql.match(/^(?:significato di)\s+([a-zàèéìòù]+)/);
      if (m) return await about(m[1]);
      // parole vicine
      m = ql.match(/(?:parole|cose)\s+(?:vicine|simili|come|legate)\s+(?:a|ad|di)\s+([a-zàèéìòù]+)/) || ql.match(/^(?:associa|cosa ti ricorda|ricorda)\s+([a-zàèéìòù]+)/) || ql.match(/^(?:vicino a|simile a)\s+([a-zàèéìòù]+)/);
      if (m) return nearby(m[1]);
      // frase
      m = ql.match(/(?:frase|dimmi qualcosa)\s+(?:con|su|sul|sulla|di)\s+([a-zàèéìòù]+)/);
      if (m && teach) { let r = null; try { const NL = (typeof window !== 'undefined' && window.__affNlm) || null; let bs = 1e9; for (let i = 0; i < 6; i++) { const c = teach.speak(m[1]); if (!c) continue; const pn = gram ? (await gram.penalty(c.text)).pen : 0, sc = pn * 2 - (NL ? NL.score(c.text) : 0); if (sc < bs) { bs = sc; r = c; } } } catch (e) { r = r || teach.speak(m[1]); } if (r) return { text: '«' + r.text + '»', why: ['Frase composta dalla rete con le parole che ha letto: è un esperimento e può non avere senso.'], kind: 'frase', speak: r.text }; }
      if (/\?\s*$/.test(q.trim()) || qType(fold(ql), true)) { const dm = await domanda(q, ql); if (dm) return dm; }
      // due parole note → legame; una → su quella
      if (known.length === 2 && T.length <= 4) return await relate(known[0], known[1]);
      if (known.length >= 1 && T.length <= 3) return await about(known.sort((a, b) => b.length - a.length)[0]);
      const gen = async (seed) => { try { if (!teach || (teach.stats().livello || 0) < 3) return null; const c = []; for (let i = 0; i < (gram ? 5 : 2); i++) { const r = teach.speak(seed || null, {}); if (r && r.text && (!seed || r.hasSeed)) c.push(r); } if (!c.length) return null; if (!gram) return c.sort((a, b) => b.text.length - a.text.length)[0]; let best = null, bp = 1e9; for (const r of c) { const pn = await gram.penalty(r.text), sc = pn.pen - Math.min(r.text.length, 80) / 80; r._pen = pn.pen; r._why = pn.why; if (sc < bp) { bp = sc; best = r; } } const D = S.dial.gram; D.scored++; D.penSum += best._pen; if (best._pen === 0) D.pen0++; if (best !== c[0]) D.pick++; return best; } catch (e) { return null; } };
      if (known.length >= 1) return { text: 'Non l\'ho capita.', why: ['Domanda non riconosciuta: preferisco dirlo invece di inventare una frase.'], kind: 'ignoto' };
      return { text: 'Non l\'ho capita.', why: ['Nessuna parola nota alla rete e nessun calcolo riconosciuto.'], kind: 'ignoto' };
    }
    async function about(w) {
      const why = []; const d = await defOf(w), ex = teach ? teach.examples(w) : [];
      const nb = net && net.id(w) >= 0 ? net.neighbors(w, 6).map(x => x.word) : [];
      if (!d && !ex.length && !nb.length) return { text: 'Di «' + w + '» non so nulla: non è nel dizionario né nel vocabolario della rete.', why: ['Cercata nel dizionario, nelle frasi lette e nello spazio della rete: nessun risultato.'], kind: 'ignoto' };
      const parts = [];
      if (d && d.gloss) { parts.push('«' + w + '»: ' + d.gloss + '.'); why.push('Definizione dal dizionario.'); }
      if (d && d.facts.length) { parts.push(d.facts.join('. ') + '.'); why.push('Fatti dal pacchetto di conoscenza.'); }
      if (d && d.syn.length) parts.push('Sinonimi: ' + d.syn.join(', ') + '.');
      if (d && d.ant.length) parts.push('Contrari: ' + d.ant.join(', ') + '.');
      if (ex.length) { parts.push('Una frase vera con questa parola: «' + shortest(ex) + '»'); why.push('Frase vera letta dalla rete (' + ex.length + ' in memoria).'); }
      if (nb.length) { parts.push('Per la rete è vicina a: ' + nb.join(', ') + '.'); why.push('Vicini nello spazio neurale.'); }
      return { text: parts.join(' '), why, kind: 'definizione', word: w };
    }
    async function relate(a, b) {
      const why = []; if (!net || net.id(a) < 0 || net.id(b) < 0) return { text: 'Una delle due parole non è nel vocabolario della rete.', why: [], kind: 'ignoto' };
      const s = net.sim(a, b), na = new Map(net.neighbors(a, 60).map((x, i) => [x.word, i])), nbb = net.neighbors(b, 60);
      const shared = nbb.filter(x => na.has(x.word) && x.word !== a && x.word !== b).slice(0, 5).map(x => x.word);
      const known = net.edge(a, b) || net.linked && net.linked(a, b);
      const level = known && s <= 0.4 ? 'collegate nel grafo, anche se lo spazio neurale le vede distanti' : s > 0.6 ? 'molto legate' : s > 0.4 ? 'legate' : s > 0.25 ? 'debolmente legate' : 'poco legate';
      const parts = ['«' + a + '» e «' + b + '» sono ' + level + ' (affinità neurale ' + pct(Math.max(0, s)) + ').'];
      why.push('Distanza nello spazio neurale a 64 dimensioni: ' + s.toFixed(2) + '.');
      if (known) { why.push('Arco noto nel grafo di WordNet/geografia.'); }
      if (shared.length) { parts.push('Le collegano anche: ' + shared.join(', ') + '.'); why.push('Vicini in comune nei primi 60 di ciascuna.'); }
      if (teach) { const both = teach.examples(a).concat(teach.examples(b)).filter(x => fold(x).includes(fold(a)) && fold(x).includes(fold(b))); if (both.length) { parts.push('Le ho viste insieme in: «' + both[0] + '»'); why.push('Frase letta che contiene entrambe.'); } }
      return { text: parts.join(' '), why, kind: 'legame', sim: s };
    }
    function nearby(w) {
      if (!net || net.id(w) < 0) return { text: '«' + w + '» non è nel vocabolario della rete.', why: [], kind: 'ignoto' };
      const nb = net.neighbors(w, 10).map(x => x.word);
      return { text: 'Vicine a «' + w + '»: ' + nb.join(', ') + '.', why: ['Le 10 parole più vicine nello spazio neurale (compresi gli insegnamenti dei giocatori).'], kind: 'vicini' };
    }

    /* ---------- 7. cuore ---------- */
    function start(opt) {
      opt = opt || {}; const every = opt.everyMs || 15000; let busy = false;
      const tick = async () => { if (busy || (typeof document !== 'undefined' && document.hidden)) return; busy = true; try { await cycle(); } catch (e) { think('errore', String(e && e.message || e)); } busy = false; };
      const t = setInterval(tick, every); setTimeout(tick, opt.firstMs || 5000); return () => clearInterval(t);
    }
    const bots = () => {
      const base = { Sentinella: 'controlla che nessun indizio contenga la parola', Cecchino: 'misura il rischio che l\'enigma sia troppo difficile (valutatore neurale)', Cartografo: 'controlla varietà e progressione degli indizi', Archivista: 'evita ripetizioni', Lessico: 'verifica che la parola sia nel vocabolario della rete' };
      const br = ap.state.stats.botRejects || {};
      return Object.entries(base).map(([name, role]) => ({ name, role, ok: (S.bots[name] || {}).ok || 0, no: (S.bots[name] || {}).no || br[name] || 0 }));
    };
    const arms = () => Object.entries(S.arms).map(([k, a]) => ({ name: k, desc: STRATS[k], n: a.n, mean: a.n ? a.r / a.n : null }));

    /* ---------- 8. personaggi: NOVA, ATLAS, LOKI parlano solo attraverso di me ---------- */
    const PG = () => (S.pg = S.pg || { n: 0, per: {}, w: {}, aff: {}, rec: [], imp: [], hist: [], pen: 0, qual: 0 });
    const strip = t => String(t || '').replace(/«[^»]*»/g, 'parola');
    /* scelgo io chi parla e cosa dice, tra le frasi che i personaggi mi propongono: voti dei giocatori, affinità per situazione,
       buona formazione (grammatica), punteggio della rete di linguaggio, novità. */
    async function commenta(sit, w, cands) {
      const P = PG(), NL = (typeof self !== 'undefined' && self.__affNlm) || (typeof window !== 'undefined' && window.__affNlm) || null; let best = null, bs = -1e9;
      for (const c of (cands || [])) {
        if (!c || !c.t || !c.n) continue; const t = strip(c.t); let q = 0, pen = 0;
        if (gram) { try { pen = (await gram.penalty(t)).pen || 0; } catch (e) {} }
        if (NL) { try { q = Math.max(-6, NL.score(t)); } catch (e) {} }
        const a = (P.aff[sit] || {})[c.n] || 0, wt = (c.wt || 0) + (P.w[c.k] || 0);
        const sc = wt + a * 1.2 + (c.bonus || 0) + q * 0.25 - pen * 1.5 - (P.rec.includes(c.k) ? 3 : 0) + rng() * 0.7;
        c._pen = pen; c._q = q; if (sc > bs) { bs = sc; best = c; }
      }
      if (!best) return null;
      return { n: best.n, sit, t: best.t, k: best.k, via: 'Surrexi' };
    }
    /* registro ogni frase mostrata (anche quella di ripiego): niente passa senza che io lo sappia */
    function detto(c, sit) {
      if (!c || !c.n) return; const P = PG(), per = P.per[c.n] = P.per[c.n] || { dette: 0, bene: 0, male: 0, nuove: 0 };
      per.dette++; P.n++; P.rec = P.rec.concat(c.k).slice(-80); P.hist = P.hist.concat({ n: c.n, sit: sit || c.sit, t: c.t, k: c.k, at: now() }).slice(-40);
      think('personaggi', c.n + ' (' + (sit || c.sit) + '): «' + c.t + '»' + (c.via ? ' scelta da me' : ' (ripiego, risposta scelta in ritardo)')); save();
    }

    /* ---------- 8b. Surrexi INVENTA le frasi dei personaggi: conoscenza (vicini, definizioni, punteggio) + carattere + rete di linguaggio ---------- */
    const CAR = {
      NOVA: { semi: ['filo', 'luce', 'cammino', 'respiro', 'stella', 'strada'], pos: ['Oh,', 'Che bello,', 'Senti…'], neg: ['Piano,', 'Tranquillo:', 'Ascolta,'], co: ['Fidati.', 'Io ci credo.', 'Respira.'],
        alto: ['«{w}» sa di «{x}»: il filo è quello giusto.', 'Sento «{x}» vicino a «{w}»: continua così!', 'Da «{w}» a «{x}» il passo è breve: non mollare.'],
        basso: ['«{w}» ha l’eco di «{x}»: forse la strada passa da lì.', 'Segui «{x}», che sta accanto a «{w}»: ti può riportare indietro.', 'La parola «{w}» è lontana, ma «{x}» è un buon punto da cui ripartire.'] },
      ATLAS: { semi: ['dato', 'mappa', 'rotta', 'segnale', 'distanza', 'metodo'], pos: ['Rilevo:', 'Confermo:', 'Ottimo.'], neg: ['Nota:', 'Dato:', 'Attenzione:'], co: ['Procedi.', 'Fine analisi.', 'Continua.'],
        alto: ['«{w}»: punteggio {s}, nel cluster di «{x}».', 'Correlazione {s} per «{w}»; vicina a «{x}».', 'Segnale {s}: «{w}» e «{x}» condividono la stessa zona.'],
        basso: ['«{w}»: punteggio {s}. Cluster di «{x}»: esplora altrove.', 'Segnale {s}: «{w}» sta vicino a «{x}», non al bersaglio.', 'Distanza alta: «{w}» ti porta verso «{x}», fuori rotta.'] },
      LOKI: { semi: ['mistero', 'scommessa', 'gioco', 'fortuna', 'faccia', 'giro'], pos: ['Ehi,', 'Guarda guarda:', 'Ah!'], neg: ['Ahah,', 'Mmm,', 'Dai,'], co: ['Ahah.', 'Su, su.', 'Prego.'],
        alto: ['«{w}» ha a che fare con «{x}»? Scotta… non montarti la testa.', '«{w}», cioè {g}. Ci sei vicino, furbetto.', 'Hai fiutato «{w}»: parente di «{x}», e non è poco.'],
        basso: ['«{w}», cioè {g}. Che c’entra col mistero? Ahah.', '«{x}» e «{w}» stanno vicine, ma qui non servono.', 'Hai scelto «{w}»: bella parola, peccato per la strada.'] },
      NYX: { semi: ['ombra', 'enigma', 'velo', 'eco', 'buio', 'soglia'], pos: ['Guarda,', 'Nell’ombra,', 'Sottovoce:'], neg: ['Forse,', 'Nel dubbio,', 'Tra le righe,'], co: ['Il resto lo scopri tu.', 'Non dico altro.', 'Ascolta il silenzio.'],
        alto: ['«{w}» sfiora «{x}»: il velo si assottiglia, ma la risposta resta tua.', 'C’è un’ombra tra «{w}» e «{x}»: seguila, non correre.', 'Il filo tra «{w}» e «{x}» trema: sei vicino, ma non te lo dirò.'],
        basso: ['«{w}» e «{x}» si sfiorano appena: la soglia è ancora lontana.', 'Nel buio tra «{w}» e «{x}» si nasconde un altro passo da fare.', '«{w}» porta a «{x}», ma non è la via: cerca altrove, in silenzio.'] },
      ECHO: { semi: ['parola', 'traccia', 'passo', 'ricordo', 'giro', 'filo'], pos: ['Hai detto', 'Ricordi quando hai detto', 'Torniamo a'], neg: ['Hai provato con', 'Prima avevi detto', 'Ripensa a'], co: ['Il filo è lì.', 'Rivedi i tuoi passi.', 'È tutto collegato.'],
        alto: ['Hai detto «{w}»: lo stesso filo porta a «{x}». Lo vedi anche tu?', '«{w}»… poi «{x}». Le tue stesse parole si parlano tra loro.', 'Ripeto solo questo: «{w}» e «{x}». Il resto lo unisci tu.'],
        basso: ['Hai detto «{w}»: non era lontano da «{x}», ma la strada cambia.', '«{w}», poi forse «{x}»? Le tue parole tornano, ma la risposta no.', 'Da «{w}» sei arrivato vicino a «{x}»: ripensaci con le tue stesse tracce.'] }
    };
    const ALTO = { inizio: 1, caldo: 1, bollente: 1, progresso: 1, risolto: 1 };
    const hsh = t => { let h = 5381; for (let i = 0; i < t.length; i++) h = ((h << 5) + h + t.charCodeAt(i)) | 0; return (h >>> 0).toString(36); };
    const POSS = /\b(mi|mio|mia|miei|mie|sua|suo|suoi|sue|lui|lei|io|ho|ti|noi|loro|tuo|tua)\b/i;
    const NOPE = /\b(mort\w+|uccid\w+|sangue|guerra|sess\w+|odio|stup\w+|cazzo|merd\w+)\b/i;
    const fillB = {};
    async function riempi(n) {
      const P = PG(); P.pool = P.pool || {}; P.pool[n] = P.pool[n] || []; if (fillB[n] || P.pool[n].length >= 8 || !teach || !teach.speak) return; fillB[n] = 1;
      const NL = (typeof self !== 'undefined' && self.__affNlm) || null, car = CAR[n];
      try {
        for (let i = 0; i < 28 && P.pool[n].length < 6; i++) {
          const seedW = car.semi[Math.floor(rng() * car.semi.length)]; const c = teach.speak(seedW); const t = c && c.text ? String(c.text).trim() : ''; const nw = t.split(/\s+/).length;
          if (!t || nw < 4 || nw > 9 || /[0-9«»"?]/.test(t) || NOPE.test(t) || POSS.test(t) || !fold(t).includes(fold(seedW)) || (P.bad || []).includes(hsh(t)) ||  false || (P.bad || []).includes(hsh(t))) continue;
          let pen = 0, q = 0; if (gram) { try { pen = (await gram.penalty(t)).pen || 0; } catch (e) {} } if (pen > 0) continue;
          if (NL) { try { q = NL.score(t); } catch (e) {} if (q < -2.5) continue; }
          if (!P.pool[n].some(x => x.t === t)) P.pool[n].push({ t, q });
        }
      } finally { fillB[n] = 0; }
    }
    /* proposte inventate per una situazione: parte dalla conoscenza (vicini della parola, definizione, punteggio) e dal carattere */
    async function inventa(sit, ctx) {
      ctx = ctx || {}; const P = PG(), w = ctx.w, out = [], alto = !!ALTO[sit]; P.pool = P.pool || {};
      let x = null, g = null;
      if (w) {
        try { if (net && net.id(w) >= 0) { const nbs = net.neighbors(w, 16).filter(y => /^[a-zà-ù]{4,10}$/.test(y.word) && y.word !== w); const kn = nbs.filter(y => y.known); x = (kn.length ? kn[Math.floor(rng() * Math.min(2, kn.length))] : nbs[0] || {}).word || null; } } catch (e) {}
        try { const d = await defOf(w); if (d && d.gloss && d.gloss.length < 55 && !/\d/.test(d.gloss)) g = d.gloss.charAt(0).toLowerCase() + d.gloss.slice(1); } catch (e) {}
      }
      const sc = ctx.s != null ? String(Math.round(ctx.s)) : null;
      for (const n of Object.keys(CAR)) {
        const car = CAR[n];
        if (w && x) { const L = (car[alto ? 'alto' : 'basso'] || []).filter(t => (!t.includes('{g}') || g) && (!t.includes('{s}') || sc)); if (L.length) { const t = L[Math.floor(rng() * L.length)].replace(/\{w\}/g, w).replace(/\{x\}/g, x).replace(/\{g\}/g, g || '').replace(/\{s\}/g, sc || ''); out.push({ n, sit, t, k: 'i|' + n + '|' + sit + '|' + hsh(t), src: 'conoscenza' }); } }
        if (ctx.rete) riempi(n);
        const pl = ctx.rete ? (P.pool[n] || []) : []; if (pl.length) { const i = Math.floor(rng() * pl.length), it = pl.splice(i, 1)[0]; let t = it.t.charAt(0).toLowerCase() + it.t.slice(1); const r = rng(); const op = car[alto ? 'pos' : 'neg'];
          t = r < .5 ? op[Math.floor(rng() * op.length)] + ' ' + t : it.t + ' ' + car.co[Math.floor(rng() * car.co.length)]; if (!/[.!?…]$/.test(t)) t += '.';
          out.push({ n, sit, t, k: 'i|' + n + '|' + sit + '|' + hsh(t), src: 'rete' }); }
      }
      P.inv = (P.inv || 0) + out.length; return out;
    }
    const imparate = sit => (PG().imp || []).filter(x => x.sit === sit && !(PG().bad || []).includes(hsh(x.t)));
    /* i voti sulle frasi dei personaggi arrivano a me: cambio le preferenze e imparo le frasi nuove piaciute */
    function votaPersonaggio(k, v, p) {
      const P = PG(); P.w[k] = Math.max(-4, Math.min(6, (P.w[k] || 0) + v)); if (!p) { save(); return; }
      const per = P.per[p.n] = P.per[p.n] || { dette: 0, bene: 0, male: 0, nuove: 0 }; const A = P.aff[p.sit] = P.aff[p.sit] || {};
      A[p.n] = Math.max(-3, Math.min(3, (A[p.n] || 0) + v * 0.3));
      if (v > 0) { per.bene++; if (/^[gi]\|/.test(String(k)) && !P.imp.some(x => x.k === k)) { P.imp.push({ k, n: p.n, sit: p.sit, t: p.t }); P.imp = P.imp.slice(-120); per.nuove++; } } else { per.male++; P.bad = (P.bad || []).concat(hsh(p.t || '')).slice(-200); P.imp = (P.imp || []).filter(x => x.k !== k); }
      think('personaggi', (v > 0 ? '👍' : '👎') + ' a ' + p.n + ' (' + p.sit + '): ' + (v > 0 ? 'rafforzo' : 'evito') + ' la frase e l\'abbinamento personaggio-situazione'); save();
    }
    const personaggi = () => { const P = PG(); return { commenti: P.n, per_personaggio: P.per, frasi_imparate: P.imp.length, frasi_inventate: P.inv || 0, ultime_inventate: P.hist.filter(h => /^i\|/.test(h.k)).slice(-6).map(h => ({ personaggio: h.n, frase: h.t })), ultime: P.hist.slice(-8).map(h => ({ personaggio: h.n, situazione: h.sit, frase: h.t })), preferenze: P.aff }; };
    const NOMI_PERSONAGGI = Object.keys(CAR).join(', ');
    const personaggiText = () => { const P = PG(), L = Object.entries(P.per); if (!P.n) return 'I personaggi (' + NOMI_PERSONAGGI + ') parlano solo attraverso di me, ma finora non hanno ancora commentato nessuna partita.'; return Object.keys(CAR).join(', ') + ' parlano solo attraverso di me: ho scelto ' + P.n + ' loro frasi. ' + L.map(([n, x]) => n + ' ' + x.dette + ' frasi (👍 ' + x.bene + ', 👎 ' + x.male + ')').join('; ') + '. Ne ho inventate ' + (P.inv || 0) + ' io (con ciò che so e col carattere di ciascuno) e ' + P.imp.length + ' vi sono piaciute e le ricordo.'; };
    const DESCRIZIONE_PERSONAGGI = {
      NOVA: 'NOVA ha un tono caldo e accogliente: commenta con calore quando ti avvicini alla risposta, per incoraggiarti senza mai giudicarti.',
      ATLAS: 'ATLAS ha un tono analitico e preciso: fornisce percentuali di affinità e spiegazioni logiche basate sui dati del gioco.',
      LOKI: 'LOKI ha un tono ironico e pungente: commenta con battute quando sbagli o sei lontano dalla risposta, senza mai essere cattivo.',
      NYX: 'NYX ha un tono enigmatico e riflessivo: interviene sugli indizi più sottili e profondi, con un\'atmosfera misteriosa, senza mai svelarti la risposta.',
      ECHO: 'ECHO rimanda e rielabora le tue stesse parole: ripete ciò che hai già detto per mostrarti il filo che lega i tuoi tentativi, utile per capire il perché di una risposta.'
    };
    const DESCRIZIONE_BOT_ENIGMI = {
      Sentinella: 'Sentinella fa da filtro di qualità generale sugli enigmi: scarta quelli scorretti, ambigui o con indizi vietati.',
      Cecchino: 'Cecchino valuta la precisione di un indizio: scarta quelli troppo ovvi, che svelano la risposta, o troppo vaghi, che non aiutano.',
      Cartografo: 'Cartografo valuta dove si colloca l\'indizio nella mappa semantica delle parole, controllando che il legame nella rete sia coerente.',
      Archivista: 'Archivista controlla che l\'enigma non ripeta quelli già proposti di recente, evitando i doppioni.',
      Lessico: 'Lessico controlla la correttezza grammaticale e lessicale della frase dell\'indizio prima che venga mostrata.'
    };
    function chatReport() { const D = S.dial, ts = (teach && teach.stats && teach.stats()) || {}, sum = o => Object.values(o).reduce((a, b) => a + b, 0), sy = styleOf();
      const G = D.gram || {}; return { personaggi: personaggi(), grammatica: { regole_caricate: gram ? gram.entries.length : 0, domande_di_grammatica: G.q || 0, analisi_fatte: G.an || 0, regole_piu_chieste: G.top || {}, frasi_valutate: G.scored || 0, frasi_senza_errori: G.pen0 || 0, penalita_media: G.scored ? +(G.penSum / G.scored).toFixed(2) : null, volte_scelta_diversa_dalla_prima: G.pick || 0, frasi_costruite_con_regole: G.cost || 0 }, ricordi_personali: S.facts.map(f => f.t), proprietario: { impostato: ownerSet(), sbloccata: isOwner(), frasi_ascoltate: S.heard.length, idee_per_enigmi: S.idee.slice(-20) }, domande: S.dial.dom, ricordi_confermati: S.memo.length, livello: ts.livello || 0, frasi_imparate_totali: ts.sentences || 0, frasi_insegnate_da_te: ts.manual || 0, trigrammi: ts.trigrams || ts.tri || null, giudizi_chat: { bene: sum(D.kindGood), male: sum(D.kindBad), per_tipo_bene: D.kindGood, per_tipo_male: D.kindBad },
        domande_totali: D.cnt.ask, frasi_generate_da_sola: { totali: D.cnt.gen, nuove_non_nel_corpus: D.cnt.genNew, giudicate_bene: D.cnt.genGood, giudicate_male: D.cnt.genBad, ultime: D.gens.slice(-12).map(g => ({ frase: g.text, domanda: g.q, nuova: g.nuova, giudizio: g.v })) },
        impara_da: { tue_correzioni_collegate: D.cnt.fixes, domande_sbagliate_ricordate: D.bad.length, mappa_riformulazioni: Object.keys(D.map).length, tuo_stile: { messaggi: D.style.n, parole_medie: Math.round(sy.avg * 10) / 10, breve: sy.terse, informale: sy.casual }, giudizi_su_frasi_generate: D.cnt.genGood + D.cnt.genBad, enigmi_catalogo_studiati: S.study ? Object.keys(S.study).length : 0 } }; }
    return { ownerSet, isOwner, cycle, start, ask, rate, report, chatReport, commenta, detto, votaPersonaggio, personaggi, inventa, imparate, onReport, observe, bots, arms, thoughts: () => S.thoughts.slice(), get state() { return S; }, reset() { S = { v: 1, arms: {}, thoughts: [], cycles: 0, bots: {}, adjust: { riskCuts: 0 }, last: null }; for (const k of Object.keys(STRATS)) S.arms[k] = { n: 0, r: 0 }; save(); }, STRATS };
  }
  return { create, version: '0.1.0' };
});
