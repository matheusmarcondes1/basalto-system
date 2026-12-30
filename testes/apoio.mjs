// O que os testes de banco repetem: um banco com a demonstração carregada e atalhos.
import assert from 'node:assert/strict';
import { subir, pessoa, visitante } from './banco.mjs';
export const uid = n => `00000000-0000-4000-8000-00000000000${n}`;
export const PDF = Buffer.from('%PDF-1.4\n' + '% documento de teste\n'.repeat(60) + '%%EOF\n').toString('base64');
export async function mundo() {
  const db = await subir({ demo:true }), u = (n, o) => pessoa(db, uid(n), o), um = async (sql, p) => (await db.query(sql, p)).rows[0], todos = async (sql, p) => (await db.query(sql, p)).rows;
  // os assistentes que os testes usam já entram autorizados
  await db.exec(`insert into basalto.conexoes (registro, cliente_id, nome, vence_em) select registro, c, 'Assistente de teste', now() + interval '30 days' from basalto.membros, unnest(array['x', 'assistente', 'conector-de-teste']) c`);
  // chama e exige que dê certo, ou que recuse
  const ok = async (n, e, acao, d = {}) => { const r = await u(n)(acao, e, d); assert.equal(r.status, 'ok', `${acao}: ${JSON.stringify(r).slice(0, 300)}`); return r; };
  const nao = async (n, e, acao, d = {}, padrao, status = 'recusado') => { const r = await u(n)(acao, e, d); assert.equal(r.status, status, `${acao} deveria ser ${status}: ${JSON.stringify(r).slice(0, 300)}`); if (padrao) assert.match(r.mensagem || '', padrao); return r; };
  return { db, u, um, todos, ok, nao, publico:visitante(db) };
}
// cliente, unidade e oportunidade novos, com proposta até o ponto pedido
export async function venda(m, { empresa = 'vitalis', orgao_id, valor = 1000, ate = 'rascunho' } = {}) {
  const { ok } = m; if (empresa === 'vitalis' && !orgao_id) orgao_id = (await m.um(`select id from basalto.orgaos where not impedimento and municipio is not null and tipo = 'visa_municipal' limit 1`)).id;
  const c = await ok(1, empresa, 'cliente_salvar', { razao_social:'Teste ' + Math.random().toString(36).slice(2, 8), contato_nome:'Pessoa Teste', contato_telefone:'5500911112222', contato_email:'teste@exemplo.invalid' });
  const tip = empresa === 'vitalis' ? 'drogaria' : 'sistema_gestao', serv = empresa === 'vitalis' ? ['projeto_sanitario'] : [(await m.um(`select chave from basalto.dominios where empresa = 'basalto' and tipo = 'servico' limit 1`)).chave];
  const t = await m.um('select chave from basalto.tipologias where empresa = $1 and chave = $2', [empresa, tip]) || await m.um('select chave from basalto.tipologias where empresa = $1 limit 1', [empresa]);
  const modalidade = (await m.um(`select chave from basalto.dominios where empresa = $1 and tipo = 'modalidade' order by ordem limit 1`, [empresa])).chave;
  const un = empresa === 'vitalis' ? await ok(1, empresa, 'estabelecimento_salvar', { cliente_id:c.id, nome:'Unidade', tipologia:t.chave, municipio:'Serra Clara', uf:'MG' }) : {};
  const o = await ok(1, empresa, 'oportunidade_salvar', { cliente_id:c.id, estabelecimento_id:un.id, titulo:'Serviço de teste', modalidade, servicos:serv, tipologia:t.chave, orgao_id });
  const r = { cliente:c.id, oportunidade:o.id }; if (ate === 'oportunidade') return r;
  r.proposta = (await ok(1, empresa, 'proposta_criar', { oportunidade_id:o.id })).id;
  await ok(1, empresa, 'proposta_salvar', { id:r.proposta, itens:[{ descricao:'Serviço', valor }], custos:{ horas_previstas:5, valor_hora:100, aliquota:.06, reserva_h:0, margem:.2 }, prazo_dias:20 }); if (ate === 'rascunho') return r;
  await ok(1, empresa, 'proposta_aprovar', { id:r.proposta }); if (ate === 'aprovada') return r;
  await ok(1, empresa, 'proposta_pdf', { id:r.proposta, base64:PDF }); if (ate === 'pdf') return r;
  const env = await ok(1, empresa, 'proposta_enviar', { id:r.proposta, base:'https://exemplo.invalid/#' }); r.codigo = env.codigo || (await m.um('select corpo from basalto.comunicacoes where id = $1', [env.mensagem_id])).corpo.match(/#([0-9a-f]{48})/)[1]; r.mensagem = env.mensagem_id; r.sha = (await m.um('select pdf_sha256 s from basalto.propostas where id = $1', [r.proposta])).s; return r;
}
export { assert };
