/* ============================================================
   A PROPOSTA NO PAPEL DO CLIENTE
   O mesmo texto na tela de quem envia e na de quem recebe, e o PDF baixado.
   ============================================================ */
const bytesDe = b64 => Uint8Array.from(atob(b64), c => c.charCodeAt(0));
const abrirPdf = (b64, nome) => { const u = URL.createObjectURL(new Blob([bytesDe(b64)], { type:'application/pdf' })), a = document.createElement('a'); a.href = u; a.download = nome; document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(u), 60e3); };
/* a proposta como o cliente lê, na tela: serve ao link e à versão fechada */
function propostaHtml(q) {
  const c = q.conteudo, l = x => `<ul>${(x || []).map(t => `<li>${esc(t)}</li>`).join('')}</ul>`, serv = q.itens.filter(i => i.tipo !== 'opcional'), op = q.itens.filter(i => i.tipo === 'opcional');
  return `<div class="papel"><h3>Objeto</h3><p>${esc(c.objeto)}</p><h3>Escopo dos serviços</h3>${(c.escopo || []).map(s => `<p><b class="forte">${esc(s.titulo)}.</b> ${esc(s.texto)}</p>`).join('')}<h3>Investimento</h3><table class="itens"><tbody>${serv.map(i => `<tr><td>${esc(i.descricao)}</td><td class="num">${i.tipo === 'abatimento' ? '- ' : ''}${fmtRS(Math.abs(i.valor))}</td></tr>`).join('')}</tbody><tfoot><tr><td>Total</td><td class="num">${fmtRS(q.total)}</td></tr></tfoot></table>
    ${op.length ? `<p style="margin-top:16px" class="forte">Opcionais</p><table class="itens"><tbody>${op.map(i => `<tr><td>${esc(i.descricao)}</td><td class="num">${fmtRS(i.valor)}</td></tr>`).join('')}</tbody></table>` : ''}${q.parcelas?.length ? `<h3>Pagamento</h3><ul>${q.parcelas.map(p => `<li>${esc(p.nome)}: ${p.percentual}%, ${fmtRS(q.total * p.percentual / 100)}</li>`).join('')}</ul>` : ''}
    <h3>Prazo</h3><p>${q.prazo_dias} dias ${q.prazo_tipo === 'uteis' ? 'úteis' : 'corridos'}, contados do aceite, da primeira parcela e do recebimento de tudo o que for pedido para começar.</p>${c.responsabilidades?.length ? `<h3>O que esperamos de você</h3>${l(c.responsabilidades)}` : ''}${c.nao_incluidos?.length ? `<h3>Não incluído</h3>${l(c.nao_incluidos)}` : ''}${c.condicoes_gerais?.length ? `<h3>Condições gerais</h3>${l(c.condicoes_gerais)}` : ''}</div>`;
}
