/* ============================================================
   DOCUMENTOS DA CASA
   PDF em A4 com a identidade de cada empresa: proposta, termo de abertura,
   carta de resposta a exigências e recibo. Feito no navegador, sem mandar
   nada para fora. Texto corrido, preto no branco, a cor só no que orienta.
   ============================================================ */
const COR_DOC = { vitalis:{ marca:[27, 63, 168], forte:[14, 26, 58], linha:[201, 206, 214], fraco:[85, 97, 124] }, basalto:{ marca:[242, 65, 27], forte:[13, 13, 13], linha:[207, 207, 203], fraco:[94, 94, 91] } };
const imagem = src => new Promise((ok, erro) => { const i = new Image(); i.onload = () => ok(i); i.onerror = () => erro(new Error('A logo não carregou.')); i.src = src; });
/* a letra padrão do PDF não tem todos os sinais: os que faltam viram o equivalente */
const paraPdf = t => String(t ?? '').replace(/[\u2010-\u2012\u2212]/g, '-').replace(/\u2192/g, 'para').replace(/\u2265/g, '>=').replace(/\u2264/g, '<=').replace(/[\u2002-\u200b\u202f\u00a0]/g, ' ').replace(/[^\u0009\u000a\u000d\u0020-\u00ff\u2013\u2014\u2018\u2019\u201c\u201d\u2022\u2026\u20ac]/g, '');
async function novoDoc(chave, { titulo, codigo }) {
  await biblioteca('vendor/jspdf-2.5.1.umd.min.js'); const { jsPDF } = window.jspdf, d = new jsPDF({ unit:'mm', format:'a4', compress:true }), C = COR_DOC[chave], W = 210, M = 22, U = W - 2 * M, FIM = 272;
  const logoImg = await imagem(`marca/${chave}/logo.png`); let y = 0;
  d.setProperties({ title:titulo, author:MARCAS[chave].nome, creator:'Basalto Labs' });
  const cor = c => d.setTextColor(...c), letra = (tam, peso) => { d.setFont('helvetica', peso || 'normal'); d.setFontSize(tam); };
  const cabeca = () => { letra(8); cor(C.fraco); d.text(paraPdf(codigo), W - M, 14, { align:'right' }); d.text(MARCAS[chave].nome, M, 14); d.setDrawColor(...C.linha); d.setLineWidth(.2); d.line(M, 17, W - M, 17); y = 27; };
  const cabe = h => { if (y + h > FIM) { d.addPage(); cabeca(); } };
  const h1 = 13, larg = logoImg.naturalWidth / logoImg.naturalHeight * h1; d.addImage(logoImg, 'PNG', M, 18, larg, h1); letra(9); cor(C.fraco); d.text(paraPdf(codigo), W - M, 26, { align:'right' }); d.setFillColor(...C.marca); d.rect(M, 38, 16, 1.1, 'F'); y = 52;
  const eu = {
    d, C, M, U, get y() { return y; }, set y(v) { y = v; }, cabe,
    titulo(t, sub) { letra(20, 'bold'); cor(C.forte); const l = d.splitTextToSize(paraPdf(t), U); d.text(l, M, y); y += l.length * 8.2; if (sub) { letra(11); cor(C.fraco); const s = d.splitTextToSize(paraPdf(sub), U); d.text(s, M, y); y += s.length * 5; } y += 5; },
    secao(t) { cabe(22); y += 4; letra(12.5, 'bold'); cor(C.forte); d.text(paraPdf(t), M, y); y += 6.5; },
    texto(t, { fraco, tam = 10, recuo = 0, forte } = {}) { for (const par of paraPdf(t).split('\n')) { if (!par.trim()) { y += 2; continue; } letra(tam, forte ? 'bold' : 'normal'); cor(fraco ? C.fraco : [38, 38, 38]); for (const l of d.splitTextToSize(par, U - recuo)) { cabe(5); letra(tam, forte ? 'bold' : 'normal'); cor(fraco ? C.fraco : [38, 38, 38]); d.text(l, M + recuo, y); y += tam * .49; } y += 1.6; } },
    lista(l, numerada) { l.forEach((t, i) => { cabe(d.splitTextToSize(paraPdf(t), U - 6).length * 4.9 + 1); letra(10); cor([38, 38, 38]); if (numerada) d.text(`${i + 1}.`, M, y); else { d.setFillColor(...C.marca); d.circle(M + 1.2, y - 1.2, .65, 'F'); } eu.texto(t, { recuo:numerada ? 7 : 5 }); }); y += 1; },
    pares(l) { l.filter(x => x && x[1]).forEach(([k, v]) => { letra(10); const li = d.splitTextToSize(paraPdf(v), U - 46); cabe(li.length * 4.9 + 2); letra(9); cor(C.fraco); d.text(paraPdf(k), M, y); letra(10); cor([38, 38, 38]); d.text(li, M + 46, y); y += li.length * 4.9 + 1.6; }); y += 2; },
    /* linhas com o valor à direita; a última, em negrito, é o total */
    valores(l, total) { cabe(Math.min(120, l.length * 8.6 + 12)); l.forEach(([t, v]) => { letra(10); const li = d.splitTextToSize(paraPdf(t), U - 45); cabe(li.length * 4.9 + 5); letra(10); cor([38, 38, 38]); d.text(li, M, y); d.text(paraPdf(v), W - M, y, { align:'right' }); y += li.length * 4.9; d.setDrawColor(...C.linha); d.setLineWidth(.2); d.line(M, y - 1.2, W - M, y - 1.2); y += 3.6; }); if (total) { cabe(9); letra(12, 'bold'); cor(C.forte); d.text(paraPdf(total[0]), M, y + 1); d.text(paraPdf(total[1]), W - M, y + 1, { align:'right' }); y += 9; } },
    assinaturas(l) { cabe(34); y += 18; const w = (U - 10 * (l.length - 1)) / l.length; l.forEach(([nome, sub], i) => { const x = M + i * (w + 10); d.setDrawColor(...C.forte); d.setLineWidth(.25); d.line(x, y, x + w, y); letra(10, 'bold'); cor(C.forte); d.text(d.splitTextToSize(paraPdf(nome), w), x, y + 5); letra(9); cor(C.fraco); d.text(d.splitTextToSize(paraPdf(sub || ''), w), x, y + 10); }); y += 18; },
    fechar(pe) { const n = d.getNumberOfPages(); for (let i = 1; i <= n; i++) { d.setPage(i); letra(8); cor(C.fraco); d.setDrawColor(...C.linha); d.setLineWidth(.2); d.line(M, 281, W - M, 281); d.text(paraPdf(pe), M, 286); d.text(`${i} de ${n}`, W - M, 286, { align:'right' }); } return d; }
  };
  return eu;
}
const base64Do = d => d.output('datauristring').split('base64,')[1];
const parcelaTxt = p => { const n = p.nome || GATILHO[p.gatilho] || ''; return `${p.percentual}% ${n[0]?.toLowerCase() || ''}${n.slice(1)}`; };
const peDaCasa = (e = S.emp) => { const x = e.dados || {}; return [e.razao_social || e.nome, e.documento ? 'CNPJ ' + fmtDoc(e.documento) : '', x.email, MARCAS[e.chave].site].filter(Boolean).join('  ·  '); };

