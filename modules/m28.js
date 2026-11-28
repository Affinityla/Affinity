/* AFFINITY 1.45 — vibrazione tattile quando indovini la parola (iPhone con iOS 17.4+ tramite interruttore nascosto; Android con vibrate). */
(function () {
  let lab = null, ultimo = 0;
  function prepara() {
    if (lab || !document.body) return;
    lab = document.createElement('label'); lab.setAttribute('aria-hidden', 'true');
    lab.style.cssText = 'position:fixed;left:-200px;top:-200px;width:1px;height:1px;opacity:0;pointer-events:none;overflow:hidden';
    const i = document.createElement('input'); i.type = 'checkbox'; i.setAttribute('switch', ''); lab.appendChild(i); document.body.appendChild(lab);
  }
  function tocco() { try { prepara(); lab && lab.click(); } catch (e) {} }
  function successo() {
    if (Date.now() - ultimo < 1200) return; ultimo = Date.now();
    try { if (navigator.vibrate) navigator.vibrate([25, 40, 25, 40, 70]); } catch (e) {}
    tocco(); setTimeout(tocco, 90); setTimeout(tocco, 190);
  }
  window.__affHaptic = successo;
  function guarda() {
    const r = document.getElementById('result'); if (!r) return false;
    new MutationObserver(() => { if (/CONNESSIONE TROVATA/i.test(r.innerText || r.textContent || '')) successo(); }).observe(r, { childList: true, characterData: true, subtree: true, attributes: true });
    return true;
  }
  let n = 0; const t = setInterval(() => { if (guarda() || ++n > 60) clearInterval(t); }, 500);
  document.addEventListener('touchstart', prepara, { once: true, passive: true });
})();
