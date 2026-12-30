import test from 'node:test'; import { mundo, assert } from '../apoio.mjs';
const m = await mundo(); const { ok, nao, um, todos, db } = m;
// a equipe e as folhas da demonstração saem: aqui cada teste cria as suas. Pagamento não se apaga pelo sistema, daí a trava desligada só para isto
await db.exec(`delete from basalto.extrato_linhas; alter table basalto.lancamentos disable trigger user; delete from basalto.lancamentos where folha_id is not null; alter table basalto.lancamentos enable trigger user;
  delete from basalto.folha_itens; delete from basalto.folhas; delete from basalto.ausencias; delete from basalto.colaborador_documentos; delete from basalto.remuneracoes; delete from basalto.colaboradores`);
const conta = async (sql, a = []) => (await um(`select ${sql} v`, a)).v;
const INSS = `(select dados from basalto.referencias where tipo = 'inss' and vigente_de = '2026-01-01')`, IRRF = `(select dados from basalto.referencias where tipo = 'irrf' and vigente_de = '2026-01-01')`;
const pessoa = async (x = {}) => (await ok(1, x.empresa || 'vitalis', 'colaborador_salvar', { nome:'Pessoa Teste', cargo:'Projetista', vinculo:'clt', admissao:'2026-01-05', atua_em:['vitalis'], ...x })).id;
const abrir = (e, competencia, x = {}) => ok(1, e, 'folha_abrir', { competencia, ...x });

