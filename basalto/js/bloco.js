// O bloco: uma pedra de colunas hexagonais que se abre em cinco estratos conforme a rolagem.
// Tudo é um prisma hexagonal instanciado; os padrões de cada estrato surgem quando ele ganha foco.
import { calmo, lim, mix, suave, entre, estreito, laco, ponteiro, programa, medir, RUIDO } from './comum.js';

const R3 = Math.sqrt(3), RAIO = 6, ALT = 2, DIR = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]];
const sorte = (a, b = 0) => { const s = Math.sin(a * 127.1 + b * 311.7 + 7.3) * 43758.5453; return s - Math.floor(s); };
const dh = (q, r) => (Math.abs(q) + Math.abs(r) + Math.abs(q + r)) / 2, xy = (q, r) => [1.5 * q, R3 * (r + q / 2)];
const APPS = [[-3, 0], [0, -3], [1, 1], [4, -2], [-1, 4]], FONTES = [[-4, 0], [-1, -3], [3, -5], [3, 0], [0, 4], [-5, 5]], GRUPOS = [[0, 0], [2, 1], [-2, -1], [-1, 3], [1, -3], [3, -2], [-3, 2]];

function pedras() {
  const cel = []; for (let q = -RAIO; q <= RAIO; q++) for (let r = -RAIO; r <= RAIO; r++) { const d = dh(q, r); if (d <= RAIO && !(d === RAIO && sorte(q, r) < .5)) cel.push([q, r]); }
  const id = new Map(cel.map((c, i) => [c.join(), i])), viz = (i, k) => id.get([cel[i][0] + DIR[k][0], cel[i][1] + DIR[k][1]].join()) ?? -1;
  // integração: árvore que alcança todas as colunas a partir do centro
  const prof = cel.map(() => -1), pai = cel.map(() => 6), masc = cel.map(() => 0); let borda = [id.get('0,0')]; prof[borda[0]] = 0;
  for (let n = 0; borda.length; n++) { const j = Math.floor(sorte(n, 3) * borda.length), i = borda[j], op = DIR.map((_, k) => k).filter(k => viz(i, k) >= 0 && prof[viz(i, k)] < 0); if (!op.length) { borda.splice(j, 1); continue; } const k = op[Math.floor(sorte(n, 5) * op.length)], v = viz(i, k); prof[v] = prof[i] + 1; pai[v] = (k + 3) % 6; masc[i] |= 1 << k; masc[v] |= 1 << pai[v]; borda.push(v); }
  // modelo: grupos de sete colunas, cada um com o seu contorno
  const grupo = cel.map(([q, r]) => { for (let a = -6; a <= 6; a++) for (let b = -6; b <= 6; b++) if (dh(q - 2 * a + b, r - a - 3 * b) <= 1) return a * 20 + b; return 999; });
  const o = []; for (let e = 0; e < 5; e++) cel.forEach(([q, r], i) => {
    let m = 0, tp = 0; if (e === 0) tp = FONTES.some(f => f[0] === q && f[1] === r) ? 1 : 0; if (e === 1) { m = masc[i] + 64 * pai[i]; tp = prof[i]; }
    if (e === 2) { for (let k = 0; k < 6; k++) { const v = viz(i, k); if (v < 0 || grupo[v] !== grupo[i]) m |= 1 << k; } tp = sorte(grupo[i], 9); }
    if (e === 4) tp = APPS.some(f => f[0] === q && f[1] === r) ? 1 : 0; o.push(...xy(q, r), e * ALT, ALT, sorte(q + e * 13, r), e, m, tp);
  });
  // fios de lava que ligam os estratos por dentro
  for (let n = 0, k = 0; n < 60 && k < 26; n++) { const c = cel[Math.floor(sorte(n, 21) * cel.length)]; if (dh(...c) > 5) continue; k++; o.push(...xy(...c), 0, 1, sorte(n, 4), 5, 0, 0); }
  return new Float32Array(o);
}
function prisma() { // posição unitária (x, y, topo), normal, u da face
  const v = [], p = k => [Math.cos(k * Math.PI / 3), Math.sin(k * Math.PI / 3)]; for (let k = 0; k < 6; k++) { const a = p(k), b = p(k + 1), n = [Math.cos((k + .5) * Math.PI / 3), Math.sin((k + .5) * Math.PI / 3)]; v.push(0, 0, 1, 0, 0, 1, 0, ...a, 1, 0, 0, 1, 0, ...b, 1, 0, 0, 1, 0); for (const [q, z, u] of [[a, 0, -1], [b, 0, 1], [b, 1, 1], [a, 0, -1], [b, 1, 1], [a, 1, -1]]) v.push(...q, z, ...n, 0, u); }
  return new Float32Array(v);
}
const ONDA = `float onda(vec2 p,float t){ return .5+.5*sin(p.x*.42+t*.55+1.5*sin(p.y*.36-t*.31))*cos(p.y*.47-t*.38+.9*sin(p.x*.27+t*.2)); }`;
const V = `layout(location=0) in vec3 aP; layout(location=1) in vec4 aN; layout(location=2) in vec4 iA; layout(location=3) in vec4 iB;
uniform mat4 uM; uniform vec2 uD; uniform float uOff[5], uVis[5], uFoco[5], uT, uFio, uTeto; out vec3 vW; out vec3 vN; out vec2 vL; out float vU,vH,vZ; flat out vec4 vB; flat out float vF,vS,vC; ${ONDA}
void main(){ float e=iB.y; vec2 c=iA.xy; vec3 p; vC=fract(sin(dot(iA.xy,vec2(12.98,78.23)))*4375.54); vB=iB; vN=aN.xyz; vU=aN.w; vH=aP.z; vL=aP.xy; vF=0.; vS=1.;
  if(e>4.5){ p=vec3(c+aP.xy*.055*uFio,mix(.6,uTeto,aP.z)); vZ=p.z; }
  else { int i=int(e+.5); float f=uFoco[i], at=clamp(uVis[i]*1.7-iB.x*.7,0.,1.); at=at*at*(3.-2.*at); vF=f; vS=at; float h=iA.w;
    if(i==0){ c*=1.+.17*f; h*=mix(1.,.28+1.25*iB.x+iB.w*.7,f); } else if(i==2) h*=1.+f*(iB.w-.4)*.75; else if(i==3) h+=f*(onda(c,uT)*2.6-.5); else if(i==4) h+=(iB.x-.5)*.55+iB.w*f*1.5;
    float z=iA.z+uOff[i]+(uOff[i]>0.?sin(uT*.6+iB.x*6.28)*.05*min(1.,uOff[i]):0.); p=vec3(c+aP.xy*.965*mix(.0,1.,at),z+aP.z*h*mix(.6,1.,at)+(1.-at)*2.*iB.x); vZ=h; }
  vW=p; gl_Position=uM*vec4(p,1.); gl_Position.xy+=uD*gl_Position.w; }`;
