// O disco da marca como instrumento: as sete barras mudam de padrão a cada área de atuação.
import { calmo, lim, mix, suave, estreito, laco, medir } from './comum.js';
const COL = 66, SUB = 3, BARRAS = 7, h = (a, b = 0) => { const s = Math.sin(a * 91.7 + b * 47.3 + 1.9) * 43758.5453; return s - Math.floor(s); }, mod = (a, n) => ((a % n) + n) % n;
// cada padrão devolve [claridade, lava, altura, emenda] para barra b, coluna c (0..COL), sub-linha s e tempo t
const P = [
  // leitos: ocupado, livre, em higienização
  (b, c, s, t) => { const n = Math.floor(c / 6), v = h(n + Math.floor(t * .32 + h(n, b) * 9) * 7, b); return c % 6 === 5 ? [0, 0, 1, 0] : c % 6 === 0 ? [v > .34 ? .55 : .3, 0, 1, 1] : v < .13 ? [1, 1, 1, 1] : v < .34 ? [.17, 0, 1, 1] : [.94, 0, 1, 1]; },
  // esteiras: lotes de larguras diferentes, cada barra no seu ritmo
  (b, c, s, t) => { const v = (b % 2 ? -1 : 1) * (2.2 + h(b, 4) * 3.4), x = c - t * v, f = 11, n = Math.floor(x / f), q = x - n * f, l = 4 + h(n, b) * 5.5, a = lim(q + .5) * lim(l - q + .5); return [mix(.10, h(n, b + 9) > .5 ? .94 : .55, a), h(n, b + 3) > .86 ? a : 0, mix(.34, 1, a), 1]; },
  // portais: pessoas passam pelas barras, cada porta responde
  (b, c, s, t) => { const portas = [18 + (b % 3) * 3, 39 + (b % 2) * 5, 56], v = 7 + h(b) * 5; let cl = .13, lv = 0, al = .3; for (let n = 0; n < 3; n++) { const x = mod(t * v + n * 25 + h(b, n) * 14, COL + 14) - 7, neg = h(b * 3 + n, Math.floor((t * v + n * 25) / (COL + 14))) > .8, px = neg ? Math.min(x, portas[1] - 2) : x, a = lim(1.6 - Math.abs(c - px)); if (a > 0) { cl = Math.max(cl, a); al = Math.max(al, .3 + .7 * a); } portas.forEach((p, i) => { if (c === p) { const perto = lim(1 - Math.abs(px - p) / 5); cl = Math.max(cl, .5 + .4 * perto); al = neg && i === 1 && x > p - 3 ? 1 : 1 - .72 * perto; if (neg && i === 1 && perto > .3) lv = 1; } }); } return [cl, lv, al, 0]; },
  // lotes em processo: etapas vencidas, um desvio registrado
  (b, c, s, t) => { const et = Math.floor(c / 11), av = mod(t * .075 + h(b, 2), 1.25) * COL, feito = lim(av - c + .5), fim = c % 11 === 10; if (fim) return [0, 0, 1, 0]; const desv = h(et, b + 5) > .88; return [mix(.16, desv ? 1 : s === 1 ? .94 : .62, feito), desv ? feito : 0, 1, 1]; },
  // jornada: um percurso contínuo que serpenteia da chegada à alta
  (b, c, s, t) => { const pos = b * COL + (b % 2 ? COL - c : c), tot = BARRAS * COL, x = mod(t * 26, tot * 1.18), a = lim(x - pos + .5), cab = lim(1 - Math.abs(x - 2 - pos) / 3.4), etapa = pos % 37 < 2; return [Math.max(mix(.15, .82, a), cab), cab > .2 ? 1 : 0, Math.max(etapa ? 1 : .32, cab), 1]; },
  // registro: linhas de texto sendo escritas
  (b, c, s, t) => { const l = b * SUB + s, x = mod(t * 34, BARRAS * SUB * COL * 1.15), pos = l * COL + c, esc = lim(x - pos + .5); let p = 0, k = 0; while (p <= c) { const w = 3 + Math.floor(h(l, k) * 8); if (c < p + w) break; p += w + 1; if (c < p) return [.0, 0, .5, 0]; k++; } if (c > COL * (.62 + .36 * h(l, 77))) return [0, 0, .5, 0]; const cab = Math.abs(x - pos) < 1.6, tit = s === 0 && b % 2 === 0; return cab ? [1, 1, .9, 1] : [mix(.13, tit ? .96 : .6, esc), h(l, k + 40) > .95 ? esc : 0, tit ? .74 : .46, 1]; },
];
export function disco() {
  const sec = document.querySelector('.areas-corpo'), c = document.getElementById('disco'), x = c.getContext('2d'), arts = [...sec.querySelectorAll('article')]; let de = 0, para = -1, m = 1, ult = 0, antes = '';
  laco(sec, ms => {
    const nar = estreito(), meio = innerHeight * (nar ? .7 : .5), dt = Math.min(60, ms - ult); ult = ms; let i = arts.findIndex(a => { const b = a.getBoundingClientRect(); return b.top <= meio && b.bottom > meio; }); if (i < 0) i = arts[0].getBoundingClientRect().top > meio ? 0 : arts.length - 1;
    if (i !== para) { de = para < 0 ? i : para; para = i; m = para === de || calmo ? 1 : 0; arts.forEach((a, j) => a.classList.toggle('ativo', j === i)); } m = Math.min(1, m + dt / 1100);
    const chave = [i, c.clientWidth, c.clientHeight].join(); if (calmo && chave === antes) return; antes = chave;
    const D = medir(c, 2), W = c.width, H = c.height, e = Math.min(W / 130.64, H / 100) * (nar ? .86 : .80), t = calmo ? 7.5 : ms / 1000; x.setTransform(1, 0, 0, 1, 0, 0); x.clearRect(0, 0, W, H); x.setTransform(e, 0, 0, e, (W - 130.64 * e) / 2, (H - 100 * e) / 2);
    x.fillStyle = '#F2411B'; x.fill(new Path2D('M57.76 0.61A50 50 0 1 0 57.76 99.39A54.43 54.43 0 0 1 57.76 0.61Z')); x.save(); x.beginPath(); x.arc(80.64, 50, 50, 0, 7); x.clip();
    const ox = (W - 130.64 * e) / 2, oy = (H - 100 * e) / 2; x.setTransform(1, 0, 0, 1, 0, 0); // células alinhadas aos pixels, sem frestas
    const lc = 100 / COL, hb = 9.09, passo = 15.152, hs = hb / SUB, frio = [38, 38, 38], A = P[de], B = P[para];
    for (let b = 0; b < BARRAS; b++) { const meia = Math.sqrt(Math.max(0, 2500 - Math.max(0, Math.abs(b * passo + hb / 2 - 50) - hb / 2) ** 2)); for (let k = 0; k < COL; k++) { const X = 30.64 + k * lc; if (X + lc < 80.64 - meia || X > 80.64 + meia) continue; const q = suave(m * 1.7 - (k / COL * .5 + b * .03)); for (let s = 0; s < SUB; s++) {
      const p1 = q < 1 ? A(b, k, s, t) : null, p2 = q > 0 ? B(b, k, s, t) : null, r = p1 && p2 ? p1.map((v, j) => mix(v, p2[j], q)) : p1 || p2; if (r[0] < .02) continue;
      const cl = r[0], lv = r[1], cor = [0, 1, 2].map(j => mix(mix(13, [245, 245, 243][j], cl), [242, 65, 27][j] * Math.max(.3, cl), lv)), texto = p2 && para === 5 ? q : 0, barra = (p1 && de === 5 ? 1 - q : 0) + texto, ht = barra > .5 ? hs * r[2] : hb * r[2] / SUB, Y = b * passo + (barra > .5 ? s * hs + (hs - ht) / 2 : hb / 2 + (s - 1.5) * ht); x.fillStyle = `rgb(${cor.map(Math.round)})`; const xa = Math.round(ox + X * e), xb = Math.round(ox + (X + lc * (r[3] > .5 ? 1 : .72)) * e), ya = Math.round(oy + Y * e), yb = Math.round(oy + (Y + ht) * e); x.fillRect(xa, ya, Math.max(1, xb - xa), Math.max(1, yb - ya)); } } }
    x.restore();
  });
}
