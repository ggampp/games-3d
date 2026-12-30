"""Ruas de bairro: põe todas as ruas residenciais de um lugar por cima da malha principal, que não muda.
Uso: PYTHONUTF8=1 python scripts/prepara_bairros.py   -> src/city/niteroi.json   (depois de prepara_mapa.py e antes de prepara_predios.py)
Uma rua que chega numa avenida ganha ali um cruzamento: a avenida é partida em dois trechos, o primeiro no lugar do antigo e o resto no fim da lista."""
import base64, collections, json, math, pathlib, sys
import numpy as np
from scipy.spatial import cKDTree
from baixa_mapa import CEL, KX, KZ, LAT, LON, PARTES, RAIZ, TNX, TNZ, TX0, TZ0
# x de, x até, z de, z até. Bairro novo entra aqui. PREDIOS: os que não são só de casas.
BAIRROS = {'Piratininga': (900, 5480, 6560, 8560), 'Icaraí e Santa Rosa': (-330, 2250, 1480, 3080), 'Centro e Ingá': (-2300, -10, -560, 2820), 'São Francisco e Charitas': (400, 3150, 3080, 5950)}; PREDIOS = {'Icaraí e Santa Rosa', 'Centro e Ingá'}
MEIA, PASSO, RAMPA, CURTO, INGREME = 4.4, 9., .12, 22., .175   # meia largura, metros entre pontos, ladeira desejada, menor trecho, ladeira que não entra
ARQ = pathlib.Path('src/city/niteroi.json'); m = json.loads(ARQ.read_text(encoding='utf8'))
if any(t['tipo'] == 'local' for t in m['trechos']): sys.exit('Este mapa já tem ruas de bairro: rode prepara_mapa.py antes.')
xz = lambda p: ((p['lon'] - LON) * KX, -(p['lat'] - LAT) * KZ)
suave = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
T = np.frombuffer(base64.b64decode(m['alturas']), '<i2').reshape(TNZ + 1, TNX + 1) / 20
def solo(x, z):
    u, v = np.clip((np.asarray(x) - TX0) / CEL, 0, TNX - .001), np.clip((np.asarray(z) - TZ0) / CEL, 0, TNZ - .001); i, j = u.astype(int), v.astype(int); a, b = u - i, v - j
    return (T[j, i] * (1 - a) + T[j, i + 1] * a) * (1 - b) + (T[j + 1, i] * (1 - a) + T[j + 1, i + 1] * a) * b
dentro = lambda c: any(a <= c[0] <= b and u <= c[1] <= v for a, b, u, v in BAIRROS.values())

# ---------------------------------------------------------------- malha principal por perto
B = [(k, np.array(t['pts'])) for k, t in enumerate(m['trechos']) if t['tipo'] not in ('tunel', 'rodovia') and any(dentro(p) for p in t['pts'])]
arco = {k: np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))] for k, p in B}
def na_via(c, lim=99.):
    """O ponto da malha principal mais perto: distância até o eixo, trecho e quanto se andou nele."""
    r = (lim, None, 0.)
    for k, p in B:
        A, D = p[:-1, :2], np.diff(p[:, :2], axis=0); l2 = (D ** 2).sum(1); t = np.clip(((np.array(c) - A) * D).sum(1) / l2, 0, 1); d = np.hypot(*(A + D * t[:, None] - c).T); i = int(d.argmin())
        if d[i] < r[0]: r = (float(d[i]), k, float(arco[k][i] + t[i] * math.sqrt(l2[i])))
    return r
def ponto(k, s): p = dict(B)[k]; return tuple(float(np.interp(s, arco[k], p[:, c])) for c in range(3))

# ---------------------------------------------------------------- ruas residenciais, ponto a ponto
def ruas():
    r = {}
    for q in PARTES:
        for e in json.load(open(RAIZ / q / 'ruas.json', encoding='utf8'))['elements']: r.setdefault(e['id'], e)
    return list(r.values())
