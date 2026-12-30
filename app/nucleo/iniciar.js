/* ============================================================
   COMEÇO
   Com o link do convite: o cadastro. Sem sessão: entrar. Com sessão e sem
   papel: usar o convite. Com papel: o sistema. O cliente não entra por aqui: a porta dele é outra (cliente/).
   ============================================================ */
async function iniciar() {
  if (SAINDO) return;
  try { await API.iniciar(); } catch (e) { console.error(e); return semCasca(UI.vazio({ titulo:'O sistema não carregou', texto:(e?.message || 'Uma parte não chegou.') + ' Recarregue a página.' })); }
  if (API.motor.aoMudar) API.motor.aoMudar(ev => { if (ev === 'PASSWORD_RECOVERY') telaSenha(); if (ev === 'SIGNED_OUT' && S.sessao) location.reload(); });
  if (/type=recovery/.test(location.hash)) return telaSenha();
  const convite = location.hash.match(/^#convite=([0-9a-f]{48})$/)?.[1]; if (convite && !ENTRADA) { await carregar('cadastro'); return telaConvidada(convite); }
  if (PASSAGEM.carta) try { await API.motor.receber(await PASSAGEM.abrir(PASSAGEM.carta)); } catch (e) { console.warn('passagem', e?.message); PASSAGEM.falhou = true; }
  if (!(await API.motor.sessao())) { if (PASSAGEM.veioDe && !PASSAGEM.carta && await PASSAGEM.pedir(PASSAGEM.veioDe)) return; telaEntrar(); if (PASSAGEM.falhou) $('#e-geral').innerHTML = UI.nota('aviso', 'A entrada não se completou. Entre por aqui.'); return; }
  await recomecar();
}
/* o pedido de um assistente fica no endereço até a pessoa entrar e decidir */
const pedidoNoEndereco = () => location.hash.match(/^#autorizar=([\w-]{8,128})$/)?.[1];
async function recomecar() {
  try { const r = await api('sessao', {}, null); S.sessao = r; S.eu = r.eu; } catch (e) { return semCasca(UI.vazio({ titulo:'Não foi possível entrar', texto:e.message })); }
  if (!S.sessao.empresas?.length) return telaConvite();
  if (pedidoNoEndereco() && !ENTRADA) { await carregar('assistentes'); return telaAutorizar(pedidoNoEndereco()); }
  if (S.eu?.falta && !S.depois) { await carregar('cadastro'); return telaCadastro(); }
  S.emp = null; await navegar();
}
const semCasca = html => { $('#app').hidden = true; $('#fora').innerHTML = html; };
function moldura(miolo, marca) {
  marca = ENTRADA || marca; vestir(marca || 'basalto'); if (ENTRADA) document.title = MARCAS[ENTRADA].nome;
  semCasca(`<div class="entrar"><div class="entrar-arte" aria-hidden="true"></div><main class="entrar-form"><div class="entrar-logos">${marca ? logo(marca, 'logo-horizontal') : logo('basalto', 'logo-horizontal') + logo('vitalis', 'logo-horizontal')}</div>${miolo}<p class="n-ajuda">${esc(CONFIG.assinatura)}, versão ${esc(VERSAO)}</p></main></div>`);
}
const enviarForm = (fn) => { const f = $('#fora form'); f.addEventListener('submit', e => { e.preventDefault(); const b = f.querySelector('[type=submit]'); f.querySelectorAll('.n-erro').forEach(x => { x.textContent = ''; }); $('#e-geral').innerHTML = ''; NRO.ocupado(b, async () => { try { await fn(Object.fromEntries(new FormData(f))); } catch (er) { $('#e-geral').innerHTML = UI.nota('erro', esc(er.message)); } }); }); f.querySelector('input')?.focus(); };
const ERRO_AUTH = { 'Invalid login credentials':'E-mail ou senha não conferem.', 'User already registered':'Este e-mail já tem conta. Entre com a sua senha.', 'Email not confirmed':'Confirme o e-mail pela mensagem que você recebeu.' };
const ver = ({ data, error }) => { if (error) throw new Error(ERRO_AUTH[error.message] || (/password/i.test(error.message) ? 'A senha precisa ter pelo menos 8 caracteres.' : /rate|seconds/i.test(error.message) ? 'Muitas tentativas. Espere um minuto.' : 'Não foi possível concluir. Tente de novo.')); return data; };

function telaEntrar(criar) {
  moldura(`<h1>${criar ? 'Criar a sua conta' : 'Entrar'}</h1>${criar ? '<p class="n-guia">Para quem recebeu um código. Se o convite veio por e-mail, abra o link da mensagem.</p>' : ''}<form novalidate><div id="e-geral"></div>
    ${UI.campo({ id:'email', rotulo:'E-mail', tipo:'email', extra:{ autocomplete:'email', required:true } })}${UI.campo({ id:'senha', rotulo:'Senha', tipo:'password', ajuda:criar ? 'Pelo menos 8 caracteres.' : '', extra:{ autocomplete:criar ? 'new-password' : 'current-password' } })}
    <button type="submit" class="btn solid grande">${criar ? 'Criar conta' : 'Entrar'}</button></form>
    <div class="linha">${criar ? bt('Já tenho conta', 'telaEntrar', false) : bt('Tenho um convite', 'telaEntrar', true) + bt('Esqueci a senha', 'telaRecuperar')}</div>`);
  enviarForm(async v => { if (!v.email?.trim()) return UI.erroNoCampo('email', 'Escreva o e-mail.'); if ((v.senha || '').length < (criar ? 8 : 1)) return UI.erroNoCampo('senha', criar ? 'Use pelo menos 8 caracteres.' : 'Escreva a senha.');
    const d = ver(await API.motor[criar ? 'criar' : 'entrar'](v.email.trim(), v.senha)); if (criar && !d.session) return void ($('#e-geral').innerHTML = UI.nota('ok', 'Enviamos um e-mail para você confirmar a conta. Depois, entre por aqui.')); if (ENTRADA) return PASSAGEM.levar(d.session); await recomecar(); });
}
FAZ.telaEntrar = c => telaEntrar(c);
FAZ.telaRecuperar = () => { moldura(`<h1>Trocar a senha</h1><p class="n-guia">Enviamos um link para o seu e-mail.</p><form novalidate><div id="e-geral"></div>${UI.campo({ id:'email', rotulo:'E-mail', tipo:'email' })}<button type="submit" class="btn solid grande">Enviar o link</button></form><div class="linha">${bt('Voltar', 'telaEntrar', false)}</div>`);
  enviarForm(async v => { if (!v.email?.trim()) return UI.erroNoCampo('email', 'Escreva o e-mail.'); ver(await API.motor.recuperar(v.email.trim())); $('#e-geral').innerHTML = UI.nota('ok', 'Se este e-mail tem conta, o link chega em instantes.'); }); };
function telaSenha() { moldura(`<h1>Nova senha</h1><form novalidate><div id="e-geral"></div>${UI.campo({ id:'senha', rotulo:'Nova senha', tipo:'password', ajuda:'Pelo menos 8 caracteres.', extra:{ autocomplete:'new-password' } })}<button type="submit" class="btn solid grande">Salvar a senha</button></form>`);
  enviarForm(async v => { if ((v.senha || '').length < 8) return UI.erroNoCampo('senha', 'Use pelo menos 8 caracteres.'); ver(await API.motor.trocarSenha(v.senha)); history.replaceState(null, '', location.pathname); NRO.recado('Senha trocada.'); await recomecar(); }); }
FAZ.trocarSenha = telaSenha;
function telaConvite() {
  moldura(`<h1>Use o seu convite</h1><p class="n-guia">Recebeu um link por e-mail? Abra por ele. Com um código de 16 caracteres, escreva aqui.</p><form novalidate><div id="e-geral"></div>${UI.campo({ id:'codigo', rotulo:'Código', exemplo:'XXXX-XXXX-XXXX-XXXX', extra:{ autocomplete:'one-time-code', autocapitalize:'characters', spellcheck:'false' } })}${S.eu ? '' : UI.campo({ id:'nome', rotulo:'O seu nome', extra:{ autocomplete:'name' } })}<button type="submit" class="btn solid grande">Entrar no sistema</button></form><div class="linha">${bt('Sair', 'sairDaConta')}</div>`);
  enviarForm(async v => { const r = await api('convite_aceitar', v, null); if (!r.aceito) throw new Error(r.mensagem); await recomecar(); });
}
FAZ.sairDaConta = async () => { await API.motor.sair(); location.reload(); };
iniciar();
