/* ============================================================
   MOTOR DA DEMONSTRAÇÃO
   No lugar do Supabase, um Postgres dentro do navegador, com as MESMAS
   migrações e a mesma porta. Nada sai do computador, e recarregar a página
   volta ao começo. Só entra na cópia montada por scripts/montar-demo.mjs.
   ============================================================ */
CONFIG.ambiente = 'demonstração'; const PORTA_LOCAL = new URL('cliente/index.html', document.baseURI).href; CONFIG.cliente = { basalto:PORTA_LOCAL, vitalis:PORTA_LOCAL };
window.MOTOR_DEMO = async () => {
  const PESSOAS = [
    { id:1, nome:'Marina Duarte', papel:'Sociedade, vê os dois ambientes' }, { id:2, nome:'Lia Campos', papel:'Operação na Vitalis, sem financeiro' },
    { id:3, nome:'Davi Moura', papel:'Desenvolvimento na Basalto' }, { id:4, nome:'Paulo Reis', papel:'Parceiro externo da Vitalis' }, { id:5, nome:'Sônia Lima', papel:'Contadora, só o financeiro' }];
  document.querySelector('#fora').innerHTML = `<div class="demo-carga"><img src="marca/basalto/logo-horizontal-fundo-claro.svg" class="logo-c" alt="Basalto Labs"><img src="marca/basalto/logo-horizontal-fundo-escuro.svg" class="logo-e" alt=""><p role="status">Montando a demonstração com dados inventados. Leva alguns segundos.</p><div class="n-prog"><i style="--p:4%"></i></div></div>`;
  const passo = p => { const i = document.querySelector('.demo-carga i'); if (i) i.style.setProperty('--p', p + '%'); return new Promise(r => setTimeout(r)); };
  const [{ PGlite }, sql] = await Promise.all([import(new URL('pglite/index.js', document.baseURI).href), carregarSql()]);
  await passo(20); const db = await PGlite.create({ fsBundle:await arquivosDoBanco() }); await passo(45);
  for (let i = 0; i < sql.length; i++) { await db.exec(sql[i]); await passo(45 + Math.round(50 * (i + 1) / sql.length)); }
  /* cada chamada é uma transação com o papel e o token da pessoa, como no Supabase */
  let eu = 1; const uid = n => typeof n === 'string' ? n : '00000000-0000-4000-8000-00000000000' + n;
  const como = (papel, claims, consulta, args) => db.transaction(async tx => { if (claims) await tx.query(`select set_config('request.jwt.claims', $1, true)`, [JSON.stringify(claims)]); await tx.exec('set local role ' + papel); return (await tx.query(consulta, args)).rows[0].r; });
  const publico = (acao, codigo, dados) => como('anon', null, 'select public.basalto_publico($1,$2,$3::jsonb) r', [acao, codigo, JSON.stringify(dados)]);
  /* a página do cliente é outra aba, sem banco próprio: pergunta a esta */
  addEventListener('message', async ({ source, data:m }) => { if (m?.porta === 'basalto-demo' && [...document.querySelectorAll('.demo-porta iframe')].some(f => f.contentWindow === source)) source.postMessage({ id:m.id, r:await publico(m.acao, m.codigo, m.dados) }, '*'); });
  try { const c = new BroadcastChannel('basalto-demo'); c.onmessage = async ({ data:m }) => { if (m.pede) c.postMessage({ id:m.id, r:await publico(m.acao, m.codigo, m.dados) }); }; } catch (e) { /* sem canal: o link só abre aqui */ }
  const chamar = (acao, empresa, dados) => como('authenticated', { sub:uid(eu), role:'authenticated' }, 'select public.basalto_api($1,$2,$3::jsonb) r', [acao, empresa, JSON.stringify(dados)]);
  /* o cadastro por e-mail roda o código de verdade, com contas e Cloudflare de mentira: a confirmação chega sozinha em alguns segundos */
  const nuvem = { enderecos:[], regras:[], n:0 }, cadastro = async corpo => {
    const { atender } = await import(new URL('demo/acesso.js', document.baseURI).href); let link = null;
    const auth = async (met, cam, c) => { if (met === 'PUT') return db.query('update auth.users set email = $1 where id = $2', [c.email, cam.split('/').pop()]); const id = crypto.randomUUID(); await db.query('insert into auth.users (id, email) values ($1,$2)', [id, c.email]); PESSOAS.push({ id, nome:c.email, papel:'Entrou agora, por convite' }); };
    const cf = async (met, cam, c) => {
      const id = cam.split(/[/?]/).pop(); if (cam.startsWith('/zones?')) return [{ id:'z', account:{ id:'c' } }]; if (cam.endsWith('/sending/send')) { if (corpo.acao !== 'enviar_mensagem') link = c.text.match(/http\S+/)[0]; return /^recusa@/.test(c.to) ? { permanent_bounces:[c.to] } : {}; }
      if (cam.includes('/addresses')) { if (met === 'POST') { const d = { id:'d' + ++nuvem.n, email:c.email, em:Date.now() }; Object.defineProperty(d, 'verified', { get() { return Date.now() - this.em > 6000; } }); nuvem.enderecos.push(d); return d; } if (met === 'DELETE') { nuvem.enderecos = nuvem.enderecos.filter(d => d.id !== id); return {}; } return cam.includes('?') ? nuvem.enderecos.filter(d => d.verified === cam.includes('verified=true')) : nuvem.enderecos.find(d => d.id === id); }
      if (met === 'GET') return nuvem.regras; if (met === 'POST') { const r = { id:'r' + ++nuvem.n, ...c }; nuvem.regras.push(r); return r; } nuvem.regras = nuvem.regras.filter(r => r.id !== id); return {};
    };
    const r = await atender(corpo, { banco:chamar, servico:(a, d) => como('service_role', null, 'select public.basalto_servico($1,$2::jsonb) r', [a, JSON.stringify(d)]), auth, cf, sistema:CONFIG.sistema, remetente:'panorama@exemplo.invalid' }); if (corpo.acao === 'enviar_mensagem' && r.status === 'ok') r.motivo = 'demo';
    return link ? { status:'ok', enviado:false, link, motivo:'demo' } : r;
  };
  window.verComoConvidada = async link => { eu = null; Object.assign(S, { sessao:null, emp:null, eu:null, depois:false }); await carregar('cadastro'); await telaConvidada(link.split('=').pop()); };
  return {
    pessoas:PESSOAS, atual:() => eu, trocar:id => { eu = id; S.depois = false; }, chamar,
    publico,
    /* a demonstração não fala com o emissor nacional */
    funcao:async (nome, corpo) => nome === 'basalto-acesso' ? cadastro(corpo) : corpo.acao === 'situacao' ? { status:'ok', certificado:false } : { status:'recusado', mensagem:'Na demonstração a nota não sai daqui. No sistema de verdade, ela vai ao emissor nacional.' },
    sessao:async () => eu ? { user:{ email:(await db.query('select email from auth.users where id = $1', [uid(eu)])).rows[0]?.email } } : null, sair:async () => {},
    /* a permissão de um assistente de mentira, só para ver a tela */
    oauth:{ ver:async id => ({ authorization_id:id, client:{ id:'assistente-da-demonstracao', name:'Claude' }, redirect_uri:'https://claude.ai/api/mcp/auth_callback', scope:'openid email' }), permitir:async () => null, recusar:async () => null, revogar:async () => ({}) },
    entrar:async email => { eu = (await db.query('select id from auth.users where lower(email) = lower($1)', [email])).rows[0]?.id; return eu ? { data:{ session:{} } } : { error:{ message:'Invalid login credentials' } }; }
  };
};
/* a página do cliente abre por cima, num quadro: a página publicada não abre outra aba */
function abrirPorta(url) {
  const d = document.createElement('dialog'); d.className = 'demo-porta'; d.setAttribute('aria-label', 'Página do cliente');
  d.innerHTML = '<div class="demo-porta-topo"><span>Assim o cliente vê, em outro endereço e sem conta.</span><button type="button" class="btn mini">Fechar</button></div><iframe title="Página do cliente"></iframe>';
  d.querySelector('iframe').src = url; d.querySelector('button').onclick = () => d.close(); d.onclose = () => { d.remove(); if (typeof atualizar === 'function') atualizar(); }; document.body.append(d); d.showModal();
}
document.addEventListener('click', e => { const a = e.target.closest?.('a[href]'); if (a && a.href.startsWith(PORTA_LOCAL) && !e.ctrlKey && !e.metaKey && e.button === 0) { e.preventDefault(); abrirPorta(a.href); } });
/* publicada como artefato, a página só entrega arquivo pelo recurso de download */
if (window.claude?.use) {
  const arquivos = new Map(), criar = URL.createObjectURL.bind(URL), clicar = HTMLAnchorElement.prototype.click, pronto = window.claude.use('downloads').catch(() => null);
  URL.createObjectURL = b => { const u = criar(b); arquivos.set(u, b); return u; };
  HTMLAnchorElement.prototype.click = function () {
    const b = this.download && arquivos.get(this.href), nome = this.download; if (!b) return clicar.call(this);
    pronto.then(d => { if (!d) throw new Error('sem download'); return d.save({ filename:nome, data:b }); }).catch(x => { if (x?.code !== 'declined') NRO.recado('Aqui na demonstração este arquivo não pôde ser baixado.', { erro:true }); });
  };
}
/* as migrações viajam num arquivo de script, porque a página publicada não faz fetch */
const trazer = (arq, nome) => new Promise((ok, erro) => { const s = document.createElement('script'); s.src = 'demo/' + arq; s.onload = () => ok(window[nome]); s.onerror = () => erro(new Error('O banco da demonstração não carregou.')); document.head.append(s); });
const carregarSql = () => trazer('banco.js', 'BANCO_DEMO');
/* os arquivos do Postgres vão comprimidos num script: nem todo servidor entrega um .data */
async function arquivosDoBanco() {
  const b = Uint8Array.from(atob(await trazer('arquivos.js', 'ARQUIVOS_DEMO')), c => c.charCodeAt(0)); window.ARQUIVOS_DEMO = null;
  return new Response(new Blob([b]).stream().pipeThrough(new DecompressionStream('gzip'))).blob();
}
