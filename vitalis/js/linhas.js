// Linhas de atuação: cada edifício se abre enquanto o texto dele passa pela tela.
import { Desenho } from './desenho.js';
import { calmo, lim, suave, mix, estreito, laco, ponteiro, rotulos } from './comum.js';

// alvo, distância e quanto cada grupo se desloca com a vista aberta
const V = {
  cirurgico: { arq: 'hospital', so: ['cirurgico', 'sistemas_2'], alvo: [24, 10, 8], dist: 158, az: -34, el: 33, abre: { cirurgico: [0, 0, -3], sistemas_2: [0, 0, 9] }, rot: [['Ar, gases e energia', [48, 13, 7.2], 'sistemas_2', 'cima'], ['Salas cirúrgicas', [20, 17, 6.4], 'cirurgico', 'cima']] },
  clinica: { alvo: [11, 7, 3], dist: 84, az: -36, el: 32, abre: { piso: [0, 0, -5], equipamentos: [0, 0, -5], paredes: [0, 0, -.6], forro: [0, 0, 3.6], sistemas: [0, 0, 6.6], cobertura: [0, 0, 11] }, rot: [['Cobertura', [22, 0, 4.6], 'cobertura', 'lado'], ['Instalações', [20.2, 2.2, 3.1], 'sistemas', 'lado'], ['Forro', [22, 0, 2.8], 'forro', 'lado'], ['Paredes', [22, 5.7, 1.3], 'paredes', 'lado'], ['Layout', [22, 0, 0], 'piso', 'lado']] },
  laboratorio: { alvo: [9, 6, 3], dist: 72, az: -34, el: 32, abre: { piso: [0, 0, -4.6], equipamentos: [0, 0, -4.6], paredes: [0, 0, -.5], forro: [0, 0, 3.2], sistemas: [0, 0, 6], cobertura: [0, 0, 10] }, rot: [['Cobertura', [18, 0, 4.7], 'cobertura', 'lado'], ['Ar e exaustão', [15.5, 2, 3.2], 'sistemas', 'lado'], ['Forro', [18, 0, 2.8], 'forro', 'lado'], ['Barreiras', [11.7, 0, 1.5], 'paredes', 'lado'], ['Bancadas', [18, 0, 0], 'piso', 'lado']] },
  farmacia: { alvo: [9.5, 6, 3], dist: 76, az: -36, el: 32, abre: { piso: [0, 0, -4.8], equipamentos: [0, 0, -4.8], paredes: [0, 0, -.5], forro: [0, 0, 3.2], sistemas: [0, 0, 6], cobertura: [0, 0, 10] }, rot: [['Cobertura', [19, 0, 4.5], 'cobertura', 'lado'], ['Ar e exaustão', [17.3, 5.8, 3.3], 'sistemas', 'lado'], ['Forro', [19, 0, 2.6], 'forro', 'lado'], ['Laboratórios', [17, 4.7, 1.2], 'paredes', 'lado'], ['Loja e apoio', [19, 0, 0], 'piso', 'lado']] },
  logistica: { alvo: [24, 5, 7], dist: 206, az: -34, el: 30, abre: { armazenagem: [0, 0, 0], estrutura: [0, 0, 7], vedacao: [-5, 9, 0], docas: [0, -4.4, 0], sala: [8, 0, 0], trelicas: [0, 0, 13], telhas: [0, 0, 20] }, rot: [['Cobertura', [45.2, 15, 12], 'telhas', 'lado'], ['Treliças', [48, 0, 10.4], 'trelicas', 'lado'], ['Área controlada', [40, 6, 3], 'sala', 'cima'], ['Docas', [4, 0, 4.6], 'docas', 'cima']] },
  industria: { alvo: [18, 9, 6], dist: 150, az: -34, el: 31, abre: { processo: [0, 0, 0], divisorias: [0, 0, 5], vedacao: [-3, 5, 0], estrutura: [0, 0, 11], utilidades: [0, 0, 13], cobertura: [0, 0, 19] }, rot: [['Cobertura', [36, 0, 7.6], 'cobertura', 'lado'], ['Utilidades', [34, 7.4, 5.4], 'utilidades', 'lado'], ['Barreiras', [27.1, 2, 2.8], 'divisorias', 'lado'], ['Processo', [11, 6, 1.4], 'processo', 'cima']] },
  publico: { alvo: [19, 4, 7], dist: 156, az: -32, el: 26, abre: { terreo: [0, 0, 0], superior: [0, 0, 8], fachada: [0, -6, 8], cobertura: [0, 0, 18] }, rot: [['Cobertura', [39, 0, 8.5], 'cobertura', 'lado'], ['Administração', [39, 0, 4.6], 'superior', 'lado'], ['Brises', [6, -.8, 8], 'fachada', 'cima'], ['Atendimento', [39, 0, .4], 'terreo', 'lado']] },
  detalhe: { alvo: [2.9, 2.7, 3.1], dist: 43, az: -38, el: 25, abre: { fundacao: [0, 0, -1.4], piso: [0, 0, 0], estrutura: [0, 0, .5], alvenaria: [0, 1.2, .5], isolamento: [0, .5, .5], hidraulica: [0, .1, .5], eletrica: [0, 0, .5], revestimento: [0, -.7, .5], forro: [0, 0, 2.2], laje: [0, 0, 3.4], isolamento_c: [0, 0, 4], impermeabilizacao: [0, 0, 4.6], protecao: [0, 0, 5.2] }, rot: [['Impermeabilização', [4, .2, 5.2], 'impermeabilizacao', 'lado'], ['Laje', [5.6, .2, 4.9], 'laje', 'lado'], ['Forro e instalações', [5.5, .2, 3.9], 'forro', 'lado'], ['Alvenaria', [3.7, 4.8, 1.6], 'alvenaria', 'lado'], ['Piso', [5.5, .2, .1], 'piso', 'lado'], ['Fundação', [5.6, .2, -1.5], 'fundacao', 'lado']] },
};

