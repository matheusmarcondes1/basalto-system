"""Gera os modelos do site em ../modelos/*.json (milímetros inteiros, peças por grupo de explosão).
Uso: python3 exportar.py"""
import json, math, os
from modelo import Modelo
import cenas, hospital
from cenas import paredes, bancada, equip, ahu, pav_base, painel_el
from hospital import armarios, malha_piso, arco_porta, P, V, chiller, sanitario

AQUI = os.path.dirname(os.path.abspath(__file__)); SAIDA = os.path.join(AQUI, '..', 'modelos')
MATS = ['branco', 'parede', 'gesso', 'concreto', 'concreto2', 'piso', 'piso2', 'solo', 'solo2', 'asfalto', 'madeira', 'caixa', 'aco', 'aco2', 'inox', 'marinho', 'preto', 'azul', 'anil', 'ciano',
        'quente', 'cobre', 'verde', 'folha', 'folha3', 'tronco', 'pele', 'luz', 'noite', 'rejunte', 'vidro', 'vidro3']
ALIAS = dict(grama='folha3', papel='piso', terra='caixa', folha2='folha', telhado='gesso', vidro2='vidro', vidrofrio='vidro', luzazul='azul', luzciano='ciano', luzquente='quente', luzbranca='luz')
mm = lambda v: int(round(v * 1000))
def mat(n): n = ALIAS.get(n, n); return MATS.index(n)