const F = `in vec3 vW,vN; in vec2 vL; in float vU,vH,vZ; flat in vec4 vB; flat in float vF,vS,vC; uniform float uT,uLuz[5],uAberto,uFio; uniform vec3 uOlho; out vec4 o; ${RUIDO} ${ONDA}
const vec3 LAVA=vec3(.949,.255,.106), OSSO=vec3(.961,.961,.953), QUENTE=vec3(1.,.62,.36);
vec2 dir(int k){ float a=radians(30.+60.*float(k)); return vec2(cos(a),sin(a)); }
void main(){ int e=int(vB.y+.5); vec3 c; float s=vB.x;
  if(e==5){ float p=fract(vW.z*.055-uT*.16+s*7.); o=vec4(mix(LAVA*.42,QUENTE,smoothstep(.72,.98,p)*step(p,.985))*uFio,1.); return; }
  if(vS<.02) discard;
  vec3 N=normalize(vN), Lz=normalize(vec3(-.55,-.62,.72)); float dif=max(dot(N,Lz),0.), con=max(dot(N,normalize(vec3(.9,-.35,.1))),0.); vec3 vista=normalize(uOlho-vW); float f=vF;
  if(N.z>.5){ float d=0.; for(int k=0;k<3;k++) d=max(d,abs(dot(vL,dir(k)))/.866); float w=fwidth(d)*1.2;
    float gr=vn(vL*7.+s*40.)*.5+vn(vL*19.+s*9.)*.5; c=vec3(.105,.10,.10)*(.65+.7*gr)*(.8+.5*dif)*(.8+.4*s);
    // crosta: o corte ainda está quente nas juntas
    float q=(e==4?mix(.55*smoothstep(8.,1.,length(vW.xy-vL)),0.,uAberto):uAberto)*(1.-.75*f); float junta=smoothstep(.62,1.,d+.35*(fbm(vL*2.2+s*31.)-.5)); c+=LAVA*q*junta*(.55+.35*sin(uT*.8+s*12.)); c+=QUENTE*q*smoothstep(.93,1.,d)*.35;
    if(e==0){ vec3 t=vB.w>.5?OSSO*.92:mix(vec3(.12),vec3(.42,.42,.41),step(.72,s)); c=mix(c,t*(.75+.3*gr)*(.75+.4*dif),f*(vB.w>.5?1.:.8)); }
    if(e==1){ int m=int(vB.z+.5), pai=m/64; m=m%64; float br=0., tr=0.; for(int k=0;k<6;k++) if((m>>k&1)==1){ vec2 D=dir(k); float a=dot(vL,D), l=abs(dot(vL,vec2(-D.y,D.x))); if(a>-.03){ float pos=vB.w+(k==pai?-a:a)/1.732; float ln=smoothstep(.075+w,.075,l); tr=max(tr,ln); float g=fract(pos*.115-uT*.22); br=max(br,ln*smoothstep(.25,.9,g)); } } float no=smoothstep(.2+w,.2,length(vL)); c=mix(c,vec3(.52),tr*f*.55); c=mix(c,mix(LAVA,QUENTE,br*.7),br*f); c=mix(c,OSSO*(vB.w<.5?1.:.72),no*f*step(.5,step(vB.w,.5)+step(.62,s))); }
    if(e==2){ int m=int(vB.z+.5); float b=0.; for(int k=0;k<6;k++) if((m>>k&1)==1) b=max(b,dot(vL,dir(k))/.866); vec3 t=vB.w>.80?OSSO*.9:vB.w>.55?vec3(.46,.46,.45):vB.w>.42?LAVA*.95:vec3(.15); c=mix(c,t*(.82+.25*gr)*(.8+.3*dif),f); c=mix(c,vB.w>.42?vec3(.05):OSSO*.8,smoothstep(.80-w,.80,b)*smoothstep(.90+w,.90,b)*f*.9); }
    if(e==3){ float v=onda(vW.xy,uT); vec3 t=mix(vec3(.06,.05,.05),LAVA*.55,smoothstep(.25,.55,v)); t=mix(t,LAVA,smoothstep(.5,.72,v)); t=mix(t,QUENTE,smoothstep(.72,.88,v)); t=mix(t,OSSO,smoothstep(.88,.97,v)); c=mix(c,t*(.86+.2*gr),f); }
    if(e==4&&vB.w>.5){ vec3 t=OSSO*.95; float bar=0.; if(abs(vL.x)<.56&&abs(vL.y)<.5){ float yy=vL.y*4.+2.; float n=floor(yy); bar=step(.28,fract(yy))*step(fract(yy),.8)*step(vL.x,-.1+.62*h21(vec2(n,s*9.))); } t=mix(t,h21(vec2(floor(vL.y*4.+2.),s*3.))>.72?LAVA:vec3(.09),bar); c=mix(c,t,f); }
    c+=OSSO*.34*smoothstep(1.-w*1.6,1.-w*.5,d)*(e==4?1.:mix(uAberto,1.,f)); }
  else { float z=vH*vZ, gr=vn(vec2(vU*5.+s*50.,z*2.2))*.55+vn(vec2(vU*16.,z*13.)+s*20.)*.45; float por=smoothstep(.80,.9,vn(vec2(vU*9.+s*11.,z*8.)));
    c=vec3(.112,.112,.114)*(.45+.9*gr)*(.22+1.7*dif+.25*con)*(.62+.7*vC); c*=1.-.5*por; float fr=pow(1.-max(dot(N,vista),0.),3.); c+=vec3(.085)*fr;
    c+=LAVA*con*con*mix(.05,.10,uAberto); float base=exp(-z*2.4), topo=exp(-(vZ-z)*3.2); c+=LAVA*uAberto*(e==0?.0:1.)*base*(.42+.3*vn(vec2(vU*2.+s*30.,uT*.3)))*(1.-.35*f); 
    if(e==3) c+=mix(LAVA,QUENTE,.25)*f*onda(vW.xy,uT)*topo*.7; c*=mix(1.,smoothstep(-.4,1.5,z),e==0||e==3?f:.0);
    float w=fwidth(vU); c+=OSSO*.13*smoothstep(1.-w*1.8,1.-w*.6,abs(vU))*(.4+dif); float wz=fwidth(vH); c+=OSSO*.20*smoothstep(1.-wz*1.8,1.-wz*.5,vH)*(e==4?1.:mix(uAberto,1.,f)); }
  o=vec4(mix(vec3(.051),c,uLuz[min(e,4)]),1.); }`;

