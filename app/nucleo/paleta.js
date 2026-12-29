/* ============================================================
   BUSCAR OU CRIAR
   Escrever o nome é o caminho mais curto para tudo: abrir uma tela, achar
   um cliente, um código, um protocolo. O que não existe vira atividade.
   ============================================================ */
const PL = { sel:0, itens:[], espera:null, vez:0 };
const semAcento = s => String(s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
const IC_TIPO = { projeto:'projetos', cliente:'pessoas', oportunidade:'etiqueta', proposta:'documento', atividade:'tarefa', processo:'carimbo', chamado:'megafone', norma:'livro' };
const CRIAR = () => [
  ['Novo contato comercial', 'oportunidade_salvar', () => { location.hash = L('comercial') + '?novo'; }], ['Novo cliente', 'cliente_salvar', () => { location.hash = L('clientes') + '?novo'; }],
  ['Novo projeto', 'projeto_salvar', () => { location.hash = L('projetos') + '?novo'; }], ['Lançar horas', 'hora_lancar', () => { location.hash = L('horas') + '?novo'; }],
  ['Marcar compromisso', 'agenda_salvar', () => { location.hash = L('agenda') + '?novo'; }], ...(vitalis() ? [] : [['Novo chamado', 'chamado_salvar', () => { location.hash = L('chamados') + '?novo'; }]])
].filter(x => pode(x[1])).map(([titulo, , acao]) => ({ titulo, ic:'mais', acao, faz:'Criar' }));
FAZ.paleta = (texto) => { const d = $('#paleta'); $('#pl-lupa').innerHTML = ic('buscar'); $('#pl-fecha').innerHTML = ic('fechar'); if (!d.open) d.showModal(); const q = $('#pl-q'); q.value = typeof texto === 'string' ? texto : ''; q.focus(); buscarPaleta(); };
const fecharPaleta = () => { const d = $('#paleta'); if (d.open) d.close(); };
async function buscarPaleta() {
  const q = $('#pl-q').value.trim(), eu = ++PL.vez, telas = MENU[S.emp.chave].flatMap(b => b[1]).filter(i => pode(i[3])).map(([k, t, i]) => ({ titulo:t, ic:i, href:L(k) }));
  const outro = S.sessao.empresas.filter(e => e !== S.emp).map(e => ({ titulo:`Ir para ${MARCAS[e.chave].nome}`, ic:'trocar', acao:() => trocarAmbiente(e.chave), faz:'Trocar' }));
  if (!q) return porPaleta([['Criar', CRIAR()], ['Ir para', [...telas.slice(0, 6), ...outro]]]);
  const nova = q.replace(/^\+\s*/, ''), passa = l => l.filter(x => semAcento(x.titulo).split(/\s+/).concat(semAcento(x.titulo)).some(p => p.startsWith(semAcento(q))));
  const criar = pode('captura') && nova.length > 2 ? [['Nova atividade', [{ titulo:nova, sub:'#código liga ao projeto, ! marca urgente, uma data vira prazo', ic:'tarefa', faz:'Criar', acao:() => criarAtividade(nova) }]]] : [];
  if (/^\+/.test(q)) return porPaleta(criar.length ? criar : [['Nova atividade', []]]);
  const base = [['Ir para', passa([...telas, ...outro])], ['Criar', passa(CRIAR())]]; porPaleta([...base, ...criar]);
  if (q.length < 2 || !pode('buscar')) return;
  clearTimeout(PL.espera); PL.espera = setTimeout(async () => { try { const r = await api('buscar', { q }); if (eu !== PL.vez) return; porPaleta([['Encontrado', r.achados.map(a => ({ titulo:a.titulo, sub:a.detalhe, ic:IC_TIPO[a.tipo] || 'ir', href:L(a.href) }))], ...base, ...criar]); } catch (e) { /* a busca some, o resto continua */ } }, 160);
}
async function criarAtividade(texto) { try { const r = await api('captura', { texto }); NRO.recado(`${r.codigo} criada.`, { acao:{ rotulo:'Abrir', fazer:() => { location.hash = L('atividades/' + r.codigo); } } }); if (['atividades', '', 'projetos'].includes(S.rota.mod)) atualizar(); } catch (e) { NRO.recado(e.message, { erro:true }); } }
function porPaleta(grupos) {
  grupos = grupos.filter(g => g[1].length); PL.itens = grupos.flatMap(g => g[1]); PL.sel = 0; let i = 0;
  $('#pl-res').innerHTML = PL.itens.length ? grupos.map(([nome, l]) => `<div role="group" aria-label="${esc(nome)}"><p class="grupo" aria-hidden="true">${esc(nome)}</p>${l.map(x => { const n = i++; return `<div role="option" id="pl-o${n}" class="pl-item" aria-selected="${!n}" data-ix="${n}">${ic(x.ic || 'ir')}<span><b>${esc(x.titulo)}</b>${x.sub ? `<small>${esc(x.sub)}</small>` : ''}</span><span class="faz">${esc(x.faz || 'Abrir')}</span></div>`; }).join('')}</div>`).join('') : `<div style="padding:18px 12px">${UI.vazio({ titulo:'Nada com este nome', texto:'Escreva mais algumas letras e a frase vira uma atividade.' })}</div>`;
  marcarPaleta();
}
function marcarPaleta() { document.querySelectorAll('#pl-res [role=option]').forEach(o => o.setAttribute('aria-selected', String(+o.dataset.ix === PL.sel))); PL.itens.length ? $('#pl-q').setAttribute('aria-activedescendant', 'pl-o' + PL.sel) : $('#pl-q').removeAttribute('aria-activedescendant'); $('#pl-o' + PL.sel)?.scrollIntoView({ block:'nearest' }); }
function abrirPaleta(ix) { const x = PL.itens[ix]; if (!x) return; fecharPaleta(); x.acao ? x.acao() : (location.hash = x.href); }
$('#pl-q').addEventListener('input', buscarPaleta);
$('#pl-q').addEventListener('keydown', e => { const n = PL.itens.length; if (e.key === 'ArrowDown' && n) { e.preventDefault(); PL.sel = (PL.sel + 1) % n; marcarPaleta(); } else if (e.key === 'ArrowUp' && n) { e.preventDefault(); PL.sel = (PL.sel - 1 + n) % n; marcarPaleta(); } else if (e.key === 'Enter') { e.preventDefault(); abrirPaleta(PL.sel); } });
$('#pl-res').addEventListener('click', e => { const o = e.target.closest('[data-ix]'); if (o) abrirPaleta(+o.dataset.ix); });
$('#pl-res').addEventListener('pointermove', e => { const o = e.target.closest('[data-ix]'); if (o && +o.dataset.ix !== PL.sel) { PL.sel = +o.dataset.ix; marcarPaleta(); } });
$('#pl-fecha').addEventListener('click', fecharPaleta); $('#paleta').addEventListener('click', e => { if (e.target.id === 'paleta') fecharPaleta(); });
