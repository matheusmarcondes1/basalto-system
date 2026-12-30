// Prepara a geometria fora da thread principal: lê o JSON do modelo e devolve buffers prontos para a GPU.
// A parte importante é a limpeza das arestas: caixas encostadas viram um só volume, como num desenho feito à mão.
const VIDRO = new Set(['vidro', 'vidro3']);
const N = 8; // floats por caixa

self.onmessage = async ({ data: { id, url } }) => {
  try {
    const r = await fetch(url);
    if (!r.ok) throw new Error(r.status + ' ' + url);
    const m = montar(await r.json());
    self.postMessage({ id, m }, [m.caixas.buffer, m.cilindros.buffer, m.esferas.buffer, m.planos.buffer, m.linhas.buffer, m.fluxos.buffer]);
  } catch (e) { self.postMessage({ id, erro: String(e) }); }
};

function montar(j) {
  const M = 1000, mats = j.mats, linhas = [], ng = j.grupos.length;
  const caixa = Array.from({ length: ng }, () => [1e9, 1e9, 1e9, -1e9, -1e9, -1e9]);
  const cresce = (g, x, y, z) => { const b = caixa[g]; b[0] = Math.min(b[0], x); b[1] = Math.min(b[1], y); b[2] = Math.min(b[2], z); b[3] = Math.max(b[3], x); b[4] = Math.max(b[4], y); b[5] = Math.max(b[5], z); };
  const seg = (g, mat, w, a, b, tipo = 0, r0 = 0, r1 = 0) => linhas.push([a[0], a[1], a[2], b[0], b[1], b[2], w, g, mat, tipo, r0, r1]);

  // caixas: opacas primeiro, vidro no fim
  const cx = []; for (let i = 0; i < j.cx.length; i += 8) cx.push(j.cx.slice(i, i + 8));
  const op = cx.filter(c => !VIDRO.has(mats[c[1]])), vi = cx.filter(c => VIDRO.has(mats[c[1]]));
  const todas = op.concat(vi), caixas = new Float32Array(todas.length * N);
  todas.forEach((c, i) => {
    caixas.set([c[2] / M, c[3] / M, c[4] / M, c[5] / M, c[6] / M, c[7] / M, c[0], c[1]], i * N);
    cresce(c[0], c[2] / M, c[3] / M, c[4] / M); cresce(c[0], (c[2] + c[5]) / M, (c[3] + c[6]) / M, (c[4] + c[7]) / M);
  });
  for (let g = 0; g < ng; g++) arestas(op.filter(c => c[0] === g), g, mats, seg);
  for (const c of vi) {
    const o = [c[2] / M, c[3] / M, c[4] / M], d = [c[5] / M, c[6] / M, c[7] / M];
    for (let t = 0; t < 3; t++) for (let k = 0; k < 4; k++) {
      const a = (t + 1) % 3, b = (t + 2) % 3, p = o.slice(), q = o.slice();
      p[a] = q[a] = o[a] + (k & 1 ? d[a] : 0); p[b] = q[b] = o[b] + (k & 2 ? d[b] : 0); q[t] = o[t] + d[t];
      if (d[a] < .09 && k & 1 || d[b] < .09 && k & 2) continue;
      seg(c[0], mats.indexOf('anil'), .45, p, q);
    }
  }

  const nc = j.cil.length / 10, cilindros = new Float32Array(nc * 10);
  for (let i = 0; i < nc; i++) {
    const [g, mat, ax, ay, az, bx, by, bz, r, r2] = j.cil.slice(i * 10, i * 10 + 10), a = [ax / M, ay / M, az / M], b = [bx / M, by / M, bz / M], R = r / M, S = r2 / M;
    cilindros.set([...a, ...b, R, S, g, mat], i * 10); cresce(g, a[0] - R, a[1] - R, a[2]); cresce(g, b[0] + S, b[1] + S, b[2]);
    const w = R > .3 ? .85 : .5;
    seg(g, mat, w, a, b, 1, R, S); seg(g, mat, w, a, b, 2, R, S);
    if (R > .06) { aro(a, b, R, g, mat, w, a); aro(a, b, S, g, mat, w, b); }
  }
  function aro(a, b, r, g, mat, w, c) {
    let u = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], L = Math.hypot(...u) || 1; u = u.map(v => v / L);
    const ref = Math.abs(u[2]) > .9 ? [1, 0, 0] : [0, 0, 1], e = norm(cruz(u, ref)), f = cruz(u, e), n = r > 2 ? 48 : r > .4 ? 24 : 12;
    let p0; for (let k = 0; k <= n; k++) { const t = k / n * 6.283185, p = [0, 1, 2].map(i => c[i] + r * (Math.cos(t) * e[i] + Math.sin(t) * f[i])); if (k) seg(g, mat, w, p0, p); p0 = p; }
  }

  const ne = j.esf.length / 7, esferas = new Float32Array(ne * 7);
  for (let i = 0; i < ne; i++) {
    const [g, mat, x, y, z, r, rz] = j.esf.slice(i * 7, i * 7 + 7); esferas.set([x / M, y / M, z / M, r / M, rz / M, g, mat], i * 7); cresce(g, x / M, y / M, (z + rz) / M);
    const n = r > 300 ? 20 : 10; for (let k = 0; k < n; k++) seg(g, mat, r > 300 ? .7 : .45, [x / M, y / M, z / M], [k / n * 6.283185, (k + 1) / n * 6.283185, 0], 3, r / M, rz / M);
  }

  const pl = [];
  for (const p of j.pol) {
    const [g, mat, ...c] = p, v = []; for (let i = 0; i < c.length; i += 3) v.push([c[i] / M, c[i + 1] / M, c[i + 2] / M]);
    const n = norm(cruz(sub(v[1], v[0]), sub(v[v.length >> 1], v[0]))); for (let i = 1; i < v.length - 1; i++) for (const q of [v[0], v[i], v[i + 1]]) pl.push(...q, ...n, g, mat);
  }
  for (const l of j.lin) {
    const [g, mat, w, ...c] = l; for (let i = 0; i + 5 < c.length; i += 3) { const a = [c[i] / M, c[i + 1] / M, c[i + 2] / M]; cresce(g, ...a); seg(g, mat, [.4, .8, 1.5][w], a, [c[i + 3] / M, c[i + 4] / M, c[i + 5] / M]); }
  }
  // penas grossas primeiro: em telas pequenas o motor desenha só o começo da lista
  linhas.sort((a, b) => b[6] - a[6]);
  const L = new Float32Array(linhas.length * 12); linhas.forEach((l, i) => L.set(l, i * 12));

  const fx = [], tipos = ['pacientes', 'equipe', 'materiais', 'emergencia'];
  for (const [g, t, ...c] of j.flx) {
    let s = 0; for (let i = 0; i + 5 < c.length; i += 3) {
      const a = [c[i] / M, c[i + 1] / M, c[i + 2] / M], b = [c[i + 3] / M, c[i + 4] / M, c[i + 5] / M], d = Math.hypot(...sub(b, a)); fx.push(...a, ...b, s, s + d, g, tipos.indexOf(t)); s += d;
    }
  }
  return { grupos: j.grupos, mats, caixa, caixas, opacas: op.length, cilindros, esferas, planos: new Float32Array(pl), linhas: L, fluxos: new Float32Array(fx) };
}
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], cruz = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], norm = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); };

