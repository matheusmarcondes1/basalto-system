// Parede de cobogó: as folhas da marca giram com o ponteiro, como se o vento passasse por elas.
import { laco, calmo } from './comum.js';
export function cobogo(c) {
  const x = c.getContext('2d'), R = 63.4, q = Math.sqrt(R * R - 2 * 34 * 34) / Math.SQRT2, folha = new Path2D(`M-34 -34A${R} ${R} 0 0 1 34 34A${R} ${R} 0 0 1 -34 -34Z`); let P = [], w, h, l, m = null, chave = '';
  const mede = () => { const D = Math.min(devicePixelRatio || 1, 2); w = c.clientWidth; h = c.clientHeight; c.width = w * D; c.height = h * D; x.setTransform(D, 0, 0, D, 0, 0); l = w < 700 ? 64 : Math.max(84, w / 15); P = []; for (let j = 0; j < Math.ceil(h / l); j++) for (let i = 0; i < Math.ceil(w / l); i++) P.push({ i, j, g: (i + j) % 2 * 90, a: 0, f: 0 }); };
  const cor = ['#5C82E0', '#A8C6F2', '#F6F8FB'];
  c.parentElement.addEventListener('pointermove', e => { const b = c.getBoundingClientRect(); m = [e.clientX - b.left, e.clientY - b.top]; }); c.parentElement.addEventListener('pointerleave', () => m = null);
  laco(c, t => {
    const k = c.clientWidth + 'x' + c.clientHeight; if (k !== chave) { chave = k; mede(); } else if (calmo) return;
    x.fillStyle = '#16348E'; x.fillRect(0, 0, w, h); const e = l / 100;
    for (const p of P) {
      const X = (p.i + .5) * l, Y = (p.j + .5) * l, onda = calmo ? 0 : Math.max(0, Math.sin(X * .0042 + Y * .0031 - t * .00055) - .55) * 1.6, d = m ? Math.hypot(X - m[0], Y - m[1]) : 1e9, alvo = Math.max(onda, Math.max(0, 1 - d / (l * 3.4))); p.a += (alvo - p.a) * .07;
      x.setTransform(x.getTransform().a && c.width / w, 0, 0, c.width / w, X * c.width / w, Y * c.width / w); x.scale(e, e); x.fillStyle = '#1B3FA8'; x.fillRect(-46, -46, 92, 92); x.rotate((p.g + p.a * 90) * Math.PI / 180); x.fillStyle = mistura(p.a); x.fill(folha);
    }
    x.setTransform(c.width / w, 0, 0, c.width / w, 0, 0);
  });
  const H = s => [1, 3, 5].map(i => parseInt(s.slice(i, i + 2), 16)), C = ['#5C82E0', '#A8C6F2', '#F6F8FB'].map(H);
  const mistura = a => { const u = Math.min(.999, Math.max(0, a)) * 2, i = Math.floor(u), f = u - i; return `rgb(${C[i].map((v, k) => Math.round(v + (C[i + 1][k] - v) * f))})`; };
}