/* ---------- a proposta, na ordem que o cliente já conhece ---------- */
async function pdfProposta(p) {
  const q = p.proposta, c = q.conteudo, e = S.emp, x = e.dados || {}, rev = q.revisao ? ` rev. ${String(q.revisao).padStart(2, '0')}` : '', D = await novoDoc(e.chave, { titulo:`Proposta ${q.numero}${rev}`, codigo:`Proposta ${q.numero}${rev}` }), casa = MARCAS[e.chave].nome;
  D.titulo(p.oportunidade.titulo, `Proposta para ${p.cliente.nome}, ${fmtD(new Date().toISOString().slice(0, 10))}`);
  D.pares([['Contratante', [p.cliente.razao_social, fmtDoc(p.cliente.documento)].filter(Boolean).join(', ')], ['Aos cuidados de', p.contato ? [p.contato.nome, p.contato.funcao].filter(Boolean).join(', ') : ''], ['Contratada', [e.razao_social || e.nome, e.documento && fmtDoc(e.documento), e.emite_por && `que atua como ${casa}`].filter(Boolean).join(', ')], [e.chave === 'vitalis' ? 'Empreendimento' : 'Unidade', p.estabelecimento ? [p.estabelecimento.nome, p.estabelecimento.endereco, p.estabelecimento.municipio && `${p.estabelecimento.municipio}/${p.estabelecimento.uf}`, p.estabelecimento.area_m2 && `${p.estabelecimento.area_m2} m²`].filter(Boolean).join(', ') : ''], ['Órgão', p.orgao || ''], [e.chave === 'vitalis' ? 'Responsável técnica' : 'Responsável', x.responsavel || '']]);
  let n = 1; const S1 = t => D.secao(`${n++}. ${t}`), sim = l => (l || []).length;
  S1('Objeto da proposta'); D.texto(c.objeto || p.oportunidade.titulo);
  if (sim(c.escopo)) { S1('Escopo dos serviços'); c.escopo.forEach(s => { D.cabe(14); D.texto(s.titulo, { forte:true }); D.texto(s.texto); }); }
  if (sim(c.responsabilidades)) { S1('Responsabilidades da contratante'); D.lista(c.responsabilidades); }
  S1('Prazo'); D.texto(`${q.prazo_dias} dias ${q.prazo_tipo === 'uteis' ? 'úteis' : 'corridos'}, contados a partir do aceite, do pagamento da primeira parcela e do recebimento ${e.chave === 'vitalis' ? 'da documentação completa' : 'dos acessos e conteúdos necessários'}.`);
  const serv = p.itens.filter(i => i.tipo !== 'opcional'), opc = p.itens.filter(i => i.tipo === 'opcional'); D.cabe(Math.min(130, serv.length * 8.6 + 32)); S1('Investimento');
  D.valores(serv.map(i => [i.descricao + (i.tipo === 'abatimento' ? ' (abatimento)' : ''), (i.tipo === 'abatimento' ? '- ' : '') + fmtRS(Math.abs(i.valor))]), ['Total', fmtRS(q.total)]);
  if (opc.length) { D.texto('Opcionais, contratados à parte:', { forte:true }); D.valores(opc.map(i => [i.descricao, fmtRS(i.valor)])); }
  if (sim(q.condicoes?.parcelas)) { D.texto('Forma de pagamento:', { forte:true }); D.lista(q.condicoes.parcelas.map(k => `${parcelaTxt(k)}, ${fmtRS(q.total * k.percentual / 100)}`)); }
  if (x.pix) D.texto(`Pagamento por Pix, chave ${x.pix}.`, { fraco:true });
  if (sim(c.nao_incluidos)) { S1('Serviços não incluídos'); D.lista(c.nao_incluidos); }
  if (sim(c.condicoes_gerais)) { S1('Condições gerais'); D.lista(c.condicoes_gerais); }
  S1('Validade e aceite'); D.texto(`Esta proposta vale até ${fmtD(q.valida_ate)}. O aceite pode ser feito pelo link enviado, com nome e documento de quem aceita, ou pela assinatura abaixo.`);
  D.assinaturas([[p.cliente.razao_social || p.cliente.nome, 'Contratante'], [x.responsavel || casa, casa]]);
  return D.fechar(peDaCasa());
}

