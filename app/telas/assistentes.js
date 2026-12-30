/* ============================================================
   ASSISTENTES
   Ligar um assistente (Claude ou outro que fale MCP) ao Panorama. Quem liga
   é uma pessoa, na tela de permissão, por um prazo. O assistente age em nome
   dela, com o papel dela, e nunca faz ato de pessoa: isso é do banco.
   ============================================================ */
const FAZ_ASSISTENTE = ['Ler o que você já lê aqui, sem custo, margem, conta, salário nem CPF', 'Criar atividades, registrar horas, decisões e consultas em seu nome', 'Deixar rascunho de proposta, mensagem e resposta para você decidir', 'Preparar a carga do que já existe, para você confirmar'];
const NAO_FAZ_ASSISTENTE = ['Aprovar ou enviar proposta, mensagem ou nota', 'Protocolar, pagar ou receber', 'Mudar papel ou acesso, liberar impedimento ou apagar'];
const listaDePontos = l => `<ul class="pontos">${l.map(t => `<li>${esc(t)}</li>`).join('')}</ul>`;
const vivo = c => !c.encerrada_em && new Date(c.vence_em) > new Date();
const PRAZOS_CONEXAO = [['7', '7 dias'], ['30', '30 dias'], ['90', '90 dias']];
TELAS.assistentes = async () => {
  const d = await api('conexoes'), minhas = d.conexoes.filter(c => c.minha), outras = d.conexoes.filter(c => !c.minha && vivo(c));
  const linha = c => UI.item({ iconeHtml:UI.quadro('agente', { tom:vivo(c) ? 'ok' : 'fraco' }), titulo:c.minha ? c.nome : `${c.nome}, de ${c.pessoa}`, quebra:true, detalhe:`${c.encerrada_em ? `Encerrado em ${fmtD(c.encerrada_em)}` : vivo(c) ? `Vale até ${fmtD(c.vence_em)}` : `Venceu em ${fmtD(c.vence_em)}`}. ${c.ultimo_uso ? `Usado em ${fmtD(c.ultimo_uso)}, ${quantos(c.usos, 'pedido', 'pedidos')} ao todo` : 'Ainda não usado'}${c.sigilosos ? '. Vê projeto sigiloso' : ''}`,
    fimHtml:(c.minha && pode('conexao_renovar') && !c.encerrada_em ? bt('Renovar', 'renovarConexao', c, 'mini') : '') + (vivo(c) && pode('conexao_encerrar') && (c.minha || S.emp.papeis.includes('socia')) ? bt('Encerrar', 'encerrarConexao', c, 'mini') : '') });
  return { titulo:'Assistentes', html:UI.cab({ titulo:'Assistentes', acoes:pode('cargas') ? lk('Trazer dados', L('admin/cargas'), 'ghost', 'subir') : '' }) +
    `<div class="grade"><div class="g8">${UI.secao({ titulo:'Conectar', corpoHtml:`<p class="n-guia">No Claude, abra Configurações, Conectores, e adicione um conector personalizado com este endereço. Ele traz você de volta aqui para entrar e permitir.</p><div class="linha endereco"><code>${esc(CONFIG.mcp)}</code>${bt('Copiar', 'copiar', CONFIG.mcp, 'mini', 'copiar')}</div>${API.motor.pessoas ? `<div class="n-acoes" style="margin-top:12px">${bt('Ver a tela de permissão', 'verPedido', undefined, 'mini')}</div>` : ''}` })}
      ${UI.secao({ titulo:'Os seus', corpoHtml:minhas.length ? UI.lista(minhas.map(linha)) : UI.vazio({ titulo:'Nenhum assistente conectado', texto:'Depois de conectar, ele aparece aqui, com o prazo e o último uso.' }) })}
      ${outras.length ? UI.secao({ titulo:'De outras pessoas', corpoHtml:UI.lista(outras.map(linha)) }) : ''}</div>
    <div class="pilha g4">${UI.secao({ titulo:'O que ele faz', corpoHtml:listaDePontos(FAZ_ASSISTENTE) })}${UI.secao({ titulo:'O que fica com você', corpoHtml:listaDePontos(NAO_FAZ_ASSISTENTE) })}</div></div>` };
};
FAZ.renovarConexao = c => folhaDe({ titulo:`Renovar ${c.nome}`, campos:[{ id:'dias', nome:'Vale por', tipo:'escolha', valor:'30', opcoes:PRAZOS_CONEXAO }], acao:'conexao_renovar', fixos:{ id:c.id }, botao:'Renovar', ok:'Renovado.' });
FAZ.encerrarConexao = async (c, el) => {
  if (!await NRO.perguntar({ titulo:`Encerrar ${c.nome}?`, texto:`Ele perde o acesso na hora${c.minha ? '. Para voltar, conecte de novo' : `. Só ${c.pessoa} pode conectar de novo`}.`, botao:'Encerrar', perigo:true })) return;
  const r = await fazer('conexao_encerrar', { id:c.id }, { el, ok:'Encerrado.' });
  if (r?.minha) try { await API.motor.oauth.revogar(r.cliente_id); } catch (e) { console.warn('revogar', e?.message); } // o banco já fechou a porta; isto tira a permissão antiga
};
FAZ.verPedido = () => telaAutorizar('demonstracao');