pos, ar, grandes = {}, [], set()
for w in ruas():
    t = w['tags']; g = [xz(p) for p in w['geometry']]
    if t['highway'] not in ('residential', 'living_street', 'unclassified'): grandes.update(w['nodes']); continue
    if t.get('tunnel'): continue
    d = dict(nome=t.get('name', 'Rua sem nome'), alto='bridge' in t)
    for a, b, p, q in zip(w['nodes'], w['nodes'][1:], g, g[1:]):
        if dentro(p) and dentro(q) and math.dist(p, q) > .05: pos[a], pos[b] = p, q; ar.append((a, b, d))
print('segmentos residenciais', len(ar), 'km', round(sum(math.dist(pos[a], pos[b]) for a, b, _ in ar) / 1000, 1))
# Emenda na malha principal: o que cai no asfalto dela, ou terminava numa das pistas que o jogo juntou, vai para o eixo.
perto = {n: na_via(p) for n, p in pos.items()}; g_ = collections.Counter(n for a, b, _ in ar for n in (a, b))
def emenda(n):
    d, k, s = perto[n]
    if k is None: return False
    return d < m['trechos'][k]['meia'] + 1.5 or (n in grandes and d < 60) or (g_[n] == 1 and d < m['trechos'][k]['meia'] + 9)
presa = {n: perto[n][1:] for n in pos if emenda(n)}
novo = -1; fila = []
for a, b, d in ar:
    # Os dois pontos presos: ou o pedaço corre dentro da própria avenida, ou é uma rua reta de uma avenida à outra.
    if a in presa and b in presa:
        c = ((pos[a][0] + pos[b][0]) / 2, (pos[a][1] + pos[b][1]) / 2); d_, k_, _ = na_via(c)
        if k_ is None or d_ > m['trechos'][k_]['meia'] + 6: fila.append((a, b, d))
        continue
    # Atravessa o eixo da avenida sem ter um ponto nela? Ganha um.
    if a not in presa and b not in presa and min(perto[a][0], perto[b][0]) < 60 and perto[a][1] is not None:
        L = math.dist(pos[a], pos[b]); n = max(2, int(L / 2)); pts = [(pos[a][0] + (pos[b][0] - pos[a][0]) * i / n, pos[a][1] + (pos[b][1] - pos[a][1]) * i / n) for i in range(n + 1)]; q = min(((na_via(p), p) for p in pts), key=lambda v: v[0][0])
        if q[0][0] < 2.5: pos[novo] = q[1]; presa[novo] = q[0][1:]; fila += [(a, novo, d), (novo, b, d)]; novo -= 1; continue
    fila.append((a, b, d))
ar = fila
# Cada emenda vira um cruzamento: o que já existe na ponta do trecho, ou um novo, um para cada 30 m.
cruz, onde = {}, {}   # nome do cruzamento -> (trecho, metros) ; ponto -> cruzamento
for k in {v[0] for v in presa.values()}:
    t = m['trechos'][k]; L = arco[k][-1]; l = sorted((s, n) for n, (q, s) in presa.items() if q == k); grupo = []
    for s, n in l:
        if s < 24 or L - s < 24: onde[n] = ('no', t['a'] if s < 24 else t['b']); continue
        if grupo and s - grupo[-1][0][0] < 30: grupo[-1].append((s, n))
        else: grupo.append([(s, n)])
    for q in grupo:
        s = float(np.clip(np.mean([v for v, _ in q]), 24, L - 24)); c = ('via', k, round(s, 1)); cruz[c] = (k, s)
        for _, n in q: onde[n] = c
nome = lambda n: onde.get(n, n)
P = {n: p for n, p in pos.items() if n not in onde}
for c in set(onde.values()): P[c] = tuple(m['nos'][c[1]][:2]) if c[0] == 'no' else ponto(*cruz[c])[:2]
tr = [[nome(a), nome(b), [P[nome(a)], P[nome(b)]], dict(d)] for a, b, d in ar]; tr = [t for t in tr if t[0] != t[1]]
fixo = lambda n: isinstance(n, tuple)
compr = lambda p: sum(math.dist(a, b) for a, b in zip(p, p[1:]))

