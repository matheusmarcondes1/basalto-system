/* ============================================================
   INÍCIO
   O que precisa da pessoa, num mosaico que se arruma pelo peso, e o
   retrato do escritório: semana, projetos, funil e dinheiro. Cada
   ambiente troca o bloco do meio: órgãos na Vitalis, entregas na Basalto.
   ============================================================ */
const IC_CAIXA = { venc:'dinheiro', pagar:'dinheiro', prox:'ir', 'opp-pro':'etiqueta', 'opp-imp':'escudo', consulta:'carimbo', ativ:'tarefa', exig:'carimbo', cobrar:'dinheiro', nf:'documento', 'prop-ras':'documento', adit:'documento', doc:'documento', msg:'email', parado:'relogio', chk:'livro', acesso:'senha', cham:'megafone', 'ver-pub':'ramo', amb:'nuvem', homol:'ramo', prazo:'relogio' };
const tipoCaixa = i => i.id.split(':')[0];
const icCaixa = i => { const n = IC_CAIXA[tipoCaixa(i)] || 'caixa'; return ic(n) ? n : 'caixa'; };
const saudacao = h => h < 5 ? 'Boa noite' : h < 12 ? 'Bom dia' : h < 18 ? 'Boa tarde' : 'Boa noite';
const tardeCaixa = i => i.prazo && i.prazo < hojeISO();
/* o botão de um item: ou faz ali mesmo (quando o banco mandou o ato) ou abre a tela do assunto */
const botaoCaixa = (i, cls) => i.ato ? bt(i.verbo, 'atoCaixa', i.ato, cls) : lk(i.verbo, L(i.href), cls);
FAZ.atoCaixa = (a, el) => fazer(a.acao, a.dados, { el, ok:{ processo_consultado:'Consulta registrada. A próxima já está marcada.', lancamento_cobrar:'Cobrança preparada. Ela espera a sua leitura em Mensagens.' }[a.acao] || 'Feito.' });

