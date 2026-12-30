// O cadastro por e-mail: o que sai do banco e vai ao Supabase Auth e ao
// Cloudflare. Sem estado e sem endereço fixo de ninguém: quem decide é o banco,
// com a sessão da pessoa. Aqui só se faz o que ele autorizou.
//   banco(acao, empresa, dados)  a porta basalto_api, com a sessão de quem chamou
//   servico(acao, dados)         a porta da chave de serviço
//   auth(metodo, caminho, corpo) a administração de contas do Supabase
//   cf(metodo, caminho, corpo)   a API do Cloudflare, ou null se falta o token
export class Aviso extends Error { constructor(m, campo) { super(m); this.campo = campo; } }
const SEM_CF = 'O Panorama ainda não está ligado ao Cloudflare. Fale com quem administra.';
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;' }[c]));
const igual = (a, b) => String(a ?? '').toLowerCase() === String(b ?? '').toLowerCase();

/* ---------- Cloudflare ---------- */
const zona = async (cf, dominio) => { const z = (await cf('GET', `/zones?name=${encodeURIComponent(dominio)}`))?.[0]; if (!z) throw new Aviso(`O token não alcança ${dominio}. Confira as permissões dele no Cloudflare.`); return { id:z.id, conta:z.account.id }; };
const todas = async (cf, caminho) => { const l = []; for (let n = 1; n <= 10; n++) { const p = await cf('GET', `${caminho}${caminho.includes('?') ? '&' : '?'}per_page=50&page=${n}`) || []; l.push(...p); if (p.length < 50) break; } return l; };
const destinos = async (cf, conta) => { const l = []; for (const v of [true, false]) l.push(...await todas(cf, `/accounts/${conta}/email/routing/addresses?verified=${v}`)); return l; }; // os confirmados e os que esperam
const regraDe = (l, endereco) => l.find(r => r.matchers?.some(m => m.type === 'literal' && igual(m.value, endereco)));

/* ---------- as mensagens ---------- */
const carta = ({ nome, assunto, texto, botao, link, fim }) => {
  const ola = `Olá, ${String(nome || '').split(' ')[0]}.`;
  return { subject:assunto, text:`${ola}\n\n${texto}\n\n${botao}:\n${link}\n\n${fim}\n`,
    html:`<!DOCTYPE html><html lang="pt-BR"><body style="margin:0;background:#f4f4f2;font-family:Arial,Helvetica,sans-serif;color:#1a1a1a"><table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:32px 16px"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:520px;background:#ffffff;border-radius:12px"><tr><td style="padding:32px;font-size:16px;line-height:1.5"><p style="margin:0 0 16px">${esc(ola)}</p><p style="margin:0 0 24px">${esc(texto)}</p><p style="margin:0 0 24px"><a href="${esc(link)}" style="display:inline-block;background:#1a1a1a;color:#ffffff;text-decoration:none;padding:14px 24px;border-radius:8px;font-weight:bold">${esc(botao)}</a></p><p style="margin:0 0 8px;font-size:13px;color:#555555">Se o botão não abrir, copie este endereço:</p><p style="margin:0 0 24px;font-size:13px;word-break:break-all"><a href="${esc(link)}" style="color:#1a1a1a">${esc(link)}</a></p><p style="margin:0;font-size:13px;color:#555555">${esc(fim)}</p></td></tr></table></td></tr></table></body></html>` };
};
export const mensagem = ({ nome, por, empresas, link }) => { const onde = empresas.map(e => e.nome).join(' e ');
  return carta({ nome, assunto:`Seu acesso ao Panorama, ${onde}`, texto:`${por || 'A sociedade'} chamou você para o Panorama, o sistema de gestão da ${onde}.`, botao:'Criar a minha conta', link, fim:'O link é só seu, vale 7 dias e uma vez. Se você não esperava esta mensagem, ignore.' }); };
/* o texto é o que a pessoa leu, sem moldura nem assinatura a mais. Só endereço https vira link */
export const aoCliente = ({ assunto, corpo }) => ({ subject:assunto, text:corpo, html:`<!DOCTYPE html><html lang="pt-BR"><body style="margin:0;padding:24px;font-family:Arial,Helvetica,sans-serif;font-size:16px;line-height:1.5;color:#1a1a1a"><div style="max-width:600px">${esc(corpo).replace(/https:\/\/[^\s<]*[^\s<.,;:!?)]/g, u => `<a href="${u}">${u}</a>`).replace(/\r?\n/g, '<br>')}</div></body></html>` });
const mudou = (nome, login, link) => carta({ nome, assunto:'O seu e-mail de entrar no Panorama mudou', texto:`A partir de agora, entre com ${login}. A senha é a mesma.`, botao:'Abrir o Panorama', link, fim:'Se algo não abrir, fale com quem administra.' });