# ---------------------------------------------------------------- de esquina a esquina
def vizinhos():
    v = collections.defaultdict(list)
    for i, t in enumerate(tr): v[t[0]].append(i); v[t[1]].append(i)
    return v
def junta():
    global tr
    mudou = True
    while mudou:
        mudou = False; morto = set()
        for n, l in vizinhos().items():
            if fixo(n) or len(l) != 2 or l[0] == l[1] or morto & set(l): continue
            A, C = tr[l[0]], tr[l[1]]
            if A[3]['alto'] != C[3]['alto']: continue
            if A[1] != n: A = [A[1], A[0], A[2][::-1], A[3]]
            if C[0] != n: C = [C[1], C[0], C[2][::-1], C[3]]
            if A[0] == C[1]: continue
            d = dict(A[3] if (compr(A[2]) >= compr(C[2])) == (A[3]['nome'] != 'Rua sem nome') or C[3]['nome'] == 'Rua sem nome' else C[3]); tr[l[0]] = [A[0], C[1], A[2] + C[2][1:], d]; tr[l[1]] = None; morto |= set(l); mudou = True
        tr = [t for t in tr if t]
def encolhe():
    global tr
    while True:
        c = [t for t in tr if compr(t[2]) < CURTO and not t[3]['alto']]
        if not c: return
        t = min(c, key=lambda t: compr(t[2])); a, b = t[:2]; tr = [q for q in tr if q is not t]
        if fixo(a) and fixo(b): continue
        if fixo(b): a, b = b, a
        if not fixo(a): P[a] = tuple((np.array(P[a]) + P[b]) / 2)
        for q in tr:
            for e, i in ((0, 0), (1, -1)):
                if q[e] in (a, b): q[e] = a; q[2] = list(q[2]); q[2][i] = P[a]
        tr = [q for q in tr if q[0] != q[1] or compr(q[2]) > 140]
def repetidas():
    """Duas ruas entre as mesmas esquinas, coladas uma na outra, viram uma."""
    global tr
    por = collections.defaultdict(list)
    for t in tr: por[frozenset(t[:2])].append(t)
    fora = [t for l in por.values() for i, t in enumerate(l) if any(max(min(math.dist(p, q) for q in o[2]) for p in t[2]) < 14 for o in l[:i])]; tr = [t for t in tr if not any(t is f for f in fora)]
for _ in range(3): junta(); encolhe(); repetidas()
junta()
# Só o que se alcança a partir da malha principal; beco sem saída fica, se não for só um toco.
while True:
    v = vizinhos(); r = [t for t in tr if compr(t[2]) > 34 or all(fixo(n) or len(v[n]) > 1 for n in t[:2])]
    if len(r) == len(tr): break
    tr = r; junta()
def alcanca():
    v = vizinhos(); visto = {n for n in v if fixo(n)}; f = list(visto)
    while f:
        for i in v[f.pop()]:
            for n in tr[i][:2]:
                if n not in visto: visto.add(n); f.append(n)
    return [t for t in tr if t[0] in visto], [t for t in tr if t[0] not in visto]
tr, sobra = alcanca()

