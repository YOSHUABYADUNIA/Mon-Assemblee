/* Service Worker — Gestion de l'Assemblée Locale
   Stratégie : cache d'abord (cache-first), puis réseau.
   Fonctionne hors ligne une fois la première visite effectuée. */

const CACHE_NAME = 'assemblee-locale-v1.4.0';
const APP_SHELL = [
  './',
  './index.html',
  './manifest.json',
  './icon.svg',
  './icon-maskable.svg',
  './supabase-config.js',
  './supabase-app.js'
];

// Installation : pré-chargement de la coquille de l'application
self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  );
});

// Activation : suppression des anciennes versions de cache
self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

// Récupération : cache d'abord, réseau en secours ; la réponse réseau est mise en cache
self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url);
  if (event.request.method !== 'GET') return;
  if (url.origin !== self.location.origin) return; // aucune ressource tierce mise en cache

  event.respondWith(
    caches.match(event.request, { ignoreSearch: true }).then((cached) => {
      if (cached) return cached;
      return fetch(event.request).then((response) => {
        if (!response || response.status !== 200 || response.type !== 'basic') return response;
        const copy = response.clone();
        caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
        return response;
      }).catch(() => {
        // Hors ligne : repli sur la page principale pour les navigations
        if (event.request.mode === 'navigate') return caches.match('./index.html');
      });
    })
  );
});