export async function atender({ acao, empresa, ...p }, { banco, servico, auth, cf, sistema, remetente }) {
  const ok = d => ({ status:'ok', ...d }), pede = async (a, d) => { const r = await banco(a, empresa, d); if (r.status !== 'ok') throw Object.assign(new Aviso(r.mensagem || 'O seu acesso não permite isto.', r.campo), { status:r.status }); return r; };
  const grava = async (a, d) => { const r = await servico(a, d); if (r.status !== 'ok') throw new Error(`servico ${a}: ${r.status}`); return r; };
  const trocarLogin = (usuario, email) => auth('PUT', `/admin/users/${usuario}`, { email, email_confirm:true });
  /* a equipe recebe do endereço do sistema; o cliente, do endereço de clientes da empresa. A conta do Cloudflare é uma só */
  const mandar = async (para, from, carta) => { const { conta } = await zona(cf, remetente.split('@')[1]), r = await cf('POST', `/accounts/${conta}/email/sending/send`, { to:para, from, ...carta }); return !(r?.permanent_bounces?.length || r?.suppressed_recipients?.length); };
  const enviar = (para, onde, carta) => mandar(para, { address:remetente, name:onde ? `Panorama, ${onde}` : 'Panorama' }, carta);
  /* o e-mail de entrar mudou pela mão de outra pessoa: quem entra precisa saber */
  const avisar = async (nome, para, login) => { if (!cf) return false; try { return await enviar(para, '', mudou(nome, login, sistema)); } catch (e) { console.error('aviso', e.message); return false; } };
  const FAZ = {
    /* quem administra manda, ou manda de novo, o link. Sem envio ligado, o link volta para ela copiar */
    async convidar() {
      const c = await pede('convite_link', { id:p.id }), link = `${sistema}#convite=${c.codigo}`; if (!cf) return ok({ enviado:false, link, motivo:'sem_envio' });
      try {
        if (!await enviar(c.email, c.empresas.map(e => e.nome).join(' e '), mensagem({ ...c, link }))) return ok({ enviado:false, link, motivo:'recusado' });
      } catch (e) { console.error('convite', e.message); return ok({ enviado:false, link, motivo:'falhou' }); }
      await grava('convite_enviado', { id:c.id }); return ok({ enviado:true, email:c.email });
    },
    /* a mensagem que a sociedade leu e aprovou vai ao cliente. O banco confere, aqui sai, e o banco guarda o que aconteceu */
    async enviar_mensagem() {
      if (!cf) throw Object.assign(new Aviso('O envio pelo Panorama ainda não está ligado.'), { status:'sem_envio' });
      const m = await pede('mensagem_enviar', { id:p.id }); let falha = null;
      try { if (!await mandar(m.para, { address:m.de, name:m.nome }, aoCliente(m))) falha = 'O e-mail do cliente não aceitou a mensagem. Confira o endereço.'; }
      catch (e) { console.error('mensagem', e.message); falha = e instanceof Aviso ? e.message : /^cloudflare 4/.test(e.message) ? `O Cloudflare recusou o envio. Confira o endereço de quem recebe e se ${m.de.split('@')[1]} está em Email Sending.` : 'O Cloudflare não respondeu, e a mensagem pode ter saído. Confira com o cliente antes de mandar de novo.'; }
      const fim = () => grava('mensagem_saiu', { id:m.id, de:m.de, saiu:!falha, falha }); await fim().catch(fim).catch(e => console.error('mensagem sem registro', m.id, e.message)); if (falha) throw new Aviso(falha); return ok({ de:m.de, para:m.para });
    },
    /* quem tem o link cria a conta. O link chegou no e-mail: ele já está provado */
    async criar_conta() {
      const c = await servico('convite_ler', { codigo:p.codigo }); if (c.status !== 'ok') throw new Aviso('Este convite não vale mais. Peça outro a quem convidou.');
      if (c.tem_conta) return ok({ email:c.email, ja_tinha:true }); if (String(p.senha || '').length < 8) throw new Aviso('Use pelo menos 8 caracteres.', 'senha');
      try { await auth('POST', '/admin/users', { email:c.email, password:p.senha, email_confirm:true }); }
      catch (e) { if (/weak|password/i.test(e.message)) throw new Aviso('Esta senha é fácil de adivinhar. Use outra.', 'senha'); throw e; }
      return ok({ email:c.email });
    },
    /* pede ao Cloudflare que confirme o e-mail da pessoa. Quem já confirmou segue direto */
    async pedir_confirmacao() {
      const c = await pede('cadastro'), casa = c.dominios.find(d => d.meio === 'cloudflare'); if (!casa) throw new Aviso('O domínio da sua empresa não usa esta confirmação.');
      if (!c.ficha) throw new Aviso('Preencha os dados pessoais antes.'); if (['pedido', 'ativo'].includes(c.email?.estado)) return ok({ estado:c.email.estado }); if (!cf) throw new Aviso(SEM_CF);
      const pessoal = c.email?.pessoal || c.login, { conta } = await zona(cf, casa.dominio), base = `/accounts/${conta}/email/routing/addresses`; let d = (await destinos(cf, conta)).find(x => igual(x.email, pessoal));
      /* mandar de novo: o Cloudflare só repete a mensagem para um endereço novo. Só refaz o que nasceu aqui e não foi confirmado */
      if (d && !d.verified && p.de_novo && c.email) { const e = (await grava('pessoa', { registro:c.registro })).email; if (e?.destino_id === d.id) { await cf('DELETE', `${base}/${d.id}`); d = null; } }
      if (!d) d = await cf('POST', base, { email:pessoal }); const r = await grava('email_destino', { registro:c.registro, pessoal, destino_id:d.id, confirmado:!!d.verified }); return ok({ estado:r.email.estado, pessoal });
    },
    async conferir() {
      const c = await pede('cadastro'); if (!c.email) throw new Aviso('Peça a confirmação antes.'); if (c.email.estado !== 'verificando') return ok({ estado:c.email.estado }); if (!cf) throw new Aviso(SEM_CF);
      const e = (await grava('pessoa', { registro:c.registro })).email, { conta } = await zona(cf, c.dominios.find(d => d.meio === 'cloudflare').dominio), d = await cf('GET', `/accounts/${conta}/email/routing/addresses/${e.destino_id}`);
      const r = await grava('email_destino', { registro:c.registro, destino_id:d.id, confirmado:!!d.verified }); return ok({ estado:r.email.estado });
    },
    /* cria o redirecionamento e troca o e-mail de entrar. Se a troca falha, desfaz o que fez */
    async escolher() {
      const r = await pede('email_escolher', { apelido:p.apelido, dominio:p.dominio }); if (r.meio !== 'cloudflare') return ok({ estado:'pedido', endereco:r.endereco });
      const { email:e, usuario_id } = await grava('pessoa', { registro:r.registro }), soltar = () => servico('email_soltar', { registro:r.registro }).catch(() => {}); let z, regra, minha = false;
      try {
        if (!cf) throw new Aviso(SEM_CF); z = `/zones/${(await zona(cf, r.dominio)).id}/email/routing/rules`; regra = regraDe(await todas(cf, z), r.endereco);
        if (regra && !regra.actions?.some(a => a.type === 'forward' && a.value?.some(v => igual(v, e.pessoal)))) throw new Aviso('Este endereço já é usado. Escolha outro.', 'apelido');
        if (!regra) { regra = await cf('POST', z, { name:`Panorama: ${r.endereco}`, enabled:true, matchers:[{ type:'literal', field:'to', value:r.endereco }], actions:[{ type:'forward', value:[e.pessoal] }] }); minha = true; }
        if (e.regra_id && e.regra_id !== regra.id) await cf('DELETE', `${z}/${e.regra_id}`).catch(() => {}); // sobra de uma tentativa interrompida
        await grava('email_regra', { registro:r.registro, regra_id:regra.id });
        try { await trocarLogin(usuario_id, r.endereco); } catch (x) { if (/registered|exists/i.test(x.message)) throw new Aviso('Já existe uma conta com este endereço. Escolha outro.', 'apelido'); throw x; }
      } catch (x) { if (minha) await cf('DELETE', `${z}/${regra.id}`).catch(y => console.error('sobrou a regra', regra.id, y.message)); await soltar(); throw x; }
      await grava('email_ativo', { registro:r.registro }); return ok({ estado:'ativo', endereco:r.endereco });
    },
    /* no provedor de fora, quem administra cria o endereço e avisa aqui */
    async criado() { const r = await pede('email_criado', { registro:p.registro }), { usuario_id, nome, email:e } = await grava('pessoa', { registro:r.registro }); await trocarLogin(usuario_id, r.endereco); await grava('email_ativo', { registro:r.registro, por:r.por }); return ok({ endereco:r.endereco, avisado:await avisar(nome, e.pessoal, r.endereco) }); },
    /* tira o redirecionamento; a pessoa volta a entrar com o e-mail dela, se ainda tem acesso */
    async desligar() {
      const r = await pede('email_desligar', { registro:p.registro }), { email:e, usuario_id, login, nome } = await grava('pessoa', { registro:r.registro }), troca = igual(login, e.endereco);
      if (e.regra_id) { if (!cf) throw new Aviso(SEM_CF); await cf('DELETE', `/zones/${(await zona(cf, e.dominio)).id}/email/routing/rules/${e.regra_id}`).catch(x => { if (!/404/.test(x.message)) throw x; }); }
      if (troca) await trocarLogin(usuario_id, e.pessoal); await grava('email_desligado', { registro:r.registro, por:r.por }); return ok({ pessoal:e.pessoal, manual:!e.regra_id, avisado:!troca || await avisar(nome, e.pessoal, e.pessoal) });
    }
  };
  if (!Object.hasOwn(FAZ, acao)) return { status:'desconhecida' };
  try { return await FAZ[acao](); } catch (e) { if (e instanceof Aviso) return { status:e.status || 'recusado', mensagem:e.message, ...(e.campo ? { campo:e.campo } : {}) }; throw e; }
}
