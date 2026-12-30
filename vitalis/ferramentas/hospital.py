"""Hospital do site: modelo autoral, feito para a abertura em vista explodida.
Não reproduz projeto de cliente. 48 x 20 m, três pavimentos, cobertura técnica e heliponto.
hospital() devolve [(grupo, Modelo, z_montado)], de baixo para cima; a explosão é definida no navegador."""
import math, random
from modelo import Modelo
from cenas import pav_base, paredes, bancada, equip, mesa_cir, foco, carro, ahu, chiller, gerador, tanque, bomba, painel_el

W, D, PE = 48., 20., 4.2                       # largura, profundidade, piso a piso
XS = [.5 + i * 47 / 6 for i in range(7)]; YS = [.5, 7.2, 12.8, 19.5]
Z = .04; HP = 1.7                              # paredes cortadas a 1,70 m para a planta aparecer
NX0, NX1, NY0, NY1 = 20.2, 28.2, 9.2, 12.8     # núcleo vertical
rnd = random.Random(11)

# ------------------------------------------------------------------ símbolos de desenho técnico
GLIFOS = {  # fonte de traço 2x3, só o que os eixos usam
    '1': [[(.4, 2.4), (1, 3), (1, 0)]], '2': [[(0, 2.5), (.6, 3), (1.6, 3), (2, 2.4), (0, 0), (2, 0)]],
    '3': [[(0, 3), (2, 3), (1, 1.8), (2, 1), (1.4, 0), (0, .2)]], '4': [[(1.5, 0), (1.5, 3), (0, 1), (2, 1)]],
    '5': [[(2, 3), (.2, 3), (0, 1.7), (1.4, 1.8), (2, 1), (1.4, 0), (0, .2)]], '6': [[(1.7, 3), (.3, 1.6), (0, .8), (.6, 0), (1.5, 0), (2, .8), (1.5, 1.6), (.3, 1.6)]],
    '7': [[(0, 3), (2, 3), (.7, 0)]], 'A': [[(0, 0), (1, 3), (2, 0)], [(.35, 1), (1.65, 1)]],
    'B': [[(0, 0), (0, 3), (1.4, 3), (1.8, 2.3), (1.3, 1.6), (0, 1.6)], [(1.3, 1.6), (2, .8), (1.5, 0), (0, 0)]],
    'C': [[(2, 2.4), (1.4, 3), (.5, 3), (0, 2.2), (0, .8), (.5, 0), (1.4, 0), (2, .6)]], 'D': [[(0, 0), (0, 3), (1.2, 3), (2, 2.1), (2, .9), (1.2, 0), (0, 0)]],
}
def eixo_balao(m, x, y, z, t, r=.95):
    m.circ((x, y, z), r, peso=1)
    for tr in GLIFOS[t]: m.linha([(x + (a - 1) * .32, y + (b - 1.5) * .32, z) for a, b in tr], peso=1)
def arco_porta(m, x, y, w, eixo='x', sx=1, sy=1, z=Z + .02):
    """folha aberta a 90 graus com o arco de giro, como em planta"""
    if eixo == 'x': a0 = 0 if sx > 0 else 180; a1 = a0 + 90 * sx * sy; fim = (x, y + sy * w)
    else: a0 = 90 if sx > 0 else 270; a1 = a0 - 90 * sx * sy; fim = (x + sy * w, y)
    m.circ((x, y, z), w, a0=a0, a1=a1, n=8, peso=0)
def folha(m, cx, cz, y, l, giro, mat):
    """a folha do cobogó da marca, no plano da fachada"""
    k = l / 100; R = 63.4 * k; q = math.sqrt(63.4 ** 2 - 2 * 34 ** 2) / math.sqrt(2) * k; pts = []
    # dois arcos entre (-34,-34) e (34,34)
    P, Q = (-34 * k, -34 * k), (34 * k, 34 * k)
    for (ox, oz), (A, B) in (((-q, q), (P, Q)), ((q, -q), (Q, P))):
        t0 = math.atan2(A[1] - oz, A[0] - ox); t1 = math.atan2(B[1] - oz, B[0] - ox)
        d = (t1 - t0 + math.pi) % (2 * math.pi) - math.pi
        pts += [(ox + R * math.cos(t0 + d * i / 6), oz + R * math.sin(t0 + d * i / 6)) for i in range(6)]
    if giro: pts = [(-b, a) for a, b in pts]
    p3 = [(cx + a, y, cz + b) for a, b in pts]
    m.poli(p3, mat); m.linha(p3 + [p3[0]], peso=0)

# ------------------------------------------------------------------ mobiliário próprio
def poltrona(m, x, y, z, c='azul', r=0):
    f = lambda u, v, w, a, b, h, k: m.cx(x + (u if r in (0, 1) else .7 - u - a), y + (v if r == 0 else .7 - v - b), z + w, a, b, h, k)
    f(0, 0, .12, .7, .7, .3, c); f(0, .55, .42, .7, .15, .45, c); f(0, 0, .42, .1, .6, .16, 'branco'); f(.6, 0, .42, .1, .6, .16, 'branco')
def longarina(m, x, y, z, n, c, dir=1):
    m.cx(x, y + .2, z + .3, n * .56, .06, .06, 'aco2')
    for i in range(n): m.cx(x + i * .56 + .02, y, z + .4, .5, .46, .06, c); m.cx(x + i * .56 + .02, y + (.42 if dir > 0 else -.02), z + .46, .5, .05, .42, c)
    for u in (.1, n * .56 - .16): m.cx(x + u, y + .02, z, .05, .42, .3, 'aco2')
def leito_uti(m, x, y, z, r, c='ciano', monitor=True):
    m.leito(x, y, z, r, c)
    if r == 1: b = (x, y - .35); m.cx(x - .5, y - .3, z, .4, .4, .85, 'branco'); hx, hy = x + 1.05, y - .1
    else: m.cx(x - .5, y - .1, z, .4, .4, .85, 'branco'); hx, hy = x + 1.05, y - .1
    m.cil((hx + .1, hy, z), (hx + .1, hy, z + 1.7), .02, 'aco', n=8); m.cx(hx, hy - .02, z + 1.5, .2, .03, .16, 'ciano')
    if monitor: m.cx(x - .45, y + .05, z + 1.15, .34, .05, .26, 'preto')
def sanitario(m, x, y, z, sx=1, sy=1, box=True):
    b = lambda u, v, w, a, c, h, k: m.cx(x + (u if sx > 0 else -u - a), y + (v if sy > 0 else -v - c), z + w, a, c, h, k)
    b(.15, .1, 0, .38, .2, .75, 'branco'); b(.17, .3, 0, .34, .42, .4, 'branco')
    b(.95, .06, .72, .55, .42, .12, 'branco'); b(1.05, .14, .84, .35, .26, .01, 'gesso')
    if box: b(.05, 1.25, 0, 1.0, .04, 1.6, 'vidro')
