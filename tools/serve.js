// Kleiner statischer Server für lokale Tests: node tools/serve.js [dir] [port]
const http = require('http');
const fs = require('fs');
const path = require('path');

const root = path.resolve(process.argv[2] || 'build/web');
const port = Number(process.argv[3] || 8099);
const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.ico': 'image/x-icon',
  '.map': 'application/json',
  '.bin': 'application/octet-stream',
};

http
  .createServer((req, res) => {
    let rel;
    try {
      rel = decodeURIComponent((req.url || '/').split('?')[0]);
    } catch {
      res.writeHead(400, { 'Content-Type': 'text/plain' });
      return res.end('bad request');
    }
    // NUL und Steuerzeichen bringen `fs` zum Werfen, bevor der Callback läuft.
    if (rel.includes('\0')) {
      res.writeHead(400, { 'Content-Type': 'text/plain' });
      return res.end('bad request');
    }
    if (!rel.startsWith('/')) rel = '/' + rel;
    if (rel.endsWith('/')) rel += 'index.html';
    const file = path.join(root, rel);
    // `startsWith(root)` allein lässt `../web-anderes` durch: es beginnt
    // ebenfalls mit dem Pfad. `path.relative` entscheidet sauber.
    const inside = path.relative(root, file);
    if (inside.startsWith('..') || path.isAbsolute(inside)) {
      res.writeHead(403);
      return res.end();
    }
    fs.readFile(file, (err, data) => {
      if (err) {
        res.writeHead(404, { 'Content-Type': 'text/plain' });
        return res.end('not found');
      }
      res.writeHead(200, {
        'Content-Type': types[path.extname(file)] || 'application/octet-stream',
        'Cache-Control': 'no-store',
      });
      res.end(data);
    });
  })
  // Nur lokal: der Entwicklungsserver soll nicht im ganzen Netz stehen.
  .listen(port, '127.0.0.1', () =>
    console.log(`http://localhost:${port}/  ->  ${root}`),
  );
