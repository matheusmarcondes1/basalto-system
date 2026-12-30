"""Vitalis 3D - modelos autorais e descaracterizados (não reproduzem projeto de cliente).
Cada função devolve blocos [(nome, Modelo, elevação_na_vista_explodida)], de baixo para cima."""
from modelo import Modelo
P = 'parede'

def porta(d, w=.9): return (d, w, 0, 2.1, None)
def pav_base(m, W, D, piso='piso', e=.35, folga=.3):
    m.camada('laje').cx(-folga, -folga, -e, W + 2*folga, D + 2*folga, e, 'concreto')
    m.camada('piso').cx(0, 0, 0, W, D, .04, piso)
def paredes(m, segs, h0, z=.04, e=.14):
    for s in segs:
        h = h0
        x1, y1, x2, y2 = s[:4]; v = s[4] if len(s) > 4 else (); mm = s[5] if len(s) > 5 else P
        v2 = [(d, w, pz, min(vh, h - pz), k) for d, w, pz, vh, k in v if pz < h]
        if abs(x2-x1) >= abs(y2-y1): x1, x2 = min(x1, x2)-e/2, max(x1, x2)+e/2
        else: y1, y2, h = min(y1, y2)-e/2+.003, max(y1, y2)+e/2-.003, h-.003
        m.parede(x1, y1, x2, y2, z, h, mm, e, [(d+e/2, w, pz, vh, k) for d, w, pz, vh, k in v2])
def bancada(m, x, y, z, dx, dy, tampo='inox', corpo='branco', h=.9, cuba=True):
    m.cx(x+.04, y+.04, z, dx-.08, dy-.08, h-.05, corpo); m.cx(x, y, z+h-.05, dx, dy, .05, tampo)
    n = max(2, round((dx-.1)/.55)); l = (dx-.12)/n
    for i in range(n): m.cx(x+.06+i*l+.015, y+.02, z+.1, l-.03, .02, h-.2, corpo, 0); m.cx(x+.06+i*l+l*(.8 if i % 2 == 0 else .16), y, z+h-.34, .025, .02, .16, 'aco2', 0)
    if dx > 2.6 and cuba: m.cx(x+dx*.12, y+dy*.22, z+h, .56, dy*.56, .012, 'aco', 0); m.cx(x+dx*.12+.05, y+dy*.22+.05, z+h+.012, .46, dy*.56-.1, .006, 'gesso', 0); m.cil((x+dx*.12+.28, y+dy*.86, z+h), (x+dx*.12+.28, y+dy*.86, z+h+.3), .018, 'aco', n=8); m.cil((x+dx*.12+.28, y+dy*.86, z+h+.3), (x+dx*.12+.28, y+dy*.56, z+h+.27), .018, 'aco', n=8)
def equip(m, x, y, z, t):
    if t == 'micro': m.cx(x, y, z, .24, .32, .06, 'branco'); m.cx(x+.08, y+.22, z+.06, .08, .08, .34, 'branco'); m.cx(x+.03, y+.04, z+.17, .18, .2, .025, 'preto'); m.cil((x+.12, y+.14, z+.22), (x+.12, y+.14, z+.4), .035, 'marinho', n=12); m.cil((x+.12, y+.14, z+.4), (x+.12, y-.02, z+.5), .03, 'marinho', n=12)
    elif t == 'centri': m.cx(x, y, z, .5, .46, .26, 'branco'); m.cil((x+.25, y+.25, z+.26), (x+.25, y+.25, z+.34), .2, 'gesso'); m.cx(x+.08, y-.015, z+.07, .2, .015, .1, 'preto', 0)
    elif t == 'anali': m.cx(x, y, z, .95, .5, .42, 'branco'); m.cx(x, y+.18, z+.42, .95, .32, .3, 'gesso'); m.cx(x+.06, y-.015, z+.08, .4, .015, .24, 'vidrofrio', 0); m.cx(x+.62, y-.015, z+.14, .26, .015, .2, 'preto', 0); [m.cil((x+.12+i*.12, y+.09, z+.42), (x+.12+i*.12, y+.09, z+.5), .03, 'ciano', n=10) for i in range(6)]
    elif t == 'estufa': m.cx(x, y, z, .6, .5, .66, 'inox'); m.cx(x+.06, y-.02, z+.08, .48, .02, .42, 'gesso', 0); m.cx(x+.1, y-.03, z+.13, .3, .01, .3, 'vidrofrio', 0); m.cx(x+.1, y-.02, z+.55, .4, .02, .07, 'preto', 0)
    elif t == 'pc': m.cx(x+.12, y+.14, z, .3, .18, .02, 'preto'); m.cx(x+.24, y+.2, z+.02, .06, .04, .12, 'preto'); m.cx(x, y+.18, z+.12, .54, .05, .34, 'preto'); m.cx(x+.05, y-.06, z, .42, .15, .02, 'gesso')
    elif t == 'frascos': [m.cil((x+i*.13, y+(i % 2)*.12, z), (x+i*.13, y+(i % 2)*.12, z+.16+.05*(i % 3)), .045, 'vidro2', n=12) for i in range(5)]
    elif t == 'balanca': m.cx(x, y, z, .24, .34, .08, 'branco'); m.cil((x+.12, y+.2, z+.08), (x+.12, y+.2, z+.1), .08, 'inox'); m.cx(x+.02, y+.08, z+.08, .2, .24, .26, 'vidro', 0)
def mesa_cir(m, x, y, z):
    m.cx(x+.55, y+.12, z, .6, .4, .12, 'aco2'); m.cx(x+.7, y+.2, z+.12, .3, .24, .7, 'aco'); m.cx(x, y, z+.82, 2.0, .64, .12, 'marinho'); m.cx(x+.1, y+.06, z+.94, .4, .52, .08, 'ciano')
def foco(m, x, y, z, h=2.0):
    m.cil((x, y, z+h), (x, y, z+h+.1), .42, 'branco'); m.cil((x, y, z+h-.03), (x, y, z+h), .34, 'luzbranca'); m.cil((x, y, z+h+.1), (x, y, z+h+.7), .035, 'aco', n=8)
def carro(m, x, y, z, c='azul'):
    m.cx(x, y, z+.12, .6, .45, .75, 'branco'); m.cx(x+.02, y-.01, z+.3, .56, .02, .14, c); m.cx(x+.02, y-.01, z+.52, .56, .02, .14, c); m.cx(x+.1, y+.1, z+.87, .4, .06, .32, 'preto')
def ahu(m, x, y, z, L=4.2, c='branco', B=1.5, H=1.6):
    m.cx(x, y, z+.15, L, B, H, c, .05); m.cx(x+.1, y+.1, z, L-.2, B-.2, .15, 'aco2')
    n = max(2, int(L/1.3))
    for i in range(n): m.cx(x+.1+i*(L-.1)/n, y-.03, z+.3, (L-.1)/n-.1, .03, H-.3, 'gesso')
    m.cx(x+L, y+.3, z+.45, .25, B-.6, H-.7, 'ciano')
def chiller(m, x, y, z, L=4.5, B=2.1, H=2.1):
    m.cx(x, y, z+.1, L, B, H-.35, 'gesso', .05); m.cx(x+.08, y-.03, z+.3, L-.16, .03, H-.8, 'aco2'); m.cx(x+L, y+.1, z+.3, .03, B-.2, H-.8, 'aco2')
    n = int(L/1.45)
    for i in range(n):
        cx_ = x+L*(i+.5)/n; m.cil((cx_, y+B/2, z+H-.25), (cx_, y+B/2, z+H), .62, 'aco'); m.cil((cx_, y+B/2, z+H), (cx_, y+B/2, z+H+.02), .52, 'preto')
def gerador(m, x, y, z, L=4.4):
    m.cx(x, y, z, L, 1.7, .25, 'aco2'); m.cx(x+.05, y+.05, z+.25, L-.1, 1.6, 1.75, 'azul', .06)
    for i in range(5): m.cx(x+.35+i*.42, y+.02, z+.7, .3, .03, .9, 'marinho')
    m.cx(x+L-1.1, y+.02, z+.6, .8, .03, 1.1, 'gesso'); m.cil((x+.6, y+1.2, z+2.0), (x+.6, y+1.2, z+2.9), .12, 'aco')
def tanque(m, x, y, z, r=.8, h=2.6, c='inox'):
    for a, b in ((-.6, -.6), (.6, -.6), (.6, .6), (-.6, .6)): m.cil((x+a*r, y+b*r, z), (x+a*r, y+b*r, z+.55), .05, 'aco2', n=8)
    m.cil((x, y, z+.4), (x, y, z+.7), r*.35, c, r, 28); m.cil((x, y, z+.7), (x, y, z+h), r, c, n=32); m.cil((x, y, z+h), (x, y, z+h+.25), r, c, r*.4, 32); m.cil((x, y, z+h+.25), (x, y, z+h+.55), .16, 'azul', n=14)
def esteira(m, x, y, z, L, c='azul', n=0, B=.7):
    m.cx(x, y, z+.72, L, B, .1, c); m.cx(x, y+.06, z+.82, L, B-.12, .02, 'preto')
    k = max(2, int(L/1.6)+1)
    for i in range(k):
        xx = x+.1+i*(L-.28)/(k-1); m.cx(xx, y+.05, z, .08, .08, .72, 'aco'); m.cx(xx, y+B-.13, z, .08, .08, .72, 'aco')
    for i in range(n): m.cx(x+.25+i*(L-.4)/n, y+.17, z+.84, .36, .34, .28, 'caixa' if i % 3 else 'branco')
def painel_el(m, x, y, z, n=4):
    for i in range(n):
        m.cx(x+i*.82, y, z, .8, .6, 2.1, 'gesso'); m.cx(x+i*.82+.08, y-.02, z+1.3, .64, .02, .5, 'preto'); m.cx(x+i*.82+.12, y-.03, z+1.0, .12, .02, .12, 'luzciano' if i % 2 else 'luzquente')
def bomba(m, x, y, z, c='azul'):
    m.cx(x, y, z, 1.5, .7, .12, 'concreto'); m.cil((x+.1, y+.35, z+.45), (x+.85, y+.35, z+.45), .24, c); m.cil((x+.9, y+.35, z+.45), (x+1.2, y+.35, z+.45), .3, 'marinho'); m.cil((x+1.05, y+.35, z+.7), (x+1.05, y+.35, z+1.1), .09, c)

