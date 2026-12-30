/* ============================================================
   CASCA
   O alto, o menu, o seletor de ambiente na logo, as rotas e a troca de
   tela. O desenho vem do SOMA; o conteúdo do menu depende do ambiente e
   das ações que o banco libera para o papel da pessoa.
   ============================================================ */

/* ---------- o menu de cada ambiente ----------
   [chave, nome, ícone, ação que o banco precisa liberar, filhos] */
const MENU = {
  vitalis:[
    ['', [['', 'Início', 'inicio', 'inicio'], ['caixa', 'Caixa', 'caixa', 'caixa'], ['trabalhos', 'Meus trabalhos', 'tarefa', 'meus_trabalhos'], ['atividades', 'Atividades', 'atividades', 'atividades'], ['agenda', 'Agenda', 'agenda', 'agenda']]],
    ['Clientes', [['comercial', 'Comercial', 'etiqueta', 'comercial'], ['clientes', 'Clientes', 'pessoas', 'clientes'], ['mensagens', 'Mensagens', 'email', 'mensagens']]],
    ['Produção', [['projetos', 'Projetos', 'projetos', 'projetos'], ['processos', 'Processos', 'carimbo', 'processos'], ['parceiros', 'Parceiros', 'pessoa', 'parceiros'], ['horas', 'Horas', 'relogio', 'horas']]],
    ['Gestão', [['financeiro', 'Financeiro', 'dinheiro', 'financeiro'], ['equipe', 'Equipe', 'cracha', 'equipe'], ['folha', 'Folha', 'relatorio', 'folha'], ['indicadores', 'Indicadores', 'grafico', 'indicadores'], ['conhecimento', 'Conhecimento', 'livro', 'conhecimento'], ['admin', 'Administração', 'ajustes', 'admin']]]
  ],
  basalto:[
    ['', [['', 'Início', 'inicio', 'inicio'], ['caixa', 'Caixa', 'caixa', 'caixa'], ['trabalhos', 'Meus trabalhos', 'tarefa', 'meus_trabalhos'], ['atividades', 'Atividades', 'atividades', 'atividades'], ['agenda', 'Agenda', 'agenda', 'agenda']]],
    ['Clientes', [['comercial', 'Comercial', 'etiqueta', 'comercial'], ['clientes', 'Clientes', 'pessoas', 'clientes'], ['mensagens', 'Mensagens', 'email', 'mensagens']]],
    ['Produção', [['projetos', 'Projetos', 'projetos', 'projetos'], ['entregas', 'Entregas', 'ramo', 'entregas'], ['chamados', 'Chamados', 'megafone', 'chamados'], ['parceiros', 'Parceiros', 'pessoa', 'parceiros'], ['horas', 'Horas', 'relogio', 'horas']]],
    ['Gestão', [['financeiro', 'Financeiro', 'dinheiro', 'financeiro'], ['equipe', 'Equipe', 'cracha', 'equipe'], ['folha', 'Folha', 'relatorio', 'folha'], ['indicadores', 'Indicadores', 'grafico', 'indicadores'], ['conhecimento', 'Conhecimento', 'livro', 'conhecimento'], ['admin', 'Administração', 'ajustes', 'admin']]]
  ]
};
/* rota → arquivo da tela. "propostas" mora com o comercial. */
const MODULOS = { '':'inicio', caixa:'caixa', trabalhos:'parceiros', atividades:'atividades', agenda:'agenda', comercial:'comercial', propostas:'propostas', clientes:'clientes', mensagens:'mensagens', projetos:'projetos', processos:'processos', conferencias:'processos', entregas:'entregas', chamados:'entregas', parceiros:'parceiros', horas:'horas', financeiro:'financeiro', equipe:'equipe', folha:'folha', indicadores:'indicadores', conhecimento:'conhecimento', admin:'admin', assistentes:'assistentes', sobre:'inicio' };
const PAI = { propostas:'comercial', conferencias:'projetos' };