export async function linhas() {
  const sec = document.querySelector('.linhas-corpo'), c = document.getElementById('linha'), arts = [...sec.querySelectorAll('article')], d = new Desenho(c, { fundo: '#F6F8FB' }), rot = rotulos(document.getElementById('rotulos-linha'));
  let ativo = -1, traco = 0, px = 0, antes = '', ult = 0, ab = 0;
  const pega = i => { const k = arts[i]?.dataset.linha; if (!k) return; const a = V[k].arq || k; const m = d.modelos[a]; if (!m) d.carregar(a, `modelos/${a}.json`).catch(e => console.warn(e)); return m?.grupos ? m : null; };
  laco(sec, t => {
    const nar = estreito(), meio = nar ? innerHeight * .66 : innerHeight * .5, dt = Math.min(50, t - ult); ult = t; let i = arts.findIndex(a => { const b = a.getBoundingClientRect(); return b.top <= meio && b.bottom > meio; }); if (i < 0) i = arts[0].getBoundingClientRect().top > meio ? 0 : arts.length - 1;
    if (i !== ativo) { ativo = i; traco = calmo ? 1 : 0; antes = ''; ab = 0; arts.forEach((a, j) => a.classList.toggle('ativo', j === i)); }
    const m = pega(i); pega(i + 1); if (!m) return;
    const v = V[arts[i].dataset.linha], b = arts[i].getBoundingClientRect(), p = lim((meio - b.top) / b.height), alvo = suave((p - .14) / .42); ab = calmo ? alvo : ab + (alvo - ab) * (1 - Math.exp(-dt / 100)); traco = Math.min(1, traco + dt / 900); px += (ponteiro.x - px) * .06;
    const s = { cam: { az: v.az + (p - .5) * 16 + (calmo ? 0 : px * 3), el: v.el, dist: v.dist * mix(.88, 1.12, ab) * Math.max(1, 1.12 / (c.clientWidth / c.clientHeight)), alvo: v.alvo, fov: 22 }, desl: [0, 0], off: {}, vis: {}, traco };
    m.grupos.forEach(g => { s.off[g] = (v.abre[g] || [0, 0, 0]).map(x => x * ab); s.vis[g] = v.so && !v.so.includes(g) ? 0 : 1; });
    const chave = [i, p.toFixed(4), ab.toFixed(4), traco, px.toFixed(3), c.clientWidth, c.clientHeight].join(); if (chave === antes) return; antes = chave; d.render(m, s); rot(d, ab > .6 && !nar ? v.rot : [], lim((ab - .6) / .3));
  });
}
