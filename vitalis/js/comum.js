export const calmo = matchMedia('(prefers-reduced-motion: reduce)').matches;
export const lim = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
export const mix = (a, b, t) => a + (b - a) * t;
export const suave = t => { t = lim(t); return t * t * t * (t * (t * 6 - 15) + 10); };
export const estreito = () => innerWidth <= 760 || innerWidth < innerHeight;
/** interpola estruturas iguais de números, vetores e objetos */
export const entre = (a, b, t) => typeof a === 'number' ? mix(a, b, t) : Array.isArray(a) ? a.map((v, i) => mix(v, b[i], t)) : Object.fromEntries(Object.keys(a).map(k => [k, entre(a[k], b[k] ?? a[k], t)]));
/** laço que só roda com o elemento visível */
export function laco(el, fn) { let on = false, id = 0; const q = t => { id = 0; if (!on) return; fn(t); id = requestAnimationFrame(q); }; new IntersectionObserver(([e]) => { on = e.isIntersecting; if (on && !id) id = requestAnimationFrame(q); }, { rootMargin: '10%' }).observe(el); }
export const ponteiro = { x: 0, y: 0 }; addEventListener('pointermove', e => { if (e.pointerType === 'mouse') { ponteiro.x = e.clientX / innerWidth * 2 - 1; ponteiro.y = e.clientY / innerHeight * 2 - 1; } }, { passive: true });

export function rotulos(caixa) {
  const vivos = new Map();
  return (d, lista, forca, margemEsq = 0) => {
    const usados = new Set();
    for (const [txt, p, grupo, tipo = 'cima', extra = ''] of lista) {
      const k = txt + grupo; let el = vivos.get(k); usados.add(k);
      if (!el) { el = document.createElement('div'); el.className = 'rotulo ' + tipo; const s = document.createElement('span'); s.textContent = txt; if (extra) { const b = document.createElement('b'); b.textContent = extra; s.append(b); } el.append(s); caixa.append(el); vivos.set(k, el); }
      const [x, y] = d.projetar(p, grupo), l = el.larg ||= el.firstChild.offsetWidth; el.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px)`;
      const x0 = tipo === 'lado' ? x : x - l / 2, x1 = tipo === 'lado' ? x + l + 38 : x + l / 2, ok = x0 > margemEsq && x1 < d.w - 4 && y > 60 && y < d.h - 8; el.style.opacity = ok ? forca : 0;
    }
    for (const [k, el] of vivos) if (!usados.has(k)) { el.remove(); vivos.delete(k); }
  };
}
