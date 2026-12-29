/* ============================================================
   PORTA DO CLIENTE
   Aplicativo à parte do sistema: usa o mesmo banco, mas só a função
   basalto_publico, sem conta e sem nenhuma tela interna. Abre por um link
   individual (o código vem depois do #): responder o briefing, ler e
   aceitar a proposta. A marca é a da empresa que mandou o link.
   ============================================================ */
const PORTA = window.PORTA_DEMO || (async (acao, codigo, dados) => {
  const r = await fetch(`${CONFIG.url}/rest/v1/rpc/basalto_publico`, { method:'POST', headers:{ 'Content-Type':'application/json', apikey:CONFIG.chave }, body:JSON.stringify({ p_acao:acao, p_codigo:codigo, p_dados:dados }) });
  if (!r.ok) throw new Error('O banco respondeu ' + r.status); return r.json();
});
/* sem link válido não se sabe de quem é a proposta: a marca sai do endereço */
const MARCA_DO_ENDERECO = /vitalis/.test(location.hostname) ? 'vitalis' : 'basalto';
const PAGINA = {
  codigo:null, d:null,
  async chamar(acao, dados = {}) { let r; try { r = await PORTA(acao, this.codigo, dados); } catch (e) { console.error(e); throw new Error('Não foi possível falar com o sistema. Confira a internet e tente de novo.'); } if (r.status === 'recusado') { const e = new Error(r.mensagem); e.campo = r.campo; throw e; } return r; },
  async abrir(codigo) {
    this.codigo = codigo; const d = this.d = codigo ? await this.chamar('abrir') : { status:'invalido' };
    if (d.status !== 'ok') { vestir(MARCA_DO_ENDERECO); return this.moldura(MARCA_DO_ENDERECO, 'Este link não vale mais', UI.secao({ corpoHtml:UI.vazio({ texto:d.status === 'vencido' ? 'Ele venceu ou foi trocado por um mais novo. Peça outro a quem mandou.' : 'Confira se o endereço está completo. Se veio por mensagem, toque nele de novo.' }) })); }
    vestir(d.empresa.chave); document.title = `${d.titulo} | ${d.empresa.nome}`; d.tipo === 'briefing' ? this.briefing() : this.proposta();
  },
  moldura(marca, titulo, corpo, guia) {
    const e = this.d.empresa, escuro = temaAtual() === 'escuro';
    $('#pagina').innerHTML = `<div class="cliente"><div class="cliente-faixa" aria-hidden="true"></div><header class="cliente-topo">${logo(marca, 'logo-horizontal')}${btIc(escuro ? 'sol' : 'lua', `Mudar para o tema ${escuro ? 'claro' : 'escuro'}`, 'tema')}</header><main class="cliente-corpo"><div><h1>${esc(titulo)}</h1>${guia ? `<p class="n-guia" style="margin-top:12px">${esc(guia)}</p>` : ''}</div>${corpo}</main><footer class="cliente-pe">${e ? `${esc(e.nome)}${e.contato ? ', ' + esc(e.contato) : ''}${e.telefone ? ', ' + esc(e.telefone) : ''}. ` : ''}Página individual: não repasse o endereço.</footer></div>`; scrollTo(0, 0);
  },
  /* ---------- briefing: uma tela por assunto, com salvamento sozinho ---------- */
  briefing(passo = 0) {
    const d = this.d, s = d.secoes[passo], r = d.respostas ||= {};
    if (d.concluido_em && !this.rever) return this.moldura(d.empresa.chave, 'Recebemos as suas respostas', UI.secao({ corpoHtml:`<p>Obrigado. ${esc(d.empresa.nome)} vai ler e voltar com os próximos passos.</p><div class="n-acoes" style="margin-top:16px">${bt('Rever o que respondi', 'reverBriefing')}</div>` }));
    const campo = c => { const id = 'q-' + c.chave, v = r[c.chave]; if (c.tipo === 'varias') return `<fieldset class="fld f-varias"><legend>${esc(c.rotulo)}</legend>${UI.escolhas({ nome:id, itens:c.opcoes.map(x => [x, x]), valor:lista(v), varias:true, rotulo:c.rotulo })}</fieldset>`; if (c.tipo === 'escolha') return `<fieldset class="fld f-varias"><legend>${esc(c.rotulo)}</legend>${UI.escolhas({ nome:id, itens:[...c.opcoes, 'Não sei'].map(x => [x, x]), valor:v, rotulo:c.rotulo })}</fieldset>`; return UI.campo({ id, rotulo:c.rotulo, valor:v || '', linhas:c.tipo === 'area' ? 3 : undefined }); };
    this.moldura(d.empresa.chave, passo ? s.titulo : d.titulo, UI.secao({ corpoHtml:`<div class="n-prog" role="img" aria-label="Parte ${passo + 1} de ${d.secoes.length}"><i style="--p:${(passo + 1) / d.secoes.length * 100}%"></i></div><p class="n-ajuda" style="margin:10px 0 20px">Parte ${passo + 1} de ${d.secoes.length}: ${esc(s.titulo)}. <span id="salvo" aria-live="polite"></span></p><form id="br" novalidate>${s.campos.map(campo).join('')}<div class="n-acoes" style="margin-top:20px">${passo ? bt('Voltar', 'passoBriefing', passo - 1) : ''}<button type="submit" class="btn solid grande">${passo + 1 < d.secoes.length ? 'Continuar' : 'Enviar as respostas'}</button></div></form>` }), passo ? '' : 'Leva uns dez minutos. O que você escreve é salvo sozinho, e dá para parar e voltar por este mesmo link. Se não souber, escreva "não sei".');
    const f = $('#br'), ler = () => { for (const c of s.campos) { const n = 'q-' + c.chave; if (c.tipo === 'varias') r[c.chave] = [...f.querySelectorAll(`[name="${n}"]:checked`)].map(x => x.value); else if (c.tipo === 'escolha') { const m = f.querySelector(`[name="${n}"]:checked`); if (m) r[c.chave] = m.value; } else r[c.chave] = f.querySelector('#' + n).value.trim(); } return Object.fromEntries(s.campos.map(c => [c.chave, r[c.chave]]).filter(([, v]) => v !== undefined)); };
    let t; const salvar = async () => { clearTimeout(t); try { await this.chamar('salvar', { respostas:ler() }); const s = $('#salvo'); if (s) s.textContent = 'Salvo.'; return true; } catch (e) { NRO.recado(e.message, { erro:true }); return false; } };
    f.addEventListener('input', () => { $('#salvo').textContent = ''; clearTimeout(t); t = setTimeout(salvar, 900); }); f.addEventListener('submit', async e => { e.preventDefault(); const b = f.querySelector('[type=submit]'); await NRO.ocupado(b, async () => { if (!(await salvar())) return; if (passo + 1 < d.secoes.length) return this.briefing(passo + 1); await this.chamar('concluir', { respostas:ler() }); d.concluido_em = new Date().toISOString(); this.rever = false; this.briefing(); }); });
  },
  /* ---------- proposta ---------- */
  proposta() {
    const d = this.d, op = d.itens.filter(i => i.tipo === 'opcional'), venceu = d.valida_ate < hojeISO() && !d.aceita_em;
    const aceite = d.aceita_em ? UI.nota('ok', `<b>Proposta aceita em ${fmtD(d.aceita_em)}.</b> ${esc(d.empresa.nome)} já foi avisada e entra em contato com os próximos passos.`) : venceu ? UI.nota('aviso', `Esta proposta venceu em ${fmtD(d.valida_ate)}. Fale com ${esc(d.empresa.nome)} para atualizar.`) : UI.secao({ titulo:'Aceitar', corpoHtml:`<form id="ac" novalidate style="display:grid;gap:16px"><div id="ac-e"></div>${op.length ? `<fieldset class="fld f-varias"><legend>Quer incluir algum opcional?</legend>${op.map(i => `<label class="check" style="margin-top:8px"><input type="checkbox" name="op" value="${esc(i.id)}" data-v="${i.valor}"><span>${esc(i.descricao)}, ${fmtRS(i.valor)}</span></label>`).join('')}</fieldset>` : ''}<p class="conta-linha"><span>Total</span><b id="ac-t">${fmtRS(d.total)}</b></p>${UI.campo({ id:'nome', rotulo:'Nome completo de quem aceita', extra:{ autocomplete:'name' } })}${UI.campo({ id:'documento', rotulo:'CPF ou CNPJ', extra:{ inputmode:'numeric' } })}<div class="fld"><label class="check"><input type="checkbox" id="concordo"><span>Li a proposta ${esc(d.numero)} e aceito os serviços, os valores e as condições.</span></label><p class="n-erro" id="concordo-er"></p></div><button class="btn confirma grande" type="submit">Aceitar a proposta</button><p class="n-ajuda">Guardamos o nome, o documento, a data e o resumo do arquivo como prova do aceite.</p></form>` });
    this.moldura(d.empresa.chave, d.titulo, `<div class="grade"><div class="g8">${UI.secao({ corpoHtml:propostaHtml(d) })}</div><div class="pilha g4" id="lado">${UI.secao({ corpoHtml:UI.pares([['Proposta', `${esc(d.numero)}${d.revisao ? ' rev. ' + String(d.revisao).padStart(2, '0') : ''}`], ['Para', esc(d.cliente)], ['Vale até', fmtD(d.valida_ate)]]) + `<div class="n-acoes" style="margin-top:12px">${bt('Baixar em PDF', 'pdfCliente', undefined, 'ghost', 'baixar')}</div>` })}${aceite}</div></div>`);
    const f = $('#ac'); if (!f) return; f.addEventListener('change', () => { $('#ac-t').textContent = fmtRS(d.total + [...f.querySelectorAll('[name=op]:checked')].reduce((s, x) => s + +x.dataset.v, 0)); });
    f.addEventListener('submit', e => { e.preventDefault(); NRO.ocupado(f.querySelector('[type=submit]'), async () => { $('#ac-e').innerHTML = ''; ['nome', 'documento', 'concordo'].forEach(x => UI.erroNoCampo(x, '')); try { const r = await this.chamar('aceitar', { nome:f.nome.value, documento:f.documento.value, concordo:$('#concordo').checked, sha256:d.sha256, opcionais:[...f.querySelectorAll('[name=op]:checked')].map(x => x.value) }); d.aceita_em = r.aceita_em; this.proposta(); } catch (er) { if (er.campo) UI.erroNoCampo(er.campo, er.message); else $('#ac-e').innerHTML = UI.nota('erro', esc(er.message)); } }); });
  }
};
FAZ.passoBriefing = p => PAGINA.briefing(p); FAZ.reverBriefing = () => { PAGINA.rever = true; PAGINA.briefing(0); };
FAZ.pdfCliente = (_, el) => NRO.ocupado(el, async () => { try { const r = await PAGINA.chamar('pdf'); abrirPdf(r.base64, r.nome); } catch (e) { NRO.recado(e.message, { erro:true }); } });
FAZ.tema = (_, el) => { mudarTema(temaAtual() === 'escuro' ? 'claro' : 'escuro'); const e = temaAtual() === 'escuro', n = `Mudar para o tema ${e ? 'claro' : 'escuro'}`; el.innerHTML = ic(e ? 'sol' : 'lua'); el.setAttribute('aria-label', n); el.dataset.dica = n; };
const abrirPagina = () => PAGINA.abrir(location.hash.replace(/^#\/?/, '')).catch(e => { console.error(e); PAGINA.d = {}; vestir(MARCA_DO_ENDERECO); PAGINA.moldura(MARCA_DO_ENDERECO, 'A página não abriu', UI.secao({ corpoHtml:UI.vazio({ texto:e.message, acaoHtml:bt('Tentar de novo', 'deNovo', undefined, 'solid') }) })); });
FAZ.deNovo = abrirPagina; addEventListener('hashchange', abrirPagina); abrirPagina();