function arestas(B, g, mats, seg) {
  const CEL = 2000, grade = new Map(), grandes = [], ch = (x, y, z) => x * 73856093 ^ y * 19349663 ^ z * 83492791;
  const lo = B.map(c => [c[2], c[3], c[4]]), hi = B.map(c => [c[2] + c[5], c[3] + c[6], c[4] + c[7]]), E = 1.5, visto = new Int32Array(B.length).fill(-1); let marca = 0;
  B.forEach((c, i) => {
    const a = lo[i].map(v => Math.floor((v - 2) / CEL)), b = hi[i].map(v => Math.floor((v + 2) / CEL));
    if ((b[0] - a[0] + 1) * (b[1] - a[1] + 1) * (b[2] - a[2] + 1) > 80) { grandes.push(i); return; }
    for (let x = a[0]; x <= b[0]; x++) for (let y = a[1]; y <= b[1]; y++) for (let z = a[2]; z <= b[2]; z++) { const k = ch(x, y, z); (grade.get(k) || grade.set(k, []).get(k)).push(i); }
  });
  const cand = [];
  B.forEach((c, i) => {
    const d = [c[5], c[6], c[7]], mx = Math.max(...d), mn = Math.min(...d), w = mx > 15000 ? 1.35 : mx > 2600 && mn > 90 ? 1.0 : mx > 900 ? .72 : mx > 350 ? .52 : .4;
    for (let t = 0; t < 3; t++) for (let k = 0; k < 4; k++) {
      const a = (t + 1) % 3, b = (t + 2) % 3, A = k & 1 ? hi[i][a] : lo[i][a], Q = k & 2 ? hi[i][b] : lo[i][b], t0 = lo[i][t], t1 = hi[i][t];
      cand.length = 0; marca++;
      const testa = o => { if (visto[o] === marca) return; visto[o] = marca; if (o !== i && lo[o][a] - E <= A && hi[o][a] + E >= A && lo[o][b] - E <= Q && hi[o][b] + E >= Q && lo[o][t] < t1 && hi[o][t] > t0) cand.push(o); };
      grandes.forEach(testa);
      const p = [0, 0, 0]; p[a] = Math.floor(A / CEL); p[b] = Math.floor(Q / CEL);
      for (let u = Math.floor(t0 / CEL); u <= Math.floor(t1 / CEL); u++) { p[t] = u; const l = grade.get(ch(p[0], p[1], p[2])); if (l) l.forEach(testa); }
      const emite = (x, y, ww) => { const s = [0, 0, 0], e = [0, 0, 0]; s[a] = e[a] = A / 1000; s[b] = e[b] = Q / 1000; s[t] = x / 1000; e[t] = y / 1000; seg(g, c[1], ww, s, e); };
      if (!cand.length) { emite(t0, t1, w); continue; }
      const cortes = [t0, t1]; for (const o of cand) { if (lo[o][t] > t0) cortes.push(lo[o][t]); if (hi[o][t] < t1) cortes.push(hi[o][t]); }
      cortes.sort((x, y) => x - y); let ini = null, iw = 0;
      for (let s = 0; s < cortes.length - 1; s++) {
        const x = cortes[s], y = cortes[s + 1]; if (y - x < 1) continue;
        const mid = (x + y) / 2, q = [-1, -1, -1, -1]; let dono = true; q[(k & 1 ? 0 : 1) + (k & 2 ? 0 : 2)] = c[1];
        for (const o of cand) {
          if (lo[o][t] > mid || hi[o][t] < mid) continue;
          for (let n = 0; n < 4; n++) { const aa = A + (n & 1 ? 2 : -2), bb = Q + (n & 2 ? 2 : -2); if (lo[o][a] < aa && hi[o][a] > aa && lo[o][b] < bb && hi[o][b] > bb) q[n] = q[n] < 0 ? B[o][1] : q[n]; }
          if (o < i && (Math.abs(lo[o][a] - A) < 1 || Math.abs(hi[o][a] - A) < 1) && (Math.abs(lo[o][b] - Q) < 1 || Math.abs(hi[o][b] - Q) < 1)) dono = false;
        }
        const cheios = q.filter(v => v >= 0), n = cheios.length, diag = n === 2 && (q[0] >= 0 && q[3] >= 0 || q[1] >= 0 && q[2] >= 0), mesmo = cheios.every(v => v === cheios[0]);
        let ww = w; if (!dono || n === 4 || n === 2 && !diag && mesmo) ww = 0; else if (n === 2 && !diag) ww = Math.min(w, .45);
        if (ww !== iw) { if (iw) emite(ini, x, iw); ini = x; iw = ww; }
      }
      if (iw) emite(ini, t1, iw);
    }
  });
}
