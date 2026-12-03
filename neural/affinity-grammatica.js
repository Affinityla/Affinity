/* AFFINITY · Surrexi · Grammatica
 * Regole di grammatica italiana (scritte per Surrexi, testo originale) e un piccolo analizzatore a regole:
 *  - find(domanda): trova la regola giusta e la spiega con esempio e consiglio d'uso;
 *  - analyze(frase): analisi grammaticale e logica semplificate (categorie chiuse + coniugazioni);
 *  - penalty(frase): controlli di buona formazione (accordo soggetto-verbo, articolo-nome, verbo presente, finale sospeso)
 *    che Surrexi usa per scegliere tra più frasi generate dal suo modello.
 * Non è un parser completo: dichiara i dubbi e non finge certezza. */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityGrammar = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const lc = s => String(s || '').toLocaleLowerCase('it');
  const fold = s => lc(s).normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/[’`´]/g, "'");
  const W = s => new Set(s.split(' '));
  const ART_DET = W("il lo la i gli le l'"), ART_IND = W("un uno una un'");
  const PREP = W('di a da in con su per tra fra senza sopra sotto verso contro dopo prima presso fino oltre durante secondo'), PREPART = W("del dello della dei degli delle dell' al allo alla ai agli alle all' dal dallo dalla dai dagli dalle dall' nel nello nella nei negli nelle nell' sul sullo sulla sui sugli sulle sull' col coi");
  const PRON = { io: [1, 's'], tu: [2, 's'], lui: [3, 's'], lei: [3, 's'], egli: [3, 's'], ella: [3, 's'], esso: [3, 's'], essa: [3, 's'], noi: [1, 'p'], voi: [2, 'p'], loro: [3, 'p'], essi: [3, 'p'], esse: [3, 'p'] };
  const CLIT = W("mi ti ci vi si lo la li le ne gli"), CONJ = W('e ed o od ma però anche perché poiché quando mentre se che come dove quindi dunque infatti pure né benché sebbene affinché purché finché siccome cioè oppure invece'), ADV = W('non molto poco più meno già ancora sempre mai bene male qui qua lì là ora poi così troppo tanto quasi forse presto tardi oggi ieri domani ormai subito spesso davvero proprio persino almeno'), POSS = W('mio mia miei mie tuo tua tuoi tue suo sua suoi sue nostro nostra nostri nostre vostro vostra vostri vostre'), DEM = W('questo questa questi queste quello quella quelli quelle codesto'), INDEF = W('ogni alcuni alcune qualche nessuno nessuna tutto tutti tutta tutte altro altra altri altre ciascuno molti molte certo certi alcun'), INT = W('ah oh ehi evviva accidenti');
  // verbi irregolari frequenti: forma -> [lemma, tempo, persona, numero]
  const IRR = {}; (function () {
    const add = (lemma, tempo, forms) => forms.split(' ').forEach((f, i) => { if (f !== '-') IRR[f] = (IRR[f] || []).concat([[lemma, tempo, [1, 2, 3, 1, 2, 3][i], i < 3 ? 's' : 'p']]); });
    add('essere', 'pres', 'sono sei è siamo siete sono'); add('essere', 'imperf', 'ero eri era eravamo eravate erano'); add('essere', 'rem', 'fui fosti fu fummo foste furono'); add('essere', 'fut', 'sarò sarai sarà saremo sarete saranno'); add('essere', 'cond', 'sarei saresti sarebbe saremmo sareste sarebbero'); add('essere', 'cong', 'sia sia sia siamo siate siano'); add('essere', 'congimp', 'fossi fossi fosse fossimo foste fossero');
    add('avere', 'pres', 'ho hai ha abbiamo avete hanno'); add('avere', 'imperf', 'avevo avevi aveva avevamo avevate avevano'); add('avere', 'fut', 'avrò avrai avrà avremo avrete avranno'); add('avere', 'cond', 'avrei avresti avrebbe avremmo avreste avrebbero'); add('avere', 'cong', 'abbia abbia abbia abbiamo abbiate abbiano'); add('avere', 'congimp', 'avessi avessi avesse avessimo aveste avessero');
    add('fare', 'pres', 'faccio fai fa facciamo fate fanno'); add('fare', 'imperf', 'facevo facevi faceva facevamo facevate facevano'); add('fare', 'fut', 'farò farai farà faremo farete faranno'); add('fare', 'cond', 'farei faresti farebbe faremmo fareste farebbero'); add('fare', 'cong', 'faccia faccia faccia facciamo facciate facciano'); add('fare', 'congimp', 'facessi facessi facesse facessimo faceste facessero');
    add('andare', 'pres', 'vado vai va andiamo andate vanno'); add('andare', 'cong', 'vada vada vada andiamo andiate vadano'); add('stare', 'pres', 'sto stai sta stiamo state stanno'); add('stare', 'cong', 'stia stia stia stiamo stiate stiano'); add('stare', 'congimp', 'stessi stessi stesse stessimo steste stessero');
    add('dare', 'pres', 'do dai dà diamo date danno'); add('dire', 'pres', 'dico dici dice diciamo dite dicono'); add('dire', 'imperf', 'dicevo dicevi diceva dicevamo dicevate dicevano'); add('dire', 'cong', 'dica dica dica diciamo diciate dicano');
    add('potere', 'pres', 'posso puoi può possiamo potete possono'); add('potere', 'cong', 'possa possa possa possiamo possiate possano'); add('volere', 'pres', 'voglio vuoi vuole vogliamo volete vogliono'); add('volere', 'cong', 'voglia voglia voglia vogliamo vogliate vogliano'); add('dovere', 'pres', 'devo devi deve dobbiamo dovete devono'); add('dovere', 'cong', 'debba debba debba dobbiamo dobbiate debbano');
    add('sapere', 'pres', 'so sai sa sappiamo sapete sanno'); add('sapere', 'cong', 'sappia sappia sappia sappiamo sappiate sappiano'); add('venire', 'pres', 'vengo vieni viene veniamo venite vengono'); add('venire', 'cong', 'venga venga venga veniamo veniate vengano'); add('uscire', 'pres', 'esco esci esce usciamo uscite escono'); add('rimanere', 'pres', 'rimango rimani rimane rimaniamo rimanete rimangono'); add('bere', 'pres', 'bevo bevi beve beviamo bevete bevono'); add('tenere', 'pres', 'tengo tieni tiene teniamo tenete tengono'); add('porre', 'pres', 'pongo poni pone poniamo ponete pongono'); add('vedere', 'fut', 'vedrò vedrai vedrà vedremo vedrete vedranno'); add('andare', 'fut', 'andrò andrai andrà andremo andrete andranno'); add('potere', 'fut', 'potrò potrai potrà potremo potrete potranno'); add('volere', 'fut', 'vorrò vorrai vorrà vorremo vorrete vorranno'); add('dovere', 'fut', 'dovrò dovrai dovrà dovremo dovrete dovranno'); add('potere', 'cond', 'potrei potresti potrebbe potremmo potreste potrebbero'); add('volere', 'cond', 'vorrei vorresti vorrebbe vorremmo vorreste vorrebbero'); add('dovere', 'cond', 'dovrei dovresti dovrebbe dovremmo dovreste dovrebbero'); add('andare', 'cond', 'andrei andresti andrebbe andremmo andreste andrebbero');
  })();
  // desinenze regolari: coniugazione -> tempo -> sei desinenze
  const END = {
    are: { pres: 'o i a iamo ate ano', imperf: 'avo avi ava avamo avate avano', rem: 'ai asti ò ammo aste arono', fut: 'erò erai erà eremo erete eranno', cond: 'erei eresti erebbe eremmo ereste erebbero', cong: 'i i i iamo iate ino', congimp: 'assi assi asse assimo aste assero' },
    ere: { pres: 'o i e iamo ete ono', imperf: 'evo evi eva evamo evate evano', rem: 'ei esti é emmo este erono', fut: 'erò erai erà eremo erete eranno', cond: 'erei eresti erebbe eremmo ereste erebbero', cong: 'a a a iamo iate ano', congimp: 'essi essi esse essimo este essero' },
    ire: { pres: 'o i e iamo ite ono', imperf: 'ivo ivi iva ivamo ivate ivano', rem: 'ii isti ì immo iste irono', fut: 'irò irai irà iremo irete iranno', cond: 'irei iresti irebbe iremmo ireste irebbero', cong: 'a a a iamo iate ano', congimp: 'issi issi isse issimo iste issero' }
  };
  const TNAME = { pres: 'indicativo presente', imperf: 'indicativo imperfetto', rem: 'indicativo passato remoto', fut: 'indicativo futuro semplice', cond: 'condizionale semplice', cong: 'congiuntivo presente', congimp: 'congiuntivo imperfetto' };
  const toks = s => { const out = []; const re = /[A-Za-zÀ-ÖØ-öø-ÿ]+'?|[^\sA-Za-zÀ-ÖØ-öø-ÿ]/g; let m; while ((m = re.exec(String(s || '')))) out.push(m[0]); return out; };
  const isWord = t => /^[A-Za-zÀ-ÖØ-öø-ÿ]/.test(t);
  /** possibili letture verbali di una forma. isVerb(lemma) opzionale: senza, vale solo la tabella degli irregolari. */
  async function verbReadings(w, isVerb) {
    const out = []; if (IRR[w]) for (const r of IRR[w]) out.push({ lemma: r[0], tempo: r[1], persona: r[2], numero: r[3] });
    if (!isVerb) return out;
    for (const conj of ['are', 'ere', 'ire']) for (const t of Object.keys(END[conj])) END[conj][t].split(' ').forEach((suf, i) => {
      if (!w.endsWith(suf) || w.length - suf.length < 2) return; const stem = w.slice(0, w.length - suf.length), lemma = stem + conj;
      out.push({ lemma, tempo: t, persona: [1, 2, 3, 1, 2, 3][i], numero: i < 3 ? 's' : 'p', _c: true });
    });
    const keep = []; const seen = new Set();
    for (const r of out) { if (!r._c) { keep.push(r); continue; } const k = r.lemma; if (!seen.has(k)) { seen.add(k); r._ok = null; } }
    const res = []; const okCache = {};
    for (const r of out) { if (!r._c) { res.push(r); continue; } if (!(r.lemma in okCache)) { try { okCache[r.lemma] = await isVerb(r.lemma); } catch (e) { okCache[r.lemma] = false; } } if (okCache[r.lemma]) res.push(r); }
    return res;
  }
  const PART = /^(.{2,})(ato|ata|ati|ate|uto|uta|uti|ute|ito|ita|iti|ite)$/;
  const CAT_LONG = { ART_DET: 'articolo determinativo', ART_IND: 'articolo indeterminativo', PREP: 'preposizione semplice', PREPART: 'preposizione articolata', PRON: 'pronome personale soggetto', CLIT: 'pronome atono', CONJ: 'congiunzione', ADV: 'avverbio', POSS: 'aggettivo possessivo', DEM: 'aggettivo/pronome dimostrativo', INDEF: 'aggettivo/pronome indefinito', INT: 'interiezione', VERB: 'verbo', PARTP: 'participio passato', N: 'nome (o aggettivo)' };
  const genNum = w => { const x = w.replace(/'$/, ''); if (/o$/.test(x)) return 'maschile singolare'; if (/a$/.test(x)) return 'femminile singolare'; if (/i$/.test(x)) return 'plurale (maschile)'; if (/e$/.test(x)) return 'singolare o plurale (femminile)'; return ''; };
  async function tag(sentence, isVerb) {
    const raw = toks(sentence), T = [];
    for (let i = 0; i < raw.length; i++) {
      const t = raw[i], w = lc(t); if (!isWord(t)) { T.push({ t, w, cat: 'P' }); continue; }
      let cat = null, info = null;
      if (ART_DET.has(w) && !(i > 0 && CLIT.has(w) && false)) cat = 'ART_DET'; else if (ART_IND.has(w)) cat = 'ART_IND'; else if (PREPART.has(w)) cat = 'PREPART'; else if (PREP.has(w)) cat = 'PREP'; else if (PRON[w]) { cat = 'PRON'; info = { persona: PRON[w][0], numero: PRON[w][1] }; } else if (CONJ.has(w)) cat = 'CONJ'; else if (ADV.has(w)) cat = 'ADV'; else if (POSS.has(w)) cat = 'POSS'; else if (DEM.has(w)) cat = 'DEM'; else if (INDEF.has(w)) cat = 'INDEF'; else if (INT.has(w)) cat = 'INT'; else if (CLIT.has(w)) cat = 'CLIT';
      if (!cat || cat === 'CLIT' || ART_DET.has(w)) { // le forme ambigue (la/le/lo/gli) restano articolo, ma un verbo conosciuto può prevalere
        const rd = await verbReadings(w, isVerb); if (rd.length && !(cat && cat !== 'CLIT')) { cat = 'VERB'; info = rd; }
      }
      if (!cat) { const m = PART.exec(w); if (m && isVerb) { const c = { ato: 'are', ata: 'are', ati: 'are', ate: 'are', uto: 'ere', uta: 'ere', uti: 'ere', ute: 'ere', ito: 'ire', ita: 'ire', iti: 'ire', ite: 'ire' }[m[2]]; let ok = false; try { ok = await isVerb(m[1] + c); } catch (e) {} if (ok) { cat = 'PARTP'; info = { lemma: m[1] + c }; } } }
      if (!cat) cat = 'N';
      T.push({ t, w, cat, info });
    }
    return T;
  }
  const PREP_LABEL = { di: 'specificazione (o argomento, materia, origine)', a: 'termine (o stato/moto a luogo)', da: 'agente, causa efficiente o moto da luogo', in: 'stato o moto in luogo (o tempo, modo)', con: 'compagnia o mezzo (o modo)', su: 'argomento o luogo', per: 'fine, causa o moto per luogo', tra: 'luogo o tempo (tra/fra)', fra: 'luogo o tempo (tra/fra)', senza: 'privazione', verso: 'moto verso luogo', contro: 'opposizione', durante: 'tempo' };
  const PA_BASE = { del: 'di', dello: 'di', della: 'di', dei: 'di', degli: 'di', delle: 'di', "dell'": 'di', al: 'a', allo: 'a', alla: 'a', ai: 'a', agli: 'a', alle: 'a', "all'": 'a', dal: 'da', dallo: 'da', dalla: 'da', dai: 'da', dagli: 'da', dalle: 'da', "dall'": 'da', nel: 'in', nello: 'in', nella: 'in', nei: 'in', negli: 'in', nelle: 'in', "nell'": 'in', sul: 'su', sullo: 'su', sulla: 'su', sui: 'su', sugli: 'su', sulle: 'su', "sull'": 'su', col: 'con', coi: 'con' };
  function create(o) {
    o = o || {}; const data = o.data || { e: [] }, E = data.e || [], memo = new Map(), isVerb = o.isVerb ? (async l => { if (!memo.has(l)) memo.set(l, o.isVerb(l)); return memo.get(l); }) : null;
    const INTENT = /\b(cos'?e|cosa e|che cos'?e|che cosa e|cosa sono|che cosa sono|cosa significa|spiegami|spiega|come si usa|come si usano|come si costruisce|come si costruiscono|come si forma|come si formano|come si analizza|quando uso|quando scrivo|come scrivo|quando si usa|quando si usano|come si scrive|come funziona|come funzionano|regole|regola|differenza|uso del|uso della|uso dei|uso di|a che serve|come si fa|dimmi del|dimmi della)\b/;
    function find(q) {
      const f = ' ' + fold(q).replace(/[?!.,;:]+/g, ' ').replace(/\s+/g, ' ').trim() + ' ', nw = f.trim().split(' ').length, intent = INTENT.test(f.trim()); let best = null, bs = 0;
      for (const e of E) { let sc = 0; for (const k of e.k) { const kk = fold(k); if (!f.includes(' ' + kk + ' ') && !(kk.length >= 7 && f.includes(kk))) continue; if (kk.length < 6 && !(intent && nw <= 9)) continue; if (kk.length >= 6 && !intent && nw > 4) continue; sc = Math.max(sc, kk.length + (f.trim() === kk ? 10 : 0) + (intent ? 3 : 0)); } if (sc > bs) { bs = sc; best = e; } }
      return best ? { entry: best, score: bs } : null;
    }
    const cut = (s, n) => { if (s.length <= n) return s; const m = s.slice(0, n).match(/^[\s\S]*[.!?»)]/); return m ? m[0] : s.slice(0, n) + '…'; };
    function explain(e, rich) { return e.titolo + ': ' + cut(e.t, rich ? 620 : 420) + (e.ex && e.ex[0] ? ' Esempio: ' + e.ex[0] : '') + (e.uso ? ' Per usarlo bene: ' + e.uso : ''); }
    async function analyze(sentence) {
      const T = await tag(sentence, isVerb), lines = [], word = T.filter(x => x.cat !== 'P');
      for (const x of word) {
        let d = CAT_LONG[x.cat] || x.cat;
        if (x.cat === 'ART_DET' || x.cat === 'ART_IND') d += (genNum(x.w) ? ', ' + genNum(x.w) : '');
        else if (x.cat === 'PREPART') d += ' (' + PA_BASE[x.w] + ' + articolo)';
        else if (x.cat === 'PRON') d += ', ' + x.info.persona + 'ª persona ' + (x.info.numero === 's' ? 'singolare' : 'plurale');
        else if (x.cat === 'VERB') { const r = x.info[0]; d += ' «' + r.lemma + '», ' + TNAME[r.tempo] + ', ' + r.persona + 'ª persona ' + (r.numero === 's' ? 'singolare' : 'plurale') + (x.info.length > 1 ? ' (forma ambigua)' : ''); }
        else if (x.cat === 'PARTP') d += ' di «' + x.info.lemma + '»';
        else if (x.cat === 'N') { const g = genNum(x.w); d += g ? ', ' + g : ''; }
        lines.push(x.t + ' = ' + d);
      }
      // analisi logica semplificata
      const logic = []; const vi = T.findIndex(x => x.cat === 'VERB' || x.cat === 'PARTP' && false);
      const groups = []; let g = null;
      const flush = () => { if (g && g.items.length) groups.push(g); g = null; };
      for (let i = 0; i < T.length; i++) {
        const x = T[i]; if (x.cat === 'P') { flush(); continue; }
        if (x.cat === 'VERB' || x.cat === 'PARTP' || x.cat === 'ADV' || x.cat === 'CONJ' || x.cat === 'CLIT' || x.cat === 'INT') { flush(); if (x.cat === 'VERB' || x.cat === 'PARTP') groups.push({ verb: true, items: [x], i }); continue; }
        if (x.cat === 'PREP' || x.cat === 'PREPART') { flush(); g = { prep: PA_BASE[x.w] || x.w, items: [x], i }; continue; }
        if (!g) g = { prep: null, items: [], i }; g.items.push(x);
      }
      flush();
      const vIdx = groups.findIndex(x => x.verb), vb = vIdx >= 0 ? groups[vIdx] : null;
      if (!vb) logic.push('Non trovo un verbo che riconosco: l\'analisi logica richiede un predicato.');
      else {
        const vt = vb.items[0], r = vt.info && vt.info[0], essere = r && r.lemma === 'essere';
        const before = groups.slice(0, vIdx).filter(x => !x.verb), after = groups.slice(vIdx + 1).filter(x => !x.verb);
        const txt = x => x.items.map(y => y.t).join(' ');
        const pron = T.find(x => x.cat === 'PRON');
        const subj = before.find(x => !x.prep);
        logic.push('Predicato: ' + vt.t + (essere ? ' (verbo essere: verbale se significa «trovarsi», nominale se seguito da nome o aggettivo)' : ' (predicato verbale)'));
        logic.push('Soggetto: ' + (subj ? txt(subj) : pron && T.indexOf(pron) < vb.i ? pron.t : 'sottinteso (' + (r ? r.persona + 'ª persona ' + (r.numero === 's' ? 'singolare' : 'plurale') : 'dal verbo') + ')'));
        let objUsed = false;
        for (const x of before.filter(x => x.prep)) logic.push(txt(x) + ' = complemento di ' + (PREP_LABEL[x.prep] || 'forma indiretta'));
        for (const x of after) {
          if (x.prep) logic.push(txt(x) + ' = complemento di ' + (PREP_LABEL[x.prep] || 'forma indiretta'));
          else if (essere) logic.push(txt(x) + ' = parte nominale del predicato');
          else if (!objUsed) { logic.push(txt(x) + ' = complemento oggetto'); objUsed = true; } else logic.push(txt(x) + ' = altro complemento (da verificare)');
        }
        for (const x of [...before, ...after]) { const pi = x.items.findIndex((y, k) => k > 0 && (y.cat === 'PREP' || y.cat === 'PREPART')); if (pi > 0) { /* «nome + di + nome» dentro lo stesso gruppo non si forma: i gruppi si spezzano alla preposizione */ } }
      }
      return { tokens: T, lines, logica: logic };
    }
    /** controlli di buona formazione: più basso = meglio. */
    async function penalty(sentence) {
      const T = await tag(sentence, isVerb), words = T.filter(x => x.cat !== 'P'), why = []; let pen = 0;
      if (!words.length) return { pen: 9, why: ['vuota'] };
      const hasV = words.some(x => x.cat === 'VERB' || x.cat === 'PARTP'); if (isVerb && !hasV) { pen += 2.5; why.push('manca un verbo riconoscibile'); }
      // accordo soggetto-verbo con pronome soggetto
      if (isVerb) for (let i = 0; i < words.length; i++) { const x = words[i]; if (x.cat !== 'PRON') continue; let j = i + 1; while (j < words.length && (words[j].cat === 'ADV' || words[j].cat === 'CLIT') && j - i < 4) j++; const v = words[j]; if (v && v.cat === 'VERB') { const ok = v.info.some(r => r.persona === x.info.persona && r.numero === x.info.numero); if (!ok) { pen += 3; why.push('«' + x.t + '» e «' + v.t + '» non concordano'); } } }
      // articolo + nome (genere/numero), con aggettivo possibile in mezzo: controllo solo la parola subito dopo
      for (let i = 0; i + 1 < words.length; i++) { const a = words[i], b = words[i + 1]; if ((a.cat !== 'ART_DET' && a.cat !== 'ART_IND') || b.cat !== 'N') continue; const wa = a.w, wb = b.w.replace(/'$/, ''); const masc = /^(il|lo|l'|un|uno|i|gli)$/.test(wa), fem = /^(la|una|le|un')$/.test(wa);
        if (masc && wa !== "l'" && wa !== 'un' && /a$/.test(wb) && !/(ista|ma|ca|ga|ta|ea)$/.test(wb) && !/^(problema|sistema|programma|tema|schema|poeta|pianeta|papa|clima|panorama|cinema|diploma|dramma)$/.test(wb)) { pen += 1.2; why.push('«' + a.t + ' ' + b.t + '»: genere incerto'); }
        if (fem && /o$/.test(wb) && !/^(mano|radio|foto|moto|auto|dinamo)$/.test(wb)) { pen += 1.2; why.push('«' + a.t + ' ' + b.t + '»: genere incerto'); }
        if (wa === 'i' && /[ea]$/.test(wb) && !/^(giorni|bambini)$/.test(wb)) { pen += 0.8; why.push('«i ' + b.t + '»: numero incerto'); } }
      // finale sospeso o inizio sbagliato
      const last = words[words.length - 1], first = words[0];
      if (['ART_DET', 'ART_IND', 'PREP', 'PREPART', 'CONJ', 'POSS', 'CLIT'].includes(last.cat) && !(last.w === 'che' && false)) { pen += 3; why.push('finisce con «' + last.t + '»'); }
      if (last.cat === 'ADV' && last.w === 'non') { pen += 3; why.push('finisce con «non»'); }
      if (first && ['PREP', 'PREPART'].includes(first.cat) && words.length > 3 && false) pen += 0;
      // ripetizioni
      const cnt = {}; for (const x of words) { if (x.w.length > 3 && x.cat === 'N') cnt[x.w] = (cnt[x.w] || 0) + 1; } for (const k in cnt) if (cnt[k] > 1) { pen += 1.5 * (cnt[k] - 1); why.push('ripete «' + k + '»'); }
      for (let i = 1; i < words.length; i++) if (words[i].w === words[i - 1].w && !/^(ha|ho|che)$/.test(words[i].w) && false) pen += 1;
      for (let i = 1; i < words.length; i++) if (words[i].w === words[i - 1].w) { pen += 2.5; why.push('«' + words[i].t + '» due volte di seguito'); }
      // omofoni e doppi ausiliari (a/ha, o/ho, e/è, là/la)
      for (let i = 0; i + 1 < words.length; i++) { const a = words[i], b = words[i + 1];
        if ((a.w === 'a' || a.w === 'o') && b.cat === 'PARTP') { pen += 2; why.push('«' + a.t + ' ' + b.t + '»: forse «' + (a.w === 'a' ? 'ha' : 'ho') + '»'); }
        if ((a.w === 'ha' || a.w === 'ho') && (b.cat === 'PREP' && !/^(da|di|a|in)$/.test(b.w) || b.cat === 'ART_IND' && false)) { pen += 0; }
        if (/^(è|ha|hanno|sono|ho|hai|abbiamo)$/.test(a.w) && /^(è|ha|hanno|sono|ho|hai|abbiamo)$/.test(b.w) && a.w !== b.w) { pen += 2; why.push('due ausiliari di fila'); } }
      // troppi «che» e catene di preposizioni
      const nChe = words.filter(x => x.w === 'che').length; if (nChe > 2) { pen += 1.5 * (nChe - 2); why.push('troppi «che»'); }
      for (let i = 1; i < words.length; i++) if ((words[i].cat === 'PREP' || words[i].cat === 'PREPART') && (words[i - 1].cat === 'PREP' || words[i - 1].cat === 'PREPART')) { pen += 2; why.push('due preposizioni di fila'); }
      // negazione doppia incoerente: «non» alla fine già coperta; «non» davanti a articolo + preposizione
      return { pen, why };
    }
    return { find, explain, analyze, penalty, tag, entries: E, version: '1.0' };
  }
  return { create, fold, version: '1.0' };
});