# ------------------------------------------------------------------ 1. hospital
def hospital(alt=1.55):
    W, D = 34, 17; vp = [.6, 7.2, 13.8, 20.2, 26.8, 33.4]; vq = [.6, 5.9, 11.1, 16.4]; B = []
    f = Modelo('fundacao'); f.camada('solo').cx(-4, -5, -2.2, W+8, D+9, 1.0, 'solo'); f.camada('fundacao')
    for x in vp:
        for y in vq: f.cx(x-.8, y-.8, -1.2, 1.6, 1.6, .35, 'concreto2'); f.cx(x-.25, y-.25, -.85, .5, .5, .85, 'concreto')
    for y in vq: f.cx(.1, y-.15, 0, W-.2, .3, .4, 'concreto')
    B.append(('fundacao', f, 0))
    def estr(n):
        s = Modelo('e'+str(n)); s.camada('estrutura')
        for x in vp:
            for y in vq: s.cx(x-.22, y-.22, .04, .44, .44, 3.3, 'concreto')
        return s
    # térreo: pronto atendimento
    t = Modelo('terreo'); pav_base(t, W, D, 'piso'); z = .04; h = alt
    t.camada('paredes'); paredes(t, [
        (0, D, W, D, [(1.4+i*3.3, 1.8, .9, 1.4, 'vidro') for i in range(10)]), (0, 0, 0, D, [(6.5, 3, 0, 2.6, 'vidro')]),
        (0, 11.2, W, 11.2, [porta(2.2), porta(6), porta(10), porta(14), porta(19), porta(25, 1.6), porta(31)]), (4, 11.2, 4, D), (8, 11.2, 8, D), (12, 11.2, 12, D), (16.4, 11.2, 16.4, D), (22.4, 11.2, 22.4, D), (29, 11.2, 29, D),
        (9.4, 0, 9.4, 8.2, [porta(5.6, 1.6)]), (9.4, 8.2, W, 8.2, [porta(3), porta(9, 1.6), porta(17, 1.6), porta(22)]), (16.8, 0, 16.8, 8.2), (25, 0, 25, 8.2)], h)
    t.camada('mobiliario')
    for i in range(3):
        for j in range(4): t.cadeira(1.6+j*.62, 1.6+i*2.0, z, 'azul' if i % 2 else 'ciano')
    t.cx(5.6, 3.2, z, .7, 4.0, 1.05, 'madeira'); t.cx(5.5, 3.1, z+1.05, .9, 4.2, .05, 'branco')
    for i, x in enumerate((.5, 4.4, 8.4)):
        t.mesa(x+.4, 12.4, z, 1.5, .7, 'madeira'); t.cadeira(x+.9, 13.4, z, 'azul'); t.cx(x+.5, 15.7, z+.35, 1.9, .75, .35, 'ciano')
    for x in (10.2, 12.6): t.leito(x, 5.9, z, 3, 'ciano')
    t.leito(15.6, 3.0, z, 3, 'azul'); carro(t, 11.6, 1.0, z)
    for i in range(3): t.leito(17.6+i*2.5, 3.4, z, 3, 'ciano')
    t.camada('equipamentos'); t.leito(27.0, 4.4, z, 3, 'quente'); t.leito(30.4, 4.4, z, 3, 'quente'); carro(t, 28.6, 5.9, z, 'quente'); carro(t, 32.0, 5.9, z, 'quente')
    t.anel((25.8, 14.4, z+1.0), .78, .34, 'branco', 'x'); t.cx(23.2, 14.05, z+.55, 2.5, .7, .14, 'ciano'); t.cx(23.4, 14.2, z, 1.2, .4, .55, 'gesso')
    bancada(t, 17.0, 15.9, z, 4.8, .7); bancada(t, 30, 15.9, z, 3.4, .7)
    B.append(('terreo', t, 4.2)); B.append(('estrutura_1', estr(1), 4.2))
    # 1º pavimento: centro cirúrgico
    c = Modelo('cirurgico'); pav_base(c, W, D, 'piso2'); c.camada('paredes'); paredes(c, [
        (0, D, W, D, [(2+i*8, 2.4, 1.0, 1.2, 'vidro') for i in range(4)]), (0, 0, 0, D),
        (0, 9.6, W, 9.6, [porta(2.6, 1.6), porta(9, 1.6), porta(15.4, 1.6), porta(22, 1.6), porta(30, 1.2)]), (6.6, 9.6, 6.6, D), (13.2, 9.6, 13.2, D), (19.8, 9.6, 19.8, D), (26.4, 9.6, 26.4, D),
        (0, 6.6, W, 6.6, [porta(2, 1.6), porta(12, 1.2), porta(17), porta(23, .9), porta(30, 1.2)]), (9.5, 0, 9.5, 6.6), (16, 0, 16, 6.6, [porta(3)]), (22, 0, 22, 6.6, [porta(4.4)]), (28, 0, 28, 6.6)], h)
    c.camada('equipamentos')
    for i in range(3):
        x = 1.9+i*6.6; mesa_cir(c, x, 13.0, z); foco(c, x+1, 13.3, z, 1.85); carro(c, x+2.9, 14.2, z); carro(c, x-1.2, 14.4, z, 'ciano'); c.cx(x+.1, 11.2, z, 1.5, .55, .9, 'inox')
    mesa_cir(c, 21.8, 13.0, z); foco(c, 22.8, 13.3, z, 1.85); c.anel((24.6, 13.4, z+1.15), .8, .13, 'azul', 'x')
    for i in range(4): c.leito(1.0+i*2.15, 3.2, z, 3, 'ciano')
    for i in range(3): c.cx(17+i*1.6, .9, z, 1.3, 1.3, 1.95, 'inox', .05); c.cx(17.2+i*1.6, .86, z+.7, .9, .04, .9, 'marinho')
    bancada(c, 10.2, 1.0, z, 5, .8); bancada(c, 10.2, 3.6, z, 4.4, 1.0); c.porta_palete(22.6, 1.0, z, 3, 2, .6, 1.6, .85, 'x', .8, 'aco'); bancada(c, 28.6, 1, z, 4.6, .7)
    c.camada('mobiliario'); bancada(c, 27.2, 16.0, z, 6, .7); c.mesa(28.6, 12.6, z, 2.6, 1.2, 'madeira')
    B.append(('cirurgico', c, 9.6)); B.append(('estrutura_2', estr(2), 9.6))
    # 2º pavimento: internação
    q = Modelo('internacao'); pav_base(q, W, D, 'piso'); q.camada('paredes'); L = W/7
    paredes(q, [(0, D, W, D, [(i*L+1.0, 2.8, .7, 1.7, 'vidro') for i in range(7)]), (0, 0, 0, D, [(7.4, 1.8, .4, 2, 'vidro')]), (0, 10.4, W, 10.4, [porta(i*L+.5, 1.2) for i in range(7)]), (0, 7, W, 7, [porta(i*L+.5, 1.2) for i in (0, 1, 2, 4, 5, 6)])]
        + [(i*L, 10.4, i*L, D) for i in range(1, 7)] + [(i*L, 0, i*L, 7) for i in range(1, 7)], h)
    paredes(q, [(i*L+2.6, 10.4, i*L+2.6, 12.5) for i in range(7)] + [(i*L+2.6, 12.5, (i+1)*L, 12.5, [porta(.5, .8)]) for i in range(7)], h, e=.1)
    q.camada('mobiliario')
    for i in range(7):
        q.leito(i*L+4.5, 13.4, z, 2, 'ciano'); q.cx(i*L+.5, 15.7, z, 1.5, .8, .45, 'azul')
        if i != 3: q.leito(i*L+4.5, 3.4, z, 2, 'ciano'); q.cx(i*L+.5, 5.2, z, .8, 1.3, .45, 'azul')
    q.cx(15.2, 5.6, z, 3.6, .7, 1.05, 'madeira'); q.mesa(15.4, 1.6, z, 3.2, 1.2, 'madeira'); q.cadeira(15.8, 3.1, z); q.cadeira(17.4, 3.1, z)
    B.append(('internacao', q, 15.0)); B.append(('estrutura_3', estr(3), 15.0))
    # sistemas
    s = Modelo('sistemas'); s.camada('ar'); s.duto([(1.5, 8.6, 3), (32, 8.6, 3)], .9, .5)
    for x in (3.3, 9.9, 16.5, 23.1, 30): s.duto([(x, 9.2, 3), (x, 14.6, 3)], .5, .35); s.cx(x-.55, 14.9, 2.72, 1.1, 1.1, .18, 'branco')
    for x in (5, 13, 19, 25, 31): s.duto([(x, 8, 3), (x, 3, 3)], .5, .35); s.cx(x-.55, 1.6, 2.72, 1.1, 1.1, .18, 'branco')
    s.camada('hidraulica').tubo([(1, 10.2, 2.4), (32.6, 10.2, 2.4)], .09, 'azul').tubo([(1, 10.55, 2.4), (32.6, 10.55, 2.4)], .09, 'cobre')
    s.camada('gases')
    for k, cc in enumerate(('verde', 'branco')): s.tubo([(1, 6.6-k*.35, 2.4), (32.6, 6.6-k*.35, 2.4)], .07, cc)
    s.camada('eletrica'); s.cx(1, 7.1, 2.3, 31.6, .4, .1, 'aco2')
    for k in range(3): s.cil((1, 7.2+k*.1, 2.45), (32.6, 7.2+k*.1, 2.45), .035, 'quente', n=8)
    B.append(('sistemas', s, 19.0))
    r = Modelo('cobertura'); r.camada('laje').cx(-.3, -.3, 0, W+.6, D+.6, .35, 'concreto'); r.camada('cobertura').cx(0, 0, .35, W, D, .06, 'gesso')
    for a in ((-.3, -.3, W+.6, .2), (-.3, D+.1, W+.6, .2), (-.3, -.1, .2, D+.2), (W+.1, -.1, .2, D+.2)): r.cx(a[0], a[1], .35, a[2], a[3], .7, 'branco')
    r.camada('equipamentos'); chiller(r, 3, 10.8, .41); chiller(r, 9, 10.8, .41); ahu(r, 17, 11, .41, 5); ahu(r, 24.5, 11, .41, 5); ahu(r, 17, 7.6, .41, 5); gerador(r, 25, 3, .41); tanque(r, 5, 4.6, .41, 1.2, 2.2, 'gesso'); tanque(r, 8.6, 4.6, .41, 1.2, 2.2, 'gesso')
    r.tubo([(7.6, 11, .8), (7.6, 8.6, .8), (17, 8.6, .8)], .12, 'azul'); r.duto([(15, 12, 1), (15, 8.4, 1)], .7, .6)
    for i in range(5):
        for j in range(2): r.cx(11.5+i*2.2, 1.2+j*2.2, .55, 2.0, 1.9, .06, 'marinho')
    B.append(('cobertura', r, 23.6)); return B

