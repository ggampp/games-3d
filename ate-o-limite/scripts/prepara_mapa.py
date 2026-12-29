"""Transforma os dados abertos de um lugar real (scripts/baixa_mapa.py) num mapa do jogo.
Uso: python scripts/prepara_mapa.py   -> src/city/niteroi.json e artifacts/mapa.png
O que faz: escolhe as vias principais, une as duas pistas das avenidas, corta o que não leva a lugar nenhum, fecha as pontas com
retornos, resolve a altura dos viadutos e assenta o terreno embaixo das ruas."""
import base64, collections, json, math, pathlib
import numpy as np
from numba import njit
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from baixa_mapa import LAT, LON, KX, KZ, RAIZ, PARTES, CEL, TX0, TZ0, TNX, TNZ

# Até onde vão as ruas: retângulos (x de, x até, z de, z até) que se encostam.
QUADROS = [(-2560, 6760, -1030, 8720),                  # Niterói
           (-10900, -500, -2600, -1020), (-10900, -8000, -1030, 1560),   # a ponte e a chegada no Caju
           (-10150, -8000, 400, 1900), (-9985, -8000, 1900, 3300), (-8000, -5450, 400, 3450),                  # Porto, Centro e Lapa
           (-8620, -7400, 3290, 5250), (-7460, -4700, 3440, 7950), (-8270, -7450, 5240, 7950),   # Santa Bárbara, Aterro, Flamengo, Botafogo e Urca
           (-8420, -5200, 7940, 11480)]                  # Copacabana e Leme
PASSO, NIVEL, RAMPA = 9.0, 6.7, .095                   # metros entre pontos; altura livre entre dois níveis; ladeira máxima
CLASSE = {'motorway': 'rodovia', 'motorway_link': 'alca', 'trunk': 'expressa', 'trunk_link': 'alca', 'primary': 'expressa', 'primary_link': 'alca',
          'secondary': 'avenida', 'secondary_link': 'alca', 'tertiary': 'rua', 'tertiary_link': 'alca'}
UNE = {'expressa', 'avenida', 'rua', 'tunel'}
# Túnel Rio 450: cruza e se emenda no túnel vizinho, embaixo da Praça Mauá, e não cabe com as pistas largas do jogo.
# Os elevados do trevo da Praça da Bandeira saem da área e viravam tocos empilhados.
# A praça passava rente à boca do Túnel do Pasmado, e a José Alencar, à do Martim de Sá. O viaduto de Botafogo nasce e morre dentro do mesmo trevo: com as pistas largas, dava um nó.
FORA = {'Túnel Rio 450', 'Viaduto Professor Rufino de Almeida Pizarro', 'Viaduto Engenheiro Freyssinet', 'Avenida Paulo de Frontin', 'Linha Vermelha', 'Viaduto Pedro Álvares Cabral', 'Praça Engenheiro Bernardo Saião', 'Rua José Alencar'}
MERGULHAO = 200   # túnel mais curto que isso vira cruzamento em nível: não cabe rampa para as pistas largas do jogo
def le(n):
    """Junta as partes baixadas; o que está na divisa vem nas duas e entra uma vez só."""
    r = {}
    for p in PARTES:
        for e in json.load(open(RAIZ / p / f'{n}.json', encoding='utf8'))['elements']: r.setdefault((e['type'], e['id']), e)
    return list(r.values())
xz = lambda p: ((p['lon'] - LON) * KX, -(p['lat'] - LAT) * KZ)
suave = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))

# ---------------------------------------------------------------- 1. grafo fino, ponto a ponto
dentro = lambda c: any(a <= c[0] <= b and u <= c[1] <= v for a, b, u, v in QUADROS)
def borda(p, q):
    """Último ponto dentro da área, indo de p (dentro) para q (fora)."""
    a, b = 0., 1.
    for _ in range(24): m = (a + b) / 2; a, b = (m, b) if dentro((p[0] + (q[0] - p[0]) * m, p[1] + (q[1] - p[1]) * m)) else (a, m)
    return p[0] + (q[0] - p[0]) * a, p[1] + (q[1] - p[1]) * a
