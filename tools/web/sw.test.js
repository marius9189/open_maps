'use strict';

// Prüft web/sw.js ohne Browser: Manifest einlesen, Start-Cache füllen,
// offline ausliefern, neue Fassung übernehmen, aufräumen.
//
//   node --test tools/web/
//
// Der Worker läuft in einem eigenen `self`, `caches` und `fetch` sind hier
// nachgebaute, im Speicher liegende Fassungen derselben Schnittstelle.

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const workerSource = fs.readFileSync(
  path.join(__dirname, '..', '..', 'apps', 'app', 'web', 'sw.js'),
  'utf8',
);

const SCOPE = 'https://app.test/';
const SHELL = 'karte-preview-root-shell-';

class MemoryCache {
  constructor(network) {
    this.network = network;
    this.entries = new Map();
  }

  async match(request) {
    const key = keyOf(request);
    const hit = this.entries.get(key);
    return hit ? hit.clone() : undefined;
  }

  async put(request, response) {
    this.entries.set(keyOf(request), response);
  }

  async addAll(urls) {
    const loaded = [];
    for (const url of urls) {
      const response = await this.network(url);
      if (!response.ok) throw new Error(`${url}: HTTP ${response.status}`);
      loaded.push([url, response]);
    }
    for (const [url, response] of loaded) this.entries.set(url, response);
  }
}

class MemoryCaches {
  constructor(network) {
    this.network = network;
    this.caches = new Map();
  }

  async open(name) {
    if (!this.caches.has(name)) this.caches.set(name, new MemoryCache(this.network));
    return this.caches.get(name);
  }

  async has(name) {
    return this.caches.has(name);
  }

  async delete(name) {
    return this.caches.delete(name);
  }

  async keys() {
    return [...this.caches.keys()];
  }

  async match(request) {
    for (const cache of this.caches.values()) {
      const hit = await cache.match(request);
      if (hit) return hit;
    }
    return undefined;
  }
}

function keyOf(request) {
  return typeof request === 'string' ? request : request.url;
}

function manifest(entries) {
  return JSON.stringify({ version: 1, entries });
}

function filesFor(entries, bodies = {}) {
  const files = {};
  for (const entry of entries) {
    files[entry.url] = bodies[entry.url] ?? `body of ${entry.url}`;
  }
  return files;
}

function networkOf(files) {
  return async (input) => {
    const url = typeof input === 'string' ? input : input.url;
    const relative = url.startsWith(SCOPE) ? url.slice(SCOPE.length) : url;
    const name = relative === '' ? 'index.html' : relative;
    if (!(name in files)) return new Response('not found', { status: 404 });
    return new Response(files[name], { status: 200 });
  };
}

function offlineNetwork() {
  return async () => {
    throw new TypeError('Failed to fetch');
  };
}

function load({ files, now = () => Date.now() }) {
  const listeners = new Map();
  const registration = {
    scope: SCOPE,
    unregistered: false,
    async unregister() {
      registration.unregistered = true;
      return true;
    },
  };
  const self = {
    registration,
    addEventListener: (type, listener) => {
      listeners.set(type, listener);
    },
    clients: { claim: async () => {} },
  };
  // Ein einziger veränderbarer Netzanschluss: Umschalten auf offline erreicht
  // damit auch schon geöffnete Caches.
  const network = { fetch: networkOf(files) };
  const fetchThroughNetwork = (input) => network.fetch(input);
  const caches = new MemoryCaches(fetchThroughNetwork);
  const clock = { now };
  // Der Worker benutzt nur Date.now(); alles andere kommt aus der Umgebung.
  new Function('self', 'caches', 'fetch', 'Date', workerSource)(
    self,
    caches,
    fetchThroughNetwork,
    clock,
  );
  return {
    listeners,
    registration,
    caches,
    setFetcher: (fetcher) => {
      network.fetch = fetcher;
    },
  };
}

function dispatch(listener, event) {
  const waiting = [];
  event.waitUntil = (promise) => waiting.push(promise);
  listener(event);
  return Promise.all(waiting);
}

async function fetchThrough(worker, request) {
  let pending;
  const waiting = [];
  const event = {
    request,
    respondWith: (value) => {
      pending = value;
    },
    waitUntil: (value) => waiting.push(value),
  };
  worker.listeners.get('fetch')(event);
  assert.ok(pending, 'fetch-Handler hat nicht geantwortet');
  // Der Handler meldet waitUntil() erst nach dem ersten await an; deshalb erst
  // auf die Antwort warten und dann die Hintergrundarbeit einsammeln.
  const response = await pending;
  await Promise.all(waiting);
  return response;
}

const ENTRIES = [
  { url: 'index.html', hash: 'aaaa1111', urlHashed: false, size: 10 },
  { url: 'flutter_bootstrap.js', hash: 'bbbb2222', urlHashed: false, size: 10 },
  { url: 'flutter.js', hash: 'cccc3333', urlHashed: false, size: 10 },
  { url: 'manifest.json', hash: 'dddd4444', urlHashed: false, size: 10 },
  { url: 'version.json', hash: 'eeee5555', urlHashed: false, size: 10 },
  { url: 'main.dart.0123abcd.js', hash: '0123abcd', urlHashed: true, size: 10 },
  { url: 'assets/fonts/Roboto.1111aaaa.ttf', hash: '1111aaaa', urlHashed: true, size: 10 },
  { url: 'assets/NOTICES.8888aaaa', hash: '8888aaaa', urlHashed: true, size: 10 },
  { url: 'canvaskit/canvaskit.js', hash: '9999aaaa', urlHashed: false, size: 10 },
  { url: 'pois/ni/cafe.json', hash: '7777aaaa', urlHashed: false, size: 10 },
];