# ------------------------------------------------------------------ 2. logística
def logistica():
    W, D, H = 48, 28, 9; B = []
    t = Modelo('patio'); t.camada('terreno').cx(-8, -21, -.5, W+18, D+25, .3, 'grama'); t.cx(-6, -19, -.2, W+14, 19, .14, 'asfalto')
    for i in range(9): t.cx(1.4+i*5.2, -15, -.06, .14, 13.5, .02, 'branco')
    t.camada('paisagismo')
    for x, y in ((-5, 4), (-5, 11), (-5, 18), (-5, 25), (53, 5), (53, 12), (53, 19), (53, 26), (4, 30), (14, 30), (24, 30), (34, 30), (44, 30)): t.arvore(x, y, -.2, 5+(x*y) % 3*.6)
    B.append(('patio', t, 0))
    f = Modelo('galpao'); f.camada('fundacao').cx(0, 0, -.2, W, D, 1.2, 'concreto'); z = 1.0
    f.camada('piso').cx(.1, .1, z, W-.2, D-.2, .03, 'piso'); z += .03
    for i in range(8): f.cx(2.2+i*5.2, .5, z, .12, 5.5, .012, 'azul'); f.cx(5.6+i*5.2, .5, z, .12, 5.5, .012, 'azul')
    f.cx(1, 6.4, z, 46, .14, .012, 'azul')
    f.camada('estrutura')
    for x in (0.2, 8.1, 16, 23.9, 31.8, 39.7, 47.5):
        for y in (.2, 13.8, 27.5): f.cx(x, y, z, .35, .35, H, 'aco2')
    f.camada('vedacao'); f.cx(0, D-.02, z-.03, W, .16, H+.6, 'branco'); f.cx(-.16, 0, z-.03, .16, D+.14, H+.6, 'branco')
    for i in range(24): f.cx(i*2+.95, D-.06, z, .06, .04, H, 'gesso')
    f.camada('docas')
    for i in range(8):
        x = 2.3+i*5.2; f.cx(x+.2, -.45, -.1, 3.1, .45, 1.1, 'concreto2'); f.cx(x+.35, 0, z, 2.8, 1.9, .02, 'aco'); f.cx(x-.1, -.1, z, .3, .3, 3.4, 'marinho'); f.cx(x+3.3, -.1, z, .3, .3, 3.4, 'marinho'); f.cx(x-.1, -.1, z+3.4, 3.7, .3, .5, 'azul')
        if i in (1, 4, 7): f.cx(x+.2, 0, z, 3.1, .08, 3.4, 'gesso')
    f.camada('armazenagem')
    for k, y in enumerate((10.2, 11.5, 15.8, 17.1, 21.4, 22.7)): f.porta_palete(1.6, y, z, 10, 4, 1.1, 2.7, 1.85, 'x', .88)
    f.porta_palete(1.6, 26.3, z, 10, 4, 1.1, 2.7, 1.85, 'x', .88)
    f.camada('operacao')
    for i, j in ((0, 0), (0, 1), (2, 0), (2, 1), (2, 2), (5, 0), (5, 1), (6, 1)):
        x = 2.9+i*5.2; y = 2.4+j*1.25; f.cx(x, y, z, 1.1, 1.0, .12, 'madeira'); f.cx(x+.04, y+.04, z+.12, 1.02, .92, 1.0+.2*(j % 2), 'caixa' if i % 2 else 'piso2')
    for x, y in ((14.8, 7.6), (26, 13.2)):
        f.cx(x, y, z+.15, 1.1, 1.7, .9, 'azul', .06); f.cx(x+.1, y+.3, z+1.05, .9, .9, 1.0, 'vidro'); f.cx(x+.05, y+.25, z+2.05, 1, 1, .08, 'marinho'); f.cx(x+.2, y+1.7, z+.1, .7, .12, 2.3, 'aco2'); f.cx(x+.2, y+1.82, z+.15, .12, 1.0, .06, 'aco'); f.cx(x+.7, y+1.82, z+.15, .12, 1.0, .06, 'aco')
        for a in (x-.05, x+.9):
            for b in (y+.3, y+1.35): f.cil((a, b, z+.2), (a+.22, b, z+.2), .2, 'preto', n=14)
    for x, y in ((9, 7.8), (22, 4.2), (31, 8.6), (12.2, 4.4)): f.pessoa(x, y, z, 'azul')
    # área controlada
    f.camada('sala_controlada'); x0, y0, w, d = 33.4, 9.4, 13.4, 17.6; f.cx(x0, y0, z, w, d, .03, 'piso2'); zz = z+.03
    f.parede(x0, y0, x0, y0+d, zz, 3.4, 'branco', .16); f.parede(x0, y0+d, x0+w, y0+d, zz, 3.4, 'branco', .16)
    f.parede(x0, y0, x0+w, y0, zz, 3.4, 'branco', .16, [(1.2, 2.0, 0, 2.6, None), (4.6, 3.0, .9, 1.7, 'vidrofrio'), (9.0, 3.4, .9, 1.7, 'vidrofrio')])
    f.parede(x0, y0+4.6, x0+w, y0+4.6, zz, 3.4, 'branco', .16, [(1.2, 2.0, 0, 2.6, None)])
    f.porta_palete(x0+4.4, y0+7.2, zz, 3, 2, 1.0, 2.6, 1.5, 'x', .9, 'ciano'); f.porta_palete(x0+4.4, y0+11, zz, 3, 2, 1.0, 2.6, 1.5, 'x', .9, 'ciano'); f.porta_palete(x0+1, y0+16.2, zz, 4, 2, 1.0, 2.7, 1.5, 'x', .9, 'ciano')
    f.mesa(x0+5, y0+1.6, zz, 1.8, .8, 'branco'); f.cadeira(x0+5.6, y0+2.6, zz); f.cx(x0+10.8, y0+3.6, zz, 1.9, .7, 2.0, 'inox'); f.cx(x0+10.9, y0+3.56, zz+.3, 1.7, .04, 1.5, 'vidrofrio')
    B.append(('galpao', f, 0))
    c = Modelo('cobertura'); c.camada('estrutura_cobertura')
    for x in (0.4, 8.3, 16.2, 24.1, 32, 39.9, 47.6):
        c.cx(x-.1, 0, 0, .2, D, .22, 'aco2'); c.cx(x-.1, 0, 1.3, .2, D, .22, 'aco2')
        for i in range(8): y = i*D/8; c.cil((x, y+.1, .15), (x, y+D/16, 1.35), .07, 'aco', n=8); c.cil((x, y+D/16, 1.35), (x, y+D/8-.1, .15), .07, 'aco', n=8)
    for i in range(9): c.cx(0, i*3.45, 1.52, W, .14, .14, 'aco')
    c.camada('cobertura').cx(0, 14, 1.7, W, 14, .16, 'telhado')
    for i in range(6): c.cx(3+i*8, 15, 1.86, 2.2, 12, .1, 'vidro2')
    for i in range(24): c.cx(i*2, 14, 1.86, .1, 14, .05, 'branco')
    B.append(('cobertura', c, 15.5))
    v = Modelo('veiculos'); v.camada('veiculos')
    for i, cc in ((0, 'azul'), (2, 'marinho'), (3, 'ciano'), (6, 'azul')): v.caminhao(2.8+i*5.2, -.5, -.06, 'branco', cc, 8.6, -1)
    B.insert(1, ('veiculos', v, 0)); return B

# ------------------------------------------------------------------ 3. cadeia fria
def cadeia_fria():
    W, D = 26, 15; B = []; t = Modelo('base'); t.camada('terreno').cx(-3, -11, -.5, W+6, D+14, .3, 'papel'); t.cx(-2, -10, -.2, W+4, 10, .1, 'asfalto')
    t.camada('veiculos').caminhao(3.2, -.5, -.1, 'branco', 'azul', 8, -1); B.append(('base', t, 0))
    m = Modelo('camaras'); m.camada('fundacao').cx(0, 0, -.2, W, D, 1.0, 'concreto'); m.camada('isolamento').cx(8.2, 6, .8, 17.6, 8.8, .22, 'ciano'); m.camada('piso').cx(8.2, 6, 1.02, 17.6, 8.8, .1, 'gesso'); m.cx(.1, .1, .8, 8, D-.2, .32, 'piso'); m.cx(8.1, .1, .8, 17.8, 5.8, .32, 'piso2'); z = 1.12; h = 4.4; e = .24
    m.camada('paineis')
    m.parede(.1, D-.12, W, D-.12, z, h, 'branco', e); m.parede(.1, 0, .1, D, z, h, 'branco', e, [])
    m.parede(8.2, 0, 8.2, D, z, h, 'branco', e, [(1.6, 2.2, 0, 3, None)]); m.parede(8.2, 6, W, 6, z, h, 'branco', e, [(2.6, 2.0, 0, 2.8, None), (12.2, 2.0, 0, 2.8, None)]); m.parede(17.2, 6, 17.2, D, z, h, 'branco', e)
    m.camada('portas'); m.cx(12.9, 5.72, z, 2.1, .12, 2.9, 'inox'); m.cx(22.5, 5.72, z, 2.1, .12, 2.9, 'inox'); m.cx(13.1, 5.66, z+1.2, .1, .06, .5, 'azul'); m.cx(22.7, 5.66, z+1.2, .1, .06, .5, 'azul')
    m.camada('armazenagem'); m.porta_palete(9.0, 13.2, z, 3, 2, 1.1, 2.6, 1.75, 'x', .95, 'azul'); m.porta_palete(9.0, 8.8, z, 2, 2, 1.1, 2.6, 1.75, 'x', .95, 'azul')
    m.porta_palete(17.9, 13.2, z, 3, 2, 1.1, 2.6, 1.75, 'x', .95, 'azul'); m.porta_palete(17.9, 8.8, z, 2, 2, 1.1, 2.6, 1.75, 'x', .95, 'azul')
    for x, y in ((9.4, 1.0), (10.8, 1.0), (17, 2.6), (18.4, 2.6)): m.cx(x, y, z, 1.1, 1.0, .12, 'madeira'); m.cx(x+.04, y+.04, z+.12, 1.02, .92, 1.1, 'piso2')
    m.pessoa(14.8, 2.6, z, 'marinho'); m.pessoa(5.6, 3.0, z, 'azul')
    m.camada('evaporadores')
    for x in (9.4, 13.0, 18.4, 22.0):
        m.cx(x, 14.0, z+3.3, 2.7, .7, .8, 'inox', .04)
        for k in range(3): m.cil((x+.5+k*.85, 14.0, z+3.7), (x+.5+k*.85, 13.95, z+3.7), .32, 'marinho', n=22)
    m.camada('casa_maquinas')
    for i in range(3): m.cx(1.0, 6.6+i*2.3, z, 2.6, 1.1, .2, 'aco2'); m.cil((1.2, 7.15+i*2.3, z+.6), (2.7, 7.15+i*2.3, z+.6), .38, 'azul'); m.cil((2.7, 7.15+i*2.3, z+.6), (3.3, 7.15+i*2.3, z+.6), .26, 'marinho')
    m.cil((5.6, 9, z+.5), (5.6, 9, z+2.6), .5, 'inox', n=28); m.cil((5.6, 11.4, z+.5), (5.6, 11.4, z+2.2), .4, 'inox', n=28); painel_el(m, 4.4, 13.9, z, 4)
    m.camada('refrigerante')
    y0 = 14.35
    m.tubo([(3.6, 13.3, z+2.0), (3.6, 13.3, 6.3), (5, 13.3, 6.3)], .1, 'luzquente').tubo([(3.6, 7.15, z+1.1), (3.6, 13.3, z+2.0)], .1, 'luzquente')
    m.tubo([(6.4, 12.6, 6.6), (6.4, 12.6, 5.9), (23.4, 12.6, 5.9)], .09, 'luzciano'); m.tubo([(23.4, 12.0, 5.9), (4.4, 12.0, 5.9), (4.4, 12.0, z+1.0), (4.4, 7.15, z+1.0)], .13, 'luzazul')
    for x in (10.7, 14.3, 19.7, 23.3): m.tubo([(x, 12.6, 5.9), (x, 14.2, 5.9), (x, 14.2, 5.2)], .06, 'luzciano'); m.tubo([(x+.4, 12.0, 5.9), (x+.4, 14.4, 5.75), (x+.4, 14.4, 5.2)], .08, 'luzazul')
    B.append(('camaras', m, 0))
    c = Modelo('condensacao'); c.camada('condensadores'); c.cx(.2, 10.6, 5.75, 7.6, 4.2, .15, 'aco2')
    for i in range(2):
        x = .8+i*3.5; c.cx(x, 11.4, 6.2, 3.1, 2.4, 1.1, 'gesso', .05); c.cx(x+.1, 11.36, 6.35, 2.9, .04, .8, 'aco2')
        for a in (x+.8, x+2.3): c.cil((a, 12.6, 7.3), (a, 12.6, 7.5), .62, 'aco'); c.cil((a, 12.6, 7.5), (a, 12.6, 7.52), .54, 'preto')
        for a in (x+.1, x+2.9):
            for b in (11.5, 13.6): c.cx(a, b, 5.9, .12, .12, .3, 'aco2')
    B.append(('condensacao', c, 0)); return B

