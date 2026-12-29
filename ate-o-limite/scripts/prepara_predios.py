"""Prédios de verdade: contorno, altura e tipo, a partir do OpenStreetMap (scripts/baixa_mapa.py) e das ruas já prontas do jogo.
Uso: PYTHONUTF8=1 python scripts/prepara_predios.py   -> src/city/predios.json   (rodar depois de prepara_mapa.py; precisa de shapely)
As ruas do jogo são mais largas que as de verdade: o prédio que ficou no caminho é cortado rente à calçada, em vez de sumir."""
import base64, json, math, pathlib, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.spatial import cKDTree
from shapely import STRtree, box
from shapely.geometry import LineString, Polygon
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
from baixa_mapa import CEL, KX, KZ, LAT, LON, PARTES, RAIZ, TNX, TNZ, TX0, TZ0
RECUO, MENOR, CANTOS = 5.9, 60, 12        # da pista à parede; menor área (m²); máximo de cantos
NAO = {'no', 'roof', 'ruins', 'construction', 'carport', 'tent', 'demolished', 'collapsed'}
xz = lambda p: ((p['lon'] - LON) * KX, -(p['lat'] - LAT) * KZ)
def le(n):
    r = {}
    for p in PARTES:
        f = RAIZ / p / f'{n}.json'
        if f.exists():
            for e in json.load(open(f, encoding='utf8'))['elements']: r.setdefault((e['type'], e['id']), e)
    return list(r.values())
def num(v):
    try: return float(str(v).replace(',', '.').split()[0])
    except Exception: return 0
def maior(g): return max((q for q in getattr(g, 'geoms', [g]) if q.geom_type == 'Polygon'), key=lambda q: q.area, default=None)

# ---------------------------------------------------------------- contornos
crus = []   # (polígono, etiquetas)
for w in le('predios') + le('predios_rel'):
    t = w.get('tags', {}); aneis = [w['geometry']] if 'geometry' in w else [m['geometry'] for m in w.get('members', []) if m.get('role') == 'outer' and 'geometry' in m]
    if t.get('building') in NAO or num(t.get('layer', 0)) < 0: continue
    for a in aneis:
        p = [xz(q) for q in a if q]
        if len(p) < 4: continue
        g = maior(Polygon(p).buffer(0))
        if g and g.area > 20 and TX0 + 40 < g.centroid.x < TX0 + TNX * CEL - 40 and TZ0 + 40 < g.centroid.y < TZ0 + TNZ * CEL - 40: crus.append((g, t))
print('contornos', len(crus))

# ---------------------------------------------------------------- o que é cada lugar
import re
CATOLICA = re.compile(r'^(Igreja (Matriz |Paroquial )?(de|do|da|dos|das|e) |Capela|Catedral|Bas[íi]lica|Par[óo]quia|Santu[áa]rio|Igreja (Nossa|S[ãa]o|Santa|Santo))')
PUBLICA = re.compile(r'^(Escola (Municipal|Estadual|T[ée]cnica|Naval|Polit)|Col[ée]gio (Estadual|Universit|Pedro|Naval|Brig)|CIEP|C\.?E\.? |E\.?M\.? |UMEI|EDI |Creche (Municipal|Comunit)|Instituto (de Educ|Federal|Benjamin)|Universidade (Federal|do Estado)|Faculdade de|Instituto de)')
def tipo(t, area):
    a, b, m = t.get('amenity'), t.get('building'), t.get('tourism')
    if b in ('church', 'chapel', 'cathedral') or a == 'place_of_worship':
        return None if t.get('religion', 'christian') != 'christian' else 'capela' if area < 330 or b == 'chapel' else 'igreja'
    if a in ('school', 'kindergarten', 'college', 'university') or b in ('school', 'university', 'college'): return 'escola'
    if a == 'hospital' or b == 'hospital': return 'hospital'
    if a == 'fuel': return 'posto'
    if t.get('railway') in ('station', 'halt') or b in ('train_station', 'station'): return 'estacao'
    if a in ('bus_station', 'ferry_terminal') or b == 'transportation': return 'terminal'
    if a in ('police', 'fire_station') or b == 'fire_station': return 'delegacia'
    if m in ('museum', 'gallery') or a in ('library', 'townhall', 'courthouse'): return 'palacete' if m != 'gallery' and (a or re.search(r'Antig|Convento|Pal[áa]cio|Casa|Hist|Pa[çc]o|Justi|Ch[áa]cara|Solar|Naval|Militar', t.get('name', ''))) else 'museu'
    if a in ('theatre', 'cinema', 'arts_centre'): return 'teatro'
    if m == 'hotel' or b == 'hotel': return 'hotel'
    if t.get('shop') in ('mall', 'department_store', 'supermarket') or a == 'marketplace': return 'shopping'
    return None
