"""Árvores da mata: tronco de tubo e copa de cartões recortados. Cada cartão tem duas faces costas com costas e a MESMA normal,
que aponta para fora da copa: a luz lê um volume só, sem escurecer o avesso (DOUBLE_SIDED inverteria a normal no Three.js)."""
import os
from malha import *
A_ = os.path.dirname(os.path.abspath(__file__)); M = 'Arvore'
CART = [(0, 0, .5, .5), (.5, 0, 1, .5), (0, .5, .5, 1)]; CASCA = (.502, .502, .998, .998)


def quad(p, P, N, uv, dupla=True):
    P, N, uv = np.asarray(P, float), np.asarray(N, float), np.asarray(uv, float); C = np.ones((3, 3))
    for q in ((0, 1, 2), (0, 2, 3)) + (((0, 2, 1), (0, 3, 2)) if dupla else ()):
        q = list(q)
        if np.linalg.norm(np.cross(P[q[1]] - P[q[0]], P[q[2]] - P[q[0]])) > 1e-9: p.tri(P[q], N[q], uv[q], C, M)


def tronco(p, pts, raios, n=7, reg=CASCA, passo_=3., voltas=1., s0=0.):
    """tubo afinado; a casca sobe e desce a folha para não emendar"""
    P = np.array(pts, float); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]) / passo_ + s0; L = 1 - np.abs(L % 2 - 1); A = np.arange(n + 1) * 2 * pi / n; an = []; r0 = V(1, 0, .01)
    for i in range(len(P)): r0 = un(r0 - T[i] * (r0 @ T[i])); b = np.cross(T[i], r0); an.append([(cos(a) * r0 + sin(a) * b) for a in A])
    x0, y0, x1, y1 = reg
    for i in range(len(P) - 1):
        for j in range(n):
            q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]; X = [P[a] + an[a][b] * raios[a] for a, b in q]; f = np.cross(X[1] - X[0], X[3] - X[0]); q, X = (q, X) if f @ an[i][j] > 0 else (q[::-1], X[::-1]); quad(p, X, [an[a][b] for a, b in q], [(x0 + (x1 - x0) * (b / n * voltas), y1 + (y0 - y1) * L[a]) for a, b in q], False)


def cartao(p, c, n, larg, alt, k, normal, giro=0., esp=False, cima=(0, 1, 0)):
    """c: centro; n: para onde olha; normal(ponto) -> sombreado"""
    n = un(n); u = V(*cima) - n * (V(*cima) @ n); u = un(u) if np.linalg.norm(u) > .15 else un(np.cross(n, V(1, .1, .2))); r = np.cross(u, n); r, u = r * cos(giro) + u * sin(giro), u * cos(giro) - r * sin(giro); x0, y0, x1, y1 = CART[k]; e = .012; x0, y0, x1, y1 = x0 + e, y0 + e, x1 - e, y1 - e
    if esp: x0, x1 = x1, x0
    P = [c - r * larg / 2 - u * alt / 2, c + r * larg / 2 - u * alt / 2, c + r * larg / 2 + u * alt / 2, c - r * larg / 2 + u * alt / 2]; quad(p, P, [normal(q) for q in P], [(x0, y1), (x1, y1), (x1, y0), (x0, y0)])


def copa(p, lobos, total, tam, C, rng, chao=None, dentro=.72, radial=.26):
    """lobos: (x, y, z, raio). Cartões por fora de cada lobo; `radial`: parte deles em pé, para o contorno ter folha de perfil"""
    B = [(V(*l[:3]), l[3]) for l in lobos]; pos = []
    for i, (c, r) in enumerate(B):
        m = 90
        for j in range(m):
            y = 1 - (j + .5) / m * 2; a = j * 2.39996 + i; d = V(sqrt(1 - y * y) * cos(a), y, sqrt(1 - y * y) * sin(a)); q = c + d * r
            if any(np.linalg.norm(q - e) < s * .94 for k, (e, s) in enumerate(B) if k != i): continue
            if d[1] < -.55 and rng.random() < .75: continue
            pos.append((q, d, c, r))
    # espalha: escolhe sempre o ponto mais longe dos já escolhidos
    Q = np.array([x[0] for x in pos]); esc = [int(np.argmax(Q[:, 1]))]; dist = np.linalg.norm(Q - Q[esc[0]], axis=1)
    while len(esc) < min(total, len(pos)): k = int(np.argmax(dist)); esc.append(k); dist = np.minimum(dist, np.linalg.norm(Q - Q[k], axis=1))
    for i, k in enumerate(esc):
        q, d, c, r = pos[k]; N = lambda x, c=c: un(un(x - C) * .62 + un(x - c) * .38 + V(0, .10, 0)); s = tam * rng.uniform(.85, 1.15); pe = (i * .618) % 1 < radial
        if pe: t = un(np.cross(d, un(rng.standard_normal(3)))); w = c + d * r * .86
        else: t = un(d + rng.standard_normal(3) * .20 + V(0, .42, 0)); w = c + d * r * .84
        if chao is not None: w[1] = max(w[1], chao + s * .43)
        cartao(p, w, t, s, s, int(rng.integers(3)), N, rng.normal(0, .16), rng.random() < .5)