def armarios(m, x, y, z, n, l=.45, p=.5, h=1.6, c='branco', eixo='x'):
    for i in range(n):
        if eixo == 'x': m.cx(x + i * l, y, z, l - .01, p, h, c); m.cx(x + i * l + l - .1, y - .015, z + h * .55, .03, .015, .14, 'aco2')
        else: m.cx(x, y + i * l, z, p, l - .01, h, c)
def macas(m, x, y, z, n, passo, r=3, c='ciano'):
    for i in range(n):
        m.leito(x + i * passo, y, z, r, c); m.cx(x + i * passo + 1.1, y - .5, z, .42, .4, .8, 'branco')
        m.linha([(x + i * passo - .55, y - 2.6, z + 1.62), (x + i * passo - .55, y + .1, z + 1.62)], peso=0)   # trilho de cortina
def ambulancia(m, x, y, z):
    m.cx(x, y, z + .45, 5.6, 2.1, .5, 'branco'); m.cx(x + 1.7, y, z + .95, 3.9, 2.1, 1.65, 'branco'); m.cx(x + .5, y + .1, z + .95, 1.2, 1.9, .85, 'vidro3'); m.cx(x + .55, y + .1, z + 1.8, 1.2, 1.9, .06, 'branco')
    m.cx(x, y - .01, z + 1.05, 5.6, .02, .28, 'quente'); m.cx(x + 3.2, y - .015, z + 1.55, .22, .02, .7, 'quente'); m.cx(x + 2.96, y - .015, z + 1.79, .7, .02, .22, 'quente')
    m.cx(x + 1.9, y + .3, z + 2.6, .3, 1.5, .14, 'quente')
    for xx in (1.0, 4.5):
        for yy in (y - .02, y + 1.88): m.cil((x + xx, yy, z + .42), (x + xx, yy + .24, z + .42), .42, 'preto', n=16)
def tomografo(m, x, y, z):
    """gantry com abertura e mesa"""
    for dx in (0, .8): m.circ_x(x + dx, y, z + 1.05, 1.05); m.circ_x(x + dx, y, z + 1.05, .42)
    m.cil((x, y, z + 1.05), (x + .8, y, z + 1.05), 1.04, 'branco', n=32); m.cil((x - .015, y, z + 1.05), (x, y, z + 1.05), .42, 'preto', n=24)
    m.cx(x - .05, y - .9, z, .9, 1.8, .25, 'gesso'); m.cx(x - 2.6, y - .26, z + .78, 2.6, .52, .12, 'ciano'); m.cx(x - 2.2, y - .2, z, 1.1, .4, .78, 'branco')

def _circ_x(s, x, y, z, r, peso=1, n=28):
    return s.linha([(x, y + r * math.cos(6.28319 * i / n), z + r * math.sin(6.28319 * i / n)) for i in range(n + 1)], 'noite', peso)
Modelo.circ_x = _circ_x

def malha_piso(m, x0, y0, x1, y1, p=1.2, z=Z + .006):
    n = int((x1 - x0) / p)
    for i in range(1, n + 1):
        if x0 + i * p < x1 - .05: m.linha([(x0 + i * p, y0, z), (x0 + i * p, y1, z)], 'rejunte', 0)
    n = int((y1 - y0) / p)
    for i in range(1, n + 1):
        if y0 + i * p < y1 - .05: m.linha([(x0, y0 + i * p, z), (x1, y0 + i * p, z)], 'rejunte', 0)

def P(d, w=.95): return (d, w, 0, 2.1, None)
def V(d, w, p=.9, h=1.2): return (d, w, p, h, 'vidro')
def pav(nome, piso='piso'):
    m = Modelo(nome); m.camada('laje').cx(-.3, -.3, -.4, W + .6, D + .6, .4, 'concreto'); m.camada('piso').cx(0, 0, 0, W, D, Z, piso); return m
def nucleo(m, ultimo=False):
    """escada em dois lances, dois elevadores de maca e shafts"""
    m.camada('nucleo'); x0, x1, y0, y1 = NX0, NX1, NY0, NY1
    paredes(m, [(x0, y0, x1, y0, [P(4.5, 1.2), P(6.35, 1.2)]), (x0, y1, x1, y1), (x0, y0, x0, y1), (x1, y0, x1, y1), (x0 + 3.9, y0, x0 + 3.9, y1), (x0 + 5.95, y0, x0 + 5.95, y1)], HP, e=.2)
    n = 10; pz = PE / 2 / n; esp = .28
    for i in range(n):
        m.cx(x0 + .3 + i * esp, y0 + .3, i * pz + Z, esp, 1.4, pz, 'concreto'); m.cx(x0 + .3 + i * esp, y1 - 1.7, PE / 2 + (n - 1 - i) * pz + Z, esp, 1.4, pz, 'concreto')
    m.cx(x0 + .3 + n * esp, y0 + .3, PE / 2 - .15, .85, y1 - y0 - .6, .15, 'concreto')
    for y in (y0 + 1.72, y1 - 1.75): m.linha([(x0 + .3, y, (1.0 if y < 11 else PE + 1.0)), (x0 + .3 + n * esp, y, PE / 2 + 1.0)], peso=1)
    for k in (0, 1):
        xa = x0 + 4.1 + k * 2.05; m.cx(xa + .1, y0 + .5, .1, 1.6, 2.5, 2.3, 'vidro'); m.cx(xa + .1, y0 + .5, .05, 1.6, 2.5, .08, 'azul')
        for xx in (xa + .3, xa + 1.5): m.linha([(xx, y0 + 1.7, 2.4), (xx, y0 + 1.7, PE)], peso=0)
def pilares(m):
    m.camada('estrutura')
    for x in XS:
        for y in YS: m.cx(x - .25, y - .25, Z, .5, .5, PE - .44, 'concreto')

