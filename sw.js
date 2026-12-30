/* Service Worker — Mon Assemblée
   Réseau prioritaire, cache de secours pour l'app shell.
   Le cache est limité à cette application et versionné à chaque release. */

const CACHE_NAME = 'mon-assemblee-premium-v2.2.0';
const LEGACY_CACHE_NAME = 'assemblee-locale-v1.5.0';
const APP_SCOPE = new URL('./', self.location.href).pathname;
const APP_SHELL = [
  './',
  './index.html',
  './manifest.json',
  './icon.svg',
  './icon-maskable.svg',
  './supabase-config.js',
  './supabase-app.js',
  './native-bridge.js',
  './vendor/supabase.js'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((key) => key === LEGACY_CACHE_NAME || key.startsWith('mon-assemblee-'))
          .filter((key) => key !== CACHE_NAME)
          .map((key) => caches.delete(key))
      )
    ).then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);

  if (request.method !== 'GET' || url.origin !== self.location.origin || !url.pathname.startsWith(APP_SCOPE)) return;

  event.respondWith(
    fetch(request).then((response) => {
      if (response && response.status === 200 && response.type === 'basic') {
        const copy = response.clone();
        caches.open(CACHE_NAME)
          .then((cache) => cache.put(request, copy))
          .catch(() => {});
      }
      return response;
    }).catch(() =>
      caches.open(CACHE_NAME).then((cache) =>
        cache.match(request, { ignoreSearch: true }).then((cached) => {
          if (cached) return cached;
          if (request.mode === 'navigate') return cache.match('./index.html');
          return Response.error();
        })
      )
    )
  );
});