// --- quadros da rolagem ---
const FECHADO = () => ({ az: -28, el: 24, dist: 63, z: 4.6, desl: [.2, 0], off: [0, 0, 0, 0, 0], vis: [1, 1, 1, 1, 1], foco: [0, 0, 0, 0, 0], luz: [1, 1, 1, 1, 1], fio: 0, aberto: 0 });
const VAO = 4.4, foca = (i, o) => { const q = FECHADO(); q.aberto = 1; q.fio = .8; for (let k = 0; k < 5; k++) { q.off[k] = k * VAO + (k > i ? 9 + (k - i) * 3 : k < i ? -3.2 : 0); q.vis[k] = k > i ? 0 : 1; q.luz[k] = k === i ? 1 : .42; } q.foco[i] = 1; q.z = i * (ALT + VAO) + .4; q.dist = 70; q.el = 43; q.desl = [.215, .04]; return Object.assign(q, o); };
const Q = [FECHADO(), Object.assign(FECHADO(), { az: -34, el: 21, dist: 122, z: 13.6, desl: [.16, 0], off: [0, 1, 2, 3, 4].map(k => k * VAO), foco: [.7, .8, .8, .8, .8], fio: 1, aberto: 1 }),
  foca(0, { az: -30, el: 37, dist: 74 }), foca(1, { az: -18, el: 50 }), foca(2, { az: -36, el: 45 }), foca(3, { az: -22, el: 36, dist: 76 }), foca(4, { az: -34, el: 40 })];
