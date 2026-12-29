import test from 'node:test'; import { mundo, assert } from '../apoio.mjs';
const m = await mundo(); const { u, ok, nao, um, todos, db } = m;

test('sem sessão, sem papel e ação inventada não passam', async () => {
  const r = await db.transaction(async t => { await t.exec(`set local role authenticated`); return (await t.query(`select public.basalto_api('inicio','vitalis','{}') r`)).rows[0].r; }); assert.equal(r.status, 'sem_sessao');
  await nao(6, 'vitalis', 'inicio', {}, null, 'sem_acesso'); await nao(1, 'vitalis', 'apagar_tudo', {}, null, 'desconhecida'); await nao(1, 'outra', 'inicio', {}, null, 'sem_permissao');
});
test('visitante não chama a porta de dentro, e ninguém lê o esquema por fora', async () => {
  for (const papel of ['anon', 'authenticated']) for (const sql of ['select * from basalto.clientes', 'select basalto.f_admin(\'{}\')', 'select * from basalto.links'])
    await assert.rejects(db.transaction(async t => { await t.exec(`set local role ${papel}`); await t.query(sql); }), /permission denied/);
  await assert.rejects(db.transaction(async t => { await t.exec('set local role anon'); await t.query(`select public.basalto_api('sessao',null,'{}')`); }), /permission denied/);
});
test('toda tabela tem RLS e nenhuma função do esquema é pública', async () => {
  assert.deepEqual(await todos(`select relname from pg_class c join pg_namespace n on n.oid = relnamespace where nspname = 'basalto' and relkind = 'r' and not relrowsecurity`), []);
  assert.deepEqual(await todos(`select proname from pg_proc p join pg_namespace n on n.oid = pronamespace where nspname = 'basalto' and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'))`), []);
  assert.deepEqual(await todos(`select proname from pg_proc p join pg_namespace n on n.oid = pronamespace where (nspname = 'basalto' or proname like 'basalto%') and prosecdef and not coalesce(proconfig::text, '') like '%search_path=%'`), []);
});
test('cada papel só chama o que é dele', async () => {
  const acoes = await todos(`select acao, papeis::text[] papeis from basalto.api_acoes where tipo <> 'sessao'`), quem = { 1:['vitalis', 'socia'], 2:['vitalis', 'operacao'], 3:['basalto', 'operacao'], 4:['vitalis', 'parceiro'], 5:['vitalis', 'contador'] };
  for (const [n, [e, papel]] of Object.entries(quem)) for (const a of acoes) if (!a.papeis.includes(papel)) await nao(+n, e, a.acao, {}, null, 'sem_permissao');
  // o que não pode mudar por descuido na matriz
  const so = async (acao, esperado) => assert.deepEqual((await um('select papeis::text[] p from basalto.api_acoes where acao = $1', [acao])).p.sort(), esperado);
  for (const a of ['proposta_aprovar', 'proposta_enviar', 'convite_criar', 'acesso_mudar', 'lancamento_estornar', 'processo_protocolar', 'versao_publicar', 'mensagem_decidir']) await so(a, ['socia']);
  await so('meus_trabalhos', ['parceiro']); await so('financeiro', ['contador', 'financeiro', 'socia']);
});
test('quem é de um ambiente não entra no outro', async () => {
  for (const a of ['inicio', 'projetos', 'clientes', 'caixa', 'buscar']) { await nao(2, 'basalto', a, { q:'safra' }, null, 'sem_permissao'); await nao(3, 'vitalis', a, { q:'clinica' }, null, 'sem_permissao'); }
  await nao(2, 'vitalis', 'projeto', { codigo:'B2026-002' }); await nao(3, 'basalto', 'projeto', { codigo:'2026-003' });
  const outro = await um(`select id from basalto.clientes c where not exists (select 1 from basalto.oportunidades o where o.cliente_id = c.id and o.empresa = 'vitalis') limit 1`); if (outro) await nao(2, 'vitalis', 'cliente', { id:outro.id });
  assert.equal((await ok(2, 'vitalis', 'buscar', { q:'safra' })).resultados?.length || 0, 0);
  assert.deepEqual((await ok(1, 'vitalis', 'sessao')).empresas.map(e => e.chave).sort(), ['basalto', 'vitalis']); assert.deepEqual((await ok(2, 'vitalis', 'sessao')).empresas.map(e => e.chave), ['vitalis']);
});
test('operação trabalha sem ver dinheiro; parceiro e contabilidade veem só o deles', async () => {
  const j = JSON.stringify(await ok(2, 'vitalis', 'projeto', { codigo:'2026-003' })); for (const k of ['"valor_total"', '"recebido"', '"valor_contrato"', '"valor":6000', '"lancamentos":[{']) assert.ok(!j.includes(k), 'operação viu ' + k);
  assert.ok(!/"(recebido|despesa)":\d*[1-9]/.test(JSON.stringify(await ok(2, 'vitalis', 'inicio'))));
  const t = await ok(4, 'vitalis', 'meus_trabalhos'), s = JSON.stringify(t); assert.ok(t.trabalhos.length); assert.ok(!/Teresa Lins|valor_contrato|"receita"/.test(s)); for (const p of t.trabalhos) for (const x of p.extrato) assert.ok(+x.valor <= +p.valor_total);
  const f = await ok(5, 'vitalis', 'financeiro'); assert.ok(f.lancamentos.length); assert.ok(f.lancamentos.every(l => ['pago', 'estornado'].includes(l.situacao))); assert.ok(!f.provavel?.propostas);
});
test('assistente prepara, mas ato humano é recusado no banco', async () => {
  const robo = u(1, { client_id:'conector-de-teste' }); assert.equal((await robo('projetos', 'vitalis')).status, 'ok');
  for (const { acao } of await todos(`select acao from basalto.api_acoes where tipo = 'humano' and 'socia' = any(papeis::text[])`)) assert.equal((await robo(acao, 'vitalis', {})).status, 'ato_humano', acao);
});
test('convite: vale uma vez, para uma ou para as duas empresas, e só onde quem convida é sócia', async () => {
  const novo = async n => { await db.query(`insert into auth.users (id, email) values ($1, $2)`, [`00000000-0000-4000-8000-0000000000${n}`, `p${n}@exemplo.invalid`]); return async (a, e, d) => (await import('../banco.mjs')).pessoa(db, `00000000-0000-4000-8000-0000000000${n}`)(a, e, d); };
  const c = await ok(1, 'vitalis', 'convite_criar', { nome:'As Duas', papel:'operacao', ambientes:['vitalis', 'basalto'] }), a = await novo(11); assert.equal((await a('convite_aceitar', null, { codigo:c.codigo, nome:'As Duas' })).status, 'ok');
  assert.deepEqual((await a('sessao')).empresas.map(e => e.chave).sort(), ['basalto', 'vitalis']); for (const e of ['vitalis', 'basalto']) assert.ok((await ok(1, e, 'admin')).trilha.some(t => t.acao === 'acesso.convite' && /As Duas/.test(t.resumo)), 'a entrada fica na trilha das duas'); const b = await novo(12); assert.equal((await b('convite_aceitar', null, { codigo:c.codigo, nome:'Outra' })).aceito, false);
  const d = await ok(1, 'basalto', 'convite_criar', { nome:'Só Uma', papel:'operacao', ambientes:['basalto'] }); await b('convite_aceitar', null, { codigo:d.codigo, nome:'Só Uma' }); assert.deepEqual((await b('sessao')).empresas.map(e => e.chave), ['basalto']); assert.equal((await b('projetos', 'vitalis')).status, 'sem_permissao');
  assert.ok(!JSON.stringify(await todos('select * from basalto.convites')).includes(c.codigo), 'o código não fica gravado');
  // tentar códigos em série trava
  const e = await novo(13); let r; for (let i = 0; i < 40; i++) r = await e('convite_aceitar', null, { codigo:'XXXX-' + i, nome:'Teste' }); assert.equal(r.status, 'recusado'); assert.match(r.mensagem, /tentativas/i);
});
test('acesso vencido ou retirado fecha a porta na hora', async () => {
  await db.exec(`update basalto.papeis set vence_em = basalto.hoje() - 1 where registro = 4`); await nao(4, 'vitalis', 'meus_trabalhos', {}, null, 'sem_permissao');
  await ok(1, 'vitalis', 'acesso_mudar', { registro:2, papel:'operacao', ato:'revogar' }); await nao(2, 'vitalis', 'projetos', {}, null, 'sem_permissao');
});
test('a trilha não aceita mudança nem guarda o código do link', async () => {
  await assert.rejects(db.exec(`update basalto.trilha set resumo = 'x'`)); await assert.rejects(db.exec('delete from basalto.trilha')); assert.equal((await um(`select count(*)::int n from basalto.trilha where resumo ~ '#[0-9a-f]{24}'`)).n, 0);
});
