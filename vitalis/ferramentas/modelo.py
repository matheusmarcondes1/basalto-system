"""Vitalis: biblioteca de modelagem paramétrica (extraída do acervo, sem a parte do Blender).
Um modelo é uma lista de peças (caixa, cilindro, esfera, anel, linha, polígono) por camada.
Unidade: metro. X = largura, Y = profundidade, Z = altura."""
import math, random


class Modelo:
    def __init__(s, nome, seed=7):
        s.nome, s.p, s.camadas, s.portas = nome, [], [], []
        s.c = 'base'; s.R = random.Random(seed)

    def camada(s, n):
        s.c = n
        if n not in s.camadas: s.camadas.append(n)
        return s

    # -- primitivas
    def cx(s, x, y, z, dx, dy, dz, m='branco', ch=None):
        if dx < 0: x, dx = x + dx, -dx
        if dy < 0: y, dy = y + dy, -dy
        s.p.append(dict(k='b', l=s.c, m=m, o=(x, y, z), d=(dx, dy, dz), ch=ch)); return s

    def cil(s, a, b, r, m='aco', r2=None, n=24):
        s.p.append(dict(k='c', l=s.c, m=m, a=tuple(a), b=tuple(b), r=r, r2=r if r2 is None else r2, n=n)); return s

    def esf(s, c, r, m='folha', ach=1.0):
        s.p.append(dict(k='s', l=s.c, m=m, c=tuple(c), r=r, ach=ach)); return s

    def anel(s, c, R, r, m='branco', eixo='y'):
        if r > .3 and eixo == 'x':   # pórtico de imagem: corpo cilíndrico com abertura
            x, y, z = c; s.cil((x - .36, y, z), (x + .36, y, z), R + r * .9, m, n=40); s.cil((x + .36, y, z), (x + .375, y, z), .42, 'preto', n=32); s.cil((x - .375, y, z), (x - .36, y, z), .42, 'preto', n=32); return s.cx(x - .4, y - .8, 0, .8, 1.6, .2, 'gesso')
        s.p.append(dict(k='t', l=s.c, m=m, c=tuple(c), R=R, r=r, eixo=eixo)); return s

    # -- compostas
    def tubo(s, pts, r, m='azul'):
        for a, b in zip(pts, pts[1:]): s.cil(a, b, r, m, n=14)
        for q in pts[1:-1]: s.esf(q, r * 1.02, m)
        return s

    def duto(s, pts, w, h, m='ciano'):
        """duto retangular; pts no eixo, trechos ortogonais em planta"""
        for (x1, y1, z1), (x2, y2, z2) in zip(pts, pts[1:]):
            if abs(z2 - z1) > 1e-6:
                s.cx(x1 - w / 2, y1 - w / 2, min(z1, z2) - h / 2, w, w, abs(z2 - z1) + h, m)
            elif abs(x2 - x1) > abs(y2 - y1):
                s.cx(min(x1, x2) - w / 2, y1 - w / 2, z1 - h / 2, abs(x2 - x1) + w, w, h, m)
            else:
                s.cx(x1 - w / 2, min(y1, y2) - w / 2, z1 - h / 2, w, abs(y2 - y1) + w, h, m)
        return s

    def parede(s, x1, y1, x2, y2, z, h, m='parede', e=.15, vaos=(), folha=True):
        """parede reta com vãos: (dist_inicio, largura, peitoril, altura, material|None)"""
        hor = abs(x2 - x1) >= abs(y2 - y1)
        if hor and x2 < x1: x1, x2 = x2, x1
        if not hor and y2 < y1: y1, y2 = y2, y1
        L = (x2 - x1) if hor else (y2 - y1)
        def seg(a, b, z0, hh, mm, ee=e):
            if b - a < .01 or hh < .01: return
            if hor: s.cx(x1 + a, y1 - ee / 2, z0, b - a, ee, hh, mm)
            else:   s.cx(x1 - ee / 2, y1 + a, z0, ee, b - a, hh, mm)
        pos = 0; ee_ = e / 2
        for (d, w, pz, vh, mm) in sorted(vaos, key=lambda t: t[0]):
            if mm is None and pz == 0 and w <= 1.7 and folha:
                ant = s.c; s.camada('portas'); f = [(d + .04, w - .06)] if w <= 1.1 else [(d + .04, w / 2 - .05), (d + w - .08, w / 2 - .05)]; H = min(vh, h) - .02
                for i, (dd, ww) in enumerate(f):
                    if hor: s.cx(x1 + dd, y1 + ee_, z, .04, ww, H, 'inox')
                    else: s.cx(x1 + ee_, y1 + dd, z, ww, .04, H, 'inox')
                    s.portas.append((s.c, (x1 + dd, y1 + ee_) if hor else (x1 + ee_, y1 + dd), ww, hor, -1 if i else 1, z))
                s.c = ant
            seg(pos, d, z, h, m); seg(d, d + w, z, pz, m); seg(d, d + w, z + pz + vh, h - pz - vh, m)
            if mm: seg(d + .03, d + w - .03, z + pz + .02, vh - .04, mm, .05)
            pos = d + w
        seg(pos, L, z, h, m); return s

    def arvore(s, x, y, z=0, h=5):
        R = s.R; t = h * .38
        s.cil((x, y, z), (x, y, z + t), h * .022, 'tronco', n=8)
        m = R.choice(['folha', 'folha2'])
        s.esf((x, y, z + h * .66), h * .27, m, 1.12)
        for _ in range(3):
            a = R.uniform(0, 6.28); q = h * .15
            s.esf((x + q * math.cos(a), y + q * math.sin(a), z + h * R.uniform(.5, .72)), h * R.uniform(.15, .2), m)
        return s

    def pessoa(s, x, y, z=0, m='pele'):
        ant = s.c; s.camada('pessoas'); s.cil((x, y, z), (x, y, z + 1.38), .17, m, .2, 12); s.esf((x, y, z + 1.58), .14, m); s.c = ant; return s

    def leito(s, x, y, z, rot=0, m='ciano'):
        L, W = 2.05, .95
        def b(u, v, w, du, dv, dw, mm):
            if rot == 0: s.cx(x + u, y + v, z + w, du, dv, dw, mm)
            elif rot == 1: s.cx(x + v, y + u, z + w, dv, du, dw, mm)
            elif rot == 2: s.cx(x - u - du, y + v, z + w, du, dv, dw, mm)
            else: s.cx(x + v, y - u - du, z + w, dv, du, dw, mm)
        b(0, 0, .25, L, W, .14, 'aco'); b(.03, .03, .39, L - .06, W - .06, .16, 'branco')
        b(.75, .02, .5, L - .8, W - .04, .07, m); b(.1, .2, .55, .4, W - .4, .1, 'parede')
        b(-.06, 0, .25, .06, W, .75, 'gesso'); b(L, 0, .25, .05, W, .55, 'gesso')
        for u in (.12, L - .2):
            for v in (.08, W - .16): b(u, v, 0, .08, .08, .25, 'aco2')
        return s

    def mesa(s, x, y, z, dx, dy, m='madeira', h=.76, mon=True):
        s.cx(x, y, z + h - .04, dx, dy, .04, m)
        if mon and dx > 1.2:
            s.cx(x + dx * .3, y + dy * .3, z + h, .3, .18, .02, 'preto'); s.cx(x + dx * .3 + .12, y + dy * .3 + .06, z + h + .02, .06, .05, .12, 'preto'); s.cx(x + dx * .3 - .12, y + dy * .3 + .05, z + h + .12, .54, .05, .34, 'preto'); s.cx(x + dx * .3 - .06, y + dy * .68, z + h, .42, .15, .02, 'gesso')
        s.cx(x + .04, y + .04, z, .04, dy - .08, h - .04, 'gesso'); s.cx(x + dx - .08, y + .04, z, .04, dy - .08, h - .04, 'gesso')
        return s

    def cadeira(s, x, y, z, m='azul'):
        s.cx(x, y, z + .4, .48, .48, .08, m); s.cx(x, y + .42, z + .48, .48, .07, .42, m)
        s.cil((x + .24, y + .24, z), (x + .24, y + .24, z + .4), .03, 'aco2', n=8); return s

    def caminhao(s, x, y, z=0, m='branco', cab='azul', L=8.5, d=1):
        """d=1: cabine em y crescente; carroceria encosta em y"""
        W, H = 2.5, 2.7
        s.cx(x, y, z + 1.0, W, L * d, H, m, .06); s.cx(x + .25, y + (L + .1) * d, z + .7, W - .5, .3 * d, .5, 'aco2')
        s.cx(x + .05, y + (L + .35) * d, z + .55, W - .1, 2.0 * d, 2.35, cab, .12)
        s.cx(x + .2, y + (L + 1.62) * d, z + 1.75, W - .4, .75 * d, .85, 'preto', .05)
        s.cx(x + .4, y + (L - .05) * d, z + 3.0, W - .8, .65 * d, .6, 'gesso')
        s.cx(x + .2, y, z + .72, W - .4, L * d, .26, 'aco2')
        for yy in (1.2, 2.3, L + 1.3):
            for xx in (x - .02, x + W - .3): s.cil((xx, y + yy * d, z + .5), (xx + .32, y + yy * d, z + .5), .5, 'preto', n=20)
        return s

    def porta_palete(s, x, y, z, n=5, niveis=4, prof=1.1, vao=2.7, alt=1.75, eixo='x', cheio=.9, m='azul'):
        R = s.R
        def b(u, v, w, du, dv, dw, mm):
            if eixo == 'x': s.cx(x + u, y + v, z + w, du, dv, dw, mm)
            else: s.cx(x + v, y + u, z + w, dv, du, dw, mm)
        H = niveis * alt
        for i in range(n + 1):
            for v in (0, prof - .1): b(i * vao, v, 0, .1, .1, H + .2, m)
        for k in range(niveis):
            zz = k * alt + (.12 if k == 0 else 0)
            if k:
                for v in (0, prof - .06): b(.1, v, zz - .12, n * vao - .1, .06, .12, 'quente')
            for i in range(n):
                for j in range(2):
                    if R.random() > cheio: continue
                    u = i * vao + .2 + j * 1.24; hh = R.choice([1.0, 1.2, 1.35])
                    b(u, .02, zz, 1.1, prof - .04, .12, 'madeira')
                    b(u + .03, .05, zz + .12, 1.04, prof - .1, hh, R.choice(['caixa', 'caixa', 'branco', 'gesso', 'piso2']))
        return s

    # -- só traço e planos (acrescentados para o site)
    def linha(s, pts, m='noite', peso=1):
        """polilinha no espaço; peso 0 = fina, 1 = aresta, 2 = contorno"""
        s.p.append(dict(k='l', l=s.c, m=m, p=[tuple(q) for q in pts], w=peso)); return s

    def poli(s, pts, m='azul'):
        """polígono convexo plano, preenchido"""
        s.p.append(dict(k='p', l=s.c, m=m, p=[tuple(q) for q in pts])); return s

    def circ(s, c, r, m='noite', peso=1, a0=0, a1=360, n=32):
        x, y, z = c
        return s.linha([(x + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)), z) for i in range(n + 1)], m, peso)
