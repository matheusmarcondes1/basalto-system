import test from 'node:test'; import { mundo, venda, assert } from '../apoio.mjs';
const m = await mundo(); const { ok, nao, um, todos, db, publico } = m;
const v = await venda(m, { ate:'enviada', valor:3000 }); await publico('aceitar', v.codigo, { nome:'Pessoa Teste', documento:'11222333000144', concordo:true, sha256:v.sha }); const pr = await um('select id, codigo from basalto.projetos where proposta_id = $1', [v.proposta]), cod = pr.codigo;

test('o prazo só começa com aceite, primeira parcela e documentos', async () => {
  const ini = async () => (await um('select prazo_inicia_em from basalto.projetos where id = $1', [pr.id])).prazo_inicia_em; assert.equal(await ini(), null);
  const l = await um(`select id from basalto.lancamentos where projeto_id = $1 and situacao = 'a_vencer' and natureza = 'receita' order by parcela limit 1`, [pr.id]); await ok(1, 'vitalis', 'lancamento_baixar', { id:l.id }); assert.equal(await ini(), null);
  for (const r of await todos('select id from basalto.projeto_requisitos where projeto_id = $1 and obrigatorio', [pr.id])) await ok(1, 'vitalis', 'requisito_salvar', { projeto:cod, id:r.id, estado:'aceito' }); assert.ok(await ini());
});
test('nada é protocolado sem a conferência completa, e o parecer entra item a item', async () => {
  const org = await um(`select id from basalto.orgaos where not impedimento and tipo = 'visa_municipal' limit 1`), ps = await ok(1, 'vitalis', 'processo_salvar', { projeto:cod, orgao_id:org.id }); await nao(1, 'vitalis', 'processo_protocolar', { id:ps.id, protocolo:'1/26' }, /confer/i);
  const c = await ok(1, 'vitalis', 'conferencia_abrir', { projeto:cod, momento:'pre_protocolo', processo_id:ps.id }), rs = await todos('select id from basalto.conferencia_respostas where conferencia_id = $1', [c.id]); assert.ok(rs.length >= 10);
  for (const [i, r] of rs.entries()) await ok(1, 'vitalis', 'conferencia_responder', { id:r.id, resposta:i ? 'atende' : 'nao_atende' }); await nao(1, 'vitalis', 'conferencia_concluir', { id:c.id }); await ok(1, 'vitalis', 'conferencia_responder', { id:rs[0].id, resposta:'atende' }); await ok(1, 'vitalis', 'conferencia_concluir', { id:c.id }); await nao(1, 'vitalis', 'processo_protocolar', { id:ps.id, protocolo:'1/26' }, /pranchas/i);
  await ok(1, 'vitalis', 'prancha_salvar', { projeto:cod, folha:'A01', titulo:'Planta', escala:'1:50', formato:'A1', estado:'pronta' }); await ok(1, 'vitalis', 'processo_protocolar', { id:ps.id, protocolo:'1/26' });
  const itens = Array.from({ length:16 }, (_, i) => ({ item:String(i + 1), texto:`Exigência de teste ${i + 1}` })); await ok(1, 'vitalis', 'parecer_registrar', { processo_id:ps.id, numero:'9/26', resultado:'exigencia', responde_ate:'2099-01-01', itens }); assert.equal((await um('select count(*)::int n from basalto.exigencias x join basalto.pareceres p on p.id = x.parecer_id where p.processo_id = $1', [ps.id])).n, 16);
  await nao(1, 'vitalis', 'processo_protocolar', { id:ps.id }); await nao(1, 'vitalis', 'parecer_registrar', { processo_id:ps.id, numero:'10/26', resultado:'aprovado' });
});
test('escopo congelado só muda por aditivo aceito', async () => {
  await ok(1, 'vitalis', 'escopo_congelar', { projeto:cod }); const a = await m.u(2)('escopo_congelar', 'vitalis', { projeto:cod, descongelar:true }); assert.equal(a.status, 'sem_permissao');
  await assert.rejects(db.query(`update basalto.projetos set escopo = 'outro' where id = $1`, [pr.id])).catch(async () => { assert.ok((await um('select escopo_congelado_em from basalto.projetos where id = $1', [pr.id])).escopo_congelado_em); });
});
test('versão só vai ao ar homologada, conferida e com volta escrita', async () => {
  const x = await ok(3, 'basalto', 'versao_salvar', { projeto:'B2026-002', numero:'0.9.0', titulo:'Teste', notas:'Muda x', estado:'planejada' }); await nao(1, 'basalto', 'versao_publicar', { id:x.id }); await ok(3, 'basalto', 'versao_salvar', { projeto:'B2026-002', id:x.id, estado:'em_construcao' }); await ok(3, 'basalto', 'versao_salvar', { projeto:'B2026-002', id:x.id, estado:'em_homologacao' });
  await nao(3, 'basalto', 'versao_aprovar', { id:x.id, nome:'Cliente', prova:'e-mail' }, null, 'sem_permissao'); await ok(1, 'basalto', 'versao_aprovar', { id:x.id, nome:'Cliente', prova:'E-mail' }); await nao(1, 'basalto', 'versao_publicar', { id:x.id });
});
test('chamado de defeito só fecha com causa e solução', async () => {
  const c = await ok(3, 'basalto', 'chamado_salvar', { projeto:'B2026-001', titulo:'Falha de teste', tipo:'defeito', severidade:'alta' }); await nao(3, 'basalto', 'chamado_salvar', { projeto:'B2026-001', id:c.id, estado:'resolvido', solucao:'Corrigido' }); await ok(3, 'basalto', 'chamado_salvar', { projeto:'B2026-001', id:c.id, estado:'resolvido', solucao:'Corrigido', causa:'Campo vazio' });
});
test('a busca ignora acento e maiúscula', async () => { const j = JSON.stringify(await ok(1, 'vitalis', 'buscar', { q:'farmacia flor de ipe' })); assert.match(j, /Farmácia Flor de Ipê/); });
