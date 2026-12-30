// O cadastro por e-mail inteiro: banco de verdade, Supabase Auth e Cloudflare de mentira.
import test from 'node:test'; import { mundo, assert } from '../apoio.mjs'; import { pessoa } from '../banco.mjs'; import { atender, mensagem } from '../../supabase/functions/basalto-acesso/acesso.js';
const m = await mundo(); const { db, u, ok, nao, um, publico } = m;
const servico = (acao, dados) => db.transaction(async t => { await t.exec('set local role service_role'); return (await t.query('select public.basalto_servico($1,$2::jsonb) r', [acao, JSON.stringify(dados)])).rows[0].r; });
const FICHA = { nome:'Rita Prado Nunes', documento:'529.982.247-25', nascimento:'1991-04-02', telefone:'(31) 90000-0000', endereco:'Rua de Teste, 10, Centro, Serra Clara, 30000-000', pix:'chave-de-teste' };
/* um Cloudflare com memória: endereços, regras e mensagens */
function nuvem() {
  const c = { enderecos:[{ id:'d0', email:'outra@exemplo.invalid', verified:'2026-01-01' }], regras:[{ id:'r0', matchers:[{ type:'literal', field:'to', value:'ocupado@basaltolabs.com' }], actions:[{ type:'forward', value:['outra@exemplo.invalid'] }] }], enviadas:[], n:1, falha:null };
  c.cf = async (met, cam, corpo) => {
    if (c.falha && c.falha(met, cam)) throw new Error('cloudflare 500'); const [so, q] = cam.split('?'), f = new URLSearchParams(q);
    if (so === '/zones') return f.get('name') === 'basaltolabs.com' ? [{ id:'z1', account:{ id:'c1' } }] : [];
    if (so.endsWith('/email/sending/send')) { c.enviadas.push(corpo); return { delivered:[corpo.to] }; }
    if (so.endsWith('/email/routing/addresses')) { if (met === 'GET') return c.enderecos.filter(d => !!d.verified === (f.get('verified') === 'true')); const d = { id:'d' + ++c.n, email:corpo.email, verified:null }; c.enderecos.push(d); return d; }
    const d = so.match(/addresses\/(.+)$/); if (d) { if (met === 'DELETE') { c.enderecos = c.enderecos.filter(x => x.id !== d[1]); return {}; } return c.enderecos.find(x => x.id === d[1]); }
    if (so.endsWith('/email/routing/rules')) { if (met === 'GET') return c.regras; assert.ok(c.enderecos.some(x => x.verified && x.email === corpo.actions[0].value[0]), 'o Cloudflare recusa destino sem confirmação'); const r = { id:'r' + ++c.n, ...corpo }; c.regras.push(r); return r; }
    const r = so.match(/rules\/(.+)$/); if (r && met === 'DELETE') { c.regras = c.regras.filter(x => x.id !== r[1]); return {}; } throw new Error('rota ' + met + cam);
  }; return c;
}
const contas = { n:20 };
const auth = async (met, cam, corpo) => {
  if ((await um('select 1 from auth.users where lower(email) = $1', [corpo.email.toLowerCase()]))) throw new Error('auth 422 email_exists already registered');
  if (met === 'POST') { const id = `00000000-0000-4000-8000-0000000000${++contas.n}`; await db.query('insert into auth.users (id, email) values ($1,$2)', [id, corpo.email]); return { id }; }
  await db.query('update auth.users set email = $1 where id = $2', [corpo.email, cam.split('/').pop()]);
};
const fn = (quem, cf) => (acao, dados = {}, empresa = 'basalto') => atender({ acao, empresa, ...dados }, { banco:quem || (async () => ({ status:'sem_sessao', mensagem:'Entre de novo.' })), servico, auth, cf, sistema:'https://panorama.exemplo/', remetente:'panorama@basaltolabs.com' });
const socia = fn(u(1)), conta = async email => { const { id } = await um('select id from auth.users where email = $1', [email]); return pessoa(db, id); };
const cn = nuvem();
async function convidada(email, extra = {}) { const c = await ok(1, extra.empresa || 'basalto', 'convite_criar', { nome:'Rita Prado', email, papel:'operacao', ...extra }); const r = await fn(u(1), cn.cf)('convidar', { id:c.id }, extra.empresa); return { id:c.id, r, codigo:(cn.enviadas.at(-1)?.text || '').match(/#convite=([0-9a-f]{48})/)[1] }; }

test('do convite ao endereço da casa: a pessoa passa a entrar com ele', async () => {
  const { id, r, codigo } = await convidada('Rita@Exemplo.invalid', { ambientes:['basalto', 'vitalis'] }); assert.deepEqual([r.status, r.enviado, r.link], ['ok', true, undefined]); assert.equal(cn.enviadas[0].to, 'rita@exemplo.invalid'); assert.equal(cn.enviadas[0].from.address, 'panorama@basaltolabs.com'); assert.equal(cn.enviadas[0].reply_to, undefined);
  await nao(1, 'basalto', 'convite_criar', { nome:'De novo', email:'rita@exemplo.invalid', papel:'operacao' }, /em aberto/);
  const v = await publico('convite', codigo); assert.deepEqual([v.status, v.email, v.tem_conta, v.empresas.map(e => e.chave)], ['ok', 'rita@exemplo.invalid', false, ['basalto', 'vitalis']]); assert.ok(!JSON.stringify(await m.todos('select * from basalto.convites')).includes(codigo), 'o código não fica gravado');
  assert.equal((await fn()('criar_conta', { codigo, senha:'curta' })).campo, 'senha'); assert.deepEqual(await fn()('criar_conta', { codigo, senha:'uma-senha-boa' }), { status:'ok', email:'rita@exemplo.invalid' }); assert.equal((await fn()('criar_conta', { codigo, senha:'outra-senha-boa' })).ja_tinha, true, 'a segunda vez não troca a senha');
  const rita = await conta('rita@exemplo.invalid'), dela = fn(rita, cn.cf); assert.equal((await rita('convite_aceitar', null, { codigo })).aceito, true); assert.equal((await rita('convite_aceitar', null, { codigo })).aceito, false, 'vale uma vez'); assert.equal((await publico('convite', codigo)).status, 'usado'); assert.equal((await rita('sessao')).eu.falta, 'dados');
  assert.match((await dela('pedir_confirmacao')).mensagem, /dados pessoais/);
  for (const [k, x] of Object.entries({ nome:'Rita', documento:'111.111.111-11', nascimento:'2024-01-01', telefone:'123', endereco:'Rua' })) { const z = await rita('cadastro_salvar', 'basalto', { ...FICHA, [k]:x }); assert.deepEqual([z.status, z.campo], ['recusado', k]); }
  const s = await rita('cadastro_salvar', 'basalto', FICHA); assert.deepEqual([s.status, s.falta], ['ok', 'email']); assert.equal((await rita('sessao')).eu.nome, FICHA.nome);
  assert.equal((await dela('pedir_confirmacao')).estado, 'verificando'); assert.equal((await dela('conferir')).estado, 'verificando'); assert.match((await dela('escolher', { apelido:'rita.prado', dominio:'basaltolabs.com' })).mensagem, /Confirme o e-mail/);
  /* mandar de novo refaz só o que nasceu aqui */ const antes = cn.enderecos.at(-1).id; await dela('pedir_confirmacao', { de_novo:true }); assert.ok(!cn.enderecos.some(d => d.id === antes)); assert.equal(cn.enderecos.length, 2);
  cn.enderecos.at(-1).verified = '2026-12-29'; assert.equal((await dela('conferir')).estado, 'confirmado');
  for (const [apelido, padrao] of [['Ríta', /sem acento/], ['a..b', /sem acento/], ['financeiro', /da empresa/], ['clientes', /da empresa/], ['cliente', /da empresa/], ['panorama', /da empresa/], ['ocupado', /já é usado/]]) assert.match((await dela('escolher', { apelido, dominio:'basaltolabs.com' })).mensagem, padrao); assert.equal((await dela('escolher', { apelido:'rita.prado', dominio:'exemplo.com' })).campo, 'dominio');
  assert.equal((await rita('cadastro', 'basalto')).email.estado, 'confirmado', 'a recusa solta o nome');
  /* se o Cloudflare cai no meio, nada fica pela metade */ cn.falha = (a, b) => a === 'POST' && b.endsWith('/rules'); await assert.rejects(dela('escolher', { apelido:'rita.prado', dominio:'basaltolabs.com' })); cn.falha = null; assert.equal((await rita('cadastro', 'basalto')).login, 'rita@exemplo.invalid');
  assert.deepEqual(await dela('escolher', { apelido:'Rita.Prado', dominio:'basaltolabs.com' }), { status:'ok', estado:'ativo', endereco:'rita.prado@basaltolabs.com' }); assert.deepEqual(cn.regras.at(-1).actions, [{ type:'forward', value:['rita@exemplo.invalid'] }]);
  const f = await rita('cadastro', 'basalto'); assert.deepEqual([f.login, f.falta, f.email.estado], ['rita.prado@basaltolabs.com', null, 'ativo']); assert.equal((await dela('escolher', { apelido:'rita2', dominio:'basaltolabs.com' })).status, 'recusado');
  /* quem administra vê e desliga; a ficha pronta vai para a equipe, sem passar por assistente */
  const ad = await ok(1, 'basalto', 'admin'); assert.deepEqual(ad.emails.map(e => [e.endereco, e.estado, e.sem_acesso]), [['rita.prado@basaltolabs.com', 'ativo', false]]); assert.ok(ad.trilha.some(t => t.acao === 'email.ligar')); assert.ok(!JSON.stringify(ad).includes('52998224725')); assert.ok(ad.convites.find(c => c.id === id).enviado_em);
  assert.equal((await ok(1, 'basalto', 'equipe')).a_contratar[0].documento, '52998224725'); assert.equal((await u(1, { client_id:'x' })('equipe', 'basalto')).a_contratar, undefined); assert.equal((await ok(2, 'vitalis', 'equipe')).a_contratar, undefined);
  const reg = ad.emails[0].registro; await ok(1, 'basalto', 'acesso_mudar', { registro:reg, papel:'operacao', ato:'revogar' }); await ok(1, 'vitalis', 'acesso_mudar', { registro:reg, papel:'operacao', ato:'revogar' }); assert.equal((await ok(1, 'basalto', 'admin')).emails[0].sem_acesso, true, 'avisa que a mensagem ainda chega');
  const fim = await fn(u(1), cn.cf)('desligar', { registro:reg }); assert.deepEqual([fim.status, fim.avisado, cn.enviadas.at(-1).to], ['ok', true, 'rita@exemplo.invalid']); assert.equal(cn.regras.length, 1); assert.equal((await um('select email from auth.users u join basalto.membros b on b.usuario_id = u.id where registro = $1', [reg])).email, 'rita@exemplo.invalid');
});
test('na Vitalis, o endereço é criado no provedor e só depois vira o de entrar', async () => {
  const { codigo } = await convidada('beto@exemplo.invalid', { empresa:'vitalis' }); await fn()('criar_conta', { codigo, senha:'uma-senha-boa' }); const beto = await conta('beto@exemplo.invalid'), dele = fn(beto, cn.cf); await beto('convite_aceitar', null, { codigo });
  assert.equal((await beto('cadastro_salvar', 'vitalis', { ...FICHA, nome:'Beto Lima Reis' })).campo, 'documento', 'um CPF, um cadastro'); await beto('cadastro_salvar', 'vitalis', { ...FICHA, nome:'Beto Lima Reis', documento:'111.444.777-35' });
  assert.match((await dele('pedir_confirmacao', {}, 'vitalis')).mensagem, /não usa/); assert.equal((await dele('escolher', { apelido:'rita.prado', dominio:'basaltolabs.com' }, 'vitalis')).campo, 'dominio', 'só o domínio da empresa dele');
  assert.deepEqual(await dele('escolher', { apelido:'beto.lima', dominio:'vitalisarquitetura.com' }, 'vitalis'), { status:'ok', estado:'pedido', endereco:'beto.lima@vitalisarquitetura.com' }); const c = await beto('cadastro', 'vitalis'); assert.deepEqual([c.login, c.falta], ['beto@exemplo.invalid', null], 'até lá, entra com o dele');
  assert.ok(await um(`select 1 from basalto.atividades where titulo = 'Criar o e-mail beto.lima@vitalisarquitetura.com' and estado = 'a_fazer' and empresa = 'vitalis'`)); assert.equal((await fn(u(2), cn.cf)('criado', { registro:c.registro }, 'vitalis')).status, 'sem_permissao');
  const feito = await fn(u(1), cn.cf)('criado', { registro:c.registro }, 'vitalis'), carta = cn.enviadas.at(-1); assert.deepEqual([feito.status, feito.avisado, carta.to], ['ok', true, 'beto@exemplo.invalid']); assert.match(carta.text, /entre com beto\.lima@vitalisarquitetura\.com/); assert.equal((await beto('cadastro', 'vitalis')).login, 'beto.lima@vitalisarquitetura.com'); assert.ok(!await um(`select 1 from basalto.atividades where titulo like 'Criar o e-mail beto%' and estado <> 'concluida'`));
});
test('sem o Cloudflare ligado, o convite sai do mesmo jeito: o link volta para copiar', async () => {
  const c = await ok(1, 'basalto', 'convite_criar', { nome:'Caio Dias', email:'caio@exemplo.invalid', papel:'operacao' }), a = await socia('convidar', { id:c.id }), b = await socia('convidar', { id:c.id }); assert.deepEqual([a.enviado, a.motivo], [false, 'sem_envio']); const cod = x => x.link.split('=')[1];
  assert.equal((await publico('convite', cod(a))).status, 'invalido', 'mandar de novo troca o link'); assert.equal((await publico('convite', cod(b))).status, 'ok');
  /* link na mão de outra pessoa não abre: o e-mail precisa ser o do convite */ await db.query(`insert into auth.users (id, email) values ('00000000-0000-4000-8000-000000000040','curiosa@exemplo.invalid')`); assert.match((await pessoa(db, '00000000-0000-4000-8000-000000000040')('convite_aceitar', null, { codigo:cod(b), nome:'Curiosa' })).mensagem, /outro e-mail/);
  await fn()('criar_conta', { codigo:cod(b), senha:'uma-senha-boa' }); const caio = await conta('caio@exemplo.invalid'); await caio('convite_aceitar', null, { codigo:cod(b) }); await caio('cadastro_salvar', 'basalto', { ...FICHA, nome:'Caio Dias Melo', documento:'390.533.447-05' }); assert.match((await fn(caio)('pedir_confirmacao')).mensagem, /Cloudflare/); assert.equal((await caio('projetos', 'basalto')).status, 'ok', 'e a pessoa já trabalha');
});
test('a porta de serviço é só da função, e conector não mexe em cadastro', async () => {
  for (const papel of ['anon', 'authenticated']) await assert.rejects(db.transaction(async t => { await t.exec('set local role ' + papel); await t.query(`select public.basalto_servico('email_ativo','{"registro":1}')`); }), /permission denied/);
  const robo = u(1, { client_id:'x' }); for (const a of ['cadastro_salvar', 'email_escolher', 'convite_link', 'email_desligar']) assert.equal((await robo(a, 'basalto', {})).status, 'ato_humano'); assert.equal((await robo('cadastro', 'basalto')).status, 'recusado'); assert.equal((await fn(robo, cn.cf)('pedir_confirmacao')).status, 'recusado');
  assert.equal((await fn(u(2), cn.cf)('convidar', { id:'00000000-0000-4000-8000-000000000001' }, 'vitalis')).status, 'sem_permissao'); assert.equal((await fn()('pedir_confirmacao')).status, 'sem_sessao'); assert.equal((await fn()('constructor')).status, 'desconhecida');
  assert.equal((await u(4)('cadastro_salvar', 'vitalis', FICHA)).status, 'sem_permissao', 'parceiro tem o cadastro dele'); await db.exec(`update basalto.colaboradores set registro = null, email = null where registro = 2; insert into basalto.colaboradores (empresa, atua_em, nome, vinculo, cargo, admissao, documento) values ('vitalis','{vitalis}','Outra Pessoa','clt','Cargo','2026-01-01','15350946056')`);
  await ok(2, 'vitalis', 'cadastro_salvar', { ...FICHA, nome:'Lia Campos Teste', documento:'153.509.460-56' }); assert.equal((await um(`select registro from basalto.colaboradores where nome = 'Outra Pessoa'`)).registro, null, 'CPF digitado não liga a ficha de ninguém');
});
test('o nome no convite não vira código na mensagem', () => { const x = mensagem({ nome:'<img src=x>', por:'A & "B"', empresas:[{ nome:'Vitalis' }], link:'https://panorama.exemplo/#convite=abc' }); assert.ok(!/<img/.test(x.html)); assert.match(x.html, /A &amp; &quot;B&quot;/); assert.match(x.text, /#convite=abc/); });