# ------------------------------------------------------------------ pavimentos
def terreo():
    t = pav('terreo'); z = Z; pilares(t); nucleo(t); malha_piso(t, 0, 0, 16, 7.2); malha_piso(t, 0, 7.2, W, 9.2); malha_piso(t, 0, 12.8, W, 14.2)
    t.camada('paredes'); paredes(t, [
        (16, 0, 16, 7.2, [P(5.6, 1.3)]), (0, 7.2, W, 7.2, [P(3, 2.0), P(10, 2.0), P(17.2), P(20.4), P(24), P(28), P(32), P(36), P(41, 1.6)]),
        (19.2, 0, 19.2, 7.2), (22.4, 0, 22.4, 7.2), (26.4, 0, 26.4, 7.2), (30.4, 0, 30.4, 7.2), (34.4, 0, 34.4, 7.2), (38.4, 0, 38.4, 7.2),
        (0, 9.2, NX0, 9.2, [P(1.5), P(5.5), P(9.4), P(13.6), P(17.6)]), (NX1, 9.2, W, 9.2, [P(1.6), P(6), P(11), P(16)]),
        (0, 12.8, NX0, 12.8, [P(3), P(12)]), (NX1, 12.8, W, 12.8, [P(4), P(13)]),
        (4, 9.2, 4, 12.8), (8, 9.2, 8, 12.8), (12, 9.2, 12, 12.8), (16, 9.2, 16, 12.8), (33, 9.2, 33, 12.8), (38, 9.2, 38, 12.8), (43, 9.2, 43, 12.8),
        (0, 14.2, W, 14.2, [P(2, 1.6), P(9, 1.6), P(17.2, 1.4), P(24.6), P(27.4, 1.4), P(34), P(43.4, 1.4)]),
        (15.6, 14.2, 15.6, D), (22.2, 14.2, 22.2, D, [(1.4, 2.6, .9, .8, 'vidro')]), (25.4, 14.2, 25.4, D, [(1.4, 2.6, .9, .8, 'vidro')]), (32, 14.2, 32, D), (42, 14.2, 42, D)], HP)
    for x, y, w in ((17.2, 7.2, .95), (20.4, 7.2, .95), (24, 7.2, .95), (28, 7.2, .95), (32, 7.2, .95), (36, 7.2, .95)): arco_porta(t, x, y, w, sy=-1)
    for x in (1.5, 5.5, 9.4, 13.6, 17.6, NX1 + 1.6, NX1 + 6, NX1 + 11, NX1 + 16): arco_porta(t, x, 9.2, .95)
    for x in (2, 9): arco_porta(t, x, 14.2, .8); arco_porta(t, x + 1.6, 14.2, .8, sx=-1)
    t.camada('mobiliario')      # recepção e espera
    for j in range(3): longarina(t, 1.4, 1.2 + j * 1.5, z, 5, 'azul' if j % 2 else 'ciano'); longarina(t, 5.2, 1.2 + j * 1.5, z, 5, 'ciano' if j % 2 else 'azul')
    t.cx(10.6, 1.6, z, .75, 4.4, 1.05, 'branco'); t.cx(10.5, 1.5, z + 1.05, .95, 4.6, .05, 'azul'); t.cx(10.6, 1.6, z, 3.4, .75, 1.05, 'branco'); t.cx(10.5, 1.5, z + 1.05, 3.6, .95, .05, 'azul')
    for i in range(3): equip(t, 10.7, 2.7 + i * 1.1, z + 1.1, 'pc'); t.cadeira(11.7, 2.6 + i * 1.1, z, 'azul')
    for a, b in ((.6, 6.2), (9, .5), (15.2, .5)): t.cx(a, b, z, .5, .5, .5, 'branco'); t.esf((a + .25, b + .25, z + .95), .42, 'folha')
    for x in (16.3, 19.5): t.mesa(x + .3, 3.0, z, 1.5, .7, 'branco'); t.cadeira(x + .8, 4.0, z, 'azul'); t.cx(x + .4, .5, z + .35, 1.9, .7, .35, 'ciano'); bancada(t, x + .2, 5.9, z, 1.6, .55, cuba=False)
    for i in range(4):          # consultórios
        x = 22.4 + i * 4; t.mesa(x + .5, 3.4, z, 1.6, .75, 'branco'); t.cadeira(x + 1.0, 4.4, z, 'azul'); t.cadeira(x + .7, 2.5, z, 'ciano'); t.cadeira(x + 1.4, 2.5, z, 'ciano')
        t.cx(x + 1.3, .5, z + .3, 2.0, .75, .4, 'ciano'); t.cx(x + 1.4, .55, z, 1.8, .65, .3, 'branco'); bancada(t, x + 2.7, 5.9, z, 1.1, .55, cuba=False); t.cx(x + 3.4, 2.4, z, .5, 1.1, 1.6, 'branco')
    t.camada('equipamentos')    # emergência
    for i in range(3): x = 39.4 + i * 3.0; t.leito(x, 4.4, z, 3, 'quente'); carro(t, x + 1.15, 4.0, z, 'quente'); t.cil((x + .5, 3.4, 2.2), (x + .5, 3.4, 2.3), .32, 'branco'); t.cx(x + .1, 5.0, z, .8, .5, .9, 'branco')
    for i in range(5):          # apoio, sanitários, farmácia satélite
        if i in (0, 1): [sanitario(t, i * 4 + .1 + k * 1.95, 12.7, z, 1, -1, k == 0) for k in (0, 1)]
    bancada(t, 8.3, 12.0, z, 3.4, .6); armarios(t, 12.3, 12.2, z, 7); bancada(t, 16.4, 12.1, z, 3.4, .6); [armarios(t, 28.6 + k * 1.5, 9.8, z, 5, p=.5, eixo='y') for k in range(3)]
    bancada(t, 33.4, 12.1, z, 4.2, .6); t.mesa(34, 10.2, z, 2.4, .9, 'branco'); armarios(t, 38.4, 12.2, z, 9); painel_el(t, 43.4, 12.0, z, 5)
    macas(t, 1.6, 18.9, z, 6, 2.4)      # observação
    bancada(t, 1.0, 14.5, z, .9, .6, cuba=False); t.cx(5.2, 14.6, z, 2.8, .7, 1.0, 'branco'); t.cx(5.1, 14.5, z + 1, 3.0, .9, .05, 'azul')
    tomografo(t, 28.9, 17.2, z)
    t.cx(17.4, 16.6, z + .7, 2.3, .8, .1, 'ciano'); t.cx(17.8, 16.8, z, 1.4, .4, .7, 'branco'); t.cx(18.3, 17.6, z, .3, .3, 1.65, 'aco'); t.cx(18.1, 16.7, z + 1.5, .7, .6, .3, 'azul'); t.cx(20.9, 16.4, z + .5, .2, 1.1, 1.1, 'branco')
    t.mesa(22.6, 15.6, z, .9, 2.4, 'branco', mon=False); equip(t, 22.8, 15.8, z + .78, 'pc'); equip(t, 22.8, 16.9, z + .78, 'pc'); t.cadeira(24, 16, z)
    bancada(t, 32.5, 19.2, z, 9, .7); bancada(t, 33.4, 16.4, z, 6.6, 1.0)      # laboratório
    for i, e in enumerate(('micro', 'anali', 'centri', 'pc', 'frascos', 'micro')): equip(t, 33.6 + i * 1.05, 16.55, z + .92, e); equip(t, 32.9 + i * 1.4, 19.3, z + .92, ('frascos', 'pc', 'anali', 'centri', 'balanca', 'micro')[i])
    for i in range(3): t.cx(42.4 + i * 1.8, 18.2, z, 1.5, 1.2, 1.5, 'inox'); t.cil((43.15 + i * 1.8, 18.18, z + .8), (43.15 + i * 1.8, 18.2, z + .8), .45, 'azul')
    t.camada('pessoas'); [t.pessoa(*p, z) for p in ((9.2, 3.4), (12.6, 5.8), (14.6, 8.2), (31, 8.0), (43, 8.3), (4.4, 6.3), (24.4, 13.4), (8, 13.5), (37, 15.4))]
    return t