def miolo(p, c, s, C):
    """três cartões grandes cruzados no meio: tapam o céu entre os tufos"""
    for k, d in enumerate(((1, 0, .2), (-.2, 0, 1), (.1, 1, .1))): cartao(p, c, V(*d), s, s * .9, k, lambda x: un(un(x - C) + V(0, .1, 0)))


def galho(p, a, b, r0, r1, n=4, sobe=.6, seg=2): a, b = V(*a), V(*b); m = (a + b) / 2 + V(0, -sobe, 0); t = np.linspace(0, 1, seg + 1); tronco(p, [(1 - k) ** 2 * a + 2 * k * (1 - k) * m + k * k * b for k in t], np.linspace(r0, r1, seg + 1), n, voltas=.4)


def mata():
    p = Parte('Arvore_Mata'); g = np.random.default_rng(5); C = V(0, 6.4, 0)
    tronco(p, [(0, 0, 0), (.02, .5, .02), (.12, 2.4, .05), (.05, 5.4, 0)], [.58, .36, .28, .20], 7)
    for a in np.arange(5) * 2 * pi / 5 + .4: galho(p, (.08, 2.7 + .25 * cos(a * 3), .03), (2.5 * cos(a), 5.4, 2.5 * sin(a)), .16, .07)
    L = [(0, 7.0, 0, 2.3), (.1, 8.3, -.1, 1.75)] + [(2.35 * cos(a), 5.9 + .45 * sin(a * 2 + 1), 2.35 * sin(a), 1.5 + .12 * cos(a * 3)) for a in np.arange(6) * 2 * pi / 6] + [(1.95 * cos(a), 7.7 + .25 * cos(a * 2), 1.95 * sin(a), 1.5) for a in np.arange(4) * pi / 2 + .5]
    miolo(p, V(0, 7.1, 0), 5.2, C); copa(p, L, 183, 2.3, C, g); return p


def ipe():
    p = Parte('Arvore_Ipe'); g = np.random.default_rng(8); C = V(0, 5.6, 0)
    tronco(p, [(0, 0, 0), (.04, .5, 0), (-.08, 1.7, .05), (.0, 3.0, 0)], [.44, .28, .23, .20], 7); T = []
    for i, a in enumerate(np.arange(6) * 2 * pi / 6 + .2): R = 2.5 if i % 2 else 1.7; b = (R * cos(a), 6.0 if i % 2 else 7.2, R * sin(a)); galho(p, (0, 2.0 + .22 * (i % 3), 0), b, .15, .045, 4, .55, 3); T.append(b)
    L = [(0, 7.45, 0, 1.6), (0, 6.3, 0, 1.6)] + [(2.45 * cos(a), 5.2 + .4 * sin(a * 3), 2.45 * sin(a), 1.2 + .1 * cos(a * 2)) for a in np.arange(7) * 2 * pi / 7 + .2] + [(1.9 * cos(a), 6.75 + .25 * sin(a * 2), 1.9 * sin(a), 1.25) for a in np.arange(5) * 2 * pi / 5 + .6]
    miolo(p, V(0, 6.3, 0), 4.4, C); copa(p, L, 172, 1.85, C, g, radial=.28); return p


def araucaria():
    p = Parte('Arvore_Araucaria'); g = np.random.default_rng(3); C = V(0, 13.2, 0)
    tronco(p, [(0, 0, 0), (0, .7, 0), (.06, 6, 0), (.02, 12, .02), (0, 16.6, 0)], [.62, .42, .35, .27, .10], 8, passo_=2.4)
    for n, y0, R, y1, f, s in ((9, 12.4, 3.75, 14.5, .0, 2.3), (8, 13.9, 3.1, 15.9, .35, 2.2), (5, 15.4, 1.7, 17.0, .1, 2.0)):
        for i in range(n):
            a = f + i * 2 * pi / n + g.normal(0, .06); Rk = R * g.uniform(.93, 1.05); d = V(cos(a), 0, sin(a)); b = d * Rk + V(0, y1 + g.normal(0, .12), 0); galho(p, d * .15 + V(0, y0, 0), b, .10, .05, 3, .75); N = lambda x, b=b: un(un(x - C) * .45 + un(x - b + V(0, .5, 0)) * .55)
            lado = un(np.cross(d, V(0, 1, 0))); c = b + V(0, .12, 0); cartao(p, c, d + V(0, .25, 0), s, s, i % 2, N); cartao(p, c, lado, s, s, (i + 1) % 2, N, esp=i % 2 > 0); cartao(p, c + V(0, .10, 0), V(0, 1, 0) + d * .25, s * 1.08, s * 1.08, 2, N, a)
            if n > 5 and i % 2 == 0: c = d * Rk * .55 + V(0, y1 - .55, 0); cartao(p, c, V(0, 1, 0) + d * .3, s * .95, s * .95, 2, N, a); cartao(p, c, lado, s * .85, s * .85, 0, N)
    c = V(0, 17.2, 0); N = lambda x: un(x - c + V(0, .7, 0)); [cartao(p, c, d, 1.75, 1.75, k, N) for k, d in ((0, V(1, .1, 0)), (1, V(0, .1, 1)), (2, V(.05, 1, 0)))]; return p