novo = -1
pos, ar = {}, []   # ar: [a, b, dados]; mão única vai de a para b
for w in le('ruas'):
    t = w['tags']; tipo = CLASSE.get(t['highway'])
    if not tipo or t.get('name') in FORA: continue
    mao = t.get('oneway', 'yes' if t['highway'] == 'motorway' else 'no'); nivel = int(t.get('layer', 0)) if 'bridge' in t else 0
    f = int(t['lanes']) if t.get('lanes', '').isdigit() else 2
    ids, g = w['nodes'], [xz(p) for p in w['geometry']]; plano = False
    if t.get('tunnel'):
        plano = sum(math.dist(a, b) for a, b in zip(g, g[1:])) < MERGULHAO
        if not plano: tipo = 'tunel'
    if mao == '-1': ids, g, mao = ids[::-1], g[::-1], 'yes'
    dd = dict(tipo=tipo, nome=('Rua sem nome' if plano else t.get('name')) or {'alca': 'Alça de acesso'}.get(tipo, 'Rua sem nome'), mao=mao == 'yes', faixas=f if mao == 'yes' else max(1, f // 2), nivel=max(nivel, 1) if 'bridge' in t else 0, plano=plano)
    for a, b, p, q in zip(ids, ids[1:], g, g[1:]):
        if math.dist(p, q) < .05 or not (dentro(p) or dentro(q)): continue
        if not dentro(p): p, a = borda(q, p), novo; novo -= 1
        if not dentro(q): q, b = borda(p, q), novo; novo -= 1
        pos[a], pos[b] = p, q; ar.append([a, b, dd])

# trechos retos longos ganham pontos, para as buscas por vizinhança acharem tudo
fino = []
for a, b, d in ar:
    k = max(1, math.ceil(math.dist(pos[a], pos[b]) / 24)); ult = a
    for i in range(1, k): pos[novo] = tuple(pos[a][c] + (pos[b][c] - pos[a][c]) * i / k for c in (0, 1)); fino.append([ult, novo, d]); ult = novo; novo -= 1
    fino.append([ult, b, d])
ar = fino
def cruza(p, q, r_, s_):
    d1, d2 = (q[0] - p[0], q[1] - p[1]), (s_[0] - r_[0], s_[1] - r_[1]); det = d1[0] * d2[1] - d1[1] * d2[0]
    if abs(det) < 1e-6: return None
    w = (r_[0] - p[0], r_[1] - p[1]); t = (w[0] * d2[1] - w[1] * d2[0]) / det; u = (w[0] * d1[1] - w[1] * d1[0]) / det
    return (p[0] + d1[0] * t, p[1] + d1[1] * t) if 0 < t < 1 and 0 < u < 1 else None
i = 0
while i < len(ar):   # mergulhão no nível da rua: onde passava por baixo, agora há cruzamento
    a, b, d = ar[i]
    if d['plano']:
        for j, (c, e, f) in enumerate(ar):
            if j == i or f['nivel'] or f['tipo'] == 'tunel' or {a, b} & {c, e} or math.dist(pos[a], pos[c]) > 60: continue
            m = cruza(pos[a], pos[b], pos[c], pos[e])
            if m: o = novo; novo -= 1; pos[o] = m; ar[i] = [a, o, d]; ar[j] = [c, o, f]; ar += [[o, b, d], [o, e, f]]; b = o; break
        else: i += 1
        continue
    i += 1

pai = {}
def raiz(n):
    while pai.get(n, n) != n: n = pai[n]
    return n
def une(a, b):
    a, b = raiz(a), raiz(b)
    if a != b: pai[b] = a; pos[a] = ((pos[a][0] + pos[b][0]) / 2, (pos[a][1] + pos[b][1]) / 2)
def grau():
    g = collections.Counter()
    for a, b, _ in ar: g[a] += 1; g[b] += 1
    return g

# ---------------------------------------------------------------- 2. pistas duplas: cada cruzamento de uma pista ganha o par na outra
g = grau(); nivel_do = collections.defaultdict(set)
for a, b, d in ar: nivel_do[a].add(d['nivel']); nivel_do[b].add(d['nivel'])
dirs = collections.defaultdict(list)
for a, b, d in ar:
    if d['mao'] and d['tipo'] in UNE and not d['nivel']:
        l = math.dist(pos[a], pos[b]); u = ((pos[b][0] - pos[a][0]) / l, (pos[b][1] - pos[a][1]) / l); dirs[a].append((u, d)); dirs[b].append((u, d))
pares = []
boca_ = {n for a, b, d in ar if d['tipo'] == 'tunel' for n in (a, b)} & {n for a, b, d in ar if d['tipo'] != 'tunel' for n in (a, b)}
meio = cKDTree(np.array([((pos[a][0] + pos[b][0]) / 2, (pos[a][1] + pos[b][1]) / 2) for a, b, _ in ar])); divide = collections.defaultdict(list)
for n, ds in list(dirs.items()):
    if g[n] < 3 and n not in boca_: continue
    lim = 46 if n in boca_ else 60 if any(d['tipo'] == 'tunel' for _, d in ds) else 27   # galerias de um túnel correm mais afastadas
    for u, d in ds[:2]:
        m = None
        for i in meio.query_ball_point(pos[n], lim + 14):
            a, b, e = ar[i]
            if not e['mao'] or e['tipo'] not in UNE or e['nivel'] or n in (a, b) or (n not in boca_ and (e['tipo'] == 'tunel') != (d['tipo'] == 'tunel')): continue
            A, B, P = pos[a], pos[b], pos[n]; l = math.dist(A, B); v = ((B[0] - A[0]) / l, (B[1] - A[1]) / l)
            if u[0] * v[0] + u[1] * v[1] > -.88: continue
            s = max(0, min(l, (P[0] - A[0]) * v[0] + (P[1] - A[1]) * v[1])); q = (A[0] + v[0] * s, A[1] + v[1] * s); k = math.dist(P, q)
            if n in boca_:   # boca de túnel só se une com boca de túnel
                for o in (a, b):
                    if o in boca_ and math.dist(P, pos[o]) < lim and (m is None or math.dist(P, pos[o]) < m[0]): m = (math.dist(P, pos[o]), i, 0 if o == a else l, l, pos[o])
            elif k < lim and (m is None or k < m[0]): m = (k, i, s, l, q)
        if m:
            k, i, s, l, q = m; a, b, e = ar[i]
            if s < 4: pares.append((n, a))
            elif l - s < 4: pares.append((n, b))
            else: divide[i].append((s, n, q))
for i, l in divide.items():
    a, b, e = ar[i]; ult = a; l.sort(key=lambda k: k[0])
    for s, n, q in l: o = novo; novo -= 1; pos[o] = q; pares.append((n, o)); ar.append([ult, o, e]); ult = o
    ar[i] = [ult, b, e]
for a, b in pares: une(a, b)
# cruzamentos colados viram um só
def aplica():
    global ar
    ar = [[raiz(a), raiz(b), d] for a, b, d in ar]; ar = [e for e in ar if e[0] != e[1]]
aplica()

# ---------------------------------------------------------------- 3. trechos: de cruzamento a cruzamento
def junta():
    """Emenda os pontos de passagem e devolve trechos [a, b, pontos, dados]."""
    viz = collections.defaultdict(list)
    for i, (a, b, p, d) in enumerate(tr): viz[a].append(i); viz[b].append(i)
    return viz
tr = [[a, b, [pos[a], pos[b]], dict(d)] for a, b, d in ar]
def compr(p): return sum(math.dist(a, b) for a, b in zip(p, p[1:]))
def emenda():
    global tr
    mudou = True
    while mudou:
        mudou = False; viz = junta(); morto = set()
        for n, l in viz.items():
            if len(l) != 2 or l[0] == l[1] or l[0] in morto or l[1] in morto: continue
            i, j = l; A, B = tr[i], tr[j]
            if (A[3]['nivel'] > 0) != (B[3]['nivel'] > 0) or A[3]['mao'] != B[3]['mao'] or (A[3]['tipo'] == 'tunel') != (B[3]['tipo'] == 'tunel'): continue
            if A[1] != n and not A[3]['mao']: A = [A[1], A[0], A[2][::-1], A[3]]
            if B[0] != n and not B[3]['mao']: B = [B[1], B[0], B[2][::-1], B[3]]
            if A[1] != n: A, B = B, A
            if A[1] != n or B[0] != n or A[0] == B[1]: continue
            la, lb = compr(A[2]), compr(B[2]); d = dict(A[3] if la >= lb else B[3]); d['nome'] = next((q['nome'] for q in ((A[3], B[3]) if la >= lb else (B[3], A[3])) if q['nome'] != 'Rua sem nome'), 'Rua sem nome'); d['nivel'] = max(A[3]['nivel'], B[3]['nivel'])
            tr[i] = [A[0], B[1], A[2] + B[2][1:], d]; tr[j] = None; morto |= {i, j}; mudou = True
        tr = [t for t in tr if t]
def reamostra(p, n):
    s = np.r_[0, np.cumsum([math.dist(a, b) for a, b in zip(p, p[1:])])]; q = np.linspace(0, s[-1], n); a = np.array(p); return np.c_[np.interp(q, s, a[:, 0]), np.interp(q, s, a[:, 1])]
def duplas():
    """Dois trechos de mão única, opostos, entre os mesmos cruzamentos, viram uma avenida de mão dupla."""
    global tr
    por = collections.defaultdict(list)
    for i, t in enumerate(tr):
        if t[3]['mao'] and not t[3]['nivel'] and t[3]['tipo'] in UNE: por[t[0], t[1]].append(i)
    fora = set()
    for (a, b), l in list(por.items()):
        for i in l:
            for j in por.get((b, a), []):
                if i in fora or j in fora or i == j: continue
                P, Q = reamostra(tr[i][2], 24), reamostra(tr[j][2][::-1], 24)
                if np.mean(np.hypot(*(P - Q).T)) > (70 if tr[i][3]['tipo'] == tr[j][3]['tipo'] == 'tunel' else 34): continue
                M = [tuple(p) for p in (P + Q) / 2]; M[0], M[-1] = tr[i][2][0], tr[i][2][-1]; d = dict(tr[i][3]); d['mao'] = False; d['faixas'] = max(d['faixas'], tr[j][3]['faixas']); tr[i] = [a, b, M, d]; fora.add(j)
    tr = [t for i, t in enumerate(tr) if i not in fora]
def encolhe(lim):
    """Some com trechos curtos demais para existir entre dois cruzamentos."""
    global tr
    for _ in range(900):
        c = [t for t in tr if compr(t[2]) < (24 if t[3]['tipo'] == 'alca' else lim) and t[3]['tipo'] not in ('rodovia', 'tunel') and not t[3]['nivel']]
        if not c: return
        t = min(c, key=lambda t: compr(t[2])); a, b = t[0], t[1]; m = ((pos[a][0] + pos[b][0]) / 2, (pos[a][1] + pos[b][1]) / 2); pos[a] = m; tr = [q for q in tr if q is not t]
        for q in tr:
            if q[0] == b: q[0] = a
            if q[1] == b: q[1] = a
            if q[0] == a: q[2] = [m] + q[2][1:]
            if q[1] == a: q[2] = q[2][:-1] + [m]
        tr = [q for q in tr if not (q[0] == q[1] and compr(q[2]) < 60)]
def poda():
    """Tira becos: sobra o que faz circuito. As pontas da ponte e das grandes vias ganham retorno antes."""
    global tr
    while True:
        v = junta(); r = [t for t in tr if len(v[t[0]]) > 1 and len(v[t[1]]) > 1]
        if len(r) == len(tr): return
        tr = r
emenda(); duplas(); emenda(); duplas()
for lim in (24, 32, 40, 40): encolhe(lim); emenda(); duplas(); emenda()
# retornos: uma pista que sai do quadro e a que entra, lado a lado
v = junta(); pontas = [n for n, l in v.items() if len(l) == 1]; usado = set(); ARCOS = []
for n in pontas:
    t = tr[v[n][0]]
    if not t[3]['mao'] or t[1] != n or n in usado: continue
    c = [(math.dist(pos[n], pos[m]), m) for m in pontas if m != n and tr[v[m][0]][0] == m and tr[v[m][0]][3]['mao'] and math.dist(pos[n], pos[m]) < 75]
    if not c: continue
    _, m = min(c); usado |= {n, m}; p, q = np.array(t[2][-2]), np.array(t[2][-1]); u = (q - p) / np.hypot(*(q - p)); A, B = np.array(pos[n]), np.array(pos[m]); lado = np.array([u[1], -u[0]]); lado = lado * (1 if (B - A) @ lado > 0 else -1); raio = max(24, abs((B - A) @ lado) / 2)
    f = max(A @ u, B @ u) + 12; M = ((A + B) / 2 @ lado) * lado + f * u
    arco = [A] + [M - lado * raio * math.cos(k) + u * (14 + raio * math.sin(k)) for k in np.linspace(0, math.pi, 12)] + [B]
    ARCOS += [tuple(x) for x in arco]; tr.append([n, m, [tuple(x) for x in arco], dict(t[3], tipo='rodovia' if t[3]['tipo'] == 'rodovia' else 'alca', nome='Retorno', faixas=2)])
poda(); emenda(); duplas(); encolhe(40); emenda(); duplas(); emenda(); poda()
# só o maior pedaço em que se vai e volta de qualquer ponto a qualquer outro, na mão certa
def forte():
    global tr
    n = {m: i for i, m in enumerate({m for t in tr for m in t[:2]})}; a = [(n[t[0]], n[t[1]]) for t in tr] + [(n[t[1]], n[t[0]]) for t in tr if not t[3]['mao']]
    _, c = connected_components(csr_matrix((np.ones(len(a)), np.array(a).T), (len(n), len(n))), connection='strong'); g = np.bincount(c).argmax(); tr = [t for t in tr if c[n[t[0]]] == g and c[n[t[1]]] == g]
forte(); emenda(); poda(); forte()
tr = [t for t in tr if t[0] != t[1] or compr(t[2]) > 150]  # voltinhas que saem e chegam na mesma esquina
# as duas pistas da ponte se afastam um pouco, para caberem quatro faixas em cada
for t in tr:
    if not (t[3]['nome'].startswith('Ponte') and t[3]['mao'] and t[3]['nivel']) or compr(t[2]) < 900: continue
    p_ = np.array(t[2]); d_ = np.gradient(p_, axis=0); d_ /= np.hypot(*d_.T)[:, None]; s_ = np.r_[0, np.cumsum(np.hypot(*np.diff(p_, axis=0).T))]; a_ = 3.7 * suave(0, 320, np.minimum(s_, s_[-1] - s_))
    t[2] = [tuple(q) for q in np.c_[p_[:, 0] - d_[:, 1] * a_, p_[:, 1] + d_[:, 0] * a_]]

# Lugares com nome, usados pelas missões: o cruzamento mais perto ou, sem nenhum por ali, um ponto novo no meio da rua.
LUGARES = dict(contorno=(307, -760), jansen=(-126, 544), centro=(-727, 610), barcas=(-1109, 646), arariboia=(-829, 90), fonseca=(2812, -322), alameda=(1215, -370), marques=(164, 1583),
    inga=(-1731, 1481), boaviagem=(-1290, 2640), icarai=(-921, 2296), itapuca=(-320, 2184), praiaicarai=(60, 2500), saofrancisco2=(408, 3055), santarosa=(979, 1563), vitalbrazil=(1660, 2080),
    saofrancisco=(1845, 3370), preventorio=(1957, 4043), charitas=(1554, 5291), cafuba=(3627, 5505), engenho=(4748, 5275), itaipu=(5741, 6360), tibau=(5650, 7300), piratininga=(4554, 7827), praiao=(3000, 7650), lagoa=(2900, 7420),
    # Rio
    rodoviaria=(-9930, 1700), gasometro=(-9640, 1880), santocristo=(-9118, 1553), portomaravilha=(-9040, 1210), gamboa=(-8647, 1500), saude=(-7603, 1479), maua=(-6912, 1450), candelaria=(-6515, 1806), passos=(-7250, 2068),
    central=(-7941, 2303), cidadenova=(-8941, 2670), bicalho=(-9912, 2803), estacio=(-9176, 3200), sambodromo=(-8441, 3024), cruzvermelha=(-7700, 3068), lapa=(-6735, 3106), tiradentes=(-7029, 2524), carioca=(-6700, 2456), riobranco=(-6559, 2456),
    cinelandia=(-6147, 2994), pracaxv=(-6059, 2176), castelo=(-6090, 2560), aeroporto=(-5647, 2670), passeio=(-6430, 3330), senado=(-7300, 2790), uruguaiana=(-6985, 1983), caju=(-10880, 480),
    # Zona Sul
    gloria=(-6450, 4180), aterro=(-5891, 4332), catete=(-6540, 4850), machado=(-6690, 5180), flamengo=(-6190, 5300), laranjeiras=(-7300, 5450), morroviuva=(-5980, 6250), botafogo=(-7060, 6600), mourisco=(-6900, 7250),
    saoclemente=(-7960, 7350), voluntarios=(-7500, 7560), generalpolidoro=(-7700, 8060), venceslau=(-6480, 7650), urca=(-5250, 7150), praiavermelha=(-5480, 7800), riosul=(-6560, 8150),
    leme=(-5480, 8830), princesa=(-6250, 8930), palace=(-6750, 9150), siqueira=(-7220, 9500), santaclara=(-7480, 9080), figueiredo=(-7700, 9330), bolivar=(-7680, 10130), posto6=(-7830, 10800), forte=(-7850, 11280), barataribeiro=(-7900, 9900),
    camboinhas=(4901, 8057), camboinhas2=(5817, 8306), cachoeira=(3143, 3279), largo=(4722, 2642), pendotiba=(6734, 3116), matapaca=(6100, 4250), serra=(4950, 3750))
APELIDO = {}
# Pontos no meio da ponte, cada um na pista de um sentido (1 = para Niterói, -1 = para o Rio).
for nome, x_, z_, sen in (('ponte', -640, -990, 1), ('ponterio', -640, -990, -1), ('vao', -3300, -1650, -1), ('vaoleste', -5600, -1900, 1), ('pontecaju', -9600, -900, 1)):
    k, a, b = min((math.dist(q, (x_, z_)), a, b) for a, t in enumerate(tr) if t[3]['nome'].startswith('Ponte') and t[3]['mao'] for b, q in enumerate(t[2][1:-1], 1) if (t[2][b + 1][0] - t[2][b - 1][0]) * sen > 0)
    t = tr[a]; m = novo; novo -= 1; pos[m] = t[2][b]; tr[a] = [t[0], m, t[2][:b + 1], t[3]]; tr.append([m, t[1], t[2][b:], dict(t[3])]); APELIDO[nome] = m
for nome, alvo_ in LUGARES.items():
    m = min({n for t in tr if not t[3]['nivel'] and t[3]['tipo'] not in ('rodovia', 'alca', 'tunel') for n in t[:2]} - set(APELIDO.values()), key=lambda n: math.dist(pos[n], alvo_))
    if math.dist(pos[m], alvo_) > 170:
        k, i = min((math.dist(q, alvo_), (a, b)) for a, t in enumerate(tr) if not t[3]['nivel'] and t[3]['tipo'] not in ('rodovia', 'alca', 'tunel') for b, q in enumerate(t[2][1:-1], 1))
        a, b = i; t = tr[a]; m = novo; novo -= 1; pos[m] = t[2][b]; tr[a] = [t[0], m, t[2][:b + 1], t[3]]; tr.append([m, t[1], t[2][b:], dict(t[3])])
    APELIDO[nome] = m

# ---------------------------------------------------------------- 4. pontos, larguras
def meia(d): return min(10.5, max(5.0, d['faixas'] * 2.25 + 1.1)) if d['mao'] else {1: 6.5, 2: 9.5}.get(d['faixas'], 13)
nid = {n: i for i, n in enumerate(sorted({n for t in tr for n in t[:2]}, key=str))}; NP = len(nid)
X, Z, viz, dono, cam = [0.] * NP, [0.] * NP, [], [], []
for n, i in nid.items(): X[i], Z[i] = pos[n]
for k, t in enumerate(tr):
    t[3]['meia'] = meia(t[3]); p = [pos[t[0]]] + t[2][1:-1] + [pos[t[1]]]; a = reamostra(p, max(2, round(compr(p) / PASSO) + 1))
    for _ in range(3): a[1:-1] = a[1:-1] * .5 + (a[:-2] + a[2:]) * .25   # tira as quinas do desenho
    idx = [nid[t[0]]]
    for x, z in a[1:-1]: idx.append(len(X)); X.append(x); Z.append(z)
    idx.append(nid[t[1]]); cam.append(idx)
    for i, j in zip(idx, idx[1:]): viz.append((i, j))
X, Z = np.array(X), np.array(Z); viz = np.array(viz); N = len(X)
# pistas paralelas não se sobrepõem: cada uma fica com metade do vão
de_quem = np.full(N, -1)
for k, idx in enumerate(cam): de_quem[idx[1:-1]] = k
arv = cKDTree(np.c_[X, Z]); via_mao = np.array([t[3]['mao'] for t in tr]); via_alto = np.array([t[3]['nivel'] > 0 for t in tr])
for k, (t, idx) in enumerate(zip(tr, cam)):
    if not t[3]['mao'] or len(idx) < 6: continue
    dd = []
    for i in idx[2:-2]:
        o = [math.hypot(X[j] - X[i], Z[j] - Z[i]) for j in arv.query_ball_point((X[i], Z[i]), 30) if de_quem[j] >= 0 and de_quem[j] != k and via_mao[de_quem[j]] and via_alto[de_quem[j]] == via_alto[k]]; dd.append(min(o, default=99))
    v = np.percentile(dd, 30)
    if v > 9: t[3]['meia'] = max(5.0, min(t[3]['meia'], v / 2 - .1))
niv = np.zeros(N); larg = np.zeros(N); tun = np.zeros(N, bool)
for t, idx in zip(tr, cam):
    larg[idx] = np.maximum(larg[idx], t[3]['meia'])
    if t[3]['nivel']: niv[idx[1:-1]] = t[3]['nivel']
    if t[3]['tipo'] == 'tunel': tun[idx[1:-1]] = True
# ---------------------------------------------------------------- 5. relevo e mar
def bilinear(M, px, py):
    i, j = np.floor(px).astype(int), np.floor(py).astype(int); u, w = px - i, py - j
    return (M[j, i] * (1 - u) + M[j, i + 1] * u) * (1 - w) + (M[j + 1, i] * (1 - u) + M[j + 1, i + 1] * u) * w
Z0T = 14; im = {}
for f in (RAIZ / 'relevo').glob('relevo_*.png'):
    z, x, y = map(int, f.stem.split('_')[1:]); a = np.asarray(Image.open(f).convert('RGB')).astype(float); im[x, y] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
x0, y0 = min(k[0] for k in im), min(k[1] for k in im); nx, ny = max(k[0] for k in im) - x0 + 1, max(k[1] for k in im) - y0 + 1; REL = np.zeros((256 * ny, 256 * nx))
for (x, y), a in im.items(): REL[(y - y0) * 256:(y - y0 + 1) * 256, (x - x0) * 256:(x - x0 + 1) * 256] = a
GX, GZ = np.meshgrid(TX0 + np.arange(TNX + 1) * CEL, TZ0 + np.arange(TNZ + 1) * CEL)
def altura(x, z):
    n = 2 ** Z0T * 256; return bilinear(REL, (LON + x / KX + 180) / 360 * n - x0 * 256 - .5, (1 - np.arcsinh(np.tan(np.radians(LAT - z / KZ))) / np.pi) / 2 * n - y0 * 256 - .5)
H = altura(GX, GZ)
def pao(x, z):
    """O Pão de Açúcar: o relevo público amassa a pedra; aqui ela volta a ter parede em pé e topo redondo."""
    return 390 * np.clip(1 - (np.hypot((x + 4236) / .92, (z - 7198) / 1.12) / 255) ** 3, 0, 1)
def borra(a, v):
    for _ in range(v): a = np.pad(a, 1, 'edge'); a = (a[1:-1, 1:-1] * 4 + (a[:-2, 1:-1] + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:]) * 2 + a[:-2, :-2] + a[:-2, 2:] + a[2:, :-2] + a[2:, 2:]) / 16
    return a
# O relevo público enxerga os telhados: tira os calombos menores que um quarteirão e a altura média das casas.
H = ndimage.gaussian_filter(ndimage.grey_opening(np.maximum(H, 0), 11), 2.2); H = np.maximum(H - 8 * (1 - np.exp(-H / 8)), pao(GX, GZ))
# litoral: no OpenStreetMap a terra fica à esquerda de quem segue a linha
cs = [(xz(a), xz(b)) for w in le('costa') for a, b in zip(w['geometry'], w['geometry'][1:]) if a != b]
A, B = np.array([c[0] for c in cs]), np.array([c[1] for c in cs]); E = B - A; EL = np.hypot(*E.T); ok = EL > .1; A, B, E, EL = A[ok], B[ok], E[ok], EL[ok]
_n = np.maximum(1, np.ceil(EL / 4)).astype(int); _k = np.repeat(np.arange(len(A)), _n); _t = (np.concatenate([np.arange(n) for n in _n]) + .5) / _n[_k]; COSTA = cKDTree(A[_k] + E[_k] * _t[:, None])
def costa(x, z):
    """Distância ao mar, positiva em terra: o lado vem dos trechos de litoral mais próximos."""
    p = np.c_[np.ravel(x), np.ravel(z)]; d, i = COSTA.query(p, k=5); k = _k[i]; v = p[:, None] - A[k]; t = np.clip((v * E[k]).sum(-1) / EL[k] ** 2, 0, 1); w = v - E[k] * t[..., None]; q = np.hypot(w[..., 0], w[..., 1]); m = q.min(1)
    c = (E[k, 0] * v[..., 1] - E[k, 1] * v[..., 0]) / EL[k]; c = np.where(q < m[:, None] + .5, c, 0); s = np.take_along_axis(c, np.abs(c).argmax(1)[:, None], 1)[:, 0]
    return (m * np.where(s > 0, -1, 1)).reshape(np.shape(x))
MAR = costa(GX, GZ)
# lagoas: água dentro da terra
im_ = Image.new('1', ((TNX + 1) * 2, (TNZ + 1) * 2)); da = ImageDraw.Draw(im_)
def aneis(ms):
    l = [[xz(q) for q in m['geometry'] if q] for m in ms]; r_ = []
    while l:
        a = l.pop()
        while math.dist(a[0], a[-1]) > 1:
            k = next((i for i, b in enumerate(l) if math.dist(a[-1], b[0]) < 1 or math.dist(a[-1], b[-1]) < 1), None)
            if k is None: break
            b = l.pop(k); a += b[1:] if math.dist(a[-1], b[0]) < 1 else b[::-1][1:]
        r_.append(a)
    return r_
for w in le('agua'):
    fora_ = aneis([m for m in w.get('members', []) if m.get('role') != 'inner' and m.get('geometry')]) if w['type'] == 'relation' else [[xz(q) for q in w['geometry']]]
    ilhas = aneis([m for m in w.get('members', []) if m.get('role') == 'inner' and m.get('geometry')]) if w['type'] == 'relation' else []
    for l, v_ in ((fora_, 1), (ilhas, 0)):
        for a in l:
            if len(a) > 3 and max(q[0] for q in a) - min(q[0] for q in a) > 60: da.polygon([((x - TX0) / CEL * 2 + .5, (z - TZ0) / CEL * 2 + .5) for x, z in a], fill=v_)
LAGO = np.asarray(im_)[::2, ::2]; dl = np.where(LAGO, -ndimage.distance_transform_edt(LAGO), ndimage.distance_transform_edt(~LAGO)) * CEL
MAR = np.where(LAGO | (dl < 90), np.minimum(MAR, dl), MAR)
SOLO = np.where(MAR > 0, np.maximum(H, 0) * suave(0, 60, MAR) + 3.4, 0)
def no_grid(G, x, z): return bilinear(G, np.clip((x - TX0) / CEL, 0, TNX - .001), np.clip((z - TZ0) / CEL, 0, TNZ - .001))
# ---------------------------------------------------------------- 6. altura das ruas
de = [set() for _ in range(N)]
for k, idx in enumerate(cam):
    for i in idx: de[i].add(k)
liga = collections.defaultdict(set)
for i, j in viz: liga[i].add(j); liga[j].add(i)
def alcance(i, passos):
    v, f = {i}, {i}
    for _ in range(passos): f = {m for n in f for m in liga[n]} - v; v |= f
    return v
AL = [alcance(i, 9) for i in range(N)]; I, J = viz.T
RODO = [{tr[k][3]['nome'] for k in d if tr[k][3]['tipo'] == 'rodovia'} for d in de]
CAND = np.array(sorted(cKDTree(np.c_[X, Z]).query_pairs(56))); CAND = np.array([(i, j) for i, j in CAND if not de[i] & de[j] and j not in AL[i] and not RODO[i] & RODO[j] and not tun[i] and not tun[j]])
# As duas pistas deste viaduto, no Catumbi, não se cruzam: só que uma desce ao chão antes da outra.
IRMAS = {('Avenida Trinta e Um de Março', 'expressa')}
PISTA = [{(tr[k][3]['nome'], tr[k][3]['tipo']) for k in d if tr[k][3]['mao'] and tr[k][3]['tipo'] in ('expressa', 'avenida')} for d in de]; _perto = {}
def irmas(i, j):
    if not PISTA[i] & PISTA[j] & IRMAS: return False
    if i not in _perto: _perto[i] = alcance(i, 24)
    return j in _perto[i]
CAND = np.array([(i, j) for i, j in CAND if not irmas(i, j)])
def vizinhos(raio):
    """Pares de pontos próximos em planta que não se ligam por perto: ruas que se cruzam em desnível ou correm lado a lado."""
    i, j = CAND.T; return CAND[np.hypot(X[i] - X[j], Z[i] - Z[j]) < (larg[i] + larg[j]) * raio + (3 if raio > 1 else 0)]
@njit(cache=True)
def relaxa(voltas, y, alvo, peso, g, I, J, U, Lw, DL, piso, PA, PB):
    N = len(y); s = np.empty(N); up = np.empty(N); dn = np.empty(N)
    for _ in range(voltas):
        s[:] = 0
        for k in range(len(I)): s[I[k]] += y[J[k]]; s[J[k]] += y[I[k]]
        for i in range(N): y[i] += (s[i] / g[i] - y[i]) * .5; y[i] += (alvo[i] - y[i]) * peso[i]
        for k in range(len(PA)):   # pistas coladas, onde uma alça sai ou chega, ficam na mesma altura
            d = (y[PB[k]] - y[PA[k]]) * .2; y[PA[k]] += d; y[PB[k]] -= d
        up[:] = 0; dn[:] = 0
        for k in range(len(U)):
            f = NIVEL - (y[U[k]] - y[Lw[k]])
            if f > 0: up[U[k]] = max(up[U[k]], f * .5); dn[Lw[k]] = max(dn[Lw[k]], f * .06)
        for i in range(N): y[i] += up[i] - dn[i]
        s[:] = 0
        for k in range(len(I)):
            dy = y[J[k]] - y[I[k]]; e = abs(dy) - RAMPA * DL[k]
            if e > 0: e = e * .25 if dy > 0 else -e * .25; s[I[k]] += e; s[J[k]] -= e
        for i in range(N): y[i] = max(y[i] + s[i], piso[i])
    return y
MESMO, SOBE = collections.defaultdict(list), set()   # onde se cruzam, e quais passam por cima
_alt = [k for k in range(len(viz)) if niv[I[k]] > 0 and niv[J[k]] > 0]; _ka = cKDTree(np.c_[(X[I[_alt]] + X[J[_alt]]) / 2, (Z[I[_alt]] + Z[J[_alt]]) / 2])
for p_, q_ in _ka.query_pairs(10):
    a, b, c, d_ = I[_alt[p_]], J[_alt[p_]], I[_alt[q_]], J[_alt[q_]]; k, m = min(de[a] & de[b]), min(de[c] & de[d_])
    if k == m or niv[a] != niv[c] or {a, b} & {c, d_} or not cruza((X[a], Z[a]), (X[b], Z[b]), (X[c], Z[c]), (X[d_], Z[d_])): continue
    if any(n in AL[a] for n in (c, d_)): continue
    MESMO[min(k, m), max(k, m)].append((X[a], Z[a])); SOBE.add(k if tr[k][3]['tipo'] == 'alca' else m); print('mesmo nível:', tr[k][3]['nome'], tr[k][3]['tipo'], 'x', tr[m][3]['nome'], tr[m][3]['tipo'], round(X[a]), round(Z[a]))
def resolve():
    """Altura de cada ponto: segue o terreno, sobe nos viadutos, com rampa suave e altura livre onde uma rua passa sobre a outra."""
    chao = np.maximum(no_grid(SOLO4, X, Z), 3.6); mar_p = costa(X, Z)
    alvo = chao + niv * NIVEL + np.where((niv > 0) & (mar_p < 0), 4, 0); y = alvo.copy()
    cruz = [(i, j) if niv[i] > niv[j] else (j, i) for i, j in vizinhos(.8) if niv[i] != niv[j]]
    # Dois viadutos marcados com o mesmo nível que se cruzam: o que está mais alto hoje fica por cima.
    for i, j in vizinhos(.8):
        a, b = min(de[i]), min(de[j])
        if niv[i] == niv[j] > 0 and (min(a, b), max(a, b)) in MESMO and any(math.dist((X[i], Z[i]), q) < 48 for q in MESMO[min(a, b), max(a, b)]): cruz.append((i, j) if (a if a in SOBE else b) == a else (j, i))
    # A ponte sobe de verdade no vão central, para os navios passarem: 60 m sobre a baía.
    alvo = np.where(na_ponte, 13 + 47 * suave(1900, 250, np.abs(X - VAO)), alvo); y = np.where(na_ponte, alvo, y)
    U, Lw = np.array(cruz).T; DL = np.maximum(np.hypot(X[I] - X[J], Z[I] - Z[J]), 1)
    peso = np.where(tun, 0, np.where(na_ponte, .05, np.where(niv > 0, .0008, .012))); g_ = np.zeros(N); np.add.at(g_, I, 1); np.add.at(g_, J, 1)
    tuneis = [(idx, np.r_[0, np.cumsum(np.hypot(np.diff(X[idx]), np.diff(Z[idx])))]) for t, idx in zip(tr, cam) if t[3]['tipo'] == 'tunel']
    def folga(idx, s, p, cs):
        """Passa pelo menos 8,4 m abaixo de cada rua que cruza por cima, com descida de até 13%."""
        for sc, a in cs: p = np.minimum(p, y[a] - 8.4 + .13 * np.maximum(0, np.abs(s - sc) - 12))
        p[0], p[-1] = y[idx[0]], y[idx[-1]]
        if cs: p[1:-1] = (p[:-2] + p[1:-1] * 2 + p[2:]) / 4
        return p
    def perfil(idx, s, fundo):
        """Dentro do túnel a pista vai reta de boca a boca; sob a cidade plana, mergulha até ficar abaixo das ruas."""
        r = y[idx[0]] + (y[idx[-1]] - y[idx[0]]) * s / s[-1]
        if fundo is None: return r
        q = min(max(185, (r.max() - fundo) * 1.5 / .09), s[-1] * .48); return r + (np.minimum(fundo, r) - r) * suave(0, q, np.minimum(s, s[-1] - s))
    piso = np.where(tun, -40., 3.4)
    for volta in range(9000):
        if volta % 100 == 0:
            for (idx, s), f_, cs in zip(tuneis, FUNDOS, CIMA): y[idx] = folga(idx, s, perfil(idx, s, f_), cs)
        if volta % 1000 == 999 and volta < 7000:   # onde a ladeira não cabe, o terreno manda menos e a rua ganha corte ou aterro
            r_ = np.abs(y[J] - y[I]) / DL > RAMPA * 1.03; q = np.zeros(N); q[I[r_]] = 1; q[J[r_]] = 1
            for _ in range(14): q = np.maximum(q, np.maximum(np.bincount(I, q[J], N), np.bincount(J, q[I], N)) > 0)
            peso = np.where(q > 0, peso * .3, peso)
        if volta % 100 == 0: y = relaxa(100, y, alvo, peso, g_, I, J, U, Lw, DL, piso, *COLADAS)
    for (idx, s), f_, cs in zip(tuneis, FUNDOS, CIMA): y[idx] = folga(idx, s, perfil(idx, s, f_), cs)
    return y, U, Lw, DL
VAO = -4300; na_ponte = np.zeros(N, bool)
for t, idx in zip(tr, cam):
    if t[3]['nome'].startswith('Ponte') and t[3]['nivel']: na_ponte[idx] = True
na_ponte &= costa(X, Z) < -60
COLADAS = (np.zeros(0, int), np.zeros(0, int)); SOLO4 = borra(SOLO, 4); alto_ = niv > 0
# Túneis sem morro por cima: descem abaixo das ruas. Dois que se cruzam ficam em profundidades diferentes.
FUNDOS, feitos, CIMA = [], [], []
_seg = cKDTree(np.c_[(X[I] + X[J]) / 2, (Z[I] + Z[J]) / 2])
for t, idx in zip(tr, cam):
    if t[3]['tipo'] != 'tunel': continue
    s_ = np.r_[0, np.cumsum(np.hypot(np.diff(X[idx]), np.diff(Z[idx])))]; c_ = np.maximum(no_grid(SOLO4, X[idx], Z[idx]), 3.6); r_ = c_[0] + (c_[-1] - c_[0]) * s_ / s_[-1]; m = (s_ > 70) & (s_ < s_[-1] - 70)
    cs = []
    for a, b, sa in zip(idx, idx[1:], s_):
        for q in _seg.query_ball_point(((X[a] + X[b]) / 2, (Z[a] + Z[b]) / 2), 14):
            c, d_ = I[q], J[q]
            if tun[c] or tun[d_] or c in (idx[0], idx[-1]) or d_ in (idx[0], idx[-1]) or not cruza((X[a], Z[a]), (X[b], Z[b]), (X[c], Z[c]), (X[d_], Z[d_])): continue
            if 60 < sa < s_[-1] - 60: cs.append((sa + 4, c))
            else: print('   rua rente à boca do túnel:', tr[next(iter(de[c]))][3]['nome'], round(X[c]), round(Z[c]))
    CIMA.append(cs)
    if m.sum() < 3 or np.mean(c_[m] - r_[m] > 9.5) > .6: FUNDOS.append(None); print('túnel', t[3]['nome'], round(s_[-1]), 'm, sob morro'); continue
    k = sum(any(cruza((X[a], Z[a]), (X[b], Z[b]), (X[c], Z[c]), (X[d_], Z[d_])) for a, b in zip(idx, idx[1:]) for c, d_ in zip(o, o[1:])) for o in feitos); feitos.append(idx)
    FUNDOS.append(float(c_[m].min()) - 10.5 - 8 * min(k, 1)); print('túnel', t[3]['nome'], round(s_[-1]), 'm, desce a', round(FUNDOS[-1], 1))
y, U, Lw, DL = resolve()
def coladas():
    q = np.array(sorted(cKDTree(np.c_[X, Z]).query_pairs(26))); a, b = q.T; ruim = set(zip(U, Lw)) | set(zip(Lw, U))
    m = (np.hypot(X[a] - X[b], Z[a] - Z[b]) < (larg[a] + larg[b]) * .78) & (np.abs(y[a] - y[b]) < 3.6) & ~tun[a] & ~tun[b] & ((niv[a] > 0) | (niv[b] > 0)); q = [(i, j) for i, j in q[m] if not de[i] & de[j] and (i, j) not in ruim]
    return np.array([i for i, _ in q], int), np.array([j for _, j in q], int)
COLADAS = coladas(); y, U, Lw, DL = resolve()
# Onde o viaduto desce, a rua comum que corre embaixo dele chega para o lado.
fixo = np.arange(N) < NP
fixo |= cKDTree(ARCOS).query(np.c_[X, Z])[0] < 16   # as voltas nas pontas são pequenas: empurradas, encolheriam até virar um degrau
for volta in range(3):
    base_xz = np.c_[X, Z]
    for _ in range(60):
        des = np.zeros((N, 2)); q = np.zeros(N)
        P_ = vizinhos(1.02); dy = np.abs(y[P_[:, 0]] - y[P_[:, 1]])
        for i, j in P_[(dy > .5) & (dy < 5)]:
            m, o = (i, j) if y[i] < y[j] else (j, i)
            if alto_[m] or fixo[m]: m, o = o, m
            if alto_[m] or fixo[m]: continue
            v = np.array([X[m] - X[o], Z[m] - Z[o]]); l = np.hypot(*v) or 1; falta = larg[m] + larg[o] + 2 - l
            if falta > 0: des[m] += v / l * falta * .5; q[m] += 1
        if not q.any(): break
        des[q > 0] /= q[q > 0, None]; P = np.c_[X, Z] + des
        for _ in range(2):
            s_ = np.zeros((N, 2)); np.add.at(s_, I, P[J]); np.add.at(s_, J, P[I]); g2 = np.bincount(np.r_[I, J], minlength=N)[:, None]; P = np.where(fixo[:, None] | alto_[:, None], P, P * .6 + s_ / g2 * .4)
        P = base_xz + np.clip(P - base_xz, -14, 14); X, Z = P[:, 0], P[:, 1]
    y, U, Lw, DL = resolve()
# Degraus que sobraram entre dois pontos muito juntos, em ladeira de morro: reparte com os vizinhos.
for _ in range(400):
    dy = y[J] - y[I]; e = np.where(tun[I] | tun[J], 0, np.sign(dy) * np.maximum(0, np.abs(dy) - .165 * DL)) * .4
    if not e.any(): break
    np.add.at(y, I, e * .5); np.add.at(y, J, -e * .5)
inc = np.abs(y[J] - y[I]) / DL
for k in np.argsort(-inc)[:12]: print('rampa %.0f%%' % (inc[k] * 100), tr[next(iter(de[I[k]] & de[J[k]]))][3]['nome'], tr[next(iter(de[I[k]] & de[J[k]]))][3]['tipo'], round(X[I[k]]), round(Z[I[k]]), y[I[k]].round(1), y[J[k]].round(1), 'vão', DL[k].round(1))
sep = y[U] - y[Lw]
# ---------------------------------------------------------------- 7. terreno assentado nas ruas
T = np.where(MAR > 0, np.minimum(SOLO, 3.4 + (SOLO - 3.4)), -8 + 11.4 * suave(-34, 4, MAR)); soma, pw, mx, teto = (np.zeros(T.shape) for _ in range(4)); teto += 1e9
alto = np.zeros(N, bool)
for t, idx in zip(tr, cam):
    if t[3]['nivel']: alto[idx[1:-1]] = True
for (i, j) in viz:
    if alto[i] or alto[j] or tun[i] or tun[j]: continue
    m = max(larg[i], larg[j]); R = m + 34; a0, a1 = int((min(X[i], X[j]) - R - TX0) // CEL), int((max(X[i], X[j]) + R - TX0) // CEL) + 2; b0, b1 = int((min(Z[i], Z[j]) - R - TZ0) // CEL), int((max(Z[i], Z[j]) + R - TZ0) // CEL) + 2
    q = np.s_[max(0, b0):b1, max(0, a0):a1]; gx, gz = GX[q], GZ[q]; ex, ez = X[j] - X[i], Z[j] - Z[i]; l2 = ex * ex + ez * ez; s = np.clip(((gx - X[i]) * ex + (gz - Z[i]) * ez) / l2, 0, 1)
    d_ = np.hypot(gx - X[i] - ex * s, gz - Z[i] - ez * s); h = y[i] + (y[j] - y[i]) * s; w = 1 - suave(m + 6, m + 32, d_); w6 = w ** 8; soma[q] += w6 * h; pw[q] += w6; mx[q] = np.maximum(mx[q], w)
    teto[q] = np.where(d_ < m + 15, np.minimum(teto[q], h - .35 + .22 * np.maximum(0, d_ - m - 6)), teto[q])
media = np.where(pw > 0, soma / np.maximum(pw, 1e-30), T); T = T * (1 - mx) + (media - .35) * mx; T = np.minimum(T, teto)
# sobre os túneis há sempre morro; na boca, o jogo abre o buraco
for t, idx in zip(tr, cam):
    if t[3]['tipo'] != 'tunel': continue
    s_ = np.r_[0, np.cumsum(np.hypot(np.diff(X[idx]), np.diff(Z[idx])))]
    for k in range(len(idx)):
        if min(s_[k], s_[-1] - s_[k]) < 16: continue
        i = idx[k]; q = np.s_[int((Z[i] - TZ0) // CEL) - 2:int((Z[i] - TZ0) // CEL) + 4, int((X[i] - TX0) // CEL) - 2:int((X[i] - TX0) // CEL) + 4]; d_ = np.hypot(GX[q] - X[i], GZ[q] - Z[i])
        T[q] = np.where((d_ < t[3]['meia'] + 12) & (mx[q] < .97), np.maximum(T[q], y[i] + 9.5), T[q])

# conferência: em nenhum ponto da pista o terreno pode passar do asfalto
PX, PZ, PY = [], [], []
for t, idx in zip(tr, cam):
    if t[3]['tipo'] == 'tunel': continue
    a = np.c_[X[idx], Z[idx], y[idx]]; s_ = np.r_[0, np.cumsum(np.hypot(*np.diff(a[:, :2], axis=0).T))]; q = np.arange(0, s_[-1], 3.); p = np.c_[[np.interp(q, s_, a[:, c]) for c in range(3)]].T; d_ = np.gradient(p[:, :2], axis=0) if len(p) > 1 else np.zeros((len(p), 2)); d_ /= np.maximum(np.hypot(*d_.T), 1e-6)[:, None]
    for l in (-1, -.5, 0, .5, 1): PX += list(p[:, 0] - d_[:, 1] * l * t[3]['meia']); PZ += list(p[:, 1] + d_[:, 0] * l * t[3]['meia']); PY += list(p[:, 2] - (1.2 if t[3]['nivel'] else 0))
PX, PZ, PY = map(np.array, (PX, PZ, PY)); i_, j_ = ((PX - TX0) // CEL).astype(int), ((PZ - TZ0) // CEL).astype(int); fx, fz = (PX - TX0) / CEL - i_, (PZ - TZ0) / CEL - j_
for _ in range(40):
    a, b, c, d_ = T[j_, i_], T[j_, i_ + 1], T[j_ + 1, i_], T[j_ + 1, i_ + 1]; h = np.where(fx + fz <= 1, a + (b - a) * fx + (c - a) * fz, d_ + (c - d_) * (1 - fx) + (b - d_) * (1 - fz)); f = h - (PY - .2); r_ = f > 0
    if not r_.any(): break
    for dj, di in ((0, 0), (0, 1), (1, 0), (1, 1)): q = np.zeros_like(T); np.maximum.at(q, (j_[r_] + dj, i_[r_] + di), f[r_]); T = T - q * .7

# ---------------------------------------------------------------- 8. prédios de verdade, como caixas
def caixa_minima(p):
    p = np.array(p); m = None
    for a, b in zip(p, p[1:]):
        l = math.dist(a, b)
        if l < 1: continue
        u = (b - a) / l; w = np.array([-u[1], u[0]]); s, t = p @ u, p @ w; ar_ = np.ptp(s) * np.ptp(t)
        if m is None or ar_ < m[0]: c = u * (s.max() + s.min()) / 2 + w * (t.max() + t.min()) / 2; m = (ar_, c[0], c[1], np.ptp(t), np.ptp(s), math.atan2(u[0], u[1]))
    return m
predios = []
for w in le('predios'):
    p = [xz(q) for q in w['geometry']]
    if len(p) < 4: continue
    m = caixa_minima(p)
    if not m or m[0] < 90 or min(m[3], m[4]) < 7 or not (TX0 + 40 < m[1] < TX0 + TNX * CEL - 40 and TZ0 + 40 < m[2] < TZ0 + TNZ * CEL - 40): continue
    a = np.array(p); area = abs(np.dot(a[:-1, 0], a[1:, 1]) - np.dot(a[1:, 0], a[:-1, 1])) / 2; t = w['tags']; an = t.get('building:levels', ''); h = float(an) * 3.2 if an.replace('.', '').isdigit() else 0
    if area / m[0] < .45: continue
    predios.append([round(m[1], 1), round(m[2], 1), round(m[3], 1), round(m[4], 1), round(m[5], 3), round(h, 1)])
verde = Image.new('1', (TNX, TNZ)); dv = ImageDraw.Draw(verde)
for w in le('verde'):
    p = [((a - TX0) / CEL, (b - TZ0) / CEL) for a, b in (xz(q) for q in w['geometry'] if q)]
    if len(p) > 2: dv.polygon(p, fill=1)

# Morros vistos de longe: o ponto mais alto de cada quadrado de 96 m, sem o alisamento do terreno de perto.
LCEL = 96; lx, lz = TNX * CEL // LCEL + 1, TNZ * CEL // LCEL + 1; fx_, fz_ = np.meshgrid(TX0 + np.arange((lx - 1) * 4 + 1) * LCEL / 4, TZ0 + np.arange((lz - 1) * 4 + 1) * LCEL / 4)
alto_l = np.where(costa(fx_, fz_) > 10, np.maximum(altura(fx_, fz_), pao(fx_, fz_)), 0); LONGE = ndimage.maximum_filter(alto_l, 3)[::4, ::4]

b64 = lambda a: base64.b64encode(a.tobytes()).decode()
saida = dict(nome='Niterói real', credito='Ruas e prédios: © colaboradores do OpenStreetMap (ODbL). Relevo: Terrain Tiles (Mapzen, SRTM).',
    grade=[TX0, TZ0, TNX, TNZ], lugares={k: nid[v] for k, v in APELIDO.items()},
    nos=[[round(X[i], 1), round(Z[i], 1), round(y[i], 2)] for i in range(NP)],
    trechos=[dict(a=nid[t[0]], b=nid[t[1]], tipo=t[3]['tipo'], nome=t[3]['nome'], faixas=t[3]['faixas'], meia=round(t[3]['meia'], 1), mao=int(t[3]['mao']), alto=int(t[3]['nivel'] > 0), pts=[[round(X[i], 1), round(Z[i], 1), round(y[i], 2)] for i in idx]) for t, idx in zip(tr, cam)],
    alturas=b64(np.round(T * 20).astype('<i2')), verde=b64(np.packbits(np.asarray(verde, dtype=bool), axis=1, bitorder='little')), predios=predios,
    longe=dict(cel=LCEL, nx=lx, nz=lz, h=b64(np.round(LONGE).astype('<u2'))))
if __name__ == '__main__':
    pathlib.Path('src/city/niteroi.json').write_text(json.dumps(saida, ensure_ascii=False, separators=(',', ':')), encoding='utf8', newline='\n')
    km = collections.Counter()
    for t in tr: km[t[3]['tipo'] + (' (alto)' if t[3]['nivel'] else '')] += compr(t[2]) / 1000
    print('cruzamentos', NP, 'trechos', len(tr), 'km', round(sum(km.values()), 1), {k: round(v, 1) for k, v in km.items()}); print('trechos com menos de 40 m:', sum(compr(t[2]) < 40 for t in tr), ' mais curto', round(min(compr(t[2]) for t in tr)))
    print('lugares longe do pedido:', {k: round(math.dist(pos[v], LUGARES[k])) for k, v in APELIDO.items() if k in LUGARES and math.dist(pos[v], LUGARES[k]) > 120})
    print('rampa máxima %.1f%%, acima de 9%%: %d; cruzamentos em desnível: %d, folga mínima %.1f m, abaixo de 5 m: %d' % (inc.max() * 100, (inc > .09).sum(), len(U), sep.min(), (sep < 5).sum())); print('altura das ruas', y.min().round(1), y.max().round(1), 'prédios', len(predios), 'arquivo MB', round(pathlib.Path('src/city/niteroi.json').stat().st_size / 1e6, 2))
    E_ = .2; W = Image.new('RGB', (int(TNX * CEL * E_), int(TNZ * CEL * E_))); q = lambda a, b: ((a - TX0) * E_, (b - TZ0) * E_)
    TT = np.clip((T + 4) / 60, 0, 1); f = Image.fromarray(np.uint8(np.dstack([np.where(T < 0, 60, 110 + 120 * TT), np.where(T < 0, 130, 130 + 80 * TT), np.where(T < 0, 170, 110 + 60 * TT)]))).resize((int((TNX + 1) * CEL * E_), int((TNZ + 1) * CEL * E_))); W.paste(f, tuple(int(v) for v in q(TX0, TZ0))); d = ImageDraw.Draw(W)
    for t, idx in sorted(zip(tr, cam), key=lambda k: k[0][3]['nivel']):
        p = [q(X[i], Z[i]) for i in idx]; c = {'rodovia': '#e0532b', 'alca': '#ffb27a', 'expressa': '#ffd23b', 'avenida': '#8fe08a', 'rua': '#d7e6ff', 'tunel': '#00d5e0'}[t[3]['tipo']]
        d.line(p, fill='black' if t[3]['nivel'] else '#555', width=int(t[3]['meia'] * 2 * E_ + 5)); d.line(p, fill=c, width=int(t[3]['meia'] * 2 * E_ + 2))
        if t[3]['mao']: (ax, az), (bx, bz) = p[len(p) // 2 - 1], p[len(p) // 2]; 0; d.line([(ax, az), (bx, bz)], fill='black', width=2)
        k = idx[len(idx) // 2]
        if y[k] - no_grid(T, X[k:k + 1], Z[k:k + 1])[0] > 3: d.text(q(X[k], Z[k]), f'{y[k]:.0f}', fill='red')
    for n in range(NP): a, b = q(X[n], Z[n]); d.ellipse([a - 2, b - 2, a + 2, b + 2], fill='blue')
    W.save('artifacts/mapa.png')