/* ---------- a carta de resposta, item por item, na ordem do parecer ---------- */
async function pdfCarta(d, parecer) {
  const p = d.processo, D = await novoDoc(S.emp.chave, { titulo:`Resposta ao parecer ${parecer.numero || ''}`, codigo:[p.projeto, p.protocolo && 'Processo ' + p.protocolo].filter(Boolean).join('  ·  ') });
  D.titulo(`Resposta ao parecer ${parecer.numero || ''}`.trim(), d.orgao.nome);
  D.pares([['Processo', p.protocolo], ['Interessado', p.cliente], ['Estabelecimento', d.estabelecimento ? [d.estabelecimento.nome, d.estabelecimento.endereco, d.estabelecimento.municipio].filter(Boolean).join(', ') : ''], ['Assunto', p.assunto], ['Parecer de', fmtD(parecer.emitido_em)]]);
  D.texto('Em atenção ao parecer citado, apresentamos abaixo a resposta a cada item, na mesma ordem.');
  parecer.exigencias.forEach(x => { D.cabe(26); D.y += 2; D.texto(`Item ${x.item}. ${x.texto}`, { forte:true }); D.texto(`Resposta: ${x.resposta || '(sem resposta registrada)'}`); D.pares([['Onde ver', x.prancha], ['Referência', x.norma_texto || x.norma]]); });
  D.assinaturas([[S.emp.dados?.responsavel || MARCAS[S.emp.chave].nome, 'Responsável técnica']]);
  return D.fechar(peDaCasa());
}

