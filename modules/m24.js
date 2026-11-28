/* AFFINITY 1.41 — pulsante «Condividi AFFINITY» nel menu: foglio di condivisione di iOS (o copia del link). */
(function () {
  const URL_APP = location.origin + '/';
  async function condividi() {
    const d = { title: 'AFFINITY', text: 'Gioca con me ad AFFINITY: il gioco di associazioni di parole con una IA tutta italiana.', url: URL_APP };
    try { if (navigator.share) { await navigator.share(d); return; } } catch (e) { if (e && e.name === 'AbortError') return; }
    try { await navigator.clipboard.writeText(d.text + ' ' + d.url); alert('Link copiato: incollalo dove vuoi.'); }
    catch (e) { prompt('Copia questo link:', d.url); }
  }
  window.__affCondividi = condividi;
  function inserisci() {
    const dd = document.getElementById('uxDropdown');
    if (!dd || dd.querySelector('[data-condividi]')) return !!dd;
    const chiudi = dd.querySelector('.affClose'), b = document.createElement('button');
    b.setAttribute('data-condividi', '1'); b.textContent = '📤 Condividi AFFINITY'; b.addEventListener('click', condividi);
    dd.insertBefore(b, chiudi || null); return true;
  }
  let n = 0; const t = setInterval(() => { if (inserisci() || ++n > 60) clearInterval(t); }, 1000);
})();
