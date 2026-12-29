// Abre a demonstração num navegador de verdade e junta os erros de console.
import { createRequire } from 'node:module'; import { existsSync, readFileSync } from 'node:fs'; import { spawn } from 'node:child_process'; import { fileURLToPath } from 'node:url'; import path from 'node:path';
export const raiz = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const { chromium } = createRequire(existsSync('/opt/node_modules/playwright') ? '/opt/' : import.meta.url)('playwright');
export const URL_DEMO = process.env.URL_DEMO || 'http://127.0.0.1:4180/';
export async function servidor() { if (process.env.URL_DEMO || await fetch(URL_DEMO).then(r => r.ok, () => false)) return { parar() {} }; const p = spawn(process.execPath, [path.join(raiz, 'scripts/servir.mjs'), 'dist/demo', '4180'], { stdio:'ignore' }); for (let i = 0; i < 40 && !await fetch(URL_DEMO).then(r => r.ok, () => false); i++) await new Promise(r => setTimeout(r, 100)); return { parar:() => p.kill() }; }
/* o banco de quem acaba de começar: migrações, uma sócia nas duas empresas e mais nada */
const SO_A_SOCIA = `insert into auth.users (id, email) values ('00000000-0000-4000-8000-000000000001','marina@demo.invalid'); insert into basalto.membros (usuario_id, nome) values ('00000000-0000-4000-8000-000000000001','Marina Duarte'); insert into basalto.papeis (registro, empresa, papel, motivo) values (1,'vitalis','socia','Teste'), (1,'basalto','socia','Teste');`;
export async function abrir({ largura = 1440, pessoa = 1, vazio = false } = {}) {
  const b = await chromium.launch(), c = await b.newContext({ viewport:{ width:largura, height:largura < 600 ? 844 : 900 }, hasTouch:largura < 600, acceptDownloads:true, locale:'pt-BR', timezoneId:'America/Sao_Paulo' }), p = await c.newPage(), erros = [], fora = []; c.setDefaultTimeout(8000);
  const ouvir = q => { q.on('console', m => m.type() === 'error' && erros.push(m.text().slice(0, 240))); q.on('pageerror', e => erros.push(`${e.message} ${(e.stack || '').split('\n')[1] || ''}`.slice(0, 300))); }; ouvir(p); c.on('page', q => { if (q !== p) { ouvir(q); if (!/127\.0\.0\.1|localhost/.test(q.url()) && q.url() !== 'about:blank') q.close().catch(() => {}); } });
  /* o teste não sai para a internet: WhatsApp e outros endereços de fora respondem uma página em branco */
  const nosso = new URL(URL_DEMO).origin; await c.route(u => /^https?:$/.test(u.protocol) && u.origin !== nosso, r => { fora.push(r.request().url().split('?')[0]); return r.fulfill({ contentType:'text/html', body:'<!DOCTYPE html><title>fora</title>' }); });
  if (vazio) await c.route('**/demo/banco.js', r => r.fulfill({ contentType:'text/javascript', body:readFileSync(path.join(raiz, 'dist/demo/demo/banco.js'), 'utf8') + `;BANCO_DEMO[BANCO_DEMO.length - 1] = ${JSON.stringify(SO_A_SOCIA)};` }));
  await p.goto(URL_DEMO); await p.waitForSelector('#app:not([hidden]) .tela', { timeout:60000 }).catch(() => { throw new Error('a demonstração não abriu: ' + (erros.join(' | ') || 'sem erro no console')); });
  if (pessoa !== 1) { await p.evaluate(async n => { API.motor.trocar(n); location.hash = ''; await recomecar(); }, pessoa); await p.waitForTimeout(300); }
  const ir = async h => { await p.evaluate(h => { document.querySelectorAll('dialog[open]').forEach(d => d.close()); window.__antes = document.querySelector('#main').firstElementChild; if (location.hash === h) navegar(); else location.hash = h; }, h); /* o endereço muda antes da tela: com a máquina cheia, a tela velha ainda está lá */ await p.waitForFunction(() => document.querySelector('#main').firstElementChild !== window.__antes && !document.querySelector('#main .n-esqueleto, #main .n-esq'), null, { timeout:8000 }).catch(() => {}); };
  return { b, c, p, ir, erros, fora, fechar:() => b.close() };
}