def nome(t, k):
    """Só nomes de culto, ensino público e cultura; comércio e clínicas ficam sem marca."""
    n = t.get('name', '').split('(')[0].strip()
    if k == 'delegacia': return 'Bombeiros' if 'fire' in (t.get('amenity', '') + t.get('building', '')) else 'Delegacia'
    if k == 'hospital': return 'Hospital'
    if k in ('igreja', 'capela'): return n if CATOLICA.match(n) else ''
    if k == 'escola': return n if PUBLICA.match(n) else 'Escola'
    return n if k in ('museu', 'palacete', 'teatro', 'estacao') else 'Terminal' if k == 'terminal' else ''
ACEITA = dict(igreja=(120, 40), capela=(60, 25), escola=(150, 30), hospital=(250, 80), posto=(60, 12), estacao=(150, 40), terminal=(200, 30), delegacia=(90, 22), museu=(150, 30), palacete=(120, 26), teatro=(200, 30), hotel=(150, 170), shopping=(500, 60))
esp = [tipo(t, g.area) for g, t in crus]; nomes = [nome(t, k) if k else '' for (g, t), k in zip(crus, esp)]
def cabe(i, k): h = num(crus[i][1].get('height')) or num(crus[i][1].get('building:levels')) * 3.2; return crus[i][0].area >= ACEITA[k][0] and h <= ACEITA[k][1]
for i, k in enumerate(esp):
    if k and not cabe(i, k): esp[i], nomes[i] = None, ''
arvc = STRtree([g for g, _ in crus]); postos = []
from shapely.geometry import Point
for e in sorted(le('lugares'), key=lambda e: e['type'] != 'way'):   # pontos soltos: valem para o prédio em que caem
    t = e.get('tags', {}); c = e.get('center', e); k = tipo(t, 0)
    if not k or 'lon' not in c: continue
    p = Point(xz(c)); q = [i for i in arvc.query(p.buffer(12 if k != 'posto' else 1), predicate='intersects')]; q.sort(key=lambda i: crus[i][0].distance(p))
    if k == 'posto': postos.append(p); continue
    if k in ('igreja', 'capela') and q: k = 'capela' if crus[q[0]][0].area < 330 else 'igreja'
    if q and not esp[q[0]] and cabe(q[0], k): esp[q[0]], nomes[q[0]] = k, nome(t, k)

# ---------------------------------------------------------------- faixa das ruas, onde nada se constrói
mapa = json.load(open('src/city/niteroi.json', encoding='utf8')); faixas = []
for t in mapa['trechos']:
    p = np.array(t['pts'])[:, :2]; s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    for i in range(0, len(p) - 1, 5):
        j = min(len(p) - 1, i + 5)
        if t['tipo'] == 'tunel' and min(s[i], s[-1] - s[j]) > 70: continue
        faixas.append(LineString(p[i:j + 1]).buffer(t['meia'] + RECUO, quad_segs=3))
arv = STRtree(faixas)
def apara(g):
    q = arv.query(g, predicate='intersects')
    return maior(g.difference(unary_union([faixas[i] for i in q]))) if len(q) else g

# ---------------------------------------------------------------- limpa, corta e encaixa
def lados(g):
    c = np.array(g.minimum_rotated_rectangle.exterior.coords)[:4]; u, v = c[1] - c[0], c[2] - c[1]; a, b = np.hypot(*u), np.hypot(*v)
    return c.mean(0), a, b, math.atan2(v[0], v[1])   # centro, frente, fundo e giro do fundo (z do prédio)