/* ---------- a permissão ---------- */
/* endereço de volta: https, ou o esquema próprio de um aplicativo instalado. Nunca código */
const voltaSegura = v => { try { return !/^(javascript|data|blob|vbscript|file|about):$/i.test(new URL(v).protocol); } catch (e) { return false; } };
const casaDe = v => { try { const u = new URL(v); return u.host || u.protocol.replace(':', ''); } catch (e) { return ''; } };
async function telaAutorizar(id) {
  const fim = (t, x) => moldura(`<h1>${esc(t)}</h1><p class="n-guia">${esc(x)}</p><div class="linha">${bt('Abrir o Panorama', 'largarPedido', undefined, 'solid')}</div>`);
  if (window.top !== window.self && !API.motor.pessoas) return fim('Abra em uma aba própria', 'Por segurança, a permissão não funciona dentro de outra página.');
  let d; try { d = await API.motor.oauth.ver(id); } catch (e) { return e.vencido ? fim('O pedido venceu', 'Volte ao assistente e comece a conexão de novo.') : fim('Não foi possível abrir o pedido', 'Confira a internet e recarregue a página.'); }
  const seguir = u => { if (!u) return fim('Pronto', 'Pode fechar esta página e voltar ao assistente.'); if (!voltaSegura(u)) return fim('Endereço de volta inseguro', 'Nada foi aberto. O endereço que o assistente informou não é de uma página.'); location.replace(u); };
  if (!d.authorization_id && d.redirect_url) return seguir(d.redirect_url);
  const nome = String(d.client?.name || 'Assistente sem nome').slice(0, 80), casa = casaDe(d.redirect_uri), emp = S.sessao.empresas.find(e => e.acoes.includes('conexao_autorizar')), socia = S.sessao.empresas.some(e => e.papeis.includes('socia'));
  const recusar = async el => NRO.ocupado(el, async () => { try { seguir(await API.motor.oauth.recusar(id)); } catch (e) { fim('Não foi permitido', 'Nada foi conectado. Pode fechar esta página.'); } });
  if (!emp || !voltaSegura(d.redirect_uri)) { moldura(`<h1>Conectar ${esc(nome)}</h1>${UI.nota('erro', emp ? 'O endereço de volta não é de uma página. Recuse.' : 'O seu papel não conecta assistente. Fale com a sociedade.')}<div class="linha">${bt('Recusar', 'recusarPedido', undefined, 'solid')}</div>`); FAZ.recusarPedido = (_, el) => recusar(el); return; }
  const campos = [{ id:'dias', nome:'Vale por', tipo:'escolha', opcoes:PRAZOS_CONEXAO }, socia ? { id:'sigilosos', nome:'Pode ver projeto sigiloso', tipo:'sim' } : null].filter(Boolean);
  moldura(`<h1>Conectar ${esc(nome)}</h1><p class="n-guia">Ele volta para <b>${esc(casa)}</b>. Se não foi você que começou, recuse.</p>
    <h2 class="f-titulo">Vai poder, em seu nome</h2>${listaDePontos(FAZ_ASSISTENTE)}<h2 class="f-titulo">Não vai poder</h2>${listaDePontos(NAO_FAZ_ASSISTENTE)}
    <form novalidate><div id="e-geral"></div>${campos.map(c => campoHtml(c, c.id === 'dias' ? '30' : false)).join('')}<p class="n-ajuda">O que ele ler passa pelo serviço dele. Você encerra quando quiser, em Assistentes.</p>
    <button type="submit" class="btn solid grande">Permitir</button></form><div class="linha">${bt('Recusar', 'recusarPedido')}</div><p class="n-ajuda">Conta ${esc((await API.motor.sessao())?.user?.email || '')}</p>`);
  FAZ.recusarPedido = (_, el) => recusar(el);
  enviarForm(async () => {
    const f = $('#fora form'), v = Object.fromEntries(campos.map(c => [c.id, lerCampo(c, f)])), c = await api('conexao_autorizar', { cliente_id:d.client?.id, nome, destino:casa, dias:v.dias, sigilosos:!!v.sigilosos }, emp.chave); let volta;
    try { volta = await API.motor.oauth.permitir(id); } catch (e) { await api('conexao_encerrar', { id:c.id }, emp.chave).catch(() => {}); throw new Error(e.vencido ? 'O pedido venceu. Volte ao assistente e comece de novo.' : 'Não foi possível concluir. Tente de novo.'); }
    seguir(volta);
  });
  $('#fora h1')?.setAttribute('tabindex', '-1'); $('#fora h1')?.focus({ preventScroll:true }); scrollTo(0, 0);
}
FAZ.largarPedido = async () => { S.pedido = null; history.replaceState(null, '', `#/${S.emp?.chave || S.sessao.empresas[0].chave}/assistentes`); S.emp = null; await navegar(); };
