"""Árvores, favelas, pontos de ônibus e bancas nos lugares de verdade.
Uso: PYTHONUTF8=1 python scripts/prepara_epoca.py   -> src/city/epoca.json   (depois de prepara_predios.py)
Fontes: OpenStreetMap (ODbL), edificações da Prefeitura do Rio (DATA.RIO, CC BY 4.0), árvores e comunidades da Prefeitura de Niterói (SIGeo).
As ruas do jogo são mais largas que as de verdade: a árvore que ficou no asfalto vai para a calçada mais perto."""
import base64, collections, json, math, pathlib, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import cKDTree
from shapely import STRtree
from shapely.geometry import Point, Polygon
from baixa_mapa import CEL, KX, KZ, LAT, LON, PARTES, RAIZ, TNX, TNZ, TX0, TZ0
xz = lambda lon, lat: ((lon - LON) * KX, -(lat - LAT) * KZ)
def le(n):
    r = {}
    for p in PARTES:
        f = RAIZ / p / f'{n}.json'
        if f.exists():
            for e in json.load(open(f, encoding='utf8'))['elements']: r.setdefault((e['type'], e['id']), e)
    return list(r.values())
pref = lambda n: json.load(open(RAIZ / 'prefeituras' / f'{n}.json', encoding='utf8'))
sorte = lambda i, k=0: ((i * 7919 + k * 104729) % 9973) / 9973
b64 = lambda a: base64.b64encode(np.ascontiguousarray(a).tobytes()).decode()
mapa = json.load(open('src/city/niteroi.json', encoding='utf8')); feitos = json.load(open('src/city/predios.json', encoding='utf8'))['predios']; atalhos = json.load(open('src/city/atalhos.json', encoding='utf8'))
relevo = np.frombuffer(base64.b64decode(mapa['alturas']), '<i2').reshape(TNZ + 1, TNX + 1) / 20
chao = lambda x, z: relevo[min(TNZ, max(0, round((z - TZ0) / CEL))), min(TNX, max(0, round((x - TX0) / CEL)))]

# ---------------------------------------------------------------- ruas: pontos a cada 8 m, com rumo e meia largura
P, D, M, B = [], [], [], []   # posição, direção, meia largura, serve para calçada?
for t in mapa['trechos']:
    p = np.array(t['pts'])[:, :2]; d = np.gradient(p, axis=0); d /= np.hypot(*d.T)[:, None] + 1e-9; s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    for i in range(len(p)):
        if t['tipo'] == 'tunel' and min(s[i], s[-1] - s[i]) > 60: continue
        P.append(p[i]); D.append(d[i]); M.append(t['meia']); B.append(not t['alto'] and t['tipo'] in ('avenida', 'rua', 'expressa', 'serra'))
P, D, M, B = map(np.array, (P, D, M, B)); arv = cKDTree(P); arvB = cKDTree(P[B]); PB, DB, MB = P[B], D[B], M[B]
def borda(x, z, k=8):
    """Quanto falta para o asfalto mais perto (negativo: dentro dele)."""
    d, i = arv.query((x, z), k); v = np.array([x, z]) - P[i]; l = np.abs(v[:, 0] * -D[i][:, 1] + v[:, 1] * D[i][:, 0]); f = np.abs((v * D[i]).sum(1))
    return float(np.min(np.where(f < 9, l, np.hypot(l, f - 4)) - M[i]))
def calcada(x, z, fora):
    """O ponto levado para a calçada da rua mais perto: x, z, rumo da rua e lado."""
    d, i = arvB.query((x, z)); v = np.array([x, z]) - PB[i]; u = DB[i]; n = np.array([-u[1], u[0]]); l = 1 if v @ n >= 0 else -1; q = PB[i] + u * np.clip(v @ u, -4, 4) + n * l * (MB[i] + fora)
    return q[0], q[1], math.atan2(u[0], u[1]), l, d