test('imposto de renda bate com o exemplo publicado pela Receita', async () => {
  const r = await conta(`basalto.irrf_mensal(6000, 649.60, 0, ${IRRF})`); assert.equal(r.imposto, 562.63); assert.equal(r.valor, 382.88); assert.equal(r.desconto, 'legal');
  assert.equal((await conta(`basalto.irrf_mensal(5000, 0, 0, ${IRRF})`)).valor, 0, 'até cinco mil não paga'); assert.equal((await conta(`basalto.irrf_mensal(7350.01, 0, 0, ${IRRF})`)).reducao, 0, 'acima do limite não há redução'); assert.equal((await conta(`basalto.irrf_mensal(2000, 150, 3, ${IRRF})`)).valor, 0);
});
test('INSS soma faixa por faixa e para no teto', async () => {
  assert.equal(+await conta(`basalto.inss_progressivo(1621, ${INSS})`), 121.58); assert.equal(+await conta(`basalto.inss_progressivo(3000, ${INSS})`), 248.60); assert.equal(+await conta(`basalto.inss_progressivo(8475.55, ${INSS})`), 988.09); assert.equal(+await conta(`basalto.inss_progressivo(30000, ${INSS})`), 988.09);
  assert.equal(+await conta(`basalto.inss_individual(5000, ${INSS})`), 550); assert.equal(+await conta(`basalto.inss_individual(20000, ${INSS})`), 932.31);
});
test('salário sai até o quinto dia útil, e guia nunca vence em dia sem banco', async () => {
  for (const [mes, dia] of [['2026-09-01', '2026-10-06'], ['2026-10-01', '2026-11-06']]) assert.equal(await conta(`basalto.quinto_dia_util($1)::text`, [mes]), dia);
  assert.equal(await conta(`basalto.util_ate('2026-12-20')::text`), '2026-12-18');
});
test('salário e CPF só para a sociedade e o financeiro; a equipe vê nome e cargo', async () => {
  const id = await pessoa({ empresa:'basalto', atua_em:['basalto'], nome:'Ana Teste', documento:'529.982.247-25', vinculo:'estagio', remuneracao:1500 }), a = (await ok(1, 'vitalis', 'equipe')).pessoas.find(p => p.id === id); assert.equal(+a.remuneracao, 1500);
  assert.equal(a.empresa, 'vitalis', 'quem contrata é a pessoa jurídica'); assert.deepEqual(a.atua_em, ['basalto'], 'onde atua é outra coisa');
  const b = (await ok(2, 'vitalis', 'equipe')).pessoas.find(p => p.id === id); assert.equal(b.nome, 'Ana Teste'); for (const k of ['remuneracao', 'vinculo', 'admissao', 'ferias', 'documento']) assert.ok(!(k in b), k);
  await nao(2, 'vitalis', 'colaborador', { id }, null, 'sem_permissao'); await nao(5, 'vitalis', 'colaborador', { id }, null, 'sem_permissao'); await nao(4, 'vitalis', 'equipe', {}, null, 'sem_permissao');
  const t = JSON.stringify(await todos(`select resumo, antes, depois from basalto.trilha where objeto = 'colaborador'`)); assert.ok(!t.includes('52998224725') && !t.includes('1500'), 'a trilha não repete CPF nem salário');
  await nao(1, 'vitalis', 'colaborador_salvar', { nome:'X Y', cargo:'c', vinculo:'clt', admissao:'2026-01-01', documento:'11111111111' }); await nao(1, 'vitalis', 'colaborador_salvar', { nome:'Outra', cargo:'c', vinculo:'clt', admissao:'2026-01-01', documento:'52998224725' });
});
test('a folha calcula cada vínculo, fecha uma vez e vira conta a pagar', async () => {
  await db.query(`update basalto.colaboradores set situacao = 'desligado', desligamento = '2026-01-01', admissao = '2026-01-01' where empresa = 'vitalis' or empresa = 'basalto'`);
  const clt = await pessoa({ remuneracao:3000, nome:'Um CLT' }), pro = await pessoa({ remuneracao:5000, vinculo:'prolabore', nome:'Dois Sócia' }), est = await pessoa({ remuneracao:1200, vinculo:'estagio', nome:'Três Estágio' }), pj = await pessoa({ remuneracao:7000, vinculo:'pj', nome:'Quatro PJ' });
  const { id } = await abrir('vitalis', '2026-10'), f = (await ok(1, 'vitalis', 'folha', { id })).folha, de = x => f.itens.find(i => i.colaborador_id === x); assert.equal(f.itens.length, 4); assert.equal((await abrir('vitalis', '2026-10')).id, id, 'abrir de novo devolve a mesma'); assert.equal((await abrir('basalto', '2026-10')).id, id, 'a folha é uma só, aberta de qualquer ambiente');
  assert.deepEqual([de(clt).inss, de(clt).irrf, de(clt).fgts, de(clt).liquido].map(Number), [248.60, 0, 240, 2751.40]); assert.deepEqual([de(pro).inss, de(pro).fgts, de(pro).liquido].map(Number), [550, 0, 4450]); assert.deepEqual([de(est).inss, de(est).fgts, de(est).liquido].map(Number), [0, 0, 1200]); assert.deepEqual([de(pj).inss, de(pj).irrf, de(pj).liquido].map(Number), [0, 0, 7000]);
  await ok(1, 'vitalis', 'folha_item_salvar', { id:de(clt).id, base:3000, extras:[{ nome:'Hora extra', tipo:'provento', valor:200, incide:true }, { nome:'Vale-transporte', tipo:'desconto', valor:100, incide:false }] }); await ok(1, 'vitalis', 'folha_salvar', { id, pagar_em:'2026-11-06', guias:[{ nome:'INSS da empresa', valor:640 }] });
  await nao(2, 'vitalis', 'folha_mover', { id, estado:'fechada' }, null, 'sem_permissao'); await ok(1, 'vitalis', 'folha_mover', { id, estado:'fechada' }); await nao(1, 'vitalis', 'folha_mover', { id, estado:'fechada' });
  const l = await todos(`select descricao, valor::float v, vence_em::text d, categoria from basalto.lancamentos where folha_id = $1 order by valor`, [id]), g = n => l.find(x => x.descricao.startsWith(n)); assert.equal(l.length, 7);
  assert.equal(g('Um CLT').v, 2827.40); assert.equal(g('INSS descontado').v, 822.60); assert.equal(g('FGTS').v, 256); assert.equal(g('INSS da empresa').v, 640); assert.equal(g('FGTS').d, '2026-11-19', '20 de novembro é feriado: antecipa');
  const i = await um(`select sum(bruto)::float b, sum(liquido + inss + irrf + outros)::float s from basalto.folha_itens where folha_id = $1`, [id]); assert.equal(i.b, i.s, 'bruto é igual a líquido mais descontos');
  await nao(1, 'vitalis', 'folha_item_salvar', { id:de(clt).id, base:1 }); await nao(1, 'vitalis', 'remuneracao_salvar', { id:clt, desde:'2026-10-01', valor:9999 }); await ok(1, 'vitalis', 'remuneracao_salvar', { id:clt, desde:'2026-11-01', valor:3300 });
  assert.ok((await ok(5, 'vitalis', 'folha')).folhas.some(x => x.id === id), 'a contadora vê a folha fechada');
});
test('reabrir cancela as contas, e depois de um pagamento não reabre', async () => {
  const { id } = await um(`select id from basalto.folhas where competencia = '2026-10-01' and empresa = 'vitalis'`); await nao(1, 'vitalis', 'folha_mover', { id, estado:'aberta' }); await ok(1, 'vitalis', 'folha_mover', { id, estado:'aberta', motivo:'Faltou uma hora extra' }); assert.equal((await um(`select count(*)::int n from basalto.lancamentos where folha_id = $1 and situacao <> 'cancelado'`, [id])).n, 0);
  assert.ok(!(await ok(5, 'vitalis', 'folha')).folhas.some(x => x.id === id), 'aberta, some para a contadora'); await nao(1, 'vitalis', 'folha_salvar', { id, apagar:true }); await ok(1, 'vitalis', 'folha_mover', { id, estado:'fechada' });
  const l = await um(`select id from basalto.lancamentos where folha_id = $1 and situacao = 'a_vencer' limit 1`, [id]); await ok(1, 'vitalis', 'lancamento_baixar', { id:l.id }); await nao(1, 'vitalis', 'folha_mover', { id, estado:'aberta', motivo:'De novo' });
});
test('mês sem tabela oficial é recusado; com a tabela cadastrada, passa', async () => {
  await assert.rejects(db.query(`insert into basalto.folhas (empresa, competencia, pagar_em) values ('basalto','2027-01-02','2027-02-05')`)); await db.exec(`create or replace function basalto.hoje() returns date language sql stable as $$ select '2027-01-25'::date $$`);
  const r = await nao(1, 'vitalis', 'folha_abrir', { competencia:'2027-01' }); assert.match(r.mensagem, /tabela do INSS para 01\/2027/); assert.ok((await ok(1, 'vitalis', 'caixa')).itens.some(i => i.id.startsWith('tabela:inss')));
  const faixas = [{ ate:1700, aliquota:7.5 }, { ate:3000, aliquota:9 }]; await nao(1, 'vitalis', 'referencia_salvar', { tipo:'inss', vigente_de:'2027-01-01', fonte:'Portaria de teste', faixas:[...faixas].reverse(), individual:11 }); await nao(1, 'vitalis', 'referencia_salvar', { tipo:'inss', vigente_de:'2026-01-01', fonte:'Portaria de teste', faixas, individual:11 });
  await ok(1, 'vitalis', 'referencia_salvar', { tipo:'inss', vigente_de:'2027-01-01', vigente_ate:'2027-12-31', fonte:'Portaria de teste', faixas, individual:11 }); await abrir('vitalis', '2027-01');
});
test('13º, férias e rescisão só com os valores da contabilidade', async () => {
  const { id } = await abrir('vitalis', '2026-12', { tipo:'decimo' }), c = await um(`select id from basalto.colaboradores where nome = 'Um CLT'`); await nao(1, 'vitalis', 'folha_item_salvar', { folha_id:id, colaborador_id:c.id, base:3000 }); const r = await ok(1, 'vitalis', 'folha_item_salvar', { folha_id:id, colaborador_id:c.id, bruto:3000, inss:248.60, irrf:0, outros:1500 }); assert.equal(+r.liquido, 1251.40);
});
test('cada pessoa pede a própria ausência; a sociedade responde', async () => {
  await ok(1, 'vitalis', 'colaborador_salvar', { nome:'Lia Teste', cargo:'Arquitetura', vinculo:'clt', admissao:'2025-02-01', atua_em:['vitalis'], registro:2 }); const a = await ok(2, 'vitalis', 'ausencia_salvar', { tipo:'ferias', inicio:'2027-03-01', fim:'2027-03-10' }); await nao(2, 'vitalis', 'ausencia_salvar', { tipo:'folga', inicio:'2027-03-05' });
  await nao(2, 'vitalis', 'ausencia_decidir', { id:a.id, situacao:'aprovada' }, null, 'sem_permissao'); assert.ok((await ok(1, 'vitalis', 'caixa')).itens.some(i => i.id === 'aus:' + a.id)); await ok(1, 'vitalis', 'ausencia_decidir', { id:a.id, situacao:'aprovada' }); await nao(2, 'vitalis', 'ausencia_salvar', { cancelar:a.id });
  assert.equal((await ok(3, 'basalto', 'equipe')).ausencias.find(x => x.id === a.id).tipo, undefined, 'o resto da equipe não vê o motivo'); const eu = (await ok(2, 'vitalis', 'equipe')).eu; assert.equal(eu.ferias.saldo, 20);
});
test('quem saiu e ainda tem acesso aparece na caixa', async () => {
  const c = await um(`select id from basalto.colaboradores where nome = 'Lia Teste'`); await ok(1, 'vitalis', 'colaborador_desligar', { id:c.id, desligamento:'2027-01-20', motivo:'Pedido da pessoa' }); assert.ok((await ok(1, 'vitalis', 'caixa')).itens.some(i => i.id === 'desl:' + c.id));
});
test('dado de colaborador não sai pelo assistente', async () => {
  const { pessoa:p } = await import('../banco.mjs'); const robo = p(db, '00000000-0000-4000-8000-000000000001', { client_id:'assistente' }); const c = await um('select id from basalto.colaboradores limit 1');
  assert.equal((await robo('colaborador', 'vitalis', { id:c.id })).status, 'recusado'); assert.equal((await robo('folha', 'vitalis')).status, 'recusado'); assert.ok(!('remuneracao' in (await robo('equipe', 'vitalis')).pessoas[0])); assert.equal((await robo('folha_mover', 'vitalis', {})).status, 'ato_humano');
});
test('cargo e papel mudam pela equipe: cada empresa pela sociedade dela, e ninguém se tranca para fora', async () => {
  await db.exec('update basalto.colaboradores set registro = null');
  const reg = async nome => (await um('select registro r from basalto.membros where nome = $1', [nome])).r, marina = await reg('Marina Duarte'), lia = await reg('Lia Campos'), lista = async (n = 1, e = 'vitalis') => (await ok(n, e, 'equipe')).sem_ficha, de = async (r, n, e) => (await lista(n, e)).find(p => p.registro === r);
  const antes = await de(marina); assert.deepEqual(antes.papeis, { vitalis:['socia'], basalto:['socia'] }, 'quem entra no sistema aparece mesmo sem ficha'); assert.ok(!(await lista()).some(p => p.nome === 'Sônia Lima'), 'contabilidade não é da equipe'); assert.equal((await de(marina, 2)).papeis, undefined); assert.equal((await de(marina, 2)).email, undefined, 'o e-mail de entrar não aparece para colegas');
  await ok(1, 'vitalis', 'pessoa_salvar', { registro:marina, nome:'Marina  Duarte', cargo:'Sócia administradora' }); const s = await ok(1, 'vitalis', 'sessao'); assert.equal(s.eu.funcao, 'Sócia administradora'); assert.equal(s.eu.nome, 'Marina Duarte'); assert.equal(s.empresas.find(e => e.chave === 'vitalis').dominios.papel.find(d => d.chave === 'socia').nome, 'Sociedade', 'o nome do papel não supõe gênero');
  await ok(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', cargo:'Projetista', papeis:{ vitalis:['operacao', 'financeiro'], basalto:['operacao'] } }); assert.deepEqual((await de(lia)).papeis, { vitalis:['financeiro', 'operacao'], basalto:['operacao'] }); assert.equal((await ok(2, 'basalto', 'projetos')).status, 'ok');
  await ok(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', cargo:'Projetista', papeis:{ vitalis:['operacao'], basalto:[] } }); await nao(2, 'basalto', 'projetos', {}, null, 'sem_permissao');
  assert.deepEqual((await todos(`select empresa, acao from basalto.trilha where acao like 'acesso.%' and objeto_id = $1 order by id desc limit 2`, [String(lia)])).map(t => `${t.empresa} ${t.acao}`).sort(), ['basalto acesso.revogar', 'vitalis acesso.revogar'], 'a trilha fica na empresa certa');
  await nao(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', papeis:{ vitalis:[] } }, /ao menos um papel/); await nao(1, 'vitalis', 'pessoa_salvar', { registro:marina, nome:'Marina Duarte', papeis:{ vitalis:['operacao'] } }, /Você não tira de si/); await nao(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', papeis:{ vitalis:['operacao', 'contador'] } }, /convite/);
  await nao(2, 'vitalis', 'pessoa_salvar', { registro:marina, nome:'Outro' }, null, 'sem_permissao'); assert.equal((await m.u(1, { client_id:'x' })('pessoa_salvar', 'vitalis', { registro:lia, nome:'Z Z' })).status, 'ato_humano');
  await ok(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', papeis:{ vitalis:['operacao', 'socia'] } }); await nao(2, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', papeis:{ basalto:['operacao'] } }, /sociedade dela/); await ok(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', papeis:{ vitalis:['operacao'] } });
  const id = await pessoa({ nome:'Lia Campos', cargo:'Arquiteta', registro:lia }); assert.equal((await um('select funcao f from basalto.membros where registro = $1', [lia])).f, 'Arquiteta', 'a ficha e a conta dizem o mesmo cargo'); assert.equal(await de(lia), undefined);
  await ok(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos Teste', cargo:'Coordenação' }); const f = await ok(1, 'vitalis', 'colaborador', { id }); assert.equal(f.pessoa.cargo, 'Coordenação'); assert.equal(f.pessoa.nome, 'Lia Campos Teste'); assert.deepEqual(f.papeis, { vitalis:['operacao'] }); await nao(1, 'vitalis', 'pessoa_salvar', { registro:lia, nome:'Lia Campos', cargo:'' }, /cargo/);
});