# ------------------------------------------------------------------ 4. sala limpa
def sala_limpa():
    W, D = 15, 10; z = .1; h = 2.7; B = []
    b = Modelo('piso'); b.camada('estrutura').cx(-.4, -.4, -.45, W+.8, D+.8, .3, 'concreto'); b.camada('piso').cx(0, 0, -.15, W, D, .1, 'gesso'); b.cx(0, 0, -.05, W, D, .15, 'piso2'); B.append(('piso', b, 0))
    s = Modelo('salas'); s.camada('paineis')
    s.parede(0, D, W, D, z, h, 'branco', .1, [(6, 2.4, 1, 1.2, 'vidrofrio'), (10.4, 2.6, 1, 1.2, 'vidrofrio')]); s.parede(0, 0, 0, D, z, h, 'branco', .1, [(1, .9, 0, 2.1, 'inox')])
    s.parede(4.4, 0, 4.4, D, z, h, 'branco', .1, [(6.4, 1.2, 0, 2.1, None), (2.6, .9, 0, 2.1, None)]); s.parede(0, 3.6, 4.4, 3.6, z, h, 'branco', .1, [(2.6, .9, 0, 2.1, None)]); s.parede(0, 6, 4.4, 6, z, h, 'branco', .1, [(1.6, .9, 0, 2.1, None)])
    s.parede(4.4, 5, W, 5, z, h, 'branco', .1, [(1.2, 2.4, .95, 1.3, 'vidrofrio'), (4.6, 1.0, 0, 2.1, None), (6.8, 2.8, .95, 1.3, 'vidrofrio')])
    s.camada('equipamentos'); s.cx(.3, .4, z, 1.8, .35, .45, 'inox'); s.cx(.3, 3.0, z, 1.8, .4, 1.9, 'gesso'); s.cx(.3, 5.4, z, 1.2, .45, .9, 'inox'); s.cx(3.2, 4.2, z, .9, .35, .45, 'inox')
    s.cx(.4, 8.6, z, 1.1, 1.0, 1.9, 'inox', .05); s.cx(.6, 8.56, z+.7, .7, .04, .8, 'preto')
    for x in (5.6, 8.6): s.cx(x, 8.5, z+.75, 2.2, 1.1, 1.3, 'branco', .05); s.cx(x+.1, 8.46, z+.85, 2.0, .04, .75, 'vidrofrio'); s.cx(x+.1, 8.6, z, .1, .9, .75, 'aco'); s.cx(x+2.0, 8.6, z, .1, .9, .75, 'aco')
    tanque(s, 12.6, 8.4, z, .55, 1.6); bancada(s, 11.4, 6.0, z, 2.8, .8); s.cx(12.0, 6.2, z+.9, .5, .4, .4, 'branco'); s.cx(13.0, 6.2, z+.9, .4, .4, .55, 'azul')
    esteira(s, 5.4, 1.4, z, 6.4, 'inox', 9, .6); s.cx(8.0, 1.2, z+.75, 1.3, 1.0, 1.2, 'vidrofrio'); s.cx(7.9, 1.1, z+1.95, 1.5, 1.2, .3, 'branco'); s.cx(12.4, 1.1, z, 1.6, 1.4, 1.7, 'branco', .05); s.cx(12.6, 1.06, z+.9, .8, .04, .5, 'preto')
    s.pessoa(10.4, 7.2, z, 'branco'); s.pessoa(6.6, 3.2, z, 'branco'); s.pessoa(11.6, 3.4, z, 'branco'); s.pessoa(2.4, 1.6, z, 'ciano')
    s.camada('retorno')
    for x in (4.52, 14.5):
        for y in (.3, 5.3, 9.3): s.cx(x, y, z+.1, .4, .45, 2.5, 'gesso'); s.cx(x+.05, y-.02, z+.2, .3, .02, .5, 'azul')
    B.append(('salas', s, 0))
    f = Modelo('forro'); f.camada('forro').cx(0, 0, 0, W, D, .1, 'branco'); f.camada('luminarias')
    for x in (6.3, 9.3, 12.3):
        for y in (3.6, 8.4): f.cx(x, y, -.04, 1.3, .4, .05, 'luzbranca')
    f.camada('filtros')
    for x, y in [(x, y) for x in (5.6, 8.0, 10.4, 12.8) for y in (1.4, 6.6)] + [(1.4, 1.4), (1.4, 4.4), (1.4, 7.6)]: f.cx(x, y, .1, 1.2, 1.2, .3, 'ciano'); f.cx(x+.1, y+.1, .4, 1.0, 1.0, .12, 'inox')
    B.append(('forro', f, 5.6))
    d = Modelo('dutos'); d.camada('dutos'); d.duto([(-2.2, 5, .9), (14.2, 5, .9)], .8, .5, 'inox')
    for x in (6.2, 8.6, 11, 13.4): d.duto([(x, 5.6, .9), (x, 7.2, .9)], .4, .35, 'inox'); d.duto([(x, 4.4, .9), (x, 2, .9)], .4, .35, 'inox'); d.cx(x-.25, 7.0, .2, .5, .5, .5, 'inox'); d.cx(x-.25, 1.7, .2, .5, .5, .5, 'inox')
    for y in (2, 8.2): d.duto([(2, y, .9), (2, 4.4 if y < 5 else 5.6, .9)], .4, .35, 'inox'); d.cx(1.75, y-.25, .2, .5, .5, .5, 'inox')
    d.camada('tratamento_ar'); ahu(d, -7, 4.2, .1, 4.4, 'branco', 1.6, 1.5); d.tubo([(-6.4, 6.6, .5), (-6.4, 9.2, .5), (-3.4, 9.2, .5)], .1, 'azul').tubo([(-5.8, 6.6, .5), (-5.8, 8.8, .5), (-3.4, 8.8, .5)], .1, 'cobre')
    B.append(('dutos', d, 9.4)); return B

