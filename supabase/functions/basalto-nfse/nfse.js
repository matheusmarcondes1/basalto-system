/* ============================================================
   NFS-e: assinar a DPS e falar com o emissor nacional.
   Sem nada do Deno aqui dentro, para o teste rodar no Node.
   Regras: manual integrado da NFS-e nacional, assinatura (6.1.4) e API.
   ============================================================ */
const NS = 'http://www.sped.fazenda.gov.br/nfse', DS = 'http://www.w3.org/2000/09/xmldsig#', C14N = 'http://www.w3.org/TR/2001/REC-xml-c14n-20010315';
/* o manual manda SHA-1; se o emissor passar a pedir outro, muda só aqui */
const ALG = { hash:'SHA-1', assina:DS + 'rsa-sha1', resumo:DS + 'sha1' };
/* 1 é produção; 2 é produção restrita, sem valor fiscal */
export const ENDERECOS = { 1:'https://sefin.nfse.gov.br/v2', 2:'https://sefin.producaorestrita.nfse.gov.br/SefinNacional' };

const txt = s => new TextEncoder().encode(s);
export const b64 = u => { let s = ''; for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode(...u.subarray(i, i + 0x8000)); return btoa(s); };
export const deB64 = s => Uint8Array.from(atob(s.replace(/\s+/g, '')), c => c.charCodeAt(0));
const passar = async (u, fluxo) => new Uint8Array(await new Response(new Blob([u]).stream().pipeThrough(fluxo)).arrayBuffer());
export const compactar = async s => b64(await passar(txt(s), new CompressionStream('gzip')));
export const abrir = async s => new TextDecoder().decode(await passar(deB64(s), new DecompressionStream('gzip')));
/* o primeiro bloco do PEM é o certificado da empresa; a cadeia não vai na nota */
const miolo = (pem, tipo) => { const m = pem.match(new RegExp(`-----BEGIN ${tipo}-----([\\s\\S]+?)-----END ${tipo}-----`)); if (!m) throw new Error(`O segredo não tem ${tipo}.`); return m[1].replace(/\s+/g, ''); };

/* a DPS nasce do banco em uma linha só, sem prefixo e com o escape da forma canônica:
   o texto entre <infDPS> e </infDPS>, com o xmlns herdado, já é a forma canônica */
