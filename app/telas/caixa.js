/* ============================================================
   CAIXA
   O lugar único do que espera a pessoa. À esquerda a lista, à direita o
   detalhe com o que pesa na decisão. Em tela estreita, a linha abre a tela
   do assunto.
     #/<emp>/caixa            para fazer e decidir, junto
     #/<emp>/caixa/decidir    só o que depende de uma decisão
     #/<emp>/caixa/avisos     avisos, que não contam no número
     #/<emp>/caixa/adiados    o que foi guardado para depois
     #/<emp>/caixa/feitos     o que já foi resolvido por aqui
   ============================================================ */
const CX = { sel:null, dados:null };
const LARGA = matchMedia('(min-width:1081px)');
TELAS.caixa = async ([sec = 'tudo']) => {
  await carregar('inicio'); const d = await api('caixa'); CX.dados = d; CX.sec = sec; contar(d.itens);
  const por = { tudo:d.itens.filter(i => i.grupo !== 'avisos'), fazer:d.itens.filter(i => i.grupo === 'fazer'), decidir:d.itens.filter(i => i.grupo === 'decidir'), avisos:d.itens.filter(i => i.grupo === 'avisos') };
  const secs = abas([['tudo', 'Tudo', 'caixa', por.tudo.length], ['decidir', 'Decidir', 'caixa/decidir', por.decidir.length], ['fazer', 'Fazer', 'caixa/fazer', por.fazer.length], ['avisos', 'Avisos', 'caixa/avisos', por.avisos.length], ['adiados', 'Para depois', 'caixa/adiados', d.adiados.length], ['feitos', 'Feito', 'caixa/feitos']], sec, 'Seções da caixa');
  const l = por[sec] || [], tarde = l.filter(tardeCaixa).length, cab = UI.cab({ titulo:'Caixa', guia:l.length && sec !== 'avisos' ? `${quantos(l.length, 'item espera', 'itens esperam')} por você${tarde ? `, ${tarde} fora do prazo` : ''}.` : '' }) + secs;
  if (sec === 'feitos') return { titulo:'Caixa', html:cab + UI.secao({ corpoHtml:d.resolvidos.length ? UI.tempo(d.resolvidos.map(r => ({ icone:'visto', texto:r.resumo, quando:r.em }))) : UI.vazio({ texto:'O que você resolver aparece aqui.' }) }) };
  if (sec === 'adiados') return { titulo:'Caixa', html:cab + UI.secao({ corpoHtml:UI.lista(d.adiados.map(a => itemFaz('voltarCaixa', a.item || a.id, { iconeHtml:UI.quadro('relogio'), titulo:a.titulo || a.item, detalhe:a.detalhe || '', fimHtml:`<span class="fraco">volta ${esc(fmtD(a.ate))}</span>` })), UI.vazio({ texto:'Nada guardado para depois.' })) }) };
  if (!l.length) return { titulo:'Caixa', html:cab + UI.secao({ corpoHtml:UI.vazio({ titulo:'Nada por aqui', texto:sec === 'avisos' ? 'Nenhum aviso agora.' : 'Quando algo precisar de você, aparece nesta lista.' }) }) };
  if (!l.some(i => i.id === CX.sel)) CX.sel = l[0].id;
  const linha = i => (LARGA.matches ? itemFaz('escolherCaixa', i.id, { ...base(i), atual:i.id === CX.sel }) : UI.item({ ...base(i), href:L(i.href) }));
  const base = i => ({ iconeHtml:UI.quadro(icCaixa(i)), titulo:i.titulo, detalhe:i.detalhe, fimHtml:i.prazo ? prazoHtml(i.prazo) : '', dados:{ id:i.id } });
  return { titulo:'Caixa', html:cab + `<div class="n-duas"><div class="n-duas-lista" id="cx-lista">${UI.lista(l.map(linha))}</div><div class="n-duas-detalhe" id="cx-det" aria-live="polite"></div></div>`, depois:() => detalheCaixa() };
};
FAZ.escolherCaixa = (id, el) => { CX.sel = id; document.querySelectorAll('#cx-lista .n-item').forEach(x => x.classList.toggle('atual', x === el)); document.querySelectorAll('#cx-lista [aria-current]').forEach(x => x.removeAttribute('aria-current')); el.setAttribute('aria-current', 'true'); detalheCaixa(); };
FAZ.voltarCaixa = (item, el) => fazer('caixa_adiar', { item, voltar:true }, { el, ok:'De volta para a caixa.' });
FAZ.adiarCaixa = (item, el) => NRO.menu(el, [{ titulo:'Lembrar de novo' }, ...[['Amanhã', 1], ['Em 3 dias', 3], ['Em uma semana', 7], ['Em 15 dias', 15]].map(([texto, n]) => ({ texto, detalhe:fmtD(somaDias(hojeISO(), n)), fazer:() => fazer('caixa_adiar', { item, ate:somaDias(hojeISO(), n) }, { ok:`Guardado até ${fmtD(somaDias(hojeISO(), n))}.` }) }))]);
/* o que pesa na decisão, sem sair daqui: a mensagem inteira, o processo, a atividade, o projeto */
async function detalheCaixa() {
  const el = $('#cx-det'), i = CX.dados.itens.find(x => x.id === CX.sel); if (!el || !i || !LARGA.matches) return;
  const topo = `<div class="n-item" style="padding-top:0;border:0">${UI.quadro(icCaixa(i))}<div class="n-item-tx"><b>${esc(i.titulo)}</b><small>${esc(i.detalhe)}</small></div></div>`;
  const pe = extra => `<div class="n-acoes" style="margin-top:20px">${extra ?? botaoCaixa(i, 'solid')}${i.ato ? lk('Abrir', L(i.href)) : ''}${bt('Lembrar depois', 'adiarCaixa', i.id, 'ghost', 'relogio')}</div>`;
  el.innerHTML = topo + UI.esqueleto(2); const eu = i.id, [mod, id] = i.href.split('/'); let miolo = '', botoes;
  try {
    if (mod === 'mensagens') { const m = (await api('mensagens')).mensagens.find(x => x.id === id); if (m) { miolo = UI.pares([['Para', esc([m.contato, m.canal === 'whatsapp' ? fmtFone(m.para) : m.para].filter(Boolean).join(', '))], ['Por', nomeDom('canal', m.canal) || (m.canal === 'whatsapp' ? 'WhatsApp' : 'E-mail')], ['Assunto', m.canal === 'email' ? esc(m.assunto || '') : '']]) + `<div class="recado-corpo" style="margin-top:12px">${esc(m.corpo)}</div>`; botoes = pode('mensagem_decidir') ? bt('Aprovar', 'aprovarNaCaixa', m.id, 'confirma') + lk('Editar', L('mensagens/' + m.id)) : lk('Abrir', L('mensagens/' + m.id), 'solid'); } }
    else if (mod === 'atividades') { const a = await api('atividade', { codigo:id }); miolo = UI.pares([['Projeto', a.atividade.projeto ? `<a href="${L('projetos/' + a.atividade.projeto)}">${esc(a.atividade.projeto_nome)}</a>` : ''], ['Situação', est('atividade', a.atividade.estado)], ['Prazo', a.atividade.prazo ? prazoHtml(a.atividade.prazo) : ''], ['Estimativa', a.atividade.estimativa_min ? fmtH(a.atividade.estimativa_min) : '']]) + (a.atividade.descricao ? `<div style="margin-top:12px">${paragrafos(a.atividade.descricao)}</div>` : ''); botoes = bt('Concluir', 'concluirNaCaixa', id, 'confirma') + lk('Abrir', L(i.href)); }
    else if (mod === 'projetos') { const p = (await api('projeto', { codigo:id })).projeto; miolo = UI.pares([['Situação', est('situacao', p.situacao)], ['Fase', esc(nomeDom('fase', p.fase))], ['Próximo passo', esc(p.proximo_passo || 'Não definido')], ['Até', p.proximo_em ? prazoHtml(p.proximo_em) : ''], ['Responsável', esc(p.responsavel_nome || '')]]); }
    else if (mod === 'processos') { const p = (await api('processo', { id })).processo; miolo = UI.pares([['Órgão', esc(p.orgao)], ['Protocolo', esc(p.protocolo || '')], ['Situação', est('processo', p.estado)], ['Protocolado em', fmtD(p.protocolado_em)], ['Última consulta', fmtD(p.ultima_consulta)], ['Responder até', p.responde_ate ? prazoHtml(p.responde_ate) : ''], ['Exigências', p.exigencias?.total ? `${p.exigencias.abertas} abertas de ${p.exigencias.total}` : ''], ['Portal', linkFora(p.portal_url, 'Abrir o portal do órgão')]]); }
    else if (mod === 'comercial') { const o = await api('oportunidade', { codigo:id }); miolo = UI.pares([['Cliente', esc(o.cliente.nome)], ['Estágio', esc(nomeDom('estagio', o.oportunidade.estagio))], ['Órgão', esc(o.orgao?.nome || '')], ['Impedimento', vitalis() ? est('impedimento', o.oportunidade.impedimento) : ''], ['Próximo passo', esc(o.oportunidade.proximo_passo || '')]]); }
    else if (mod === 'financeiro' && pode('financeiro')) { const f = await api('financeiro'), uid = i.id.split(':')[1], l = f.lancamentos.find(x => x.id === uid) || f.notas.find(x => x.id === uid); if (l) { miolo = UI.pares([['Cliente', esc(l.cliente || '')], ['Projeto', l.projeto ? `<a href="${L('projetos/' + l.projeto)}">${esc(l.projeto)}</a>` : ''], ['Descrição', esc(l.descricao)], ['Valor', `<b>${fmtRS(l.valor)}</b>`], ['Vence', l.vence_em ? prazoHtml(l.vence_em) : ''], ['Última cobrança', l.cobrado_em ? fmtD(l.cobrado_em) : ''], ['Tomador', esc(l.tomador?.nome || '')], ['Código do serviço', esc(l.codigo_servico || '')]]);
      if (tipoCaixa(i) === 'venc' && pode('lancamento_cobrar')) botoes = bt('Preparar a cobrança', 'atoCaixa', { acao:'lancamento_cobrar', dados:{ id:l.id } }, 'solid') + lk('Abrir', L(i.href)); } }
    else if (mod === 'chamados') { const c = (await api('chamados')).chamados.find(x => x.codigo === id); if (c) miolo = UI.pares([['Cliente', esc(c.cliente || c.projeto_nome)], ['Gravidade', est('severidade', c.severidade)], ['Responder até', c.responder_ate && !c.respondido_em ? prazoHtml(c.responder_ate) : ''], ['Resolver até', c.resolver_ate ? prazoHtml(c.resolver_ate) : '']]) + (c.descricao ? `<div style="margin-top:12px">${paragrafos(c.descricao)}</div>` : ''); }
  } catch (e) { miolo = ''; }
  if (CX.sel === eu && $('#cx-det')) $('#cx-det').innerHTML = topo + miolo + pe(botoes);
}
FAZ.aprovarNaCaixa = (id, el) => fazer('mensagem_decidir', { ato:'enviada', id }, { el, ok:'Registrada como enviada. Confira no aplicativo.', depois:async () => { await carregar('mensagens'); const m = (await api('mensagens')).mensagens.find(x => x.id === id); if (m) abrirCanal(m); } });
FAZ.concluirNaCaixa = (codigo, el) => fazer('atividade_mover', { codigo, estado:'concluida' }, { el, ok:`${codigo} concluída.` });