/* ---------- o termo de abertura, versão do cliente ---------- */
async function pdfTermo(d) {
  const p = d.projeto, t = p.tap || {}, D = await novoDoc(S.emp.chave, { titulo:`Termo de abertura ${p.codigo}`, codigo:p.codigo });
  D.titulo(p.nome, 'Termo de abertura do projeto');
  D.pares([['Cliente', [d.cliente.razao_social || d.cliente.nome, fmtDoc(d.cliente.documento)].filter(Boolean).join(', ')], ['Órgão', d.orgao?.nome], ['Serviços', (p.servicos || []).map(s => nomeDom('servico', s)).join(', ')], ['Responsável', p.responsavel_nome], ['Aberto em', fmtD(p.criado_em)], ['Prazo', p.prazo_contratual ? fmtD(p.prazo_contratual) : `${p.prazo_dias || ''} dias, a contar das condições de início`]]);
  D.secao('O que será feito'); D.texto(t.objeto || p.nome); if (t.justificativa && t.justificativa !== t.objeto) { D.secao('Por quê'); D.texto(t.justificativa); } if (t.entrega) { D.secao('O que será entregue'); D.texto(t.entrega); }
  if (p.escopo) { D.secao('Escopo'); D.texto(p.escopo); } if (t.fora_do_escopo?.length) { D.secao('Fora do escopo'); D.lista(t.fora_do_escopo); }
  if (d.condicoes?.length) { D.secao('Condições de início'); D.lista(d.condicoes.map(c => `${c.nome}: ${c.cumprida_em ? 'cumprida em ' + fmtD(c.cumprida_em) : 'pendente'}`)); }
  if (d.requisitos?.length) { D.secao(S.emp.chave === 'vitalis' ? 'Documentos' : 'Acessos e conteúdos'); D.lista(d.requisitos.map(r => `${r.nome}: ${nomeEst('requisito', r.estado).toLowerCase()}`)); }
  if (t.limitacoes) { D.secao('Limitações'); D.texto(t.limitacoes); } if (t.observacoes) { D.secao('Observações'); D.texto(t.observacoes); }
  if (d.contatos?.length) { D.secao('Contatos'); D.lista(d.contatos.map(c => [c.nome, c.funcao, fmtFone(c.telefone), c.email].filter(Boolean).join(', '))); }
  return D.fechar(peDaCasa());
}

/* ---------- o recibo ---------- */
async function pdfRecibo(l) {
  const D = await novoDoc(S.emp.chave, { titulo:'Recibo', codigo:l.projeto || '' });
  D.titulo('Recibo', fmtRS(l.valor)); D.texto(`Recebemos de ${l.cliente || 'cliente'} a quantia de ${fmtRS(l.valor)}, referente a ${l.descricao}${l.projeto_nome ? ` (${l.projeto_nome})` : ''}, paga em ${fmtD(l.pago_em)}.`); D.texto('Este recibo não substitui a nota fiscal de serviço.', { fraco:true });
  D.assinaturas([[S.emp.razao_social || MARCAS[S.emp.chave].nome, S.emp.documento ? 'CNPJ ' + fmtDoc(S.emp.documento) : '']]); return D.fechar(peDaCasa());
}