def exportar(nome, blocos, fluxos=()):
    """blocos: [(grupo, Modelo ou lista de peças, z)]"""
    G, cx, cil, esf, lin, pol = [], [], [], [], [], []
    for g, m, z in blocos:
        if g not in G: G.append(g)
        i = G.index(g)
        for q in (m.p if isinstance(m, Modelo) else m):
            k = q['k']; M = mat(q['m'])
            if k == 'b': o, d = q['o'], q['d']; cx += [i, M, mm(o[0]), mm(o[1]), mm(o[2] + z), max(1, mm(d[0])), max(1, mm(d[1])), max(1, mm(d[2]))]
            elif k == 'c': a, b = q['a'], q['b']; cil += [i, M, mm(a[0]), mm(a[1]), mm(a[2] + z), mm(b[0]), mm(b[1]), mm(b[2] + z), mm(q['r']), mm(q['r2'])]
            elif k == 's': c = q['c']; esf += [i, M, mm(c[0]), mm(c[1]), mm(c[2] + z), mm(q['r']), mm(q['r'] * q['ach'])]
            elif k == 't':      # anel: seis voltas de linha
                c = q['c']
                for r in (q['R'] - q['r'], q['R'] + q['r']):
                    pts = [(math.cos(6.28319 * t / 28) * r, math.sin(6.28319 * t / 28) * r) for t in range(29)]
                    P3 = [(c[0], c[1] + u, c[2] + v) if q['eixo'] == 'x' else (c[0] + u, c[1], c[2] + v) if q['eixo'] == 'y' else (c[0] + u, c[1] + v, c[2]) for u, v in pts]; lin.append([i, mat('azul'), 1] + [mm(e) for p in P3 for e in (p[0], p[1], p[2] + z)])
            elif k == 'l': lin.append([i, M, q['w']] + [mm(e) for p in q['p'] for e in (p[0], p[1], p[2] + z)])
            elif k == 'p': pol.append([i, M] + [mm(e) for p in q['p'] for e in (p[0], p[1], p[2] + z)])
    zg = {g: z for g, _, z in blocos}
    flx = [[G.index(g), t] + [mm(e) for p in pts for e in (p[0], p[1], p[2] + zg[g])] for g, t, pts in fluxos]
    with open(os.path.join(SAIDA, nome + '.json'), 'w') as f: json.dump(dict(grupos=G, mats=MATS, cx=cx, cil=cil, esf=esf, lin=lin, pol=pol, flx=flx), f, separators=(',', ':'))
    print('%-14s %5d caixas %4d cilindros %4d linhas %7d bytes' % (nome, len(cx) // 8, len(cil) // 10, len(lin), os.path.getsize(os.path.join(SAIDA, nome + '.json'))), G)

def separar(m, mapa, z=0, padrao=None):
    """divide um Modelo em grupos de explosão pela camada de cada peça"""
    B = {}
    for q in m.p: B.setdefault(mapa.get(q['l'], padrao or q['l']), []).append(q)
    ordem = []
    for v in list(mapa.values()) + list(B): ordem.append(v) if v in B and v not in ordem else None
    return [(g, B[g], z) for g in ordem]

def forro(W, D, h, salas):
    """placas de forro, luminárias e difusores"""
    f = Modelo('forro'); f.camada('forro').cx(0, 0, h, W, D, .05, 'vidro')
    for i in range(1, int(W / 1.25)): f.linha([(i * 1.25, 0, h + .055), (i * 1.25, D, h + .055)], 'anil', 0)
    for i in range(1, int(D / 1.25)): f.linha([(0, i * 1.25, h + .055), (W, i * 1.25, h + .055)], 'anil', 0)
    for x, y in salas: f.cx(x - .6, y - .3, h - .03, 1.2, .6, .12, 'luz'); f.cx(x + 1.0, y - .3, h - .03, .6, .6, .2, 'ciano')
    return f
def rede(W, D, h, salas, tronco, exaustao=()):
    """dutos com ramais até cada sala, água, gases e eletrocalha"""
    s = Modelo('sistemas'); s.camada('ar').duto([(.8, tronco, h), (W - .8, tronco, h)], .7, .4)
    for x, y in salas: s.duto([(x + 1.3, tronco, h), (x + 1.3, y, h)], .35, .28); s.cx(x + 1.05, y - .25, h - .45, .5, .5, .3, 'ciano')
    for k, c in enumerate(('azul', 'azul', 'cobre', 'verde')): s.tubo([(.6, tronco + .75 + k * .22, h - .1), (W - .6, tronco + .75 + k * .22, h - .1)], .055, c)
    s.cx(.6, tronco - .95, h - .15, W - 1.2, .32, .05, 'aco2'); [s.cil((.6, tronco - .9 + k * .09, h - .07), (W - .6, tronco - .9 + k * .09, h - .07), .025, 'quente', n=8) for k in range(3)]
    for x, y in exaustao: s.cil((x, y, h - .9), (x, y, h + 1.3), .18, 'quente'); s.cil((x, y, h + 1.3), (x, y, h + 1.6), .3, 'aco')
    return s
def laje_tecnica(W, D, h, maquinas=2):
    c = Modelo('cobertura'); c.camada('cobertura').cx(-.4, -.4, h, W + .8, D + .8, .3, 'branco')
    for a in ((-.4, -.4, W + .8, .18), (-.4, D + .22, W + .8, .18), (-.4, -.22, .18, D + .44), (W + .22, -.22, .18, D + .44)): c.cx(a[0], a[1], h + .3, a[2], a[3], .55, 'branco')
    malha_piso(c, 0, 0, W, D, 1.6, h + .305)
    chiller(c, 1.4, D - 3.4, h + .3); [ahu(c, 7.4 + i * 5.6, D - 3.0, h + .3, 4.2) for i in range(maquinas)]
    for i in range(max(3, int((W - 4) / 2.2))): c.cx(1.6 + i * 2.15, 1.4, h + .5, 1.95, 2.6, .06, 'marinho'); [c.linha([(1.6 + i * 2.15 + k * .65, 1.4, h + .57), (1.6 + i * 2.15 + k * .65, 4.0, h + .57)], 'ciano', 0) for k in (1, 2)]
    return c

def laboratorio():
    """laboratório com antecâmara, contenção e lavagem"""
    W, D, z, h = 18, 12, .04, 2.6; a = Modelo('piso'); pav_base(a, W, D, 'piso2'); malha_piso(a, 0, 0, W, D, 1.2)
    b = Modelo('paredes'); b.camada('paredes'); paredes(b, [
        (0, D, W, D, [(1.4 + i * 3.4, 2.4, .95, 1.3, 'vidro') for i in range(5)]), (0, 0, 0, D, [(4.4, 1.6, 0, 2.1, 'vidro')]), (5, 0, 5, D, [P(4.8, 1.0), V(8, 2.6, .95, 1.2)]),
        (2.6, 4.2, 2.6, 7.0, [P(.9)]), (0, 4.2, 5, 4.2, [P(3.4)]), (0, 7.0, 5, 7.0, [P(.8)]), (5, 4.6, W, 4.6, [P(1.0), V(3, 3, .95, 1.2), P(7.6), V(9.4, 2.6, .95, 1.2)]), (11.6, 0, 11.6, 4.6), (12.4, 4.6, 12.4, D, [P(.8), V(3, 2.6, .95, 1.2)])], h)
    m = Modelo('equipamentos'); m.camada('mobiliario'); bancada(m, 5.4, 11.2, z, 6.6, .7); bancada(m, 6.6, 8.7, z, 4.4, 1.3); bancada(m, 12.8, 11.2, z, 4.9, .7); bancada(m, 14, 8.2, z, 2.8, 1.2); bancada(m, 5.4, .3, z, 5.8, .7); bancada(m, 12, .3, z, 5.6, .7)
    for i, t in enumerate(('micro', 'centri', 'pc', 'anali', 'frascos')): equip(m, 5.7 + i * 1.25, 11.35, z + .9, t); equip(m, 6.8 + i * .82, 8.85, z + .9, ('anali', 'micro', 'balanca', 'pc', 'frascos')[i])
    for i, t in enumerate(('estufa', 'pc', 'micro', 'frascos')): equip(m, 13.1 + i * 1.15, 11.35, z + .9, t)
    for x, y in ((14.1, 8.3), (15.5, 8.3), (12.7, 5.0), (15.2, 5.0)): m.cx(x, y, z + (.9 if y > 6 else 0), 1.25, .85, (1.05 if y > 6 else .8), 'branco'); m.cx(x + .06, y - .03, z + (1.05 if y > 6 else .85), 1.13, .03, .5, 'azul'); (y < 6) and m.cx(x, y, z + .8, 1.25, .85, 1.2, 'branco')
    for i in range(3): m.cx(6 + i * 1.3, 2.9, z, 1.1, .9, 1.9, 'inox'); m.cx(6.1 + i * 1.3, 2.87, z + .5, .9, .03, 1.1, 'azul')
    armarios(m, .3, 11.3, z, 9); armarios(m, .3, .3, z, 9); m.cx(1, 2.2, z, 3, .4, .45, 'branco'); sanitario(m, .2, 7.2, z); m.mesa(13, 2.4, z, 2.6, 1.0, 'branco'); m.cadeira(13.6, 3.5, z); m.cadeira(14.6, 3.5, z)
    for x, y in ((7.4, 10.4), (10, 8.1), (14.6, 7.4), (3.6, 5.4), (8, 2.2)): m.pessoa(x, y, z)
    s = [(7.4, 10), (14.2, 10), (7.8, 6.2), (14.4, 6.2), (7.6, 2.2), (14, 2.2), (1.6, 9.4), (1.6, 2)]
    return [('piso', a, 0), ('equipamentos', m, 0), ('paredes', b, 0), ('forro', forro(W, D, 2.8, s), 0), ('sistemas', rede(W, D, 3.5, s, 7.9, [(14.7, 8.7), (16.1, 8.7)]), 0), ('cobertura', laje_tecnica(W, D, 4.4), 0)]

def tudo():
    os.makedirs(SAIDA, exist_ok=True); C = cenas
    exportar('hospital', hospital.hospital_site(), hospital.fluxos()); exportar('laboratorio', laboratorio())
    m = C.clinica()[0][1]; s = [(1.6, 12), (5.6, 12), (9.6, 12), (14.6, 12), (18.8, 12), (3, 2.6), (13.6, 2.4), (18.6, 2.4)]; malha_piso(m, 0, 0, 22, 14, 1.2, .056)
    for q in m.p[-40:]:
        if q['k'] == 'l': q['l'] = 'piso'
    for x, y, w, sy in ((2.6, 9.4, .9, 1), (6.4, 9.4, .9, 1), (10.2, 9.4, .9, 1), (5.6, 5.8, 1.2, -1), (14.2, 5.8, 1, -1), (19.2, 5.8, 1.1, -1)): m.camada('piso'); arco_porta(m, x, y, w, sy=sy)
    exportar('clinica', separar(m, dict(laje='piso', piso='piso', mobiliario='equipamentos', equipamentos='equipamentos', laboratorio='equipamentos', pessoas='equipamentos', paredes='paredes', portas='paredes')) + [('forro', forro(22, 14, 2.75, s), 0), ('sistemas', rede(22, 14, 3.4, s, 7.4), 0), ('cobertura', laje_tecnica(22, 14, 4.3), 0)])
    m = C.farmacia()[0][1]; s = [(10.6, 10), (15.8, 10), (3, 2.2), (3, 6), (10.4, 6), (15.4, 6), (1.6, 10), (13.6, 2.4)]; m.camada('piso'); malha_piso(m, 0, 0, 19, 12, 1.2, .056)
    exportar('farmacia', separar(m, dict(laje='piso', piso='piso', mobiliario='equipamentos', laboratorio='equipamentos', pessoas='equipamentos', paredes='paredes', portas='paredes')) + [('forro', forro(19, 12, 2.6, s), 0), ('sistemas', rede(19, 12, 3.3, s, 6.0, [(10.9, 9.5), (15.9, 9.5)]), 0), ('cobertura', laje_tecnica(19, 12, 4.2), 0)])
    b = dict((n, m) for n, m, _ in C.logistica())
    exportar('logistica', [('patio', b['patio'], 0), ('patio', b['veiculos'], 0)] + separar(b['galpao'], dict(fundacao='piso', piso='piso', docas='docas', armazenagem='armazenagem', operacao='piso', pessoas='piso', sala_controlada='sala', estrutura='estrutura', vedacao='vedacao')) + separar(b['cobertura'], dict(estrutura_cobertura='trelicas', cobertura='telhas'), 10.05))
    b = dict((n, m) for n, m, _ in C.industria())
    exportar('industria', [('base', b['base'], 0)] + separar(b['processo'], dict(processo='processo', expedicao='processo', pessoas='processo', apoio='processo', divisorias='divisorias', portas='divisorias')) + [('vedacao', b['vedacao'], 0), ('estrutura', b['estrutura'], 0), ('utilidades', b['utilidades'], 5.4), ('cobertura', b['cobertura'], 7.2)])
    b = dict((n, m) for n, m, _ in C.institucional())
    sup = ('interior2',); ed = b['edificio'].p; alto = lambda q: (q['o'][2] if q['k'] == 'b' else q['a'][2]) >= 4.1
    exportar('publico', [('entorno', b['entorno'], 0), ('terreo', [q for q in ed if not alto(q)], 0), ('superior', [q for q in ed if alto(q)], 0), ('fachada', b['fachada'], 0), ('cobertura', b['cobertura'], 0)])
    zs = dict(fundacao=0, piso=0, estrutura=.45, paredes=-.05, forro=3.45, cobertura=4.75); d = []
    for n, m, _ in C.detalhe(): d += separar(m, dict(solo='fundacao', fundacao='fundacao'), zs[n], None if n in ('paredes', 'cobertura') else n)
    exportar('detalhe', d)
if __name__ == '__main__': tudo()
