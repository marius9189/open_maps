'use strict';

// Start-Cache für die App-Shell: Die App öffnet ohne Netz, Karte, Kacheln,
// Suche und Bewertungen bleiben online.
//
// Die Dateiliste steht in `precache_manifest.json`, das Flutter beim Bauen mit
// `--web-content-hash` schreibt (siehe tools/web/build.js). Aus den Hashes
// dieser Liste entsteht die Fassung: Ändert sich eine Datei, wandert alles in
// einen neuen Cache, der vorige bleibt eine Weile liegen, der Rest wird
// gelöscht.
//
// Nicht im Start-Cache: CanvasKit (holt der erste Start selbst), POI-Daten
// (bei Bedarf), Lizenztexte, Source Maps. Sie werden beim ersten Zugriff
// nachgelegt und aus demselben Cache bedient.

const MANIFEST = 'precache_manifest.json';

const scope = new URL(self.registration.scope);

// Eigener Namensraum je Scope: Produktion und Vorschau teilen sich die
// Herkunft, dürfen sich die Caches aber nicht gegenseitig wegnehmen. Der
// Master behält `karte-…`, damit alte Caches weiter passen; alles andere
// bekommt `karte-preview-…`, das der alte Master-Worker nicht aufräumt.
const SCOPE_ID =
  scope.pathname.replace(/[^a-z0-9]+/gi, '-').replace(/^-+|-+$/g, '') || 'root';
const NAMESPACE =
  SCOPE_ID === 'open-maps' ? 'karte' : `karte-preview-${SCOPE_ID}`;
const SHELL_PREFIX = `${NAMESPACE}-shell-`;
const RUNTIME_PREFIX = `${NAMESPACE}-runtime-`;
const META_CACHE = `${NAMESPACE}-meta`;

const META_KEY = new URL('__karte_meta__', scope).href;
const INDEX = new URL('index.html', scope).href;

// Immer am Netz prüfen: klein, und ein neuer Bau muss sofort greifen.
const ENTRY = new Set([
  'index.html',
  'flutter.js',
  'flutter_bootstrap.js',
  'manifest.json',
  'version.json',
]);

const SKIP = ['canvaskit/', 'pois/', 'assets/NOTICES'];
const SKIP_SUFFIX = ['.map'];

// Unveränderlich, solange die Fassung gleich bleibt.
const STATIC_PREFIX = ['canvaskit/'];

// Danach wieder nach einem neuen Bau sehen (Navigationen sind der Auslöser).
const CHECK_EVERY = 5 * 60 * 1000;

let meta = null;
let booting = null;
let checking = null;
let checkedAt = 0;

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      try {
        await ensure();
      } catch (error) {
        // Ohne Manifest gibt es nichts vorzuhalten – im Entwicklungsbetrieb
        // (`flutter run`) ist das der Normalfall. Der Worker meldet sich ab,
        // damit kein alter Cache die frische Fassung überdeckt.
        console.warn('[sw] kein Start-Cache, Worker meldet sich ab:', error);
        await self.registration.unregister();
      }
    })(),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      await self.clients.claim();
      try {
        await ensure();
      } catch {
        // Ohne Manifest bleibt es beim bisherigen Stand.
      }
      if (meta) await purge(meta);
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  // `waitUntil` nur hier, solange das Ereignis noch läuft: nach einem `await`
  // in `handle` ist es beendet, und der Aufruf würde abgelehnt.
  if (event.request.mode === 'navigate' && meta) {
    event.waitUntil(refresh());
  }
  event.respondWith(handle(event));
});

async function handle(event) {
  const { request } = event;
  const url = new URL(request.url);

  // Fremde Herkunft (Kacheln, Photon, Mangrove) und alles außer GET bleibt
  // beim Browser. Erst hier filtern, nicht im Listener: sonst fehlt die
  // Antwort, sobald ensure() scheitert.
  if (request.method !== 'GET' || url.origin !== scope.origin) {
    return fetch(request);
  }

  let current;
  try {
    current = await ensure();
  } catch {
    return fetch(request);
  }

  if (request.mode === 'navigate') {
    return networkFirst(request, await caches.open(current.shell));
  }

  const path = relative(url);
  const cache = await caches.open(
    current.staticSet.has(path) ? current.shell : current.runtime,
  );

  if (ENTRY.has(path)) return networkFirst(request, cache);
  if (current.staticSet.has(path)) return cacheFirst(request, cache);
  return revalidate(event, request, cache);
}