def noAtalho(x, z, f):
    for ax, az, bx, bz in atalhos:
        e = np.array([bx - ax, bz - az]); t = np.clip(((x - ax) * e[0] + (z - az) * e[1]) / (e @ e), 0, 1)
        if math.hypot(x - ax - e[0] * t, z - az - e[1] * t) < f: return True
    return False
def poli(q):
    x, z, w, d, g, h, c = q[:7]
    if c: return Polygon([(x + c[i] / 10, z + c[i + 1] / 10) for i in range(0, len(c), 2)])
    s, k = math.sin(g), math.cos(g); return Polygon([(x + l * w * k + f * d * s, z - l * w * s + f * d * k) for l, f in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5))])
predios = [poli(q) for q in feitos]; arvP = STRtree(predios)
dentro = lambda x, z, f=.8: len(arvP.query(Point(x, z).buffer(f, quad_segs=2), predicate='intersects')) > 0

# ---------------------------------------------------------------- árvores
REDONDA, SOMBREIRO, PALMEIRA, AMARELO, ROSA, FLAMBOYANT = range(6)
PEQUENAS = ('murta', 'areca', 'jardim', 'yucca', 'espirradeira', 'resed', 'aceroleira', 'ara', 'pitang', 'goiab', 'dracena', 'hibisco')
def especie(n):
    n = n.lower()
    if any(k in n for k in ('coqueir', 'palm', 'jeriv', 'arecac', 'roystonea', 'cocos', 'syagrus', 'licuri')): return PALMEIRA
    if 'flamb' in n or 'delonix' in n: return FLAMBOYANT
    if ('ipê' in n or 'ipe ' in n or 'handroanthus' in n or 'tabebuia' in n): return AMARELO if 'amarel' in n or 'chrys' in n else ROSA if 'branco' not in n else REDONDA
    if any(k in n for k in ('amendoeira', 'terminalia', 'sibipiruna', 'mirindiba', 'monguba', 'albízia', 'albizia', 'sombreiro', 'pau ferro')): return SOMBREIRO
    return REDONDA
cand = []   # x, z, tipo, altura, vem de cadastro
for i, a in enumerate(pref('niteroi_arvores')):
    t, h, n = a['attributes'], a['attributes']['db_altura'] or 0, a['attributes']['tx_nomepop'] or ''
    if 'Supress' in (t['tx_classificacao'] or '') or h < 2.6 or (h < 4 and any(k in n.lower() for k in PEQUENAS)) or 'geometry' not in a: continue
    cand.append((*xz(a['geometry']['x'], a['geometry']['y']), especie(n), min(h, 16)))
print('Niterói', len(cand))
for e in le('arvores'):
    t = e.get('tags', {}); n = ' '.join(t.get(k, '') for k in ('species', 'genus', 'species:pt', 'taxon', 'name', 'type')) + (' palm' if t.get('leaf_type') == 'palm' else '')
    pts = [xz(e['lon'], e['lat'])] if e['type'] == 'node' else []
    if e['type'] == 'way':   # fileira: uma a cada 9 m
        g = np.array([xz(q['lon'], q['lat']) for q in e['geometry'] if q]); s = np.r_[0, np.cumsum(np.hypot(*np.diff(g, axis=0).T))]; pts = [(np.interp(v, s, g[:, 0]), np.interp(v, s, g[:, 1])) for v in np.arange(0, s[-1] + 1, 9)]
    for x, z in pts:
        k = int(abs(x * 10) + abs(z * 10)); tp = especie(n) if n.strip() else (SOMBREIRO if sorte(k) < .4 else REDONDA)
        try: h = float(t.get('height', '').split()[0])
        except Exception: h = 6 + 5 * sorte(k, 1)
        cand.append((x, z, tp, min(max(h, 3), 16)))
