/* ============================================================
   MOTOR DA DEMONSTRAÇÃO
   No lugar do Supabase, um Postgres dentro do navegador, com as MESMAS
   migrações e a mesma porta. Nada sai do computador, e recarregar a página
   volta ao começo. Só entra na cópia montada por scripts/montar-demo.mjs.
   ============================================================ */
CONFIG.ambiente = 'demonstração'; CONFIG.cliente = new URL('cliente/index.html', document.baseURI).href;
window.MOTOR_DEMO = async () => {
  const PESSOAS = [
    { id:1, nome:'Marina Duarte', papel:'Sócia, vê os dois ambientes' }, { id:2, nome:'Lia Campos', papel:'Operação na Vitalis, sem financeiro' },
    { id:3, nome:'Davi Moura', papel:'Desenvolvimento na Basalto' }, { id:4, nome:'Paulo Reis', papel:'Parceiro externo da Vitalis' }, { id:5, nome:'Sônia Lima', papel:'Contadora, só o financeiro' }];
  document.querySelector('#fora').innerHTML = `<div class="demo-carga"><img src="marca/basalto/logo-horizontal-fundo-claro.svg" class="logo-c" alt="Basalto Labs"><img src="marca/basalto/logo-horizontal-fundo-escuro.svg" class="logo-e" alt=""><p role="status">Montando a demonstração com dados inventados. Leva alguns segundos.</p><div class="n-prog"><i style="--p:4%"></i></div></div>`;
  const passo = p => { const i = document.querySelector('.demo-carga i'); if (i) i.style.setProperty('--p', p + '%'); return new Promise(r => setTimeout(r)); };
  const [{ PGlite }, sql] = await Promise.all([import(new URL('pglite/index.js', document.baseURI).href), carregarSql()]);
  await passo(20); const db = await PGlite.create(); await passo(45);
  for (let i = 0; i < sql.length; i++) { await db.exec(sql[i]); await passo(45 + Math.round(50 * (i + 1) / sql.length)); }
  /* cada chamada é uma transação com o papel e o token da pessoa, como no Supabase */
  let eu = 1; const uid = n => '00000000-0000-4000-8000-00000000000' + n;
  const como = (papel, claims, consulta, args) => db.transaction(async tx => { if (claims) await tx.query(`select set_config('request.jwt.claims', $1, true)`, [JSON.stringify(claims)]); await tx.exec('set local role ' + papel); return (await tx.query(consulta, args)).rows[0].r; });
  const publico = (acao, codigo, dados) => como('anon', null, 'select public.basalto_publico($1,$2,$3::jsonb) r', [acao, codigo, JSON.stringify(dados)]);
  /* a página do cliente é outra aba, sem banco próprio: pergunta a esta */
  try { const c = new BroadcastChannel('basalto-demo'); c.onmessage = async ({ data:m }) => { if (m.pede) c.postMessage({ id:m.id, r:await publico(m.acao, m.codigo, m.dados) }); }; } catch (e) { /* sem canal: o link só abre aqui */ }
  return {
    pessoas:PESSOAS, atual:() => eu, trocar:id => { eu = id; },
    chamar:(acao, empresa, dados) => como('authenticated', { sub:uid(eu), role:'authenticated' }, 'select public.basalto_api($1,$2,$3::jsonb) r', [acao, empresa, JSON.stringify(dados)]),
    publico,
    sessao:async () => ({}), sair:async () => {}
  };
};
/* as migrações viajam num arquivo de script, porque a página publicada não faz fetch */
const carregarSql = () => new Promise((ok, erro) => { const s = document.createElement('script'); s.src = 'demo/banco.js'; s.onload = () => ok(window.BANCO_DEMO); s.onerror = () => erro(new Error('O banco da demonstração não carregou.')); document.head.append(s); });
