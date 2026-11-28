/* AFFINITY Fonti 0.1.0 — la rete si aggiorna da sola leggendo fonti pubbliche (quando il telefono è online).
 * Un registro ricorda cosa è già stato letto (per URL + impronta del contenuto): si legge solo ciò che è nuovo o cambiato.
 * Niente viene ricostruito: ogni lettura aggiunge parole e associazioni sopra ciò che la rete sa già.
 * Limiti onesti: serve internet; il sito deve consentire l'accesso dal browser (GitHub raw sì); ogni fonte ha il suo permesso d'uso. */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityFonti = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'affinity-fonti-v1', MAXB = 700000;
  function hash(s) { let h = 5381; for (let i = 0; i < s.length; i += 7) h = ((h << 5) + h + s.charCodeAt(i)) | 0; return (h >>> 0).toString(36) + '.' + s.length; }
  function cleanMd(t) {
    return t.replace(/^---\n[\s\S]*?\n---\n/, '').replace(/```[\s\S]*?```/g, ' ').replace(/<pre[\s\S]*?<\/pre>/g, ' ')
      .replace(/\{\{\s*\w+\(\s*"([^"]+)"[^)]*\)\s*\}\}/g, '$1').replace(/\{\{[^}]*\}\}/g, ' ').replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
      .replace(/`([^`]*)`/g, '$1').replace(/<[^>]+>/g, ' ').replace(/^\s*(#+|:::+|\|).*$/gm, '').replace(/[*_]{1,3}([^*_\n]+)[*_]{1,3}/g, '$1')
      .replace(/^\s*[-*+]\s+/gm, '').replace(/^\s*\d+\.\s+/gm, '');
  }
  function cleanPy(t) { // solo docstring: spiegazioni in inglese, non il codice
    const out = []; const re = /("""|''')([\s\S]*?)\1/g; let m;
    while ((m = re.exec(t))) { const d = m[2].split(/\n\s*(?:>>>|Args|Arguments|Parameters|Returns|Examples?|Raises|Doctest|:param)/)[0].replace(/\s+/g, ' ').trim(); if (d.split(' ').length >= 6) out.push(d); }
    return out.join('\n');
  }
  function clean(t, tipo) { if (tipo === 'md') return cleanMd(t); if (tipo === 'py') return cleanPy(t); return t; }

  function create(o) {
    const teach = o.teach, net = o.net, st = o.storage, F = o.fetch || (typeof fetch !== 'undefined' ? fetch.bind(globalThis) : null);
    let S = { v: 1, src: [], led: {} };
    try { const x = JSON.parse(st.getItem(KEY) || 'null'); if (x && x.v === 1) S = x; } catch (e) {}
    const save = () => { try { st.setItem(KEY, JSON.stringify(S)); } catch (e) {} };
    const has = u => S.src.some(s => s.url === u);
    function add(url, tipo, lingua, nome) { url = String(url).trim(); if (!/^https:\/\//.test(url) || has(url)) return false; S.src.push({ url, tipo: tipo || (/\.py$/i.test(url) ? 'py' : /\.(md|qmd)$/i.test(url) ? 'md' : 'txt'), lingua: lingua || 'it', nome: nome || url.split('/').pop() }); save(); return true; }
    function remove(url) { S.src = S.src.filter(s => s.url !== url); delete S.led[url]; save(); }
    /** aggiunge le fonti predefinite (fonti.json) senza duplicare quelle già note */
    function seed(list) { let n = 0; for (const x of list || []) if (add(x.url, x.tipo, x.lingua, x.nome)) n++; return n; }
    async function one(s) {
      if (!F) throw new Error('rete non disponibile');
      const r = await F(s.url); if (!r.ok) throw new Error('HTTP ' + r.status);
      let t = await r.text(); if (t.length > MAXB) t = t.slice(0, MAXB);
      const h = hash(t), prev = S.led[s.url];
      if (prev && prev.h === h) return { url: s.url, nome: s.nome, skip: true };
      const body = clean(t, s.tipo); if (body.length < 200) throw new Error('testo troppo corto dopo la pulizia');
      const res = await teach.teachAny(body, { noSave: false, minNew: 2, src: s.nome, noLM: s.lingua !== 'it' });
      S.led[s.url] = { h, at: Date.now(), sentences: res.sentences, newWords: res.newWords || 0 }; save();
      return { url: s.url, nome: s.nome, sentences: res.sentences, newWords: res.newWords || 0, observed: res.observed };
    }
    /** legge le fonti nuove o cambiate (al massimo `max` per volta). Restituisce il rapporto. */
    async function update(opt) {
      opt = opt || {}; const max = opt.max || 6, rep = { read: [], skipped: 0, errors: [], pending: 0 }; let n = 0;
      for (const s of S.src) {
        if (n >= max) { rep.pending++; continue; }
        try { const r = await one(s); if (r.skip) rep.skipped++; else { rep.read.push(r); n++; } if (opt.onProgress) opt.onProgress(s, r); }
        catch (e) { rep.errors.push({ nome: s.nome, errore: e.message }); }
      }
      S.last = Date.now(); save();
      if (rep.read.length && opt.save) try { opt.save(); } catch (e) {}
      return rep;
    }
    /** partenza automatica: al massimo una volta ogni `everyH` ore, in silenzio se offline */
    async function auto(opt) {
      opt = opt || {}; const every = (opt.everyH || 24) * 3600e3;
      if (S.last && Date.now() - S.last < every) return null;
      if (typeof navigator !== 'undefined' && navigator.onLine === false) return null;
      return update(opt);
    }
    const stats = () => ({ fonti: S.src.length, lette: Object.keys(S.led).length, ultima: S.last || 0, paroleNuove: Object.values(S.led).reduce((a, x) => a + (x.newWords || 0), 0) });
    return { add, remove, seed, update, auto, stats, list: () => S.src.map(s => Object.assign({}, s, { letta: S.led[s.url] || null })), clean };
  }
  return { create, clean, version: '0.1.0' };
});