export async function assinar(dps, { cert, chave }) {
  const m = dps.match(/^<DPS xmlns="http:\/\/www\.sped\.fazenda\.gov\.br\/nfse" versao="[\d.]+"><infDPS (Id="(DPS[0-9A-Z]{42})")>([\s\S]+)<\/infDPS><\/DPS>$/);
  if (!m || /[\r\n\t]/.test(dps)) throw new Error('A declaração não está no formato esperado.');
  const k = await crypto.subtle.importKey('pkcs8', deB64(miolo(chave, 'PRIVATE KEY')), { name:'RSASSA-PKCS1-v1_5', hash:ALG.hash }, false, ['sign']);
  const resumo = b64(new Uint8Array(await crypto.subtle.digest(ALG.hash, txt(`<infDPS xmlns="${NS}" ${m[1]}>${m[3]}</infDPS>`))));
  const corpo = `<CanonicalizationMethod Algorithm="${C14N}"></CanonicalizationMethod><SignatureMethod Algorithm="${ALG.assina}"></SignatureMethod><Reference URI="#${m[2]}"><Transforms><Transform Algorithm="${DS}enveloped-signature"></Transform><Transform Algorithm="${C14N}"></Transform></Transforms><DigestMethod Algorithm="${ALG.resumo}"></DigestMethod><DigestValue>${resumo}</DigestValue></Reference>`;
  const valor = b64(new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', k, txt(`<SignedInfo xmlns="${DS}">${corpo}</SignedInfo>`))));
  const s = `<Signature xmlns="${DS}"><SignedInfo>${corpo}</SignedInfo><SignatureValue>${valor}</SignatureValue><KeyInfo><X509Data><X509Certificate>${miolo(cert, 'CERTIFICATE')}</X509Certificate></X509Data></KeyInfo></Signature>`;
  return '<?xml version="1.0" encoding="UTF-8"?>' + dps.replace(/<\/DPS>$/, s + '</DPS>');
}

/* a caixa das letras muda entre as respostas do emissor */
const de = (o, nome) => o && typeof o === 'object' ? o[Object.keys(o).find(k => k.toLowerCase() === nome)] : undefined;
const linhasErro = j => { const l = de(j, 'erros') || de(j, 'erro') || []; return (Array.isArray(l) ? l : [l]).filter(Boolean).map(e => ({ codigo:String(de(e, 'codigo') || ''), texto:[de(e, 'descricao') || de(e, 'mensagem'), de(e, 'complemento')].filter(Boolean).join(' ') || (typeof e === 'string' ? e : '') })); };
/* devolve { situacao:'aceita', xml } | { situacao:'recusada', erros } | { situacao:'falha', detalhe } */
export async function enviar({ xml, dpsId, ambiente, buscar, base = ENDERECOS[ambiente] }) {
  const pedir = async (caminho, o = {}) => { const r = await buscar(base + caminho, { ...o, redirect:'error', signal:AbortSignal.timeout(45000), headers:{ accept:'application/json', ...(o.body ? { 'content-type':'application/json' } : {}) } }), t = await r.text(); let j = null; try { j = JSON.parse(t); } catch { /* página de erro do servidor */ } return { http:r.status, j }; };
  const nota = async j => { const z = de(j, 'nfsexmlgzipb64'); return z ? abrir(z) : null; };
  /* a declaração já virou nota antes: busca a nota em vez de emitir outra */
  const recuperar = async () => { const a = await pedir('/dps/' + dpsId), chave = String(de(a.j, 'chaveacesso') || ''); if (!/^[0-9A-Z]{50}$/.test(chave)) return null; return nota((await pedir('/nfse/' + chave)).j); };
  try {
    const r = await pedir('/nfse', { method:'POST', body:JSON.stringify({ dpsXmlGZipB64:await compactar(xml) }) }), erros = linhasErro(r.j);
    if (r.http === 200 || r.http === 201) { const x = await nota(r.j) || await recuperar(); return x ? { situacao:'aceita', xml:x } : { situacao:'falha', detalhe:'O emissor aceitou, mas não devolveu a nota.' }; }
    if (erros.some(e => e.codigo === 'E0014')) { const x = await recuperar(); return x ? { situacao:'aceita', xml:x } : { situacao:'falha', detalhe:'O emissor diz que esta declaração já virou nota, e não a devolveu.' }; }
    /* só é recusa quando o emissor diz qual regra falhou; o resto é tentar de novo */
    if ([400, 422].includes(r.http) && erros.some(e => /^E\d+/.test(e.codigo))) return { situacao:'recusada', erros };
    return { situacao:'falha', detalhe:[401, 403, 495, 496].includes(r.http) ? 'O emissor não aceitou o certificado da empresa.' : `O emissor respondeu ${r.http}.` };
  } catch (e) { return { situacao:'falha', detalhe:'O emissor nacional não respondeu.', causa:String(e?.message || e) }; }
}

const EMPRESA = /^[a-z]{3,20}$/, UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/, NOME = { vitalis:'Vitalis', basalto:'Basalto Labs' };
/* env(nome), banco(acao, empresa, dados) com a sessão de quem pediu, conectar({cert, chave}) → fetch com o certificado */
export async function atender(p, { env, banco, conectar, ler }) {
  const { acao, empresa, emissora, id } = p || {}, recusa = mensagem => ({ status:'recusado', mensagem });
  if (!EMPRESA.test(empresa || '') || !EMPRESA.test(emissora || '')) return recusa('Pedido incompleto.');
  const par = { cert:env(`NFSE_CERT_${emissora.toUpperCase()}`), chave:env(`NFSE_CHAVE_${emissora.toUpperCase()}`) }, tem = !!(par.cert && par.chave);
  if (acao === 'situacao') {
    const r = await banco('fiscal', empresa, {}); if (r?.status !== 'ok') return r; let z = {};
    if (tem) try { z = ler(par.cert); } catch (e) { return { status:'ok', certificado:false, aviso:'O certificado instalado não pôde ser lido.' }; }
    return { status:'ok', certificado:tem, ...z };
  }
  if (acao !== 'enviar' || !UUID.test(id || '')) return recusa('Pedido incompleto.');
  if (!tem) return recusa(`O certificado da ${NOME[emissora] || emissora} ainda não foi instalado. Emita pelo portal por enquanto.`);
  const d = await banco('nota_transmitir', empresa, { id }); if (d?.status !== 'ok') return d;
  if (d.empresa !== emissora) return recusa('Esta nota é de outra empresa.');
  const r = await enviar({ xml:await assinar(d.dps, par), dpsId:d.dps_id, ambiente:d.ambiente, buscar:conectar(par) });
  if (r.situacao === 'falha') { if (r.causa) console.error('nfse', r.causa); return recusa(`${r.detalhe} Nada foi perdido: envie de novo em alguns minutos.`); }
  const g = await banco('nota_retorno', empresa, r.situacao === 'aceita' ? { id, situacao:'aceita', xml:r.xml } : { id, situacao:'recusada', erros:r.erros, motivo:r.erros.map(e => [e.codigo, e.texto].filter(Boolean).join(': ')).join('\n') });
  return g?.status === 'ok' ? { ...g, situacao:r.situacao } : g;
}