/* ---------- o demonstrativo de pagamento ---------- */
const NOME_BASE = { prolabore:'Pró-labore', clt:'Salário', aprendiz:'Salário', estagio:'Bolsa de estágio', autonomo:'Serviços prestados', pj:'Serviços, contra nota fiscal' }, NOME_FOLHA = { mensal:'Mensal', decimo:'13º salário', ferias:'Férias', rescisao:'Rescisão' };
const mesFolha = v => { const t = new Date(v.slice(0, 7) + '-15T12:00:00').toLocaleDateString('pt-BR', { month:'long', year:'numeric' }); return t[0].toUpperCase() + t.slice(1); };
/* as linhas de um pagamento, na ordem do papel: o que soma, depois o que desconta */
const linhasPagamento = i => i.origem === 'contadora' ? [[i.tipo === 'mensal' ? NOME_BASE[i.vinculo] : NOME_FOLHA[i.tipo], +i.bruto], ['INSS', -i.inss], ['Imposto de renda', -i.irrf], ['Outros descontos', -i.outros]].filter(x => x[1])
  : [[NOME_BASE[i.vinculo], +i.base], ...i.extras.filter(x => x.tipo === 'provento').map(x => [x.nome, +x.valor]), ['INSS', -i.inss], ['Imposto de renda', -i.irrf], ...i.extras.filter(x => x.tipo === 'desconto').map(x => [x.nome, -x.valor])].filter(x => x[1]);
async function pdfDemonstrativo(i) {
  const e = S.sessao.empresas.find(x => x.chave === i.empresa) || S.sessao.empresas.map(x => x.emite_por === i.empresa && { ...x, chave:i.empresa, nome:MARCAS[i.empresa].nome, dados:{} }).find(Boolean) || { chave:i.empresa, nome:MARCAS[i.empresa].nome }, D = await novoDoc(i.empresa, { titulo:`Demonstrativo ${mesFolha(i.competencia)}`, codigo:`${NOME_FOLHA[i.tipo]} ${i.competencia.slice(5, 7)}/${i.competencia.slice(0, 4)}` });
  D.titulo('Demonstrativo de pagamento', `${mesFolha(i.competencia)}${i.tipo === 'mensal' ? '' : ', ' + NOME_FOLHA[i.tipo].toLowerCase()}`);
  D.pares([['Nome', i.nome], ['CPF', fmtDoc(i.documento)], ['Empresa da pessoa', [i.razao_social, fmtDoc(i.documento_pj)].filter(Boolean).join(', ')], ['Função', i.cargo], ['Vínculo', i.vinculo_nome], ['Quem paga', [e.razao_social || e.nome, e.documento && 'CNPJ ' + fmtDoc(e.documento)].filter(Boolean).join(', ')], ['Pagamento', i.pago_em ? 'pago em ' + fmtD(i.pago_em) : 'até ' + fmtD(i.pagar_em)]]);
  D.valores(linhasPagamento(i).map(([n, v]) => [n, v < 0 ? '- ' + fmtRS(-v) : fmtRS(v)]), ['Líquido', fmtRS(i.liquido)]);
  if (+i.fgts) D.texto(`FGTS do mês, depositado pela empresa e fora do líquido: ${fmtRS(i.fgts)}.`, { fraco:true });
  if (i.detalhe?.irrf) D.texto(`Base do imposto de renda: ${fmtRS(i.detalhe.irrf.base)}.${+i.detalhe.irrf.reducao ? ` Redução da Lei 15.270/2025: ${fmtRS(i.detalhe.irrf.reducao)}.` : ''}`, { fraco:true });
  if (i.nota) D.texto(i.nota); return D.fechar(peDaCasa(e));
}
FAZ.pdfPagamento = (i, el) => NRO.ocupado(el, async () => { try { abrirPdf(base64Do(await pdfDemonstrativo(i)), `demonstrativo_${i.competencia.slice(0, 7)}_${i.nome.toLowerCase().normalize('NFD').replace(/[^a-z]+/g, '-')}.pdf`); } catch (e) { console.error(e); NRO.recado(e.message, { erro:true }); } });
