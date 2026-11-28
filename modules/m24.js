/* AFFINITY 1.44 — avviso di aggiornamento: se sul server c'è una versione nuova, compare una barra «Tocca per aggiornare». */
(function () {
  const mia = window.__AFFINITY_NEURAL_VER; if (!mia) return;
  let mostrato = false;
  async function controlla() {
    if (mostrato || document.hidden) return;
    try {
      const r = await fetch('manifest.json?c=' + Date.now(), { cache: 'no-store' });
      if (!r.ok) return; const m = await r.json();
      if (m.version && m.version !== mia) {
        mostrato = true;
        const b = document.createElement('button');
        b.textContent = '✨ Nuova versione pronta · tocca per aggiornare';
        b.style.cssText = 'position:fixed;left:12px;right:12px;bottom:calc(84px + env(safe-area-inset-bottom));z-index:2147483000;padding:12px 14px;border-radius:14px;border:1px solid #d9b46a;background:linear-gradient(180deg,#3b2d78,#241b52);color:#fff4d2;font:600 15px system-ui;box-shadow:0 8px 28px rgba(0,0,0,.5)';
        b.onclick = async () => { try { const ks = await caches.keys(); await Promise.all(ks.map(k => caches.delete(k))); const rg = await navigator.serviceWorker.getRegistrations(); await Promise.all(rg.map(x => x.update())); } catch (e) {} location.reload(); };
        document.body.appendChild(b);
      }
    } catch (e) {}
  }
  setTimeout(controlla, 15000); setInterval(controlla, 60000);
  document.addEventListener('visibilitychange', () => { if (!document.hidden) setTimeout(controlla, 1500); });
})();
