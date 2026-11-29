// The game's service worker: it keeps every file of the game, so the game starts and plays offline (docs/specs/site/14-pwa.md).
// tools/write-service-worker.js writes VERSION and PRECACHE above this line, from the built site.
// The game has no server: unlike a site, nothing here goes to the network once a version is kept.

const CACHE_PREFIX = "rockfaller-";
const CACHE = CACHE_PREFIX + VERSION;
const SKIP_WAITING = "skipWaiting";

/** A kept file's address in the cache: its revision changes with its content. */
function keyOf({ url, revision }) {
  return new URL(`${url}?revision=${revision}`, self.registration.scope).href;
}

/** The kept files' cache keys, by their address. */
const KEYS = new Map(PRECACHE.map((file) => [new URL(file.url, self.registration.scope).href, keyOf(file)]));

/** @spec pwa::offline, pwa::update-between-games: a file the previous version kept is not downloaded again. */
self.addEventListener("install", (event) => event.waitUntil(keepEveryFile()));

async function keepEveryFile() {
  const cache = await caches.open(CACHE);
  await Promise.all(PRECACHE.map(async (file) => {
    const key = keyOf(file);
    const response = (await caches.match(key)) ?? (await download(file));
    await cache.put(key, response);
  }));
}

async function download(file) {
  // no-cache: the browser's HTTP cache may hold an older copy of a file that kept its name.
  const response = await fetch(new URL(file.url, self.registration.scope), { cache: "no-cache" });
  if (!response.ok) throw new Error(`${file.url}: HTTP ${response.status}`);
  return response;
}

/** @spec pwa::update-between-games: the previous version's files go once this one takes over. */
self.addEventListener("activate", (event) => event.waitUntil((async () => {
  for (const name of await caches.keys()) {
    if (name.startsWith(CACHE_PREFIX) && name !== CACHE) await caches.delete(name);
  }
  await self.clients.claim();
})()));

/** @spec pwa::update-between-games: the page asks for it before the game starts, never during a game. */
self.addEventListener("message", (event) => {
  if (event.data === SKIP_WAITING) self.skipWaiting();
});

/** @spec pwa::offline: Range requests (media seeking) go to the network, as a kept response is whole. */
self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET" || request.headers.has("range")) return;
  const key = KEYS.get(fileAddress(request.url));
  if (key) event.respondWith(keptOrDownloaded(key, request));
});

/** The file a request asks for: without its parameters (?lang=fr), and index.html for a folder. */
function fileAddress(requestUrl) {
  const url = new URL(requestUrl);
  url.search = "";
  url.hash = "";
  if (url.pathname.endsWith("/")) url.pathname += "index.html";
  return url.href;
}

async function keptOrDownloaded(key, request) {
  return (await (await caches.open(CACHE)).match(key)) ?? fetch(request);
}