# ---------------------------------------------------------------- pontos e altura das ruas novas
def reamostra(p, n): s = np.r_[0, np.cumsum([math.dist(a, b) for a, b in zip(p, p[1:])])]; q = np.linspace(0, s[-1], n); a = np.array(p); return np.c_[np.interp(q, s, a[:, 0]), np.interp(q, s, a[:, 1])]
TUN = np.array([p for t in m['trechos'] if t['tipo'] == 'tunel' for p in t['pts']]).reshape(-1, 3)
def resolve(tr, no):
    """Pontos de cada rua e a altura deles: perto do chão, presa nas avenidas e sem passar da ladeira máxima, quando dá."""
    X, Z, Y0, ido, cam, viz = [], [], [], {}, [], []
    def indice(n):
        if n not in ido: ido[n] = len(X); q = no(n); X.append(q[0]); Z.append(q[1]); Y0.append(q[2])
        return ido[n]
    for t in tr:
        a = reamostra(t[2], max(3, round(compr(t[2]) / PASSO) + 1))
        for n in range(60):   # cotovelo vira curva: a calçada de dentro não pode cair na pista
            d = np.diff(a, axis=0); w = np.arctan2(d[:, 1], d[:, 0]); g = np.abs((np.diff(w) + np.pi) % (2 * np.pi) - np.pi)
            if n > 1 and (not len(g) or g.max() < .36): break
            a[1:-1] = a[1:-1] * .5 + (a[:-2] + a[2:]) * .25
        ids = [indice(t[0])]
        for x, z in a[1:-1]: ids.append(len(X)); X.append(x); Z.append(z); Y0.append(None)
        ids.append(indice(t[1])); cam.append(ids); viz += list(zip(ids, ids[1:]))
    X, Z = np.array(X), np.array(Z); I, J = np.array(viz).T; preso = np.array([v is not None for v in Y0]); piso = np.full(len(X), 3.4)
    if len(TUN): d, i = cKDTree(TUN[:, :2]).query(np.c_[X, Z]); piso = np.where(d < 18, np.maximum(piso, TUN[i, 2] + 7), piso)   # por cima da boca do túnel
    alvo = np.maximum(solo(X, Z) + .35, piso + .1)
    alvo = np.where(preso, np.array([v or 0 for v in Y0]), alvo); y = alvo.copy(); DL = np.maximum(np.hypot(X[I] - X[J], Z[I] - Z[J]), 1); gr = np.bincount(np.r_[I, J], minlength=len(X))
    for _ in range(1500):
        s = np.bincount(I, y[J], len(X)) + np.bincount(J, y[I], len(X)); y = np.where(preso, alvo, y + (s / gr - y) * .5 + (alvo - y) * .05)
        dy = y[J] - y[I]; e = np.sign(dy) * np.maximum(0, np.abs(dy) - RAMPA * DL) * .3; y = y + np.where(preso, 0, np.bincount(I, e, len(X)) - np.bincount(J, e, len(X))); y = np.where(preso, alvo, np.maximum(y, piso))
    return X, Z, y, ido, cam, I, J, DL

# Ladeira que nem assim cabe num carro é escada ou viela de morro: sai a pior, e a conta é refeita.
ingreme = []
while True:
    _, _, y, _, cam, *_ = q = resolve(tr, lambda n: (m['nos'][n[1]] if n[0] == 'no' else ponto(*cruz[n])) if fixo(n) else (*P[n], None)); X, Z = q[:2]
    pior = [max(abs(y[b] - y[a]) / max(1, math.hypot(X[a] - X[b], Z[a] - Z[b])) for a, b in zip(c, c[1:])) for c in cam]; k = int(np.argmax(pior))
    if pior[k] <= INGREME: break
    ingreme.append((tr[k][3]['nome'], round(pior[k], 2))); del tr[k]; tr, s = alcanca(); sobra += s; junta()
print('íngremes demais:', ingreme)
print('trechos', len(tr), 'km', round(sum(compr(t[2]) for t in tr) / 1000, 1), 'sem ligação com o resto:', len(sobra), collections.Counter(t[3]['nome'] for t in sobra).most_common(6))

# ---------------------------------------------------------------- parte as avenidas nos cruzamentos novos
usados = {n for t in tr for n in t[:2]}; idn = {n: n[1] for n in usados if n[0:1] == ('no',)} if False else {n: n[1] for n in usados if fixo(n) and n[0] == 'no'}
corte = collections.defaultdict(list)
for n in usados:
    if fixo(n) and n[0] == 'via': corte[n[1]].append((cruz[n][1], n))