/* ---------- trilho e gaveta ---------- */
FAZ.tema = () => mudarTema(temaAtual() === 'claro' ? 'escuro' : 'claro');
document.addEventListener('nro:tema', () => { const b = $('#topo-tema'), e = temaAtual() === 'escuro', nome = `Mudar para o tema ${e ? 'claro' : 'escuro'}`; b.innerHTML = ic(e ? 'sol' : 'lua'); b.setAttribute('aria-label', nome); b.dataset.dica = nome; });
const MOVEL = matchMedia('(max-width:900px)');
FAZ.recolher = (forcar) => {
  const fino = typeof forcar === 'boolean' ? forcar : !$('#app').classList.contains('fino'), b = $('#lt-recolher'), nome = fino ? 'Abrir o menu' : 'Recolher o menu';
  $('#app').classList.toggle('fino', fino); if (typeof forcar !== 'boolean') guarda('bs.menu', fino ? 'fino' : 'largo');
  b.setAttribute('aria-expanded', String(!fino)); b.setAttribute('aria-label', nome); b.dataset.dica = nome; marcarMenu(); setTimeout(() => dispatchEvent(new Event('resize')), 260);
};
const gavetaAberta = () => $('#app').classList.contains('gaveta');
const prenderGaveta = () => { $('#hd').inert = MOVEL.matches && !gavetaAberta(); };
FAZ.gaveta = () => { const a = $('#app').classList.toggle('gaveta'), b = $('#burger'); b.setAttribute('aria-expanded', String(a)); b.setAttribute('aria-label', a ? 'Fechar o menu' : 'Abrir o menu'); prenderGaveta(); if (a) ($('#lt-nav [aria-current]') || $('#lt-nav a'))?.focus({ preventScroll:true }); };
FAZ.fecharMenu = () => { if (gavetaAberta()) { $('#app').classList.remove('gaveta'); $('#burger').setAttribute('aria-expanded', 'false'); $('#burger').setAttribute('aria-label', 'Abrir o menu'); } prenderGaveta(); };
MOVEL.addEventListener('change', FAZ.fecharMenu);
document.addEventListener('keydown', e => { if (e.key === 'Escape' && gavetaAberta()) FAZ.fecharMenu(); });

