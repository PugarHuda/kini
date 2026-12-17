// Keeps the page itself, so that Kini opens fast and can be installed. It does not
// keep answers of the chain: an old status shown as if it were live is the one
// thing this site must not do.
const CACHE = 'kini-3'

self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c => c.addAll(['./', 'lib/id.js', 'lib/suggest.js', 'lib/story.js', 'icon.svg'])).then(() => self.skipWaiting())))
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(names => Promise.all(names.filter(n => n.startsWith('kini-') && n !== CACHE).map(n => caches.delete(n)))).then(() => self.clients.claim())))
self.addEventListener('fetch', e => {
  const url = new URL(e.request.url)
  if (e.request.method !== 'GET' || url.origin !== location.origin || url.pathname.startsWith('/api/') || url.pathname.startsWith('/s/')) return
  e.respondWith(fetch(e.request).then(res => {
    if (res.ok) { const copy = res.clone(); caches.open(CACHE).then(c => c.put(e.request, copy)) }
    return res
  }).catch(() => caches.match(e.request, { ignoreSearch: true }).then(hit => hit ?? Response.error())))
})
