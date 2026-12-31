"""Acabamento das fichas, no Blender (sem janela): lê o GLB que o Sculta fez, com uma peça por objeto, e grava o do jogo.
Uso: blender -b --factory-startup --python acabar.py -- <pasta dos GLB> <pasta de saída> [nomes...]
- cada tábua, pau ou pano recebe a textura no sentido do veio (ou da queda, em telhado), com começo sorteado;
- as faces são cortadas onde o ladrilho do atlas acaba, e tudo vira uma malha só, com um material;
- a segunda UV espalha manchas grandes de sujeira (sujeira.webp), que escorrem para baixo, sem repetir junto com o ladrilho;
- a cor do vértice guarda a sombra dos cantos, o barro perto do chão, o limo do que olha para o céu e a diferença de tom entre uma tábua e outra;
- a palha ganha franja na beira;
- prego, arame, amarração e outras miudezas vão para uma segunda malha, que o jogo só desenha de perto e sem sombra;
- as peças solido*, caminho* e tiro* viram caixas de colisão em objetos.json."""
import bpy, sys, os, json, struct, math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ladrilhos import L, LUGAR, COLUNAS, LINHAS, BORDA
ENTRA, SAI, *SO = sys.argv[sys.argv.index('--') + 1:]
QUEDA = ('palha', 'palha_verde', 'zinco', 'lona_azul', 'lona_preta', 'lona_verde', 'lona_laranja', 'lona_branca', 'zinco_liso', 'camuflado', 'carne')
VEIO = ('madeira', 'madeira_velha', 'casca', 'corda')
SOBE = {'voadeira': .15}  # quanto cada um sobe: o fundo do barco fica rente à água e ao chão
GASTA = ('madeira', 'madeira_velha', 'metal_cinza', 'metal_verde', 'metal_amarelo', 'metal_vermelho', 'metal_preto', 'plastico_azul', 'plastico_branco', 'plastico_verde', 'ferrugem')
TINGE = {'madeira_pintada': ('madeira_velha', (.50, .92, .90))}  # o mesmo ladrilho com outra tinta: a cor vai no vértice
MOLHADO = ('agua_suja', 'agua_verde', 'vidro')


