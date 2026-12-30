// Entrar pelo domínio da Vitalis e cair no sistema já com a sessão. Usa os endereços
// de verdade, com os arquivos daqui e um Supabase de mentira: nada sai para a internet.
// uso: node telas/entrada.mjs [pasta para guardar capturas]
import assert from 'node:assert/strict'; import { createRequire } from 'node:module'; import { existsSync, readFileSync } from 'node:fs'; import path from 'node:path'; import { raiz } from './apoio.mjs';
const { chromium } = createRequire(existsSync('/opt/node_modules/playwright') ? '/opt/' : import.meta.url)('playwright');
const SISTEMA = 'https://panorama.basaltolabs.com', ENTRADA = 'https://panorama.vitalisarquitetura.com', FOTOS = process.argv[2];
const T = { html:'text/html; charset=utf-8', js:'text/javascript', css:'text/css', svg:'image/svg+xml', png:'image/png', woff2:'font/woff2' };
const CSP = readFileSync(path.join(raiz, 'app/_headers'), 'utf8').match(/Content-Security-Policy: (.+)/)[1];
const b = s => Buffer.from(JSON.stringify(s)).toString('base64url'), pessoa = { id:'00000000-0000-4000-8000-000000000001', aud:'authenticated', role:'authenticated', email:'marina@demo.invalid', app_metadata:{}, user_metadata:{}, created_at:'2026-01-01T00:00:00Z' };
const exp = Math.floor(Date.now() / 1000) + 3600, TOKEN = [b({ alg:'HS256', typ:'JWT' }), b({ sub:pessoa.id, role:'authenticated', exp }), Buffer.from('assinatura de mentira').toString('base64url')].join('.');
const nav = await chromium.launch();
async function novo(largura = 1440) {
  const c = await nav.newContext({ viewport:{ width:largura, height:largura < 600 ? 844 : 900 }, locale:'pt-BR' }), v = { idas:[], erros:[], recuperar:null, chamou:0 }; c.setDefaultTimeout(8000);
  await c.route('**/*', async r => {
    const q = r.request(), u = new URL(q.url()), cors = { 'access-control-allow-origin':'*', 'access-control-allow-headers':'*' }, js = (status, o) => r.fulfill({ status, headers:cors, contentType:'application/json', body:JSON.stringify(o) });
    if (u.origin === SISTEMA || u.origin === ENTRADA) { const f = path.join(raiz, 'app', u.pathname === '/' ? 'index.html' : u.pathname); return existsSync(f) ? r.fulfill({ contentType:T[f.split('.').pop()] || 'application/octet-stream', headers:{ 'content-security-policy':CSP }, body:readFileSync(f) }) : r.fulfill({ status:404 }); }
    if (!u.hostname.endsWith('.supabase.co')) return r.abort(); if (q.method() === 'OPTIONS') return r.fulfill({ status:204, headers:cors });
    if (u.pathname.endsWith('/token')) return q.postDataJSON().password === 'senha-certa' ? js(200, { access_token:TOKEN, refresh_token:'renova-123', token_type:'bearer', expires_in:3600, expires_at:exp, user:pessoa }) : js(400, { code:'invalid_credentials', message:'Invalid login credentials' });
    if (u.pathname.endsWith('/user')) return js(200, pessoa);
    if (u.pathname.endsWith('/recover')) { v.recuperar = u.searchParams.get('redirect_to'); return js(200, {}); }
    if (u.pathname.endsWith('/basalto_api')) { v.chamou++; assert.equal(q.headers().authorization, 'Bearer ' + TOKEN); return js(200, { status:'ok', eu:null, empresas:[] }); }
    return js(404, {});
  });
  const p = await c.newPage(); p.on('framenavigated', f => v.idas.push(f.url())); p.on('pageerror', e => v.erros.push(e.message)); p.on('console', m => m.type() === 'error' && !/status of 400/.test(m.text()) && v.erros.push(m.text()));
  return { c, p, v };
}
const entrar = async (p, senha) => { await p.fill('#email', 'marina@demo.invalid'); await p.fill('#senha', senha); await p.click('form [type=submit]'); };
const guardado = p => p.evaluate(() => JSON.stringify([{ ...localStorage }, { ...sessionStorage }]));

