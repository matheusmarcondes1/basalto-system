/* ============================================================
   CADASTRO
   O caminho de quem foi convidado: o link abre a conta, a pessoa preenche os
   dados dela, confirma o e-mail e escolhe o endereço da casa, que passa a ser
   o de entrar. Roda antes da casca. Quem já entrou muda os dados pelo menu da
   conta, em Meu cadastro.
   ============================================================ */
const CAMPOS_FICHA = [{ id:'nome', nome:'Nome completo', auto:'name' }, { id:'documento', nome:'CPF', extra:{ inputmode:'numeric' } }, { id:'nascimento', nome:'Nascimento', tipo:'data', auto:'bday' }, { id:'telefone', nome:'Telefone', tipo:'telefone', exemplo:'(31) 90000-0000', auto:'tel' }, { id:'endereco', nome:'Endereço', ajuda:'Rua, número, bairro, cidade, estado e CEP.', auto:'street-address' }, { id:'conselho', nome:'Registro no conselho', opcional:true, exemplo:'CAU ou CREA' }, { id:'pix', nome:'Chave Pix', opcional:true, ajuda:'Para a folha. Quem paga confere com você antes.' },
  { tipo:'titulo', nome:'Em caso de emergência' }, { id:'emergencia_nome', nome:'Quem avisar', opcional:true }, { id:'emergencia_telefone', nome:'Telefone dessa pessoa', tipo:'telefone', opcional:true }];
const QUEM_VE = 'Só você, a sociedade e o financeiro veem estes dados.';
let vigia = null;
const passosCadastro = onde => UI.caminho(['Conta', 'Dados', 'E-mail'].map((nome, i) => ({ nome, situacao:i < onde ? 'feito' : i === onde ? 'agora' : 'falta' })), 'Etapas do cadastro');
/* um formulário na página, com os mesmos campos das folhas. A recusa volta para o campo */
function formNaPagina(campos, valores, aoEnviar) {
  const f = $('#fora form'); f.addEventListener('submit', e => { e.preventDefault(); NRO.ocupado(f.querySelector('[type=submit]'), async () => {
    f.querySelectorAll('[aria-invalid]').forEach(x => UI.erroNoCampo(x.id, '')); $('#e-geral').innerHTML = '';
    try { await aoEnviar(Object.fromEntries(campos.filter(c => c.id).map(c => [c.id, lerCampo(c, f)]))); }
    catch (er) { const alvo = er.campo && f.querySelector('#f-' + CSS.escape(er.campo)); if (!(er instanceof Recusa) && !er.campo) console.error(er); if (alvo) { UI.erroNoCampo('f-' + er.campo, er.message); alvo.focus(); } else { $('#e-geral').innerHTML = UI.nota('erro', esc(er.message)); $('#e-geral').scrollIntoView({ block:'nearest' }); } }
  }); }); f.querySelector('input:not([type=hidden])')?.focus();
}
const camposHtml = (campos, valores) => `<div id="e-geral"></div>${campos.map(c => campoHtml(c, valores[c.id])).join('')}`;

/* ---------- 1. o link do convite ---------- */
async function telaConvidada(codigo) {
  let c; try { c = await API.motor.publico('convite', codigo, {}); } catch (e) { return semCasca(UI.vazio({ titulo:'Não foi possível abrir o convite', texto:'Confira a internet e recarregue a página.' })); }
  const fim = (t, x) => moldura(`<h1>${t}</h1><p class="n-guia">${x}</p><div class="linha">${bt('Ir para a entrada', 'largarConvite', undefined, 'solid')}</div>`);
  if (c.status !== 'ok') return c.status === 'usado' ? fim('Este convite já foi usado', 'Entre com o seu e-mail e a sua senha.') : c.status === 'muitas_tentativas' ? fim('Muitas tentativas', 'Espere dez minutos e abra o link de novo.') : fim('Este convite não vale mais', 'O link vale 7 dias, e um envio novo cancela o anterior. Peça outro a quem convidou.');
  const marca = c.empresas.length === 1 ? c.empresas[0].chave : null, onde = c.empresas.map(e => e.nome).join(' e '), s = await API.motor.sessao(), meu = s?.user?.email;
  if (meu && meu.toLowerCase() !== c.email) return moldura(`<h1>Este convite é de outra pessoa</h1><p class="n-guia">Você está na conta <b>${esc(meu)}</b>. O convite é de <b>${esc(c.email)}</b>.</p><div class="linha">${bt('Sair e abrir o convite', 'sairParaConvite', undefined, 'solid')}${bt('Ficar na minha conta', 'largarConvite')}</div>`, marca);
  const aceitar = async () => { const r = await api('convite_aceitar', { codigo, nome:c.nome }, null); if (!r.aceito) throw new Error(r.mensagem); history.replaceState(null, '', location.pathname); await recomecar(); };
  if (meu) try { return await aceitar(); } catch (e) { return fim('O convite não abriu', esc(e.message)); }
  moldura(`${c.tem_conta ? '' : passosCadastro(0)}<h1>${c.tem_conta ? 'Entrar' : 'Criar a sua conta'}</h1><p class="n-guia">${esc(String(c.nome || '').split(' ')[0])}, este convite é para a ${esc(onde)}.${c.tem_conta ? ' Você já tem conta com este e-mail: use a mesma senha.' : ''}</p><form novalidate><div id="e-geral"></div>${UI.campo({ id:'email', rotulo:'E-mail', tipo:'email', valor:c.email, extra:{ autocomplete:'username', readonly:true } })}${UI.campo({ id:'senha', rotulo:'Senha', tipo:'password', ajuda:c.tem_conta ? '' : 'Pelo menos 8 caracteres.', extra:{ autocomplete:c.tem_conta ? 'current-password' : 'new-password' } })}<button type="submit" class="btn solid grande">${c.tem_conta ? 'Entrar' : 'Criar conta'}</button></form>${c.tem_conta ? `<div class="linha">${bt('Esqueci a senha', 'telaRecuperar')}</div>` : ''}`, marca);
  enviarForm(async v => { if ((v.senha || '').length < (c.tem_conta ? 1 : 8)) return UI.erroNoCampo('senha', c.tem_conta ? 'Escreva a senha.' : 'Use pelo menos 8 caracteres.');
    if (!c.tem_conta) try { if ((await acesso('criar_conta', { codigo, senha:v.senha })).ja_tinha) return telaConvidada(codigo); } catch (e) { if (e.campo === 'senha') return UI.erroNoCampo('senha', e.message); throw e; }
    ver(await API.motor.entrar(c.email, v.senha)); await aceitar(); });
  $('#senha').focus();
}
FAZ.largarConvite = () => { history.replaceState(null, '', location.pathname); location.reload(); };
FAZ.sairParaConvite = async () => { await API.motor.sair(); location.reload(); };