lista = []; cortados = sumidos = 0
# Postos de combustível: um lote de 18 x 16 m rente à rua, no lugar do que houver de pequeno ali.
lotes = []
for p in postos:
    perto = min((faixas[i] for i in arv.query(p.buffer(70))), key=lambda q: q.distance(p), default=None)
    if perto is None or any(math.dist(p.coords[0], c[0]) < 40 for c in lotes): continue
    b = perto.exterior; s_ = b.project(p); a, e = b.interpolate(s_), b.interpolate(s_ + .5); u = np.array([e.x - a.x, e.y - a.y]) * 2; v = np.array([p.x - a.x, p.y - a.y]); v = np.array([-u[1], u[0]]) * (1 if np.dot([-u[1], u[0]], v) >= 0 and not perto.contains(p) or np.dot([-u[1], u[0]], v) < 0 and perto.contains(p) else -1)
    for d in (8.3, 10, 12, 15):
        c = np.array([a.x, a.y]) + v * d; r = Polygon([c + u * x * 9 + v * y * 8 for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        if len(arv.query(r, predicate='intersects')) == 0 and all(crus[i][0].area < 900 or crus[i][0].intersection(r).area < 20 for i in arvc.query(r, predicate='intersects')): lotes.append(((c[0], c[1]), r)); break
for c, r in lotes: crus.append((r, {'amenity': 'fuel'})); esp.append('posto'); nomes.append('')
ordem = sorted(range(len(crus)), key=lambda i: (esp[i] != 'posto', -crus[i][0].area))
for i_ in ordem:
    g, t = crus[i_]; n = apara(g)
    if n is None or n.is_empty or n.area < max(MENOR, g.area * .22): sumidos += g.area >= MENOR; continue
    cortados += n.area < g.area * .98; lista.append([n, t, g.area, i_])
arv2 = STRtree([q[0] for q in lista]); vivo = [True] * len(lista)   # do maior para o menor: o menor cede
for i, (g, t, a, i_) in enumerate(lista):
    for j in arv2.query(g, predicate='intersects'):
        if j >= i or not vivo[j]: continue
        k = lista[j][0]
        if g.intersection(k).area > .04 * g.area: g = maior(g.difference(k.buffer(.2)))
        if g is None or g.area < MENOR: vivo[i] = False; break
    lista[i][0] = g
saida, alturas, xy = [], [], []
for ok, (g, t, a, i_) in zip(vivo, lista):
    if not ok: continue
    tol = .8
    while True:
        q = maior(g.simplify(tol).buffer(0))
        if q is None or len(q.exterior.coords) <= CANTOS + 1 or tol > 6: break
        tol *= 1.5
    if q is None or q.area < MENOR: continue
    (cx, cz), w, d, yaw = lados(q)
    if min(w, d) < 5.5: continue
    h = num(t.get('height')) or num(t.get('building:levels')) * 3.2; h = 0 if h > 170 else h
    # Quase retângulo vira retângulo, se ele não entrar na rua.
    c = [] if q.area / (w * d) > .87 and not len(arv.query(q.minimum_rotated_rectangle.buffer(-.7), predicate='intersects')) else [round(v * 10) for x, z in list(orient(q).exterior.coords)[:-1] for v in (x - cx, z - cz)]
    k = esp[i_]; k = k if k and q.area >= ACEITA[k][0] * .6 else None; saida.append([round(cx, 1), round(cz, 1), round(w, 1), round(d, 1), round(yaw, 3), round(h, 1), c] + ([k, nomes[i_]] if k else [])); alturas.append(h); xy.append((cx, cz))
# Sem altura nos dados: a dos vizinhos que têm, com uma variação fixa. Onde ninguém tem, o jogo estima pelo bairro.
alturas, xy = np.array(alturas), np.array(xy); com = np.flatnonzero(alturas > 0); viz = cKDTree(xy[com]).query_ball_point(xy[alturas == 0], 90); copiados = 0
for i, v in zip(np.flatnonzero(alturas == 0), viz):
    if len(v) > 3: saida[i][5] = round(float(np.median(alturas[com[v]])) * (.8 + .4 * ((i * 7919) % 97) / 96), 1); copiados += 1

# ---------------------------------------------------------------- onde o jogo ainda pode inventar prédio: bairro sem dados, ou no lugar de um que a rua larga comeu
im = Image.new('L', (TNX, TNZ)); dr = ImageDraw.Draw(im)
for g, t in crus: dr.polygon([((x - TX0) / CEL, (z - TZ0) / CEL) for x, z in g.exterior.coords], fill=1, outline=1)
feito = np.array(im) > 0; dens = ndimage.uniform_filter(feito.astype(float), 31); inventa = (dens < .07) | ndimage.binary_dilation(feito)
json.dump(dict(predios=saida, inventa=base64.b64encode(np.packbits(inventa, axis=1, bitorder='little').tobytes()).decode()), open('src/city/predios.json', 'w', encoding='utf8', newline='\n'), ensure_ascii=False, separators=(',', ':'))
import collections; print(collections.Counter(q[7] for q in saida if len(q) > 7), 'com nome', sum(len(q) > 7 and len(q[8]) > 10 for q in saida))
print(f'prédios {len(saida)}: {sum(bool(s[6]) for s in saida)} com contorno próprio, {len(com)} com altura real, {copiados} pela vizinhança; {cortados} cortados pela rua, {sumidos} engolidos; {pathlib.Path("src/city/predios.json").stat().st_size / 1e6:.1f} MB')