{ // entra pela Vitalis e termina no sistema
  const { c, p, v } = await novo(); await p.goto(ENTRADA); await p.waitForSelector('#email'); await p.waitForURL(ENTRADA + '/');
  assert.deepEqual(await p.evaluate(() => [document.documentElement.dataset.marca, document.documentElement.dataset.tema, document.title, document.querySelectorAll('.entrar-logos .logo-c').length, document.querySelector('.entrar-logos img').alt]), ['vitalis', 'claro', 'Vitalis', 1, 'Vitalis']);
  if (FOTOS) await p.screenshot({ path:path.join(FOTOS, 'entrada_1440.png') });
  await entrar(p, 'errada'); await p.waitForSelector('text=E-mail ou senha não conferem'); assert.equal(new URL(p.url()).origin, ENTRADA);
  await entrar(p, 'senha-certa'); await p.waitForURL(u => u.origin === SISTEMA); await p.waitForSelector('text=Use o seu convite');
  assert.equal(p.url(), SISTEMA + '/#/vitalis'); assert.ok(v.chamou); const s = await guardado(p); assert.ok(s.includes(TOKEN) && s.includes('renova-123'), 'a sessão mora no sistema'); assert.ok(!s.includes('bs.passagem'), 'a chave vale uma vez');
  assert.ok(!v.idas.some(u => u.includes('renova-123') || u.includes(TOKEN.split('.')[1])), 'a sessão nunca aparece aberta no endereço');
  // quem já entrou vai direto, sem pedir senha de novo
  const n = v.idas.length; await p.goto(ENTRADA).catch(() => {}); await p.waitForURL(SISTEMA + '/#/vitalis'); await p.waitForSelector('text=Use o seu convite'); assert.ok(!v.idas.slice(n).some(u => u.includes('#chave=')));
  // a mesma carta, noutro navegador, não abre nada
  const carta = v.idas.find(u => u.includes('#passagem=')); assert.ok(carta); const o = await novo(); await o.p.goto(carta); await o.p.waitForSelector('text=A entrada não se completou'); assert.equal(o.v.chamou, 0); assert.ok(!(await guardado(o.p)).includes('basalto.sessao')); assert.deepEqual([...v.erros, ...o.v.erros], []); await c.close(); await o.c.close();
}
{ // na entrada não fica sessão, e a troca de senha volta para o sistema
  const { c, p, v } = await novo(390); await p.goto(ENTRADA); await p.waitForSelector('#email'); await p.waitForURL(ENTRADA + '/'); assert.ok(await p.evaluate(() => document.documentElement.scrollWidth) <= 390); if (FOTOS) await p.screenshot({ path:path.join(FOTOS, 'entrada_390.png') });
  await p.reload(); await p.waitForSelector('#email'); await p.click('text=Esqueci a senha'); await p.fill('#email', 'marina@demo.invalid'); await p.click('form [type=submit]'); await p.waitForSelector('text=o link chega em instantes'); assert.equal(v.recuperar, SISTEMA + '/');
  assert.ok(!(await guardado(p)).includes('basalto.sessao')); assert.deepEqual(v.erros, []); await c.close();
}
{ // endereço inventado não leva a lugar nenhum, e a porta de sempre segue igual
  const { c, p, v } = await novo(); await p.goto(SISTEMA + '/#entrada=outra'); await p.waitForSelector('#email'); assert.equal(new URL(p.url()).origin, SISTEMA); assert.equal(await p.evaluate(() => document.querySelectorAll('.entrar-logos .logo-c').length), 2); if (FOTOS) await p.screenshot({ path:path.join(FOTOS, 'sistema_1440.png') });
  await entrar(p, 'senha-certa'); await p.waitForSelector('text=Use o seu convite'); assert.ok((await guardado(p)).includes(TOKEN)); assert.ok(!v.idas.some(u => u.startsWith(ENTRADA))); assert.deepEqual(v.erros, []); await c.close();
}
{ // o assistente manda a pessoa para cá sem sessão: ela entra, decide, e volta para ele
  const { c, p, v } = await novo(390), PEDIDO = 'pedido-de-teste-1', VOLTA = 'https://assistente.exemplo/volta?codigo=1', passos = [];
  await c.route('**/oauth/authorizations/**', r => { const q = r.request(), h = { 'access-control-allow-origin':'*', 'access-control-allow-headers':'*' }; if (q.method() === 'OPTIONS') return r.fulfill({ status:204, headers:h }); assert.ok(q.url().includes(PEDIDO)); assert.equal(q.headers().authorization, 'Bearer ' + TOKEN); passos.push(q.method() === 'POST' ? q.postDataJSON().action : 'ver'); return r.fulfill({ headers:h, contentType:'application/json', body:JSON.stringify(q.method() === 'POST' ? { redirect_url:VOLTA } : { authorization_id:PEDIDO, redirect_uri:'https://assistente.exemplo/volta', client:{ id:'cliente-1', name:'Claude <b>' }, scope:'openid' }) }); });
  await c.route('**/rpc/basalto_api', r => { const q = r.request(), h = { 'access-control-allow-origin':'*', 'access-control-allow-headers':'*' }; if (q.method() === 'OPTIONS') return r.fulfill({ status:204, headers:h }); const d = q.postDataJSON(); passos.push(d.p_acao); if (d.p_acao === 'conexao_autorizar') assert.deepEqual([d.p_empresa, d.p_dados], ['vitalis', { cliente_id:'cliente-1', nome:'Claude <b>', destino:'assistente.exemplo', dias:'30', sigilosos:false }]); return r.fulfill({ headers:h, contentType:'application/json', body:JSON.stringify(d.p_acao === 'sessao' ? { status:'ok', eu:{ nome:'Marina' }, empresas:[{ chave:'vitalis', papeis:['operacao'], acoes:['conexao_autorizar'], dominios:{} }] } : { status:'ok', id:'c1' }) }); });
  await c.route('https://assistente.exemplo/**', r => r.fulfill({ contentType:'text/html', body:'<!DOCTYPE html><title>volta</title>voltou' }));
  await p.goto(`${SISTEMA}/oauth/consent/index.html?authorization_id=${PEDIDO}`); await p.waitForSelector('#email'); assert.equal(p.url(), `${SISTEMA}/#autorizar=${PEDIDO}`); await entrar(p, 'senha-certa'); await p.waitForSelector('text=Conectar Claude <b>'); assert.ok(await p.evaluate(() => document.documentElement.scrollWidth) <= 390); assert.equal(await p.locator('#f-sigilosos').count(), 0); if (FOTOS) await p.screenshot({ path:path.join(FOTOS, 'permitir_390.png'), fullPage:true });
  await p.click('#fora [type=submit]'); await p.waitForURL(VOLTA); assert.deepEqual(passos, ['sessao', 'ver', 'conexao_autorizar', 'approve']); assert.deepEqual(v.erros, []); await p.goto(`${SISTEMA}/oauth/consent/index.html?authorization_id=<x>`); await p.waitForURL(u => !u.pathname.includes('oauth')); assert.ok(!p.url().includes('autorizar')); await c.close();
}
await nav.close(); console.log('entrada: 0 falhas');