/* ---------- desenho do alto e do menu ---------- */
const nMenu = n => n ? `<span class="n-n">${n > 99 ? '99+' : n}</span>` : '';
function desenharCasca() {
  const e = S.emp, marca = e.chave, mostra = MENU[marca].map(([nome, itens]) => [nome, itens.filter(i => pode(i[3]))]).filter(b => b[1].length);
  vestir(marca); $('#app').hidden = false; $('#fora').innerHTML = '';
  $('#burger').innerHTML = ic('menu') || '<svg class="n-ic" viewBox="0 0 24 24" aria-hidden="true"><path d="M4 8h16M4 16h16"/></svg>';
  $('#lt-recolher').innerHTML = '<svg class="n-ic" viewBox="0 0 24 24" aria-hidden="true"><path d="M4 5h16v14H4zM9.5 5v14"/></svg>';
  const varios = S.sessao.empresas.length > 1;
  $('#lt-marca').innerHTML = `${logo(marca)}${varios ? '<svg class="n-ic" viewBox="0 0 24 24" aria-hidden="true"><path d="m8 10 4 4 4-4"/></svg>' : ''}${CONFIG.ambiente ? `<span class="faixa-teste">${esc(CONFIG.ambiente)}</span>` : ''}`;
  $('#lt-marca').setAttribute('aria-label', varios ? `${MARCAS[marca].nome}: trocar de ambiente` : `${MARCAS[marca].nome}: ir para o início`);
  if (varios) { $('#lt-marca').setAttribute('aria-haspopup', 'menu'); $('#lt-marca').setAttribute('aria-expanded', 'false'); } else { $('#lt-marca').removeAttribute('aria-haspopup'); $('#lt-marca').removeAttribute('aria-expanded'); }
  $('#busca-abre').innerHTML = `${ic('buscar')}<span>Buscar ou criar</span><kbd>/</kbd>`;
  $('#topo-caixa').innerHTML = `${ic('caixa')}<span class="n-n" data-n-caixa hidden></span>`; $('#topo-caixa').href = L('caixa'); $('#topo-caixa').hidden = !pode('caixa'); $('#busca-abre').hidden = !pode('buscar');
  $('#lt-conta').innerHTML = `${UI.retrato(S.eu)}<span class="sr">Sua conta: ${esc(S.eu.nome)}, ${esc(e.papeis.map(p => nomeDom('papel', p)).join(' e '))}</span>`;
  $('#lt-nav').innerHTML = mostra.map(([nome, itens]) => `<div class="n-bloco"${nome ? ` role="group" aria-label="${esc(nome)}"` : ''}>${nome ? `<span class="n-bloco-nome" aria-hidden="true">${esc(nome)}</span>` : ''}${itens.map(([k, rot, icone]) =>
    `<div class="lt-sec" data-k="${k}"><a class="n-espaco" href="${L(k)}">${ic(icone)}<span class="rot">${esc(rot)}</span>${k === 'caixa' ? '<span class="n-n" data-n-caixa hidden></span>' : ''}</a></div>`).join('')}</div>`).join('');
  const pe = [['', 'Início', 'inicio', 'inicio'], ['caixa', 'Caixa', 'caixa', 'caixa'], ['trabalhos', 'Trabalhos', 'tarefa', 'meus_trabalhos'], ['atividades', 'Atividades', 'atividades', 'atividades'], ['projetos', 'Projetos', 'projetos', 'projetos'], ['agenda', 'Agenda', 'agenda', 'agenda'], ['financeiro', 'Financeiro', 'dinheiro', 'financeiro']].filter(i => pode(i[3])).slice(0, 5);
  $('#pe-m').innerHTML = pe.map(([k, rot, icone]) => `<a href="${L(k)}" data-k="${k}">${ic(icone)}${esc(rot)}${k === 'caixa' ? '<span class="n-n" data-n-caixa hidden></span>' : ''}</a>`).join(''); $('#pe-m').style.gridTemplateColumns = `repeat(${pe.length},1fr)`; $('#pe-m').hidden = pe.length < 2;
  $('#ft').innerHTML = `<span>${esc(CONFIG.assinatura)}, versão ${esc(VERSAO)}</span>`;
  FAZ.recolher((lido('bs.menu') || (innerWidth < 1180 ? 'fino' : 'largo')) === 'fino'); prenderGaveta(); contar();
}
function marcarMenu() {
  const k = PAI[S.rota?.mod] || S.rota?.mod || '', fino = $('#app').classList.contains('fino') && !MOVEL.matches;
  document.querySelectorAll('#lt-nav .lt-sec').forEach(s => { const a = s.firstElementChild, eu = s.dataset.k === k, nome = a.querySelector('.rot').textContent; a.classList.toggle('aberto', eu); eu ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current');
    if (fino) { a.dataset.dica = nome; a.dataset.dicaLado = 'direita'; a.setAttribute('aria-label', nome); } else { delete a.dataset.dica; a.removeAttribute('aria-label'); } });
  document.querySelectorAll('#pe-m a').forEach(a => a.dataset.k === k ? a.setAttribute('aria-current', 'page') : a.removeAttribute('aria-current'));
}
/* o número da caixa: o que espera decisão ou trabalho desta pessoa */
async function contar(itens) {
  if (!pode('caixa')) return; const chave = S.emp.chave;
  if (!itens) try { itens = (await api('caixa')).itens; } catch (e) { return; }
  if (S.emp.chave !== chave) return; const n = itens.filter(i => i.grupo !== 'avisos').length;
  document.querySelectorAll('[data-n-caixa]').forEach(e => { e.textContent = n > 99 ? '99+' : n || ''; e.hidden = !n; });
  $('#topo-caixa').setAttribute('aria-label', n ? `Caixa: ${n} esperando você` : 'Caixa');
}

/* ---------- o seletor de ambiente, na logo ---------- */
FAZ.ambientes = (_, el) => S.sessao.empresas.length < 2 ? void (location.hash = L()) : NRO.menu(el, [{ titulo:'Ambientes' }, ...S.sessao.empresas.map(e => ({
  imagem:`marca/${e.chave}/favicon.svg`, texto:MARCAS[e.chave].nome, detalhe:MARCAS[e.chave].texto, marcado:e.chave === S.emp.chave, fazer:() => trocarAmbiente(e.chave) }))], { rotulo:'Ambientes' });
