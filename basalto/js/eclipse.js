// Contato: o eclipse da marca, com a borda ainda incandescente.
import { calmo, estreito, laco, ponteiro, programa, medir, RUIDO } from './comum.js';
const F = `uniform vec2 uR,uC,uM; uniform float uE,uT; out vec4 o; ${RUIDO}
void main(){ vec2 p=(gl_FragCoord.xy-uC*uR)/uE; p.y=-p.y; p+=vec2(65.32,50.); // coordenadas do símbolo
  vec2 L=p-vec2(80.64,50.); vec2 S=p-vec2(50.,50.)-uM*vec2(1.6,1.2); float ang=atan(S.y,S.x); float r=length(S), rl=length(L);
  float tur=fbm(vec2(cos(ang),sin(ang))*3.2+vec2(uT*.06,-uT*.04)); float px=1.2/uE; float dentro=smoothstep(50.+px,50.-px,r), lua=smoothstep(54.43-px,54.43+px,rl); float cresc=dentro*lua;
  vec3 c=vec3(.051); float fora=max(r-50.,0.); float esq=smoothstep(.35,-.9,S.x/max(r,1.)); float coroa=exp(-fora*(.085+.07*tur))*esq*(1.-dentro); c+=vec3(.949,.255,.106)*coroa*(.30+.75*tur)*.62; 
  float f=fbm(S*.07+vec2(uT*.05,uT*.03)+fbm(S*.045-uT*.04)*2.4); vec3 lava=mix(vec3(.78,.15,.05),vec3(.949,.255,.106),smoothstep(.32,.46,f)); lava=mix(lava,vec3(1.,.60,.36),smoothstep(.52,.70,f)); c=mix(c,lava,cresc);
  // a lua: basalto com as sete barras gravadas
  float l=smoothstep(50.+px,50.-px,rl); float b=mod(p.y,15.152); float bar=smoothstep(-px,px,b)*smoothstep(9.09+px,9.09-px,b); float luz=.055+.12*smoothstep(-20.,-52.,L.x)+.05*vn(p*vec2(.12,1.4)); vec3 pedra=mix(vec3(.051),vec3(luz)*vec3(1.,.93,.90),bar); pedra+=vec3(.949,.255,.106)*bar*.42*exp(-(50.-rl)*.12)*smoothstep(.1,-.8,L.x/50.); c=mix(c,pedra,l);
  c+=(h21(gl_FragCoord.xy+fract(uT)*37.)-.5)*.016; o=vec4(c,1.); }`;
export function eclipse(c) {
  const gl = c.getContext('webgl2', { antialias: false, alpha: false }); if (!gl) throw new Error('sem WebGL2'); const p = programa(gl, 'void main(){ vec2 q=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.); gl_Position=vec4(q,0.,1.); }', F); let mx = 0, my = 0, antes = '';
  laco(c, t => { const ch = c.clientWidth + ',' + c.clientHeight; if (calmo && ch === antes) return; antes = ch; const D = medir(c, 1.5), nar = estreito(); mx += (ponteiro.x - mx) * .04; my += (ponteiro.y - my) * .04; const W = c.width, H = c.height, e = nar ? Math.min(W / 142, H * .5 / 100) : Math.min(W * .56 / 130.64, H * .82 / 100);
    gl.viewport(0, 0, W, H); gl.useProgram(p); gl.uniform2f(p.u.uR, W, H); gl.uniform2f(p.u.uC, nar ? .5 : .745, nar ? .68 : .5); gl.uniform2f(p.u.uM, calmo ? 0 : mx, calmo ? 0 : my); gl.uniform1f(p.u.uE, e); gl.uniform1f(p.u.uT, calmo ? 5 : t / 1000); gl.drawArrays(gl.TRIANGLES, 0, 3); });
}
