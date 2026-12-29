/* O extrato do banco: o que entra uma vez só, o que se liga ao lançamento certo e quem pode. */
import test from 'node:test'; import { mundo, assert } from '../apoio.mjs';
const m = await mundo(), { ok, nao, um, todos, db } = m; await db.exec('delete from basalto.extrato_linhas; delete from basalto.extrato_regras; delete from basalto.contas');
const dia = async n => (await um(`select (basalto.hoje() - $1::int)::text d`, [n])).d, D = await Promise.all([0, 1, 2, 3, 4, 5].map(dia)), ver = (n = 1, e = 'vitalis') => ok(n, e, 'extrato');
const l = (d, valor, texto, referencia = '') => ({ data:D[d], valor, texto, referencia }), trazer = (linhas, x = {}) => ok(1, 'vitalis', 'extrato_receber', { linhas, ...x }), acha = async t => (await ver()).pendentes.find(x => x.texto.includes(t));
const conta = async (descricao, valor, x = {}) => (await ok(1, 'vitalis', 'lancamento_salvar', { natureza:'despesa', descricao, valor, vence_em:D[2], categoria:'outros', ...x })).id, situacao = id => um(`select situacao, valor::float v, pago_em::text d, conciliacao c, empresa e from basalto.lancamentos where id = $1`, [id]);