/// Netz zuerst, Cache als Rückfall. Für die Dateien, die den Start ausmachen:
/// ein neuer Bau greift damit beim nächsten Öffnen, offline startet die alte
/// Fassung aus dem Cache.
async function networkFirst(request, cache) {
  try {
    const response = await fetch(request);
    if (response.ok) await store(cache, request, response);
    return response;
  } catch {
    const cached =
      (await cache.match(request)) || (await caches.match(request));
    if (cached) return cached;
    if (request.mode === 'navigate') {
      const shell = await caches.match(INDEX);
      if (shell) return shell;
    }
    return offline();
  }
}

/// Cache zuerst. Adressen mit Inhalts-Hash und CanvasKit ändern sich unter
/// demselben Namen nicht.
async function cacheFirst(request, cache) {
  // Auch die vorige Fassung fragen: eine offene alte Seite lädt noch Dateien
  // aus ihrem Bau nach, die im aktuellen Cache nicht liegen.
  const cached =
    (await cache.match(request)) || (await caches.match(request));
  if (cached) return cached;
  const response = await fetch(request);
  if (response.ok) await store(cache, request, response);
  return response;
}

/// Aus dem Cache antworten und im Hintergrund erneuern. Für alles, was sich
/// unter gleichem Namen ändern kann (POI-Daten, Icons, Manifest).
async function revalidate(event, request, cache) {
  const cached =
    (await cache.match(request)) || (await caches.match(request));
  const network = fetch(request)
    .then(async (response) => {
      if (response.ok) await store(cache, request, response);
      return response;
    })
    .catch(() => null);

  if (cached) {
    event.waitUntil(network);
    return cached;
  }
  return (await network) || offline();
}

/// Ablegen darf nie die Antwort kosten: ein voller Speicher (iOS räumt gern)
/// ist ein Grund, nichts abzulegen, nicht, die Seite nicht zu liefern.
async function store(cache, request, response) {
  try {
    await cache.put(request, response.clone());
  } catch (error) {
    console.warn('[sw] nicht abgelegt:', request.url, error);
  }
}

// ---------------------------------------------------------------------------
// Fassung, Caches, Metadaten

async function ensure() {
  if (meta) return meta;
  booting ??= boot().finally(() => {
    booting = null;
  });
  return booting;
}

async function boot() {
  const stored = await readMeta();
  // Der Browser darf Caches einzeln räumen; ohne den Shell-Cache ist der
  // gespeicherte Stand wertlos.
  if (stored && (await caches.has(stored.shell))) {
    meta = withSet(stored);
    return meta;
  }
  return install(await manifestEntries());
}

/// Ein neuer Bau liegt bereit? Höchstens alle paar Minuten nachsehen.
async function refresh() {
  if (checking) return checking;
  if (Date.now() - checkedAt < CHECK_EVERY) return;

  checking = (async () => {
    let entries;
    try {
      entries = await manifestEntries();
    } catch {
      return; // Kein Netz oder kein Manifest: mit dem arbeiten, was da ist.
    }

    const version = (await fingerprintOf(entries)).slice(0, 16);
    if (meta && meta.version === version) return;

    try {
      await install(entries);
      await purge(meta);
    } catch (error) {
      console.warn('[sw] neuer Bau nicht übernommen:', error);
    }
  })().finally(() => {
    checking = null;
    // Erst nach dem Lauf: brach die Prüfung ab, wird beim nächsten Mal wieder
    // nachgesehen statt fünf Minuten lang am alten Bau festzuhalten.
    checkedAt = Date.now();
  });

  return checking;
}

