/* Ponte tra AFFINITY e il Neural Core. Non modifica il gioco: avvolge NeuralMemory.observe.
 * Ogni risposta con punteggio >= 85 rafforza il legame tra parola-obiettivo e risposta (apprendimento sul dispositivo).
 * Lo stato appreso si salva da solo (debounce) in AffinityStorage/localStorage. Testato nel gioco reale (Chrome headless): risolvere un enigma rafforza il legame obiettivo-indizi. */
(function (root, factory) { if (typeof module === 'object' && module.exports) module.exports = factory(); else root.AffinityNeuralBridge = factory(); })(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  const KEY = 'affinity-neural-state-v1';
  function install(o) {
    const net = o.net, mem = o.memory, st = o.storage, minScore = o.minScore || 85;
    let timer = null, n = 0;
    const save = () => { try { st.setItem(KEY, JSON.stringify(net.exportState())); } catch (e) {} };
    const later = () => { if (timer) return; timer = setTimeout(() => { timer = null; save(); }, 2000); };
    try { const raw = st.getItem(KEY); if (raw) net.importState(JSON.parse(raw)); } catch (e) { /* stato incompatibile: si riparte dal modello base */ }
    if (!mem || typeof mem.observe !== 'function' || mem.__neuralBridge) return { ok: false, reason: 'NeuralMemory.observe non disponibile' };
    const orig = mem.observe;
    mem.observe = function (puzzle, word, score, mode) {
      const r = orig.apply(this, arguments);
      try {
        if (puzzle && puzzle[2] && Number.isFinite(score) && score >= minScore) {
          const t = String(puzzle[2]), w = String(word);
          if (w.toLowerCase() !== t.toLowerCase()) { net.observe(t, w, 1, score / 100); n++; }   // parola diversa ma molto vicina all'obiettivo
          else if (score >= 95 && Array.isArray(puzzle[4])) {                                       // enigma risolto: gli indizi descrivono l'obiettivo
            const seen = new Set([t.toLowerCase()]); let k = 0;
            for (const clue of puzzle[4]) for (const tok of (String(clue).toLowerCase().match(/\p{L}{4,}/gu) || [])) {
              if (k >= 5 || seen.has(tok)) continue; seen.add(tok);
              const i = net.id(tok); if (i < 150 || net.edge(t, tok)) continue;                      // scarta parole molto frequenti e legami già noti
              net.observe(t, tok, 1, 0.4); k++;
            }
            n++;
          }
          later();
        }
      } catch (e) {}
      return r;
    };
    mem.__neuralBridge = true;
    return { ok: true, save, observed: () => n };
  }
  async function autostart(base) {
    if (typeof window === 'undefined' || window.AFFINITY_NEURAL_AUTOSTART === false) return null;
    const net = await window.AffinityNeural.load({ url: base || './neural/' });
    window.AffinityNeuralNet = net;
    const stg = window.AffinityStorage || window.localStorage;
    // Apprendimento incrementale: lo stato dell'utente non si butta mai. Se esce una base più nuova, si UNISCE (parole nuove + residui dove l'utente non ha ancora imparato).
    let baseVer = null;
    try {
      const r = await fetch((base || './neural/') + 'affinity-base-net.json'); if (r.ok) {
        const bj = await r.json(); baseVer = bj.savedAt || 'b1';
        const mine = stg.getItem(KEY);
        if (!mine) net.importState(bj);
        else { net.importState(JSON.parse(mine)); if (stg.getItem(KEY + ':base') !== baseVer) net.importState(bj, true); }
        stg.setItem(KEY + ':base', baseVer); stg.setItem(KEY, JSON.stringify(net.exportState()));
      }
    } catch (e) { /* nessuno stato di base: si parte dal modello iniziale */ }
    const res = install({ net, memory: typeof NeuralMemory !== 'undefined' ? NeuralMemory : window.NeuralMemory, storage: window.AffinityStorage || window.localStorage });
    document.addEventListener('visibilitychange', () => { if (document.hidden && res.save) res.save(); });
    return res;
  }
  return { install, autostart };
});