function install(worker) {
  return dispatch(worker.listeners.get('install'), {});
}

test('install legt den Start-Cache an und lässt Schweres aus', async () => {
  const files = {
    ...filesFor(ENTRIES),
    'precache_manifest.json': manifest(ENTRIES),
  };
  const worker = load({ files });
  await install(worker);

  assert.equal(worker.registration.unregistered, false);
  const names = await worker.caches.keys();
  const shell = names.filter((name) => name.startsWith(SHELL));
  assert.equal(shell.length, 1);
  assert.match(shell[0], /^karte-preview-root-shell-[0-9a-f]{16}$/);

  const cache = await worker.caches.open(shell[0]);
  const cached = [...cache.entries.keys()].map((url) => url.slice(SCOPE.length));
  assert.ok(cached.includes('index.html'));
  assert.ok(cached.includes('main.dart.0123abcd.js'));
  assert.ok(!cached.includes('canvaskit/canvaskit.js'), 'CanvasKit gehört nicht in den Start');
  assert.ok(!cached.includes('pois/ni/cafe.json'), 'POI-Daten gehören nicht in den Start');
  assert.ok(!cached.includes('assets/NOTICES.8888aaaa'), 'Lizenztexte gehören nicht in den Start');
});

test('ohne Manifest meldet sich der Worker ab (Entwicklungsbetrieb)', async () => {
  const worker = load({ files: {} });
  await install(worker);
  assert.equal(worker.registration.unregistered, true);
});

test('offline: Startseite und gehashte Dateien kommen aus dem Cache', async () => {
  const files = {
    ...filesFor(ENTRIES),
    'precache_manifest.json': manifest(ENTRIES),
  };
  const worker = load({ files });
  await install(worker);

  worker.setFetcher(offlineNetwork());

  const shell = await fetchThrough(worker, {
    method: 'GET',
    mode: 'navigate',
    url: `${SCOPE}`,
  });
  assert.equal(shell.status, 200);
  assert.equal(await shell.text(), 'body of index.html');

  const script = await fetchThrough(worker, {
    method: 'GET',
    mode: 'cors',
    url: `${SCOPE}main.dart.0123abcd.js`,
  });
  assert.equal(script.status, 200);
  assert.equal(await script.text(), 'body of main.dart.0123abcd.js');
});

test('CanvasKit und POI-Daten werden beim ersten Zugriff nachgelegt', async () => {
  const files = {
    ...filesFor(ENTRIES),
    'precache_manifest.json': manifest(ENTRIES),
  };
  const worker = load({ files });
  await install(worker);

  const canvaskit = await fetchThrough(worker, {
    method: 'GET',
    mode: 'cors',
    url: `${SCOPE}canvaskit/canvaskit.js`,
  });
  assert.equal(canvaskit.status, 200);

  worker.setFetcher(offlineNetwork());
  const cached = await fetchThrough(worker, {
    method: 'GET',
    mode: 'cors',
    url: `${SCOPE}canvaskit/canvaskit.js`,
  });
  assert.equal(await cached.text(), 'body of canvaskit/canvaskit.js');
});

test('fremde Herkunft bleibt beim Browser', async () => {
  const files = { 'precache_manifest.json': manifest(ENTRIES), ...filesFor(ENTRIES) };
  const worker = load({ files });
  await install(worker);

  const response = await fetchThrough(worker, {
    method: 'GET',
    mode: 'cors',
    url: 'https://tiles.example.org/1/2/3.pbf',
  });
  assert.equal(await response.text(), 'not found');
  const names = await worker.caches.keys();
  assert.equal(names.filter((n) => n.startsWith(SHELL)).length, 1);
});

test('neue Fassung: neuer Cache, alte Fassung bleibt als Rückfall liegen', async () => {
  const first = {
    ...filesFor(ENTRIES),
    'precache_manifest.json': manifest(ENTRIES),
  };
  let now = 0;
  const worker = load({ files: first, now: () => now });
  await install(worker);
  const before = (await worker.caches.keys()).filter((n) => n.startsWith(SHELL));

  const nextEntries = ENTRIES.map((entry) =>
    entry.url === 'main.dart.0123abcd.js'
      ? { ...entry, url: 'main.dart.feedc0de.js', hash: 'feedc0de' }
      : entry,
  );
  const next = {
    ...filesFor(nextEntries),
    'precache_manifest.json': manifest(nextEntries),
  };
  worker.setFetcher(networkOf(next));

  now += 6 * 60 * 1000;
  const response = await fetchThrough(worker, {
    method: 'GET',
    mode: 'navigate',
    url: `${SCOPE}`,
  });
  assert.equal(response.status, 200);

  const after = (await worker.caches.keys()).filter((n) => n.startsWith(SHELL));
  assert.equal(after.length, 2, 'laufende und vorige Fassung, nicht mehr');
  assert.notDeepEqual(after.sort(), before.sort());

  const fresh = after.find((name) => !before.includes(name));
  const cache = await worker.caches.open(fresh);
  assert.ok(
    [...cache.entries.keys()].some((url) => url.endsWith('main.dart.feedc0de.js')),
    'neue Fassung liegt im neuen Cache',
  );
});

test('curl-freundlich: Antwort ohne Cache bleibt 503 statt Absturz', async () => {
  const files = { 'precache_manifest.json': manifest(ENTRIES), ...filesFor(ENTRIES) };
  const worker = load({ files });
  await install(worker);
  worker.setFetcher(offlineNetwork());

  const response = await fetchThrough(worker, {
    method: 'GET',
    mode: 'cors',
    url: `${SCOPE}pois/ni/cafe.json`,
  });
  assert.equal(response.status, 503);
});