def ler(caminho):
    """[(nome, material, vértices, triângulos)] no espaço da ficha (Z para cima)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=caminho)
    out = []
    for o in bpy.context.scene.objects:
        if o.type != 'MESH': continue
        me = o.data; me.calc_loop_triangles(); M = np.array(o.matrix_world)
        v = np.array([p.co for p in me.vertices]) @ M[:3, :3].T + M[:3, 3]
        t = np.array([q.vertices for q in me.loop_triangles])
        if np.linalg.det(M[:3, :3]) < 0: t = t[:, ::-1]
        _, first, inv = np.unique(np.round(v, 5), axis=0, return_index=True, return_inverse=True)
        t = inv.ravel()[t]; v = v[first]
        t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
        nome = o.name.split('.')[0]
        mat = me.materials[0].name.split('.')[0] if me.materials and me.materials[0] else ''
        out.append((nome, mat, v, t))
    return out


def soltos(v, t):
    """Separa os pedaços que não se tocam."""
    pai = np.arange(len(v))
    def raiz(i):
        while pai[i] != i: pai[i] = pai[pai[i]]; i = pai[i]
        return i
    for a, b, c in t: pai[raiz(a)] = raiz(b); pai[raiz(b)] = raiz(c)
    g = np.array([raiz(i) for i in range(len(v))])[t[:, 0]]
    for k in np.unique(g):
        q = t[g == k]; u, inv = np.unique(q, return_inverse=True)
        yield v[u], inv.reshape(-1, 3)


def caixa(v, t):
    """Tamanho, centro e giro da caixa que envolve o pedaço, alinhada com as faces dele."""
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); a = np.linalg.norm(n, axis=1); n = n[a > 1e-9] / a[a > 1e-9][:, None]
    z = max(n, key=lambda q: abs(q[2])); z = z * np.sign(z[2])
    lado = [q for q in n if abs(q @ z) < .02]
    x = max(lado, key=lambda q: abs(q[0])) if lado else np.array([1., 0, 0]); x = x * np.sign(x[0] or 1)
    if len(np.unique(np.round(n, 3), axis=0)) > 6: x, z = np.array([1., 0, 0]), np.array([0., 0, 1])  # cilindro: serve a caixa reta
    y = np.cross(z, x); R = np.array([x, y, z]); p = v @ R.T
    return p.max(0) - p.min(0), ((p.max(0) + p.min(0)) / 2) @ R, R


def pt(p): return [float(p[0]), float(p[2]), float(-p[1])]  # Y para cima


def normais(v, t, angulo):
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]); a = np.linalg.norm(n, axis=1, keepdims=True); u = n / np.maximum(a, 1e-12)
    de = [[] for _ in v]
    for i, q in enumerate(t):
        for k in q: de[k].append(i)
    lim = math.cos(math.radians(angulo)); out = np.zeros((len(t), 3, 3))
    for i, q in enumerate(t):
        for c, k in enumerate(q):
            js = np.array(de[k]); js = js[u[js] @ u[i] > lim]; s = n[js].sum(0); out[i, c] = s / (np.linalg.norm(s) or 1)
    return out, u


def mapear(v, t, u, mat, metros, rng):
    """UV de cada canto, em ladrilhos."""
    if mat in ('anel', 'painel'): return inteiro(v, t, u, mat)
    uv = np.zeros((len(t), 3, 2)); solto = rng.random(2) * 7
    meio = v.mean(0); val, vec = np.linalg.eigh(np.cov((v - meio).T)); eixo = vec[:, 2]; p = (v - meio) @ vec; tam = p.max(0) - p.min(0)
    redondo = mat in VEIO and tam[0] > .6 * tam[1] and len(np.unique(np.round(u, 1), axis=0)) > 7
    for i, q in enumerate(t):
        n = u[i]
        if mat in VEIO and redondo:
            a = v[q] - meio; ang = np.arctan2(a @ vec[:, 0], a @ vec[:, 1])
            if ang.max() - ang.min() > math.pi: ang = np.where(ang < 0, ang + 2 * math.pi, ang)
            if abs(n @ eixo) > .8: uv[i] = np.c_[a @ vec[:, 0], a @ vec[:, 1]]
            else: uv[i] = np.c_[ang * (tam[0] + tam[1]) / 4, a @ eixo]
        else:
            if mat in VEIO: b = eixo
            elif mat in QUEDA: b = np.array([0, 0, 1.]) if abs(n[2]) < .985 else np.array([0, 1., 0])
            else: b = np.array([0, 0, 1.]) if abs(n[2]) < .7 else np.array([0, 1., 0])
            b = b - n * (b @ n)
            if np.linalg.norm(b) < .05: b = np.cross(n, vec[:, 1])
            b /= np.linalg.norm(b); uv[i] = np.c_[v[q] @ np.cross(b, n), v[q] @ b]
    return uv / metros + solto


def inteiro(v, t, u, mat):
    """Topo de tora e painel solar: a foto entra inteira na face, uma vez só."""
    area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1); n0 = u[np.argmax([area[np.abs(u @ q) > .97].sum() for q in u])]
    a = np.cross(n0, [.02, .03, 1.] if abs(n0[2]) < .9 else [1., .02, .03]); a /= np.linalg.norm(a); b = np.cross(a, n0); b = b * np.sign(b[2] or 1); q = np.c_[v @ a, v @ b]
    lo, hi = q.min(0), q.max(0); q = .5 + (q - (lo + hi) / 2) / (max(hi - lo) if mat == 'anel' else hi - lo) * .985
    if mat == 'painel' and (hi - lo)[0] > (hi - lo)[1]: q = q[:, ::-1]
    return q[t]


def miudeza(v):
    """Peça que de longe não se nota: pequena, ou fina como arame."""
    m = v - v.mean(0); e = np.sort(np.ptp(m @ np.linalg.eigh(np.cov(m.T))[1], axis=0)); return e[2] < .34 or e[1] < .030


def quinas(v, t, u):
    """Faces de chanfro de uma peça quadrada: é ali que a tinta e a madeira gastam primeiro."""
    area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1); n0 = u[np.argmax(area)]; R = u[np.abs(u @ n0) < .05]
    if len(R) == 0: return np.zeros(len(t), bool)
    n1 = R[0]; eixos = np.array([n0, n1, np.cross(n0, n1)]); reto = (np.abs(u @ eixos.T) > .985).any(1)
    return ~reto if area[reto].sum() > .55 * area.sum() else np.zeros(len(t), bool)


def cortar(P, N, U):
    """Parte cada triângulo onde o ladrilho recomeça. Devolve triângulos com UV de 0 a 1."""
    out = []
    for p, n, u in zip(P, N, U):
        polis = [np.c_[p, n, u]]
        for k in (6, 7):
            novos = []
            for q in polis:
                for c in range(math.floor(q[:, k].min() + 1e-6), math.ceil(q[:, k].max() - 1e-6)):
                    r = lado(lado(q, k, c, 1), k, c + 1, -1)
                    if len(r) > 2: r = r.copy(); r[:, k] -= c; novos.append(r)
            polis = novos
        for q in polis:
            for j in range(1, len(q) - 1):
                tri = q[[0, j, j + 1]]
                if np.linalg.norm(np.cross(tri[1, :3] - tri[0, :3], tri[2, :3] - tri[0, :3])) > 1e-8: out.append(tri)
    return out


def lado(q, k, c, s):
    if len(q) == 0: return q
    d = (q[:, k] - c) * s; r = []
    for i in range(len(q)):
        j = (i + 1) % len(q)
        if d[i] >= 0: r.append(q[i])
        if (d[i] >= 0) != (d[j] >= 0): w = d[i] / (d[i] - d[j]); r.append(q[i] + (q[j] - q[i]) * w)
    return np.array(r) if r else np.zeros((0, 8))


def franja(v, t, u, rng):
    """Fiapos na beira de baixo da palha: triângulos finos, dos dois lados."""
    base = v[:, 2].min(); P, N, U = [], [], []; vistos = set()
    for i, q in enumerate(t):
        if u[i][2] < .25: continue
        for a, b in ((0, 1), (1, 2), (2, 0)):
            A, B = v[q[a]], v[q[b]]; e = B - A; c = np.linalg.norm(e)
            if c < .02 or abs(e[2]) / c > .35 or max(A[2], B[2]) > base + .24: continue
            chave = tuple(sorted((int(q[a]), int(q[b]))))
            if chave in vistos: continue
            vistos.add(chave)
            desce = -np.array([0, 0, 1.]) + u[i] * u[i][2]; desce /= np.linalg.norm(desce) or 1; fora = u[i] * [1, 1, 0]
            if (fora @ (((A + B) / 2) - v.mean(0))) < 0: continue
            for k in range(int(c / .05)):
                x = A + e * rng.random(); w = e / c * rng.uniform(.018, .04); d = desce * rng.uniform(.08, .2) + np.array([0, 0, -1]) * rng.uniform(.04, .16) + e / c * rng.uniform(-.06, .06)
                tri = np.array([x - w, x + w, x + d]) + [0, 0, .01]; o = rng.random(); uvt = np.array([[o, .5], [o + .04, .5], [o + .02, .22]])
                n = np.cross(tri[1] - tri[0], tri[2] - tri[0]); n /= np.linalg.norm(n) or 1
                if n @ u[i] < 0: tri, uvt = tri[[1, 0, 2]], uvt[[1, 0, 2]]
                P += [tri, tri[[1, 0, 2]]]; U += [uvt, uvt[[1, 0, 2]]]; N += [np.tile(u[i], (3, 1)), np.tile(-u[i], (3, 1))]
    return P, N, U


def raios(n=26):
    """Direções espalhadas na meia esfera, mais juntas em volta da normal."""
    k = np.arange(n) + .5; r = np.sqrt(k / n); a = k * 2.39996
    return np.c_[r * np.cos(a), r * np.sin(a), np.sqrt(1 - k / n)]


def modelo(nome, dados):
    rng = np.random.default_rng(sum(map(ord, nome))); caixas, tris, cores, donos, longe = [], [], [], [], []
    todos = []
    for peca, mat, v, t in ler(f'{ENTRA}/{nome}.glb'):
        v[:, 2] += SOBE.get(nome, 0)
        tipo = next((k for k in ('solido', 'caminho', 'tiro') if peca.startswith(k)), '')
        if tipo:
            for sv, st in soltos(v, t):
                tam, meio, R = caixa(sv, st)
                x, y, z = (np.array(pt(e)) for e in R)  # eixos do jogo: X = x da ficha, Y = z, Z = -y
                caixas.append([tipo, [round(float(k), 3) for k in (tam[0], tam[2], tam[1])], [round(k, 3) for k in pt(meio)], [round(float(k), 4) for k in (*x, *z, *-y)]])
            continue
        mat, tinta = TINGE.get(mat, (mat, (1, 1, 1)))
        if mat not in LUGAR: raise SystemExit(f'{nome}: a peça {peca} usa o material {mat!r}, que não está em ladrilhos.py')
        i = LUGAR[mat]; metros = L[i][4]
        for sv, st in soltos(v, t):
            n, u = normais(sv, st, 28 if mat in VEIO else 42); uv = mapear(sv, st, u, mat, metros, rng)
            gasta = quinas(sv, st, u) if mat in GASTA else np.zeros(len(st), bool)
            if gasta.any():
                for q in cortar(sv[st][gasta], n[gasta], uv[gasta]): tris.append(q); cores.append((1.32, (1, 1, 1))); donos.append(i); longe.append(miudeza(sv))
            pequena = miudeza(sv); novos = cortar(sv[st][~gasta], n[~gasta], uv[~gasta]); grandes = len(novos)
            if mat in ('palha', 'palha_verde'):
                P, N, U = franja(sv, st, u, rng); novos += [np.c_[p, m, w] for p, m, w in zip(P, N, U)]
            todos.append(sv[st]); tom = .94 + rng.uniform(-.18, .08) * (.5 if tinta != (1, 1, 1) else 1) if mat in VEIO + ('zinco', 'zinco_liso', 'saco', 'fardo', 'tijolo', 'anel') else .94 + rng.uniform(-.06, .05)  # sobra folga para a quina gasta clarear
            for k, q in enumerate(novos): tris.append(q); cores.append((tom, tinta)); donos.append(i); longe.append(pequena or k >= grandes)
    chao = min(q[:, 2].min() for q in tris)
    pts = np.concatenate(todos).reshape(-1, 3); g = 30.0
    pts = np.r_[pts, [[-g, -g, -.001], [g, -g, -.001], [g, g, -.001], [-g, g, -.001]]]; k = len(pts) - 4
    arv = BVHTree.FromPolygons([Vector(p) for p in pts], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(k // 3)] + [(k, k + 1, k + 2), (k, k + 2, k + 3)])
    R = raios(); T = np.array(tris); luz = {}
    def sombra(p, n):
        ch = tuple(np.round(p, 2)) + tuple(np.round(n, 1))
        if ch not in luz:
            a = np.cross(n, [.31, .77, .55]); a /= np.linalg.norm(a) or 1; b = np.cross(n, a); o = Vector(p + n * .012); s = 0.
            for d in R @ np.array([a, b, n]):
                h = arv.ray_cast(o, Vector(d), 1.3)
                if h[0] is not None: s += 1 - .75 * h[3] / 1.3
            luz[ch] = 1 - s / len(R)
        return luz[ch]
    V, F, vist = [], [], {}; solto = rng.random(2)
    fase = rng.random(6) * 6.28
    def manchas(p): return math.sin(p[0] * 1.9 + fase[0]) * math.sin(p[1] * 2.3 + fase[1]) + .6 * math.sin(p[0] * 4.7 + p[1] * 3.1 + fase[2])
    for q, (tom, tinta), i in zip(T, cores, donos):
        f = []
        cx, cy = i % COLUNAS, i // COLUNAS
        face = np.cross(q[1, :3] - q[0, :3], q[2, :3] - q[0, :3]); face /= np.linalg.norm(face) or 1
        lado_ = np.array([1., 0, 0]) if abs(face[2]) > .7 else np.cross([0, 0, 1.], face); lado_ /= np.linalg.norm(lado_) or 1
        sobe = np.array([0, 1., 0]) if abs(face[2]) > .7 else np.array([0, 0, 1.])
        for c in q:
            n = c[3:6] / (np.linalg.norm(c[3:6]) or 1)
            ao = .30 + .70 * min(1, sombra(c[:3], n) * 1.12); molha = L[i][0] in MOLHADO
            if molha: ao = max(ao, .8)
            baixo = 0 if molha or L[i][0] in ('barro', 'cascalho') else max(0, 1 - (c[2] - max(0, chao)) / .38) * .55  # respingo de barro
            cor = np.array(tinta, float) * tom * (1 - baixo) + np.array([.80, .62, .42]) * tom * baixo; limo = max(0, n[2] - .35) * max(0, manchas(c[:3])) * 1.1 if L[i][0] in QUEDA + ('casca', 'madeira_velha', 'saco') and c[2] > .9 else 0  # limo no que olha para o céu
            cor = cor * (1 - min(limo, .7) * np.array([.42, .24, .52])); cor = np.clip(cor * ao, 0, 1)
            uu = (cx + BORDA + (1 - 2 * BORDA) * c[6]) / COLUNAS; vv = (cy + BORDA + (1 - 2 * BORDA) * (1 - c[7])) / LINHAS
            linha = (*np.round(pt(c), 4), *np.round(pt(n), 3), round(uu, 5), round(vv, 5), round(float(c[:3] @ lado_) / 2.6 + solto[0], 4), round(float(-(c[:3] @ sobe)) / 2.6 + solto[1], 4), *(int(x * 255) for x in cor), 255)
            if linha not in vist: vist[linha] = len(V); V.append(linha)
            f.append(vist[linha])
        F.append(f)
    gravar(f'{SAI}/{nome}.glb', np.array(V, float), np.array(F, np.uint32), np.array(longe), nome)
    A = np.array(V, float)[:, :3]
    dados[nome] = {'caixas': caixas, 'de': [round(x, 2) for x in A.min(0)], 'ate': [round(x, 2) for x in A.max(0)]}
    print(f'{nome:18s} {len(F):6d} triângulos, {sum(longe):6d} de miudeza, {len(V):6d} vértices  {len(caixas)} caixas  {np.round(A.max(0) - A.min(0), 2)}')


def gravar(caminho, V, F, longe, nome):
    if longe.all(): longe[:] = False
    views, corpo, acc, malhas = [], b'', [], []
    def parte(dados, alvo):
        nonlocal corpo
        corpo += b'\0' * (-len(corpo) % 4); views.append({'buffer': 0, 'byteOffset': len(corpo), 'byteLength': len(dados), 'target': alvo}); corpo += dados; return len(views) - 1
    for rotulo, faces in (('corpo', F[~longe]), ('miudo', F[longe])):
        if len(faces) == 0: continue
        usa, inv = np.unique(faces, return_inverse=True); W = V[usa]; idx = inv.ravel().astype('<u2' if len(W) < 65536 else '<u4'); n = len(W); a0 = len(acc); f = 5126; P = W[:, :3].astype('<f4')
        nr = np.c_[np.round(W[:, 3:6] * 127), np.zeros(n)].astype('i1')
        for dados, comp, tipo, extra in ((P, f, 'VEC3', {'min': P.min(0).tolist(), 'max': P.max(0).tolist()}), (nr, 5120, 'VEC3', {'normalized': True}), (W[:, 6:8].astype('<f4'), f, 'VEC2', {}), (W[:, 8:10].astype('<f4'), f, 'VEC2', {}), (W[:, 10:14].astype('u1'), 5121, 'VEC4', {'normalized': True})):
            v = parte(dados.tobytes(), 34962)
            if comp == 5120: views[v]['byteStride'] = 4
            acc.append({'bufferView': v, 'componentType': comp, 'count': n, 'type': tipo, **extra})
        acc.append({'bufferView': parte(idx.tobytes(), 34963), 'componentType': 5123 if idx.dtype.itemsize == 2 else 5125, 'count': len(idx), 'type': 'SCALAR'})
        malhas.append((rotulo, {'attributes': {'POSITION': a0, 'NORMAL': a0 + 1, 'TEXCOORD_0': a0 + 2, 'TEXCOORD_1': a0 + 3, 'COLOR_0': a0 + 4}, 'indices': a0 + 5, 'material': 0}))
    corpo += b'\0' * (-len(corpo) % 4)
    j = {'asset': {'version': '2.0', 'generator': 'incursao/acabar.py'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(malhas)))}],
         'nodes': [{'mesh': i, 'name': r} for i, (r, _) in enumerate(malhas)], 'meshes': [{'name': f'{nome}_{r}', 'primitives': [p]} for r, p in malhas],
         'materials': [{'name': 'campo'}], 'accessors': acc, 'bufferViews': views, 'buffers': [{'byteLength': len(corpo)}]}
    js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    with open(caminho, 'wb') as a:
        a.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(corpo)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(corpo), 0x004E4942) + corpo)


saida = f'{SAI}/objetos_{os.getpid()}.parte'; dados = {}
for nome in SO or sorted(f[:-4] for f in os.listdir(ENTRA) if f.endswith('.glb')): modelo(nome, dados)
json.dump(dados, open(saida, 'w', encoding='utf8'))