print('com o OpenStreetMap', len(cand))
# Parques e praças sem cadastro: árvores soltas, a uns 15 m uma da outra.
parques = []
for w in le('verde'):
    t = w.get('tags', {})
    if t.get('leisure') not in ('park', 'garden') or 'geometry' not in w or len(w['geometry']) < 4: continue
    g = Polygon([xz(q['lon'], q['lat']) for q in w['geometry']]).buffer(0)
    if g.area > 500: parques.append(g)
ca = cKDTree(np.array([c[:2] for c in cand])); novas = 0
for g in parques:
    x0, z0, x1, z1 = g.bounds
    if len(ca.query_ball_point(((x0 + x1) / 2, (z0 + z1) / 2), math.hypot(x1 - x0, z1 - z0) / 2)) > g.area / 700: continue
    for i in range(int((x1 - x0) / 15) + 1):
        for j in range(int((z1 - z0) / 15) + 1):
            k = int(abs(x0)) * 31 + i * 577 + j * 2521; x, z = x0 + (i + sorte(k)) * 15, z0 + (j + sorte(k, 1)) * 15
            if sorte(k, 2) < .62 and g.contains(Point(x, z)): cand.append((x, z, [REDONDA, SOMBREIRO, PALMEIRA, FLAMBOYANT, REDONDA][int(sorte(k, 3) * 5)], 6 + 6 * sorte(k, 4))); novas += 1
