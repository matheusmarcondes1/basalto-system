import test from 'node:test'; import { mundo, venda, assert } from '../apoio.mjs';
const m = await mundo(); const { ok, nao, um, todos, db } = m;

test('o financeiro é um só: as duas empresas mostram os mesmos lançamentos, no mesmo centro', async () => {
  const a = await ok(1, 'vitalis', 'financeiro'), b = await ok(1, 'basalto', 'financeiro'); assert.deepEqual(a.lancamentos.map(l => l.id).sort(), b.lancamentos.map(l => l.id).sort()); assert.deepEqual([...new Set(a.lancamentos.map(l => l.empresa))].sort(), ['basalto', 'vitalis']);
  assert.equal(a.centros.length, 1); assert.ok(a.lancamentos.every(l => l.centro_id === a.centros[0].id)); const s = l => l.filter(x => x.situacao === 'pago').reduce((t, x) => t + (x.natureza === 'receita' ? 1 : -1) * x.valor, 0); assert.equal(s(a.lancamentos), s(b.lancamentos));
});
test('pagamento da outra empresa pode ser registrado daqui, e a trilha fica na empresa certa', async () => {
  const l = await um(`select id from basalto.lancamentos where empresa = 'basalto' and situacao = 'a_vencer' and natureza = 'receita' limit 1`); await ok(1, 'vitalis', 'lancamento_baixar', { id:l.id }); assert.equal((await um(`select empresa from basalto.trilha where objeto_id = $1 or acao = 'lancamento.baixar' order by id desc limit 1`, [l.id])).empresa, 'basalto'); await nao(1, 'vitalis', 'lancamento_baixar', { id:l.id });
});
test('centro de custo novo vale para as duas, e código não se repete', async () => {
  const c = await ok(1, 'vitalis', 'centro_salvar', { nome:'Obras', codigo:'OBRAS' }); await nao(1, 'basalto', 'centro_salvar', { nome:'Outro', codigo:'OBRAS' }); const l = await ok(1, 'basalto', 'lancamento_salvar', { natureza:'despesa', descricao:'Teste', valor:50, vence_em:'2099-01-10', categoria:'ferramenta', centro_id:c.id }); assert.equal((await ok(1, 'vitalis', 'financeiro')).lancamentos.find(x => x.id === l.id).centro_id, c.id);
  const g = await um(`select id from basalto.centros_custo where codigo = 'GERAL'`), s = await ok(1, 'basalto', 'lancamento_salvar', { natureza:'despesa', descricao:'Sem centro', valor:5, vence_em:'2099-01-10', categoria:'ferramenta' }); assert.equal((await um('select centro_id from basalto.lancamentos where id = $1', [s.id])).centro_id, g.id);
});
test('repasse espera o cliente pagar', async () => {
  const p = await um(`select l.id, l.projeto_id from basalto.lancamentos l join basalto.projetos pr on pr.id = l.projeto_id where pr.codigo = '2026-003' and l.natureza = 'despesa' and l.situacao = 'previsto' limit 1`); assert.ok(p); const r = await um(`select id from basalto.lancamentos where projeto_id = $1 and natureza = 'receita' and situacao = 'previsto' limit 1`, [p.projeto_id]); await ok(1, 'vitalis', 'lancamento_liberar', { id:r.id, motivo:'Entrega feita' }); assert.equal((await um('select situacao from basalto.lancamentos where id = $1', [p.id])).situacao, 'previsto'); await ok(1, 'vitalis', 'lancamento_baixar', { id:r.id }); assert.equal((await um('select situacao from basalto.lancamentos where id = $1', [p.id])).situacao, 'a_vencer');
});
test('uma nota por recebimento, e nota só anda com aprovação', async () => {
  const l = await um(`select l.id from basalto.lancamentos l where natureza = 'receita' and not reembolsavel and cliente_id is not null and situacao in ('pago','a_vencer') and not exists (select 1 from basalto.notas_fiscais n where n.lancamento_id = l.id) limit 1`), n = await ok(1, 'vitalis', 'nota_preparar', { lancamento_id:l.id }); assert.equal((await ok(1, 'vitalis', 'nota_preparar', { lancamento_id:l.id })).id, n.id, 'a segunda vez devolve a mesma nota'); assert.equal((await um('select count(*)::int n from basalto.notas_fiscais where lancamento_id = $1', [l.id])).n, 1); await nao(1, 'vitalis', 'nota_mover', { id:n.id, estado:'emitida', numero:'1' }); await ok(1, 'vitalis', 'nota_mover', { id:n.id, estado:'aprovada', codigo_servico:'07.03' }); await ok(1, 'vitalis', 'nota_mover', { id:n.id, estado:'emitida', numero:'1' });
});
test('pago não se apaga: estorna com motivo', async () => {
  const l = await um(`select id from basalto.lancamentos l where situacao = 'pago' and not exists (select 1 from basalto.notas_fiscais n where n.lancamento_id = l.id) limit 1`); await nao(1, 'vitalis', 'lancamento_estornar', { id:l.id }); await ok(1, 'vitalis', 'lancamento_estornar', { id:l.id, motivo:'Lançado errado' }); assert.equal((await um('select situacao from basalto.lancamentos where id = $1', [l.id])).situacao, 'estornado');
});
test('a rotina pode rodar de novo sem repetir nada', async () => {
  await ok(1, 'vitalis', 'rotina_rodar'); await ok(1, 'basalto', 'rotina_rodar'); const n = async () => (await um(`select (select count(*) from basalto.lancamentos)::int l, (select count(*) from basalto.comunicacoes)::int c, (select count(*) from basalto.atividades)::int a`)); const antes = await n(); await ok(1, 'vitalis', 'rotina_rodar'); await ok(1, 'basalto', 'rotina_rodar'); assert.deepEqual(await n(), antes);
  assert.equal((await um(`select count(*)::int n from basalto.comunicacoes where automacao is not null and estado = 'enviada' and aprovada_por is null`)).n, 0, 'nada sai sozinho');
});
