// Capa: colunas de basalto (prismas hexagonais) que refratam um campo líquido de lava.
// Tudo num shader de tela cheia: quatro fileiras de colunas, cada face com a sua refração e uma leve dispersão de cor.
import { calmo, laco, ponteiro, programa, medir, RUIDO, estreito } from './comum.js';
const F = `uniform vec2 uR; uniform float uT; uniform vec2 uM; uniform float uS; uniform float uK; uniform float uNar; out vec4 o; ${RUIDO}
const vec3 PRETO=vec3(.051), LAVA=vec3(.949,.255,.106), OSSO=vec3(.961,.961,.953);
float campo(vec2 p){ float t=uT*.085; vec2 q=vec2(fbm(p*vec2(.62,.85)+vec2(t,-t*.6)), fbm(p*vec2(.7,.8)+vec2(4.7-t*.8,t*.5))); float f=fbm(p*vec2(.5,.95)+q*2.6+vec2(-t*.7,t*.35)); 
  // uma corrente larga atravessa as colunas; o ruído a dobra e a rasga
  float y=.42+.16*p.x*.55+.20*sin(p.x*1.55-uT*.16)+.09*sin(p.x*3.1+uT*.11)+(q.x-.47)*1.1; float d=(p.y-y)/.34; return clamp((f-.47)*2.1+.80*exp(-d*d)+.10,0.,1.); }
// temperatura -> cor: rocha, brasa, lava, incandescente, e de novo rocha
vec3 calor(float v){ vec3 c=mix(vec3(.02,.017,.018),vec3(.10,.03,.018),smoothstep(.10,.26,v)); c=mix(c,vec3(.52,.075,.022),smoothstep(.24,.38,v)); c=mix(c,LAVA*1.04,smoothstep(.36,.50,v)); c=mix(c,vec3(1.,.56,.34),smoothstep(.54,.66,v)); c=mix(c,OSSO,smoothstep(.65,.74,v)); c=mix(c,vec3(.74,.70,.70),smoothstep(.76,.84,v)); c=mix(c,vec3(.13,.12,.125),smoothstep(.84,.95,v)); return c; }
float altura(float id, float fil){ float x=(id*3.+mod(fil,2.)*1.5)/uK; float r=h21(vec2(id,fil*7.3));
  float b=mix(.17,.47,smoothstep(.12,1.02,x))*mix(1.,.86,uNar)+uNar*.02; b+=.13*(r-.5)+fil*.052; b+=.035*sin(uT*.35+r*20.+x*5.); float m=exp(-pow((x-uM.x)*4.6,2.))*uM.y; b+=m*.085*(.6+r); return b-uS*(.12+.5*r); }
void main(){ vec2 uv=gl_FragCoord.xy/uR; float asp=uR.x/uR.y; vec3 col=PRETO;
  float glow=0.; for(int i=0;i<5;i++){ float x=(float(i)+.5)/5.; float v=campo(vec2(x*asp*1.7,.55)); glow+=smoothstep(.35,.7,v)*exp(-pow((uv.x-x)*3.2,2.)); } col+=(LAVA*.10+vec3(.02,.014,.012))*glow*smoothstep(1.,.25,uv.y)*smoothstep(.1,.7,uv.x+.15);
  float U=uv.x*uK; bool hit=false;
  for(int k=0;k<5;k++){ float fil=float(k), off=mod(fil,2.)*1.5; float id=floor((U-off)/3.+.5); float u=U-off-id*3.; if(abs(u)>1.) continue;
    float h=altura(id,fil), s=.62/uK*asp*.5, b=min(1.,2.*(1.-abs(u)))*s*.866; float yf=h-b, yb=h+b; if(uv.y>yb) continue;
    float seed=h21(vec2(id*3.1,fil*5.7)); float dist=1.-fil*.115; bool topo=uv.y>yf; vec3 c;
    if(topo){ float e=(uv.y-h)/s; vec2 pp=vec2((id*3.+off+u*.4)/uK*asp*1.7,h*1.4+e*.05+seed*.3); float v=campo(pp+vec2(.3,.9)); c=calor(v)*.34+vec3(.06,.058,.058)*(1.+e); c+=OSSO*.16*smoothstep(.6,1.,1.-abs(e+.72)*2.)*.4; }
    else { float face=u<-.5?-1.:u>.5?1.:0.; float l=face==0.?u*2.:(face<0.?(u+.75)*4.:(u-.75)*4.);  // -1..1 dentro da face
      float base=(id*3.+off+face*.75)/uK*asp*1.7; float prof=(yf-uv.y); float curva=l*l*.10; float bordaT=exp(-prof*16.), bordaB=exp(-uv.y*13.);
      vec2 p=vec2(base+l*(.17+.12*bordaT)+face*.42+seed*.16, uv.y*1.7+curva*(1.+1.6*bordaT-1.4*bordaB)+face*.13+(seed-.5)*.34-fil*.12); p.y+=.12*bordaT*(1.-l*l); 
      float ab=.013+.02*abs(l)+.02*bordaT; float r=calor(campo(p+vec2(0.,ab))).r; vec3 g=calor(campo(p)); vec3 bb=calor(campo(p-vec2(0.,ab))); c=vec3(r,g.g,mix(g.b,bb.b,.8));
      float som=(face==0.?1.:face<0.?.6:.42)*(1.-.35*l*l); c*=som; c+=vec3(.028)*(face==0.?1.:.5); c*=mix(1.,.72,smoothstep(.25,0.,uv.y)); 
      float q=min(abs(u-.5),abs(u+.5)); float px=uK/uR.x; c+=OSSO*.10*smoothstep(1.6*px,.2*px,q); }
    float px=uK/uR.x, dy=1./uR.y; float ar=smoothstep(2.2*dy,.4*dy,abs(uv.y-yf))*.34+smoothstep(2.*dy,.4*dy,abs(uv.y-yb))*.16; c+=mix(OSSO,LAVA+.25,.25)*ar*(topo?1.:.8);
    c*=mix(.55,1.,smoothstep(0.,2.4*px,1.-abs(u))); c*=dist*dist; col=c+LAVA*.012*fil*glow; break; }
  col+=(h21(gl_FragCoord.xy+fract(uT)*61.)-.5)*.018; o=vec4(col,1.); }`;
