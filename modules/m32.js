/* AFFINITY 1.41 — invio automatico dei dati di gioco al server del proprietario.
   Trasparente: stato e interruttore nel pannello rete neurale. Invia solo i dati di gioco (statistiche, enigmi, giudizi, chat). */
(function () {
  const ST = () => { try { return window.localStorage } catch (e) { return null } };
  const get = (k) => { try { return ST().getItem(k) } catch (e) { return null } };
  const put = (k, v) => { try { ST().setItem(k, v) } catch (e) {} };
  let dev = get('affinity-dev-id');
  if (!dev) { dev = 'd' + Math.random().toString(36).slice(2, 8) + Date.now().toString(36).slice(-4); put('affinity-dev-id', dev); }
  const S = { last: +get('affinity-sync-last') || 0, err: '', busy: false, sig: get('affinity-sync-sig') || '', n: +get('affinity-sync-n') || 0 };
  const isOn = () => get('affinity-sync-off') !== '1';
  const sig = (str) => { let h = 5381; for (let i = 0; i < str.length; i++) h = ((h << 5) + h + str.charCodeAt(i)) | 0; return str.length + ':' + h; };
  const ago = (t) => { const m = Math.round((Date.now() - t) / 60000); return m < 1 ? 'pochi secondi fa' : m < 60 ? m + ' min fa' : Math.round(m / 60) + ' h fa'; };
  async function now(force) {
    if (S.busy || (!isOn() && !force)) return false;
    if (typeof navigator !== 'undefined' && navigator.onLine === false) { S.err = 'offline'; return false; }
    if (!window.__affBuildExport) return false;
    S.busy = true;
    try {
      const data = await window.__affBuildExport();
      data.dispositivo = dev; data.invio = S.n + 1;
      const body = JSON.stringify(data), sg = sig(JSON.stringify(Object.assign({}, data, { data: 0, invio: 0 })));
      if (!force && sg === S.sig) { S.busy = false; return false; }
      const r = await fetch('/api/fb', { method: 'POST', headers: { 'content-type': 'application/json' }, body, keepalive: body.length < 60000 });
      if (!r.ok) throw new Error('server ' + r.status);
      S.last = Date.now(); S.sig = sg; S.err = ''; S.n++;
      put('affinity-sync-last', String(S.last)); put('affinity-sync-sig', sg); put('affinity-sync-n', String(S.n));
      try { window.__affNeuRefresh && window.__affNeuRefresh() } catch (e) {}
      return true;
    } catch (e) { S.err = (e && e.message) || 'errore'; return false; }
    finally { S.busy = false; }
  }
  window.__affSync = {
    isOn, now, set(v) { put('affinity-sync-off', v ? '0' : '1'); },
    text() { return S.err ? 'ultimo tentativo non riuscito (' + S.err + ')' : S.last ? 'ultimo invio ' + ago(S.last) + ' · ' + S.n + ' invii' : 'nessun invio ancora'; }
  };
  setTimeout(() => now(false), 20000);
  setInterval(() => { if (!document.hidden) now(false); }, 90000);
  document.addEventListener('visibilitychange', () => { if (document.hidden) now(false); });
  window.addEventListener('online', () => setTimeout(() => now(false), 3000));
})();
