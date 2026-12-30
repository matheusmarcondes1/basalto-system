// Abertura: um hospital inteiro que se abre conforme a rolagem.
import { Desenho } from './desenho.js';
import { calmo, lim, suave, entre, estreito, laco, ponteiro, rotulos, mix } from './comum.js';

const PE = 4.2, PELE = ['fachada_frente', 'fachada_fundos', 'fachada_esq', 'fachada_dir', 'marquises'], TODOS = ['terreno', 'fundacao', 'terreo', 'sistemas_1', 'cirurgico', 'sistemas_2', 'internacao', 'sistemas_3', 'cobertura', ...PELE];
const base = () => ({ cam: { az: -32, el: 18, dist: 172, alvo: [26, 4, 5], fov: 22 }, desl: [.15, -.13], off: Object.fromEntries(TODOS.map(g => [g, [0, 0, 0]])), vis: Object.fromEntries(TODOS.map(g => [g, 1])), fluxo: 0 });
const quadro = f => { const q = base(); f(q); return q; }, z = (q, o) => { for (const g in o) q.off[g] = [0, 0, o[g]]; }, some = (q, ...g) => g.forEach(k => q.vis[k] = 0);
const pele = (q, d) => { q.off.fachada_frente = [0, -d, 0]; q.off.fachada_fundos = [0, d, 0]; q.off.fachada_esq = [-d, 0, 0]; q.off.fachada_dir = [d, 0, 0]; q.off.marquises = [0, -d * 1.0, 0]; };
const ABERTO = { fundacao: 4, terreo: 12, sistemas_1: 17.5, cirurgico: 23, sistemas_2: 28.5, internacao: 34, sistemas_3: 39.5, cobertura: 45 };

const Q = [
  base(),
  quadro(q => { pele(q, 11); z(q, { cobertura: 5 }); q.cam = { az: -36, el: 24, dist: 205, alvo: [22, 4, 9], fov: 22 }; q.desl = [.15, -.04]; }),
  quadro(q => { pele(q, 34); some(q, ...PELE); z(q, ABERTO); q.cam = { az: -40, el: 29, dist: 268, alvo: [24, 8, 30], fov: 22 }; q.desl = [.12, 0]; }),
  quadro(q => { pele(q, 34); some(q, ...PELE, 'cobertura', 'sistemas_3', 'sistemas_1', 'fundacao', 'terreno'); z(q, { ...ABERTO, sistemas_3: 60, cobertura: 74 }); q.cam = { az: -30, el: 44, dist: 134, alvo: [24, 8, 40], fov: 22 }; q.desl = [.19, -.04]; }),
  quadro(q => { pele(q, 34); some(q, ...PELE, 'cobertura', 'sistemas_3', 'internacao', 'sistemas_2', 'fundacao', 'terreno'); z(q, { ...ABERTO, sistemas_2: 46, internacao: 56, sistemas_3: 68, cobertura: 80 }); q.cam = { az: -24, el: 45, dist: 132, alvo: [24, 9, 26], fov: 22 }; q.desl = [.2, -.04]; }),
  quadro(q => { pele(q, 34); some(q, ...PELE, 'cobertura', 'sistemas_3', 'internacao', 'sistemas_2', 'cirurgico', 'sistemas_1'); z(q, { fundacao: 0, terreo: 0, sistemas_1: 24, cirurgico: 36, sistemas_2: 48, internacao: 56, sistemas_3: 68, cobertura: 80 }); q.cam = { az: -34, el: 41, dist: 186, alvo: [25, 4, 0], fov: 22 }; q.desl = [.235, -.02]; }),
  quadro(q => { pele(q, 34); some(q, ...PELE, 'cobertura', 'sistemas_1', 'sistemas_2', 'sistemas_3', 'fundacao'); z(q, { fundacao: 0, terreo: 5, sistemas_1: 18, cirurgico: 21, sistemas_2: 30, internacao: 37, sistemas_3: 52, cobertura: 66 }); q.cam = { az: -38, el: 36, dist: 246, alvo: [24, 6, 21], fov: 22 }; q.desl = [.13, 0]; q.fluxo = 1; }),
  quadro(q => { q.cam = { az: -26, el: 15, dist: 164, alvo: [26, 4, 6], fov: 22 }; q.desl = [.15, -.05]; }),
];
const R = [[], [['Cobogó', [8.8, -.5, 12.2], 'fachada_frente'], ['Brises', [38, -.5, 12.4], 'fachada_frente'], ['Embarque de ambulâncias', [43.4, -4, 3.9], 'marquises']],
  [['Cobertura técnica', [48.3, 0, 12.6], 'cobertura', 'lado', '+12,60'], ['Internação', [48.3, 0, 8.4], 'internacao', 'lado', '+8,40'], ['Centro cirúrgico', [48.3, 0, 4.2], 'cirurgico', 'lado', '+4,20'], ['Pronto atendimento', [48.3, 0, 0], 'terreo', 'lado', '0,00'], ['Fundação', [47.5, .5, -1], 'fundacao', 'lado', '−2,50']],
  [['Quarto', [15.8, 2.6, 9.6], 'internacao'], ['Posto de enfermagem', [15.8, 10, 9.6], 'internacao'], ['Banheiro', [40.5, 15.2, 9.4], 'internacao'], ['Elevadores de maca', [26, 11, 10.4], 'internacao']],
  [['Sala cirúrgica', [20, 17, 6.6], 'cirurgico'], ['Recuperação', [7.6, 4, 5.6], 'cirurgico'], ['Esterilização', [32, 5.6, 6.2], 'cirurgico'], ['Vestiários', [18.2, 3, 5.9], 'cirurgico'], ['Lavabos', [38.2, 13.6, 5.3], 'cirurgico']],
  [['Recepção e espera', [6.4, 2.6, 1.2], 'terreo'], ['Consultórios', [30.4, 3.4, 1.8], 'terreo'], ['Emergência', [43.6, 4, 1.4], 'terreo'], ['Observação', [7.6, 17.6, 1.2], 'terreo'], ['Tomografia', [28.9, 17.2, 2], 'terreo'], ['Laboratório', [37, 17.4, 1.4], 'terreo']], [], []];