const NOMES = ['Fontes', 'Integração', 'Modelo da operação', 'Inteligência', 'Aplicações'];
const ROT = [[], NOMES.map((n, i) => [n, [9.4, -1.8, i * ALT + 1], i, 'lado']), ['Prontuário', 'ERP', 'Armazém', 'Catracas', 'Sensores', 'Planilhas'].map((n, i) => [n, xy(...FONTES[i]).map(v => v * 1.17), 0, 'cima']),
  [], ['Leito', 'Lote', 'Paciente', 'Doca', 'Crachá', 'Turno'].map((n, i) => [n, xy(...GRUPOS[[0, 3, 2, 5, 4, 6][i]]), 2, 'cima']), [], ['Painel', 'Relatório', 'Projetos', 'Celular', 'Alertas'].map((n, i) => [n, xy(...APPS[i]), 4, 'cima'])];

const POUCOS = { 4: ['Lote', 'Paciente', 'Doca'], 6: ['Painel', 'Projetos', 'Alertas'] }; // no celular, só os que cabem

function camera(q, asp) {
  const a = q.az * Math.PI / 180, e = q.el * Math.PI / 180, f = [-Math.sin(-a) * Math.cos(e), Math.cos(a) * Math.cos(e), -Math.sin(e)], alvo = [0, 0, q.z], o = alvo.map((v, i) => v - f[i] * q.dist);
  const r = [Math.cos(a), Math.sin(a) * -1 * -1, 0]; // direita no plano do chão
  const n = Math.hypot(f[0], f[1]); r[0] = f[1] / n; r[1] = -f[0] / n; const u = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2], r[0] * f[1] - r[1] * f[0]], t = 1 / Math.tan(11 * Math.PI / 180), N = 5, L = 400, A = (L + N) / (N - L), B = 2 * L * N / (N - L), d = v => v[0] * o[0] + v[1] * o[1] + v[2] * o[2];
  const m = []; for (let i = 0; i < 3; i++) m.push(r[i] * t / asp, u[i] * t, -f[i] * A, f[i]); m.push(-d(r) * t / asp, -d(u) * t, d(f) * A + B, -d(f)); return { m, o };
}

