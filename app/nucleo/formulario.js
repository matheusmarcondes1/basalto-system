/* ============================================================
   FORMULÁRIO
   Uma folha com campos, montada a partir de uma lista. O banco valida; a
   recusa volta para o campo certo.

   folhaDe({ titulo, subtitulo, campos, valores, botao, acao, fixos, ok,
             aoSalvar, aoMudar, perigo, confirma })

   campo: { id, nome, tipo, valor, opcoes, ajuda, opcional, exemplo, linhas,
            se:v => bool }
   tipo: texto (o normal), numero, dinheiro, percentual, data, hora, area,
         escolha, varias, sim, email, telefone, endereco, linhas (uma por
         linha, vira lista), cidade (lista do IBGE; devolve { codigo, nome, uf,
         rotulo }), arquivo (devolve o arquivo) e titulo (só separa).
   ============================================================ */
const lerNumero = v => { v = String(v ?? '').trim().replace(/[R$\s%]/g, ''); if (!v) return null; if (v.includes(',')) v = v.replace(/\./g, '').replace(',', '.'); const n = Number(v); return Number.isFinite(n) ? n : NaN; };
const TIPOS = { data:'date', hora:'time', email:'email', telefone:'tel', endereco:'url', senha:'password' };
function campoHtml(c, v) {
  const id = 'f-' + c.id, base = { id, rotulo:c.nome, ajuda:c.ajuda, opcional:c.opcional, info:c.info, exemplo:c.exemplo };
  if (c.tipo === 'titulo') return `<h3 class="f-titulo">${esc(c.nome)}</h3>${c.ajuda ? `<p class="n-ajuda">${esc(c.ajuda)}</p>` : ''}`;
  if (c.tipo === 'nota') return UI.nota(c.tom || '', esc(c.nome));
  if (c.tipo === 'escolha') return UI.campo({ ...base, valor:v ?? '', opcoes:c.opcoes });
  if (c.tipo === 'varias') return `<fieldset class="fld f-varias" id="${id}"><legend>${esc(c.nome)}${c.opcional ? ' <span class="n-opcional">opcional</span>' : ''}</legend>${UI.escolhas({ nome:id, itens:c.opcoes, valor:lista(v), varias:true, rotulo:c.nome })}<p class="n-erro" id="${id}-er"></p></fieldset>`;
  if (c.tipo === 'sim') return `<div class="fld"><label class="check"><input type="checkbox" id="${id}"${v ? ' checked' : ''}><span>${esc(c.nome)}</span></label>${c.ajuda ? `<p class="n-ajuda">${esc(c.ajuda)}</p>` : ''}<p class="n-erro" id="${id}-er"></p></div>`;
  if (c.tipo === 'area' || c.tipo === 'linhas') return UI.campo({ ...base, valor:c.tipo === 'linhas' ? lista(v).join('\n') : v, linhas:c.linhas || 4 });
  if (c.tipo === 'dinheiro') return UI.campo({ ...base, valor:v == null || v === '' ? '' : Number(v).toLocaleString('pt-BR', { minimumFractionDigits:2 }), exemplo:c.exemplo || '0,00', extra:{ inputmode:'decimal' } });
  if (c.tipo === 'percentual') return UI.campo({ ...base, valor:v == null || v === '' ? '' : String(+(v * 100).toFixed(2)).replace('.', ','), extra:{ inputmode:'decimal' } });
  if (c.tipo === 'cidade') return UI.campo({ ...base, valor:'', exemplo:c.exemplo || 'Comece a escrever', extra:{ list:id + '-l', autocomplete:'off', 'data-cidade':v || '' } }) + `<datalist id="${id}-l"></datalist>`;
  if (c.tipo === 'arquivo') return UI.campo({ ...base, tipo:'file', extra:{ accept:c.aceita || '' } });
  if (c.tipo === 'numero') return UI.campo({ ...base, valor:v == null ? '' : String(v).replace('.', ','), extra:{ inputmode:'decimal' } });
  return UI.campo({ ...base, tipo:TIPOS[c.tipo] || 'text', valor:c.tipo === 'hora' && v ? String(v).slice(0, 5) : v, extra:{ ...(c.extra || {}), autocomplete:c.auto || 'off' } });
}
function lerCampo(c, raiz) {
  const el = raiz.querySelector('#f-' + c.id); if (!el) return undefined;
  if (c.tipo === 'sim') return el.checked;
  if (c.tipo === 'varias') return [...el.querySelectorAll('input:checked')].map(x => x.value);
  if (c.tipo === 'arquivo') return el.files[0] || null;
  if (c.tipo === 'cidade') { const x = el.value.trim(); if (!x) return null; const m = acharCidade(x); if (!m) throw { campo:c.id, message:'Escolha a cidade na lista.' }; return m; }
  const v = el.value.trim();
  if (c.tipo === 'linhas') return v.split('\n').map(x => x.trim()).filter(Boolean);
  if (['numero', 'dinheiro', 'percentual'].includes(c.tipo)) { const n = lerNumero(v); if (Number.isNaN(n)) throw { campo:c.id, message:'Escreva um número.' }; return n == null ? null : c.tipo === 'percentual' ? +(n / 100).toFixed(6) : n; }
  return v === '' ? null : v;
}
/* cidade: a pessoa escreve, a lista mostra as que combinam, e o código do IBGE vai junto */
let CIDADES = null;
const acharCidade = x => { const k = semAcento(x).replace(/\s*[/,-]\s*([a-z]{2})$/, '/$1'); return CIDADES?.porCodigo.get(x) || CIDADES?.porNome.get(k) || null; };
async function ligarCidades(form) {
  const els = [...form.querySelectorAll('[data-cidade]')]; if (!els.length) return;
  await biblioteca('dados/municipios.js'); if (!CIDADES) { const l = MUNICIPIOS.map(m => ({ ...m, rotulo:`${m.nome}/${m.uf}`, busca:semAcento(`${m.nome}/${m.uf}`) })); CIDADES = { l, porCodigo:new Map(l.map(m => [m.codigo, m])), porNome:new Map(l.map(m => [m.busca, m])) }; }
  for (const el of els) { const m = acharCidade(el.dataset.cidade), dl = form.querySelector(`#${el.id}-l`), encher = () => { const q = semAcento(el.value.trim()); dl.innerHTML = q.length < 2 ? '' : [...CIDADES.l.filter(x => x.busca.startsWith(q)), ...CIDADES.l.filter(x => !x.busca.startsWith(q) && x.busca.includes(q))].slice(0, 12).map(x => `<option value="${esc(x.rotulo)}">`).join(''); }; if (m && !el.value) el.value = m.rotulo; el.addEventListener('input', encher); }
}
function folhaDe({ titulo, subtitulo, campos, valores = {}, botao = 'Salvar', acao, fixos = {}, ok, aoSalvar, aoAbrir, confirma, perigo, larga, monta }) {
  const reais = campos.filter(Boolean), val = c => c.valor !== undefined ? c.valor : valores[c.id];
  const f = NRO.folha({ titulo, subtitulo, larga, persistente:false,
    corpoHtml:`<form id="f-form" novalidate>${reais.map(c => `<div data-c="${c.id || ''}">${campoHtml(c, val(c))}</div>`).join('')}<button type="submit" hidden></button></form>`,
    peHtml:`<button type="button" class="btn" data-fecha="">Cancelar</button><button type="button" class="btn ${confirma ? 'confirma' : perigo ? 'perigo solid' : 'solid'}" id="f-ok">${esc(botao)}</button>` });
  const form = f.querySelector('#f-form'), bok = f.querySelector('#f-ok'), ler = () => { const v = {}; for (const c of reais) if (c.id) { const el = form.querySelector(`[data-c="${c.id}"]`); if (el && !el.hidden) v[c.id] = lerCampo(c, form); } return v; };
  const acertar = () => { let v; try { v = Object.fromEntries(reais.filter(c => c.id).map(c => { try { return [c.id, lerCampo(c, form)]; } catch (e) { return [c.id, null]; } })); } catch (e) { return; } reais.forEach(c => { if (c.se) { const el = form.querySelector(`[data-c="${c.id || ''}"]`); if (el) el.hidden = !c.se(v); } }); };
  const enviar = () => NRO.ocupado(bok, async () => {
    form.querySelectorAll('[aria-invalid]').forEach(x => UI.erroNoCampo(x.id, '')); form.querySelectorAll('.n-erro').forEach(x => { x.textContent = ''; }); f.querySelector('.f-recusa')?.remove();
    try {
      const v = ler(), dados = { ...fixos, ...(monta ? await monta(v) : v) };
      const r = aoSalvar && !acao ? await aoSalvar(dados, f) : await api(acao, dados);
      if (r === false) return;
      f.close(); if (ok) NRO.recado(typeof ok === 'function' ? ok(r) : ok);
      if (acao && aoSalvar) await aoSalvar(r, dados); else if (acao) await atualizar();
    } catch (e) {
      if (!(e instanceof Recusa) && !e.campo) console.error(e);
      const alvo = e.campo && form.querySelector('#f-' + CSS.escape(e.campo));
      if (alvo && alvo.offsetParent !== null) UI.erroNoCampo('f-' + e.campo, e.message);
      else { const n = document.createElement('div'); n.className = 'f-recusa'; n.innerHTML = UI.nota('erro', esc(e.message || 'Não foi possível salvar.')); form.prepend(n); n.scrollIntoView({ block:'nearest' }); }
    }
  });
  form.addEventListener('submit', e => { e.preventDefault(); enviar(); }); form.addEventListener('input', acertar); form.addEventListener('change', acertar);
  bok.onclick = enviar; acertar(); ligarCidades(form).catch(e => NRO.recado(e.message, { erro:true })); aoAbrir?.(f, form);
  (form.querySelector('input:not([type=checkbox]):not([type=radio]),textarea,select'))?.focus({ preventScroll:true });
  return f;
}
/* pergunta curta com um campo, para motivo e prova */
const pedir = o => folhaDe(o);
