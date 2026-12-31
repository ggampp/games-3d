"""Peças básicas, sombra de contato e gravação do GLB. Só numpy; a sombra usa o BVH do Blender.
Metros, x para o lado, y para cima, z ao longo da via. Triângulos soltos: cada ponta leva posição, normal, UV e cor.
A cor de vértice (COLOR_0, linear) multiplica a textura: sombra de contato, fuligem, limo e quina clara."""
import json, struct
import numpy as np
from math import sin, cos, pi, radians, hypot, atan2, sqrt

V = lambda *a: np.array(a, float)
un = lambda v: v / max(1e-12, np.linalg.norm(v))


class Metros:
    """textura que se repete a cada `per` metros"""
    def __init__(s, mat, per, off=(0, 0), giro=False): s.mat, s.per, s.off, s.giro = mat, per, off, giro
    def uv(s, st):
        st = np.asarray(st, float)
        if s.giro: st = st[:, ::-1]
        return np.stack([(st[:, 0] + s.off[0]) / s.per, -(st[:, 1] + s.off[1]) / s.per], 1)
    def em(s, a, b): return Metros(s.mat, s.per, (a, b), s.giro)


class Faixa:
    """tira da folha (linhas y0..y1 de N): repete no comprimento a cada `per` m; na altura vale `alt` m e nunca passa da tira.
    `estica`: a altura do pedaço ocupa a tira inteira"""
    def __init__(s, mat, y0, y1, per, alt, N=1024, giro=False, estica=False, off=0., borda=2): s.mat, s.y, s.per, s.alt, s.N, s.giro, s.estica, s.off, s.b = mat, (y0, y1), per, alt, N, giro, estica, off, borda
    def uv(s, st):
        st = np.asarray(st, float); g = s.giro
        if g: st = st[:, ::-1]
        t = st[:, 1]; a, b = t.min(), t.max(); h = b - a
        k = (t - a) / max(h, 1e-9)                       # 0 embaixo, 1 em cima
        if not s.estica and h < s.alt: k = (k - .5) * h / s.alt + .5
        y0, y1 = s.y[0] + s.b, s.y[1] - s.b
        return np.stack([(st[:, 0] + s.off) / s.per, (y1 + (y0 - y1) * k) / s.N], 1)
    def com(s, **k): n = Faixa(s.mat, *s.y, s.per, s.alt, s.N, s.giro, s.estica, s.off, s.b); [setattr(n, a, v) for a, v in k.items()]; return n


class Selo:
    """retângulo da folha (px): o pedaço ocupa o retângulo inteiro"""
    def __init__(s, mat, x0, y0, x1, y1, N=1024, giro=False): s.mat, s.r, s.N, s.giro = mat, (x0 + 1.5, y0 + 1.5, x1 - 1.5, y1 - 1.5), N, giro
    def uv(s, st):
        st = np.asarray(st, float); st = st[:, ::-1] if s.giro else st; a, b = st.min(0), st.max(0); k = (st - a) / np.maximum(b - a, 1e-9); x0, y0, x1, y1 = s.r
        return np.stack([x0 + (x1 - x0) * k[:, 0], y1 + (y0 - y1) * k[:, 1]], 1) / s.N


class Direto:
    """UV já pronto, em pixels da folha"""
    def __init__(s, mat, N=2048): s.mat, s.N = mat, N
    def uv(s, st): return np.asarray(st, float) / s.N


