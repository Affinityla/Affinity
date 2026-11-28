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
    S.study = S.study || {}; S.learnedCat = S.learnedCat || {}; S.dial = S.dial || {}; S.dial.gram = Object.assign({ q: 0, an: 0, top: {}, pick: 0, pen0: 0, penSum: 0, scored: 0 }, S.dial.gram || {});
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
      if (!lastA) return null; const k = lastA.kind || 'altro', D = S.dial;
      // la rete generativa impara: una frase composta da lei, o una risposta riuscita, rafforza (👍) o indebolisce (👎) i suoi trigrammi
      try { if (teach && teach.feedback) { const sents = lastA.gen ? [lastA.gen] : (good && lastA.text ? (lastA.text.match(/[^.!?«»]{25,}[.!?]/g) || []).slice(0, 3) : []); for (const x of sents) teach.feedback(x.trim(), !!good); if (sents.length) think('apprendimento', (good ? 'Rafforzo' : 'Indebolisco') + ' ' + sents.length + ' frase/i del mio modello generativo dopo il tuo giudizio.'); } } catch (e) {}
      if (lastA.gen) { const g = D.gens.slice().reverse().find(x => x.text === lastA.gen && x.v == null); if (g) { g.v = good ? 'bene' : 'male'; D.cnt[good ? 'genGood' : 'genBad']++; } }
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
      if (/^(ciao|salve|buongiorno|buonasera|ehi|hey|hola)\b/.test(f)) return ret(pickOne(['Ciao! Sono Aehtra, la rete di AFFINITY. Chiedimi il significato di una parola, un legame tra due parole o un calcolo.', 'Salve! Con piacere: di cosa vuoi parlare?']) + (rich ? ' Ogni giorno imparo a formulare frasi un po\' più lunghe, quindi correggimi se sbaglio.' : ''), ['Saluto: risposta di dialogo.'], 'dialogo');
      if (/\b(come stai|come va|tutto bene)\b/.test(f)) return ret(rich ? 'Sto bene, grazie: sto leggendo frasi italiane vere e studiando gli enigmi del catalogo, quindi ogni giorno le mie risposte dovrebbero migliorare.' : 'Sto bene, grazie! Sto imparando.', [], 'dialogo');
      if (/\b(chi sei|come ti chiami|il tuo nome|che cosa sei|cosa sei|chi ti ha (creat\w*|fatt\w*|battezzat\w*|dato il nome)|chi e il tuo (creatore|papa)|aehtra)\b/.test(f)) return ret('Mi chiamo Aehtra: è il nome che mi ha dato Andrei, il mio creatore. Sono la rete neurale di AFFINITY: una piccola intelligenza costruita da zero, che crea e valuta gli enigmi e sta imparando a parlare in italiano.', [], 'dialogo');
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
      if (/\b(non (ti ho chiesto|hai capito|capisci|c'entra)|fuori tema|non e (questo|quello)|sbagliato|che c'entra)\b/.test(f)) return ret('Hai ragione, ho risposto fuori tema e non ho capito bene la domanda. Riformulala in modo breve, ad esempio «cosa significa vulcano» o «che legame c\'è tra mare e sale».', ['Ammetto l\'errore invece di ripetere una frase letta a caso.'], 'dialogo');
      if (/\b(grazie|bravo|brava|ottimo|bene cosi|perfetto)\b/.test(f)) return ret(pickOne(['Grazie a te! Se qualcosa non va, dimmelo: è così che imparo.', 'Fa piacere! Continuiamo quando vuoi.']), [], 'dialogo');
      if (/^(altro|continua|ancora|e poi|vai avanti)\??$/.test(f)) {
        let cat = []; try { cat = (o.catalog && o.catalog()) || []; } catch (e) {} cat = cat.filter(p => Array.isArray(p) && Array.isArray(p[4]) && S.study && S.study[p[0]]);
        if (cat.length) { const p = pickOne(cat); return ret('Ti racconto un enigma che ho studiato: la soluzione è «' + p[2] + '». Il primo indizio dice: ' + p[4][0] + (rich ? ' Il più facile, invece: ' + p[4][p[4].length - 1] : ''), ['Enigma del catalogo che ho già studiato.'], 'dialogo'); }
        const ex = sampleSpeak(); if (ex) return ret('Provo a dire qualcosa di mio: «' + ex + '» È solo un esperimento.', [], 'dialogo');
      }
      if (/\b(sai (qualcosa|dire)|dimmi qualcosa|racconta\w*|parlami)\b/.test(f) && !/(di|su|sul|sulla|sull') [a-z]{3,}/.test(f)) { const ex = sampleSpeak(); if (ex) return ret('Posso provare: «' + ex + '» Non è detto che abbia senso, ma ci provo, e più leggo più miglioro.', [], 'dialogo'); }
      return null;
    }
    async function ask(q) {
      q = String(q || '').trim(); if (!q) return { text: 'Scrivimi una domanda.', why: [], kind: 'vuota' };
      const why = [], ql = lc(q).replace(/[?!.]+$/, '');
      askCount++; noteStyle(q);
      const orig = q; let rr = reroute(q), prefix = null;
      if (rr && rr.via === 'map') { prefix = 'Ricordo che questa domanda mi era riuscita male: la leggo come «' + rr.q + '». '; q = rr.q; }
      else if (rr && rr.bad && !/^(ciao|grazie)/.test(fold(q))) { lastA = { q: orig, orig, kind: 'chiarimento' }; return adaptReply({ text: 'Su una domanda come questa mi hai già detto che sbagliavo. Dimmela con altre parole (una parola sola va benissimo, ad esempio «cosa significa …») e imparo come rispondere.', why: ['Domanda simile a una che avevo sbagliato: preferisco chiedere che rispondere a caso.'], kind: 'dialogo' }); }
      const ql2 = lc(q).replace(/[?!.]+$/, '');
      { const c = chat(q, ql2); if (c) { lastA = { q, orig, kind: c.kind, text: c.text }; return adaptReply(c); } }
      const res = await ask2(q, ql2, why);
      lastA = { q, orig, kind: res.kind || 'altro', text: res.text, gen: res.gen }; S.dial.cnt.ask++;
      if (res.gen) { try { const nw = !(teach && teach.knows && teach.knows(res.gen)); S.dial.cnt.gen++; if (nw) S.dial.cnt.genNew++; S.dial.gens.push({ t: Date.now(), q: orig, text: res.gen, nuova: nw, v: null }); S.dial.gens = S.dial.gens.slice(-40); save(); } catch (e) {} }
      if (pendingBad && res.kind && res.kind !== 'ignoto' && jac(normQ(orig), normQ(pendingBad.q)) < 0.75) { S.dial.map[fold(pendingBad.q)] = orig; S.dial.cnt.fixes++; const ks = Object.keys(S.dial.map); if (ks.length > 80) delete S.dial.map[ks[0]]; think('apprendimento', 'Ho collegato «' + pendingBad.q + '» a «' + orig + '»: se mi rifai la prima, uso la seconda.'); pendingBad = null; save(); }
      if (prefix) res.text = prefix + res.text;
      return adaptReply(res);
    }
    async function ask2(q, ql, why) {
      // autoconoscenza: come posso usare ciò che ho imparato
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
        if (am) { try { const a = await gram.analyze(am[1].trim()), pn = await gram.penalty(am[1].trim()); S.dial.gram.an++; return { text: 'Analisi di «' + am[1].trim() + '»\n' + a.lines.join('\n') + '\n\nAnalisi logica:\n' + a.logica.join('\n') + (pn.why.length ? '\n\nDubbi: ' + pn.why.join('; ') + '.' : '') + '\n\nÈ un\'analisi a regole, semplificata: può sbagliare sulle frasi complesse.', why: ['Analizzatore a regole di Aehtra (categorie chiuse + coniugazioni): non è un parser completo.'], kind: 'grammatica' }; } catch (e) {} }
        const gh = gram.find(q); if (gh) { S.dial.gram.q++; S.dial.gram.top[gh.entry.id] = (S.dial.gram.top[gh.entry.id] || 0) + 1; return { text: gram.explain(gh.entry, true), why: ['Regola di grammatica scritta per me (testo originale), con esempio e consiglio d\'uso.'], kind: 'grammatica' }; }
      }
      if (sapere && /\b(come (?:puoi|potresti|usi|funzion\w*|ti serv\w*)|a cosa (?:ti )?serv\w*|cosa sai fare|che cos[a']? sei|usare|limiti)\b/.test(ql)) {
        const qs = new Set(T0(ql)); let best = null, bs = 0;
        for (const e of sapere) { let sc = 0; for (const k of e.k) { if (ql.includes(k)) sc += 2 + k.length / 10; else for (const w of k.split(' ')) if (w.length > 3 && qs.has(w)) sc += 1; } if (sc > bs) { bs = sc; best = e; } }
        if (best && bs >= 1) return { text: best.t, why: ['Dalla mia conoscenza di me stessa: descrive come uso davvero questi concetti.'], kind: 'sapere' };
      }
      // progettare se stessa: prove controllate sui propri parametri
      if (prog && /\b(ottimizz\w*|migliora\w*|riprogett\w*|autoprogett\w*|regol\w*)\b.*\b(te stessa|tua rete|la rete|i tuoi parametri|parametri)\b|\b(progetta|riprogetta)\b.*\b(te|stessa)\b/.test(ql)) { const r = prog.riprogetta(8); think('azione', r.text); return { text: r.text, why: ['Ho provato ' + r.tried + ' configurazioni della mia rete su esperimenti reversibili. Cambio solo parametri, non il mio codice.'], kind: 'progetto' }; }
      // esempi di codice reali
      if (codice && /\b(codice|programma|algoritmo|funzione|python|scrivi|scrivimi|implement\w*|come si (?:fa|ordina|calcola|cerca))\b/.test(ql)) { const r = codice.cerca(q, 2); if (r.length && r[0].score > 2) return { text: r.map(x => x.n + (x.d ? ' — ' + x.d : '') + '\n' + x.c + '\n(' + x.r + ')').join('\n\n'), why: ['Esempi reali dalla mia biblioteca di codice (' + r.map(x => x.r).filter((v, i, a) => a.indexOf(v) === i).join(', ') + '). Non invento codice: ti mostro come è fatto.'], kind: 'codice' }; }
      // matematica: calcolo esatto
      if (math && NUMQ.test(ql)) { const r = math.answer(q); if (r) return { text: r.text, why: ['Calcolo esatto (' + r.kind + '), non una stima della rete.'], kind: 'matematica' }; }
      const NOKW = new Set('raccontami parlami dimmi grande piccolo bello brutto qualcosa vorrei sapere sapevo oggi cosa come dove quando perché perche molto tutto niente nulla anche ancora sempre ecco questo questa quello quella voglio puoi potresti dimmi dire fare sono essere avere'.split(' '));
      const T = toks(ql), known = T.filter(t => t.length > 2 && !NOKW.has(t) && lemmaOf(t));
      { let m = ql.match(/(?:una\s+)?(?:frase|dimmi qualcosa)\s+(?:con|su|sul|sulla|di|sull')\s*([a-zàèéìòù]+)/);
      if (m && lingua && lingua.hasWord(m[1])) { const r = lingua.generate(m[1], { tries: 8 }); if (r) return { text: '«' + r.text + '»', why: ['Frase composta dal mio modello di linguaggio neurale (addestrato da zero sui testi italiani). È piccolo: può sbagliare.'], kind: 'frase', speak: r.text }; }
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
      if (m && teach) { const r = teach.speak(m[1]); if (r) return { text: '«' + r.text + '»', why: ['Frase composta dalla rete con le parole che ha letto: è un esperimento e può non avere senso.'], kind: 'frase', speak: r.text }; }
      // due parole note → legame; una → su quella
      if (known.length === 2 && T.length <= 4) return await relate(known[0], known[1]);
      if (known.length >= 1 && T.length <= 3) return await about(known.sort((a, b) => b.length - a.length)[0]);
      const gen = async (seed) => { try { if (!teach || (teach.stats().livello || 0) < 3) return null; const c = []; for (let i = 0; i < (gram ? 5 : 2); i++) { const r = teach.speak(seed || null, {}); if (r && r.text && (!seed || r.hasSeed)) c.push(r); } if (!c.length) return null; if (!gram) return c.sort((a, b) => b.text.length - a.text.length)[0]; let best = null, bp = 1e9; for (const r of c) { const pn = await gram.penalty(r.text), sc = pn.pen - Math.min(r.text.length, 80) / 80; r._pen = pn.pen; r._why = pn.why; if (sc < bp) { bp = sc; best = r; } } const D = S.dial.gram; D.scored++; D.penSum += best._pen; if (best._pen === 0) D.pen0++; if (best !== c[0]) D.pick++; return best; } catch (e) { return null; } };
      if (known.length >= 1 && T.length > 3) { const w0 = known.sort((a, b) => b.length - a.length)[0]; const g = await gen(w0); if (g) return { text: 'Non ho capito tutta la domanda, ma sulla parola «' + w0 + '» provo a dirti qualcosa con parole mie: «' + g.text + '» È un tentativo: dimmi se ha senso.', why: ['Frase generata dal mio modello a trigrammi, partendo da «' + w0 + '». Il tuo 👍 o 👎 la rafforza o la indebolisce.'], kind: 'generativo', gen: g.text }; }
      if (known.length >= 1) { const w0 = known.sort((a, b) => b.length - a.length)[0]; return { text: 'Non ho capito bene la domanda, ma ho riconosciuto la parola «' + w0 + '». Vuoi sapere cosa significa? Scrivimi «cosa significa ' + w0 + '».', why: ['Frase troppo lunga o generica: non cerco una definizione a caso.'], kind: 'ignoto' }; }
      { const g = await gen(null); if (g) return { text: 'Non so ancora rispondere a questo, ma provo a dire qualcosa: «' + g.text + '» Dimmi se ha senso: così imparo.', why: ['Nessuna parola nota: ho generato una frase libera col mio modello. Il tuo giudizio la rafforza o la indebolisce.'], kind: 'generativo', gen: g.text }; }
      return { text: 'Non so ancora rispondere a questo. Prova: «quanto fa tre per sette», «cosa significa vulcano», «che legame c\'è tra mare e sale», «parole vicine a castello».', why: ['Nessuna parola nota alla rete e nessun calcolo riconosciuto.'], kind: 'ignoto' };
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
    function chatReport() { const D = S.dial, ts = (teach && teach.stats && teach.stats()) || {}, sum = o => Object.values(o).reduce((a, b) => a + b, 0), sy = styleOf();
      const G = D.gram || {}; return { grammatica: { regole_caricate: gram ? gram.entries.length : 0, domande_di_grammatica: G.q || 0, analisi_fatte: G.an || 0, regole_piu_chieste: G.top || {}, frasi_valutate: G.scored || 0, frasi_senza_errori: G.pen0 || 0, penalita_media: G.scored ? +(G.penSum / G.scored).toFixed(2) : null, volte_scelta_diversa_dalla_prima: G.pick || 0, frasi_costruite_con_regole: G.cost || 0 }, livello: ts.livello || 0, frasi_imparate_totali: ts.sentences || 0, frasi_insegnate_da_te: ts.manual || 0, trigrammi: ts.trigrams || ts.tri || null, giudizi_chat: { bene: sum(D.kindGood), male: sum(D.kindBad), per_tipo_bene: D.kindGood, per_tipo_male: D.kindBad },
        domande_totali: D.cnt.ask, frasi_generate_da_sola: { totali: D.cnt.gen, nuove_non_nel_corpus: D.cnt.genNew, giudicate_bene: D.cnt.genGood, giudicate_male: D.cnt.genBad, ultime: D.gens.slice(-12).map(g => ({ frase: g.text, domanda: g.q, nuova: g.nuova, giudizio: g.v })) },
        impara_da: { tue_correzioni_collegate: D.cnt.fixes, domande_sbagliate_ricordate: D.bad.length, mappa_riformulazioni: Object.keys(D.map).length, tuo_stile: { messaggi: D.style.n, parole_medie: Math.round(sy.avg * 10) / 10, breve: sy.terse, informale: sy.casual }, giudizi_su_frasi_generate: D.cnt.genGood + D.cnt.genBad, enigmi_catalogo_studiati: S.study ? Object.keys(S.study).length : 0 } }; }
    return { cycle, start, ask, rate, report, chatReport, onReport, observe, bots, arms, thoughts: () => S.thoughts.slice(), get state() { return S; }, reset() { S = { v: 1, arms: {}, thoughts: [], cycles: 0, bots: {}, adjust: { riskCuts: 0 }, last: null }; for (const k of Object.keys(STRATS)) S.arms[k] = { n: 0, r: 0 }; save(); }, STRATS };
  }
  return { create, version: '0.1.0' };
});
