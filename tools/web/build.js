#!/usr/bin/env node
'use strict';

// Baut die Web-App mit den Schaltern, die web/sw.js braucht, und prüft den Bau.
// Ein Aufruf statt „danach noch daran denken":
//
//   node tools/web/build.js              # Auslieferung nach apps/app/build/web
//   node tools/web/build.js --wasm       # weitere Schalter an flutter build web
//
// Warum die Schalter:
//   --web-content-hash      Dateinamen mit Inhalts-Hash und eine Liste in
//                           precache_manifest.json. Ohne den Hash könnte ein
//                           alter Cache eine neue Datei überdecken.
//   --no-web-resources-cdn  CanvasKit liegt im Bau statt bei gstatic. Sonst
//                           startet die App offline nicht.
//
// Was geprüft wird: Manifest vorhanden und vollständig auf der Platte, sw.js
// mitkopiert und registriert, die Dateien für den Start enthalten. Ein
// unvollständiger Bau bricht hier ab, nicht erst offline auf dem Gerät.

const { spawnSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const repo = path.resolve(__dirname, '..', '..');
const app = path.join(repo, 'apps', 'app');
const extra = process.argv.slice(2);

function fail(message) {
  console.error(`\n✗ ${message}`);
  process.exit(1);
}

const outIndex = extra.findIndex((a) => a === '-o' || a === '--output');
const outDir =
  outIndex >= 0 && extra[outIndex + 1]
    ? path.resolve(extra[outIndex + 1])
    : path.join(app, 'build', 'web');

console.log(`flutter build web → ${outDir}`);

const flutter = process.platform === 'win32' ? 'flutter.bat' : 'flutter';
// Ein Befehl als Zeichenkette: mit `shell` und Argumentliste warnt Node, weil
// die Argumente ungeschützt zusammengesetzt werden. Werte mit Leerzeichen
// deshalb selbst in Anführungszeichen setzen.
const quote = (value) => (/[\s"]/.test(value) ? `"${value.replace(/"/g, '\\"')}"` : value);
// `-o` ist eine Abkürzung dieses Skripts, nicht von Flutter. Flutter bekommt
// den bereits aufgelösten Pfad als `--output`, sonst schreibt es relativ zum
// App-Verzeichnis und die Prüfungen unten schauen am falschen Ort.
const flutterArgs = [...extra];
if (outIndex >= 0) {
  flutterArgs.splice(outIndex, 2, '--output', outDir);
}
const command = [flutter, 'build', 'web', '--release', '--no-web-resources-cdn', '--web-content-hash', ...flutterArgs]
  .map(quote)
  .join(' ');

const build = spawnSync(command, {
  cwd: app,
  stdio: 'inherit',
  // Ein Befehl als Zeichenkette braucht überall eine Shell; unter Windows
  // findet sie außerdem flutter.bat.
  shell: true,
});

if (build.error) fail(`flutter build web nicht gestartet: ${build.error.message}`);
if (build.status !== 0) fail('flutter build web ist fehlgeschlagen.');

const manifestPath = path.join(outDir, 'precache_manifest.json');
if (!fs.existsSync(manifestPath)) {
  fail(
    'precache_manifest.json fehlt. Wurde der Bau mit --web-content-hash erstellt?',
  );
}

let entries;
try {
  const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
  entries = Array.isArray(manifest.entries) ? manifest.entries : [];
} catch (error) {
  fail(`precache_manifest.json ist kein gültiges JSON: ${error.message}`);
}

if (entries.length === 0) fail('precache_manifest.json enthält keine Einträge.');

const damaged = entries.filter(
  (entry) =>
    typeof entry.url !== 'string' ||
    typeof entry.hash !== 'string' ||
    !/^[0-9a-f]+$/.test(entry.hash),
);
if (damaged.length > 0) {
  fail(
    `Einträge ohne brauchbaren Hash: ${damaged
      .slice(0, 5)
      .map((entry) => entry.url)
      .join(', ')}`,
  );
}

const missing = entries
  .map((entry) => entry.url)
  .filter((url) => !fs.existsSync(path.join(outDir, url)));
if (missing.length > 0) {
  fail(
    `Im Manifest genannt, aber nicht im Bau: ${missing
      .slice(0, 8)
      .join(', ')}${missing.length > 8 ? ` … (${missing.length} Dateien)` : ''}`,
  );
}

const required = ['index.html', 'flutter_bootstrap.js', 'flutter.js'];
const absent = required.filter(
  (url) => !entries.some((entry) => entry.url === url),
);
if (absent.length > 0) {
  fail(`Für den Start fehlen im Manifest: ${absent.join(', ')}`);
}

const workerPath = path.join(outDir, 'sw.js');
if (!fs.existsSync(workerPath)) {
  fail('sw.js fehlt im Bau. Liegt es unter apps/app/web/sw.js?');
}
const worker = fs.readFileSync(workerPath, 'utf8');
if (!worker.includes('precache_manifest.json') || !worker.includes('SHELL_PREFIX')) {
  fail('sw.js im Bau ist nicht der Start-Cache-Worker aus apps/app/web/sw.js.');
}

const indexHtml = fs.readFileSync(path.join(outDir, 'index.html'), 'utf8');
if (!indexHtml.includes("register('sw.js'")) {
  fail("index.html registriert sw.js nicht (web/index.html).");
}

// Flutters eigener, abgekündigter Worker teilt sich den Scope mit sw.js und
// würde ihn verdrängen. web/flutter_bootstrap.js hält ihn fern.
const bootstrap = fs.readFileSync(path.join(outDir, 'flutter_bootstrap.js'), 'utf8');
if (/serviceWorkerVersion\s*:\s*["']/.test(bootstrap)) {
  fail(
    'flutter_bootstrap.js startet noch Flutters Service Worker. Fehlt web/flutter_bootstrap.js?',
  );
}
if (bootstrap.includes('{{flutter_build_config}}')) {
  fail('flutter_bootstrap.js hat noch Platzhalter – der Bau ist unvollständig.');
}

// Flutter legt einen Worker ab, der sich selbst abmeldet. Er wird nicht
// registriert und verwirrt nur.
const stub = path.join(outDir, 'flutter_service_worker.js');
if (fs.existsSync(stub)) fs.rmSync(stub);

const bytes = entries.reduce((sum, entry) => sum + (entry.size ?? 0), 0);
console.log(
  `\n✓ ${entries.length} Dateien im Manifest, ${(bytes / 1e6).toFixed(1)} MB im Bau`,
);

// Gleiche Regeln wie im Start-Cache in apps/app/web/sw.js. Hier nur für die
// Anzeige; gilt eine Regel dort, gehört sie hierher.
const precached = entries.filter(
  (entry) =>
    !['canvaskit/', 'pois/', 'assets/NOTICES'].some((prefix) =>
      entry.url.startsWith(prefix),
    ) && !entry.url.endsWith('.map'),
);
const cachedBytes = precached.reduce((sum, entry) => sum + (entry.size ?? 0), 0);
console.log(
  `  Start-Cache: ${precached.length} Dateien, ${(cachedBytes / 1e6).toFixed(1)} MB`,
);
console.log(
  '  CanvasKit, POI-Daten und Lizenztexte werden beim ersten Zugriff nachgelegt.',
);
