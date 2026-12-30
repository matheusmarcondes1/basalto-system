/* ============================================================
   APOIO
   Pequenas peças que toda tela usa: estado, nomes, dinheiro, datas,
   ligações e o clique por nome (data-faz), que dispensa script no HTML e
   deixa a política de segurança da página fechada.
   ============================================================ */
const $ = s => document.querySelector(s), esc = UI.esc, ic = UI.ic;
const S = { sessao:null, emp:null, eu:null, tela:null, contagens:{} };
const TELAS = {}, FAZ = {};

/* ---------- ambiente e permissão ---------- */
const pode = acao => !!S.emp?.acoes?.includes(acao);
const veDinheiro = () => S.emp?.papeis.some(p => ['socia', 'financeiro'].includes(p));
const papelE = (...l) => !!S.emp?.papeis.some(p => l.includes(p));
const vitalis = () => S.emp?.chave === 'vitalis';
/* quem contrata, paga e emite nota é a pessoa jurídica; a marca pode ser de outra (hoje a Basalto é da Vitalis) */
const emissoraDe = e => e.emite_por || e.chave, umaCasa = () => new Set(S.sessao.empresas.map(emissoraDe)).size < 2;
const L = c => `#/${S.emp.chave}/${c || ''}`.replace(/\/$/, '');
const dom = tipo => S.emp?.dominios?.[tipo] || [];
const nomeDom = (tipo, chave) => dom(tipo).find(d => d.chave === chave)?.nome || (chave ? String(chave).replace(/_/g, ' ') : '');
const opDom = (tipo, vazio) => [...(vazio != null ? [['', vazio]] : []), ...dom(tipo).map(d => [d.chave, d.nome])];
const opPessoas = vazio => [...(vazio != null ? [['', vazio]] : []), ...(S.emp?.pessoas || []).map(p => [p.registro, p.nome])];
const opOrgaos = vazio => [...(vazio != null ? [['', vazio]] : []), ...(S.emp?.orgaos || []).map(o => [o.id, o.nome + (o.impedimento ? ' (impedimento)' : '')])];
const opTipologias = vazio => [...(vazio != null ? [['', vazio]] : []), ...(S.emp?.tipologias || []).map(t => [t.chave, t.nome])];
const nomePessoa = r => (S.emp?.pessoas || []).find(p => p.registro === r)?.nome || '';
const nomeTipologia = c => (S.emp?.tipologias || []).find(t => t.chave === c)?.nome || '';

