// Abre a demonstração num navegador de verdade e junta os erros de console.
import { createRequire } from 'node:module'; import { existsSync } from 'node:fs'; import { spawn } from 'node:child_process'; import { fileURLToPath } from 'node:url'; import path from 'node:path';
export const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const { chromium } = createRequire(existsSync('/opt/node_modules/playwright') ? '/opt/' : import.meta.url)('playwright');
export const URL_DEMO = process.env.URL_DEMO || 'http://127.0.0.1:4180/';
export async function servidor() { if (process.env.URL_DEMO || await fetch(URL_DEMO).then(r => r.ok, () => false)) return { parar() {} }; const p = spawn(process.execPath, [path.join(raiz, 'scripts/servir.mjs'), 'dist/demo', '4180'], { stdio:'ignore' }); for (let i = 0; i < 40 && !await fetch(URL_DEMO).then(r => r.ok, () => false); i++) await new Promise(r => setTimeout(r, 100)); return { parar:() => p.kill() }; }
export async function abrir({ largura = 1440, pessoa = 1 } = {}) {
  const b = await chromium.launch(), c = await b.newContext({ viewport:{ width:largura, height:largura < 600 ? 844 : 900 }, hasTouch:largura < 600, acceptDownloads:true, locale:'pt-BR', timezoneId:'America/Sao_Paulo' }), p = await c.newPage(), erros = []; c.setDefaultTimeout(8000);
  const ouvir = q => { q.on('console', m => m.type() === 'error' && erros.push(m.text().slice(0, 240))); q.on('pageerror', e => erros.push(`${e.message} ${(e.stack || '').split('\n')[1] || ''}`.slice(0, 300))); }; ouvir(p); c.on('page', q => { if (q !== p) { ouvir(q); if (!/127\.0\.0\.1|localhost/.test(q.url()) && q.url() !== 'about:blank') q.close().catch(() => {}); } });
  await p.goto(URL_DEMO); await p.waitForSelector('#app:not([hidden]) .tela', { timeout:60000 });
  if (pessoa !== 1) { await p.evaluate(async n => { API.motor.trocar(n); location.hash = ''; await recomecar(); }, pessoa); await p.waitForTimeout(300); }
  const ir = async h => { await p.evaluate(h => { document.querySelectorAll('dialog[open]').forEach(d => d.close()); if (location.hash === h) navegar(); else location.hash = h; }, h); await p.waitForTimeout(120); await p.waitForFunction(() => !document.querySelector('#main .n-esqueleto, #main .n-esq'), null, { timeout:8000 }).catch(() => {}); };
  return { b, c, p, ir, erros, fechar:() => b.close() };
}