print('parques', len(parques), 'árvores soltas', novas)
grade = collections.defaultdict(list); arvores = []; motivo = collections.Counter()
for x, z, tp, h in sorted(cand, key=lambda c: -c[3]):   # as maiores escolhem primeiro
    if not (TX0 + 30 < x < TX0 + TNX * CEL - 30 and TZ0 + 30 < z < TZ0 + TNZ * CEL - 30): motivo['fora'] += 1; continue
    b = borda(x, z); rua = b < 4.5
    if rua:
        if b < -9: motivo['pista'] += 1; continue
        x, z, _, _, d = calcada(x, z, 2.2)
        if d > 30 or borda(x, z) < 1.7: motivo['pista'] += 1; continue
    elif b > 75: motivo['longe'] += 1; continue
    if chao(x, z) < 1.6 or noAtalho(x, z, 7): motivo['água ou atalho'] += 1; continue
    if not rua and dentro(x, z): motivo['prédio'] += 1; continue
    m = 9 if rua else 8; c = (int(x // 12), int(z // 12))
    if any((x - a) ** 2 + (z - e) ** 2 < m * m for i in (-1, 0, 1) for j in (-1, 0, 1) for a, e in grade[c[0] + i, c[1] + j]): motivo['junto de outra'] += 1; continue
    grade[c].append((x, z)); arvores.append((round(x * 2), round(z * 2), tp, round(h * 10)))
print('árvores', len(arvores), collections.Counter(a[2] for a in arvores), dict(motivo))

# ---------------------------------------------------------------- favelas
im = Image.new('L', (TNX, TNZ)); dr = ImageDraw.Draw(im); cel = lambda g, f: dr.polygon([((x - TX0) / CEL, (z - TZ0) / CEL) for x, z in g.exterior.coords], fill=f, outline=f)
def aneis(a): return [q for q in (Polygon([xz(*v) for v in r]).buffer(0) for r in a.get('geometry', {}).get('rings', []) if len(r) > 3) if not q.is_empty and q.geom_type == 'Polygon']
casas = []; usadas = collections.defaultdict(list); fora = collections.Counter()
def casa(x, z, w, d, g, h, solta=0):
    if not (TX0 + 30 < x < TX0 + TNX * CEL - 30 and TZ0 + 30 < z < TZ0 + TNZ * CEL - 30): return
    if borda(x, z) < 3 + math.hypot(w, d) / 2: fora['rua'] += 1; return
    if chao(x, z) < 2 or noAtalho(x, z, 9): fora['água ou atalho'] += 1; return
    if dentro(x, z, 1.5): fora['prédio'] += 1; return
    c = (int(x // 12), int(z // 12))
    if solta and any((x - a) ** 2 + (z - e) ** 2 < solta ** 2 for i in (-1, 0, 1) for j in (-1, 0, 1) for a, e in usadas[c[0] + i, c[1] + j]): return
    usadas[c].append((x, z)); casas.append((round((x - TX0) / .3), round((z - TZ0) / .3), min(255, round(w * 10)), min(255, round(d * 10)), int((g % math.pi) / math.pi * 255), min(255, round(h * 10))))
for a in pref('rio_favelas') + pref('rio_favelas_sul'):
    for g in aneis(a):
        cel(g, 1); h = a['attributes']['ALTURA'] or 0
        if g.area < 16: continue
        q = np.array(g.minimum_rotated_rectangle.exterior.coords)[:4]; u, v = q[1] - q[0], q[2] - q[1]; w, d = np.hypot(*u), np.hypot(*v); k = math.sqrt(min(1, g.area / (w * d)))
        casa(*q.mean(0), max(3, w * k), max(3, d * k), math.atan2(v[0], v[1]), h if 2.4 < h < 22 else 3 + 3 * int(sorte(int(g.area * 10)) * 3))
rio = len(casas)
for a in pref('niteroi_comunidades'):   # Niterói só tem o contorno da comunidade: as casas são estimadas
    for g in aneis(a):
        cel(g, 1); x0, z0, x1, z1 = g.bounds
        for i in range(int((x1 - x0) / 12.5) + 1):
            for j in range(int((z1 - z0) / 12.5) + 1):
                k = int(abs(x0)) * 31 + i * 577 + j * 2521; x, z = x0 + (i + .2 + .6 * sorte(k)) * 12.5, z0 + (j + .2 + .6 * sorte(k, 1)) * 12.5
                if sorte(k, 2) > .66 or not g.contains(Point(x, z)) or borda(x, z) > 260: continue
                casa(x, z, 6 + 5 * sorte(k, 3), 6 + 5 * sorte(k, 4), sorte(k, 5) * math.pi, 3 + 2.9 * int(sorte(k, 6) ** 1.5 * 3), 8)
print('casas de favela: Rio', rio, 'Niterói', len(casas) - rio, dict(fora))

# ---------------------------------------------------------------- pontos de ônibus e bancas
rua = {'ponto': [], 'banca': []}
for e in le('rua'):
    x, z = xz(e['lon'], e['lat']); k = 'ponto' if e['tags'].get('highway') == 'bus_stop' else 'banca'
    if not (TX0 + 30 < x < TX0 + TNX * CEL - 30 and TZ0 + 30 < z < TZ0 + TNZ * CEL - 30): continue
    x, z, y, l, d = calcada(x, z, 2.9)
    if d > 32 or borda(x, z) < 2.3 or chao(x, z) < 1.6 or noAtalho(x, z, 9) or any(math.dist((x, z), q[:2]) < 26 for q in rua[k]) or any(math.dist((x, z), q[:2]) < 12 for v in rua.values() for q in v): continue
    rua[k].append([round(x, 1), round(z, 1), round(y + (math.pi if l < 0 else 0), 2)])
print({k: len(v) for k, v in rua.items()})
A = np.array([(x & 0xffff, z & 0xffff, t | h << 8) for x, z, t, h in arvores], '<u2'); C = np.array([(x, z, w | d << 8, g | h << 8) for x, z, w, d, g, h in casas], '<u2')
s = dict(credito='Favelas: Prefeitura do Rio (DATA.RIO, CC BY 4.0). Árvores: Prefeitura de Niterói (SIGeo).', arvores=b64(A), casas=b64(C), favela=base64.b64encode(np.packbits(np.array(im) > 0, axis=1, bitorder='little').tobytes()).decode(), **rua)
f = pathlib.Path('src/city/epoca.json'); f.write_text(json.dumps(s, ensure_ascii=False, separators=(',', ':')), encoding='utf8', newline='\n'); print(f'{f.stat().st_size / 1e6:.2f} MB')
