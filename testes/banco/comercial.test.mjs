import test from 'node:test'; import { mundo, venda, PDF, assert } from '../apoio.mjs';
const m = await mundo(); const { ok, nao, um, todos, db, publico } = m;

test('órgão com impedimento barra a proposta até a liberação por escrito', async () => {
  const org = await um(`select id from basalto.orgaos where impedimento limit 1`), v = await venda(m, { orgao_id:org.id, ate:'oportunidade' });
  assert.equal((await um('select impedimento from basalto.oportunidades where id = $1', [v.oportunidade])).impedimento, 'impedida'); const antes = await um('select count(*)::int n from basalto.propostas where oportunidade_id = $1 and estado in (\'enviada\')', [v.oportunidade]); assert.equal(antes.n, 0);
  const c = await m.u(1)('proposta_criar', 'vitalis', { oportunidade_id:v.oportunidade }); if (c.status === 'ok') { await ok(1, 'vitalis', 'proposta_salvar', { id:c.id, itens:[{ descricao:'x', valor:100 }], prazo_dias:5 }); const a = await m.u(1)('proposta_aprovar', 'vitalis', { id:c.id }); if (a.status === 'ok') { await m.u(1)('proposta_pdf', 'vitalis', { id:c.id, base64:PDF }); await nao(1, 'vitalis', 'proposta_enviar', { id:c.id, base:'https://exemplo.invalid/#' }, /imped/i); } } else assert.match(c.mensagem, /imped/i);
  await nao(1, 'vitalis', 'oportunidade_liberar', { id:v.oportunidade, por:'Autoridade' }); await ok(1, 'vitalis', 'oportunidade_liberar', { id:v.oportunidade, por:'Autoridade', documento:'Ofício guardado na pasta' });
  assert.equal((await um('select impedimento from basalto.oportunidades where id = $1', [v.oportunidade])).impedimento, 'liberada_por_escrito');
});
test('proposta não sai sem aprovação nem sem PDF', async () => {
  const v = await venda(m); await nao(1, 'vitalis', 'proposta_enviar', { id:v.proposta, base:'https://exemplo.invalid/#' }); await ok(1, 'vitalis', 'proposta_aprovar', { id:v.proposta }); await nao(1, 'vitalis', 'proposta_enviar', { id:v.proposta, base:'https://exemplo.invalid/#' }, /PDF/i);
  await nao(1, 'vitalis', 'proposta_salvar', { id:v.proposta, itens:[{ descricao:'x', valor:1 }] }); await nao(1, 'vitalis', 'proposta_pdf', { id:v.proposta, base64:Buffer.from('não é pdf').toString('base64') });
});
test('números não se repetem e seguem a empresa', async () => {
  const a = await venda(m), b = await venda(m), c = await venda(m, { empresa:'basalto' }); const n = (await todos('select numero, revisao, empresa from basalto.propostas order by criado_em desc limit 3')); assert.equal(new Set(n.map(x => x.numero)).size, 3); assert.ok(n.filter(x => x.empresa === 'vitalis').every(x => x.numero.startsWith('VTA-'))); assert.ok(n.filter(x => x.empresa === 'basalto').every(x => x.numero.startsWith('BSL-')));
});
test('o cliente vê só a proposta dele, aceita uma vez, e o projeto abre com parcelas', async () => {
  const v = await venda(m, { ate:'enviada', valor:2000 }), r = await publico('abrir', v.codigo); assert.equal(r.status, 'ok'); assert.ok(!/margem|valor_hora|custos|horas_previstas/.test(JSON.stringify(r)), 'o cliente não vê custo'); assert.equal((await publico('pdf', v.codigo)).base64.replace(/\s/g, ''), PDF);
  await db.query(`update basalto.comunicacoes set estado = 'aguarda_aprovacao' where false`); assert.equal((await publico('aceitar', v.codigo, { nome:'' })).status, 'recusado'); const a = await publico('aceitar', v.codigo, { nome:'Pessoa Teste', documento:'11222333000144', concordo:true, sha256:v.sha }); assert.equal(a.status, 'ok', JSON.stringify(a)); await publico('aceitar', v.codigo, { nome:'Pessoa Teste', documento:'11222333000144', concordo:true, sha256:v.sha });
  const p = await todos('select p.id, p.codigo from basalto.projetos p join basalto.propostas q on q.id = $1 and p.proposta_id = q.id', [v.proposta]); assert.equal(p.length, 1); const l = await todos('select valor, situacao from basalto.lancamentos where projeto_id = $1', [p[0].id]); assert.equal(l.reduce((s, x) => s + +x.valor, 0), 2000); assert.ok(l.some(x => x.situacao === 'a_vencer'));
});
test('link inventado, vencido ou revogado não abre nada, e insistir trava', async () => {
  const v = await venda(m, { ate:'enviada' }); await db.query(`update basalto.links set expira_em = now() - interval '1 day' where alvo_id = $1`, [v.proposta]); assert.equal((await publico('abrir', v.codigo)).status, 'vencido'); assert.ok(!JSON.stringify(await todos('select * from basalto.links')).includes(v.codigo), 'só o resumo do código fica no banco');
  let r; for (let i = 0; i < 40; i++) r = await publico('abrir', i.toString(16).padStart(48, 'a')); assert.equal(r.status, 'muitas_tentativas');
});
test('mensagem com campo por preencher não sai', async () => {
  const c = await um(`select cliente_id from basalto.projetos where codigo = '2026-003'`), r = await ok(1, 'vitalis', 'mensagem_preparar', { cliente_id:c.cliente_id, projeto:'2026-003', canal:'whatsapp', para:'5500911112222', corpo:'Olá [nome_do_contato]' }); await nao(1, 'vitalis', 'mensagem_decidir', { id:r.id, ato:'enviada' }, /colchetes/);
});