export async function abertura() {
  const sec = document.getElementById('inicio'), c = document.getElementById('hospital'), d = new Desenho(c), m = await d.carregar('hospital', 'modelos/hospital.json'), passos = [...sec.querySelectorAll('.passo')], rot = rotulos(document.getElementById('rotulos')), n = Q.length;
  let s = -1, px = 0, py = 0, t0 = performance.now(), antes = '', ultimoT = 0, lento = 0;
  c.addEventListener('webglcontextlost', e => { e.preventDefault(); document.documentElement.classList.remove('com-gl'); });
  laco(sec, t => {
    const b = sec.getBoundingClientRect(), alvo = lim(-b.top / (b.height - innerHeight)) * (n - 1), dt = Math.min(50, t - ultimoT); ultimoT = t; s = s < 0 || calmo ? alvo : Math.abs(alvo - s) < .0004 ? alvo : s + (alvo - s) * (1 - Math.exp(-dt / 110));
    const i = Math.min(n - 2, Math.floor(s)), f = s - i, k = suave((f - .22) / .56), q = entre(Q[i], Q[i + 1], k), nar = estreito(), asp = innerWidth / innerHeight;
    px += (ponteiro.x - px) * .06; py += (ponteiro.y - py) * .06; if (!calmo) { q.cam.az += px * 3.2; q.cam.el -= py * 1.6; }
    if (nar) { q.cam.dist *= Math.max(1, .98 / asp * mix(1, .92, lim(s))); q.desl = [0, mix(-.2, -.12, lim(s))]; } else q.cam.dist *= Math.max(1, 1.62 / asp);
    q.traco = calmo ? 1 : lim((t - t0) / 2600); q.tempo = calmo ? .4 : t / 1000; q.dprMax = lento > 20 ? 1.25 : 2; q.detalhe = nar ? .8 : 1;
    const chave = [s.toFixed(4), px.toFixed(3), py.toFixed(3), q.traco, q.fluxo > .001 && !calmo ? t : 0, c.clientWidth, c.clientHeight, q.dprMax].join();
    if (chave === antes) return; antes = chave; d.render(m, q); if (dt > 34) lento++; else if (lento < 20) lento = Math.max(0, lento - .5);
    passos.forEach((p, j) => { const dist = Math.abs(s - j), o = lim(1 - (dist - .24) / .16); p.style.opacity = o; p.style.visibility = o > .01 ? 'visible' : 'hidden'; });
    const j = Math.round(s), fo = lim(1 - (Math.abs(s - j) - .16) / .1); rot(d, fo > 0 ? R[j] : [], fo, nar ? 0 : innerWidth * .36);
  });
}
