// De quem sai cada mensagem: a do cliente vai do endereço de clientes da empresa, depois que uma pessoa aprova.
import test from 'node:test'; import { mundo, venda, assert } from '../apoio.mjs'; import { atender, aoCliente } from '../../supabase/functions/basalto-acesso/acesso.js';
const m = await mundo(); const { db, u, ok, nao, um, publico } = m;
const servico = (acao, dados) => db.transaction(async t => { await t.exec('set local role service_role'); return (await t.query('select public.basalto_servico($1,$2::jsonb) r', [acao, JSON.stringify(dados)])).rows[0].r; });
const nuvem = { enviadas:[], volta:null, erro:null, async cf(met, cam, corpo) { if (cam.startsWith('/zones')) return cam.includes('basaltolabs.com') ? [{ id:'z1', account:{ id:'c1' } }] : []; if (nuvem.erro) throw new Error(nuvem.erro); nuvem.enviadas.push(corpo); return nuvem.volta || { delivered:[corpo.to] }; } };
const fn = (quem, empresa, cf = nuvem.cf) => id => atender({ acao:'enviar_mensagem', empresa, id }, { banco:quem, servico, auth:null, cf, sistema:'https://panorama.exemplo/', remetente:'panorama@basaltolabs.com' });
const clienteDe = async e => (await um(`select id from basalto.clientes where empresa = $1 and situacao <> 'nao_contatar' order by criado_em limit 1`, [e])).id;
const escrever = async (e, extra = {}) => { const { id } = await ok(1, e, 'mensagem_preparar', { cliente_id:await clienteDe(e), canal:'email', para:'cliente@exemplo.invalid', assunto:'Visita de quinta', corpo:'Olá.\nO endereço é https://exemplo.invalid/a?b=1&c=2.', ...extra }); return id; };
const ler = async (e, id) => (await ok(1, e, 'mensagens')).mensagens.find(x => x.id === id);