def cirurgico():
    c = pav('cirurgico', 'piso2'); z = Z; pilares(c); nucleo(c); malha_piso(c, 0, 12.8, W, 14.0); malha_piso(c, 0, 7.2, W, 9.2)
    c.camada('paredes'); s = W / 6
    paredes(c, [(0, 14.0, W, 14.0, [P(i * s + 3.0, 1.6) for i in range(6)])] + [(i * s, 14.0, i * s, D) for i in range(1, 6)] + [
        (0, 7.2, W, 7.2, [P(3, 1.6), P(10, 1.6), P(15.6), P(19.6), P(26, 1.2), P(33, 1.4), P(37.6), P(43)]),
        (14.4, 0, 14.4, 7.2), (18.2, 0, 18.2, 7.2), (22, 0, 22, 7.2), (28.4, 0, 28.4, 7.2, [P(4.8)]), (35.6, 0, 35.6, 7.2, [P(1)]), (41, 0, 41, 7.2),
        (0, 9.2, NX0, 9.2, [P(4, 1.4), P(13)]), (NX1, 9.2, W, 9.2, [P(3), P(12, 1.4)]), (0, 12.8, NX0, 12.8, [P(3, 1.4), P(16, 1.4)]), (NX1, 12.8, W, 12.8, [P(1.2, 1.4), P(14, 1.4)]),
        (10, 9.2, 10, 12.8), (38, 9.2, 38, 12.8)], HP)
    for i in range(6): arco_porta(c, i * s + 3.0, 14.0, .8); arco_porta(c, i * s + 4.6, 14.0, .8, sx=-1)
    for x in (15.6, 19.6, 37.6, 43): arco_porta(c, x, 7.2, .95, sy=-1)
    c.camada('equipamentos')
    for i in range(6):          # seis salas cirúrgicas
        x = i * s; mesa_cir(c, x + 3.0, 16.8, z); foco(c, x + 3.6, 17.1, z, 1.95); foco(c, x + 4.6, 17.2, z, 2.1); carro(c, x + 1.1, 17.6, z); carro(c, x + 5.7, 17.4, z, 'ciano'); carro(c, x + 5.6, 15.4, z, 'azul')
        c.cx(x + 3.1, 15.3, z, 1.5, .55, .85, 'inox'); c.cx(x + 1.2, 15.6, z, .5, .5, .9, 'inox'); c.cil((x + 2.3, 15.9, z), (x + 2.3, 15.9, z + .5), .2, 'aco'); c.cil((x + 5.0, 16.0, z), (x + 5.0, 16.0, z + .5), .2, 'aco')
        armarios(c, x + .5, 19.35, z, 4, p=.45); c.cx(x + 6.2, 19.4, z + .9, 1.3, .06, .75, 'preto')
        c.circ((x + 4.0, 17.1, z + .012), 2.1, 'rejunte', 0); c.cx(x + 2.9, 16.4, 3.0, 2.4, 1.5, .1, 'vidro')          # área crítica e fluxo laminar
        c.cx(x + .35, 14.1, z, 1.5, .5, .95, 'inox')
    for i in range(6): c.cx(i * s + 5.4, 13.35, z + .75, 1.6, .5, .25, 'inox')   # lavabos
    macas(c, .9, 5.0, z, 6, 2.3); c.cx(3.4, .6, z, 4.6, .8, 1.0, 'branco'); c.cx(3.3, .5, z + 1, 4.8, 1.0, .05, 'azul')          # recuperação
    for x in (14.7, 18.5): armarios(c, x, 6.5, z, 7); sanitario(c, x, .2, z); c.cx(x + .4, 3.4, z, 2.4, .4, .45, 'branco')
    for i in range(3): c.cx(29.2 + i * 2.0, 5.2, z, 1.5, 1.5, 1.65, 'inox'); c.cx(29.4 + i * 2.0, 5.17, z + .55, 1.1, .03, .9, 'azul')    # autoclaves
    bancada(c, 22.4, .5, z, 5.6, .7); bancada(c, 23.2, 3.2, z, 4.0, 1.0); bancada(c, 29, .5, z, 6, .7); c.mesa(29.6, 2.6, z, 4.4, 1.2, 'inox', mon=False); [c.cx(29.8 + i * .9, 2.8, z + .78, .6, .4, .18, 'ciano') for i in range(4)]
    [armarios(c, 36.2 + k * 1.5, .6, z, 11, p=.5, eixo='y') for k in range(3)]; c.mesa(42, 2.8, z, 3.6, 1.3, 'branco'); [c.cadeira(42.2 + i * .85, 4.3, z, 'azul') for i in range(4)]; [c.cadeira(42.2 + i * .85, 2.1, z, 'azul') for i in range(4)]
    armarios(c, .4, 12.1, z, 20); armarios(c, 10.4, 12.1, z, 20); [c.leito(29 + i * 2.6, 10.8, z, 0, 'branco') for i in range(3)]; armarios(c, 38.4, 12.1, z, 20)
    c.camada('pessoas'); [c.pessoa(i * s + a, b, z) for i in range(6) for a, b in ((3.7, 16.3), (4.3, 17.9))]; [c.pessoa(*p, z) for p in ((12, 8.2), (31, 8.3), (25, 2.2), (20, 13.4), (40, 13.3))]
    return c

