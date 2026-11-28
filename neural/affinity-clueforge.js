/* AFFINITY ClueForge 0.1
 * Motore di frasi: trasforma voci di dizionario (definizioni, esempi, iperonimi, sinonimi) in indizi italiani,
 * li ordina dal più oscuro al più chiaro e sceglie i 5 che restringono di più la risposta.
 * Nessun testo inventato: ogni indizio è ricavato da una voce reale e porta con sé la sua provenienza.
 * Dipende (facoltativo) da AffinityNeural (sinonimi coerenti) e AffinityPuzzles (valutatore di ambiguità).
 */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityClueForge = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const BAD_TAGS = new Set(['figuratively', 'archaic', 'rare', 'literary', 'slang', 'pejorative', 'form-of', 'toponymic', 'demonimo', 'forestierismo', 'familiare', 'dialectal', 'regional', 'obsolete', 'vulgar', 'informal', 'dated', 'colloquial', 'per antonomasia', 'diritto', 'metrica', 'araldica', 'heraldry', 'regionalismo', 'gergale', 'volgare', 'raro', 'antico', 'obsoleto', 'letterario', 'popolare', 'spregiativo', 'estensivo', 'broadly']);
  const TOPIC_IT = { botany: 'botanica', zoology: 'zoologia', color: 'colori', geography: 'geografia', music: 'musica', food: 'cucina', cooking: 'cucina', medicine: 'medicina', physics: 'fisica', chemistry: 'chimica', astronomy: 'astronomia', anatomy: 'anatomia', geology: 'geologia', sports: 'sport', soccer: 'calcio', mathematics: 'matematica', computing: 'informatica', 'computer science': 'informatica', architecture: 'architettura', clothing: 'abbigliamento', transport: 'trasporti', agriculture: 'agricoltura', mythology: 'mitologia', religion: 'religione', history: 'storia', law: 'diritto', economics: 'economia', meteorology: 'meteorologia', biology: 'biologia', ornithology: 'ornitologia', ichthyology: 'ittiologia', entomology: 'entomologia' };
  const BAD_TOPICS = new Set(['heraldry', 'chemistry', 'law', 'metrics', 'linguistics', 'grammar', 'philately', 'numismatics']);
  const STOP = new Set('il lo la i gli le un uno una di a da in con su per tra fra e o ma che chi cui non si se ci è sono ha hanno del dello della dei degli delle al allo alla ai agli alle dal dallo dalla dai dagli dalle nel nello nella nei negli nelle sul sullo sulla sui sugli sulle come più meno molto anche'.split(' '));
  const TOK = /[\p{L}\p{M}]+/gu;
  const lc = s => String(s || '').toLocaleLowerCase('it');
  const words = s => (lc(s).match(TOK) || []);
  const lf = s => { s = String(s || '').trim(); return s ? s[0].toLocaleLowerCase('it') + s.slice(1) : s; };
  const cap = s => { s = s.trim(); return s ? s[0].toLocaleUpperCase('it') + s.slice(1) : s; };
  const dot = s => /[.!?…»"]$/.test(s.trim()) ? s.trim() : s.trim() + '.';
  function tidy(s) {
    return String(s || '').replace(/\s*\([^)]*\)/g, '').replace(/\[[^\]]*\]/g, '').replace(/(\p{L})'\s+(?=\p{L})/gu, "$1'").replace(/\s+([,.;:!?])/g, '$1').replace(/\s{2,}/g, ' ').trim();
  }
  /** radice per riconoscere il bersaglio e le sue forme flesse/derivate nel testo (parole corte: solo uguaglianza) */
  function stemOf(w) { w = lc(w).replace(/[^\p{L}]/gu, ''); if (!w) return null; if (w.length <= 4) return { s: w, exact: true }; return { s: w.slice(0, Math.max(4, w.length - 2)), exact: false }; }
  const stemsFor = (target, extra) => [stemOf(target)].concat((extra || []).map(stemOf)).filter(Boolean);
  const hit = (t, st) => st.exact ? t === st.s : (t.startsWith(st.s) || (st.s.length >= 5 && t.includes(st.s)));
  function leaks(text, target, extra) {
    const stems = stemsFor(target, extra);
    for (const t of words(text)) for (const st of stems) if (hit(t, st)) return true;
    return false;
  }
  function mask(text, target, extra) {
    const stems = stemsFor(target, extra);
    return text.replace(TOK, t => { const l = lc(t); for (const st of stems) if (hit(l, st)) return '____'; return t; });
  }
  const badSense = s => (s.t || []).some(t => BAD_TAGS.has(lc(t))) || (s.o || []).some(t => BAD_TOPICS.has(lc(t)));
  function mainSenses(entry) {
    const out = [];
    for (const s of entry.s || []) { if (badSense(s)) continue; const g = (s.g || []).map(tidy).filter(x => x.length >= 8); if (!g.length) continue; out.push({ gloss: g[0], examples: (s.e || []).map(tidy).filter(Boolean), topics: s.o || [] }); if (out.length >= 3) break; }
    const NICHE = new Set(['soccer', 'sports', 'sport', 'tennis', 'basketball', 'baseball', 'cycling', 'chess', 'card games', 'games', 'military', 'nautical', 'aviation', 'hunting']);
    out.sort((a, b) => (a.topics.some(t => NICHE.has(lc(t))) ? 1 : 0) - (b.topics.some(t => NICHE.has(lc(t))) ? 1 : 0));
    return out.slice(0, 2);
  }
  /** "posata dotata di rebbi per prendere il cibo" -> {head:'posata', rest:'dotata di rebbi per prendere il cibo'} */
  function splitGloss(g) {
    const m = g.match(/^(?:(?:un[oa]?|il|lo|la|i|gli|le)\s+|l')?([\p{L}' -]{3,40}?)\s+((?:che|con|dotat[oaie]|usat[oaie]|utilizzat[oaie]|formát[oaie]|formato|composto|composta|per|di|in|a|da)\b.+)$/u);
    if (!m) return null;
    const head = m[1].trim(), rest = m[2].trim();
    if (head.split(' ').length > 3 || rest.length < 10 || /^(non|in|senza|che|chi|di|a|da)\b/i.test(head)) return null;
    return { head, rest };
  }
  /** Controllo qualità di un indizio (0.88). Scarta frasi rotte, nomi propri, categorie vaghe e testi già bocciati dai giocatori. */
  const VAGUE_CAT = new Set(['essere', 'serie', 'figura', 'espressione', 'cosa', 'tipo', 'genere', 'parte', 'insieme', 'elemento', 'oggetto', 'fatto', 'condizione', 'qualità', 'forma', 'modo', 'periodo', 'caratteristica', 'denominazione', 'seguito', 'individuo', 'carattere', 'complesso', 'persona', 'azione', 'atto', 'sostanza', 'stato', 'effetto', 'insieme', 'unione', 'massaia', 'ciò', 'tempo', 'procedimento', 'registrazione', 'primo', 'interesse', 'responsabilità', 'affabilità', 'trisavolo', 'esecutore', 'screzio', 'umano', 'fatto', 'attività', 'mezzo', 'rapporto', 'stato', 'sistema', 'processo', 'concetto', 'idea', 'luogo', 'momento', 'ambito', 'settore']);
  // REGOLA LESSICALE (Andrei, 28/11): un indizio è una frase da enigma, non una voce di schedario. Mai etichette («Categoria:», «Definizione:»,
  // «Più in dettaglio:», «Un altro modo per dirlo:»…) e mai frasi da statistica («Spesso compare con…», «Tra le sue parole vicine…»).
  const META_LABEL = /^(categoria|definizione|più in dettaglio|un altro modo|il suo contrario|appartiene all'ambito|spesso compare|tra le sue parole|pensa a|in un altro uso|completa la frase|sta all'incrocio|è ciò che hanno|se unisci|lo associ)/i;
  const GEO_TXT = /\b(regione chiamata|sigla [A-Z]{2}|targhe|capoluogo|stato (in|dell|del|nel)|capitale|comuni|abitanti|chilometri|confina|(si trova|situat[ao]|sorge)\s+(in|nel|nella|nell'|a)\s+(europa|africa|asia|america|oceania|italia|[a-z]+ (centrale|settentrionale|meridionale|orientale|occidentale))|nell'italia|in europa)\b/i;
  function clueOk(type, text, target, o) {
    o = o || {}; text = String(text || '');
    if (type === 'incrocio' || type === 'esempio' || /^Completa la frase/i.test(text)) return false;   // (0.5.1) niente indizi «Completa la frase» (richiesta di Andrei)
    if (GEO_TXT.test(text)) return false;
    if (META_LABEL.test(text) || /^[^.»«]{3,30}:\s/.test(text)) return false;
    if (/\b(capitale|confina con|si estende per|chilometri quadrati|abitanti|si trova (in|nel|nella|nell')\s+(europa|africa|asia|america|oceania|italia|regione))\b/i.test(text) || (type === 'ambito' && /geografia/i.test(text))) return false; // luoghi sospesi (0.99.4)   // REGOLA LESSICALE (0.6.0): niente etichette da schedario
    if (type === 'fatto' && (/\d/.test(text) || /^(Include i comuni|Il territorio comprende|Si estende per)/i.test(text))) return false;   // (0.6.1) niente numeri né elenchi di paesini (feedback n.6)
    if (o.badTexts && o.badTexts.has(lc(text).replace(/[^\p{L}]/gu, ''))) return false;
    if (type === 'categoria') { const h = lc(text.replace(/^Rientra nella categoria\s*/i, '').replace(/[«»]/g, '')).replace(/[^\p{L} ]/gu, '').trim(); if (VAGUE_CAT.has(h) || /originario/.test(h)) return false; if (o.net && o.net.sim && h && !h.includes(' ') && !((o.net.sim(target, h) || 0) >= 0.35)) return false; }
    if (type === 'esempio') {
      const m = text.match(/«(.*)»/s), sent = (m ? m[1] : text).trim();
      if (!sent.includes('____')) return false;
      if (/[\/;?]|[()]|\d/.test(sent)) return false;
      const toks = sent.match(/[\p{L}']+/gu) || [];
      if (toks.length < 5 || toks.length > 16) return false;
      for (let i = 1; i < toks.length; i++) { const t = toks[i]; if (t === '____') continue; if (/^\p{Lu}/u.test(t)) { const prev = sent.slice(0, sent.indexOf(t)).trimEnd(); if (!/[.!?]$/.test(prev)) return false; } if (t.length >= 2 && t === t.toUpperCase() && /\p{L}/u.test(t)) return false; }
      if (o.net && o.net.id) for (const t of toks) { const l = lc(t).replace(/'$/, ''); if (l.length < 4 || l === '____') continue; const id = o.net.id(l); if (id < 0 || id >= 70000) return false; }
    }
    return true;
  }
  /** raccoglie gli indizi candidati: {type, text, reveal (1 oscuro … 5 quasi risposta), src} */
  let WN = null; const setWordnet = m => { WN = m || null; };
  function candidates(entry, target, o) {
    o = o || {};
    const accepted = o.accepted || [];
    const out = [], seen = new Set();
    const add = (type, text, reveal, src) => {
      text = cap(dot(text)); const key = lc(text).replace(/[^\p{L}]/gu, '');
      if (!key || seen.has(key) || text.length < 12 || text.length > 190) return;
      if (leaks(text, target, accepted)) return;
      if (!clueOk(type, text, target, o)) return;
      seen.add(key); out.push({ type, text, reveal, src });
    };
    const senses = mainSenses(entry);
    if (!senses.length) return out;
    // (1.29) senso più vicino al bersaglio secondo la rete: evita «rissa = gabbiano», «miseria = pianta», «rettile = vegetale»
    if (senses.length > 1 && o.net && o.net.sim) {
      const sc = x => { let m = 0; for (const w of words(x.gloss)) { if (w.length < 5 || STOP.has(w) || leaks(w, target, accepted)) continue; const v = o.net.sim(target, w); if (v != null && v > m) m = v; } return m; };
      const sa = senses.map(sc); if (sa[1] - sa[0] > 0.08) senses.reverse();
    }
    const s0 = senses[0];
    // ambito (argomento)
    const TOPIC_ART = { botanica: 'la botanica', zoologia: 'la zoologia', geografia: 'la geografia', cucina: 'la cucina', anatomia: "l'anatomia", musica: 'la musica', ornitologia: "l'ornitologia", ittiologia: "l'ittiologia", entomologia: "l'entomologia", geologia: 'la geologia', abbigliamento: "l'abbigliamento", trasporti: 'i trasporti', mitologia: 'la mitologia', colori: 'i colori' };
    const TOPIC_OK = new Set(['botanica', 'zoologia', 'geografia', 'cucina', 'anatomia', 'musica', 'ornitologia', 'ittiologia', 'entomologia', 'geologia', 'abbigliamento', 'trasporti', 'mitologia', 'colori']);
    const topic = (s0.topics || []).map(t => TOPIC_IT[lc(t)]).filter(x => x && TOPIC_OK.has(x))[0];
    const nSens = (entry.s || []).filter(x => !badSense(x)).length;
    if (topic && nSens <= 1) add('ambito', 'Ha a che fare con ' + (TOPIC_ART[topic] || topic) + '.', 1, 'senso1.topic');
    // esempi con la parola nascosta
    for (const ex of s0.examples.slice(0, 3)) {
      const w = words(ex).length; if (w < 4 || w > 22) continue;
      const m = mask(ex, target, accepted); if (!m.includes('____')) continue;
      add('esempio', 'Completa la frase: «' + m.replace(/[.!?]+$/, '') + '»', 2, 'senso1.esempio');
    }
    // iperonimo
    for (const h of (entry.hypernyms || []).slice(0, 2)) { if (/[()]/.test(h) || h.split(' ').length > 3 || (o.net && !((o.net.sim(target, lc(h)) || 0) >= 0.35 && (o.net.sim(target, lc(h)) || 0) < 0.62))) continue; add('categoria', 'Rientra nella categoria «' + lf(h) + '».', 3, 'iperonimo'); }
    // (0.8) tipo di, da WordNet italiano (MultiWordNet CC BY 3.0 + WordNet 3.0): solo se la rete conferma il legame
    { const w = WN && WN[lc(target)]; if (w && w.h) for (const h of w.h.slice(0, 2)) { if (o.net && !((o.net.sim(target, h) || 0) >= 0.4)) continue; add('categoria', 'Rientra nella categoria «' + lf(h) + '».', 3, 'wordnet.iperonimo'); } }
    // definizione spezzata e intera
    const sp = entry.p === 'noun' ? splitGloss(s0.gloss) : null;
    // (0.4.1) la testa della definizione fa da categoria solo se è una parola sola e concreta; «Più in dettaglio» è tolto (ripeteva la definizione)
    if (sp && sp.head.split(' ').length === 1 && sp.head.length >= 5 && (!o.net || (o.net.sim(target, lc(sp.head)) || 0) >= 0.35)) add('categoria', 'Rientra nella categoria «' + lf(sp.head) + '».', 3, 'senso1.testa');
    // (0.6.0) «Più in dettaglio» tolto: ripeteva la definizione e non è una frase da enigma
    add('definizione', cap(s0.gloss), 5, 'senso1.glossa');
    // fatti strutturati (confini, sigle, capoluoghi…): {t: testo, r: rivelazione 1-5}
    for (const f of entry.facts || []) if (f && f.t) add('fatto', f.t, f.r || 3, 'fatto');
    // secondo senso come indizio obliquo
    // (0.4.0) niente indizi «obliquo»: un secondo senso confonde invece di guidare
    // sinonimi/contrari coerenti
    const single = (entry.s || []).filter(s => !badSense(s)).length <= 1;
    const syns = (entry.synonyms || []).filter(x => !/[()]/.test(x) && x.split(' ').length <= 2 && !leaks(x, target, accepted));
    const keep = syns.filter(x => o.net ? o.net.sim(target, lc(x)) >= (single ? 0.45 : (o.minSynMulti == null ? 0.7 : o.minSynMulti)) : single);
    if (keep.length) add('sinonimi', 'Si dice anche ' + keep.slice(0, 3).map(x => '«' + lf(x) + '»').join(', ') + '.', 4, 'sinonimi');
    const ants = (entry.antonyms || []).filter(x => !/[()]/.test(x) && x.split(' ').length <= 2 && !leaks(x, target, accepted) && (!o.net || (o.net.sim(target, lc(x)) || 0) >= 0.35));
    if (ants.length && single) add('contrario', 'È il contrario di «' + lf(ants[0]) + '».', 4, 'contrari');
    // (0.5.0) conoscenza acquisita dalla rete: parole che stanno attorno al bersaglio da contesti diversi
    // «intersecare» = due vicini lontani tra loro ma entrambi vicini al bersaglio restringono la risposta
    if (o.net && o.net.neighbors) {
      try {
        const seenL = new Set(); const nb = []; const dup = new Set([...(entry.synonyms || []), ...(entry.antonyms || []), ...(entry.hypernyms || [])].map(x => lc(String(x)))); for (const c of out) for (const w of (lc(c.text).match(/\p{L}{4,}/gu) || [])) dup.add(w);
        for (const x of o.net.neighbors(target, 40)) {
          const w = x.word; if (!w || !/^[a-zàèéìòù]{4,13}$/.test(w) || !/[aeiouàèéìòù]$/.test(w) || /ue$|ee|oo|ou|th|sh|ck|ght|[wkxyj]/.test(w) || dup.has(w) || leaks(w, target, accepted)) continue;
          const id = o.net.id(w); if (id < 0 || id >= 70000) continue;
          const st = w.slice(0, 5); if (seenL.has(st) || (x.score != null && x.score < 0.65) || o.net.id(w) >= 20000) continue; seenL.add(st); nb.push(w);
        }
        if (nb.length >= 4) {
          const A = nb[0]; let B = null;
          for (const w of nb.slice(1)) { const sm = o.net.sim(A, w); if (sm != null && sm >= 0.15 && sm < 0.4) { B = w; break; } }
          const rest = nb.filter(w => w !== A && w !== B);
          const h = (target.length * 7 + target.charCodeAt(0)) % 3;
          if (false && B) add('incrocio', ['Sta a metà strada tra «' + A + '» e «' + B + '».', 'Mette insieme due idee: «' + A + '» e «' + B + '».', 'Se pensi a «' + A + '» e a «' + B + '», ci sei vicino.'][h], 3, 'rete.incrocio');
          if (rest.length >= 3) add('vicini', ['Richiama l\'idea di «' + rest[0] + '», «' + rest[1] + '» e «' + rest[2] + '».', 'Fa pensare a «' + rest[0] + '», «' + rest[1] + '» e «' + rest[2] + '».', 'Evoca «' + rest[0] + '», «' + rest[1] + '» e «' + rest[2] + '».'][h], 3.5, 'rete.vicini');
        }
      } catch (e) {}
    }
    return out;
  }
  const overlap = (a, b) => { const x = new Set(words(a).filter(w => !STOP.has(w) && w.length > 3)), y = new Set(words(b).filter(w => !STOP.has(w) && w.length > 3)); if (!x.size || !y.size) return 0; let n = 0; for (const w of x) if (y.has(w)) n++; return n / Math.min(x.size, y.size); };
  /** sceglie 5 indizi: ordine di rivelazione crescente, tipi diversi, poca ridondanza, massima specificità secondo il valutatore */
  function select(target, cand, o) {
    o = o || {}; const P = o.puzzles, count = o.count || 5;
    if (cand.length < count) return null;
    const pool = cand.slice().sort((a, b) => a.reveal - b.reveal);
    const cheap = set => {
      const ord = set.slice().sort((a, b) => a.reveal - b.reveal);
      let score = new Set(ord.map(c => c.type)).size * 0.6;
      // (0.6.1) nessuna parola significativa ripetuta in due indizi (es. «burrasca» due volte)
      { const bag = new Map(); for (const c of ord) for (const w of new Set((lc(c.text).match(/[\p{L}]{5,}/gu) || []).filter(w => !STOP.has(w) && !/^(rientra|categoria|richiama|evoca|pensi|metà|strada|mette|insieme|idee|ricorda|dice|anche|contrario|definizione)/.test(w)))) bag.set(w, (bag.get(w) || 0) + 1); for (const n of bag.values()) if (n > 1) score -= 5 * (n - 1); }
      for (let i = 0; i < ord.length; i++) for (let j = i + 1; j < ord.length; j++) score -= 3 * overlap(ord[i].text, ord[j].text);
      score -= Math.max(0, ord[0].reveal - 2.6) * 2; score += Math.min(ord[ord.length - 1].reveal, 5) * 0.25;
      if (o.typeWeight) for (const c of ord) score += o.typeWeight[c.type] || 0;
      // struttura (0.4.0): si parte dal contesto (ambito/categoria/esempio), si chiude con un indizio quasi risolutivo,
      // niente due tipi uguali di fila, la rivelazione non scende mai, e ogni passo deve aggiungere informazione
      const OPEN = { ambito: 1, categoria: 1, esempio: 1, fatto: 0.5 };
      score += (OPEN[ord[0].type] || -2.5) * 1.5;
      for (let i = 1; i < ord.length; i++) {
        if (ord[i].type === ord[i - 1].type) score -= 2.5;
        if (ord[i].reveal - ord[i - 1].reveal < 0.5) score -= 1;
      }
      const lastR = ord[ord.length - 1].reveal; if (lastR < 4) score -= (4 - lastR) * 2;
      if (ord.filter(c => c.type === 'definizione').length && ord[ord.length - 1].type !== 'definizione' && ord[ord.length - 1].type !== 'sinonimi' && ord[ord.length - 1].type !== 'tratto') score -= 1.5;
      return { score, ord };
    };
    const all = [];
    const rec = (start, cur) => {
      if (cur.length === count) { all.push(cheap(cur)); return; }
      for (let i = start; i < pool.length; i++) { cur.push(pool[i]); rec(i + 1, cur); cur.pop(); }
    };
    if (pool.length > 12) pool.length = 12;
    rec(0, []);
    all.sort((a, b) => b.score - a.score);
    // il valutatore (più costoso) guarda solo le migliori combinazioni
    const best = { score: -1e9, set: null };
    for (const c of all.slice(0, o.top || (o.autore ? 30 : 12))) {
      let risk = 0.5, score = c.score;
      if (o.autore) { try { score += (o.autore.score(target, c.ord.map(x => x.text)) - 0.5) * 8; } catch (e) {} }
      if (P) { try { const r = P.assess(target, c.ord.map(x => x.text)); if (r && r.risk != null) { risk = r.risk; if (r.ranks && r.ranks.length) score -= Math.log10(1 + r.ranks[r.ranks.length - 1]) * 0.8; } } catch (e) {} }
      score -= risk * 4;
      if (score > best.score) { best.score = score; best.set = { score, ord: c.ord, risk }; }
    }
    return best.set;
  }
  /** API: forge(target, entries, {net, puzzles, accepted}) */
  function forgeOne(target, e, o) {
    const uniq = []; const seen = new Set();
    for (const c of candidates(e, target, o)) { const k = lc(c.text); if (!seen.has(k)) { seen.add(k); uniq.push(c); } }
    if (uniq.filter(c => !/^rete\./.test(c.src)).length < 3) return { ok: false, reason: 'servono almeno 3 indizi dal dizionario, oltre a quelli della rete', candidates: uniq };
    // coerenza: ogni parola tra «» deve restare legata al bersaglio, altrimenti l'indizio non restringe nulla
    if (o.net && o.net.sim) for (let i = uniq.length - 1; i >= 0; i--) { const u = uniq[i]; if (!/^(categoria|contrario|sinonimi)$/.test(u.type)) continue; const ks = (u.text.match(/«([^»]+)»/g) || []).map(x => lc(x.slice(1, -1))); if (ks.some(k => !k.includes(' ') && !((o.net.sim(target, k) || 0) >= 0.15))) uniq.splice(i, 1); }
    // coerenza di senso (feedback 010: «rettile» = vegetale + serpente, «rissa» = gabbiano + lite): con più voci o più sensi,
    // ogni sinonimo/categoria/contrario deve stare vicino alla parola chiave della definizione scelta, altrimenti si scarta l'enigma
    if (o.net && o.net.sim) {  // (1.29) sempre, anche con un solo senso: sinonimi e categorie vengono da fonti che non conoscono il senso
      const g0 = (mainSenses(e)[0] || {}).gloss || '', GW = new Set(['di', 'che', 'del', 'della', 'dei', 'delle', 'il', 'la', 'lo', 'un', 'una', 'in', 'per', 'con', 'su', 'da', 'e', 'o', 'chi', 'ciò', 'cosa', 'parte', 'tipo', 'genere', 'insieme', 'si', 'è']);
      const head = (lc(g0).match(/[a-zàèéìòù]{4,}/g) || []).filter(w => !GW.has(w))[0];
      if (head && (o.net.sim(target, head) != null) && (o.net.sim(target, head) || 0) < 0.12 && uniq.some(u => /^(sinonimi|categoria|contrario)$/.test(u.type))) return { ok: false, reason: 'senso lontano: la definizione parla di «' + head + '», la rete associa la parola ad altro', candidates: uniq };
      if (head) for (let i = uniq.length - 1; i >= 0; i--) { const u = uniq[i]; if (!/^(sinonimi|categoria|contrario)$/.test(u.type)) continue; const ks = (u.text.match(/«([^»]+)»/g) || []).map(x => lc(x.slice(1, -1))).filter(k => !k.includes(' ')); if (ks.some(k => (o.net.sim(head, k) || 0) < 0.2 && (o.net.sim(target, k) || 0) < 0.45)) uniq.splice(i, 1); }
      if (uniq.some(u => u.type === 'ambito') && (o.nEntries || 1) > 1) return { ok: false, reason: 'più voci: l\'ambito è ambiguo', candidates: uniq };
    }
    const typeCount = new Set(uniq.map(c => c.type)).size;
    if (uniq.length < 5 || typeCount < 3) return { ok: false, reason: 'materiale insufficiente (' + uniq.length + ' indizi, ' + typeCount + ' tipi)', candidates: uniq };
    const best = select(target, uniq, o);
    if (!best) return { ok: false, reason: 'nessuna combinazione valida', candidates: uniq };
    const clues = best.ord.map(c => c.text);
    let assessment = null; if (o.puzzles) { try { assessment = o.puzzles.assess(target, clues); } catch (e2) {} }
    return { ok: true, target, pos: e.p, clues, used: best.ord.map(c => ({ type: c.type, src: c.src, reveal: c.reveal })), risk: best.risk, score: best.score, assessment, status: 'unverified', source: 'clueforge_wikizionario', candidates: uniq };
  }
  /** API: forge(target, entries, {net, puzzles, accepted}) */
  function forge(target, entries, o) {
    o = o || {};
    const list = (Array.isArray(entries) ? entries : [entries]).filter(e => e && lc(e.w) === lc(target) && (e.p === 'noun' || e.p === 'adj') && !(e.s || []).every(s => (s.t || []).includes('form-of')));
    // (0.7.0) luoghi (città, stati, fiumi…) sospesi: gli indizi dal dizionario erano troppo poveri (elenchi di paesini, nomi che rivelano altri luoghi)
    const GEO = e => (e.facts || []).some(f => /confina|capitale|sigla|comuni|si trova (in|nel)|abitanti|chilometri/i.test(String(f && f.t))) || (e.s || []).some(x => (x.topics || []).some(t => /geograf|toponom|comun|region|provinc|stati|idrograf|orograf/i.test(String(t)))) || (e.s && e.s[0] && /^(città|comune|capoluogo|stato|provincia|regione|isola|fiume|monte|lago|località|villaggio|frazione|territorio)\b/i.test(String((e.s[0].g || [])[0] || e.s[0].gloss || '')));
    if (list.length && list.some(GEO)) return { ok: false, reason: 'luoghi sospesi: indizi da migliorare', candidates: [] };
    let best = null, reason = 'nessuna voce utilizzabile';
    for (const e of list) { const r = forgeOne(target, e, Object.assign({}, o, { nEntries: list.length })); if (r.ok && (!best || r.score > best.score)) best = r; else if (!r.ok) reason = r.reason; }
    return best || { ok: false, reason, candidates: [] };
  }
  return { forge, setWordnet, candidates, select, leaks, mask, tidy, splitGloss, clueOk, version: '0.8.1' };
});