class Parte:
    def __init__(s, nome, origem=(0, 0, 0)): s.nome, s.origem, s.p, s.n, s.uv, s.c, s.m = nome, V(*origem), [], [], [], [], []
    def tri(s, P, N, UV, C, m): s.p.append(P); s.n.append(N); s.uv.append(UV); s.c.append(C); s.m.append(m)
    def poli(s, pts, tex, st=None, n=None, cor=1.):
        """polígono convexo, anti-horário visto de fora; st em metros (padrão: plano da face); n: normal por ponta"""
        P = np.asarray(pts, float); k = len(P)
        fn = np.zeros(3)
        for i in range(1, k - 1): fn += np.cross(P[i] - P[0], P[i + 1] - P[0])
        if np.linalg.norm(fn) < 1e-10: return
        fn = un(fn)
        if st is None: st = plano(P, fn)
        u = tex.uv(st); N = np.tile(fn, (k, 1)) if n is None else np.asarray(n, float); C = cores(cor, k)
        for i in range(1, k - 1):
            if np.linalg.norm(np.cross(P[i] - P[0], P[i + 1] - P[0])) < 1e-10: continue
            q = [0, i, i + 1]; s.tri(P[q], N[q], u[q], C[q], tex.mat)
    def grade(s, P, tex, st=None, cor=None, liso=True, vira=False, fecha=False):
        """superfície por pontos P[i][j]; de fora, j cresce para a direita quando i cresce para cima"""
        P = np.asarray(P, float); a, b = P.shape[:2]
        if st is None:
            du = np.linalg.norm(np.diff(P, axis=1), axis=2); dv = np.linalg.norm(np.diff(P, axis=0), axis=2)
            u = np.concatenate([[0], np.cumsum(du.max(0))])[None].repeat(a, 0); v = np.concatenate([[0], np.cumsum(dv.max(1))])[:, None].repeat(b, 1); st = np.stack([u, v], 2)
        st = np.asarray(st, float); uv = tex.uv(st.reshape(-1, 2)).reshape(a, b, 2)
        C = np.ones((a, b, 3)) if cor is None else (np.asarray(cor, float) if np.ndim(cor) == 3 else np.repeat(np.asarray(cor, float).reshape(a, b, 1) if np.ndim(cor) else np.full((a, b, 1), cor), 3, 2))
        N = np.zeros_like(P)
        for i in range(a - 1):
            for j in range(b - 1):
                q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; w = [P[k] for k in q]; f = np.cross(w[2] - w[0], w[3] - w[1]) * (-1 if vira else 1)
                for k in q: N[k] += f
        if fecha: N[:, 0] += N[:, -1]; N[:, -1] = N[:, 0]
        N /= np.maximum(1e-12, np.linalg.norm(N, axis=2, keepdims=True))
        for i in range(a - 1):
            for j in range(b - 1):
                q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                if vira: q = q[::-1]
                for t in ((0, 1, 2), (0, 2, 3)):
                    k = [q[x] for x in t]; w = np.array([P[x] for x in k]); f = np.cross(w[1] - w[0], w[2] - w[0])
                    if np.linalg.norm(f) < 1e-9: continue
                    s.tri(w, np.array([N[x] for x in k]) if liso else np.tile(un(f), (3, 1)), np.array([uv[x] for x in k]), np.array([C[x] for x in k]), tex.mat)
    def prisma(s, poly, O, X, Y, d0, d1, tex, q=0., cor=1., topo=True, fundo=False, lados=None, lado_tex=None, quina=1.18, cor_fundo=None):
        """polígono 2D convexo (anti-horário no plano X,Y) esticado de d0 a d1 em X x Y; q: chanfro da frente; lados: quais arestas fazer"""
        X, Y, O = V(*X), V(*Y), V(*O); Z = np.cross(X, Y); p = np.asarray(poly, float); k = len(p); lt = lado_tex or tex
        P = lambda a, d: O + X * a[0] + Y * a[1] + Z * d
        c = p.mean(0); i2 = recua(p, q) if q else p; per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(p, -1, 0) - p, axis=1))])
        base = O @ np.stack([X, Y], 1)
        if topo: s.poli([P(a, d1) for a in i2], tex, i2 + base, cor=cor)
        if fundo: s.poli([P(a, d0) for a in p[::-1]], tex, p[::-1] * [-1, 1], cor=cor if cor_fundo is None else cor_fundo)
        for i in range(k):
            j = (i + 1) % k
            if q and topo: s.poli([P(p[i], d1 - q), P(p[j], d1 - q), P(i2[j], d1), P(i2[i], d1)], tex, np.array([p[i], p[j], i2[j], i2[i]]) + base, cor=np.asarray(cor, float) * quina)
            if lados is None or i in lados:
                s.poli([P(p[i], d0), P(p[j], d0), P(p[j], d1 - q), P(p[i], d1 - q)], lt, [(per[i], d0), (per[i + 1], d0), (per[i + 1], d1), (per[i], d1)], cor=cor if cor_fundo is None else [cor_fundo, cor_fundo, cor, cor])
    def caixa(s, c, t, tex, sem='', cor=1., nz=1):
        """caixa reta por centro e tamanho; sem: faces escondidas entre '+x -x +y -y +z -z'"""
        x, y, z = V(*c); a, b, d = V(*t) / 2
        F = {'+x': [(a, -b, d), (a, -b, -d), (a, b, -d), (a, b, d)], '-x': [(-a, -b, -d), (-a, -b, d), (-a, b, d), (-a, b, -d)], '+y': [(-a, b, d), (a, b, d), (a, b, -d), (-a, b, -d)],
             '-y': [(-a, -b, -d), (a, -b, -d), (a, -b, d), (-a, -b, d)], '+z': [(-a, -b, d), (a, -b, d), (a, b, d), (-a, b, d)], '-z': [(a, -b, -d), (-a, -b, -d), (-a, b, -d), (a, b, -d)]}
        for k, f in F.items():
            if k not in sem: s.poli(np.array(f) + (x, y, z), tex, cor=cor)
    def viga(s, a, b, w, h, tex, cima=(0, 1, 0), pontas=False, cor=1., lados='abcd', st0=0.):
        """barra retangular de a até b: w na largura, h na direção de `cima`"""
        a, b = V(*a), V(*b); L = np.linalg.norm(b - a); e = (b - a) / L; g = V(*cima); r = np.cross(e, g)
        if np.linalg.norm(r) < 1e-6: g = V(1, 0, 0); r = np.cross(e, g)
        r = un(r); g = np.cross(r, e); w, h = w / 2, h / 2
        q = [(-w, -h), (w, -h), (w, h), (-w, h)]; Q = lambda o, k: o + r * q[k][0] + g * q[k][1]
        for i, l in enumerate('abcd'):  # a: baixo, b: direita, c: cima, d: esquerda
            if l not in lados: continue
            j = (i + 1) % 4; t = 2 * (w if i % 2 == 0 else h); s.poli([Q(a, i), Q(a, j), Q(b, j), Q(b, i)][::-1], tex, [(st0, 0), (st0, t), (st0 + L, t), (st0 + L, 0)][::-1], cor=cor)
        if pontas: s.poli([Q(a, k) for k in (0, 1, 2, 3)], tex, cor=cor); s.poli([Q(b, k) for k in (3, 2, 1, 0)], tex, cor=cor)
    def torno(s, perfil, base, eixo, tex, n=8, cor=None, tampas=(False, False), fase=0., liso=True, achata=None):
        """perfil: (raio, altura) de baixo para cima ao longo do eixo; anel repetido (mesmo ponto) quebra a normal"""
        e = un(V(*eixo)); x = un(np.cross(V(0, 1, 0) if abs(e[1]) < .9 else V(0, 0, 1), e)); y = np.cross(e, x); b = V(*base)
        A = np.arange(n + 1) * 2 * pi / n + fase; seg = [[]]
        for i, r in enumerate(perfil):
            if i and np.allclose(r, perfil[i - 1]): seg.append([])
            seg[-1].append(i)
        L = np.concatenate([[0], np.cumsum([hypot(perfil[i + 1][0] - perfil[i][0], perfil[i + 1][1] - perfil[i][1]) for i in range(len(perfil) - 1)])]); R = max(r for r, _ in perfil)
        for g in seg:
            if len(g) < 2: continue
            P = [[b + e * perfil[i][1] + perfil[i][0] * (cos(a) * x + sin(a) * y) for a in A] for i in g]; st = [[(a * R, L[i]) for a in A] for i in g]
            c = None if cor is None else np.array([[np.atleast_1d(cor[i])[0]] * (n + 1) for i in g])
            s.grade(P, tex, st, c, liso, fecha=True)
        for k, i in ((0, 0), (1, -1)):
            if tampas[k]:
                q = [b + e * perfil[i][1] + perfil[i][0] * (cos(a) * x + sin(a) * y) for a in A[:-1]]; s.poli(q if k else q[::-1], tex, cor=1. if cor is None else cor[i])
    def varre(s, perfil, A, B, tex, cima=(0, 1, 0), cor=1., pontas=False, div=1):
        """perfil 2D (fora, cima) em linha, de A até B. `fora` aponta para (B-A) x cima"""
        A, B = V(*A), V(*B); L = np.linalg.norm(B - A); e = (B - A) / L; g = V(*cima); f = un(np.cross(e, g)); p = np.asarray(perfil, float); c = cores(cor, len(p)); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        Q = lambda o, k: o + f * p[k][0] + g * p[k][1]
        for i in range(len(p) - 1):
            for k in range(div):
                a, b = A + (B - A) * k / div, A + (B - A) * (k + 1) / div; u0, u1 = L * k / div, L * (k + 1) / div
                s.poli([Q(a, i), Q(b, i), Q(b, i + 1), Q(a, i + 1)], tex, [(u0, d[i]), (u1, d[i]), (u1, d[i + 1]), (u0, d[i + 1])], cor=np.array([c[i], c[i], c[i + 1], c[i + 1]]))
        if pontas: s.poli([Q(A, i) for i in range(len(p))], tex, cor=c); s.poli([Q(B, i) for i in range(len(p))][::-1], tex, cor=c[::-1])
    def copia(s, o, M=None, t=(0, 0, 0), cor=1.):
        """junta outra parte, com matriz 3x3 (espelho inverte a volta) e deslocamento"""
        M = np.eye(3) if M is None else np.asarray(M, float); d = np.linalg.det(M) < 0; Ni = np.linalg.inv(M).T
        for P, N, U, C, m in zip(o.p, o.n, o.uv, o.c, o.m):
            q = [0, 2, 1] if d else [0, 1, 2]; n = N[q] @ Ni.T; s.tri(P[q] @ M.T + V(*t), n / np.linalg.norm(n, axis=1, keepdims=True), U[q], C[q] * cor, m)
        return s
    def limpa(s, some):
        """tira triângulos em que some(centro) é verdade"""
        k = [i for i, P in enumerate(s.p) if not some(P.mean(0))]
        for a in ('p', 'n', 'uv', 'c', 'm'): setattr(s, a, [getattr(s, a)[i] for i in k])
    def tris(s): return len(s.p)