def internacao():
    q = pav('internacao'); z = Z; pilares(q); nucleo(q); L = W / 8; malha_piso(q, 0, 7.2, W, 9.2); malha_piso(q, 0, 12.8, W, 14.0)
    q.camada('paredes')
    paredes(q, [(0, 14.0, W, 14.0, [P(i * L + .5, 1.2) for i in range(8)]), (0, 7.2, W, 7.2, [P(i * L + .5, 1.2) for i in range(8)]), (0, 9.2, NX0, 9.2, [P(2), P(15)]), (NX1, 9.2, W, 9.2, [P(6), P(16)]), (0, 12.8, NX0, 12.8, [P(6)]), (NX1, 12.8, W, 12.8, [P(3)]), (12, 9.2, 12, 12.8), (37, 9.2, 37, 12.8)]
        + [(i * L, 14.0, i * L, D) for i in range(1, 8)] + [(i * L, 0, i * L, 7.2) for i in range(1, 8)], HP)
    paredes(q, [(i * L + 2.3, 14.0, i * L + 2.3, 16.3) for i in range(8)] + [(i * L + 2.3, 16.3, (i + 1) * L, 16.3, [P(.3, .85)]) for i in range(8)]
        + [(i * L + 2.3, 4.9, i * L + 2.3, 7.2) for i in range(8)] + [(i * L + 2.3, 4.9, (i + 1) * L, 4.9, [P(.3, .85)]) for i in range(8)], HP, e=.1)
    q.camada('mobiliario')
    for i in range(8):
        x = i * L; arco_porta(q, x + .5, 14.0, 1.2); arco_porta(q, x + .5, 7.2, 1.2, sy=-1); arco_porta(q, x + 2.6, 16.3, .85); arco_porta(q, x + 2.6, 4.9, .85, sy=-1)
        q.leito(x + 5.75, 17.3, z, 2, 'ciano'); q.cx(x + 5.3, 18.5, z, .45, .45, .7, 'branco'); poltrona(q, x + .4, 18.9, z, 'azul', 2); poltrona(q, x + 1.4, 18.9, z, 'azul', 2); q.cx(x + .15, 16.6, z, .5, 1.6, 1.6, 'branco'); q.cx(x + 5.8, 16.7, z + 1.0, .1, 2.2, .25, 'azul')
        q.leito(x + 5.75, 2.6, z, 2, 'ciano'); q.cx(x + 5.3, 1.9, z, .45, .45, .7, 'branco'); poltrona(q, x + .4, .5, z, 'azul'); poltrona(q, x + 1.4, .5, z, 'azul'); q.cx(x + .15, 2.6, z, .5, 1.6, 1.6, 'branco'); q.cx(x + 5.8, 2.0, z + 1.0, .1, 2.2, .25, 'azul')
        sanitario(q, x + 5.85, 14.15, z, -1); sanitario(q, x + 5.85, 7.05, z, -1, -1)
    q.cx(13, 9.6, z, 5.6, .7, 1.05, 'branco'); q.cx(12.9, 9.5, z + 1.05, 5.8, .9, .05, 'azul'); [equip(q, 13.4 + i * 1.8, 9.7, z + 1.1, 'pc') for i in range(3)]; [q.cadeira(13.5 + i * 1.8, 10.6, z, 'azul') for i in range(3)]; armarios(q, 12.4, 12.1, z, 15)
    armarios(q, .4, 12.1, z, 24); bancada(q, 1, 9.6, z, 5, .7); q.mesa(8, 10.2, z, 2.6, 1.1, 'branco'); [armarios(q, 28.8 + k * 1.6, 9.7, z, 5, eixo='y') for k in range(5)]; bancada(q, 37.6, 12.0, z, 9.6, .7); q.mesa(39, 10, z, 3.4, 1.1, 'branco'); [q.cadeira(39.2 + i * .8, 11.1, z, 'ciano') for i in range(4)]
    q.camada('pessoas'); [q.pessoa(*p, z) for p in ((15, 10.3), (6, 8.1), (33, 8.3), (22, 13.4), (42, 13.3), (1.6, 17.4), (25.8, 17.2), (37.6, 3.4))]
    return q

def sistemas(nome, salas=8, critico=False):
    """entreforro: ar, água, gases, elétrica e luminárias; cotas relativas ao piso"""
    s = Modelo(nome); s.camada('ar'); h = 3.05
    s.duto([(1.2, 8.2, h), (46.8, 8.2, h)], .95, .45); s.duto([(1.2, 13.4, h), (46.8, 13.4, h)], .8, .4); s.duto([(28.9, 8.2, h), (28.9, 13.4, h)], .8, .4)
    for i in range(salas):
        x = (i + .5) * W / salas
        s.duto([(x, 13.9, h), (x, 17.4, h)], .42, .3); s.duto([(x, 7.6, h), (x, 2.8, h)], .42, .3)
        for y in (17.4, 2.2):
            for dx in ((-1.2, 1.2) if critico else (0,)): s.cx(x + dx - .45, y, h - .42, .9, .9, .16, 'branco'); s.cx(x + dx - .35, y + .1, h - .44, .7, .7, .02, 'ciano'); s.cx(x + dx - .15, y + .3, h - .26, .3, .3, .2, 'ciano')
        if critico: s.cx(x - 1.35, 17.6, h - .1, 2.7, .3, .25, 'ciano'); s.cx(x - 1.35, 2.4, h - .1, 2.7, .3, .25, 'ciano')
    s.camada('hidraulica')
    for k, c in enumerate(('azul', 'azul', 'cobre')): s.tubo([(1, 10.0 + k * .28, h - .3), (19.6, 10.0 + k * .28, h - .3)], .075, c); s.tubo([(28.8, 10.0 + k * .28, h - .3), (47, 10.0 + k * .28, h - .3)], .075, c)
    for i in range(salas): x = (i + .5) * W / salas + 1.2; s.tubo([(x, 10.0, h - .3), (x, 6.0, h - .3), (x, 6.0, h - 1.1)], .045, 'azul'); s.tubo([(x, 10.28, h - .3), (x, 15.0, h - .3), (x, 15.0, h - 1.1)], .045, 'azul')
    s.camada('gases')
    for k, c in enumerate(('verde', 'verde', 'branco')): s.tubo([(1, 7.35 - k * .2, h - .5), (47, 7.35 - k * .2, h - .5)], .05, c)
    for i in range(salas): x = (i + .5) * W / salas - 1.2; s.tubo([(x, 7.35, h - .5), (x, 3.4, h - .5), (x, 3.4, h - 1.5)], .035, 'verde')
    s.camada('eletrica')
    for y in (9.0, 14.3):
        s.cx(1, y, h - .55, 46, .36, .04, 'aco2'); s.cx(1, y, h - .55, 46, .02, .1, 'aco2'); s.cx(1, y + .34, h - .55, 46, .02, .1, 'aco2')
        for k in range(4): s.cil((1, y + .06 + k * .08, h - .48), (47, y + .06 + k * .08, h - .48), .025, 'quente', n=8)
        for i in range(24): s.linha([(1.5 + i * 2, y + .18, h - .5), (1.5 + i * 2, y + .18, h + .55)], peso=0)
    s.camada('luminarias')
    for i in range(16): s.cx(1.6 + i * 3, 7.9, h - .82, 1.2, .3, .06, 'luzbranca')
    for i in range(salas):
        for y in (1.2, 4.6, 15.4, 18.6): s.cx((i + .5) * W / salas - .6, y, h - .6, 1.2, .3, .05, 'luzbranca')
    return s

