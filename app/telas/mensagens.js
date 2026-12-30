/* ============================================================
   MENSAGENS
   A automação escreve, a pessoa lê e decide. O sistema não envia nada
   sozinho: aprovar manda o e-mail ao cliente, do endereço de clientes da
   empresa, ou abre o WhatsApp com o texto pronto.
   ============================================================ */
const ESPERA_MSG = ['aguarda_aprovacao', 'rascunho', 'aprovada'];
TELAS.mensagens = async ([id], q) => {
  const d = S.msgs = await api('mensagens'), esp = d.mensagens.filter(m => ESPERA_MSG.includes(m.estado)), hist = d.mensagens.filter(m => !esp.includes(m)), vh = q.get('ver') === 'historico' || (id && hist.some(m => m.id === id)), l = vh ? hist : esp, m = l.find(x => x.id === id) || (matchMedia('(min-width:901px)').matches ? l[0] : null);
  const cab = UI.cab({ titulo:'Mensagens', acoes:pode('mensagem_preparar') ? bt('Escrever', 'escreverMsg', undefined, 'solid', 'mais') : '' }) + abas([['esperando', 'Esperando você', 'mensagens', esp.length], ['historico', 'Histórico', 'mensagens?ver=historico', hist.length]], vh ? 'historico' : 'esperando', 'Mensagens');
  if (!l.length) return { titulo:'Mensagens', html:cab + UI.secao({ corpoHtml:UI.vazio({ texto:vh ? 'Nada enviado ou recebido ainda.' : 'Nenhuma mensagem esperando a sua leitura.' }) }) };
  return { titulo:'Mensagens', html:cab + `<div class="n-duas${id ? ' aberto' : ''}"><div class="n-duas-lista">${UI.secao({ corpoHtml:UI.lista(l.map(x => UI.item({ href:L(`mensagens/${x.id}${vh ? '?ver=historico' : ''}`), iconeHtml:UI.quadro(x.canal === 'email' ? 'email' : 'conversa', { tom:x.direcao === 'entrada' ? 'ok' : '' }), titulo:x.cliente || x.contato || x.para || 'Sem destino', detalhe:(x.direcao === 'entrada' ? 'Recebida: ' : '') + (x.assunto || x.corpo).replace(/\s+/g, ' ').slice(0, 90), atual:m?.id === x.id, fimHtml:`<span class="fraco">${UI.quando(x.ocorreu_em || x.criado_em)}</span>` }))) })}</div><div class="n-duas-detalhe">${id && !LARGA.matches ? `<a class="n-voltar" href="${L('mensagens' + (vh ? '?ver=historico' : ''))}">${ic('voltar', 'p')}Todas as mensagens</a>` : ''}${m ? msgHtml(m) : ''}</div></div>` };
};
function msgHtml(m) {
  const esp = ESPERA_MSG.includes(m.estado), ref = m.projeto ? `<a href="${L('projetos/' + m.projeto)}">${esc(m.projeto)}</a>` : m.oportunidade ? `<a href="${L('comercial/' + m.oportunidade)}">${esc(m.oportunidade)}</a>` : '';
  return UI.secao({ titulo:m.cliente || m.contato || 'Mensagem', acaoHtml:est('mensagem', m.estado), corpoHtml:(esp && m.falha ? UI.nota('erro', `<b>Não saiu.</b> ${esc(m.falha)}`) : '') + UI.pares([['De', esc(m.de || '')], ['Para', esc(m.canal === 'whatsapp' ? fmtFone(m.para) : m.para || '')], ['Contato', esc(m.contato || '')], ['Sobre', ref], ['Escrita por', esc(m.automacao_nome ? `automação ${m.automacao}, ${m.automacao_nome}` : m.quem || '')], ['Aprovada por', esc(m.aprovada_por || '')], ['Assunto', esc(m.assunto || '')]]) + `<div class="recado-corpo" style="margin-top:16px">${esc(m.corpo)}</div>${esp ? `<div class="n-acoes" style="margin-top:16px">${botaoAprovar(m)}${pode('mensagem_salvar') ? bt('Editar', 'editarMsg', m) : ''}${pode('mensagem_decidir') ? (m.de && m.falha ? bt('Abrir no meu e-mail', 'aprovarMsg', m, 'ghost') : '') + bt('Não enviar', 'cancelarMsg', m, 'ghost') : ''}</div><p class="n-ajuda" style="margin-top:10px">${m.de ? `O sistema não envia sozinho. Aprovar manda agora, de ${esc(m.de)}, e a resposta do cliente chega lá.` : 'O sistema não envia sozinho. Aprovar registra a decisão e abre o aplicativo com o texto pronto.'}</p>` : `<div class="n-acoes" style="margin-top:16px">${bt('Copiar', 'copiar', m.corpo)}</div>`}` });
}
const abrirCanal = m => { const a = document.createElement('a'); a.href = m.canal === 'email' ? `mailto:${encodeURIComponent(m.para || '')}?subject=${encodeURIComponent(m.assunto || '')}&body=${encodeURIComponent(m.corpo)}` : `https://wa.me/${soDigitos(m.para)}?text=${encodeURIComponent(m.corpo)}`; a.target = '_blank'; a.rel = 'noopener'; document.body.append(a); a.click(); a.remove(); };
const botaoAprovar = m => !pode('mensagem_decidir') ? '' : m.de && pode('mensagem_enviar') ? bt('Aprovar e enviar', 'enviarMsg', m, 'confirma') : bt(m.canal === 'email' ? 'Aprovar e abrir o e-mail' : 'Aprovar e abrir o WhatsApp', 'aprovarMsg', m, 'confirma');
/* e-mail ao cliente sai do Panorama. Se não sair, a mensagem volta para cá com o motivo, e a pessoa pode mandar pelo e-mail dela */
FAZ.enviarMsg = async (m, el) => {
  if (!m.para || !m.assunto) return NRO.recado(m.para ? 'Escreva o assunto em Editar.' : 'Falta o e-mail de quem recebe. Escreva em Editar.', { erro:true });
  if (!await NRO.perguntar({ titulo:'Enviar agora?', texto:`Sai de ${m.de} para ${m.para}. Depois de enviado, não volta.`, botao:'Enviar' })) return;
  await NRO.ocupado(el, async () => {
    try { const r = await acesso('enviar_mensagem', { id:m.id }); NRO.recado(r.motivo === 'demo' ? 'Na demonstração nada sai por e-mail. Aqui ela ficou como enviada.' : `Enviada de ${r.de}.`); }
    catch (e) { if (e.status === 'sem_envio') return NRO.folha({ titulo:'O envio ainda não está ligado', subtitulo:'Mande pelo seu e-mail por enquanto. A mensagem fica registrada aqui.', peHtml:`<button type="button" class="btn" data-fecha="">Fechar</button>${bt('Abrir no meu e-mail', 'aprovarMsg', m, 'solid')}` }); NRO.recado(e.message, { erro:true }); }
    await atualizar();
  });
};
/* registra primeiro: se o banco recusar, nada abre */
FAZ.aprovarMsg = (m, el) => fazer('mensagem_decidir', { id:m.id, ato:'enviada' }, { el, ok:'Registrada como enviada. Confira no aplicativo.', depois:() => abrirCanal(m) });
FAZ.cancelarMsg = (m, el) => fazer('mensagem_decidir', { id:m.id, ato:'cancelar' }, { el, ok:'Não será enviada.' });
FAZ.editarMsg = m => folhaDe({ titulo:'Editar a mensagem', larga:true, valores:m, campos:[{ id:'canal', nome:'Canal', tipo:'escolha', opcoes:[['whatsapp', 'WhatsApp'], ['email', 'E-mail']] }, { id:'para', nome:'Para' }, { id:'assunto', nome:'Assunto', opcional:true, se:v => v.canal === 'email' }, { id:'corpo', nome:'Texto', tipo:'area', linhas:10 }], acao:'mensagem_salvar', fixos:{ id:m.id }, ok:'Mensagem salva.' });
/* escrever do zero ou a partir de um modelo da casa */
async function escrever(fixo = {}) {
  const [ms, cs] = await Promise.all([S.msgs ? S.msgs.modelos : api('mensagens').then(r => r.modelos), fixo.cliente_id ? [] : api('clientes').then(r => r.clientes)]);
  folhaDe({ titulo:'Escrever ao cliente', subtitulo:'Fica em Mensagens esperando a sua leitura.', larga:true, valores:{ canal:'whatsapp' }, campos:[fixo.cliente_id ? null : { id:'cliente_id', nome:'Cliente', tipo:'escolha', opcoes:cs.map(c => [c.id, c.nome]) }, { id:'modelo', nome:'Modelo', tipo:'escolha', opcoes:[['', 'Escrever do zero'], ...ms.map(m => [m.chave, m.nome])], ajuda:'O texto do modelo entra com o nome do contato.' }, { id:'canal', nome:'Canal', tipo:'escolha', opcoes:[['whatsapp', 'WhatsApp'], ['email', 'E-mail']], se:v => !v.modelo }, { id:'assunto', nome:'Assunto', opcional:true, se:v => !v.modelo && v.canal === 'email' }, { id:'corpo', nome:'Texto', tipo:'area', linhas:8, se:v => !v.modelo }], acao:'mensagem_preparar', fixos:fixo, botao:'Preparar', aoSalvar:r => { location.hash = L('mensagens' + (r.id ? '/' + r.id : '')); }, ok:'Pronta para a sua leitura.' });
}
FAZ.escreverMsg = () => escrever();
