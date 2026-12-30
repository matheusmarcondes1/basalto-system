// Motor de desenho técnico em WebGL2, sem dependências.
// Preenche os volumes com a cor do papel e traça as arestas por cima: a profundidade esconde as linhas de trás.
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255);
export const CORES = {
  branco: '#FFFFFF', parede: '#FFFFFF', gesso: '#F3F6FB', concreto: '#E9EEF6', concreto2: '#D9E1EE', piso: '#FBFCFE', piso2: '#EDF3FC', solo: '#EAEFF6', solo2: '#DDE4EF', asfalto: '#DFE6F0',
  madeira: '#E4EAF4', caixa: '#DCE5F3', aco: '#C9D3E3', aco2: '#AEBBD0', inox: '#DCE4EF', marinho: '#24408A', preto: '#33456F', azul: '#2B55CC', anil: '#5C82E0', ciano: '#A8C6F2',
  quente: '#F2793A', cobre: '#F0A277', verde: '#2FA572', folha: '#CDEBDB', folha3: '#E3F4EB', tronco: '#C9CED6', pele: '#5C82E0', luz: '#FFF6D6', noite: '#0E1A3A', rejunte: '#C9CED6', vidro: '#A8C6F2', vidro3: '#5C82E0',
};
const TRACO = { quente: '#B94A12', cobre: '#B9622F', verde: '#14724A', folha: '#4E9A78', folha3: '#8CC4A8', azul: '#12307F', anil: '#5C82E0', ciano: '#3F67C4', rejunte: '#B4C3DC', vidro: '#5C82E0', vidro3: '#12307F', pele: '#1B3FA8' };
export const FLUXOS = { pacientes: '#1B3FA8', equipe: '#2E8B57', materiais: '#E98A3A', emergencia: '#E4572E' };

const COMUM = `#version 300 es
precision highp float; precision highp int; precision highp sampler2DShadow;
uniform mat4 uVP; uniform vec3 uOff[24]; uniform float uVis[24]; uniform vec3 uCor[34]; uniform vec3 uTraco[34]; uniform vec3 uOlho;`;
const SOMBRA_V = `uniform mat4 uLuz[24]; uniform float uVies[24]; out vec3 vN; out vec3 vCor; out vec4 vS; flat out float vVis; flat out int vVid; flat out vec4 vTile;
uniform bool uAtlas; uniform int uGrupo;
void sai(vec3 p, vec3 n, int g, int m){ vN=n; vCor=uCor[m]; vVis=uVis[g]; vVid=(m==30||m==31)?1:0; vec4 s=uLuz[g]*vec4(p+n*uVies[g],1.); vS=s; float c=float(g%5), r=float(g/5); vTile=vec4(c,r,c+1.,r+1.)/5.;
  if(uAtlas){ vec4 q=uLuz[g]*vec4(p,1.); gl_Position = g==uGrupo ? q : vec4(2.,2.,2.,1.); } else { gl_Position = vVis<.004 ? vec4(2.,2.,2.,1.) : uVP*vec4(p+uOff[g],1.); } }`;
const V_CAIXA = COMUM + SOMBRA_V + `
layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec3 iO; layout(location=3) in vec3 iD; layout(location=4) in vec2 iG;
void main(){ sai(iO+aP*iD,aN,int(iG.x),int(iG.y)); }`;
const V_CIL = COMUM + SOMBRA_V + `
layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec3 iA; layout(location=3) in vec3 iB; layout(location=4) in vec4 iR;
void main(){ vec3 u=normalize(iB-iA); vec3 e=normalize(cross(u,abs(u.z)>.9?vec3(1,0,0):vec3(0,0,1))); vec3 f=cross(u,e); float r=mix(iR.x,iR.y,aP.z);
  sai(mix(iA,iB,aP.z)+(aP.x*e+aP.y*f)*r, normalize(aN.x*e+aN.y*f+aN.z*u), int(iR.z), int(iR.w)); }`;