def cobertura():
    r = Modelo('cobertura'); r.camada('laje').cx(-.3, -.3, -.4, W + .6, D + .6, .4, 'concreto'); r.camada('cobertura').cx(0, 0, 0, W, D, .06, 'gesso'); z = .06
    for a in ((-.3, -.3, W + .6, .22), (-.3, D + .08, W + .6, .22), (-.3, -.08, .22, D + .16), (W + .08, -.08, .22, D + .16)): r.cx(a[0], a[1], 0, a[2], a[3], .95, 'branco')
    malha_piso(r, 0, 0, W, D, 2.0, z + .005)
    r.camada('equipamentos'); [chiller(r, 1.4 + i * 5.4, 15.6, z + .3) for i in range(3)]; [r.cx(1.2 + i * 5.4, 15.5 + k * 1.6, z, 4.9, .3, .3, 'aco2') for i in range(3) for k in (0, 1)]
    [ahu(r, 1.6 + i * 6.2, 11.6, z, 5.2) for i in range(3)]; [tanque(r, 2.2 + i * 2.9, 3.2, z, 1.15, 2.2, 'gesso') for i in range(3)]; gerador(r, 10.6, 1.2, z); gerador(r, 10.6, 4.2, z)
    [bomba(r, 10.8 + i * 1.9, 7.4, z) for i in range(3)]
    r.tubo([(1.2, 14.6, .8), (18.8, 14.6, .8), (18.8, 9.6, .8), (1.4, 9.6, .8)], .14, 'azul'); r.tubo([(1.2, 14.2, .8), (19.3, 14.2, .8), (19.3, 9.2, .8), (1.4, 9.2, .8)], .14, 'ciano')
    [r.tubo([(3.6 + i * 5.4, 15.4, .8), (3.6 + i * 5.4, 14.6, .8)], .1, 'azul') for i in range(3)]; [r.cx(1.8 + i * 2.1, 9.0, z, .12, .8, .62, 'aco2') for i in range(9)]
    [r.duto([(7.2 + i * 6.2, 12.4, 1.0), (7.2 + i * 6.2, 10.6, 1.0)], .7, .6) for i in range(3)]
    for i in range(5):          # placas solares inclinadas em cavaletes
        for j in range(2):
            x, y = 17.2 + i * 1.25, 1.2 + j * 3.4; r.poli([(x, y, .3), (x + 1.15, y, .3), (x + 1.15, y + 2.4, 1.0), (x, y + 2.4, 1.0)], 'marinho'); p = [(x, y, .3), (x + 1.15, y, .3), (x + 1.15, y + 2.4, 1.0), (x, y + 2.4, 1.0)]; r.linha(p + [p[0]], peso=1)
            for k in (.25, .5, .75): r.linha([(x, y + 2.4 * k, .3 + .7 * k), (x + 1.15, y + 2.4 * k, .3 + .7 * k)], 'ciano', 0)
            for xx in (x + .1, x + 1.05): r.linha([(xx, y + 2.3, z), (xx, y + 2.3, .97)], peso=0)
    # casa de máquinas
    r.camada('casa'); r.cx(NX0, NY0, z, NX1 - NX0, NY1 - NY0, 2.8, 'branco'); r.cx(NX0 - .2, NY0 - .2, z + 2.8, NX1 - NX0 + .4, NY1 - NY0 + .4, .22, 'concreto'); [r.cx(NX0 + 4.3 + k * 1.4, NY0 - .03, z + .9, 1.0, .03, 1.2, 'aco2') for k in (0, 1)]; r.cx(NX0 + 1, NY0 - .03, z, .95, .03, 2.1, 'azul')
    # heliponto em plataforma metálica
    r.camada('heliponto'); hx, hy, hr, hz = 38.6, 10.2, 7.6, 2.9; oct_ = [(hx + hr * math.cos(math.radians(22.5 + 45 * i)), hy + hr * math.sin(math.radians(22.5 + 45 * i))) for i in range(8)]
    r.cil((hx, hy, hz), (hx, hy, hz + .3), hr, 'branco', n=48); [r.circ((hx, hy, hz + .31), q, peso=p, n=64) for q, p in ((hr - .5, 1), (hr - .75, 0), (4.2, 2), (3.8, 1))]
    for a, b, c, d in ((-1.6, -2, .55, 4), (1.05, -2, .55, 4), (-1.05, -.28, 2.1, .56)): r.cx(hx + a, hy + b, hz + .3, c, d, .015, 'azul')
    for i in range(8):
        a = math.radians(22.5 + 45 * i); X, Y = hx + 5.9 * math.cos(a), hy + 5.9 * math.sin(a); r.cil((X, Y, z), (X, Y, hz), .14, 'aco', n=10); a2 = math.radians(22.5 + 45 * (i + 1)); X2, Y2 = hx + 5.9 * math.cos(a2), hy + 5.9 * math.sin(a2)
        r.linha([(X, Y, z), (X2, Y2, hz)], peso=1); r.linha([(X, Y, hz), (X2, Y2, z)], peso=1); r.cil((X, Y, hz - .12), (X2, Y2, hz - .12), .09, 'aco', n=8); r.cil((hx, hy, hz - .12), (X, Y, hz - .12), .09, 'aco', n=8)
    for i in range(48):
        a = 6.28319 * i / 48; r.linha([(hx + hr * math.cos(a), hy + hr * math.sin(a), hz + .15), (hx + (hr + .9) * math.cos(a), hy + (hr + .9) * math.sin(a), hz + .02)], peso=0)
    r.circ((hx, hy, hz + .02), hr + .9, peso=1, n=64); [r.cx(30.4, 14.2 - i * .3, z, .9, .3, .22 * (i + 1), 'concreto') for i in range(13)]
    return r

# ------------------------------------------------------------------ fachadas
def _brises(m, x0, x1, y, z0, h, passo=.75):
    n = int((x1 - x0) / passo)
    for i in range(n + 1): m.cx(x0 + i * passo - .04, y - .42, z0, .08, .42, h, ('azul' if (i * 7) % 11 < 3 else 'ciano' if (i * 5) % 7 < 2 else 'branco'))
