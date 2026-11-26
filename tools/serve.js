// Kleiner statischer Server für lokale Tests:
//   node tools/serve.js [dir] [port]
//   node tools/serve.js [dir] [port] --https <pfx> <passphrase>
//
// HTTPS braucht es für alles, was der Browser nur in sicheren Kontexten
// herausgibt – Zwischenablage, crypto.subtle, Service Worker. Auf dem iPhone
// gilt http im Heimnetz als unsicher, auch wenn es dasselbe Netz ist.
const http = require('http');
const https = require('https');
const fs = require('fs');
const path = require('path');

const args = process.argv.slice(2);
const tlsAt = args.indexOf('--https');
let tls = null;
if (tlsAt >= 0) {
  const [pfx, passphrase = ''] = args.splice(tlsAt, 3).slice(1);
  tls = { pfx: fs.readFileSync(path.resolve(pfx)), passphrase };
}

const root = path.resolve(args[0] || 'build/web');
const port = Number(args[1] || 8099);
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
  '.cer': 'application/x-x509-ca-cert',
};

function handler(req, res) {
  let rel = decodeURIComponent((req.url || '/').split('?')[0]);
  if (rel.endsWith('/')) rel += 'index.html';
  const file = path.join(root, rel);
  if (!file.startsWith(root)) {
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
}

const scheme = tls ? 'https' : 'http';
(tls ? https.createServer(tls, handler) : http.createServer(handler))
  .listen(port, () => console.log(`${scheme}://localhost:${port}/  ->  ${root}`));