test('cada empresa manda do endereço dela, e o nome é o da empresa', async () => {
  for (const [e, de] of [['vitalis', 'clientes@vitalisarquitetura.com'], ['basalto', 'cliente@basaltolabs.com']]) {
    const id = await escrever(e); assert.equal((await ler(e, id)).de, de, 'a tela mostra antes de aprovar'); assert.deepEqual(await fn(u(1), e)(id), { status:'ok', de, para:'cliente@exemplo.invalid' });
    const c = nuvem.enviadas.at(-1), g = await ler(e, id); assert.deepEqual([c.from.address, c.to, c.subject], [de, 'cliente@exemplo.invalid', 'Visita de quinta']); assert.equal(c.from.name, (await um('select nome from basalto.empresas where chave = $1', [e])).nome);
    assert.deepEqual([g.estado, g.de, g.falha, !!g.aprovada_por], ['enviada', de, null, true]); assert.deepEqual((await m.todos(`select acao from basalto.trilha where objeto_id = $1 and acao in ('mensagem.aprovar','mensagem.enviar') order by acao`, [id])).map(x => x.acao), ['mensagem.aprovar', 'mensagem.enviar']);
    const n = nuvem.enviadas.length; assert.match((await fn(u(1), e)(id)).mensagem, /já saiu/); assert.equal(nuvem.enviadas.length, n, 'não sai duas vezes');
  }
});
test('se não saiu, volta a esperar a pessoa, com o motivo', async () => {
  const id = await escrever('vitalis');
  for (const [volta, erro, motivo] of [[{ permanent_bounces:['cliente@exemplo.invalid'] }, null, /não aceitou/], [null, 'cloudflare 403', /Email Sending/], [null, 'cloudflare 502', /pode ter saído/]]) {
    Object.assign(nuvem, { volta, erro }); const r = await fn(u(1), 'vitalis')(id), g = await ler('vitalis', id); assert.notEqual(r.status, 'ok'); assert.match(r.mensagem, motivo); assert.match(g.falha, motivo); assert.deepEqual([g.estado, g.aprovada_por], ['aguarda_aprovacao', null]);
  }
  Object.assign(nuvem, { volta:null, erro:null }); assert.equal((await fn(u(1), 'vitalis')(id)).status, 'ok'); assert.equal((await ler('vitalis', id)).falha, null);
  /* a função caiu no meio: por dois minutos ninguém manda de novo, e depois a tela avisa */ const b = await escrever('vitalis'); await ok(1, 'vitalis', 'mensagem_enviar', { id:b }); assert.match((await fn(u(1), 'vitalis')(b)).mensagem, /já está saindo/);
  await db.query(`update basalto.comunicacoes set enviando_em = now() - interval '3 minutes' where id = $1`, [b]); assert.match((await ler('vitalis', b)).falha, /não voltou/); assert.equal((await fn(u(1), 'vitalis')(b)).status, 'ok');
});
test('o banco recusa antes de sair, e só a sociedade manda', async () => {
  const n = nuvem.enviadas.length, manda = (id, quem = u(1), e = 'vitalis') => fn(quem, e)(id);
  for (const [extra, padrao] of [[{ corpo:'Olá, [nome].' }, /colchetes/], [{ para:'sem-arroba' }, /quem recebe/], [{ para:'a@exemplo.invalid, b@exemplo.invalid' }, /quem recebe/], [{ assunto:null }, /assunto/], [{ canal:'whatsapp', para:'31900000000' }, /Só e-mail/]]) assert.match((await manda(await escrever('vitalis', extra))).mensagem, padrao);
  const id = await escrever('vitalis'); assert.equal((await manda(id, u(1, { client_id:'x' }))).status, 'ato_humano'); assert.equal((await manda(id, u(2))).status, 'sem_permissao'); assert.match((await manda(id, u(1), 'basalto')).mensagem, /não encontrada/, 'mensagem de uma empresa não sai pela outra');
  const cli = await clienteDe('vitalis'), era = (await um('select situacao from basalto.clientes where id = $1', [cli])).situacao; await db.query(`update basalto.clientes set situacao = 'nao_contatar' where id = $1`, [cli]); assert.match((await manda(id)).mensagem, /não ser contatado/); await db.query('update basalto.clientes set situacao = $2 where id = $1', [cli, era]);
  assert.equal(nuvem.enviadas.length, n); const sem = await fn(u(1), 'vitalis', null)(id); assert.equal(sem.status, 'sem_envio'); assert.equal((await ler('vitalis', id)).estado, 'aguarda_aprovacao', 'sem envio ligado, nada muda');
  for (const papel of ['anon', 'authenticated']) await assert.rejects(db.transaction(async t => { await t.exec('set local role ' + papel); await t.query(`select public.basalto_servico('mensagem_saiu','{}')`); }), /permission denied/);
  assert.equal((await servico('mensagem_saiu', { id, saiu:true, de:'x' })).status, 'desconhecido', 'sem aprovação não vira enviada');
});
test('o endereço de clientes é da empresa: domínio dela, e nunca o de uma pessoa', async () => {
  for (const x of ['clientes@exemplo.invalid', 'cliente@basaltolabs.com', 'sem arroba']) assert.equal((await nao(1, 'vitalis', 'empresa_salvar', { dados:{ email_clientes:x } }, /vitalisarquitetura\.com/)).campo, 'email_clientes');
  await ok(1, 'vitalis', 'empresa_salvar', { dados:{ email_clientes:'Obras@VitalisArquitetura.com' } }); const id = await escrever('vitalis'); assert.equal((await ler('vitalis', id)).de, 'obras@vitalisarquitetura.com');
  await assert.rejects(db.query(`insert into basalto.emails_casa (registro, apelido, dominio, pessoal, estado) values (2, 'obras', 'vitalisarquitetura.com', 'lia@exemplo.invalid', 'pedido')`), /da empresa/);
  await ok(1, 'vitalis', 'empresa_salvar', { dados:{ email_clientes:'' } }); assert.equal((await ler('vitalis', id)).de, null); assert.match((await fn(u(1), 'vitalis')(id)).mensagem, /Administração, Empresa/); await ok(1, 'vitalis', 'empresa_salvar', { dados:{ email_clientes:'clientes@vitalisarquitetura.com' } });
});
test('a página do cliente mostra o endereço de clientes', async () => {
  for (const [e, de] of [['vitalis', 'clientes@vitalisarquitetura.com'], ['basalto', 'cliente@basaltolabs.com']]) { const v = await venda(m, { empresa:e, ate:'enviada' }), r = await publico('abrir', v.codigo); assert.equal(r.status, 'ok', JSON.stringify(r).slice(0, 200)); assert.equal(r.empresa.contato, de); }
  assert.equal((await publico('abrir', 'x'.repeat(48))).status, 'invalido');
});
test('o texto que a pessoa leu vai igual, e nada nele vira código', () => {
  const x = aoCliente({ assunto:'A', corpo:'Olá <b>\nVeja https://exemplo.invalid/a?b=1&c=2.' }); assert.equal(x.text, 'Olá <b>\nVeja https://exemplo.invalid/a?b=1&c=2.'); assert.match(x.html, /Olá &lt;b&gt;<br>Veja <a href="https:\/\/exemplo\.invalid\/a\?b=1&amp;c=2">/); assert.ok(!/2\.<\/a>/.test(x.html));
});