def fachada_frente():
    f = Modelo('fachada_frente'); f.camada('fachada'); y = -.34; H = PE
    # térreo em vidro com montantes
    f.cx(0, y, .04, 38.4, .06, H - .44, 'vidro')
    for i in range(33): f.cx(i * 1.2 - .03, y - .05, .04, .06, .14, H - .44, 'aco')
    for z in (.04, 1.05, 2.4, H - .46): f.cx(0, y - .04, z, 38.4, .1, .06, 'aco')
    f.cx(38.4, y - .1, .04, .3, .3, H - .44, 'branco'); f.cx(47.7, y - .1, .04, .3, .3, H - .44, 'branco'); f.cx(38.7, y - .06, 2.9, 9.0, .22, .86, 'branco')
    # cobogó: a estampa da marca, 16 x 8 peças
    n, l = 17, 1.0
    for i in range(n):
        for j in range(8):
            x, z = .3 + i * l, H - .2 + .05 + j * l; f.cx(x + .02, y - .5, z + .02, l - .04, .14, l - .04, 'branco'); folha(f, x + l / 2, z + l / 2, y - .505, l, (i + j) % 2, 'azul' if (i * 3 + j * 5) % 7 < 3 else 'ciano' if (i + 2 * j) % 3 else 'anil')
    f.cx(.2, y - .56, H - .26, n * l + .2, .26, .1, 'branco'); f.cx(.2, y - .56, H + 7.86, n * l + .2, .26, .1, 'branco')
    # pavimentos altos: janelas em fita e brises
    for k in (1, 2):
        z = k * PE; f.cx(17.6, y, z - .4, 30.4, .2, 1.3, 'branco'); f.cx(17.6, y + .06, z + .9, 30.4, .05, 1.75, 'vidro'); f.cx(17.6, y, z + 2.65, 30.4, .2, 1.15, 'branco')
        for i in range(26): f.cx(17.6 + i * 1.2, y + .02, z + .9, .06, .12, 1.75, 'aco')
        _brises(f, 18.2, 47.8, y, z + .45, 2.7)
    return f
def fachada_fundos():
    f = Modelo('fachada_fundos'); f.camada('fachada'); y = D + .14
    for k in range(3):
        z = k * PE; f.cx(-.3, y, z - .36, W + .6, .2, 1.2, 'branco'); f.cx(-.3, y, z + 2.6, W + .6, .2, 1.2, 'branco'); f.cx(0, y + .08, z + .84, W, .05, 1.76, 'vidro')
        for i in range(25): f.cx(i * 2 - .1, y, z + .84, .2, .2, 1.76, 'branco')
    return f
def fachada_lateral(lado):
    f = Modelo('fachada_' + lado); f.camada('fachada'); x = -.34 if lado == 'esq' else W + .14
    for k in range(3):
        z = k * PE; f.cx(x, -.1, z - .36, .2, D + .2, 1.2, 'branco'); f.cx(x, -.1, z + 2.6, .2, D + .2, 1.2, 'branco'); f.cx(x + .08, 0, z + .84, .05, D, 1.76, 'vidro')
        for i in range(11): f.cx(x, i * 1.98 - .1, z + .84, .2, .2, 1.76, 'branco')
        for i in range(14): f.cx(x + (-.4 if lado == 'esq' else .2), .5 + i * 1.45, z + .4, .4, .08, 2.7, 'branco')
    return f
def marquises():
    m = Modelo('marquises'); m.camada('marquise')
    m.cx(4, -5.4, 3.4, 11, 4.8, .28, 'branco'); m.cx(4.2, -5.2, 3.68, 10.6, 4.4, .03, 'ciano')
    for x in (4.5, 9.5, 14.5): m.cil((x, -5, 0), (x, -5, 3.4), .1, 'aco', n=12)
    m.cx(38, -7.4, 3.6, 10.6, 6.8, .3, 'branco'); m.cx(37.95, -7.45, 3.66, 10.7, .06, .2, 'quente')
    for x in (38.6, 48): m.cil((x, -7, 0), (x, -7, 3.6), .12, 'aco', n=12)
    return m
def estrutura_fundacao():
    f = Modelo('fundacao'); f.camada('fundacao')
    for x in XS:
        for y in YS:
            f.cx(x - .95, y - .95, -2.5, 1.9, 1.9, .4, 'concreto2'); f.cx(x - .6, y - .6, -2.1, 1.2, 1.2, .3, 'concreto2'); f.cx(x - .27, y - .27, -1.8, .54, .54, 1.0, 'concreto')
            for a in (-.18, .18):
                for b in (-.18, .18): f.linha([(x + a, y + b, -.8), (x + a, y + b, -.42)], peso=0)
    for y in YS: f.cx(0, y - .17, -.8, W, .34, .38, 'concreto')
    for x in XS: f.cx(x - .17, .2, -.8, .34, D - .4, .38, 'concreto')
    return f
