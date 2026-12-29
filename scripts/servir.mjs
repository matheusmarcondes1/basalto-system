// Servidor simples para desenvolver: node scripts/servir.mjs [pasta] [porta]
import http from 'node:http'; import { readFile } from 'node:fs/promises'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..'), pasta = path.resolve(raiz, process.argv[2] || 'app'), porta = +(process.argv[3] || 4173);
const T = { html:'text/html; charset=utf-8', js:'text/javascript', css:'text/css', svg:'image/svg+xml', png:'image/png', ico:'image/x-icon', woff2:'font/woff2', wasm:'application/wasm', webmanifest:'application/manifest+json' };
http.createServer(async (q, r) => { let c = decodeURIComponent(new URL(q.url, 'http://x').pathname); if (c.endsWith('/')) c += 'index.html'; const f = path.join(pasta, c); if (!f.startsWith(pasta)) return r.writeHead(403).end();
  try { const d = await readFile(f); r.writeHead(200, { 'content-type':T[f.split('.').pop()] || 'application/octet-stream', 'cache-control':'no-store' }).end(d); } catch (e) { r.writeHead(404).end('não encontrado'); } }).listen(porta, '127.0.0.1', () => console.log(`http://127.0.0.1:${porta} servindo ${path.relative(raiz, pasta) || '.'}`));