function trocarAmbiente(chave) {
  if (chave === S.emp.chave) return void (location.hash = L());
  /* fica no mesmo lugar quando ele existe nos dois; objeto aberto volta para a lista */
  const alvo = S.sessao.empresas.find(e => e.chave === chave), mod = S.rota.mod, tem = MENU[chave].some(b => b[1].some(i => i[0] === mod && alvo.acoes?.includes(i[3])));
  location.hash = `#/${chave}${tem && mod ? '/' + mod : ''}`;
}
FAZ.conta = (_, el) => NRO.menu(el, [
  { eu:{ nome:S.eu.nome }, detalhe:S.eu.funcao || MARCAS[S.emp.chave].nome, seloHtml:tag(S.emp.papeis.map(p => nomeDom('papel', p)).join(', ')) }, '-',
  { linha:'Aparência', opcoes:[['claro', 'Claro'], ['escuro', 'Escuro'], ['sistema', 'Auto']], valor:NRO.temaEscolhido(), aoMudar:mudarTema }, '-',
  ...(API.motor.pessoas ? [{ titulo:'Ver como' }, ...API.motor.pessoas.map(p => ({ texto:p.nome, detalhe:p.papel, marcado:p.id === API.motor.atual(), fazer:() => { API.motor.trocar(p.id); recomecar(); } })), '-'] : []),
  ...(!S.eu.externo ? [{ texto:'Meu cadastro', icone:'pessoa', fazer:async () => { try { await carregar('cadastro'); await abrirMeuCadastro(); } catch (e) { NRO.recado(e.message, { erro:true }); } } }] : []),
  ...(pode('conexoes') ? [{ texto:'Assistentes', icone:'agente', href:L('assistentes') }] : []),
  { texto:'Atalhos do teclado', icone:'ajuda', atalho:'?', fazer:atalhos }, { texto:'Sobre o sistema', icone:'info', href:L('sobre') },
  ...(API.motor.pessoas ? [] : [{ texto:'Trocar a senha', icone:'senha', fazer:() => FAZ.trocarSenha() }, { texto:'Sair', icone:'sair', fazer:async () => { await API.motor.sair(); location.hash = ''; location.reload(); } }])], { rotulo:'Sua conta' });
function atalhos() { NRO.janela(`<h3>Atalhos do teclado</h3>${UI.pares([['Buscar ou criar', '<kbd>/</kbd> ou <kbd>Ctrl</kbd> <kbd>K</kbd>'], ['Nova atividade', '<kbd>N</kbd>'], ['Trocar de ambiente', '<kbd>G</kbd> depois <kbd>B</kbd> ou <kbd>V</kbd>'], ['Caixa', '<kbd>G</kbd> depois <kbd>C</kbd>'], ['Esta lista', '<kbd>?</kbd>']])}<div class="n-acoes"><button type="button" class="btn" data-fecha="">Fechar</button></div>`); }