const V_ESF = COMUM + SOMBRA_V + `
layout(location=0) in vec3 aP; layout(location=2) in vec3 iC; layout(location=3) in vec4 iR;
void main(){ sai(iC+aP*vec3(iR.x,iR.x,iR.y), normalize(aP), int(iR.z), int(iR.w)); }`;
const V_PLANO = COMUM + SOMBRA_V + `
layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec2 aG;
void main(){ sai(aP,aN,int(aG.x),int(aG.y)); }`;
const F_FACE = `#version 300 es
precision highp float; precision highp sampler2DShadow;
in vec3 vN; in vec3 vCor; in vec4 vS; flat in float vVis; flat in int vVid; flat in vec4 vTile; uniform sampler2DShadow uSombra; uniform bool uAtlas; uniform bool uVidro; uniform vec3 uFundo; out vec4 o;
void main(){ if(uAtlas){ if(vVid==1) discard; o=vec4(1.); return; }
  if((vVid==1)!=uVidro) discard;
  vec3 n=normalize(vN); vec3 L=normalize(vec3(-.55,-.42,1.05)); float d=max(dot(n,L),0.);
  float s=0.; vec3 q=vS.xyz*.5+.5; vec2 px=vec2(1./4096.);
  for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++) s+=texture(uSombra,vec3(clamp(q.xy+vec2(i,j)*px*1.3,vTile.xy+px*2.,vTile.zw-px*2.),q.z-.0012-.004*(1.-d)*(1.-d)));
  s/=9.; float luz=.80+.10*n.z+.12*d*s; if(d<.02) s=1.;
  vec3 c=vCor*mix(vec3(.80,.86,.97),vec3(1.),clamp((luz-.70)/.30,0.,1.)); c=mix(c,c*vec3(.83,.885,.985),(1.-s)*.95);
  if(uVidro){ o=vec4(mix(c,vec3(1.),.25),.26*vVis); return; }
  o=vec4(c,vVis); }`;
const V_LINHA = COMUM + `
layout(location=0) in vec2 aQ; layout(location=1) in vec3 iA; layout(location=2) in vec3 iB; layout(location=3) in vec4 iW; layout(location=4) in vec2 iR;
uniform vec2 uTela; uniform float uDpr; uniform float uTr; uniform float uPena; uniform float uFov; out float vD; out float vH; out vec4 vC;
float h1(float n){ return fract(sin(n*78.233)*43758.5453); }
void main(){ int g=int(iW.y), m=int(iW.z), t=int(iW.w); vec3 a=iA+uOff[g], b=iB+uOff[g];
  if(t==1||t==2){ vec3 u=normalize(iB-iA); vec3 v=normalize(uOlho-a); vec3 c=cross(u,v); float l=length(c); if(l<.03){ gl_Position=vec4(2.,2.,2.,1.); return; } c/=l; float s=t==1?1.:-1.; a+=c*s*iR.x; b+=c*s*iR.y; }
  if(t==3){ vec3 c=iA+uOff[g]; vec3 v=normalize(uOlho-c); vec3 r=normalize(cross(vec3(0,0,1),v)); vec3 u=cross(v,r); float ru=mix(iR.x,iR.y,abs(u.z)); a=c+r*cos(iB.x)*iR.x+u*sin(iB.x)*ru; b=c+r*cos(iB.y)*iR.x+u*sin(iB.y)*ru; }
  float k=h1(float(gl_InstanceID)+.5)*.62, pr=clamp((min(uTr,uVis[g]*1.02)-k)/.38,0.,1.); if(pr<=0.){ gl_Position=vec4(2.,2.,2.,1.); return; } b=mix(a,b,pr);
  a+=normalize(uOlho-a)*.03; b+=normalize(uOlho-b)*.03;
  vec4 A=uVP*vec4(a,1.), B=uVP*vec4(b,1.); vec2 pa=A.xy/A.w*uTela, pb=B.xy/B.w*uTela, d=pb-pa; float L=length(d); d=L>1e-4?d/L:vec2(1,0);
  float ppm=uTela.y/(tan(uFov*.5)*mix(A.w,B.w,.5))/uDpr;
  float w=iW.x*uPena*clamp(ppm/15.,.62,1.7), al=1.; al=mix(smoothstep(3.,16.,ppm*(.55+iW.x)),1.,smoothstep(.6,1.,iW.x)); if(w<.55){ al*=w/.55; w=.55; }
  float hw=w*uDpr*.5+.75; vec4 P=aQ.x<.5?A:B; vec2 n=vec2(-d.y,d.x); P.xy+=(n*aQ.y*hw+d*(aQ.x*2.-1.)*.35*uDpr)/uTela*P.w; vD=aQ.y*hw; vH=w*uDpr*.5; vC=vec4(uTraco[m],al); gl_Position=P; }`;
