// A porta HTTP do MCP, com o Supabase de mentira: quem entra, quem não entra e com que resposta.
import test from 'node:test'; import assert from 'node:assert/strict';
const b = o => Buffer.from(JSON.stringify(o)).toString('base64url'), token = c => ['x', b({ role:'authenticated', ...c }), 'y'].join('.'), BOM = token({ client_id:'assistente' }); let porta, contas = 200, banco = () => ({ status:'ok' }), pedidos = [];
globalThis.Deno = { env:{ get:n => ({ SUPABASE_URL:'https://projeto.exemplo.invalid', SUPABASE_ANON_KEY:'publica' })[n] }, serve:f => { porta = f; } };
globalThis.fetch = async (u, o = {}) => { pedidos.push([String(u), o]); return String(u).endsWith('/auth/v1/user') ? new Response('{"id":"1"}', { status:contas }) : new Response(JSON.stringify(banco(JSON.parse(o.body))), { status:200 }); };
await import('../../supabase/functions/basalto-mcp/index.ts');
const URL_ = 'https://projeto.exemplo.invalid/functions/v1/basalto-mcp', vai = (corpo, { method = 'POST', auth = `Bearer ${BOM}`, caminho = '' } = {}) => porta(new Request(URL_ + caminho, { method, headers:auth ? { authorization:auth, 'content-type':'application/json' } : {}, body:method === 'POST' ? typeof corpo === 'string' ? corpo : JSON.stringify(corpo) : undefined })), rpc = (method, params, id = 1) => ({ jsonrpc:'2.0', id, method, params });
test('sem token, com token ruim ou com sessão comum: 401 e o caminho para entrar', async () => {
  for (const auth of [null, 'Basic x', 'Bearer ' + token({}), 'Bearer ' + token({ client_id:'a', role:'anon' })]) { const r = await vai(rpc('tools/list'), { auth }); assert.equal(r.status, 401); assert.match(r.headers.get('www-authenticate'), /resource_metadata="https:\/\/projeto\.exemplo\.invalid\/functions\/v1\/basalto-mcp\/\.well-known\/oauth-protected-resource"/); assert.equal(r.headers.get('access-control-expose-headers').includes('www-authenticate'), true); }
  contas = 401; assert.equal((await vai(rpc('tools/list'))).status, 401); contas = 503; assert.equal((await vai(rpc('tools/list'))).status, 502); contas = 200;
  const m = await (await vai(null, { method:'GET', auth:null, caminho:'/.well-known/oauth-protected-resource' })).json(); assert.equal(m.resource, URL_); assert.deepEqual(m.authorization_servers, ['https://projeto.exemplo.invalid/auth/v1']);
  assert.equal((await vai(null, { method:'OPTIONS', auth:null })).status, 204); assert.equal((await vai(null, { method:'GET' })).status, 405); assert.equal((await vai(null, { method:'DELETE' })).status, 405);
});
test('com assistente autorizado: conversa, lote, notificação e pedido torto', async () => {
  const i = await vai(rpc('initialize', { protocolVersion:'2025-06-18' })); assert.equal(i.status, 200); assert.equal(i.headers.get('mcp-protocol-version'), '2025-06-18'); assert.equal((await i.json()).result.serverInfo.name, 'panorama');
  assert.equal((await vai({ jsonrpc:'2.0', method:'notifications/initialized' })).status, 202); assert.equal((await (await vai([rpc('ping', {}, 1), rpc('ping', {}, 2)])).json()).length, 2); assert.equal((await vai('{')).status, 400); assert.equal((await vai([])).status, 400); assert.equal((await vai(Array(21).fill(rpc('ping')))).status, 400); assert.equal((await vai('x'.repeat(2_600_000))).status, 413);
  pedidos = []; banco = d => { assert.deepEqual(d, { p_acao:'caixa', p_empresa:'vitalis', p_dados:{} }); return { status:'ok', itens:[], adiados:[] }; }; const r = (await (await vai(rpc('tools/call', { name:'caixa', arguments:{ empresa:'vitalis' } }))).json()).result; assert.equal(r.isError, false); assert.match(r.content[0].text, /panorama\.basaltolabs\.com\/#\/vitalis\/caixa/);
  const [u, o] = pedidos.at(-1); assert.ok(u.endsWith('/rest/v1/rpc/basalto_api')); assert.equal(o.headers.authorization, 'Bearer ' + BOM); assert.equal(o.headers.apikey, 'publica');
  banco = () => ({ status:'sem_sessao' }); assert.equal((await vai(rpc('tools/call', { name:'caixa', arguments:{ empresa:'vitalis' } }))).status, 401);
});
