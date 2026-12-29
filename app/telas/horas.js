/* ============================================================
   HORAS
   A semana de quem está olhando, a carga da equipe e a janela de trabalho.
   ============================================================ */
const HR = { ref:null };
TELAS.horas = async (_, q) => {
  await carregar('atividades'); const seg = d => { const x = new Date(d + 'T12:00'); return somaDias(d, -((x.getDay() + 6) % 7)); }, de = seg(HR.ref || hojeISO()), d = await api('horas', { de, ate:somaDias(de, 6) }); HR.de = de;
  const dias = [0, 1, 2, 3, 4, 5, 6].map(i => somaDias(de, i)), meu = d.horas.filter(h => h.registro == null || h.registro === S.eu.registro || h.quem === S.eu.nome), total = d.horas.reduce((s, h) => s + h.minutos, 0);
  const porTipo = [...d.horas.reduce((m, h) => m.set(h.tipo, (m.get(h.tipo) || 0) + h.minutos), new Map())].sort((a, b) => b[1] - a[1]);
  const maior = Math.max(1, ...d.carga.map(c => c.previsto_min || 0));
  return { titulo:'Horas', html:UI.cab({ titulo:'Horas', guia:`Semana de ${fmtD(de)} a ${fmtD(somaDias(de, 6))}`, acoes:`${btIc('voltar', 'Semana anterior', 'semanaHoras', -7)}${bt('Esta semana', 'semanaHoras', 0)}${btIc('ir', 'Próxima semana', 'semanaHoras', 7)}${pode('hora_lancar') ? bt('Lançar horas', 'lancarHoras', {}, 'solid', 'mais') : ''}` }) +
    `<div class="n-widgets">${UI.widget({ titulo:`${fmtH(total)} na semana`, tam:'w7', corpoHtml:UI.colunas({ rotulo:'Horas por dia', pontos:dias.map(x => new Date(x + 'T12:00').toLocaleDateString('pt-BR', { weekday:'short' }).replace('.', '')), series:[{ nome:'Horas', valores:dias.map(x => +(d.horas.filter(h => h.dia === x).reduce((s, h) => s + h.minutos, 0) / 60).toFixed(1)) }], un:'h' }) })}
    ${UI.widget({ titulo:'Em que foi', tam:'w5', corpoHtml:porTipo.length ? UI.barras(porTipo.map(([t, m]) => ({ nome:nomeDom('hora', t), v:m, texto:fmtH(m) })), { rotulo:'Horas por tipo' }) : UI.vazio({ texto:'Nada lançado nesta semana.' }) })}
    ${UI.widget({ titulo:'Fila de cada pessoa', tam:'w5', corpoHtml:d.carga.length ? UI.barras(d.carga.map(c => ({ nome:c.nome, sub:quantos(c.cartoes, 'atividade', 'atividades'), v:c.previsto_min || 0, texto:c.previsto_min ? fmtH(c.previsto_min) : 'sem estimativa' })), { rotulo:'Horas previstas por pessoa', max:maior }) : UI.vazio({ texto:'Ninguém com atividade aberta.' }) })}
    ${UI.widget({ titulo:'Últimas semanas', tam:'w7', corpoHtml:UI.colunas({ rotulo:'Horas por semana', pontos:d.semanas.map(s => UI.dataCurta(s.semana)), series:[{ nome:'Horas', valores:d.semanas.map(s => +(s.minutos / 60).toFixed(1)) }], un:'h' }) })}</div>` +
    UI.secao({ titulo:'Lançamentos', corpoHtml:UI.lista(d.horas.map(h => UI.item({ iconeHtml:UI.retrato({ nome:h.quem }), titulo:h.nota || nomeDom('hora', h.tipo), detalhe:[h.quem, h.projeto, nomeDom('hora', h.tipo), UI.dataCurta(h.dia)].filter(Boolean).join(' · '), fimHtml:`<b class="num">${fmtH(h.minutos)}</b>${h.quem === S.eu.nome ? btIc('fechar', 'Apagar', 'apagarHora', h.id) : ''}` })), UI.vazio({ texto:'Nada lançado nesta semana.' })) }),
    depois:() => { if (q.has('novo')) { history.replaceState(null, '', L('horas')); lancarHoras(); } } };
};
FAZ.semanaHoras = n => { HR.ref = n ? somaDias(HR.de, n) : null; atualizar(); };
FAZ.lancarHoras = x => lancarHoras(x || {});
FAZ.apagarHora = (id, el) => fazer('hora_lancar', { id, remover:true }, { el, ok:'Lançamento apagado.' });