def cores(c, k):
    c = np.asarray(c, float)
    if c.ndim == 0: return np.full((k, 3), float(c))
    if c.ndim == 1 and len(c) == k and k != 3: return np.repeat(c[:, None], 3, 1)
    if c.ndim == 1 and len(c) == 3: return np.tile(c, (k, 1))
    if c.ndim == 1: return np.repeat(c[:, None], 3, 1)
    return c


def plano(P, n):
    """metros no plano da face: na horizontal do lado e para cima; no chão, z e x"""
    P = np.asarray(P, float); a = np.abs(n)
    if a[1] > .75: return np.stack([P[:, 2], P[:, 0] * np.sign(n[1])], 1)
    r = un(np.cross(V(0, 1, 0), n)); g = np.cross(n, r); return np.stack([P @ r, P @ g], 1)


def recua(p, q):
    k = len(p); r = []
    for i in range(k):
        a, b = p[i] - p[i - 1], p[(i + 1) % k] - p[i]; a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); na, nb = V(-a[1], a[0]), V(-b[1], b[0]); m = na + nb; r.append(p[i] + m / (m @ m) * 2 * q * 1.)
    return np.array(r)


def sombra(partes, copias=((0, 0, 0),), raios=64, alcance=2.5, forca=.75, chao=None):
    """sombra de contato por vértice, com as cópias vizinhas no lugar (a emenda sai igual dos dois lados)"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    P = np.concatenate([np.array(o.p) + o.origem for o in partes]); T = np.concatenate([P + V(*c) for c in copias])
    if chao is not None: T = np.concatenate([T, np.array([[(-99, chao, 99), (99, chao, 99), (99, chao, -99)], [(-99, chao, 99), (99, chao, -99), (-99, chao, -99)]], float)])
    b = BVHTree.FromPolygons([Vector(v) for v in T.reshape(-1, 3)], [(i, i + 1, i + 2) for i in range(0, len(T) * 3, 3)])
    g = np.random.default_rng(3); k = (np.arange(raios) + .5) / raios; f = np.arange(raios) * 2.399963; z = np.sqrt(1 - k); r = np.sqrt(k); H = np.stack([r * np.cos(f), r * np.sin(f), z], 1); memo = {}
    for o in partes:
        for i, (p, n, c) in enumerate(zip(o.p, o.n, o.c)):
            w = p + o.origem; m = w.mean(0); c = np.array(c, float); fn = un(np.cross(w[1] - w[0], w[2] - w[0]))
            for j in range(3):
                e = n[j]; q = w[j] + (m - w[j]) * min(.12, .04 / max(1e-6, np.linalg.norm(m - w[j]))) + fn * .012; ch = tuple(np.round(np.concatenate([w[j] * 50, e * 8, fn * 4])).astype(int))
                if ch not in memo:
                    t = un(np.cross(e, V(0, 1, 0) if abs(e[1]) < .9 else V(1, 0, 0))); D = H @ np.stack([t, np.cross(e, t), e]); s = 0.
                    for d in D:
                        if d @ fn <= .02: continue
                        h = b.ray_cast(Vector(q), Vector(d), alcance)[3]
                        if h is not None: s += 1 - (h / alcance) ** 1.0
                    memo[ch] = 1 - forca * s / raios
                c[j] = c[j] * memo[ch]
            o.c[i] = c


def grava(arq, partes, mats, raiz, cor=True):
    """mats: nome -> dict(tex=jpg bytes | nome de outro material, rough, metal, dupla, emissivo). Vértices iguais são unidos."""
    bin_, views, accs = bytearray(), [], []
    def vista(b, alvo=None):
        while len(bin_) % 4: bin_.append(0)
        views.append({'buffer': 0, 'byteOffset': len(bin_), 'byteLength': len(b), **({'target': alvo} if alvo else {})}); bin_.extend(b); return len(views) - 1
    def acc(a, ct, tipo, alvo, norm=False, mm=False):
        d = {'bufferView': vista(a.tobytes(), alvo), 'componentType': ct, 'count': len(a), 'type': tipo}
        if norm: d['normalized'] = True
        if mm: d['min'], d['max'] = a.min(0).astype(float).tolist(), a.max(0).astype(float).tolist()
        accs.append(d); return len(accs) - 1
    usados = [k for k in mats if any(k in o.m for o in partes)]; imgs, texs, jm = [], [], []; ti = {}
    for k in usados:
        m = mats[k]; p = {'roughnessFactor': m.get('rough', .8), 'metallicFactor': m.get('metal', 0.)}
        if m.get('tex') is not None:
            h = hash(m['tex'])
            if h not in ti: imgs.append({'bufferView': vista(m['tex']), 'mimeType': 'image/png' if m['tex'][1:4] == b'PNG' else 'image/jpeg'}); texs.append({'source': len(imgs) - 1, 'sampler': 0}); ti[h] = len(texs) - 1
            p['baseColorTexture'] = {'index': ti[h]}
        if 'cor' in m: p['baseColorFactor'] = [*m['cor'], 1]
        j = {'name': k, 'pbrMetallicRoughness': p}
        if m.get('dupla'): j['doubleSided'] = True
        if m.get('corte'): j['alphaMode'] = 'MASK'; j['alphaCutoff'] = m['corte']
        if m.get('emissivo'): j['emissiveFactor'] = m['emissivo']; j['emissiveTexture'] = {'index': ti[hash(m['tex'])]}
        jm.append(j)
    nos, malhas = [], []; tot = 0; lo, hi = V(9e9, 9e9, 9e9), V(-9e9, -9e9, -9e9)
    for o in partes:
        prim = []
        for i, k in enumerate(usados):
            q = [x for x, m in enumerate(o.m) if m == k]
            if not q: continue
            P, N, U, C = (np.concatenate([a[x] for x in q]) for a in (o.p, o.n, o.uv, o.c)); lo, hi = np.minimum(lo, (P + o.origem).min(0)), np.maximum(hi, (P + o.origem).max(0))
            C = np.clip(np.round(np.clip(C, 0, 1) * 255), 0, 255).astype(np.uint8); ch = np.concatenate([np.round(P * 1e4), np.round(N * 200), np.round(U * 8192), C], 1).astype(np.int64)
            _, pri, inv = np.unique(ch, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1, 3); ok = (inv[:, 0] != inv[:, 1]) & (inv[:, 1] != inv[:, 2]) & (inv[:, 0] != inv[:, 2]); inv = inv[ok].reshape(-1); tot += len(inv) // 3
            N = N[pri]; N = N / np.maximum(1e-9, np.linalg.norm(N, axis=1, keepdims=True)); C4 = np.concatenate([C[pri], np.full((len(pri), 1), 255, np.uint8)], 1)
            prim.append({'attributes': {'POSITION': acc(P[pri].astype('<f4'), 5126, 'VEC3', 34962, mm=True), 'NORMAL': acc(N.astype('<f4'), 5126, 'VEC3', 34962), 'TEXCOORD_0': acc(U[pri].astype('<f4'), 5126, 'VEC2', 34962), 'COLOR_0': acc(C4, 5121, 'VEC4', 34962, norm=True)}, 'indices': acc(inv.astype('<u2') if len(pri) < 65535 else inv.astype('<u4'), 5123 if len(pri) < 65535 else 5125, 'SCALAR', 34963), 'material': i})
            if not cor: del prim[-1]['attributes']['COLOR_0']; accs[-2:] = [{**accs[-1]}]; prim[-1]['indices'] = len(accs) - 1
        malhas.append({'name': o.nome, 'primitives': prim}); no = {'name': o.nome, 'mesh': len(malhas) - 1}
        if np.any(o.origem): no['translation'] = o.origem.tolist()
        nos.append(no)
    if len(nos) > 1: nos.append({'name': raiz, 'children': list(range(len(nos)))}); cena = [len(nos) - 1]
    else: cena = [0]
    while len(bin_) % 4: bin_.append(0)
    js = {'asset': {'version': '2.0', 'generator': 'linha-da-serra pecas'}, 'scene': 0, 'scenes': [{'name': raiz, 'nodes': cena}], 'nodes': nos, 'meshes': malhas, 'materials': jm, 'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(bin_)}]}
    if imgs: js.update(images=imgs, textures=texs, samplers=[{'magFilter': 9729, 'minFilter': 9987, 'wrapS': 10497, 'wrapT': 10497}])
    j = json.dumps(js, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4); b = bytes(bin_)
    with open(arq, 'wb') as f: f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(b)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(b), b'BIN\0') + b)
    return {'w': round(float(hi[0] - lo[0]), 3), 'h': round(float(hi[1] - lo[1]), 3), 'd': round(float(hi[2] - lo[2]), 3), 'tris': tot, 'min': np.round(lo, 3).tolist(), 'max': np.round(hi, 3).tolist()}
