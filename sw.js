/* AFFINITY — service worker: rete prima (sempre l'ultima versione), copia salvata solo se sei offline */
const C = 'affinity-app-v2';
function risorsaPubblica(url) {
  return url.origin === self.location.origin &&
    (/^\/(modules|data|diz|neural|legale)\//.test(url.pathname) ||
      ['/', '/index.html', '/manifest.json', '/app.webmanifest', '/apple-touch-icon.png',
        '/icon-192.png', '/icon-512.png'].includes(url.pathname)) &&
    [...url.searchParams.keys()].every(k => k === 'v');
}
function salvabile(r) {
  return r.status === 200 && !r.redirected && !/private|no-store/i.test(r.headers.get('cache-control') || '');
}
/* all'installazione salvo subito la pagina e i moduli, così funziona offline già dalla seconda apertura */
self.addEventListener('install', e => {
  self.skipWaiting();
  e.waitUntil((async () => {
    const c = await caches.open(C), O = self.location.origin;
    const put = async u => { try { const r = await fetch(u, { cache: 'reload' }); if (risorsaPubblica(new URL(u, O + '/')) && salvabile(r)) await c.put(O + new URL(u, O + '/').pathname, r.clone()); return r; } catch (x) { return null; } };
    await put('index.html'); const r0 = await put('manifest.json');
    try { const m = await (r0 ? r0.clone().json() : Promise.reject()); const fs = (m.modules || []).concat([].concat(...(m.blobs || []).map(b => b.files || [])));
      for (const f of fs) { if (f[1] && f[1] < 30e6) await put(f[0]); } } catch (x) {}
  })());
});
self.addEventListener('activate', e => e.waitUntil((async () => {
  await caches.delete('affinity-app-v1');
  await self.clients.claim();
})()));
const key = r => { const u = new URL(r.url); return u.origin + u.pathname; };
self.addEventListener('fetch', e => {
  const r = e.request;
  if (r.method !== 'GET' || r.headers.get('range') || r.headers.has('authorization') || !risorsaPubblica(new URL(r.url))) return;
  e.respondWith((async () => {
    try {
      const res = await fetch(r);
      if (res && salvabile(res)) {
        const len = +res.headers.get('content-length') || 0;
        if (len < 40e6) { const c = await caches.open(C); c.put(key(r), res.clone()).catch(() => {}); }
      }
      return res;
    } catch (err) {
      const c = await caches.open(C);
      const m = await c.match(key(r));
      if (m) return m;
      if (r.mode === 'navigate') { const i = (await c.match(self.location.origin + '/index.html')) || (await c.match(self.location.origin + '/')); if (i) return i; }
      throw err;
    }
  })());
});
