/* Proforma web app: keep a copy so it opens with no internet.
   Online: always fetch the latest page first (updates arrive as usual).
   Offline or very slow: use the saved copy. Leaves /full/ alone. */
const CACHE = 'proforma-web-v4';
const FILES = ['./', './index.html', './apple-touch-icon-v7.png', './icon-192-v7.png', './icon-32-v7.png', './favicon-v7.ico', './manifest-v7.webmanifest'];
self.addEventListener('install', e => { e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES)).catch(() => {})); self.skipWaiting(); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith('proforma-web-') && k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', e => {
  const r = e.request; if (r.method !== 'GET') return;
  const u = new URL(r.url), base = new URL('./', self.registration.scope);
  if (u.origin !== base.origin || !u.pathname.startsWith(base.pathname) || u.pathname.startsWith(base.pathname + 'full/')) return;
  const nav = r.mode === 'navigate', key = nav ? './index.html' : r;
  e.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const net = fetch(r, { cache: 'no-store' }).then(res => { if (res.ok) cache.put(key, res.clone()); return res; });
    const slow = new Promise(res => setTimeout(res, 6000));
    try {
      const got = await Promise.race([net, slow]);
      if (got) return got;
      return (await cache.match(key, { ignoreSearch: true })) || await net;
    } catch {
      return (await cache.match(key, { ignoreSearch: true })) || (await cache.match('./index.html')) || Response.error();
    }
  })());
});