def palmeira():
    p = Parte('Arvore_Palmeira'); g = np.random.default_rng(4); topo = V(.22, 9.7, .05); reg = (.004, .60, .50, .996)
    tronco(p, [(0, 0, 0), (.0, .5, 0), (-.12, 3.4, 0), (-.05, 7.2, .02), topo], [.30, .21, .17, .15, .16], 7, reg, 2.6); tronco(p, [topo, topo + V(.02, .55, 0)], [.18, .07], 5, reg)
    n = 18
    for i in range(n):
        f = i / (n - 1); el = radians(80 - 88 * f ** .9); az = i * 2.39996; L = 3.75 + .45 * sin(f * pi); cur = radians(62 + 26 * f); seg = 5; q = topo + V(0, .35 - .25 * f, 0); P, U, Lt = [], [], V(-sin(az), 0, cos(az))
        for k in range(seg + 1):
            t = k / seg; e = el - cur * t ** 1.35; d = V(cos(e) * cos(az), sin(e), cos(e) * sin(az)); P.append(q.copy()); U.append(un(np.cross(Lt, d)) if np.cross(Lt, d)[1] >= 0 or True else 0); q = q + d * L / seg
        U = [u if u @ un(V(-sin(el - cur * k / seg) * cos(az), cos(el - cur * k / seg), -sin(el - cur * k / seg) * sin(az))) > 0 else -u for k, u in enumerate(U)]; larg = 1.18; v0 = (.004, .290) if i % 2 else (.296, .583); vm = sum(v0) / 2
        larguras = [.62, .95, 1, 1, .92, .7]
        for k in range(seg):
            for s in (1, -1):
                def pt(j, bo): w = larg / 2 * larguras[j]; return P[j] + (Lt * s * w * .90 - U[j] * w * .46 if bo else V(0, 0, 0))
                def nm(j, bo): return un(U[j] * .75 + Lt * s * (.45 if bo else .05) + un(P[j] - topo + V(0, .8, 0)) * .5)
                x = lambda j: .008 + .984 * j / seg; vb = lambda j: vm + s * (v0[1] - v0[0]) / 2 * larguras[j]
                quad(p, [pt(k, 0), pt(k + 1, 0), pt(k + 1, 1), pt(k, 1)], [nm(k, 0), nm(k + 1, 0), nm(k + 1, 1), nm(k, 1)], [(x(k), vm), (x(k + 1), vm), (x(k + 1), vb(k + 1)), (x(k), vb(k))])
    global CART; antes = CART; CART = [(600 / 1024, 610 / 1024, 1000 / 1024, 1010 / 1024)]
    for a in (.6, 2.7, 4.8): d = V(cos(a), 0, sin(a)); cartao(p, topo + d * .42 + V(0, -.42, 0), d + V(0, .1, 0), .95, 1.0, 0, lambda x: un(d + V(0, .4, 0)))
    CART = antes; return p


def arbusto():
    p = Parte('Arvore_Arbusto'); g = np.random.default_rng(9); L = [(0, 1.12, 0, .95)] + [(.70 * cos(a), .84 + .10 * sin(a * 2), .70 * sin(a), .72) for a in np.arange(5) * 2 * pi / 5]
    miolo(p, V(0, .95, 0), 1.9, V(0, .4, 0)); copa(p, L, 135, .92, V(0, .4, 0), g, chao=0., radial=.24); return p


def monta(k):
    p = globals()[k[7:]](); mats = {M: dict(tex=open(f'{A_}/tex/{k}.png', 'rb').read(), rough=.92, corte=.4)}
    b = min(P[:, 1].min() for P in p.p)
    if b < 0: p.p = [np.maximum(P, [-99, 0, -99]) if P[:, 1].min() < 0 else P for P in p.p]
    return [p], None, mats