TELAS.inicio = async () => {
  const [d, cx] = await Promise.all([api('inicio'), api('caixa')]), it = cx.itens, nome = S.eu.nome.split(' ')[0], din = d.dinheiro && veDinheiro();
  const grupo = g => it.filter(i => i.grupo === g), tarde = l => l.filter(tardeCaixa).length, so = (...t) => it.filter(i => t.includes(tipoCaixa(i)));
  const linhaMz = (i, k) => `<li>${UI.quadro(icCaixa(i))}<div><b>${esc(i.titulo)}</b><small>${esc(i.detalhe)}</small></div>${botaoCaixa(i, `${k ? 'ghost' : 'solid'} mini`)}</li>`;
  const num = (n, un, l) => `<p class="n-mz-n">${n}<small>${esc(un)}${tarde(l) ? `<br><span class="erro">${tarde(l)} fora do prazo</span>` : ''}</small></p>`;
  const corpo = (l, um, varios) => f => f === 'g' ? `${num(l.length, l.length === 1 ? um : varios, l)}<ul class="n-mz-l">${l.slice(0, 3).map(linhaMz).join('')}</ul>` : `${num(l.length, l.length === 1 ? um : varios, l)}<div class="n-mz-pe"><b>${esc(l[0].titulo)}</b><span>${esc(l[0].detalhe)}</span></div>`;
  const peso = (b, l) => b + (tarde(l) ? 25 : 0) + Math.min(l.length, 9);
  const dec = grupo('decidir'), faz = grupo('fazer').filter(i => !['venc', 'pagar', 'cobrar', 'cham', 'consulta', 'exig'].includes(tipoCaixa(i))), dinh = so('venc', 'pagar', 'cobrar'), org = so('consulta', 'exig'), cham = so('cham', 'ver-pub', 'homol');
  const b = (id, titulo, icone, href, l, um, varios, zero, base, tom) => ({ id, titulo, icone, href:L(href), n:l.length, zero, tom, peso:peso(base, l), corpo:l.length ? corpo(l, um, varios) : null });
  const blocos = [(dec.length || pode('mensagem_decidir')) && b('decidir', 'Para decidir', 'carimbo', 'caixa/decidir', dec, 'decisão', 'decisões', 'decisões', 60), b('fazer', 'Para fazer', 'tarefa', 'caixa', faz, 'item', 'itens', 'tarefas', 40),
    din !== false && veDinheiro() && b('dinheiro', 'Dinheiro', 'dinheiro', 'financeiro', dinh, 'pendência', 'pendências', 'dinheiro', 34),
    vitalis() ? b('orgaos', 'Órgãos', 'carimbo', 'processos', org, 'retorno', 'retornos', 'órgãos', 32) : b('chamados', 'Clientes esperando', 'megafone', 'chamados', cham, 'pedido', 'pedidos', 'chamados', 38)].filter(Boolean);
  const sem = d.semana, dias = [...sem.compromissos.map(c => ({ dia:c.dia, h:c.inicio, t:c.titulo, s:[{ visita:'Visita', reuniao:'Reunião', prazo:'Prazo', outro:'Compromisso' }[c.tipo], c.local, c.projeto].filter(Boolean).join(', '), i:c.tipo === 'visita' ? 'predio' : 'agenda', href:L('agenda') })),
    ...sem.datas.map(x => ({ dia:x.dia, t:x.titulo, s:[...new Set([/^[0-9a-f-]{36}$/.test(x.ref || '') ? '' : x.ref, x.projeto])].filter(Boolean).join(' · '), i:x.tipo === 'atividade' ? 'tarefa' : 'relogio', href:x.tipo === 'atividade' ? L('atividades/' + x.ref) : x.projeto ? L('projetos/' + x.projeto) : L('agenda') })), ...sem.feriados.map(x => ({ dia:x.dia, t:x.nome, s:'Feriado', i:'agenda' }))]
    .filter(x => x.dia >= hojeISO()).sort((a, z) => (a.dia + (a.h || '99')).localeCompare(z.dia + (z.h || '99')));
  const semanaHtml = UI.lista(dias.slice(0, 6).map(x => UI.item({ href:x.href, iconeHtml:UI.quadro(ic(x.i) ? x.i : 'agenda'), titulo:x.t, detalhe:x.s, fimHtml:`<span class="fraco">${esc(diasAte(x.dia) === 0 ? 'hoje' : diasAte(x.dia) === 1 ? 'amanhã' : new Date(x.dia + 'T12:00').toLocaleDateString('pt-BR', { weekday:'short', day:'numeric' }).replace('.', ''))}${x.h ? ', ' + x.h.slice(0, 5) : ''}</span>` })), UI.vazio({ texto:'Nada marcado para os próximos dias.' }));
  const meio = vitalis() ? UI.widget({ titulo:'Nos órgãos', tam:'w6', acaoHtml:`<a href="${L('processos')}">Ver todos</a>`, corpoHtml:UI.lista((d.processos || []).slice(0, 5).map(p => UI.item({ href:L('processos/' + p.id), iconeHtml:UI.quadro('carimbo'), titulo:p.orgao, detalhe:`${p.projeto} · ${p.projeto_nome}`, fimHtml:est('processo', p.estado) })), UI.vazio({ texto:'Nenhum processo aberto em órgão.' })) })
    : UI.widget({ titulo:'Entregas em curso', tam:'w6', acaoHtml:`<a href="${L('entregas')}">Ver todas</a>`, corpoHtml:UI.lista([...(d.entregas?.versoes || []).map(v => UI.item({ href:L('entregas/' + v.id), iconeHtml:UI.quadro('ramo'), titulo:`${v.numero} ${v.titulo}`, detalhe:`${v.projeto} · ${v.cliente || v.projeto_nome}`, fimHtml:est('versao', v.estado) })),
        ...(d.entregas?.ciclos || []).map(c => UI.item({ href:L('projetos/' + c.projeto + '/ciclos'), iconeHtml:UI.quadro('atualizar'), titulo:`Ciclo ${c.numero}: ${c.objetivo}`, detalhe:`${c.projeto} · ${c.atividades.feitas} de ${c.atividades.total} atividades`, fimHtml:prazoHtml(c.fim) }))], UI.vazio({ texto:'Nenhum ciclo ou versão em curso.' })) });
  const totalF = d.fases.reduce((s, f) => s + f.n, 0), dn = d.dinheiro;
  return { titulo:'Início', html:UI.cab({ titulo:`${saudacao(new Date().getHours())}, ${nome}`, guia:it.length ? `${new Date().toLocaleDateString('pt-BR', { weekday:'long', day:'numeric', month:'long' })}` : 'Nada espera por você agora.' }) +
    `<div id="mz"></div><div class="n-widgets">${UI.widget({ titulo:'Próximos dias', tam:'w6', acaoHtml:`<a href="${L('agenda')}">Agenda</a>`, corpoHtml:semanaHtml })}${meio}
    ${UI.widget({ titulo:'Projetos por fase', tam:din ? 'w5' : 'w12', acaoHtml:`<a href="${L('projetos')}">Ver projetos</a>`, corpoHtml:totalF ? UI.barras(d.fases.filter(f => f.n).map(f => ({ nome:f.nome, v:f.n, href:L('projetos') + '?fase=' + f.fase })), { rotulo:'Projetos por fase' }) + (d.parados?.length ? `<p class="n-ajuda" style="margin-top:12px">${quantos(d.parados.length, 'projeto sem movimento', 'projetos sem movimento')} há uma semana ou mais.</p>` : '') : UI.vazio({ texto:'Nenhum projeto aberto.' }) })}
    ${din ? UI.widget({ titulo:'Funil comercial', tam:'w3', acaoHtml:`<a href="${L('comercial')}">Abrir</a>`, corpoHtml:UI.barras(d.funil.map(f => ({ nome:f.nome, v:f.n })), { rotulo:'Contatos por estágio' }) }) : ''}
    ${din ? UI.widget({ titulo:'Dinheiro', tam:'w4', acaoHtml:`<a href="${L('financeiro')}">Financeiro</a>`, corpoHtml:`<div>${[['Recebido neste mês', dn.recebido_mes], ['A receber', dn.a_receber], ['Vencido', dn.vencido, dn.vencido > 0], ['Esperando um marco', dn.aguardando_marco], ['A pagar', dn.a_pagar]].map(([t, v, e]) => `<div class="conta-linha"><span>${t}</span><b${e ? ' style="color:var(--erro)"' : ''}>${fmtRSc(v)}</b></div>`).join('')}</div>` }) : ''}</div>`,
    depois:() => { let fixo = lido('bs.mz.' + S.emp.chave); NRO.mosaico($('#mz'), blocos, { rotulo:'O que espera por você', fixo, aoFixar:v => guarda('bs.mz.' + S.emp.chave, v), vazioHtml:UI.secao({ corpoHtml:UI.vazio({ titulo:'Tudo em dia', texto:'Quando algo precisar de você, aparece aqui.' }) }) }); contar(it); } };
};

/* ---------- sobre ---------- */
TELAS.sobre = async () => ({ titulo:'Sobre', html:UI.cab({ titulo:'Sobre o sistema', guia:'Um sistema só, com um ambiente para cada empresa.' }) + UI.secao({ corpoHtml:UI.pares([['Versão', esc(VERSAO)], ['Feito por', esc(CONFIG.assinatura)], ['Ambientes que você vê', esc(S.sessao.empresas.map(e => MARCAS[e.chave].nome).join(' e '))], ['Seu papel aqui', esc(S.emp.papeis.map(p => nomeDom('papel', p)).join(', '))], ['Banco', esc(CONFIG.ambiente || 'produção')], ['Componentes', 'Biblioteca de interface da NeuroDynamics, usada com autorização. Letra Archivo (licença OFL).']]) }) });
