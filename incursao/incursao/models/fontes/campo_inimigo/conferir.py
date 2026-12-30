"""Confere as plantas dos acampamentos no papel: o que se sobrepõe, o que tapa um caminho, ronda ou objetivo dentro de
parede. Desenha cada uma em <saída>.jpg. Uso, na pasta do jogo: python models/fontes/campo_inimigo/conferir.py [saída]"""
import re, json, sys, glob, math, os
import numpy as np
from PIL import Image, ImageDraw
INFO = json.load(open('models/campo/objetos.json', encoding='utf8'))
W = open('scripts/world.gd', encoding='utf8').read()
CAIXA = {m[0]: tuple(map(float, m[1:])) for m in re.findall(r'"(\w+)": Vector3\(([\d.]+), ([\d.]+), ([\d.]+)\)', W)}
CAIXA |= {'gerador': (2.4, 1.5, 1.3), 'mesa_radio': (1.5, 1.2, .95), 'pneus': (1.4, 1, 1.4), 'kit_expedicao': (1.6, .6, 1.2)}
VIAS = [((0, 22), (0, 3)), ((-21, 0), (-17.6, 0)), ((12, -5), (21, -11.7))]  # rastros que entram no acampamento

def ler(f):
    t = open(f, encoding='utf8').read(); t = re.sub(r'(?m)#.*$', '', t[t.index('{'):]); t = t.replace('Vector2(', '(').replace('true', 'True').replace('false', 'False')
    return eval(t)

def quinas(cx, cz, sx, sz, yaw):
    c, s = math.cos(yaw), math.sin(yaw)
    return [(cx + x * c + z * s, cz - x * s + z * c) for x, z in ((-sx, -sz), (sx, -sz), (sx, sz), (-sx, sz))]

def formas(o, folga=0):
    id, x, z, yaw = o[:4]; c, s = math.cos(yaw), math.sin(yaw); out = []
    if id in INFO:
        for t, tam, pos, _ in INFO[id]['caixas']:
            if t == 'tiro' or pos[1] - tam[1] / 2 > 1.9: continue
            out.append(quinas(x + pos[0] * c + pos[2] * s, z - pos[0] * s + pos[2] * c, tam[0] / 2 + folga, tam[2] / 2 + folga, yaw))
    elif id in CAIXA: out.append(quinas(x, z, CAIXA[id][0] / 2 + folga, CAIXA[id][2] / 2 + folga, yaw))
    return out

def corta(a, b):
    for p in (a, b):
        for i in range(4):
            e = (p[(i + 1) % 4][0] - p[i][0], p[(i + 1) % 4][1] - p[i][1]); n = (-e[1], e[0])
            A = [q[0] * n[0] + q[1] * n[1] for q in a]; B = [q[0] * n[0] + q[1] * n[1] for q in b]
            if max(A) <= min(B) + 1e-6 or max(B) <= min(A) + 1e-6: return False
    return True

def dentro(p, a): return corta(a, quinas(p[0], p[1], .01, .01, 0))

ruim = 0; folhas = []
for f in sorted(glob.glob('temas/comum/acampamentos/*.gd')):
    nome = os.path.basename(f)[:-3]
    if nome == 'comando': continue
    A = ler(f); obj = [list(o) for o in A['objetos']] + [list(o) for o in A.get('alvos', [])] + [g[:4] for g in A.get('gaiolas', [])]
    obj += [['caixa', *c] for c in A.get('crates', [])] + [['sacos', *c] for c in A.get('sandbags', [])]
    CAIXA.setdefault('caixa', (1.08, 1.1, 1.08)); CAIXA.setdefault('sacos', (3.9, 1, .8))
    F = [formas(o) for o in obj]; erros = []
    livres = ('rede_camuflada',)  # cobertura: o que está debaixo dela é de propósito
    for i in range(len(obj)):
        for j in range(i):
            par = {obj[i][0], obj[j][0]}
            if any(corta(a, b) for a in F[i] for b in F[j]) and not (par & {'mesa_radio', 'bancada_lab'} and par & {'barraco_tabua', 'tenda_lab'}): erros.append(f'{obj[i][0]} sobre {obj[j][0]} em {obj[i][1:3]}')
        if math.hypot(*obj[i][1:3]) > 21.4: erros.append(f'{obj[i][0]} fora da clareira')
        for v in VIAS:
            for k in np.linspace(0, 1, 40):
                p = (v[0][0] + (v[1][0] - v[0][0]) * k, v[0][1] + (v[1][1] - v[0][1]) * k)
                if any(dentro(p, a) for a in formas(obj[i], 1.0)): erros.append(f'{obj[i][0]} {obj[i][1:3]} no caminho {tuple(round(float(q), 1) for q in p)}'); break
    pontos = [('ronda', p) for g in A['guards'] for p in g] + [('chefe', p) for p in A['boss_walk']] + [('munição', p) for p in A['ammo']]
    for n, p in pontos + [('dados', A['data'])]:
        for o in obj:
            if any(dentro(p, a) for a in formas(o, .35 if n == 'dados' else .62)): erros.append(f'{n} {p} dentro de {o[0]}')
    cheios = [('combustível', p, 1.05) for p in A['depots']] + [('amostra', s[:2], .75) for s in A['samples']] + [('fogueira', A['fire'], .9)] + [('munição', p, .5) for p in A['ammo']]
    for i, (n, p, r) in enumerate(cheios):
        for o in obj:
            if any(corta(quinas(p[0], p[1], r, r, 0), a) for a in formas(o)): erros.append(f'{n} {p} sobre {o[0]}')
        for m, q, s in cheios[:i]:
            if math.dist(p, q) < r + s: erros.append(f'{n} {p} sobre {m} {q}')
        if n == 'combustível' and any(math.dist((v[0][0] + (v[1][0] - v[0][0]) * k, v[0][1] + (v[1][1] - v[0][1]) * k), p) < 1.9 for v in VIAS for k in np.linspace(0, 1, 40)): erros.append(f'{n} {p} no caminho')
    for e in dict.fromkeys(erros): print(f'{nome:14s} {e}')
    ruim += len(set(erros))
    K = 16; im = Image.new('RGB', (48 * K, 48 * K), (74, 66, 44)); d = ImageDraw.Draw(im); P = lambda p: ((p[0] + 24) * K, (p[1] + 24) * K)
    for v in VIAS: d.line([P(v[0]), P(v[1])], fill=(120, 105, 70), width=2 * K)
    for o, fs in zip(obj, F):
        for a in fs: d.polygon([P(q) for q in a], fill=(150, 140, 110), outline=(20, 20, 20))
        d.text(P(o[1:3]), o[0], fill=(255, 255, 255), anchor='mm')
    for n, p in pontos: x, y = P(p); d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(220, 60, 40))
    for n, p, r in cheios: x, y = P(p); d.ellipse([x - r * K, y - r * K, x + r * K, y + r * K], outline=(255, 170, 40)); d.text((x, y), n[:4], fill=(255, 200, 90), anchor='mm')
    x, y = P(A['data']); d.rectangle([x - 5, y - 5, x + 5, y + 5], fill=(60, 160, 255)); d.text((8, 8), nome, fill=(255, 255, 0)); folhas.append(im)
print('problemas:', ruim)
if len(sys.argv) > 1:
    n = 4; S = Image.new('RGB', (n * 768, -(-len(folhas) // n) * 768))
    for i, im in enumerate(folhas): S.paste(im, (i % n * 768, i // n * 768))
    S.save(sys.argv[1] + '.jpg', quality=85)