export function bloco() {
  const sec = document.getElementById('sistema'), c = document.getElementById('bloco'), caixa = document.getElementById('rotulos'), passos = [...sec.querySelectorAll('.passo')], gl = c.getContext('webgl2', { antialias: true, alpha: false }); if (!gl) throw new Error('sem WebGL2');
  const p = programa(gl, V, F), geo = prisma(), inst = pedras(), nI = inst.length / 8, buf = (d, a) => { gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, d, gl.STATIC_DRAW); a.forEach(([l, n, st, off, div]) => { gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, n, gl.FLOAT, false, st, off); gl.vertexAttribDivisor(l, div); }); };
  buf(geo, [[0, 3, 28, 0, 0], [1, 4, 28, 12, 0]]); buf(inst, [[2, 4, 32, 0, 1], [3, 4, 32, 16, 1]]); gl.enable(gl.DEPTH_TEST); gl.clearColor(.051, .051, .051, 1);
  c.addEventListener('webglcontextlost', e => { e.preventDefault(); document.documentElement.classList.add('sem-gl'); });
  const vivos = new Map(); let s = -1, px = 0, py = 0, ult = 0, antes = '', lento = 0;
  laco(sec, t => {
    const b = sec.getBoundingClientRect(), n = Q.length, alvo = lim(-b.top / (b.height - innerHeight)) * (n - 1), dt = Math.min(50, t - ult); ult = t; s = s < 0 || calmo ? alvo : Math.abs(alvo - s) < .0004 ? alvo : s + (alvo - s) * (1 - Math.exp(-dt / 110));
    const i = Math.min(n - 2, Math.floor(s)), k = suave((s - i - .22) / .56), q = entre(Q[i], Q[i + 1], k), nar = estreito(); px += (ponteiro.x - px) * .05; py += (ponteiro.y - py) * .05;
    const chave = [s.toFixed(4), c.clientWidth, c.clientHeight].join(); if (calmo && chave === antes) return; antes = chave; if (dt > 34) lento++; else if (lento < 24) lento = Math.max(0, lento - .5);
    const D = medir(c, lento > 24 ? 1 : 2), asp = c.width / c.height, W = c.clientWidth, H = c.clientHeight, T = calmo ? 3 : t / 1000; if (!calmo) { q.az += px * 5 + Math.sin(T * .12) * 3; q.el -= py * 2.5; }
    if (nar) { q.dist *= Math.max(1, 1.02 / asp * mix(.93, 1, lim(s - 1)) * mix(1, .88, lim(1 - Math.abs(s - 1)))); q.desl = [0, -.26]; } else q.dist *= Math.max(1, 1.62 / asp);
    const { m, o } = camera(q, asp), U = p.u; gl.viewport(0, 0, c.width, c.height); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); gl.useProgram(p);
    gl.uniformMatrix4fv(U.uM, false, m); gl.uniform2f(U.uD, q.desl[0] * 2, q.desl[1] * 2); gl.uniform1fv(U.uOff, q.off); gl.uniform1fv(U.uVis, q.vis); gl.uniform1fv(U.uFoco, q.foco); gl.uniform1fv(U.uLuz, q.luz); gl.uniform1f(U.uT, T); gl.uniform1f(U.uFio, q.fio); gl.uniform1f(U.uAberto, q.aberto); gl.uniform3fv(U.uOlho, o); 
    let teto = 1; for (let e = 0; e < 5; e++) if (q.vis[e] > .3) teto = e * ALT + q.off[e] + 1; gl.uniform1f(U.uTeto, teto); gl.drawArraysInstanced(gl.TRIANGLES, 0, geo.length / 7, nI);
    passos.forEach((el, j) => { const o = lim(1 - (Math.abs(s - j) - .24) / .16); el.style.opacity = o; el.style.visibility = o > .01 ? 'visible' : 'hidden'; });
    // rótulos presos às pedras
    const j = Math.round(s), fo = lim(1 - (Math.abs(s - j) - .16) / .1), usados = new Set(); if (fo > 0) for (const [nome, a, e, tipo] of ROT[j]) {
      if (nar && POUCOS[j] && !POUCOS[j].includes(nome)) continue; const txt = nar && nome === NOMES[2] ? 'Modelo' : nome;
      const ch = j + txt; usados.add(ch); let el = vivos.get(ch); if (!el) { el = document.createElement('div'); el.className = 'rotulo ' + tipo; const sp = document.createElement('span'); sp.textContent = txt; el.append(sp); caixa.append(el); vivos.set(ch, el); el.larg = sp.offsetWidth; }
      const z = tipo === 'lado' ? a[2] + q.off[e] : e * ALT + q.off[e] + (e === 4 ? 3.6 : e === 0 ? 2 * (.98 + 1.25 * sorte(...FONTES[ROT[j].findIndex(v => v[0] === txt)])) : 2.6), P = [0, 1, 3].map(r => m[r] * a[0] + m[4 + r] * a[1] + m[8 + r] * z + m[12 + r]), x = (P[0] / P[2] + q.desl[0] * 2 + 1) / 2 * W, y = (1 - P[1] / P[2] - q.desl[1] * 2) / 2 * H, x0 = tipo === 'lado' ? x : x - el.larg / 2, x1 = tipo === 'lado' ? x + el.larg + (nar ? 17 : 54) : x + el.larg / 2;
      el.style.transform = `translate(${x.toFixed(1)}px,${y.toFixed(1)}px)`; el.style.opacity = x0 > 6 && x1 < W - 6 && y > 50 ? fo : 0;
    }
    for (const [ch, el] of vivos) if (!usados.has(ch)) { el.remove(); vivos.delete(ch); }
  });
}
