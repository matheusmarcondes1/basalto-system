// Passa por todas as telas e clica em todo botão que elas têm. Falha se algo quebrar.
// uso: node telas/varredura.mjs <vitalis|basalto|celular|papeis|vazio> [parte] [de quantas]
import { abrir, servidor } from './apoio.mjs';
const ROTAS = {
  vitalis:['', 'equipe', 'equipe/pessoas/*', 'equipe/ausencias', 'equipe/meu', 'folha', 'folha/*', 'folha/tabelas', 'caixa', 'atividades', 'atividades?ver=equipe', 'agenda', 'horas', 'comercial', 'comercial/OPP-7', 'comercial/OPP-6', 'propostas', 'propostas/VTA-261225-01', 'clientes', 'clientes/*', 'mensagens', 'mensagens?ver=historico', 'projetos', 'projetos/2026-003', 'projetos/2026-003/atividades', 'projetos/2026-003/escopo', 'projetos/2026-003/documentos', 'projetos/2026-004/processos', 'projetos/2026-003/parceiros', 'projetos/2026-003/dinheiro', 'projetos/2026-003/conversas', 'processos', 'processos/*', 'parceiros', 'parceiros/*', 'financeiro', 'financeiro/receber', 'financeiro/pagar', 'financeiro/notas', 'financeiro/notas/*', 'financeiro/fiscal', 'financeiro/contratos', 'financeiro/resultado', 'financeiro/extrato', 'financeiro/centros', 'indicadores', 'conhecimento', 'conhecimento/orgaos', 'conhecimento/normas', 'conhecimento/textos', 'conhecimento/mensagens', 'conhecimento/atividades', 'admin', 'admin/automacoes', 'admin/empresa', 'admin/trilha', 'sobre'],
  basalto:['', 'equipe', 'equipe/pessoas/*', 'equipe/ausencias', 'folha', 'folha/*', 'folha/tabelas', 'caixa', 'atividades', 'agenda', 'horas', 'comercial', 'comercial/OPP-6', 'propostas', 'clientes', 'mensagens', 'projetos', 'projetos/B2026-002', 'projetos/B2026-002/escopo', 'projetos/B2026-002/documentos', 'projetos/B2026-002/entregas', 'projetos/B2026-002/parceiros', 'projetos/B2026-002/dinheiro', 'projetos/B2026-002/conversas', 'entregas', 'entregas/*', 'chamados', 'chamados/CH-1', 'chamados?ver=resolvidos', 'parceiros', 'financeiro', 'financeiro/receber', 'indicadores', 'conhecimento', 'conhecimento/normas', 'conhecimento/textos', 'admin', 'admin/automacoes', 'admin/empresa']
};
const modo = process.argv[2] || 'vitalis', s = await servidor(), falhas = []; let cliques = 0, telas = 0;
const NAO = ['sair', 'trocarPessoa', 'verDemo', 'recomecarDemo'];
async function passar({ empresa, rotas, clicar, ...o }) {
  const a = await abrir(o), { p, ir, erros } = a;
  for (let r of rotas) {
    if (r.endsWith('/*')) { await ir(`#/${empresa}/${r.slice(0, -2)}`); const h = await p.evaluate(m => [...document.querySelectorAll('#main a[href]')].map(x => x.getAttribute('href')).find(x => x.startsWith(m) && x.length > m.length), `#/${empresa}/${r.slice(0, -1)}`); if (!h) { falhas.push(`${r}: nenhum item para abrir`); continue; } r = h.replace(`#/${empresa}/`, ''); }
    const h = `#/${empresa}${r ? '/' + r : ''}`; await ir(h); telas++;
    const v = await p.evaluate(() => { const w = document.documentElement.clientWidth; return { estoura:document.documentElement.scrollWidth > w + 1, espremido:[...document.querySelectorAll('#main :is(.n-vazio,.n-secao,.n-widget)')].find(e => e.offsetParent && e.innerText.trim().length > 24 && e.getBoundingClientRect().width < 150)?.innerText.slice(0, 40), titulo:document.querySelector('#main h1')?.textContent || '', bruto:/undefined|\[object Object\]|NaN|null\b/.exec(document.querySelector('#main').innerText)?.[0], erro:!!document.querySelector('#main .tela-erro') }; });
    if (v.estoura) falhas.push(`${h}: estoura a largura`); if (v.espremido) falhas.push(`${h}: texto espremido em "${v.espremido}"`); if (!v.titulo) falhas.push(`${h}: sem título`); if (v.bruto) falhas.push(`${h}: mostra "${v.bruto}"`); if (v.erro) falhas.push(`${h}: tela de erro`);
    if (clicar) {
      const nomes = await p.evaluate(nao => [...new Set([...document.querySelectorAll('#main [data-faz]')].filter(e => e.offsetParent && !e.disabled).map(e => e.dataset.faz))].filter(n => !nao.includes(n)), NAO);
      for (const n of nomes) { const e0 = erros.length; await p.evaluate(n => { const e = [...document.querySelectorAll('#main [data-faz]')].find(e => e.dataset.faz === n && e.offsetParent); e?.click(); }, n); cliques++; await p.waitForTimeout(130);
        const f = await p.evaluate(() => [...document.querySelectorAll('dialog[open]')].map(d => /undefined|\[object Object\]|NaN/.exec(d.innerText + [...d.querySelectorAll('input,textarea')].map(i => i.value).join(' '))?.[0]).find(Boolean)); if (f) falhas.push(`${h} › ${n}: mostra "${f}"`);
        if (erros.length > e0) falhas.push(`${h} › ${n}: ${erros.slice(e0).join(' | ')}`); await ir(h); }
    }
    if (erros.length) { if (!clicar) falhas.push(`${h}: ${erros.join(' | ')}`); erros.length = 0; }
  }
  await a.fechar();
}
if (ROTAS[modo]) await passar({ empresa:modo, rotas:process.argv[3] ? ROTAS[modo].filter((_, i) => i % +process.argv[4] === +process.argv[3]) : ROTAS[modo], clicar:true });
/* banco recém-criado: a mesma varredura, só nas telas que não dependem de um registro */
if (modo === 'vazio') await Promise.all(Object.entries(ROTAS).map(([empresa, rotas]) => passar({ empresa, vazio:true, rotas:rotas.filter(r => !/^(comercial|propostas|clientes|projetos|processos|parceiros|entregas|chamados)\/|\*/.test(r)), clicar:true })));
if (modo === 'celular') await Promise.all(Object.entries(ROTAS).map(([empresa, rotas]) => passar({ empresa, rotas, largura:390 })));
if (modo === 'papeis') await Promise.all([passar({ empresa:'vitalis', pessoa:2, rotas:['', 'equipe', 'equipe/ausencias', 'equipe/meu', 'caixa', 'atividades', 'agenda', 'horas', 'clientes', 'mensagens', 'projetos', 'projetos/2026-003', 'projetos/2026-004/processos', 'processos', 'conhecimento'], clicar:true }), passar({ empresa:'basalto', pessoa:3, rotas:['', 'caixa', 'projetos/B2026-002', 'projetos/B2026-002/entregas', 'entregas', 'chamados', 'horas'], clicar:true }), passar({ empresa:'vitalis', pessoa:4, rotas:['trabalhos', 'sobre'], clicar:true }), passar({ empresa:'vitalis', pessoa:5, rotas:['folha', 'folha/*', 'folha/tabelas', 'financeiro', 'financeiro/pagar', 'financeiro/notas'], clicar:true })]);
s.parar(); console.log(`${modo}: ${telas} telas, ${cliques} cliques, ${falhas.length} falhas`); falhas.forEach(f => console.log('  ' + f)); process.exit(falhas.length ? 1 : 0);
