/* ============================================================
   API
   Duas portas no banco e nada mais: basalto_api, de quem entrou, e
   basalto_publico, do cliente com um link. Toda resposta traz "status";
   a recusa vem com a mensagem pronta e o campo a corrigir.
   ============================================================ */
const API = {
  /* a demonstração troca estas funções por um banco dentro do navegador */
  motor: null,
  async iniciar() { if (!this.motor) this.motor = window.MOTOR_DEMO ? await window.MOTOR_DEMO() : motorSupabase(); return this.motor; }
};
const doPedido = async p => { const { data, error } = await p; if (error) throw Object.assign(new Error(error.message), { vencido:error.status >= 400 && error.status < 500 }); return data; };
function motorSupabase() {
  if (!window.supabase) throw new Error('A biblioteca de conexão não carregou.');
  const sb = window.supabase.createClient(CONFIG.url, CONFIG.chave, { auth:{ persistSession:!ENTRADA, autoRefreshToken:!ENTRADA, detectSessionInUrl:!ENTRADA, storageKey:'basalto.sessao' } }); // na entrada a sessão não fica guardada: ela é do sistema
  const rpc = async (nome, args) => { const { data, error } = await sb.rpc(nome, args); if (error) throw error; return data; };
  return {
    chamar: (acao, empresa, dados) => rpc('basalto_api', { p_acao:acao, p_empresa:empresa, p_dados:dados }),
    publico: (acao, codigo, dados) => rpc('basalto_publico', { p_acao:acao, p_codigo:codigo, p_dados:dados }),
    funcao: async (nome, dados) => { const { data, error } = await sb.functions.invoke(nome, { body:dados }); if (error) throw error; return data; },
    sessao: async () => (await sb.auth.getSession()).data.session,
    entrar: (email, password) => sb.auth.signInWithPassword({ email, password }),
    criar: (email, password) => sb.auth.signUp({ email, password }),
    recuperar: email => sb.auth.resetPasswordForEmail(email, { redirectTo:ENTRADA ? CONFIG.sistema : location.origin + location.pathname }),
    trocarSenha: password => sb.auth.updateUser({ password }),
    receber: async s => { const { data, error } = await sb.auth.setSession(s); if (error) throw error; return data.session; },
    sair: () => sb.auth.signOut(),
    /* o pedido de um assistente para agir em nome da pessoa */
    oauth: {
      ver: id => doPedido(sb.auth.oauth.getAuthorizationDetails(id)),
      permitir: id => doPedido(sb.auth.oauth.approveAuthorization(id, { skipBrowserRedirect:true })).then(d => d?.redirect_url),
      recusar: id => doPedido(sb.auth.oauth.denyAuthorization(id, { skipBrowserRedirect:true })).then(d => d?.redirect_url),
      revogar: clientId => doPedido(sb.auth.oauth.revokeGrant({ clientId }))
    },
    aoMudar: fn => sb.auth.onAuthStateChange((ev, s) => fn(ev, s))
  };
}
class Recusa extends Error { constructor(r) { super(r.mensagem || AVISOS[r.status] || 'Não foi possível concluir.'); Object.assign(this, { status:r.status, campo:r.campo, regra:r.regra }); } }
const AVISOS = { sem_sessao:'A sua sessão terminou. Entre de novo.', sem_acesso:'Você não tem acesso a este ambiente.', sem_permissao:'O seu papel não permite isto.', ato_humano:'Só uma pessoa, entrando pelo site, pode fazer isto.', desconhecida:'Esta ação não existe no banco. Recarregue a página.' };

/* ler e escrever no ambiente aberto. Lança Recusa quando o banco diz não. */
async function api(acao, dados = {}, empresa = S.emp?.chave ?? null) {
  let r; try { r = await API.motor.chamar(acao, empresa, dados); }
  catch (e) { console.error(acao, e); throw new Recusa({ status:'rede', mensagem:navigator.onLine === false ? 'Você está sem internet. Nada foi perdido: tente de novo quando voltar.' : 'O banco não respondeu. Tente de novo em instantes.' }); }
  if (r?.status !== 'ok') { if (r?.status === 'sem_sessao') setTimeout(() => location.reload(), 1500); throw new Recusa(r || {}); }
  if (NA_SESSAO.includes(acao)) await renovarSessao();
  return r;
}
/* a função basalto-acesso: convite por e-mail, conta, endereço da casa e mensagem ao cliente */
async function acesso(acao, dados = {}) {
  let r; try { r = await API.motor.funcao('basalto-acesso', { acao, empresa:S.emp?.chave ?? S.sessao?.empresas?.[0]?.chave ?? null, ...dados }); }
  catch (e) { console.warn('basalto-acesso', acao, e?.message); throw new Recusa({ status:'rede', mensagem:'O serviço não respondeu. Atualize a página e confira antes de tentar de novo.' }); }
  if (r?.status !== 'ok') throw new Recusa(r || {}); return r;
}
/* a sessão leva as listas que os formulários usam (órgãos, pessoas, dados da empresa, papéis).
   Quem grava uma delas renova a sessão na hora; quem volta à aba depois de um tempo, também. */
const NA_SESSAO = ['orgao_salvar', 'empresa_salvar', 'fiscal_salvar', 'acesso_mudar', 'parceiro_salvar', 'pessoa_salvar', 'colaborador_salvar'];
let lidaEm = Date.now();
async function renovarSessao() {
  let r; try { r = await API.motor.chamar('sessao', null, {}); } catch (e) { return; }
  if (r?.status !== 'ok' || !S.sessao) return; lidaEm = Date.now(); S.sessao = r; S.eu = r.eu;
  if (S.emp) { const e = r.empresas.find(x => x.chave === S.emp.chave); if (e) S.emp = e; else location.reload(); }
}
document.addEventListener('visibilitychange', () => { if (!document.hidden && S.emp && Date.now() - lidaEm > 5 * 60e3) renovarSessao(); });
/* fazer: chama, avisa e redesenha a tela. Devolve a resposta, ou null se o banco recusou. */
async function fazer(acao, dados, { ok, el, ficar, depois } = {}) {
  return NRO.ocupado(el, async () => {
    try { const r = await api(acao, dados); const aviso = typeof ok === 'function' ? ok(r) : ok; if (aviso) NRO.recado(aviso); if (depois) await depois(r); if (!ficar) await atualizar(); return r; }
    catch (e) { if (!(e instanceof Recusa)) console.error(e); NRO.recado(e.message, { erro:true }); return null; }
  });
}