for k, l in sorted(corte.items()):
    t = m['trechos'][k]; pts = np.array(t['pts']); l.sort(); ini, fim, partes = 0., arco[k][-1], []
    for s, n in l: x, z, y = ponto(k, s); idn[n] = len(m['nos']); m['nos'].append([round(x, 1), round(z, 1), round(y, 2)])
    cs = [(0., t['a'])] + [(s, idn[n]) for s, n in l] + [(fim, t['b'])]
    for (s0, a), (s1, b) in zip(cs, cs[1:]):
        q = [list(ponto(k, s0))] + [list(p) for p, s in zip(pts.tolist(), arco[k]) if s0 + 2 < s < s1 - 2] + [list(ponto(k, s1))]; partes.append(dict(t, a=a, b=b, pts=[[round(x, 1), round(z, 1), round(y, 2)] for x, z, y in q]))
    m['trechos'][k] = partes[0]; m['trechos'] += [dict(q, corte=1) for q in partes[1:]]

# Partida, cada parte da avenida ganha o nome de verdade daquele trecho: a volta inteira de Piratininga levava um nome só.
GR = [(np.array([xz(p) for p in w['geometry']]), w['tags']['name']) for w in ruas() if w['tags']['highway'] not in ('residential', 'living_street', 'unclassified') and w['tags'].get('name') and any(dentro(xz(p)) for p in w['geometry'])]
def nome_real(t):
    votos = collections.Counter()
    for x, z, _ in t['pts'][1:-1:2] or t['pts']:
        d, n = min((float(np.hypot(*(a[:-1] + np.diff(a, axis=0) * np.clip((((x, z) - a[:-1]) * np.diff(a, axis=0)).sum(1) / np.maximum((np.diff(a, axis=0) ** 2).sum(1), .01), 0, 1)[:, None] - (x, z)).T).min()), n) for a, n in GR)
        if d < 32: votos[n] += 1
    return votos.most_common(1)[0][0] if votos else t['nome']
for k in corte: m['trechos'][k]['nome'] = nome_real(m['trechos'][k])
for t in m['trechos']:
    if t.get('corte'): t['nome'] = nome_real(t)
print('nomes das avenidas partidas:', collections.Counter(t['nome'] for t in m['trechos'] if t.get('corte')))

# ---------------------------------------------------------------- ruas novas no mapa
for n in usados:
    if n not in idn: idn[n] = len(m['nos']); m['nos'].append([round(P[n][0], 1), round(P[n][1], 1), None])
X, Z, y, ido, cam, I, J, DL = resolve(tr, lambda n: m['nos'][idn[n]])
inc = np.abs(y[J] - y[I]) / DL; print('ladeira máxima %.0f%%, acima de 14%%: %d de %d' % (inc.max() * 100, (inc > .14).sum(), len(inc)))
for n, i in ido.items():
    if m['nos'][idn[n]][2] is None: m['nos'][idn[n]][2] = round(float(y[i]), 2)
for t, ids in zip(tr, cam): m['trechos'].append(dict(a=idn[t[0]], b=idn[t[1]], tipo='local', nome=t[3]['nome'], faixas=1, meia=MEIA, mao=0, alto=int(t[3]['alto']), pts=[[round(float(X[i]), 1), round(float(Z[i]), 1), round(float(y[i]), 2)] for i in ids]))