# ------------------------------------------------------------------ 5. indústria
def industria():
    W, D, H = 36, 20, 7; B = []; g = Modelo('base'); g.camada('terreno').cx(-3, -4, -.7, W+6, D+7, .3, 'grama'); g.cx(-1.4, -2.4, -.4, W+2.8, 2.4, .1, 'papel'); g.camada('fundacao').cx(0, 0, -.4, W, D, .4, 'concreto')
    g.camada('piso').cx(.1, .1, 0, W-.2, D-.2, .04, 'piso'); g.camada('paisagismo')
    for x, y in ((-2, 3), (-2, 9), (-2, 15), (6, 21.8), (15, 21.8), (25, 21.8), (34, 21.8)): g.arvore(x, y, -.4, 4.2)
    B.append(('base', g, 0)); z = .04
    s = Modelo('processo'); s.camada('divisorias')
    paredes(s, [(8, 0, 8, D, [porta(3, 1.4), porta(13, 2.0)]), (0, 7, 8, 7, [porta(5, 1)]), (0, 11, 8, 11, [porta(2, 1)]), (4, 0, 4, 7, [porta(4.4, .9)]), (27, 0, 27, D, [(2, 3, 0, 2.6, None), (11, 3, 0, 2.6, None)]), (8, 13, 27, 13, [(3, 2.6, 0, 2.6, None), (8, 4, 1, 1.4, 'vidrofrio'), (14, 3, 1, 1.4, 'vidrofrio')])], 2.9)
    s.camada('processo')
    for i in range(5): tanque(s, 10.2+i*3.4, 17.4, z, 1.05, 3.4 if i % 2 else 2.9)
    s.tubo([(10.2, 15.2, 4.6), (23.8, 15.2, 4.6)], .1, 'azul').tubo([(10.2, 14.8, 4.6), (25.6, 14.8, 4.6)], .1, 'ciano')
    for i in range(5): s.tubo([(10.2+i*3.4, 15.2, 4.6), (10.2+i*3.4, 17.4, 4.6), (10.2+i*3.4, 17.4, 3.9)], .07, 'azul')
    esteira(s, 9.4, 9.6, z, 12, 'azul', 16); esteira(s, 9.4, 4.4, z, 16, 'azul', 20)
    s.cx(12, 9.2, z+.9, 1.8, 1.5, 1.5, 'branco', .06); s.cx(12.2, 9.16, z+1.2, 1.4, .04, .8, 'vidrofrio'); s.cx(17.4, 9.1, z, 2.0, 1.7, 2.3, 'inox', .06); s.cx(17.6, 9.06, z+1.1, .9, .04, .6, 'preto')
    s.cx(12.6, 4.1, z+.9, 2.2, 1.3, 1.2, 'inox', .06); s.cx(18.6, 3.9, z, 2.4, 1.8, 2.2, 'branco', .06); s.cx(18.8, 3.86, z+1.1, 1.0, .04, .6, 'preto')
    for x, y in ((11, 7.8), (16.4, 7.6), (23.2, 6.6), (23, 2.4), (14.6, 2.6)): s.pessoa(x, y, z, 'branco')
    s.camada('apoio'); s.cx(.4, .5, z, 3, .5, 1.9, 'azul'); s.cx(.4, 3.2, z, 2.4, .45, .45, 'madeira'); s.cx(4.6, .5, z, 3, .5, 1.9, 'ciano'); s.cx(.4, 10.2, z, 3.4, .55, .9, 'inox'); bancada(s, .4, 19, z, 7, .7); bancada(s, 1.2, 15, z, 4.6, 1.2); s.cx(2, 15.3, z+.9, .6, .5, .5, 'azul'); s.cx(4, 15.3, z+.9, .5, .5, .35, 'branco')
    s.camada('expedicao'); s.porta_palete(28, 18.4, z, 3, 3, 1.1, 2.6, 1.7, 'x', .9); s.porta_palete(28, 13.6, z, 3, 3, 1.1, 2.6, 1.7, 'x', .9)
    for x, y in ((29, 3), (30.6, 3), (32.2, 3), (29, 5), (32.2, 5), (29, 8.6), (30.6, 8.6)): s.cx(x, y, z, 1.2, 1.1, .12, 'madeira'); s.cx(x+.05, y+.05, z+.12, 1.1, 1.0, 1.15, 'caixa')
    B.append(('processo', s, 0))
    e = Modelo('estrutura'); e.camada('estrutura')
    for x in (.2, 7.2, 14.3, 21.4, 28.5, 35.5):
        for y in (.2, 19.5): e.cx(x, y, z, .3, .3, H, 'aco2')
        e.cx(x, .5, H-.5, .3, 19, .45, 'aco2')
    B.append(('estrutura', e, 0))
    v = Modelo('vedacao'); v.camada('vedacao'); v.cx(0, D, z, W, .15, H+.7, 'branco'); v.cx(-.15, 0, z, .15, D+.15, H+.7, 'branco')
    for i in range(18): v.cx(i*2+.95, D-.04, z, .07, .04, H+.6, 'gesso')
    B.insert(1, ('vedacao', v, 0))
    u = Modelo('utilidades'); u.camada('dutos'); u.duto([(3, 10, 0), (33, 10, 0)], 1.0, .7)
    for x in (11, 17, 23, 30): u.duto([(x, 10.6, 0), (x, 17, 0)], .55, .45); u.duto([(x, 9.4, 0), (x, 3, 0)], .55, .45); u.cx(x-.5, 16.6, -.45, 1, 1, .2, 'branco'); u.cx(x-.5, 2.4, -.45, 1, 1, .2, 'branco')
    u.camada('hidraulica').tubo([(1, 12.2, 0), (34, 12.2, 0)], .11, 'azul').tubo([(1, 12.6, 0), (34, 12.6, 0)], .11, 'cobre'); u.camada('eletrica').cx(1, 7.4, -.05, 33, .5, .12, 'aco2')
    for k in range(4): u.cil((1, 7.5+k*.1, .12), (34, 7.5+k*.1, .12), .04, 'quente', n=8)
    B.append(('utilidades', u, 10))
    c = Modelo('cobertura'); c.camada('cobertura')
    for i in range(6): c.cx(i*6, 0, 0, 5.94, D, .22, 'telhado')
    for i in range(6): c.cx(i*6+2, 2, .22, 1.8, 16, .14, 'vidro2')
    c.camada('equipamentos'); ahu(c, 9.9, 12, .4, 3.8); chiller(c, 21.9, 12, .22, 4.4)
    B.append(('cobertura', c, 14.5)); return B

# ------------------------------------------------------------------ 6. clínica + laboratório
def clinica(h=2.5):
    W, D = 22, 14; z = .04; b = Modelo('clinica'); b.camada('laje').cx(-.3, -.3, -.3, W+.6, D+.6, .3, 'concreto'); b.camada('piso').cx(0, 0, 0, W, D, .04, 'piso'); b.cx(0, 0, .04, 8.4, 5.6, .01, 'madeira'); b.cx(12.2, 7.6, .04, 9.8, 6.4, .01, 'piso2')
    b.camada('paredes'); paredes(b, [(0, D, W, D, [(1, 2.2, .9, 1.4, 'vidro'), (5, 2.2, .9, 1.4, 'vidro'), (9, 2.0, .9, 1.4, 'vidro'), (13.2, 3, .9, 1.4, 'vidro'), (17.8, 3, .9, 1.4, 'vidro')]), (0, 0, 0, D, [(1.2, 3.6, 0, 2.3, 'vidro')]),
        (0, 5.8, 8.4, 5.8, [porta(5.6, 1.2)]), (0, 9.4, 12.2, 9.4, [porta(2.6), porta(6.4), porta(10.2)]), (4, 9.4, 4, D), (8, 9.4, 8, D), (12.2, 5.8, 12.2, D, [porta(.7, 1)]), (12.2, 7.6, W, 7.6, [porta(1.2, 1), (3.4, 2.4, .95, 1.2, 'vidrofrio')]), (12.2, 5.8, W, 5.8, [porta(2, 1), porta(7, 1.1)]), (17.2, 0, 17.2, 5.8), (12.2, 0, 12.2, 5.8), (8.4, 0, 8.4, 5.8, [porta(4.4)])], h)
    b.camada('mobiliario'); b.cx(5.8, 1.4, .05, .7, 3.0, 1.0, 'branco'); b.cx(5.7, 1.3, 1.05, .9, 3.2, .06, 'azul')
    for j in range(4): b.cadeira(1.0+j*.75, 4.7, .05, 'azul'); b.cadeira(1.0+j*.75, 2.0, .05, 'ciano')
    for i in range(3):
        x = .4+i*4; b.mesa(x+.3, 10.3, z, 1.5, .7, 'madeira'); b.cadeira(x+.8, 11.2, z, 'azul'); b.cx(x+1.4, 13.0, z+.4, 1.9, .7, .35, 'ciano'); b.cx(x+1.5, 13.05, z, .15, .6, .4, 'aco'); b.cx(x+3.0, 13.05, z, .15, .6, .4, 'aco')
    for x in (9, 10.7): b.cx(x, 3.4, z+.35, .75, .9, .15, 'azul'); b.cx(x, 4.2, z+.5, .75, .15, .8, 'azul'); b.cx(x-.1, 3.4, z+.3, .1, .8, .4, 'branco'); b.cx(x+.75, 3.4, z+.3, .1, .8, .4, 'branco')
    bancada(b, 8.7, .3, z, 3.2, .6)
    b.camada('equipamentos'); b.anel((15.4, 3.0, z+1.0), .78, .34, 'branco', 'x'); b.cx(12.7, 2.65, z+.55, 2.6, .7, .14, 'ciano'); b.cx(12.9, 2.8, z, 1.3, .4, .55, 'gesso')
    b.leito(18.6, 2.4, z, 0, 'ciano'); b.cx(18.2, 4.2, z, .6, .55, 1.0, 'branco'); b.cx(18.25, 4.3, z+1.0, .5, .08, .4, 'preto'); bancada(b, 18, .3, z, 3.6, .6)
    b.camada('laboratorio'); bancada(b, 12.6, 13.2, .05, 9.2, .7, 'branco', 'gesso'); bancada(b, 14, 10.4, .05, 6.4, 1.2, 'branco', 'gesso'); bancada(b, 17.6, 7.8, .05, 4.2, .7, 'branco', 'gesso')
    for x, t in ((15.6, 'micro'), (16.2, 'micro'), (16.9, 'centri'), (17.8, 'anali'), (19.2, 'pc'), (19.95, 'frascos')): equip(b, x, 10.75, .95, t)
    for x, t in ((14.9, 'frascos'), (15.9, 'estufa'), (16.8, 'anali'), (18.1, 'pc'), (19.0, 'anali'), (20.3, 'centri')): equip(b, x, 13.35, .95, t)
    for x, t in ((18.9, 'micro'), (19.6, 'balanca'), (20.4, 'pc')): equip(b, x, 8.0, .95, t)
    b.cx(21.0, 9.2, .05, .8, .8, 1.9, 'inox'); b.cx(21.0, 10.4, .05, .8, .8, 1.9, 'inox'); b.pessoa(16.2, 9.4, .05, 'branco'); b.pessoa(19.4, 12.4, .05, 'branco'); b.pessoa(4.6, 2.8, .05, 'azul'); b.pessoa(14.4, 1.3, z, 'ciano')
    return [('clinica', b, 0)]