/* ---------- 2 e 3. os dados e o endereço da casa ---------- */
async function telaCadastro(etapa) {
  clearInterval(vigia); let c; try { c = S.cad = await api('cadastro', {}, S.sessao.empresas[0].chave); } catch (e) { return semCasca(UI.vazio({ titulo:'O cadastro não abriu', texto:e.message })); }
  const casas = S.sessao.empresas.map(e => e.chave), marca = casas.length === 1 ? casas[0] : null, onde = etapa || c.falta;
  if (onde === 'dados') { moldura(`${passosCadastro(1)}<h1>Os seus dados</h1><p class="n-guia">${QUEM_VE}</p><form novalidate>${camposHtml(CAMPOS_FICHA, { nome:c.nome, ...c.ficha })}<button type="submit" class="btn solid grande">Salvar e continuar</button></form><div class="linha">${bt('Sair', 'sairDaConta')}</div>`, marca);
    return formNaPagina(CAMPOS_FICHA, c, async v => { await api('cadastro_salvar', v, casas[0]); await seguirCadastro(); }); }
  if (onde === 'email' || onde === 'apelido') return telaEmailCasa(c, marca, onde === 'apelido');
  await seguirCadastro(true);
}
async function seguirCadastro(entrar) { clearInterval(vigia); if (entrar) S.depois = true; $('#fora').innerHTML = ''; await recomecar(); }
FAZ.terminarDepois = () => seguirCadastro(true);
function telaEmailCasa(c, marca, direto) {
  const sai = `<div class="linha">${bt('Terminar depois', 'terminarDepois')}</div>`, e = c.email || {}, nuvem = c.dominios.filter(d => d.meio === 'cloudflare'), mao = c.dominios.filter(d => d.meio === 'manual'), topo = t => `${passosCadastro(2)}<h1>${t}</h1>`, pessoal = e.pessoal || c.login;
  if (e.estado === 'ativo') return moldura(`${topo('Tudo pronto')}<p class="n-guia">Da próxima vez, entre com <b>${esc(e.endereco)}</b> e a mesma senha. ${mao.some(d => d.dominio === e.dominio) ? 'A caixa de mensagens fica no provedor de e-mail da casa.' : `As mensagens chegam em ${esc(e.pessoal)}.`}</p><div class="linha">${bt('Abrir o Panorama', 'terminarDepois', undefined, 'solid grande')}</div>`, marca);
  if (e.estado === 'pedido') return moldura(`${topo('Pedido feito')}<p class="n-guia">Quem administra vai criar <b>${esc(e.endereco)}</b>. Até lá, continue entrando com ${esc(c.login)}. Quando estiver pronto, você recebe uma mensagem.</p><div class="linha">${bt('Abrir o Panorama', 'terminarDepois', undefined, 'solid grande')}</div>`, marca);
  const pronto = ['confirmado', 'escolhido'].includes(e.estado), opcoes = pronto ? c.dominios : mao;
  if (!pronto && nuvem.length && !direto) {
    const espera = e.estado === 'verificando';
    moldura(`${topo('Confirme o seu e-mail')}<p class="n-guia">${espera ? `O Cloudflare mandou uma mensagem para <b>${esc(pessoal)}</b>. Abra, clique em <b>Verify email address</b> e volte aqui.` : `O seu endereço da casa vai encaminhar as mensagens para <b>${esc(pessoal)}</b>. O Cloudflare, que faz o encaminhamento, precisa que você confirme esse e-mail.`}</p><div id="e-geral" aria-live="polite"></div><div class="linha">${espera ? bt('Já confirmei', 'conferirEmail', undefined, 'solid grande') + bt('Mandar de novo', 'pedirEmail', true) : bt('Mandar a confirmação', 'pedirEmail', false, 'solid grande')}</div><div class="linha">${mao.length ? bt(`Usar @${mao[0].dominio}`, 'escolherSemConfirmar') : ''}${bt('Terminar depois', 'terminarDepois')}</div>`, marca);
    /* a pessoa confirma em outra aba: ao voltar, a tela já sabe */
    if (espera) { let n = 0; vigia = setInterval(async () => { if (document.hidden) return; if (++n > 60 || !$('[data-faz=conferirEmail]')) return clearInterval(vigia); try { if ((await acesso('conferir')).estado !== 'verificando') telaCadastro('email'); } catch (x) { clearInterval(vigia); } }, 8000); } return;
  }
  const p = semAcento(c.nome).split(/\s+/).map(x => x.replace(/[^a-z0-9]/g, '')).filter(Boolean), campos = [{ id:'apelido', nome:'O começo do endereço', ajuda:'Letras sem acento, números, ponto ou hífen.', extra:{ autocapitalize:'none', spellcheck:'false' } }, { id:'dominio', nome:'Domínio', tipo:'escolha', opcoes:opcoes.map(d => [d.dominio, '@' + d.dominio]) }];
  moldura(`${topo('Escolha o seu endereço')}<p class="n-guia">Ele passa a ser o seu e-mail de entrar.</p><form novalidate>${camposHtml(campos, { apelido:p.length > 1 ? `${p[0]}.${p.at(-1)}` : p[0], dominio:opcoes[0].dominio })}<p class="n-ajuda" id="ec-previa" aria-live="polite"></p><button type="submit" class="btn solid grande">Criar o meu e-mail</button></form>${sai}`, marca);
  const mostra = () => { const d = $('#f-dominio').value, m = opcoes.find(x => x.dominio === d)?.meio === 'manual'; $('#ec-previa').innerHTML = `<b>${esc($('#f-apelido').value.trim().toLowerCase() || '…')}@${esc(d)}</b>${m ? `. Quem administra cria este endereço. Até lá, você entra com ${esc(c.login)}.` : ''}`; }; $('#fora form').addEventListener('input', mostra); mostra();
  formNaPagina(campos, c, async v => { await acesso('escolher', v); await telaCadastro('email'); });
}
const comAviso = async (el, fn) => NRO.ocupado(el, async () => { try { await fn(); } catch (e) { const g = $('#e-geral'); if (g) g.innerHTML = UI.nota('erro', esc(e.message)); else NRO.recado(e.message, { erro:true }); } });
FAZ.pedirEmail = (de_novo, el) => comAviso(el, async () => { await acesso('pedir_confirmacao', { de_novo }); await telaCadastro('email'); if (de_novo) $('#e-geral').innerHTML = UI.nota('ok', 'Mandamos outra. Veja também a caixa de spam.'); });
FAZ.conferirEmail = (_, el) => comAviso(el, async () => { if ((await acesso('conferir')).estado === 'verificando') { $('#e-geral').innerHTML = UI.nota('aviso', 'O Cloudflare ainda não recebeu a sua confirmação. Abra a mensagem e clique no botão dela.'); return; } await telaCadastro('email'); });
FAZ.escolherSemConfirmar = () => telaCadastro('apelido');

/* ---------- pelo menu da conta ---------- */
async function abrirMeuCadastro() {
  const c = await api('cadastro'), e = c.email, sem = c.ficha && !['ativo', 'pedido'].includes(e?.estado) && c.dominios.length;
  folhaDe({ titulo:'Meu cadastro', subtitulo:`Você entra com ${c.login}. ${QUEM_VE}`, larga:true, valores:{ nome:c.nome, ...c.ficha }, campos:[...CAMPOS_FICHA, e?.estado === 'pedido' ? { tipo:'nota', nome:`${e.endereco} espera quem administra criar.` } : null], acao:'cadastro_salvar', ok:'Cadastro salvo.', aoSalvar:async () => { await renovarSessao(); desenharCasca(); },
    aoAbrir:f => { if (sem) { const b = document.createElement('div'); b.style.marginRight = 'auto'; b.innerHTML = bt('Criar o meu e-mail da casa', 'emailDaCasa'); f.querySelector('#f-ok').parentElement.prepend(b); } } });
}
FAZ.emailDaCasa = () => { document.querySelectorAll('dialog[open]').forEach(d => d.close()); telaCadastro('email'); };
