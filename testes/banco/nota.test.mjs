/* A nota fiscal inteira: do que falta até a nota que volta. O XML é conferido
   contra o XSD oficial, e a assinatura contra a chave pública do certificado. */
import test from 'node:test'; import { mundo, assert } from '../apoio.mjs'; import { spawnSync } from 'node:child_process'; import { mkdtempSync, writeFileSync, readFileSync } from 'node:fs'; import { tmpdir } from 'node:os'; import path from 'node:path'; import { createHash, createVerify, X509Certificate } from 'node:crypto'; import { fileURLToPath } from 'node:url';
import { assinar, enviar, atender, compactar, abrir } from '../../supabase/functions/basalto-nfse/nfse.js';
const m = await mundo(), { ok, nao, um } = m, aqui = path.dirname(fileURLToPath(import.meta.url)), tmp = mkdtempSync(path.join(tmpdir(), 'nfse-')), XSD = path.join(aqui, '../nfse/xsd/DPS_v1.02.xsd');
const temXml = !spawnSync('xmllint', ['--version']).error, CNPJ = '11222333000181', CNPJ_CLI = '11444777000161';
const valido = x => { if (!temXml) { if (process.env.CI) throw new Error('falta o xmllint'); return; } const f = path.join(tmp, 'd.xml'); writeFileSync(f, x); const r = spawnSync('xmllint', ['--noout', '--schema', XSD, f], { encoding:'utf8' }); assert.equal(r.status, 0, r.stderr); };
const FISCAL = { documento:CNPJ, razao_social:'Emissora de Teste Ltda', municipio:'3550308', municipio_nome:'São Paulo', uf:'SP', simples:3, tributos_simples:6, serie:'1', inscricao_municipal:'' };
const SERVICO = { nome:'Projeto de arquitetura', cod_nacional:'07.01.01', nbs:'1.1402.13.00', cst:'000', class_trib:'000001', ind_op:'100301', padrao:true };
const ENDERECO = { cep:'01310-100', logradouro:'Avenida “Teste” & Cia – fundos', numero:'100', bairro:'Centro', municipio:'3550308', municipio_nome:'São Paulo', uf:'SP', email:'nota@exemplo.invalid' };
/* um CNPJ válido por cliente, porque o cadastro não repete documento */
let vez = 0; const cnpj = () => { const b = String(11444777 + ++vez).padStart(8, '0') + '0001', dv = t => { let s = 0; for (let i = 0; i < t.length; i++) s += +t[i] * (2 + (t.length - 1 - i) % 8); return s % 11 < 2 ? 0 : 11 - s % 11; }, a = b + dv(b); return a + dv(a); };
const cliente = async (documento = cnpj()) => (await ok(1, 'vitalis', 'cliente_salvar', { razao_social:'Clínica <Teste> & Filhos', documento, papel:'final', contato_nome:'Fulana', contato_telefone:'5500900000000' })).id;
const nova = async (cliente_id, x = {}) => (await ok(1, 'vitalis', 'nota_preparar', { cliente_id, valor:1234.5, descricao:'Projeto • etapa 1…\nsegunda linha 😀', ...x })).id;
const ver = id => ok(1, 'vitalis', 'nota', { id });
const devolver = (dps, x = {}) => `<?xml version="1.0" encoding="UTF-8"?><NFSe xmlns="http://www.sped.fazenda.gov.br/nfse" versao="1.02"><infNFSe Id="NFS${x.chave || '35503082211222333000181' + '0000000000042' + '2612' + '00001' + 'AB1C' + '7'}"><nNFSe>${x.numero || 42}</nNFSe><emit><CNPJ>${x.cnpj || CNPJ}</CNPJ></emit>${x.valor ? dps.replace(/<vServ>[^<]+/, '<vServ>' + x.valor) : dps}</infNFSe></NFSe>`;
/* certificado feito na hora, só para o teste */
const openssl = (...a) => { const r = spawnSync('openssl', a, { cwd:tmp, encoding:'utf8' }); assert.equal(r.status, 0, r.stderr); }; openssl('req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '30', '-subj', '/CN=EMISSORA DE TESTE:' + CNPJ, '-keyout', 'k.pem', '-out', 'c.pem');
const PAR = { cert:readFileSync(path.join(tmp, 'c.pem'), 'utf8'), chave:readFileSync(path.join(tmp, 'k.pem'), 'utf8') };

test('CNPJ, com e sem letra, e texto como o leiaute aceita', async () => {
  const v = async q => (await um('select ' + q + ' v')).v; for (const [c, b] of [[CNPJ, true], [CNPJ_CLI, true], ['11222333000182', false], ['12ABC34501DE35', true], ['12ABC34501DE36', false], ['00000000000000', false]]) assert.equal(await v(`basalto.cnpj_ok('${c}')`), b, c);
  assert.equal(await v(`basalto.xml_txt(E'  a – “b” & <c>\\n\\t• d… 😀 ', 50)`), 'a - "b" &amp; &lt;c&gt; - d...'); assert.equal(await v(`basalto.xml_txt('   ', 9)`), null);
});
test('a tela diz o que falta e onde resolver; nada é inventado', async () => {
  await m.db.exec(`update basalto.notas_fiscais set servico_id = null; delete from basalto.fiscal_servicos; delete from basalto.fiscal`);
  const c = await cliente(), id = await nova(c), f = (await ver(id)).falta.map(x => x.onde); for (const o of ['empresa', 'nota', 'cliente']) assert.ok(f.includes(o), o);
  await m.db.query(`update basalto.notas_fiscais set codigo_servico = null where id = $1`, [id]); await nao(1, 'vitalis', 'nota_mover', { id, estado:'aprovada' }, /código do serviço/);
  await nao(1, 'vitalis', 'fiscal_salvar', { ...FISCAL, documento:'11222333000182' }); await nao(1, 'vitalis', 'fiscal_servico_salvar', { ...SERVICO, class_trib:'200001' }); await nao(1, 'vitalis', 'fiscal_servico_salvar', { ...SERVICO, cod_nacional:'701' });
  await ok(1, 'vitalis', 'fiscal_salvar', FISCAL); await ok(1, 'vitalis', 'fiscal_servico_salvar', SERVICO); await ok(1, 'vitalis', 'cliente_fiscal_salvar', { cliente_id:c, ...ENDERECO });
  const s = (await ok(1, 'vitalis', 'fiscal')).servicos[0]; assert.equal(s.cod_nacional, '070101'); assert.equal(s.nbs, '114021300');
  await ok(1, 'vitalis', 'nota_salvar', { id, servico_id:s.id, descricao:'Projeto • etapa 1… “final”', competencia:'2026-12-01', local_municipio:'3550308', local_nome:'São Paulo/SP', doc_tecnico:'RRT 000' }); assert.deepEqual((await ver(id)).falta, []);
  await ok(1, 'vitalis', 'nota_mover', { id, estado:'aprovada' }); const v = await ver(id), x = v.arquivos.dps_xml; assert.match(v.nota.dps_id, /^DPS35503082112223330001810000100000000000000\d$/); assert.ok(x.includes('<xDescServ>Projeto - etapa 1... "final"</xDescServ>') && x.includes('<vServ>1234.50</vServ>') && x.includes('<pTotTribSN>6.00</pTotTribSN>'));
  assert.ok(!x.includes('IBSCBS'), 'Simples só declara IBS e CBS a partir de 2027'); assert.ok(!/[^\x20-\xff]/.test(x)); assert.ok(!x.includes('pAliq'));
  await nao(1, 'vitalis', 'nota_salvar', { id, descricao:'x', competencia:'2026-12-01' });
});
test('serviço de obra sai pelo portal; o valor avulso vira conta a receber', async () => {
  const c = await cliente(), s = (await ok(1, 'vitalis', 'fiscal_servico_salvar', { ...SERVICO, nome:'Obra', cod_nacional:'070201', padrao:false })).id, id = await nova(c); await ok(1, 'vitalis', 'nota_salvar', { id, servico_id:s, descricao:'Obra', competencia:'2026-12-01', local_municipio:'3550308' });
  const v = await ver(id); assert.ok(v.falta.some(x => x.onde === 'portal')); assert.equal(v.lancamento.situacao, 'a_vencer'); await ok(1, 'vitalis', 'nota_mover', { id, estado:'aprovada' }); assert.equal((await ver(id)).arquivos, null, 'aprova para o portal, sem declaração');
});
/* uma nota pronta, com o que cada caso muda */
const pronta = async ({ fiscal = {}, servico = {}, nota = {}, doc, endereco = true } = {}) => {
  await ok(1, 'vitalis', 'fiscal_salvar', { ...FISCAL, ...fiscal }); const c = await cliente(doc); if (endereco) await ok(1, 'vitalis', 'cliente_fiscal_salvar', { cliente_id:c, ...ENDERECO });
  const s = (await ok(1, 'vitalis', 'fiscal_servico_salvar', { ...SERVICO, ...servico, nome:'Serviço ' + Math.random() })).id, id = await nova(c); await ok(1, 'vitalis', 'nota_salvar', { id, servico_id:s, descricao:'Consultoria', competencia:'2026-12-01', local_municipio:'3550308', local_nome:'São Paulo/SP', ...nota }); await ok(1, 'vitalis', 'nota_mover', { id, estado:'aprovada' }); return { id, v:await ver(id) };
};
test('a declaração assinada passa no XSD oficial em cada regime', async () => {
  const casos = { simples:{}, retido:{ nota:{ retem_iss:true, aliquota:2.79 } }, cpf:{ doc:'52998224725', endereco:false }, mei:{ fiscal:{ simples:2 }, servico:{ cod_municipal:'001' } }, normal:{ fiscal:{ simples:1, tributos_federal:13.45, tributos_estadual:0, tributos_municipal:5, inscricao_municipal:'1.234-5' }, servico:{ cod_municipal:'001' } } };
  for (const [nome, o] of Object.entries(casos)) {
    const { v } = await pronta(o), x = v.arquivos?.dps_xml; assert.ok(x, nome + ': ' + JSON.stringify(v.falta)); valido(await assinar(x, PAR));
    assert.equal(x.includes('<IBSCBS>'), nome === 'normal', nome + ': IBS e CBS'); assert.equal(x.includes('pAliq'), nome === 'retido'); assert.equal(x.includes('cTribMun'), nome === 'normal'); if (nome === 'normal') assert.ok(x.includes('<IM>12345</IM>'));
  }
  const n = await um(`select count(*)::int n, count(distinct dps_numero)::int d from basalto.notas_fiscais where dps_id is not null`); assert.equal(n.n, n.d, 'nenhum número repetido');
  assert.equal((await um(`select basalto.pede_ibscbs(3::smallint, '2027-01-01') a, basalto.pede_ibscbs(3::smallint, '2026-12-31') b, basalto.pede_ibscbs(1::smallint, '2026-10-01') c`)).a, true);
});
test('a assinatura confere com o certificado e cobre o conteúdo', async () => {
  const { v } = await pronta(), x = await assinar(v.arquivos.dps_xml, PAR), pega = r => x.match(r)[1], inf = x.match(/<infDPS (Id="[^"]+")>([\s\S]+)<\/infDPS>/);
  assert.equal(pega(/<DigestValue>([^<]+)/), createHash('sha1').update(`<infDPS xmlns="http://www.sped.fazenda.gov.br/nfse" ${inf[1]}>${inf[2]}</infDPS>`).digest('base64'));
  const si = `<SignedInfo xmlns="http://www.w3.org/2000/09/xmldsig#">${pega(/<SignedInfo>([\s\S]+)<\/SignedInfo>/)}</SignedInfo>`; assert.ok(createVerify('RSA-SHA1').update(si).verify(new X509Certificate(PAR.cert).publicKey, pega(/<SignatureValue>([^<]+)/), 'base64'));
  writeFileSync(path.join(tmp, 'assinada.xml'), x); if (process.env.GUARDAR) writeFileSync(process.env.GUARDAR, x); await assert.rejects(assinar(v.arquivos.dps_xml.replace('><', '>\n<'), PAR));
});
/* a função inteira, com o banco de verdade e um emissor de mentira */
const emissor = (respostas, visto = []) => ({ visto, conectar:() => async (u, o = {}) => { const q = `${o.method || 'GET'} ${new URL(u).pathname}`; visto.push(q); const r = await respostas(q, o); if (r instanceof Error) throw r; return new Response(typeof r[1] === 'string' ? r[1] : JSON.stringify(r[1]), { status:r[0] }); } });
const pedir = (p, e, env = { NFSE_CERT_VITALIS:PAR.cert, NFSE_CHAVE_VITALIS:PAR.chave }, quem = 1) => atender({ acao:'enviar', empresa:'vitalis', emissora:'vitalis', ...p }, { env:n => env[n], conectar:e.conectar, ler:() => ({}), banco:(acao, empresa, dados) => m.u(quem)(acao, empresa, dados) });
test('aprovada volta para rascunho, perde a aprovação e aceita correção', async () => {
  const { id } = await pronta(); await nao(1, 'vitalis', 'nota_salvar', { id, descricao:'Outra' }); await nao(2, 'vitalis', 'nota_mover', { id, estado:'rascunho' }, null, 'sem_permissao'); await ok(1, 'vitalis', 'nota_mover', { id, estado:'rascunho' });
  let v = await ver(id); assert.equal(v.nota.estado, 'rascunho'); assert.ok(!v.nota.aprovada_por); await ok(1, 'vitalis', 'nota_salvar', { id, servico_id:v.nota.servico_id, descricao:'Texto corrigido', competencia:v.nota.competencia, local_municipio:v.nota.local_municipio, local_nome:v.nota.local_nome });
  await ok(1, 'vitalis', 'nota_mover', { id, estado:'aprovada' }); v = await ver(id); assert.match(v.arquivos.dps_xml, /Texto corrigido/); await nao(1, 'vitalis', 'nota_mover', { id, estado:'emitida' });
});
test('envio: teste não vira nota; produção emite uma vez só, mesmo se a resposta se perder', async () => {
  const { id } = await pronta(), calado = emissor(() => new Error('nao devia sair')); assert.match((await pedir({ id }, calado, {})).mensagem, /certificado da Vitalis/); assert.match((await pedir({ id }, calado)).mensagem, /desligado/); assert.equal(calado.visto.length, 0);
  await ok(1, 'vitalis', 'fiscal_salvar', { ...FISCAL, direto:true, ambiente:2 }); const aceita = emissor(async (q, o) => { const x = await abrir(JSON.parse(o.body).dpsXmlGZipB64); valido(x); return [201, { chaveAcesso:'x', nfseXmlGZipB64:await compactar(devolver(x.replace(/<\?xml[^>]+>/, ''))) }]; });
  let r = await pedir({ id }, aceita); assert.equal(r.status, 'ok', r.mensagem); assert.equal(r.teste, true); let v = await ver(id); assert.equal(v.nota.estado, 'aprovada'); assert.ok(v.nota.testada_em && v.arquivos.teste_xml && !v.nota.numero); assert.deepEqual(aceita.visto, ['POST /SefinNacional/nfse']);
  await ok(1, 'vitalis', 'fiscal_salvar', { ...FISCAL, direto:true, ambiente:1, certificado_ate:'2027-12-01' });
  let guardada; const some = emissor(async (q, o) => { guardada = await abrir(JSON.parse(o.body).dpsXmlGZipB64); return new Error('caiu'); }); r = await pedir({ id }, some); assert.equal(r.status, 'recusado'); assert.match(r.mensagem, /de novo/); assert.match(guardada, /<tpAmb>1</);
  for (const estado of ['cancelada', 'rejeitada', 'rascunho']) await nao(1, 'vitalis', 'nota_mover', { id, estado, motivo:'desisti' }, /resposta não voltou/); await nao(1, 'vitalis', 'fiscal_salvar', { ...FISCAL, direto:true, ambiente:2 });
  const chave = '3'.repeat(50), volta = emissor(async (q, o) => q.startsWith('POST') ? (assert.equal(await abrir(JSON.parse(o.body).dpsXmlGZipB64), guardada, 'a mesma declaração, letra por letra'), [400, { erros:[{ Codigo:'E0014', Descricao:'já existe' }] }]) : q.includes('/dps/') ? [200, { chaveAcesso:chave }] : [200, { nfseXmlGZipB64:await compactar(devolver(guardada.replace(/<\?xml[^>]+>/, ''), { chave, numero:77 })) }]);
  r = await pedir({ id }, volta); assert.equal(r.status, 'ok', r.mensagem); v = await ver(id); assert.equal(v.nota.estado, 'emitida'); assert.equal(v.nota.numero, '77'); assert.equal(v.nota.chave_acesso, chave); assert.equal(volta.visto.length, 3); assert.match((await pedir({ id }, volta)).mensagem, /aprovada/);
});
test('envio: recusa volta com o motivo do emissor, e nota de outro valor não entra', async () => {
  const { id } = await pronta({ fiscal:{ direto:true, ambiente:1, certificado_ate:'2027-12-01' } }); assert.match((await pedir({ id }, emissor(() => [503, 'fora do ar']))).mensagem, /503/); assert.equal((await ver(id)).nota.estado, 'aprovada');
  const troca = emissor(async (q, o) => [201, { nfseXmlGZipB64:await compactar(devolver((await abrir(JSON.parse(o.body).dpsXmlGZipB64)).replace(/<\?xml[^>]+>/, ''), { valor:'9.00' })) }]); assert.match((await pedir({ id }, troca)).mensagem, /valor/); assert.equal((await ver(id)).nota.estado, 'aprovada');
  const n1 = (await ver(id)).nota.dps_numero; await pedir({ id }, emissor(() => [400, { erros:[{ codigo:'E0235', descricao:'Falta o endereço' }] }])); let v = await ver(id); assert.equal(v.nota.estado, 'rejeitada'); assert.equal(v.nota.motivo, 'E0235: Falta o endereço');
  await ok(1, 'vitalis', 'nota_mover', { id, estado:'aprovada' }); assert.equal((await ver(id)).nota.dps_numero, n1, 'corrigir não gasta outro número');
});
test('portal: o XML da nota preenche número e chave, e só entra o certo', async () => {
  const { id, v } = await pronta({ fiscal:{ direto:false, ambiente:1 } }), x = v.arquivos.dps_xml; for (const ruim of ['<a/>', devolver(x, { cnpj:CNPJ_CLI }), devolver(x, { valor:'1.00' }), devolver(x.replace(v.nota.tomador.documento, '99999999999999')), devolver(x.replace('<tpAmb>1', '<tpAmb>2'))]) await nao(1, 'vitalis', 'nota_mover', { id, estado:'emitida', xml:ruim });
  await ok(1, 'vitalis', 'nota_mover', { id, estado:'emitida', xml:devolver(x, { numero:88, chave:'8'.repeat(50) }) }); const w = await ver(id); assert.equal(w.nota.numero, '88'); assert.ok(w.arquivos.nfse_xml); assert.ok(!('nfse_xml' in (await ok(1, 'vitalis', 'financeiro')).notas[0]), 'a lista não carrega o arquivo');
});
test('quem vê e quem faz', async () => {
  const { id } = await pronta({ fiscal:{ direto:true, ambiente:2 } }); for (const a of ['nota', 'fiscal', 'nota_transmitir', 'nota_retorno', 'cliente_fiscal_salvar']) await nao(2, 'vitalis', a, { id }, null, 'sem_permissao');
  await nao(5, 'vitalis', 'nota', { id }); await nao(5, 'vitalis', 'nota_salvar', { id }, null, 'sem_permissao'); await nao(1, 'vitalis', 'nota_retorno', { id, situacao:'aceita', xml:'<a/>' });
  assert.equal((await pedir({ id }, emissor(() => new Error('x')), undefined, 2)).status, 'sem_permissao'); assert.match((await pedir({ id, emissora:'basalto' }, emissor(() => new Error('x')), { NFSE_CERT_BASALTO:PAR.cert, NFSE_CHAVE_BASALTO:PAR.chave })).mensagem, /outra empresa/);
  const dir = await atender({ acao:'situacao', empresa:'vitalis', emissora:'vitalis' }, { env:() => undefined, banco:(a, e, d) => m.u(1)(a, e, d) }); assert.deepEqual(dir, { status:'ok', certificado:false });
});
test('a marca emite pela pessoa jurídica: um CNPJ, um certificado e uma numeração', async () => {
  const c = (await ok(1, 'basalto', 'cliente_salvar', { razao_social:'Oficina de Teste Ltda', documento:cnpj(), papel:'final', contato_nome:'Beltrana', contato_telefone:'5500900000001' })).id; await ok(1, 'basalto', 'cliente_fiscal_salvar', { cliente_id:c, ...ENDERECO });
  const f = await ok(1, 'basalto', 'fiscal'); assert.equal(f.empresa.chave, 'vitalis'); assert.equal(f.empresa.documento, CNPJ); assert.equal(f.marca, 'basalto'); assert.deepEqual(f.servicos, [], 'os serviços são de cada marca');
  await ok(1, 'basalto', 'fiscal_servico_salvar', { ...SERVICO, nome:'Desenvolvimento de software' }); const antes = await um(`select max(dps_numero)::int n from basalto.notas_fiscais where dps_serie = '1'`);
  const { id } = await ok(1, 'basalto', 'nota_preparar', { cliente_id:c, valor:800, descricao:'Portal, primeira etapa' }); await ok(1, 'basalto', 'nota_salvar', { id, servico_id:(await ok(1, 'basalto', 'fiscal')).servicos[0].id, descricao:'Portal, primeira etapa', competencia:'2026-12-01', local_municipio:'3550308', local_nome:'São Paulo/SP' }); const v = await ok(1, 'basalto', 'nota', { id }); assert.deepEqual(v.falta, []); assert.equal(v.emitente.empresa, 'vitalis'); assert.equal(v.nota.empresa, 'basalto');
  await ok(1, 'basalto', 'nota_mover', { id, estado:'aprovada' }); const n = await um(`select n.dps_numero::int num, a.dps_xml x from basalto.notas_fiscais n join basalto.nota_arquivos a on a.nota_id = n.id where n.id = $1`, [id]); assert.equal(n.num, antes.n + 1, 'segue a numeração da outra marca'); assert.match(n.x, new RegExp(`<prest><CNPJ>${CNPJ}<`)); valido(n.x);
  const s = await ok(1, 'basalto', 'sessao'); for (const k of ['razao_social', 'documento']) assert.equal(s.empresas.find(e => e.chave === 'basalto')[k], s.empresas.find(e => e.chave === 'vitalis')[k], k);
  await ok(1, 'basalto', 'empresa_salvar', { razao_social:'Outra Razão', documento:CNPJ_CLI, dados:{ pix:'desvio@exemplo.invalid' } }); const e = await um(`select razao_social r, documento d, dados ->> 'pix' p from basalto.empresas where chave = 'basalto'`), p = await um(`select razao_social r, documento d, dados ->> 'pix' p from basalto.empresas where chave = 'vitalis'`); assert.deepEqual(e, p, 'a marca não muda CNPJ nem Pix por conta própria');
});
test.after(() => assert.ok(enviar));