def terreno():
    t = Modelo('terreno'); t.camada('terreno'); X0, X1, Y0, Y1 = -13., 61., -21., 29.; g = -.42
    # terreno em quatro partes, com a cava da fundação aberta
    for a in ((X0, Y0, X1 - X0, -.8 - Y0), (X0, D + .8, X1 - X0, Y1 - D - .8), (X0, -.8, -.8 - X0, D + 1.6), (W + .8, -.8, X1 - W - .8, D + 1.6)): t.cx(a[0], a[1], g - 2.4, a[2], a[3], 2.4, 'solo')
    t.cx(-.8, -.8, g - 2.6, W + 1.6, D + 1.6, .25, 'solo2')
    t.camada('piso'); t.cx(X0, -20, g, X1 - X0, 6.4, .03, 'asfalto'); t.cx(X0, -13.4, g, X1 - X0, .16, .12, 'concreto')
    for i in range(18): t.cx(X0 + 1.4 + i * 4.1, -16.9, g + .03, 2.0, .14, .01, 'branco')
    for i in range(9): t.cx(6.2 + i * .9, -20, g + .03, .5, 6.4, .01, 'branco')
    t.cx(37.4, -13.4, g, 11.8, 12.6, .05, 'asfalto')
    for i in range(25): t.linha([(-1 + i * 1.5, -13.2, g + .01), (-1 + i * 1.5, -.9, g + .01)], 'rejunte', 0)
    for i in range(8): t.linha([(-1, -12.4 + i * 1.5, g + .01), (35, -12.4 + i * 1.5, g + .01)], 'rejunte', 0)
    for i in range(12): t.linha([(51, -11 + i * 2.6, g + .03), (56.2, -11 + i * 2.6, g + .03)], peso=1)
    for (x, y, w, d) in ((-10.8, -11.8, 8.6, 9.4), (17.2, -11.6, 6.6, 6.4), (26, -11.6, 9, 6.4), (-10.8, 2, 8.2, 20)):
        t.cx(x, y, g, w, d, .3, 'folha3'); t.cx(x - .15, y - .15, g, w + .3, d + .3, .2, 'concreto')
    t.camada('paisagismo'); t.R = random.Random(5)
    for x, y, h in ((-9, -9.6, 5.6), (-4.6, -5, 6.4), (-8.6, 5, 6.2), (-5.2, 10.4, 5.4), (-8.6, 16, 6.6), (-5, 20.6, 5.2), (19, -8, 4.6), (22.4, -9.6, 4.0), (28, -8, 4.8), (32.6, -9.4, 4.2), (4, 25.6, 6), (13, 26.4, 5.4), (22, 25.4, 6.4), (31, 26.4, 5.6), (40, 25.6, 6.2), (48, 26, 5.4)): t.arvore(x, y, g, h)
    t.camada('veiculos')
    for i, c in ((0, 'branco'), (1, 'azul'), (3, 'branco'), (4, 'ciano'), (6, 'branco'), (7, 'marinho'), (9, 'branco')): _carro_x(t, 51.4, -10.6 + i * 2.6, g + .03, c)
    ambulancia(t, 41.6, -4.6, g + .05); ambulancia(t, 39.4, -11.2, g + .05); _carro_x(t, 22, -18.9, g + .03, 'branco'); _carro_x(t, 48, -16.2, g + .03, 'ciano'); _carro_x(t, -8, -16.2, g + .03, 'branco')
    t.camada('pessoas'); [t.pessoa(x, y, g) for x, y in ((7, -7.4), (8.6, -9), (10, -3.2), (14.6, -10), (36, -6), (2, -10.4), (9, -15.6), (24.6, -4.6))]
    [t.cx(x, y, g, 2.2, .5, .45, 'madeira') for x, y in ((-1.6, -8), (-1.6, -4.4), (14.6, -4.0), (24, -8))]
    # eixos estruturais e cotas
    t.camada('eixos'); e = -.38
    for i, x in enumerate(XS): t.linha([(x, D + 1, e), (x, 31.2, e)], 'anil', 0); eixo_balao(t, x, 32.2, e, str(i + 1))
    for i, y in enumerate(YS): t.linha([(W + 1, y, e), (63.0, y, e)], 'anil', 0); eixo_balao(t, 64, y, e, 'ABCD'[i])
    yy = 30.2; t.linha([(XS[0] - .8, yy, e), (XS[-1] + .8, yy, e)], 'anil', 0); [t.linha([(x - .35, yy - .35, e), (x + .35, yy + .35, e)], 'anil', 1) for x in XS]
    return t
def _carro_x(m, x, y, z, c):
    m.cx(x, y, z + .28, 4.2, 1.75, .5, c); m.cx(x + 1.0, y + .12, z + .78, 2.1, 1.51, .48, 'vidro3'); m.cx(x + 1.2, y + .18, z + 1.26, 1.7, 1.39, .05, c)
    for xx in (.75, 3.4):
        for yy in (y - .02, y + 1.57): m.cil((x + xx, yy, z + .32), (x + xx, yy + .2, z + .32), .32, 'preto', n=14)

# ------------------------------------------------------------------ fluxos ilustrativos (grupo, tipo, pontos)
def fluxos():
    z = .16; N = [(NX0 + 5.1, 8.2), (NX0 + 5.1, 10.9)]
    return [
        ('terreo', 'pacientes', [(9.5, -12, -.3), (9.5, -1, .1), (9.5, 6.4, z), (11, 8.2, z), (24.8, 8.2, z), (24.8, 5, z)]),
        ('terreo', 'pacientes', [(11, 8.2, z), (3.2, 8.2, z), (3.2, 6.6, z)]),
        ('terreo', 'emergencia', [(45, -1.5, z), (45, 6, z), (42, 8.2, z), (N[0][0], 8.2, z), (N[1][0], N[1][1], z)]),
        ('terreo', 'materiais', [(47.4, 13.5, z), (30, 13.5, z), (3, 13.5, z), (3, 16, z)]),
        ('cirurgico', 'emergencia', [(N[1][0], N[1][1], z), (N[0][0], 8.2, z), (3.6, 8.2, z), (3.6, 6.2, z)]),
        ('cirurgico', 'equipe', [(16.4, 5.4, z), (16.4, 8.2, z), (1.2, 8.2, z), (1.2, 13.4, z), (46.6, 13.4, z)]),
        *[('cirurgico', 'equipe', [(i * 8 + 3.8, 13.4, z), (i * 8 + 3.8, 16.2, z)]) for i in range(6)],
        ('cirurgico', 'materiais', [(33.6, 4.4, z), (33.6, 8.2, z), (47, 8.2, z), (47, 13.0, z), (30, 13.0, z)]),
        ('internacao', 'pacientes', [(N[1][0], N[1][1], z), (N[0][0], 8.2, z), (1.2, 8.2, z)]), ('internacao', 'pacientes', [(N[0][0], 8.2, z), (46.8, 8.2, z)]),
        *[('internacao', 'pacientes', [(i * 6 + 1.1, 8.2, z), (i * 6 + 1.1, 3.0, z)]) for i in range(8)],
        ('internacao', 'equipe', [(16, 11.2, z), (16, 13.4, z), (1.2, 13.4, z)]), ('internacao', 'equipe', [(16, 13.4, z), (46.8, 13.4, z)]),
        *[('internacao', 'equipe', [(i * 6 + 1.1, 13.4, z), (i * 6 + 1.1, 17.4, z)]) for i in range(8)],
    ]

def hospital_site():
    return [('terreno', terreno(), 0), ('fundacao', estrutura_fundacao(), 0), ('terreo', terreo(), 0), ('sistemas_1', sistemas('sistemas_1'), 0), ('cirurgico', cirurgico(), PE), ('sistemas_2', sistemas('sistemas_2', 6, True), PE),
            ('internacao', internacao(), 2 * PE), ('sistemas_3', sistemas('sistemas_3'), 2 * PE), ('cobertura', cobertura(), 3 * PE), ('fachada_frente', fachada_frente(), 0), ('fachada_fundos', fachada_fundos(), 0),
            ('fachada_esq', fachada_lateral('esq'), 0), ('fachada_dir', fachada_lateral('dir'), 0), ('marquises', marquises(), 0)]
