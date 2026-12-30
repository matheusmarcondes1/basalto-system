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

export function programa(gl, v, f) {
  const p = gl.createProgram(); for (const [t, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) { const h = gl.createShader(t); gl.shaderSource(h, '#version 300 es\nprecision highp float;\n' + s); gl.compileShader(h); if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(h)); gl.attachShader(p, h); }
  gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p)); const u = {}; for (let i = 0, n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i < n; i++) { const a = gl.getActiveUniform(p, i).name; u[a.replace('[0]', '')] = gl.getUniformLocation(p, a); } p.u = u; return p;
}
export function medir(c, max) { const D = Math.min(devicePixelRatio || 1, max), w = Math.round(c.clientWidth * D), h = Math.round(c.clientHeight * D); if (c.width !== w || c.height !== h) { c.width = w; c.height = h; } return D; }
export const RUIDO = `float h21(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*f*(f*(f*6.-15.)+10.); return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y); }
float fbm(vec2 p){ float a=.5,s=0.; for(int i=0;i<4;i++){ s+=a*vn(p); p=mat2(1.6,1.2,-1.2,1.6)*p+3.1; a*=.5; } return s; }`;