/* ---------- rotas e telas ---------- */
function rota() {
  const [cam, q] = (location.hash || '').replace(/^#\/?/, '').split('?'), p = cam.split('/').filter(Boolean).map(x => { try { return decodeURIComponent(x); } catch (e) { return x; } });
  return { emp:p[0], mod:p[1] || '', partes:p.slice(2), q:new URLSearchParams(q || '') };
}
const carregados = {};
/* o carimbo da publicação, posto por scripts/montar.mjs: arquivo novo tem endereço novo e o navegador não usa o guardado */
const comVersao = src => { const v = document.documentElement.dataset.versao; return v ? `${src}?v=${v}` : src; };
const carregar = nome => carregados[nome] ||= new Promise((ok, erro) => { const s = document.createElement('script'); s.src = comVersao(`telas/${nome}.js`); s.onload = ok; s.onerror = () => { delete carregados[nome]; erro(new Error('A tela não carregou. Confira a conexão.')); }; document.head.append(s); });
const biblioteca = src => carregados[src] ||= new Promise((ok, erro) => { const s = document.createElement('script'); s.src = comVersao(src); s.onload = ok; s.onerror = () => { delete carregados[src]; erro(new Error('Uma parte do sistema não carregou.')); }; document.head.append(s); });
let vez = 0;
async function navegar() {
  if (/^#(convite|autorizar)=/.test(location.hash)) return location.reload(); // link de convite ou de permissão aberto com o sistema já na tela
  if (!S.sessao?.empresas?.length) return; // sem acesso: fica a tela do convite
  const r = rota(), emp = S.sessao.empresas.find(e => e.chave === r.emp);
  if (!emp) { const u = S.sessao.empresas.find(e => e.chave === lido('bs.ambiente')) || S.sessao.empresas[0]; history.replaceState(null, '', `#/${u.chave}`); return navegar(); }
  const mudou = S.emp !== emp; S.emp = emp; S.rota = r; guarda('bs.ambiente', emp.chave); if (mudou || $('#app').hidden) desenharCasca();
  /* quem só tem trabalhos de parceiro ou só o financeiro começa por onde pode */
  if (!r.mod && !pode('inicio')) { history.replaceState(null, '', L(pode('meus_trabalhos') ? 'trabalhos' : pode('financeiro') ? 'financeiro' : 'sobre')); S.rota = rota(); }
  /* proposta sem número é a lista, que mora no comercial */
  if (r.mod === 'propostas' && !r.partes[0]) { history.replaceState(null, '', L('comercial?ver=propostas')); S.rota = rota(); }
  marcarMenu(); FAZ.fecharMenu(); document.querySelectorAll('dialog[open]:not(#paleta)').forEach(d => d.close());
  scrollTo({ top:0, behavior:'instant' }); await desenhar(true);
}
async function desenhar(nova) {
  const eu = ++vez, main = $('#main'), r = S.rota, mod = MODULOS[r.mod];
  if (nova) main.innerHTML = UI.esqueleto(6);
  try {
    if (!mod) throw new Recusa({ mensagem:'Este endereço não existe.' });
    await carregar(mod); const t = TELAS[r.mod || 'inicio']; const d = await t(r.partes, r.q); if (eu !== vez) return;
    S.tela?.sair?.(); S.tela = d; main.innerHTML = `<div class="tela">${d.html}</div>`; document.title = `${d.titulo} | ${MARCAS[S.emp.chave].nome}`;
    await d.depois?.(main); if (!nova) contar();
  } catch (e) {
    if (eu !== vez) return; if (!(e instanceof Recusa)) console.error(e); S.tela = null;
    main.innerHTML = '<div class="tela-erro" hidden></div>' + UI.cab({ titulo:e.status === 'sem_permissao' ? 'Sem permissão' : 'Não foi possível abrir' }) + UI.secao({ corpoHtml:UI.vazio({ texto:e.message, acaoHtml:`${bt('Tentar de novo', 'recarregar', undefined, 'solid')}${lk('Ir para o início', L())}` }) });
  }
}
/* redesenha a tela aberta com os dados do banco, sem mexer na rolagem */
const atualizar = () => desenhar(false);
addEventListener('hashchange', navegar);
/* trocar de seção pela barra de abas mantém a posição no alto */
const irPara = c => { const h = L(c); if (location.hash === h) atualizar(); else location.hash = h; };

let tecla = '';
document.addEventListener('keydown', e => {
  if (!S.emp || e.defaultPrevented || document.querySelector('dialog[open]')) return;
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); return FAZ.paleta(); }
  if (e.ctrlKey || e.metaKey || e.altKey || e.target.closest?.('input,textarea,select,[contenteditable]')) return;
  const k = e.key.toLowerCase();
  if (tecla === 'g') { tecla = ''; const alvo = { b:'basalto', v:'vitalis' }[k]; if (alvo && S.sessao.empresas.some(x => x.chave === alvo)) return trocarAmbiente(alvo); if (k === 'c' && pode('caixa')) return void (location.hash = L('caixa')); }
  if (k === 'g') { tecla = 'g'; setTimeout(() => { tecla = ''; }, 900); } else if (k === '/') { e.preventDefault(); FAZ.paleta(); } else if (k === '?') atalhos(); else if (k === 'n' && pode('captura')) { e.preventDefault(); FAZ.paleta('+ '); }
});