const F_LINHA = `#version 300 es
precision highp float; in float vD; in float vH; in vec4 vC; out vec4 o; void main(){ float a=clamp(vH+.5-abs(vD),0.,1.)*vC.a; if(a<.01) discard; o=vec4(vC.rgb,a); }`;
const V_FLUXO = COMUM + `
layout(location=0) in vec2 aQ; layout(location=1) in vec3 iA; layout(location=2) in vec3 iB; layout(location=3) in vec4 iS; uniform vec2 uTela; uniform float uDpr; uniform vec3 uFl[4]; uniform float uFluxo; out float vS; out float vD; out float vH; out vec4 vC;
void main(){ int g=int(iS.z); vec3 a=iA+uOff[g], b=iB+uOff[g]; a+=normalize(uOlho-a)*.25; b+=normalize(uOlho-b)*.25; vec4 A=uVP*vec4(a,1.), B=uVP*vec4(b,1.); vec2 d=normalize(B.xy/B.w*uTela-A.xy/A.w*uTela); float w=3.4*uDpr, hw=w*.5+1.;
  vec4 P=aQ.x<.5?A:B; P.xy+=(vec2(-d.y,d.x)*aQ.y*hw+d*(aQ.x*2.-1.)*w*.5)/uTela*P.w; vS=mix(iS.x,iS.y,aQ.x); vD=aQ.y*hw; vH=w*.5; vC=vec4(uFl[int(iS.w)],uVis[g]*uFluxo); gl_Position=P; if(vC.a<.01) gl_Position=vec4(2.,2.,2.,1.); }`;
const F_FLUXO = `#version 300 es
precision highp float; in float vS; in float vD; in float vH; in vec4 vC; uniform float uTempo; uniform float uForca; uniform float uFluxo; out vec4 o;
void main(){ if(vS>uFluxo*90.) discard; float f=fract(vS/2.4-uTempo*.55); float t=smoothstep(0.,.08,f)*(1.-smoothstep(.55,.63,f)); float a=clamp(vH+.5-abs(vD),0.,1.)*vC.a*mix(.3,1.,t)*uForca; if(a<.01) discard; o=vec4(vC.rgb,a); }`;

// ------------------------------------------------------------------ matrizes (colunas)
const mul = (a, b) => { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3]; return o; };
const sub = (a, b) => a.map((v, i) => v - b[i]), dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], cruz = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], norm = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); };
const olhar = (e, c) => { const f = norm(sub(e, c)), r = norm(cruz([0, 0, 1], f)), u = cruz(f, r); return new Float32Array([r[0], u[0], f[0], 0, r[1], u[1], f[1], 0, r[2], u[2], f[2], 0, -dot(r, e), -dot(u, e), -dot(f, e), 1]); };

let operario, fila = new Map(), seq = 0;
function preparar(url) {
  if (!operario) { operario = new Worker(new URL('./modelo-worker.js', import.meta.url)); operario.onmessage = ({ data }) => { const f = fila.get(data.id); fila.delete(data.id); data.erro ? f[1](new Error(data.erro)) : f[0](data.m); }; }
  return new Promise((ok, no) => { fila.set(++seq, [ok, no]); operario.postMessage({ id: seq, url: new URL(url, document.baseURI).href }); });
}