/* ---------- valores ---------- */
const fmtRS = v => v == null ? '' : Number(v).toLocaleString('pt-BR', { style:'currency', currency:'BRL' });
const fmtRSc = v => v == null ? '' : Number(v).toLocaleString('pt-BR', { style:'currency', currency:'BRL', maximumFractionDigits:Number(v) % 1 ? 2 : 0 });
const fmtH = min => { min = Math.round(min || 0); const h = Math.floor(min / 60), m = min % 60; return h && m ? `${h} h ${m}` : h ? `${h} h` : `${m} min`; };
const fmtPct = v => `${Math.round(v * 100)}%`;
const hojeISO = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const somaDias = (iso, n) => { const d = new Date(iso + 'T12:00:00'); d.setDate(d.getDate() + n); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const fmtD = v => { if (!v) return ''; const d = new Date(/^\d{4}-\d\d-\d\d$/.test(v) ? v + 'T12:00:00' : v); return isNaN(d) ? '' : d.toLocaleDateString('pt-BR'); };
const diasAte = v => Math.round((new Date(v.slice(0, 10) + 'T12:00:00') - new Date(hojeISO() + 'T12:00:00')) / 864e5);
const nDias = n => n === 1 ? '1 dia' : `${n} dias`;
const minDe = h => h ? +h.slice(0, 2) * 60 + +h.slice(3, 5) : null;
const lista = v => Array.isArray(v) ? v : v ? [v] : [];
const quantos = (n, um, varios) => `${n} ${n === 1 ? um : varios}`;
const soDigitos = v => String(v || '').replace(/\D/g, '');
const fmtDoc = v => { v = soDigitos(v); return v.length === 14 ? v.replace(/(\d\d)(\d{3})(\d{3})(\d{4})(\d\d)/, '$1.$2.$3/$4-$5') : v.length === 11 ? v.replace(/(\d{3})(\d{3})(\d{3})(\d\d)/, '$1.$2.$3-$4') : v; };
const fmtFone = v => { v = soDigitos(v).replace(/^55(?=\d{10,11}$)/, ''); return v.length >= 10 ? v.replace(/(\d\d)(\d{4,5})(\d{4})/, '($1) $2-$3') : v; };
/* endereço de fora só abre se for http(s): texto digitado não vira script */
const seguro = u => /^https?:\/\//i.test(String(u || '').trim()) ? String(u).trim() : null;
const linkFora = (u, texto) => { const s = seguro(u); return s ? `<a href="${esc(s)}" target="_blank" rel="noopener noreferrer">${esc(texto || s.replace(/^https?:\/\//, ''))}</a>` : ''; };

/* ---------- prazos e estados ---------- */
/* um prazo em palavras, com o tom: vermelho venceu, âmbar é hoje ou amanhã */
function prazoHtml(v, feito) {
  if (!v) return ''; const n = diasAte(v), txt = n < -1 ? `há ${nDias(-n)}` : n === -1 ? 'ontem' : n === 0 ? 'hoje' : n === 1 ? 'amanhã' : UI.dataCurta(v.slice(0, 10));
  return feito || n > 1 ? `<span class="fraco">${esc(txt)}</span>` : UI.estado(n < 0 ? 'vencido' : 'espera', txt);
}
const ESTADOS = {
  situacao:{ em_andamento:['andamento2', 'Em andamento'], aguarda_cliente:['espera', 'Aguarda cliente'], aguarda_orgao:['espera', 'Aguarda órgão'], aguarda_terceiro:['espera', 'Aguarda terceiro'], aguarda_parceiro:['espera', 'Aguarda parceiro'], paralisado:['cancelado', 'Paralisado'], concluido:['aprovado', 'Concluído'], cancelado:['cancelado', 'Cancelado'] },
  proposta:{ rascunho:['rascunho', 'Rascunho'], em_revisao:['andamento1', 'Em revisão'], aprovada:['andamento2', 'Aprovada, falta enviar'], enviada:['espera', 'Enviada'], vista:['espera', 'Vista pelo cliente'], aceita:['aprovado', 'Aceita'], recusada:['recusado', 'Recusada'], expirada:['vencido', 'Venceu'], substituida:['cancelado', 'Substituída'] },
  impedimento:{ nao_avaliado:['rascunho', 'Não avaliado'], sem_impedimento:['aprovado', 'Sem impedimento'], impedida:['recusado', 'Impedida'], liberada_por_escrito:['aprovado', 'Liberada por escrito'] },
  processo:{ preparacao:['rascunho', 'Em preparação'], protocolado:['espera', 'Protocolado'], em_analise:['espera', 'Em análise'], com_exigencia:['recusado', 'Com exigência'], aprovado:['aprovado', 'Aprovado'], indeferido:['recusado', 'Indeferido'], arquivado:['cancelado', 'Arquivado'] },
  parecer:{ aprovado:['aprovado', 'Aprovado'], aprovado_condicionado:['espera', 'Aprovado com condição'], indeferido:['recusado', 'Indeferido'], exigencia:['recusado', 'Exigência'] },
  exigencia:{ aberta:['aberto', 'Aberta'], em_correcao:['andamento1', 'Em correção'], em_conferencia:['andamento3', 'Em conferência'], atendida:['aprovado', 'Atendida'], aceita_pelo_orgao:['aprovado', 'Aceita pelo órgão'] },
  atividade:{ backlog:['rascunho', 'Para depois'], a_fazer:['aberto', 'A fazer'], em_andamento:['andamento2', 'Em andamento'], em_revisao:['andamento3', 'Em revisão'], concluida:['aprovado', 'Concluída'] },
  requisito:{ falta:['aberto', 'Falta'], recebido:['andamento2', 'Recebido'], ilegivel:['recusado', 'Ilegível'], vencido:['vencido', 'Vencido'], aceito:['aprovado', 'Aceito'], dispensado:['cancelado', 'Dispensado'] },
  prancha:{ planejada:['rascunho', 'Planejada'], desenho:['andamento1', 'Em desenho'], conferencia:['andamento3', 'Em conferência'], pronta:['aprovado', 'Pronta'], protocolada:['aprovado', 'Protocolada'] },
  documento:{ recebido:['andamento1', 'Recebido'], trabalho:['andamento1', 'Em trabalho'], conferencia:['espera', 'Em conferência'], liberado:['aprovado', 'Liberado'], protocolado:['aprovado', 'Protocolado'], carimbado:['aprovado', 'Carimbado'], substituido:['cancelado', 'Substituído'] },
  versao:{ planejada:['rascunho', 'Planejada'], em_construcao:['andamento1', 'Em construção'], em_homologacao:['espera', 'Com o cliente'], aprovada:['andamento3', 'Homologada'], publicada:['aprovado', 'No ar'], revertida:['cancelado', 'Revertida'] },
  ciclo:{ planejado:['rascunho', 'Planejado'], ativo:['andamento2', 'Em curso'], encerrado:['aprovado', 'Encerrado'] },
  chamado:{ novo:['aberto', 'Novo'], em_andamento:['andamento2', 'Em andamento'], aguarda_cliente:['espera', 'Aguarda cliente'], resolvido:['aprovado', 'Resolvido'], fechado:['cancelado', 'Fechado'] },
  lancamento:{ previsto:['rascunho', 'Aguarda marco'], a_vencer:['espera', 'A vencer'], vencido:['vencido', 'Vencido'], pago:['aprovado', 'Pago'], cancelado:['cancelado', 'Cancelado'], estornado:['cancelado', 'Estornado'] },
  extrato:{ pendente:['espera', 'Por conferir'], conferida:['aprovado', 'Conferida'], fora:['cancelado', 'De fora'] },
  nota:{ rascunho:['rascunho', 'Para aprovar'], aprovada:['andamento2', 'Aprovada, falta emitir'], emitida:['aprovado', 'Emitida'], rejeitada:['recusado', 'Rejeitada'], cancelada:['cancelado', 'Cancelada'], substituida:['cancelado', 'Substituída'] },
  colaborador:{ ativo:['aprovado', 'Ativo'], afastado:['espera', 'Afastado'], desligado:['cancelado', 'Saiu'] },
  ausencia:{ pedida:['espera', 'Espera resposta'], aprovada:['aprovado', 'Aprovada'], recusada:['recusado', 'Recusada'], cancelada:['cancelado', 'Cancelada'] },
  carga:{ aberta:['andamento2', 'Aberta'], encerrada:['aprovado', 'Encerrada'], descartada:['cancelado', 'Descartada'] },
  linha_carga:{ nova:['rascunho', 'Por conferir'], pronta:['andamento2', 'Pronta'], igual:['aprovado', 'Já existe'], pendente:['espera', 'Precisa de você'], fora:['cancelado', 'De fora'], trazida:['aprovado', 'Trazida'] },
  folha:{ aberta:['andamento2', 'Aberta'], fechada:['aprovado', 'Fechada'] },
  parceria:{ convidado:['espera', 'Convidado'], em_andamento:['andamento2', 'Em andamento'], entregue:['aprovado', 'Entregue'], encerrado:['cancelado', 'Encerrado'] },
  mensagem:{ rascunho:['rascunho', 'Rascunho'], aguarda_aprovacao:['espera', 'Espera a sua aprovação'], aprovada:['andamento2', 'Aprovada'], enviada:['aprovado', 'Enviada'], falhou:['recusado', 'Falhou'], cancelada:['cancelado', 'Cancelada'], registrada:['aprovado', 'Registrada'] },
  aditivo:{ proposto:['espera', 'Proposto'], aceito:['aprovado', 'Aceito'], recusado:['recusado', 'Recusado'] },
  resposta:{ nao_conferi:['aberto', 'Falta conferir'], atende:['aprovado', 'Atende'], nao_atende:['recusado', 'Não atende'], nao_se_aplica:['cancelado', 'Não se aplica'] },
  severidade:{ critica:['vencido', 'Crítica'], alta:['espera', 'Alta'], media:['aberto', 'Média'], baixa:['rascunho', 'Baixa'] }
};
const est = (tipo, chave, extra) => { const [i, t] = ESTADOS[tipo]?.[chave] || ['aberto', String(chave || '').replace(/_/g, ' ')]; return UI.estado(i, extra ? `${t} ${extra}` : t); };
const nomeEst = (tipo, chave) => ESTADOS[tipo]?.[chave]?.[1] || chave;
const opEst = (tipo, ...so) => Object.entries(ESTADOS[tipo]).filter(([k]) => !so.length || so.includes(k)).map(([k, v]) => [k, v[1]]);
const situacaoLanc = l => l.situacao === 'a_vencer' && l.vence_em && l.vence_em < hojeISO() ? 'vencido' : l.situacao;
const GATILHO = { aceite:'no aceite', protocolo:'no protocolo', entrega:'na entrega', homologacao:'na homologação', publicacao:'na publicação', aprovacao:'na aprovação', data:'em data marcada', recebimento_cliente:'quando o cliente pagar' };
const REGRA = { por_prancha:'Por prancha', percentual:'Percentual', fechado:'Valor fechado', por_hora:'Por hora' };
const tag = (t, tom) => `<span class="n-tag${tom ? ' tom-' + tom : ''}">${esc(t)}</span>`;

/* ---------- o clique por nome ----------
   <button data-faz="nome" data-x='{"id":1}'> chama FAZ.nome(dados, el, evento). */
const attrFaz = (faz, x) => ` data-faz="${esc(faz)}"${x === undefined ? '' : ` data-x="${esc(JSON.stringify(x))}"`}`;
const bt = (texto, faz, x, classe = 'ghost', icone) => `<button type="button" class="btn ${classe}"${attrFaz(faz, x)}>${icone ? ic(icone) : ''}${esc(texto)}</button>`;
const btIc = (icone, rotulo, faz, x) => `<button type="button" class="n-bic"${attrFaz(faz, x)} aria-label="${esc(rotulo)}" data-dica="${esc(rotulo)}">${ic(icone)}</button>`;
/* daqui para cima, a lista e o detalhe cabem lado a lado */
const LARGA = matchMedia('(min-width:1081px)');
const lk = (texto, href, classe = 'ghost', icone) => `<a class="btn ${classe}" href="${esc(href)}">${icone ? ic(icone) : ''}${esc(texto)}</a>`;
/* um item de lista que se clica sem mudar de endereço */
const itemFaz = (faz, x, o) => UI.item({ ...o, onclick:'§' }).replace(/ onclick="§"/, attrFaz(faz, x));
/* a tabela da biblioteca, com o valor da coluna saindo da própria chave quando não se diz outro */
const tabela = o => { const v = c => ({ ...c, valor:c.valor || (l => l[c.chave]) }); return UI.tabela({ ...o, colunas:o.colunas.map(v), filtros:(o.filtros || []).map(v), csv:o.csv ? o.csv + '.csv' : undefined }); };
/* recorte: escolha entre poucas vistas da mesma lista */
const recorte = (l, atual, faz, rotulo) => `<div class="n-recorte" role="group" aria-label="${esc(rotulo || 'Mostrar')}">${l.map(([v, t]) => `<button type="button" aria-pressed="${v === atual}"${attrFaz(faz, v)}>${esc(t)}</button>`).join('')}</div>`;
/* seções de uma tela, com endereço */
const abas = (l, atual, rotulo) => UI.secoes(l.filter(Boolean).map(([k, t, h, n]) => [k, t, L(h), n]), atual, rotulo);

document.addEventListener('click', e => {
  const el = e.target.closest?.('[data-faz]'); if (!el) return;
  if (el.tagName === 'A' && (e.metaKey || e.ctrlKey || e.shiftKey)) return;
  if (el.matches('input,select,textarea')) return;
  const f = FAZ[el.dataset.faz]; if (!f) return console.error('sem ação: ' + el.dataset.faz);
  if (el.tagName === 'A' || el.type === 'submit') e.preventDefault();
  if (el.getAttribute('aria-busy') === 'true') return;
  f(el.dataset.x === undefined ? undefined : JSON.parse(el.dataset.x), el, e);
});
document.addEventListener('change', e => { const el = e.target.closest?.('[data-muda]'); if (el) FAZ[el.dataset.muda]?.(el.dataset.x === undefined ? undefined : JSON.parse(el.dataset.x), el, e); });

/* ---------- textos ---------- */
const paragrafos = t => String(t || '').split(/\n{2,}/).map(p => `<p>${esc(p).replace(/\n/g, '<br>')}</p>`).join('');
async function copiar(texto, aviso) {
  try { await navigator.clipboard.writeText(texto); NRO.recado(aviso || 'Copiado.'); return true; }
  catch (e) { NRO.janela(`<h3>Copie o texto</h3><div class="fld"><textarea rows="8" readonly>${esc(texto)}</textarea></div><div class="n-acoes"><button type="button" class="btn" data-fecha="">Fechar</button></div>`); return false; }
}
const fechaFolha = () => document.querySelectorAll('dialog[open]:not(#paleta)').forEach(d => d.close());
FAZ.copiar = t => copiar(t);
FAZ.pular = () => $('#main').focus();
FAZ.recarregar = () => atualizar();