test('trazer de novo não duplica, nem trocando de formato', async () => {
  const a = [l(1, -50, 'Compra - PADARIA', 'aa'), l(1, -50, 'Compra - PADARIA', 'bb'), l(2, 300, 'Pix - FULANA', 'cc')]; assert.deepEqual([(await trazer(a, { saldo:1000, saldo_em:D[1], banco:'Nubank' })).novas, (await trazer(a)).novas], [3, 0]);
  const s = await ver(); assert.equal(s.contas.length, 1); assert.equal(s.contas[0].nome, 'Nubank'); assert.equal(s.contas[0].titular, 'vitalis'); assert.equal(+s.contas[0].saldo, 1000);
  assert.equal((await trazer(a.map(x => ({ ...x, referencia:'' })))).novas, 0, 'o CSV do mesmo período'); assert.equal((await trazer([...a.map(x => ({ ...x, referencia:'' })), l(1, -50, 'Compra - PADARIA')])).novas, 1, 'a terceira compra igual é nova'); assert.equal((await trazer([l(1, -50, 'Compra - PADARIA', 'dd')])).novas, 0, 'e o OFX depois a reconhece');
  assert.equal((await trazer([l(3, -7, 'Tarifa A', '0'), l(3, -8, 'Tarifa B', '0')])).novas, 2, 'banco que repete o identificador'); await trazer([l(4, -1, 'velho', 'zz')], { saldo:5, saldo_em:D[4] }); assert.equal(+(await ver()).contas[0].saldo, 1000, 'saldo velho não apaga o novo');
});
test('arquivo ruim é recusado inteiro', async () => {
  const n = (await ver()).n_pendentes; await nao(1, 'vitalis', 'extrato_receber', { linhas:[] }); await nao(1, 'vitalis', 'extrato_receber', { linhas:[l(1, -5, 'boa', 'x1'), { data:'ontem', valor:5 }] }); await nao(1, 'vitalis', 'extrato_receber', { linhas:[{ data:'2099-01-01', valor:-5, texto:'agendado' }] }, /futuras/); await nao(1, 'vitalis', 'extrato_receber', { linhas:[{ data:D[1], valor:'5; drop' }] }); assert.equal((await ver()).n_pendentes, n);
});
test('conferir paga o que estava em aberto, na data do banco, e desfazer solta', async () => {
  const id = await conta('Aluguel da sala', 900); await trazer([l(3, -900, 'Pix enviado - IMOBILIARIA', 'al')]); const x = await acha('IMOBILIARIA'); assert.equal(x.sugestoes[0].id, id);
  await ok(1, 'basalto', 'extrato_conferir', { id:x.id, lancamento_id:id }); assert.deepEqual(await situacao(id), { situacao:'pago', v:900, d:D[3], c:'conciliado', e:'vitalis' }); await nao(1, 'vitalis', 'extrato_conferir', { id:x.id, lancamento_id:id });
  await ok(1, 'vitalis', 'extrato_fora', { id:x.id, voltar:true }); assert.equal((await situacao(id)).c, 'pendente'); assert.equal((await situacao(id)).situacao, 'pago'); await ok(1, 'vitalis', 'extrato_conferir', { id:x.id, lancamento_id:id });
  await ok(1, 'vitalis', 'lancamento_estornar', { id, motivo:'Teste' }); assert.ok(await acha('IMOBILIARIA'), 'estorno devolve a linha para conferir');
});
test('valor diferente só com confirmação, e nunca em parcela, folha ou lançamento pago', async () => {
  const luz = await conta('Conta de luz', 200); await trazer([l(2, -213.45, 'Débito automático - ENERGIA', 'en'), l(2, 77.7, 'Pix - CLIENTE MENOR', 'me')]); const x = await acha('ENERGIA'); await nao(1, 'vitalis', 'extrato_conferir', { id:x.id, lancamento_id:luz }, /R\$ 213,45/);
  const pago = await conta('Outra conta', 100); await ok(1, 'vitalis', 'lancamento_baixar', { id:pago }); await nao(1, 'vitalis', 'extrato_conferir', { id:x.id, lancamento_id:pago, ajustar:true });
  await ok(1, 'vitalis', 'extrato_conferir', { id:x.id, lancamento_id:luz, ajustar:true }); assert.equal((await situacao(luz)).v, 213.45);
  const y = await acha('CLIENTE MENOR'), parcela = await um(`select id from basalto.lancamentos where parcela is not null and natureza = 'receita' and situacao in ('previsto','a_vencer') limit 1`); await nao(1, 'vitalis', 'extrato_conferir', { id:y.id, lancamento_id:parcela.id, ajustar:true }); await nao(1, 'vitalis', 'extrato_conferir', { id:y.id, lancamento_id:luz, ajustar:true });
});
test('o que se lembra é reconhecido depois, na marca certa', async () => {
  await trazer([l(4, -59.9, 'Compra no débito - NUVEM EXEMPLO', 'n1'), l(1, -61.2, 'Compra no débito - NUVEM EXEMPLO', 'n2'), l(1, 61.2, 'Estorno - NUVEM EXEMPLO', 'n3')]); const s = (await ver()).pendentes.filter(x => /NUVEM/.test(x.texto)), a = s.find(x => +x.valor === -59.9); assert.equal(a.regra?.id, undefined);
  await nao(1, 'vitalis', 'extrato_lancar', { id:a.id, categoria:'ferramenta', lembrar:true, contem:'outra coisa' }); await nao(1, 'vitalis', 'extrato_lancar', { id:a.id }); const r = await ok(1, 'vitalis', 'extrato_lancar', { id:a.id, categoria:'ferramenta', descricao:'Nuvem', empresa:'basalto', lembrar:true, contem:'Nuvem' }); assert.deepEqual(await situacao(r.id), { situacao:'pago', v:59.9, d:D[4], c:'conciliado', e:'basalto' });
  const b = (await ver()).pendentes.filter(x => /NUVEM/.test(x.texto)), sai = b.find(x => x.valor < 0), entra = b.find(x => x.valor > 0); assert.equal(sai.regra.descricao, 'Nuvem'); assert.equal(entra.regra?.id, undefined, 'regra de saída não serve para entrada');
  assert.equal((await ok(1, 'vitalis', 'extrato_lote', { ids:[sai.id, entra.id] })).n, 1); const n = await um(`select l.empresa e, l.situacao s from basalto.extrato_linhas x join basalto.lancamentos l on l.id = x.lancamento_id where x.id = $1`, [sai.id]); assert.deepEqual(n, { e:'basalto', s:'pago' });
  await ok(1, 'vitalis', 'extrato_fora', { id:entra.id, motivo:'Compra e estorno' }); await nao(1, 'vitalis', 'extrato_fora', { id:entra.id, motivo:'De novo' }); const v = (await ver()); assert.equal(v.linhas.find(x => x.id === entra.id)?.situacao ?? 'fora', 'fora');
});
test('só gente do dinheiro vê e confere; conector não lê nem confere', async () => {
  const x = (await ver()).pendentes[0]; for (const a of ['extrato', 'extrato_receber', 'extrato_conferir', 'extrato_lancar', 'extrato_lote', 'extrato_fora', 'conta_salvar']) for (const p of [2, 5]) await nao(p, 'vitalis', a, { id:x.id }, null, 'sem_permissao'); assert.ok(!('banco' in await ok(5, 'vitalis', 'financeiro')), 'a contadora não vê o saldo');
  const { pessoa } = await import('../banco.mjs'), robo = pessoa(db, '00000000-0000-4000-8000-000000000001', { client_id:'assistente' }); assert.equal((await robo('extrato', 'vitalis')).status, 'recusado'); for (const a of ['extrato_conferir', 'extrato_lancar', 'extrato_lote', 'extrato_fora']) assert.equal((await robo(a, 'vitalis', { id:x.id })).status, 'ato_humano', a);
});
test('a caixa lembra o que falta, e órgão novo diz o tipo', async () => {
  const tem = async e => (await ok(1, e, 'caixa')).itens.some(i => i.id === 'extrato:pendentes'); assert.deepEqual([await tem('vitalis'), await tem('basalto')], [true, false], 'um aviso só, na dona da conta'); await nao(1, 'vitalis', 'orgao_salvar', { nome:'Prefeitura de Teste' }, /tipo/); assert.ok((await ok(1, 'vitalis', 'orgao_salvar', { nome:'Prefeitura de Teste', tipo:'prefeitura' })).id);
});