export function capa(c) {
  const gl = c.getContext('webgl2', { antialias: false, alpha: false }); if (!gl) throw new Error('sem WebGL2');
  const p = programa(gl, 'void main(){ vec2 q=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.); gl_Position=vec4(q,0.,1.); }', F); let mx = .8, mf = 0, ant = 0, q = 1.5, lento = 0, n = 0;
  c.addEventListener('webglcontextlost', e => { e.preventDefault(); document.documentElement.classList.add('sem-gl'); });
  let dentro = 0; addEventListener('pointermove', e => { if (e.pointerType === 'mouse') dentro = scrollY < innerHeight ? 1 : 0; }, { passive: true });
  laco(c, t => {
    const dt = t - ant; ant = t; if (calmo && n > 2 && c.dataset.w === c.clientWidth + '') return; n++; c.dataset.w = c.clientWidth;
    // reduz a resolução se a GPU não acompanhar
    if (dt > 30 && dt < 400) lento++; else lento = Math.max(0, lento - 1); if (lento > 14 && q > .5) { q = Math.max(.5, q * .75); lento = 0; }
    medir(c, q); mx += ((ponteiro.x + 1) / 2 - mx) * .05; mf += (dentro - mf) * .04; gl.viewport(0, 0, c.width, c.height); gl.useProgram(p); const nar = estreito();
    gl.uniform2f(p.u.uR, c.width, c.height); gl.uniform1f(p.u.uT, calmo ? 14 : 14 + t / 1000); gl.uniform2f(p.u.uM, mx, mf); gl.uniform1f(p.u.uS, Math.max(0, scrollY / innerHeight)); gl.uniform1f(p.u.uK, nar ? 9 : Math.max(16, Math.min(24, c.clientWidth / 72))); gl.uniform1f(p.u.uNar, nar ? 1 : 0); gl.drawArrays(gl.TRIANGLES, 0, 3);
  });
}
