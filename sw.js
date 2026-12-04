// Memorizza solo i file pubblici del gioco. Le API e la sessione restano fuori dalla cache.
const C = 'allusive-web-v1';
function risorsaPubblica(url) {
  return url.origin === self.location.origin &&
    (/^\/(gioco|modules|data|diz|neural|legale)\//.test(url.pathname) ||
      ['/', '/index.html', '/app.webmanifest', '/apple-touch-icon.png', '/icon-192.png', '/icon-512.png'].includes(url.pathname)) &&
    [...url.searchParams.keys()].every(k => k === 'v');
}
self.addEventListener('install', e => {
  e.waitUntil((async () => {
    const cache = await caches.open(C);
    await cache.addAll(['/', '/gioco/migrazione.js', '/gioco/flutter_bootstrap.js']);
    await self.skipWaiting();
  })());
});
self.addEventListener('activate', e => e.waitUntil((async () => {
  await caches.delete('affinity-app-v1');
  await caches.delete('affinity-app-v2');
  await self.clients.claim();
})()));
self.addEventListener('fetch', e => {
  const request = e.request;
  if (request.method !== 'GET' || request.headers.has('range') || request.headers.has('authorization')) return;
  const url = new URL(request.url);
  if (!risorsaPubblica(url)) return;
  const key = url.origin + url.pathname;
  e.respondWith((async () => {
    const cache = await caches.open(C);
    try {
      const response = await fetch(request);
      if (response.status === 200 && !response.redirected && !/private|no-store/i.test(response.headers.get('cache-control') || '')) {
        const saved = cache.put(key, response.clone()).catch(() => {});
        if (e.waitUntil) e.waitUntil(saved); else await saved;
      }
      return response;
    } catch (error) {
      const cached = await cache.match(key);
      if (cached) return cached;
      if (request.mode === 'navigate') {
        const home = await cache.match(url.origin + '/');
        if (home) return home;
      }
      throw error;
    }
  })());
});