# ---------------------------------------------------------------- terreno assentado embaixo delas, sem mexer no das avenidas
GX, GZ = np.meshgrid(TX0 + np.arange(TNX + 1) * CEL, TZ0 + np.arange(TNZ + 1) * CEL); soma, pw, mx = (np.zeros(T.shape) for _ in range(3)); T = T.copy(); antes = T.copy()
for t, ids in zip(tr, cam):
    if t[3]['alto']: continue
    for i, j in zip(ids, ids[1:]):
        R = MEIA + 26; q = np.s_[int((min(Z[i], Z[j]) - R - TZ0) // CEL):int((max(Z[i], Z[j]) + R - TZ0) // CEL) + 2, int((min(X[i], X[j]) - R - TX0) // CEL):int((max(X[i], X[j]) + R - TX0) // CEL) + 2]
        ex, ez = X[j] - X[i], Z[j] - Z[i]; s = np.clip(((GX[q] - X[i]) * ex + (GZ[q] - Z[i]) * ez) / (ex * ex + ez * ez), 0, 1); d = np.hypot(GX[q] - X[i] - ex * s, GZ[q] - Z[i] - ez * s); h = y[i] + (y[j] - y[i]) * s; w = 1 - suave(MEIA + 8, MEIA + 25, d); w6 = w ** 6; soma[q] += w6 * h; pw[q] += w6; mx[q] = np.maximum(mx[q], w)
base = np.concatenate([p[:, :2] for _, p in B]); larg = np.concatenate([np.full(len(p), m['trechos'][k]['meia']) for k, p in B]); perto_b, qual = cKDTree(base).query(np.c_[GX.ravel(), GZ.ravel()], distance_upper_bound=60); perto_b = perto_b.reshape(T.shape); lb = np.r_[larg, 0][qual].reshape(T.shape)
mx *= np.where(np.isfinite(perto_b), suave(lb + 5, lb + 22, perto_b), 1); T = T * (1 - mx) + (np.where(pw > 0, soma / np.maximum(pw, 1e-30), T) - .3) * mx
PX, PZ, PY = [], [], []
for t, ids in zip(tr, cam):
    if t[3]['alto']: continue
    a = np.c_[X[ids], Z[ids], y[ids]]; s = np.r_[0, np.cumsum(np.hypot(*np.diff(a[:, :2], axis=0).T))]; q = np.arange(0, s[-1], 3.); p = np.c_[[np.interp(q, s, a[:, c]) for c in range(3)]].T; d = np.gradient(p[:, :2], axis=0); d /= np.hypot(*d.T)[:, None] + 1e-9
    for l in (-1, 0, 1): PX += list(p[:, 0] - d[:, 1] * l * MEIA); PZ += list(p[:, 1] + d[:, 0] * l * MEIA); PY += list(p[:, 2])
PX, PZ, PY = map(np.array, (PX, PZ, PY)); i_, j_ = ((PX - TX0) // CEL).astype(int), ((PZ - TZ0) // CEL).astype(int); fx, fz = (PX - TX0) / CEL - i_, (PZ - TZ0) / CEL - j_
for _ in range(60):
    a, b, c, d = T[j_, i_], T[j_, i_ + 1], T[j_ + 1, i_], T[j_ + 1, i_ + 1]; h = np.where(fx + fz <= 1, a + (b - a) * fx + (c - a) * fz, d + (c - d) * (1 - fx) + (b - d) * (1 - fz)); f = h - (PY - .15); r = f > 0
    if not r.any(): break
    for dj, di in ((0, 0), (0, 1), (1, 0), (1, 1)): q = np.zeros_like(T); np.maximum.at(q, (j_[r] + dj, i_[r] + di), f[r]); T = T - q * .7
print('terreno: quadrados mexidos', int((np.abs(T - antes) > .05).sum()), 'pontos ainda acima do asfalto', int(r.sum()))
m['alturas'] = base64.b64encode(np.round(T * 20).astype('<i2').tobytes()).decode(); m['bairros'] = [[*q, int(n in PREDIOS)] for n, q in BAIRROS.items()]
ARQ.write_text(json.dumps(m, ensure_ascii=False, separators=(',', ':')), encoding='utf8', newline='\n')
print('nós', len(m['nos']), 'trechos', len(m['trechos']), 'MB', round(ARQ.stat().st_size / 1e6, 2))