# ------------------------------------------------------------------ 7. institucional
def institucional():
    W, D = 38, 14; B = []; t = Modelo('entorno'); t.camada('terreno').cx(-9, -13, -.4, W+20, D+20, .3, 'grama'); t.cx(-9, -13, -.1, W+20, 3.4, .06, 'asfalto'); t.cx(-4, -8.6, -.1, W+9, 8.6, .1, 'papel'); t.cx(9, -7, 0, 9, 4.2, .02, 'grama'); t.cx(22, -7, 0, 11, 4.2, .02, 'grama')
    t.camada('paisagismo')
    for x, y in ((11, -5), (15.6, -4.6), (24, -5), (28, -4.6), (31.6, -5), (-6, -3), (-6, 5), (-6, 12), (2, 18), (10, 18.5), (19, 18), (29, 18.4), (38, 18), (43.6, 12), (44, 4), (43.4, -3)): t.arvore(x, y, 0, 4.6+(x*3+y) % 2.3)
    for x in (9.6, 12, 14.4): t.cx(x, -7.9, 0, 1.6, .5, .42, 'madeira')
    for x, y in ((6.6, -5), (7.4, -4.4), (19.8, -3), (20.4, -6.4), (34.6, -4.4), (2, -6)): t.pessoa(x, y, 0, 'pele' if x % 2 else 'azul')
    t.cx(-1, -3.4, 0, 6.6, 1.5, .1, 'concreto'); t.cx(5.6, -3.4, 0, 1.4, 3.4, .22, 'concreto')
    B.append(('entorno', t, 0))
    b = Modelo('edificio'); b.camada('estrutura').cx(0, 0, 0, W, D, .3, 'concreto'); b.camada('interior').cx(.4, .5, .3, W-.8, D-1, .04, 'madeira')
    b.cx(16, 8, .34, 5, 1.0, 1.1, 'madeira')
    for i in range(6): b.cadeira(9+i*.8, 5, .34, 'azul'); b.cadeira(24+i*.8, 5, .34, 'ciano')
    b.camada('estrutura')
    for x in (.5, 7.8, 15.1, 22.4, 29.7, 37):
        for y in (.8, 12.8): b.cx(x, y, .34, .4, .4, 3.8, 'concreto')
    b.camada('vedacao'); b.cx(.3, D-.5, .34, W-.6, .2, 3.8, 'branco'); b.cx(.3, 1.6, .34, .2, D-2.1, 3.8, 'branco'); b.cx(W-.5, 6, .34, .2, D-6.5, 3.8, 'branco'); b.cx(.5, 1.6, .34, 6.8, .2, 3.8, 'branco')
    b.camada('esquadrias')
    for i in range(12): b.cx(7.5+i*2.5, 1.6, .34, 2.42, .06, 3.8, 'vidro'); b.cx(7.42+i*2.5, 1.52, .34, .08, .2, 3.8, 'marinho')
    for i in range(2): b.cx(W-.42, 1.8+i*2.1, .34, .06, 2.0, 3.8, 'vidro')
    b.camada('estrutura').cx(-1.2, -1.6, 4.14, W+2.4, D+2.2, .45, 'concreto')
    b.camada('interior2')
    for i in range(6): b.mesa(3+i*5.6, 6, 4.6, 2.6, 1.2, 'madeira'); b.cadeira(3.8+i*5.6, 7.6, 4.6, 'azul'); b.cx(3+i*5.6, 11, 4.6, 2.4, .5, 1.6, 'gesso')
    b.camada('vedacao'); b.cx(.3, D-.5, 4.59, W-.6, .2, 3.6, 'branco'); b.cx(.3, .2, 4.59, .2, D-.7, 3.6, 'branco')
    b.camada('esquadrias')
    for i in range(15): b.cx(.5+i*2.48, .2, 4.59, 2.4, .06, 3.6, 'vidro')
    for i in range(5): b.cx(W-.42, .3+i*2.6, 4.59, .06, 2.5, 3.6, 'vidro')
    B.append(('edificio', b, 0))
    f = Modelo('fachada'); f.camada('brises')
    for i in range(62): f.cx(-.2+i*.62, -.75, 4.7, .1, .6, 3.4, ['branco', 'branco', 'azul', 'branco', 'ciano', 'branco', 'branco'][(i*i+i//4) % 7])
    for i in range(20): f.cx(W+.3, .2+i*.66, 4.7, .55, .1, 3.4, ['branco', 'azul', 'branco', 'branco', 'ciano'][(i*3) % 5])
    B.append(('fachada', f, 0))
    c = Modelo('cobertura'); c.camada('cobertura').cx(-1.2, -1.6, 8.19, W+2.4, D+2.2, .4, 'branco'); c.cx(-.8, -1.2, 8.59, W+1.6, D+1.4, .05, 'gesso'); c.camada('equipamentos')
    for i in range(10):
        for j in range(2): c.cx(3+i*2.2, 2+j*2.4, 8.75, 2.0, 2.0, .06, 'marinho')
    chiller(c, 27, 8, 8.64, 4.4); ahu(c, 20, 8.4, 8.64, 4.6)
    B.append(('cobertura', c, 0)); return B

# ------------------------------------------------------------------ 8. detalhe construtivo
def detalhe():
    B = []; g = Modelo('fundacao'); g.camada('solo').cx(-.6, -.6, -2.4, 7.4, 6.4, .7, 'solo'); g.camada('fundacao')
    for x, y in ((.4, 4.6), (5.0, 4.6), (.4, .3), (5.0, .3)): g.cx(x-.4, y-.3, -1.7, 1.2, 1.2, .35, 'concreto2'); g.cx(x+.05, y+.15, -1.35, .3, .3, .95, 'concreto')
    g.cx(.45, 4.75, -.4, 4.9, .3, .4, 'concreto'); g.cx(.45, .45, -.4, .3, 4.3, .4, 'concreto'); B.append(('fundacao', g, 0))
    p = Modelo('piso'); p.camada('piso'); p.cx(.3, .3, 0, 5.2, 4.9, .12, 'terra'); p.cx(.3, .3, .12, 5.2, 4.9, .04, 'marinho'); p.cx(.3, .3, .16, 4.7, 4.9, .16, 'concreto'); p.cx(.3, .3, .32, 4.0, 4.9, .08, 'gesso'); p.cx(.3, .3, .4, 3.2, 4.9, .05, 'piso2'); B.append(('piso', p, .9))
    s = Modelo('estrutura'); s.camada('estrutura')
    for x, y in ((.45, 4.75), (5.05, 4.75), (.45, .45)): s.cx(x, y, 0, .3, .3, 3.0, 'concreto')
    B.append(('estrutura', s, 1.4))
    w = Modelo('paredes'); w.camada('alvenaria')
    for k in range(12):
        n = 10
        for i in range(n):
            x = .78+i*.42+(.0 if k % 2 else .0)
            if x < 5.0: w.cx(x, 4.8, .5+k*.245, .4, .16, .23, 'cobre' if False else 'terra')
    w.camada('isolamento').cx(.8, 4.7, .5, 3.4, .08, 2.9, 'ciano'); w.camada('hidraulica').tubo([(1.2, 4.62, .6), (1.2, 4.62, 2.0), (2.6, 4.62, 2.0)], .035, 'azul').tubo([(1.5, 4.62, .6), (1.5, 4.62, 1.7), (2.6, 4.62, 1.7)], .035, 'cobre'); w.camada('eletrica').tubo([(3.4, 4.62, 3.4), (3.4, 4.62, 1.5)], .025, 'quente'); w.cx(3.3, 4.58, 1.3, .2, .08, .2, 'branco')
    w.camada('revestimento').cx(.8, 4.4, .5, 1.0, .06, 2.9, 'branco'); B.append(('paredes', w, .9))
    f = Modelo('forro'); f.camada('forro').cx(.5, .5, 0, 5, 4.6, .06, 'branco'); f.camada('luminarias')
    for x in (1.2, 3.4): f.cx(x, 2.2, -.03, 1.2, .3, .04, 'luzbranca')
    f.camada('dutos').duto([(.9, 3.6, .6), (5.2, 3.6, .6)], .5, .4); f.cx(2.6, 1.6, .06, .6, .6, .3, 'inox'); f.duto([(2.9, 3.3, .6), (2.9, 1.9, .6)], .3, .28); f.camada('hidraulica').tubo([(.6, 1.0, .5), (5.4, 1.0, .5)], .06, 'azul'); f.camada('eletrica').cx(.6, .5, .4, 4.8, .3, .06, 'aco2'); f.cil((.6, .6, .5), (5.4, .6, .5), .03, 'quente', n=8); f.cil((.6, .7, .5), (5.4, .7, .5), .03, 'quente', n=8)
    B.append(('forro', f, 5.6))
    c = Modelo('cobertura'); c.camada('laje').cx(.2, .2, 0, 5.4, 5.1, .25, 'concreto'); c.camada('isolamento').cx(.2, .2, .25, 4.6, 5.1, .1, 'ciano'); c.camada('impermeabilizacao').cx(.2, .2, .35, 3.8, 5.1, .04, 'marinho'); c.camada('protecao').cx(.2, .2, .39, 3.0, 5.1, .1, 'gesso'); B.append(('cobertura', c, 8.0)); return B

# ------------------------------------------------------------------ 9. central de utilidades
def utilidades():
    W, D = 24, 13; b = Modelo('central'); b.camada('base').cx(-.5, -.5, -.5, W+1, D+1, .3, 'concreto'); b.cx(0, 0, -.2, W, D, .2, 'piso'); z = 0
    b.camada('vedacao'); b.cx(0, D, z, W, .15, 4.2, 'branco'); b.cx(-.15, 0, z, .15, D+.15, 4.2, 'branco'); b.camada('refrigeracao'); chiller(b, 1.2, 8.6, z, 6, 2.4, 2.3); chiller(b, 8.6, 8.6, z, 6, 2.4, 2.3)
    b.camada('bombeamento')
    for i in range(4): bomba(b, 2+i*2.6, 5.4, z, 'azul' if i < 2 else 'ciano')
    b.tubo([(3.05, 5.75, 1.1), (3.05, 5.75, 3.1)], .11, 'azul').tubo([(5.65, 5.75, 1.1), (5.65, 5.75, 3.1)], .11, 'azul').tubo([(8.25, 5.75, 1.1), (8.25, 5.75, 3.5)], .11, 'ciano').tubo([(10.85, 5.75, 1.1), (10.85, 5.75, 3.5)], .11, 'ciano')
    b.tubo([(1, 5.75, 3.1), (22.6, 5.75, 3.1)], .16, 'azul').tubo([(1, 5.75, 3.5), (22.6, 5.75, 3.5)], .16, 'ciano')
    for x in (4, 11.4): b.tubo([(x, 5.75, 3.1), (x, 8.0, 3.1), (x, 8.0, 1.0), (x, 8.6, 1.0)], .12, 'azul'); b.tubo([(x+1, 5.75, 3.5), (x+1, 8.1, 3.5), (x+1, 8.1, 1.0), (x+1, 8.6, 1.0)], .12, 'ciano')
    b.camada('reservacao'); tanque(b, 18.2, 10, z, 1.4, 3.2, 'gesso'); tanque(b, 21.8, 10, z, 1.4, 3.2, 'gesso'); b.tubo([(18.2, 8.4, .5), (21.8, 8.4, .5)], .09, 'azul')
    b.camada('energia'); gerador(b, 1.4, 1.2, z, 5); painel_el(b, 8.4, 1.4, z, 6); b.cx(14.6, 1.2, z, 2.2, 1.4, 1.9, 'gesso', .06)
    for i in range(6): b.cx(14.7+i*.36, 1.16, z+.3, .2, .04, 1.2, 'aco2')
    b.cx(6.4, 2.9, 2.6, 11, .5, .1, 'aco2')
    for k in range(4): b.cil((6.4, 2.98+k*.11, 2.76), (17.4, 2.98+k*.11, 2.76), .045, 'quente', n=8)
    b.camada('ar_medicinal')
    for i in range(3): b.cil((18.6+i*1.5, 2.2, .1), (18.6+i*1.5, 2.2, 1.9), .5, 'verde' if i == 0 else 'branco', n=26); b.esf((18.6+i*1.5, 2.2, 1.9), .5, 'verde' if i == 0 else 'branco', .5)
    b.tubo([(18.6, 2.2, 2.2), (18.6, 2.2, 2.8), (22.8, 2.2, 2.8)], .06, 'verde'); b.pessoa(16.4, 4.4, z, 'azul'); return [('central', b, 0)]

# ------------------------------------------------------------------ 10. farmácia com manipulação
def farmacia(h=2.3):
    W, D = 19, 12; z = .04; b = Modelo('farmacia'); b.camada('laje').cx(-.3, -.3, -.3, W+.6, D+.6, .3, 'concreto'); b.camada('piso').cx(0, 0, 0, W, D, .04, 'piso2'); b.cx(0, 0, .04, 9, 7.6, .01, 'gesso')
    b.camada('paredes'); paredes(b, [(0, D, W, D, [(10.4, 2, 1.1, 1.0, 'vidro'), (15, 2.4, 1.1, 1.0, 'vidro')]), (0, 0, 0, D, [(.8, 2.6, 0, 2.2, 'vidro'), (4.4, 2.6, 0, 2.2, 'vidro')]), (0, 7.6, 9, 7.6, [porta(6.6, 1)]), (9, 0, 9, D, [porta(5.6, 1), porta(8.6, .9)]),
        (4.6, 7.6, 4.6, D, [porta(.6)]), (9, 7.2, W, 7.2, [porta(.6), (2.2, 2.2, .95, 1.1, 'vidrofrio'), porta(5.2), (6.8, 2.2, .95, 1.1, 'vidrofrio')]), (14, 7.2, 14, D), (9, 4.8, W, 4.8, [porta(1), porta(4.4), porta(8)]), (12.4, 0, 12.4, 4.8), (15.8, 0, 15.8, 4.8)], h)
    b.camada('mobiliario')
    for y in (1.2, 3.2, 5.2):
        b.cx(1.6, y, .05, 4.2, .7, 1.5, 'branco')
        for k in range(3):
            for i in range(9): b.cx(1.68+i*.46, y-.06, .3+k*.42, .36, .06, .28, ('azul', 'ciano', 'gesso', 'marinho', 'piso2')[(i+k*2+int(y)) % 5])
    b.cx(7.0, 1.0, .05, .7, 5.2, 1.0, 'madeira'); b.cx(6.9, .9, 1.05, .9, 5.4, .06, 'branco')
    for y in (1.8, 4.2): b.cx(7.2, y, 1.11, .1, .5, .36, 'preto')
    for i in range(6): b.cx(8.4, .3+i*.8, .05, .5, .76, 2.0, ('branco', 'gesso')[i % 2]); b.cx(8.36, .36+i*.8, 1.0, .04, .64, .5, ('azul', 'ciano', 'piso2')[i % 3])
    b.mesa(.6, 9.2, z, 1.5, .75, 'madeira'); b.cadeira(1.1, 10.2, z); b.cx(2.8, 10.9, z+.4, 1.6, .7, .35, 'ciano'); b.porta_palete(5, 11.3, z, 3, 3, .55, 1.25, .62, 'x', 0, 'aco')
    for i in range(10): b.cx(5.1+i*.36, 11.35, .3+(i % 3)*.02, .3, .42, .3, 'caixa'); b.cx(5.1+i*.36, 11.35, .92, .3, .42, .26, 'branco')
    b.camada('laboratorio'); bancada(b, 9.3, 11.2, z, 4.5, .7, 'inox', 'branco'); bancada(b, 10.2, 9.0, z, 2.8, 1.0, 'inox', 'branco'); bancada(b, 14.3, 11.2, z, 4.5, .7, 'inox', 'branco'); bancada(b, 15.2, 9.0, z, 2.8, 1.0, 'inox', 'branco')
    for x, t in ((11.0, 'balanca'), (11.6, 'estufa'), (12.5, 'pc'), (13.2, 'frascos'), (16.0, 'balanca'), (16.6, 'centri'), (17.4, 'frascos'), (18.1, 'estufa')): equip(b, x, 11.35, z+.9, t)
    for x in (10.4, 15.4): b.cx(x, 9.2, z+.9, 1.0, .7, .75, 'vidrofrio'); b.cx(x, 9.2, z+1.65, 1.0, .7, .15, 'branco')
    for x in (12.0, 17.1): b.cil((x, 9.5, z+.9), (x, 9.5, z+1.3), .17, 'inox')
    for x0 in (9.3, 12.7, 16.1): b.cx(x0, .3, z, 2.7, .55, 1.9 if x0 > 16 else .9, 'gesso' if x0 > 16 else 'inox')
    b.cx(12.8, 3.6, z, .8, .8, 1.5, 'inox'); b.cx(14.4, 3.7, z, 1.2, .6, .9, 'branco'); b.cx(9.4, 3.8, z, 2.0, .4, .45, 'madeira')
    b.pessoa(11.4, 8.3, z, 'branco'); b.pessoa(16.6, 8.3, z, 'branco'); b.pessoa(8.1, 2.4, .05, 'azul'); b.pessoa(6.2, 2.7, .05, 'marinho')
    return [('farmacia', b, 0)]

TODAS = dict(farmacia=farmacia, hospital=hospital, logistica=logistica, cadeia_fria=cadeia_fria, sala_limpa=sala_limpa, industria=industria, clinica=clinica, institucional=institucional, detalhe=detalhe, utilidades=utilidades)

# ------------------------------------------------------------------ 11. ambientes (cenas compactas p/ cartões do site)
def _amb(n, W=6, D=5, piso='piso', jan=None, h=2.8, parede_e=()):
    m = Modelo(n); m.camada('laje').cx(-.14, -.14, -.3, W+.28, D+.28, .3, 'concreto'); m.camada('piso').cx(0, 0, 0, W, D, .04, piso); m.camada('paredes')
    paredes(m, [(0, D, W, D, [(jan[0], jan[1], jan[2], jan[3], 'vidro')] if jan else ()), (0, 0, 0, D, parede_e)], h); m.camada('objetos'); return m
def _gav(m, x, y, z, w=.9, h=2.0, c='branco'): m.cx(x, y, z, w, .5, h, c); m.cx(x+w/2-.01, y-.012, z+.08, .02, .012, h-.16, 'aco2', 0); m.cx(x+w/2-.09, y-.03, z+h/2, .03, .03, .22, 'aco'); m.cx(x+w/2+.06, y-.03, z+h/2, .03, .03, .22, 'aco')
def amb_cirurgia():
    m = _amb('centro_cirurgico', 6.4, 5.6, 'piso2', parede_e=[(1.2, 1.6, 0, 2.1, None)]); z = .04; mesa_cir(m, 2.4, 2.4, z); foco(m, 3.2, 2.7, z, 1.95); foco(m, 4.3, 3.2, z, 2.05); carro(m, 5.0, 3.4, z); carro(m, 1.5, 3.6, z, 'ciano'); m.cx(3.1, 1.1, z+.82, 1.3, .55, .04, 'inox'); [m.cx(3.14+i*1.16, 1.15+j*.4, z, .05, .05, .82, 'aco') for i in (0, 1) for j in (0, 1)]; _gav(m, .4, 5.0, z, 1.4, 2.1, 'inox'); m.cx(4.4, 5.46, z+1.3, 1.3, .06, .75, 'preto'); m.anel((4.05, 2.72, z+1.0), .74, .1, 'branco', 'x'); m.cx(3.8, 1.62, z, .5, .4, 1.0, 'branco'); m.cx(3.82, 1.6, z+.6, .46, .02, .2, 'azul'); return m
def amb_internacao():
    m = _amb('internacao', 6.2, 5, 'madeira', (3.4, 2.2, .7, 1.7)); z = .04
    for y in (.7, 2.9): m.leito(1.0, y, z, 0, 'ciano'); m.cx(.2, y-.35, z, .5, .5, .7, 'branco'); m.cx(.08, y-.2, z+1.35, .05, 1.5, .3, 'azul'); m.cx(.13, y+.1, z+1.42, .05, .16, .16, 'verde'); m.cx(.13, y+.5, z+1.42, .05, .16, .16, 'branco')
    m.cx(4.6, 3.9, z, 1.4, .8, .42, 'azul'); m.cx(4.6, 4.6, z+.42, 1.4, .14, .5, 'azul'); m.cil((3.4, 1.0, z), (3.4, 1.0, z+1.7), .02, 'aco', n=8); m.cx(3.28, .94, z+1.45, .24, .1, .3, 'vidro2'); return m
def amb_imagem():
    m = _amb('diagnostico_por_imagem', 6.4, 5.2, 'piso2', (.8, 1.8, .95, 1.1)); z = .04; m.anel((2.4, 2.6, z+1.12), .78, .34, 'branco', 'x'); m.cx(2.78, 2.3, z+.82, 2.4, .6, .13, 'ciano'); m.cx(3.3, 2.4, z, 1.5, .4, .82, 'gesso'); _gav(m, 4.6, 4.6, z, 1.3, 2.0); bancada(m, 3.0, 4.5, z, 1.5, .6, cuba=False); m.cx(5.4, .6, z, .6, .5, 1.0, 'branco'); m.cx(5.5, .7, z+1.0, .4, .06, .32, 'preto'); return m
def amb_laboratorio():
    m = _amb('laboratorio', 6.4, 5.2, 'piso2', (3.2, 2.4, 1.15, 1.1)); z = .04; bancada(m, .2, 4.4, z, 6.0, .7); bancada(m, 1.6, 1.8, z, 4.2, 1.1)
    for x, t in ((1.9, 'estufa'), (2.8, 'anali'), (4.0, 'pc'), (4.8, 'frascos'), (5.5, 'balanca')): equip(m, x, 4.6, z+.9, t)
    for x, t in ((2.9, 'micro'), (3.4, 'micro'), (3.9, 'centri'), (4.7, 'anali')): equip(m, x, 2.1, z+.9, t)
    m.cx(.2, .9, z, .75, .75, 1.95, 'inox'); m.cx(.2, 1.8, z, .75, .75, 1.95, 'inox'); [m.cil((x, 1.4, z), (x, 1.4, z+.55), .16, 'azul', n=20) for x in (2.6, 3.8)]; m.cx(.1, 4.75, z+1.7, 2.6, .35, .5, 'branco'); return m
def amb_manipulacao():
    m = _amb('farmacia_de_manipulacao', 6.2, 5, 'piso2', parede_e=[(1.0, .9, 0, 2.1, None)]); z = .04; bancada(m, .3, 4.2, z, 5.7, .7, 'inox')
    for x in (2.2, 4.0): m.cx(x, 4.25, z+.9, 1.3, .6, .75, 'vidrofrio'); m.cx(x, 4.25, z+1.65, 1.3, .6, .22, 'branco'); m.cil((x+.65, 4.55, z+1.87), (x+.65, 4.55, z+2.75), .11, 'aco')
    bancada(m, 1.8, 1.6, z, 3.2, 1.0, 'inox', cuba=False); [equip(m, x, 1.8, z+.9, t) for x, t in ((2.0, 'balanca'), (2.5, 'frascos'), (3.4, 'balanca'), (4.0, 'pc'))]; _gav(m, 5.2, 2.6, z, .9, 2.0, 'inox') if False else m.cx(5.5, 2.4, z, .6, 1.2, 1.9, 'inox'); return m
def amb_odontologia():
    m = _amb('odontologia', 5.4, 4.6, 'madeira', (2.6, 2.0, .95, 1.2)); z = .04; m.cx(2.2, 1.7, z, .7, .5, .12, 'aco2'); m.cx(2.4, 1.8, z+.12, .3, .3, .35, 'aco'); m.cx(1.6, 1.65, z+.47, 1.7, .62, .14, 'azul', .06); m.cx(1.0, 1.65, z+.61, .75, .62, .14, 'azul', .06); m.cx(.75, 1.8, z+.75, .3, .32, .14, 'azul', .05)
    m.cx(1.7, 2.7, z, .45, .45, .95, 'branco'); m.cx(1.5, 2.5, z+.95, .8, .5, .05, 'inox'); m.cil((1.2, 2.55, z), (1.2, 2.55, z+2.0), .04, 'aco', n=10); m.cil((1.2, 2.55, z+2.0), (1.5, 1.95, z+2.05), .03, 'aco', n=10); m.cil((1.5, 1.95, z+1.98), (1.5, 1.95, z+2.06), .2, 'branco'); m.cil((1.5, 1.95, z+1.96), (1.5, 1.95, z+1.98), .16, 'luzbranca')
    bancada(m, .3, 3.95, z, 4.8, .55, 'branco'); m.cil((1.2, .9, z), (1.2, .9, z+.5), .05, 'aco', n=10); m.cil((1.2, .9, z+.5), (1.2, .9, z+.58), .22, 'marinho'); return m
def amb_camara_fria():
    m = _amb('camara_fria', 6.4, 5.2, 'gesso', h=3.4, parede_e=[(1.0, 1.7, 0, 2.6, None)]); z = .04; m.camada('isolamento').cx(-.16, -.16, -.12, 6.72, 5.52, .1, 'ciano'); m.camada('objetos'); m.porta_palete(.7, 3.9, z, 2, 2, 1.05, 2.6, 1.6, 'x', 1, 'azul'); m.porta_palete(3.3, 1.3, z, 1, 2, 1.05, 2.6, 1.6, 'x', 1, 'azul')
    for x in (.9, 3.5):
        m.cx(x, 4.55, z+2.62, 2.2, .5, .62, 'inox'); [m.cil((x+.4+k*.7, 4.55, z+2.93), (x+.4+k*.7, 4.5, z+2.93), .24, 'marinho', n=22) for k in range(3)]
    m.camada('refrigerante').tubo([(.4, 4.7, z+3.5), (6.0, 4.7, z+3.5)], .06, 'luzazul').tubo([(.4, 4.5, z+3.5), (6.0, 4.5, z+3.5)], .045, 'luzciano'); return m
def amb_doca():
    m = Modelo('doca'); m.camada('terreno').cx(-.2, -10.6, -1.2, 7, 10.6, .2, 'asfalto'); m.camada('laje').cx(-.2, 0, -1.2, 7, 5.4, 1.24, 'concreto'); z = .04; m.camada('paredes'); m.parede(-.13, 5.35, 6.75, 5.35, z, 4.2, 'branco', .14); m.camada('objetos')
    m.cx(1.7, -.12, z, .3, .3, 3.2, 'marinho'); m.cx(4.75, -.12, z, .3, .3, 3.2, 'marinho'); m.cx(1.7, -.12, z+3.2, 3.35, .3, .5, 'azul'); m.cx(2.0, 0, z, 2.75, 1.8, .02, 'aco'); m.caminhao(2.12, -.2, -1.0, 'branco', 'azul', 7.4, -1); m.porta_palete(.6, 4.1, z, 2, 2, 1.05, 2.7, 1.6, 'x', 1)
    for x, y in ((.5, 1.0), (.5, 2.3), (5.4, 1.6)): m.cx(x, y, z, 1.1, 1.0, .12, 'madeira'); m.cx(x+.04, y+.04, z+.12, 1.02, .92, 1.1, 'caixa')
    x, y = 3.1, 1.9; m.cx(x, y, z+.15, 1.0, 1.4, .8, 'azul', .06); m.cx(x+.08, y+.25, z+.95, .84, .8, .9, 'vidro'); m.cx(x+.04, y+.2, z+1.85, .92, .9, .07, 'marinho'); m.cx(x+.2, y-.12, z+.1, .6, .1, 2.1, 'aco2'); [m.cx(x+.2+k*.45, y-1.0, z+.12, .12, .9, .05, 'aco') for k in (0, 1)]; [m.cil((a, b, z+.18), (a+.2, b, z+.18), .18, 'preto', n=16) for a in (x-.04, x+.84) for b in (y+.25, y+1.1)]; return m
def amb_sala_limpa():
    m = _amb('sala_limpa', 6.2, 5, 'piso2', (1.4, 2.6, 1, 1.2), parede_e=[(1.0, 1.0, 0, 2.1, None)]); z = .04; m.cx(1.6, 3.6, z+.75, 2.4, 1.0, 1.25, 'branco'); m.cx(1.7, 3.56, z+.85, 2.2, .04, .7, 'vidrofrio'); m.cx(1.7, 3.7, z, .1, .8, .75, 'aco'); m.cx(3.8, 3.7, z, .1, .8, .75, 'aco'); tanque(m, 5.2, 4.1, z, .5, 1.6); esteira(m, 1.2, 1.2, z, 4.2, 'inox', 6, .6)
    m.cx(2.8, 1.0, z+.75, 1.2, 1.0, 1.1, 'vidrofrio'); m.cx(2.7, .9, z+1.85, 1.4, 1.2, .25, 'branco'); m.cx(5.7, .3, z, .35, .4, 2.4, 'gesso'); m.camada('filtros'); [(m.cx(x, y, z+2.86, 1.1, 1.1, .3, 'ciano'), m.cil((x+.55, y+.55, z+3.16), (x+.55, y+.55, z+3.55), .16, 'inox')) for x, y in ((.6, 3.4), (2.4, 3.4), (4.4, 3.4))]; m.camada('dutos').duto([(.2, 3.95, z+3.8), (6.1, 3.95, z+3.8)], .5, .4, 'inox'); return m
def amb_utilidades():
    m = _amb('central_de_utilidades', 7, 5.4, 'piso', h=3.2); z = .04; chiller(m, .8, 3.0, z, 4.4, 2.0, 2.0); bomba(m, 1.0, 1.4, z); bomba(m, 3.2, 1.4, z, 'ciano'); m.tubo([(2.05, 1.75, 1.1), (2.05, 1.75, 2.6), (6.4, 1.75, 2.6)], .1, 'azul').tubo([(4.25, 1.75, 1.1), (4.25, 1.75, 2.95), (6.4, 1.75, 2.95)], .1, 'ciano'); tanque(m, 6.1, 4.3, z, .7, 2.4, 'gesso'); painel_el(m, 5.0, .3, z, 2); return m
def amb_processo():
    m = _amb('industria_processo', 7, 5.4, 'piso', h=3.4); z = .04; [tanque(m, 1.3+i*1.9, 4.3, z, .75, 2.4) for i in range(3)]; m.tubo([(1.3, 3.3, 3.2), (5.1, 3.3, 3.2)], .07, 'azul'); [m.tubo([(1.3+i*1.9, 3.3, 3.2), (1.3+i*1.9, 4.3, 3.2), (1.3+i*1.9, 4.3, 2.9)], .05, 'azul') for i in range(3)]; esteira(m, .6, 1.2, z, 6, 'azul', 9); m.cx(2.6, .95, z+.9, 1.5, 1.2, 1.2, 'inox', .06); m.cx(2.8, .91, z+1.15, 1.1, .04, .6, 'vidrofrio'); m.cx(5.9, 3.4, z, .8, 1.4, 1.8, 'branco'); m.cx(5.86, 3.6, z+1.0, .04, .8, .5, 'preto'); return m
def amb_recepcao():
    m = _amb('recepcao', 6.6, 5, 'madeira', (.8, 2.4, .5, 1.9), parede_e=[(.8, 1.8, 0, 2.2, 'vidro')]); z = .04; m.cx(3.9, 3.2, z, 2.4, .6, 1.05, 'branco'); m.cx(3.8, 3.1, z+1.05, 2.6, .75, .06, 'azul'); m.cx(3.9, 3.19, z+.2, 2.4, .012, .1, 'ciano', 0); m.cx(4.4, 3.4, z+1.11, .5, .05, .34, 'preto'); m.cx(5.4, 3.4, z+1.11, .5, .05, .34, 'preto'); [m.cadeira(1.0+i*.68, 1.4, z, 'azul' if i % 2 else 'ciano') for i in range(4)]; m.cx(4.6, .8, z, 1.5, .75, .42, 'azul'); m.cx(4.6, 1.45, z+.42, 1.5, .14, .4, 'azul'); m.cil((.5, 4.3, z), (.5, 4.3, z+.45), .2, 'branco'); m.esf((.5, 4.3, z+.95), .42, 'folha', 1.25); m.cx(4.0, 4.8, z+1.5, 2.2, .06, .7, 'marinho'); return m
AMB = {f.__name__[4:]: f for f in (amb_cirurgia, amb_internacao, amb_imagem, amb_laboratorio, amb_manipulacao, amb_odontologia, amb_camara_fria, amb_doca, amb_sala_limpa, amb_utilidades, amb_processo, amb_recepcao)}