export class Desenho {
  constructor(canvas, { fundo = '#F6F8FB', pena = 1 } = {}) {
    this.c = canvas; this.fundo = hex(fundo); this.pena = pena; this.modelos = {};
    const gl = this.gl = canvas.getContext('webgl2', { antialias: true, alpha: false, powerPreference: 'high-performance' }); if (!gl) throw new Error('sem WebGL2');
    this.p = { caixa: this.prog(V_CAIXA, F_FACE), cil: this.prog(V_CIL, F_FACE), esf: this.prog(V_ESF, F_FACE), plano: this.prog(V_PLANO, F_FACE), linha: this.prog(V_LINHA, F_LINHA), fluxo: this.prog(V_FLUXO, F_FLUXO) };
    this.bases(); this.medir(); gl.clearColor(...this.fundo, 1); gl.clear(gl.COLOR_BUFFER_BIT);
  }
  prog(v, f) {
    const gl = this.gl, p = gl.createProgram();
    for (const [t, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) { const h = gl.createShader(t); gl.shaderSource(h, s); gl.compileShader(h); if (!gl.getShaderParameter(h, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(h)); gl.attachShader(p, h); }
    gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
    const u = {}; for (let i = 0, n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i < n; i++) { const a = gl.getActiveUniform(p, i).name; u[a.replace('[0]', '')] = gl.getUniformLocation(p, a); } p.u = u; return p;
  }
  buf(d) { const gl = this.gl, b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, d, gl.STATIC_DRAW); return b; }
  bases() {
    const cubo = [], F = [[0, 0, 1], [0, 0, -1], [1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0]];
    for (const n of F) { const i = n.findIndex(v => v), a = (i + 1) % 3, b = (i + 2) % 3, q = [[0, 0], [1, 0], [1, 1], [0, 1]].map(([s, t]) => { const p = [0, 0, 0]; p[i] = n[i] > 0 ? 1 : 0; p[a] = n[i] > 0 ? s : t; p[b] = n[i] > 0 ? t : s; return p; }); for (const k of [0, 1, 2, 0, 2, 3]) cubo.push(...q[k], ...n); }
    const cil = [], n = 20; for (let i = 0; i < n; i++) { const p = [i, i + 1].map(k => [Math.cos(k / n * 6.283185), Math.sin(k / n * 6.283185)]), [a, b] = p; for (const [q, z] of [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]) cil.push(...q, z, ...q, 0); for (const z of [0, 1]) for (const q of z ? [[0, 0], a, b] : [[0, 0], b, a]) cil.push(...q, z, 0, 0, z * 2 - 1); }
    const esf = [], U = 16, V = 9, s = (i, j) => { const a = i / U * 6.283185, b = j / V * 3.141593; return [Math.cos(a) * Math.sin(b), Math.sin(a) * Math.sin(b), Math.cos(b)]; }; for (let i = 0; i < U; i++) for (let j = 0; j < V; j++) for (const q of [s(i, j), s(i, j + 1), s(i + 1, j + 1), s(i, j), s(i + 1, j + 1), s(i + 1, j)]) esf.push(...q);
    this.b = { cubo: this.buf(new Float32Array(cubo)), cil: this.buf(new Float32Array(cil)), esf: this.buf(new Float32Array(esf)), quad: this.buf(new Float32Array([0, -1, 1, -1, 1, 1, 0, -1, 1, 1, 0, 1])), nCil: cil.length / 6, nEsf: esf.length / 3 };
  }
  vao(partes) { const gl = this.gl, v = gl.createVertexArray(); gl.bindVertexArray(v); for (const [b, passo, div, ...at] of partes) { gl.bindBuffer(gl.ARRAY_BUFFER, b); let o = 0; for (const [loc, n] of at) { if (loc >= 0) { gl.enableVertexAttribArray(loc); gl.vertexAttribPointer(loc, n, gl.FLOAT, false, passo * 4, o * 4); gl.vertexAttribDivisor(loc, div); } o += n; } } gl.bindVertexArray(null); return v; }

  async carregar(nome, url) {
    if (this.modelos[nome]) return this.modelos[nome];
    return this.modelos[nome] = preparar(url).then(m => {
      const b = this.b, q = [b.cubo, 6, 0, [0, 3], [1, 3]], o = this.modelos[nome] = { ...m, n: { cx: m.caixas.length / 8, op: m.opacas, cil: m.cilindros.length / 10, esf: m.esferas.length / 7, pl: m.planos.length / 8, li: m.linhas.length / 12, fx: m.fluxos.length / 10 } };
      o.v = {
        cx: this.vao([q, [this.buf(m.caixas), 8, 1, [2, 3], [3, 3], [4, 2]]]), cil: this.vao([[b.cil, 6, 0, [0, 3], [1, 3]], [this.buf(m.cilindros), 10, 1, [2, 3], [3, 3], [4, 4]]]),
        esf: this.vao([[b.esf, 3, 0, [0, 3]], [this.buf(m.esferas), 7, 1, [2, 3], [3, 4]]]), pl: this.vao([[this.buf(m.planos), 8, 0, [0, 3], [1, 3], [2, 2]]]),
        li: this.vao([[b.quad, 2, 0, [0, 2]], [this.buf(m.linhas), 12, 1, [1, 3], [2, 3], [3, 4], [4, 2]]]), fx: this.vao([[b.quad, 2, 0, [0, 2]], [this.buf(m.fluxos), 10, 1, [1, 3], [2, 3], [3, 4]]]),
      };
      o.cor = new Float32Array(34 * 3); o.traco = new Float32Array(34 * 3); m.mats.forEach((k, i) => { o.cor.set(hex(CORES[k]), i * 3); o.traco.set(hex(TRACO[k] || '#0E1A3A'), i * 3); });
      for (const k of ['caixas', 'cilindros', 'esferas', 'planos', 'linhas', 'fluxos']) delete o[k];
      this.assar(o); return o;
    });
  }
  // sombras: um mapa por grupo, calculado uma vez, porque cada pavimento só projeta sombra em si mesmo
  assar(o) {
    const gl = this.gl, T = 4096, K = 5, L = norm([-.55, -.42, 1.05]), r = norm(cruz([0, 0, 1], L)), u = cruz(L, r); o.luz = new Float32Array(24 * 16); o.vies = new Float32Array(24);
    o.grupos.forEach((_, g) => {
      const b = o.caixa[g], c = [0, 1, 2].map(i => (b[i] + b[i + 3]) / 2), e = [0, 1, 2].map(i => (b[i + 3] - b[i]) / 2 + .2), ext = v => Math.abs(v[0]) * e[0] + Math.abs(v[1]) * e[1] + Math.abs(v[2]) * e[2], sx = ext(r), sy = ext(u), sz = ext(L), k = .96 / K, ox = (g % K + .5) / K * 2 - 1, oy = (Math.floor(g / K) + .5) / K * 2 - 1;
      o.vies[g] = Math.max(sx, sy) * 2 / (T / K) * 1.6;
      o.luz.set([r[0] / sx * k, u[0] / sy * k, -L[0] / sz, 0, r[1] / sx * k, u[1] / sy * k, -L[1] / sz, 0, r[2] / sx * k, u[2] / sy * k, -L[2] / sz, 0, -dot(r, c) / sx * k + ox, -dot(u, c) / sy * k + oy, dot(L, c) / sz, 1], g * 16);
    });
    const t = o.tex = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.DEPTH_COMPONENT24, T, T);
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE], [gl.TEXTURE_COMPARE_FUNC, gl.LEQUAL], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    const f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, t, 0); gl.drawBuffers([gl.NONE]);
    gl.viewport(0, 0, T, T); gl.enable(gl.DEPTH_TEST); gl.depthMask(true); gl.clear(gl.DEPTH_BUFFER_BIT); gl.enable(gl.SCISSOR_TEST); const s = T / K;
    this.vazia ||= (() => { const x = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, x); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.DEPTH_COMPONENT24, 1, 1); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST); return x; })();
    gl.bindTexture(gl.TEXTURE_2D, this.vazia);
    const e0 = { off: new Float32Array(72), vis: new Float32Array(24).fill(1), vp: new Float32Array(16), olho: [0, 0, 0] };
    o.grupos.forEach((_, g) => { gl.scissor(Math.round((g % K) * s), Math.round(Math.floor(g / K) * s), Math.round(s), Math.round(s)); this.faces(o, e0, false, g); });
    gl.disable(gl.SCISSOR_TEST); gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.deleteFramebuffer(f);
  }
  comum(p, o, e) { const gl = this.gl; gl.useProgram(p); gl.uniformMatrix4fv(p.u.uVP, false, e.vp); gl.uniform3fv(p.u.uOff, e.off); gl.uniform1fv(p.u.uVis, e.vis); p.u.uCor && gl.uniform3fv(p.u.uCor, o.cor); p.u.uTraco && gl.uniform3fv(p.u.uTraco, o.traco); p.u.uOlho && gl.uniform3fv(p.u.uOlho, e.olho); }
  faces(o, e, vidro, atlas = -1) {
    const gl = this.gl, P = this.p;
    for (const [p, v, n, vert] of [[P.caixa, o.v.cx, o.n.cx, 36], [P.cil, o.v.cil, o.n.cil, this.b.nCil], [P.esf, o.v.esf, o.n.esf, this.b.nEsf], [P.plano, o.v.pl, o.n.pl, 0]]) {
      if (!n || vidro && p !== P.caixa) continue; this.comum(p, o, e); gl.uniformMatrix4fv(p.u.uLuz, false, o.luz); gl.uniform1fv(p.u.uVies, o.vies); gl.uniform1i(p.u.uAtlas, atlas >= 0 ? 1 : 0); gl.uniform1i(p.u.uGrupo, atlas); gl.uniform1i(p.u.uVidro, vidro ? 1 : 0); gl.uniform1i(p.u.uSombra, 0); gl.bindVertexArray(v);
      vert ? gl.drawArraysInstanced(gl.TRIANGLES, 0, vert, n) : gl.drawArrays(gl.TRIANGLES, 0, n);
    }
  }
  medir(max = 2) { const c = this.c, w = c.clientWidth, h = c.clientHeight, d = Math.min(devicePixelRatio || 1, max), W = Math.round(w * d), H = Math.round(h * d); if (c.width !== W || c.height !== H) { c.width = W; c.height = H; } this.dpr = d; this.w = w; this.h = h; }

  /** estado: {cam:{az,el,dist,alvo,fov}, desl:[x,y] em fração da tela, off:{grupo:[x,y,z]}, vis:{grupo:0..1}, traco:0..1, fluxo:0..1, tempo, detalhe} */
  render(o, s) {
    const gl = this.gl; this.medir(s.dprMax); const { cam } = s, fov = (cam.fov || 22) * Math.PI / 180, az = cam.az * Math.PI / 180, el = cam.el * Math.PI / 180, a = cam.alvo, W = this.c.width, H = this.c.height;
    const olho = [a[0] + Math.sin(az) * Math.cos(el) * cam.dist, a[1] - Math.cos(az) * Math.cos(el) * cam.dist, a[2] + Math.sin(el) * cam.dist], n = Math.max(1, cam.dist - 95), f = cam.dist + 160, t = 1 / Math.tan(fov / 2), asp = W / H, [dx, dy] = s.desl || [0, 0];
    const proj = new Float32Array([t / asp, 0, 0, 0, 0, t, 0, 0, -dx * 2, -dy * 2, (f + n) / (n - f), -1, 0, 0, 2 * f * n / (n - f), 0]);
    const e = { vp: mul(proj, olhar(olho, a)), off: new Float32Array(72), vis: new Float32Array(24).fill(1), olho }; o.grupos.forEach((g, i) => { if (s.off?.[g]) e.off.set(s.off[g], i * 3); if (s.vis?.[g] != null) e.vis[i] = s.vis[g]; });
    this.ult = { e, o }; gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, W, H); gl.clearColor(...this.fundo, 1); gl.clearDepth(1); gl.depthMask(true); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, o.tex);
    const tr = s.traco ?? 1, papel = Math.max(0, Math.min(1, (tr - .45) / .55)), cheio = e.vis.slice(); if (papel < 1) for (let i = 0; i < 24; i++) e.vis[i] *= papel;
    gl.disable(gl.BLEND); gl.enable(gl.SAMPLE_ALPHA_TO_COVERAGE); gl.enable(gl.POLYGON_OFFSET_FILL); gl.polygonOffset(1, 1); this.faces(o, e, false); gl.disable(gl.POLYGON_OFFSET_FILL); gl.disable(gl.SAMPLE_ALPHA_TO_COVERAGE);
    e.vis = cheio; gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA); gl.depthMask(false); if (papel > .5) this.faces(o, e, true);
    let p = this.p.linha; this.comum(p, o, e); gl.uniform2f(p.u.uTela, W / 2, H / 2); gl.uniform1f(p.u.uDpr, this.dpr); gl.uniform1f(p.u.uTr, tr * 1.02); gl.uniform1f(p.u.uPena, this.pena); gl.uniform1f(p.u.uFov, fov); gl.bindVertexArray(o.v.li); gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, Math.floor(o.n.li * (s.detalhe ?? 1)));
    if (o.n.fx && s.fluxo > 0) {
      p = this.p.fluxo; this.comum(p, o, e); gl.uniform2f(p.u.uTela, W / 2, H / 2); gl.uniform1f(p.u.uDpr, this.dpr); gl.uniform1f(p.u.uTempo, s.tempo || 0); gl.uniform1f(p.u.uFluxo, s.fluxo); gl.uniform3fv(p.u.uFl, Object.values(FLUXOS).flatMap(hex)); gl.bindVertexArray(o.v.fx);
      gl.uniform1f(p.u.uForca, 1); gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, o.n.fx); gl.depthFunc(gl.GREATER); gl.uniform1f(p.u.uForca, .62); gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, o.n.fx); gl.depthFunc(gl.LEQUAL);
    }
    gl.depthMask(true); gl.bindVertexArray(null);
  }
  /** ponto do modelo -> pixels CSS na tela, já com o deslocamento do grupo */
  projetar(p, grupo) { const { e, o } = this.ult, i = o.grupos.indexOf(grupo), q = [0, 1, 2].map(k => p[k] + (i < 0 ? 0 : e.off[i * 3 + k])), m = e.vp, w = m[3] * q[0] + m[7] * q[1] + m[11] * q[2] + m[15]; return [((m[0] * q[0] + m[4] * q[1] + m[8] * q[2] + m[12]) / w * .5 + .5) * this.w, (.5 - (m[1] * q[0] + m[5] * q[1] + m[9] * q[2] + m[13]) / w * .5) * this.h]; }
}
