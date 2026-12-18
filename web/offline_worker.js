// Lets Cairn open and play without a connection.
//
// Network first: while online every file comes fresh from the server, so a
// new deploy is picked up at once and old and new app files never mix.
// Each successful answer is kept; when the network fails, or is silent for
// NETWORK_TIMEOUT_MS, the kept copy is used instead.
//
// Only files the page really loads are kept (about 9 MB), not the whole
// build: each browser needs just one of the bundled graphics engines.
'use strict';

const CACHE = 'cairn-offline-v1';
const NETWORK_TIMEOUT_MS = 4000;

// Needed to start the app at all; everything else is learned from the page.
const SHELL = ['./', 'index.html', 'flutter_bootstrap.js', 'manifest.json', 'favicon.png', 'icons/Icon-192.png'];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      .then((cache) => cache.addAll(SHELL))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      for (const key of await caches.keys()) {
        if (key !== CACHE) await caches.delete(key);
      }
      await self.clients.claim();
    })(),
  );
});

// The page sends the files it loaded before this worker was in control
// (the first visit), so they are kept too. It also asks for a refresh each
// time it comes back to the foreground.
self.addEventListener('message', (event) => {
  if (event.data && event.data.refresh) {
    event.waitUntil(refresh());
    return;
  }
  const urls = event.data && event.data.cache;
  if (!Array.isArray(urls)) return;
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      for (const url of urls) {
        if (new URL(url).origin !== self.location.origin || (await cache.match(url))) continue;
        try {
          const response = await fetch(url);
          if (response.status === 200) await cache.put(url, response);
        } catch (_) {
          // Offline or gone; it will be kept the next time it loads.
        }
      }
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET' || new URL(request.url).origin !== self.location.origin) return;

  const network = fetch(request);
  // Keep a copy of every complete answer. Range answers (206) can't be
  // stored; the full file arrives through the page's list instead.
  event.waitUntil(
    network
      .then(async (response) => {
        if (response.status === 200 && !request.headers.has('range')) {
          await (await caches.open(CACHE)).put(request, response.clone());
        }
      })
      .catch(() => {}),
  );
  event.respondWith(networkFirst(request, network));
});

// An installed app is often resumed rather than reloaded, so it may never
// fetch a new deploy and the kept copy goes stale. This fetches every kept
// file again, past the browser's HTTP cache, and replaces the kept copy
// only once all of them have arrived: a dropped connection can never leave
// old and new app files mixed.
let refreshing = null;
function refresh() {
  refreshing ??= (async () => {
    try {
      const cache = await caches.open(CACHE);
      const fresh = [];
      for (const request of await cache.keys()) {
        const response = await fetch(request.url, { cache: 'no-cache' });
        if (response.status !== 200) return;
        fresh.push([request, response]);
      }
      for (const [request, response] of fresh) await cache.put(request, response);
    } catch (_) {
      // Offline: keep what we have.
    } finally {
      refreshing = null;
    }
  })();
  return refreshing;
}

async function networkFirst(request, network) {
  try {
    return await withTimeout(network, NETWORK_TIMEOUT_MS);
  } catch (_) {
    const cache = await caches.open(CACHE);
    const navigation = request.mode === 'navigate';
    const kept =
      (await cache.match(request, { ignoreSearch: navigation })) ||
      (navigation ? await cache.match('./') : undefined);
    if (!kept) return network; // nothing kept: let the network answer, or fail, as it would have
    const range = request.headers.get('range');
    return range ? partial(kept, range) : kept;
  }
}

function withTimeout(promise, ms) {
  return Promise.race([
    promise,
    new Promise((_, reject) => setTimeout(() => reject(new Error('timeout')), ms)),
  ]);
}

/// Audio players (Safari's especially) ask for byte ranges; answer them from
/// the kept full file.
async function partial(response, range) {
  const body = await response.arrayBuffer();
  const size = body.byteLength;
  const match = /bytes=(\d*)-(\d*)/.exec(range);
  let start = 0;
  let end = size - 1;
  if (match && match[1]) {
    start = Number(match[1]);
    if (match[2]) end = Math.min(Number(match[2]), size - 1);
  } else if (match && match[2]) {
    start = Math.max(0, size - Number(match[2])); // "bytes=-N": the last N bytes
  }
  return new Response(body.slice(start, end + 1), {
    status: 206,
    headers: {
      'Content-Type': response.headers.get('Content-Type') || 'application/octet-stream',
      'Content-Range': `bytes ${start}-${end}/${size}`,
      'Content-Length': String(end - start + 1),
      'Accept-Ranges': 'bytes',
    },
  });
}