async function install(entries) {
  const version = (await fingerprintOf(entries)).slice(0, 16);
  const shell = SHELL_PREFIX + version;
  const runtime = RUNTIME_PREFIX + version;
  const files = entries
    .filter((entry) => precached(entry.url))
    .map((entry) => new URL(entry.url, scope).href);

  // Ein unterbrochener Lauf kann einen halben Cache hinterlassen; `caches.has`
  // allein hielte ihn für fertig und der Start bliebe offline kaputt.
  const stored = (await caches.has(shell))
    ? await (await caches.open(shell)).keys()
    : null;
  if (stored == null || stored.length < files.length) {
    if (stored != null) await caches.delete(shell);
    const cache = await caches.open(shell);
    try {
      // Alles oder nichts: ein halber Start-Cache wäre schlimmer als keiner.
      await cache.addAll(files);
    } catch (error) {
      await caches.delete(shell);
      throw error;
    }
  }

  const next = {
    version,
    shell,
    runtime,
    static: entries.filter(isStatic).map((entry) => entry.url),
    previous: meta ? { shell: meta.shell, runtime: meta.runtime } : null,
  };

  await writeMeta(next);
  meta = withSet(next);
  return meta;
}

/// Die laufende und die vorige Fassung behalten: eine offene Seite kann noch
/// Dateien aus dem alten Bau nachladen. Ältere fliegen raus.
async function purge(current) {
  const keep = new Set([current.shell, current.runtime]);
  if (current.previous) {
    keep.add(current.previous.shell);
    keep.add(current.previous.runtime);
  }
  const names = await caches.keys();
  await Promise.all(
    names
      .filter(
        (name) =>
          (name.startsWith(SHELL_PREFIX) || name.startsWith(RUNTIME_PREFIX)) &&
          !keep.has(name),
      )
      .map((name) => caches.delete(name)),
  );
}

async function manifestEntries() {
  const response = await fetch(new URL(MANIFEST, scope).href, {
    cache: 'no-store',
  });
  if (!response.ok) {
    throw new Error(`${MANIFEST}: HTTP ${response.status}`);
  }
  const json = await response.json();
  const entries = Array.isArray(json.entries) ? json.entries : [];
  if (entries.length === 0) throw new Error(`${MANIFEST} enthält keine Einträge`);
  return entries;
}

function precached(url) {
  return (
    !SKIP.some((prefix) => url.startsWith(prefix)) &&
    !SKIP_SUFFIX.some((suffix) => url.endsWith(suffix))
  );
}

function isStatic(entry) {
  return (
    entry.urlHashed === true ||
    STATIC_PREFIX.some((prefix) => entry.url.startsWith(prefix))
  );
}

async function readMeta() {
  const cache = await caches.open(META_CACHE);
  const response = await cache.match(META_KEY);
  if (!response) return null;
  try {
    const data = await response.json();
    return typeof data?.shell === 'string' ? data : null;
  } catch {
    return null;
  }
}

async function writeMeta(data) {
  const cache = await caches.open(META_CACHE);
  await cache.put(
    META_KEY,
    new Response(JSON.stringify(data), {
      headers: { 'Content-Type': 'application/json' },
    }),
  );
}

function withSet(data) {
  return { ...data, staticSet: new Set(data.static ?? []) };
}

async function fingerprintOf(entries) {
  // Nur, was im Start-Cache landet: ein neuer POI-Stand darf nicht die ganze
  // App-Shell umbenennen und bei allen Clients neu laden.
  const text = entries
    .filter((entry) => precached(entry.url))
    .map((entry) => `${entry.url}|${entry.hash}`)
    .join('\n');
  const hash = await crypto.subtle.digest(
    'SHA-256',
    new TextEncoder().encode(text),
  );
  return Array.from(new Uint8Array(hash), (byte) =>
    byte.toString(16).padStart(2, '0'),
  ).join('');
}

function relative(url) {
  const path = url.pathname.startsWith(scope.pathname)
    ? url.pathname.slice(scope.pathname.length)
    : url.pathname.replace(/^\//, '');
  return path;
}

function offline() {
  return new Response('Offline', {
    status: 503,
    statusText: 'Offline',
    headers: { 'Content-Type': 'text/plain; charset=utf-8' },
  });
}
