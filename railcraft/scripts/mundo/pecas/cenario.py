"""Túnel, viaduto, gare, abrigo e sinal da Linha da Serra. Metros; y para cima; via ao longo de z; y=0 na base dos trilhos.
Cada função devolve (partes, opções da sombra)."""
from malha import *

PEDRA = Metros('Pedra', 5.); TIJOLO = Metros('Tijolo', 2.5); CANTARIA = Metros('Cantaria', 2.)
E = 'Estacao'
ONDULADA = Faixa(E, 0, 256, 5., 1.2, estica=True); BARRO = Faixa(E, 256, 512, 3.2, 1.2, estica=True)
TABUA = Faixa(E, 512, 608, 2.5, .6); TABUA1 = Faixa(E, 512, 544, 3., .2); BANCO = Faixa(E, 608, 656, 3., .15); VINHO = Faixa(E, 656, 704, 3., .4)
FERRO = Faixa(E, 704, 752, 2.5, .3); REBITE = Faixa(E, 752, 792, 2.5, .25, estica=True); LATAO = Faixa(E, 792, 832, 2., .2)
RELOGIO = Selo(E, 0, 832, 192, 1024); CONCRETO = Selo(E, 192, 832, 384, 1024); ARMARIO = Selo(E, 384, 832, 576, 1024); PRETO = Selo(E, 576, 832, 768, 1024); CLARO = Selo(E, 768, 832, 896, 1024); ESCURO = Selo(E, 896, 832, 1024, 1024)
VIDRO = Metros('Vidro', 2.5)
rng = np.random.default_rng(12)
T = lambda t, s=0.: t.em(rng.random() * 5, rng.random() * 5) if isinstance(t, Metros) else t.com(off=rng.random() * t.per)
LIMO, FULIGEM = V(.70, .80, .52), V(.36, .34, .34)


def tinge(partes, f):
    """f(ponto, normal) -> multiplicador da cor"""
    for o in partes:
        for i, (P, N) in enumerate(zip(o.p, o.n)): o.c[i] = np.array(o.c[i]) * np.array([f(p + o.origem, n) * np.ones(3) for p, n in zip(P, N)])


# ------------------------------------------------------------------ túnel
def tunel_portal():
    R, Y0, CHAO, FE = 5.2, 3., -2., .28; p = Parte('SM_Portal'); pi2 = pi / 2
    raio = lambda a, r: V(r * cos(a), Y0 + r * sin(a))
    fora = lambda a, x=9., y=11.: V(*(raio(a, 1.) - V(0, Y0)) * min(x / max(1e-9, abs(cos(a))), (y - Y0) / max(1e-9, sin(a)))) + V(0, Y0)
    # parede: anéis em volta do arco, para a sombra e a fuligem caberem nos vértices
    qa = atan2(11 - Y0, 9.); A = sorted([i * pi / 24 for i in range(25)] + [qa, pi - qa]); r0 = 6.05; k = [0, .12, .3, .6, 1.]
    G = np.array([[raio(a, r0) * (1 - t) + fora(a) * t for a in A] for t in k]); G = np.dstack([G, np.zeros(G.shape[:2])])
    p.grade(G[:, ::-1], PEDRA, G[:, ::-1, :2])
    for s in (1, -1):
        X = [6., 6.9, 9.]; X = X if s > 0 else [-x for x in X[::-1]]; W = np.array([[(x, y, 0) for x in X] for y in (CHAO, -.6, .6, 1.8, 3.)]); p.grade(W, PEDRA, W[..., :2])
    # aduelas e jambas (cada pedra com quina clara e tom próprio)
    n = 17; da = pi / n; g = 0.
    for i in range(n):
        a, b = i * da + g, (i + 1) * da - g; chave = i == n // 2; r1 = 7.05 if chave else (6.42 if i % 2 == 0 else 6.2); d = .52 if chave else FE
        if chave: a, b = a - .03, b + .03
        P = [raio(a, R), raio(a, r1), raio(b, r1), raio(b, R)]
        if chave: P = [P[0], P[1] + V(.10, 0), P[2] - V(.10, 0), P[3]]
        t = T(CANTARIA); c = rng.uniform(.88, 1.04); p.prisma(P, (0, 0, 0), (1, 0, 0), (0, 1, 0), -.05, d, t, .06, c, lados=(1,) if not chave else (0, 1, 2, 3))
        # dentro do arco: a mesma pedra entra até o fundo, escurecendo
        if chave: a, b = i * da, (i + 1) * da
        z = [d - .06 if not chave else FE, -.5, -1.5]; esc = [1, .62, .34]; p.grade([[(*raio(q, R), w) for q in (b, a)] for w in z[::-1]], t, [[(R * q, w) for q in (b, a)] for w in z[::-1]], np.array([[c * e] * 2 for e in esc[::-1]]))
    for s in (1, -1):
        for i in range(5):
            y0, y1 = CHAO + i, CHAO + i + 1.; w = 1.22 if i % 2 else .95; P = [(R, y0), (R + w, y0), (R + w, y1), (R, y1)]; P = P if s > 0 else [(-x, y) for x, y in P[::-1]]
            t = T(CANTARIA); c = rng.uniform(.88, 1.02); p.prisma(P, (0, 0, 0), (1, 0, 0), (0, 1, 0), -.05, FE, t, .06, c, lados=(1,) if s > 0 else (1,))
            z = [FE - .06, -.5, -1.5]; esc = [1, .62, .34]; q = [(y1, 0), (y0, 1)]; H = [[(s * R, y, w) for y, _ in q] for w in z[::-1]]
            p.grade(H if s > 0 else [h[::-1] for h in H], t, [[(y, w) for y, _ in (q if s > 0 else q[::-1])] for w in z[::-1]], np.array([[c * e] * 2 for e in esc[::-1]]))
    # pilastras com base e capitel
    for s in (1, -1):
        cx = s * 7.65; p.caixa((cx, 4.6, .16), (1.5, 11.2, .36), PEDRA, '-z -y +y'); ch = [(-.9, 0), (.9, 0), (.9, 1.), (-.9, 1.)]
        p.prisma([(cx + x, CHAO + (2.9 + y * .3 if y else 0)) for x, y in ch], (0, 0, 0), (1, 0, 0), (0, 1, 0), 0, .52, T(CANTARIA), .10, .95, lados=(1, 2, 3))
        p.prisma([(cx - .84, 10.2), (cx + .84, 10.2), (cx + .84, 10.55), (cx - .84, 10.55)], (0, 0, 0), (1, 0, 0), (0, 1, 0), 0, .46, T(CANTARIA), .05, 1., lados=(0, 1, 2, 3))
    # cornija com ressalto sobre as pilastras, parapeito e capeamento
    M = [(.0, 10.72), (.14, 10.72), (.18, 10.96), (.42, 11.14), (.42, 11.32), (.70, 11.44), (.70, 11.68), (.0, 11.76)]
    def moldura(x0, x1, z, pe=False, pd=False):
        t = T(CANTARIA); q = [(z + a, y) for a, y in M]; p.varre(q, (x0, 0, 0), (x1, 0, 0), t, cor=[.8, .85, .85, .9, 1.05, 1., 1.12, 1.])
        for x, d in ((x0, pe), (x1, pd)):
            for (a, y), (b, w) in zip(q[:-1], q[1:]):
                f = [(x, y, 0), (x, y, a), (x, w, b), (x, w, 0)]
                if d and w > y: p.poli(f if x == x0 else f[::-1], t, cor=.95)
    moldura(-6.72, 6.72, 0.); [moldura(*(sorted((s * 6.72, s * 9.18))), .30, True, True) for s in (1, -1)]
    # topo da cornija e fundo do muro
    p.poli([(-9.18, 11.76, .0), (9.18, 11.76, .0), (9.18, 11.76, -1.5), (-9.18, 11.76, -1.5)], CANTARIA)
    p.caixa((0, 11.95, -.55), (17.4, .5, 1.1), PEDRA, '-y +y')
    for a, b in ((-6.6, -2.2), (-2.17, 2.17), (2.2, 6.6)): p.prisma([(a, 12.16), (b, 12.16), (b, 12.40), (a, 12.40)], (0, 0, 0), (1, 0, 0), (0, 1, 0), -1.22, .10, T(CANTARIA), .05, 1.03, lados=(0, 1, 2, 3), fundo=True)
    for s in (1, -1):
        cx = s * 7.8; p.caixa((cx, 12.0, -.45), (2.2, .56, 1.56), T(CANTARIA), '-y +y'); p.prisma([(cx - 1.2, 12.24), (cx + 1.2, 12.24), (cx + 1.2, 12.5), (cx - 1.2, 12.5)], (0, 0, 0), (1, 0, 0), (0, 1, 0), -1.35, .45, T(CANTARIA), .06, 1.03, lados=(0, 1, 2, 3), fundo=True)
        x = s * 9.; f = [(x, CHAO, 0), (x, CHAO, -1.5), (x, 11., -1.5), (x, 11., 0)]; p.poli(f if s > 0 else f[::-1], PEDRA, cor=[.8, .8, 1, 1]); f = [(s * 9.18, 10.72, 0), (s * 9.18, 10.72, -1.5), (s * 9.18, 11.76, -1.5), (s * 9.18, 11.76, 0)]; p.poli(f if s > 0 else f[::-1], CANTARIA)
    B = np.array([[raio(a, R) if t == 0 else fora(a, 9., 11.76) for a in A] for t in (0, 1)]); B = np.dstack([B, np.full(B.shape[:2], -1.5)]); p.grade(B, PEDRA, B[..., :2] * [-1, 1], .8)
    for s in (1, -1): W = np.array([[(s * x, y, -1.5) for x in (R, 9.)] for y in (CHAO, Y0)]); W = W if s < 0 else W[:, ::-1]; p.grade(W, PEDRA, W[..., :2] * [-1, 1], .8)
    # muros de ala em degraus, 9 m para a frente
    m = Parte('SM_MurosDeAla'); D = 6; hs = np.linspace(9.0, 2.3, D); zs = np.linspace(0, 9, D + 1); xi, xf = 8.1, 9.
    for s in (1, -1):
        for i in range(D):
            z0, z1, h = zs[i], zs[i + 1], hs[i] - .22; F = lambda x, a, b: [(x, CHAO, z0), (x, CHAO, z1), (x, b, z1), (x, b, z0)]
            for x, d in ((xi, -1), (xf, 1)):
                for a, b in ((CHAO, .5), (.5, h)): f = [(s * x, a, z0), (s * x, a, z1), (s * x, b, z1), (s * x, b, z0)]; m.poli(f if s * d < 0 else f[::-1], PEDRA)
            b = (hs[i + 1] - .02) if i + 1 < D else CHAO; f = [(s * xi, b, z1), (s * xf, b, z1), (s * xf, h, z1), (s * xi, h, z1)]; m.poli(f if s > 0 else f[::-1], PEDRA)
            t = T(CANTARIA); a, b = (xi - .12, xf + .0) if s > 0 else (-xf - .0, -xi + .12); m.prisma([(a, -z1 - .12), (b, -z1 - .12), (b, -z0 + (.0 if i else .1)), (a, -z0 + (.0 if i else .1))], (0, h, 0), (1, 0, 0), (0, 0, -1), 0, .22, t, .05, rng.uniform(.95, 1.06), fundo=True)
    def cor(q, n):
        x, y, z = q; f = np.ones(3)
        if z > -1.4: k = np.exp(-(x / 3.4) ** 2) * np.clip((y - 7.2) / 1.2, 0, 1) * np.clip((12.6 - y) / 4.5, 0, 1); f = f * (1 - 1.15 * k * (1 - FULIGEM))
        k = .95 * np.clip((1.9 - y) / 2.2, 0, 1) if abs(n[1]) < .5 else (.35 if n[1] > .5 and y < 11 else .12); return f * (1 - k * (1 - LIMO))
    tinge([p, m], cor)
    return [p, m], dict(alcance=3., forca=.72, chao=0. - .02)


# ------------------------------------------------------------------ viaduto
TB, PF, PZ = -.55, 4.5, 1.4   # topo do tabuleiro, meia largura do pilar, meia espessura do pilar
ELI = lambda a, e=0.: V((8.6 + e) * cos(a), -9 + (7.2 + e) * sin(a))   # intradorso (z, y)


def viaduto_arco():
    p = Parte('SM_Arco'); n = 16; A = np.linspace(0, pi, n + 1); e = .95; h0 = -1.05
    comp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff([ELI(a, e / 2) for a in A], axis=0), axis=1))]); comp *= round(comp[-1] / .5) * .5 / comp[-1]
    anel = Metros('Pedra', 5., giro=True)
    for s in (1, -1):
        X = lambda q, d=0.: (s * (PF + d), q[1], q[0])
        # anel de pedra: cada fiada da textura vira uma aduela
        G = [[X(ELI(a, r), .10) for a in A] for r in (0, e)]; st = [[(r + .03, c) for c in comp] for r in (0, e)]; st = np.array(st)
        p.grade(G, anel, st[..., :], 1.04, liso=False, vira=s < 0)
        p.grade([[X(ELI(a, e), d) for a in A] for d in (.10, 0)], anel, [[(d, c) for c in comp] for d in (0, .1)], [[1.1] * (n + 1)] * 2, liso=False, vira=s < 0)
        # tímpano de tijolo até a cornija, com pilastra sobre cada pilar
        zs = [ELI(a, e)[0] for a in A]; T_ = np.array([[X(ELI(a, e)) for a in A], [(s * PF, max(ELI(a, e)[1] + .02, h0), ELI(a, e)[0]) for a in A]]); p.grade(T_, TIJOLO, np.stack([-s * T_[..., 2], T_[..., 1]], 2), liso=False, vira=s < 0)
        # pilastra (meia de cada lado da emenda) e canto do pilar
        for q in (1, -1):
            a, b = q * 8.75, q * 10; x = s * (PF + .22); W = np.array([[(x, y, z) for z in (a, b)] for y in (-9 + .5, -5, h0)]); o = (s > 0) == (q > 0); W = W[:, ::-1] if o else W; p.grade(W, TIJOLO, np.stack([-s * W[..., 2], W[..., 1]], 2), liso=False)
            f = [(s * PF, -8.5, a), (x, -8.5, a), (x, h0, a), (s * PF, h0, a)]; p.poli(f if (s * q) < 0 else f[::-1], TIJOLO)
            f = [(s * PF, -8.5, a), (s * PF, -8.5, zs[0] * q), (s * PF, -8.7 + .2, zs[0] * q)]
            # imposta de pedra na base
            z0, z1 = q * 8.5, q * 10; X1 = PF + .34; c = Metros('Pedra', 5., (0, 0)); f = [(s * X1, -9, z0), (s * X1, -9, z1), (s * X1, -8.5, z1), (s * X1, -8.5, z0)]; f = f[::-1] if o else f; p.poli(f, c, [(-s * z, y) for _, y, z in f], cor=1.06)
            f = [(s * (PF - .1), -8.5, z0), (s * X1, -8.5, z0), (s * X1, -8.5, z1), (s * (PF - .1), -8.5, z1)]; p.poli(f[::-1] if (s * q) > 0 else f, c, [(v[2], v[0] * .3) for v in (f[::-1] if (s * q) > 0 else f)], cor=1.12)
            f = [(s * (PF - .1), -9, z0), (s * X1, -9, z0), (s * X1, -8.5, z0), (s * (PF - .1), -8.5, z0)]; p.poli(f if (s * q) < 0 else f[::-1], c, [(abs(v[0]), v[1]) for v in (f if (s * q) < 0 else f[::-1])], cor=1.)
        # cornija, guarda-corpo e capeamento de ponta a ponta
        c = Metros('Pedra', 5.); Z0, Z1 = (-10, 10) if s > 0 else (10, -10)
        M = [(PF, h0 - .12, .7), (PF + .30, h0, .8), (PF + .42, h0 + .12, 1.05), (PF + .70, h0 + .30, .95), (5.2, h0 + .30, 1.), (5.2, TB + .0, 1.12)]
        for (a, y, k), (b, w, l) in zip(M[:-1], M[1:]): L = hypot(b - a, w - y); P = np.array([[(s * a, y, z) for z in np.linspace(Z1, Z0, 5)], [(s * b, w, z) for z in np.linspace(Z1, Z0, 5)]]); p.grade(P, c, [[(-s * z, t) for z in np.linspace(Z1, Z0, 5)] for t in (.5 - L if L < .5 else 0, .5)], np.array([[k] * 5, [l] * 5]), liso=False)
        gx = [(5.14, TB), (5.14, .42), (5.22, .42), (5.22, .60), (4.90, .60), (4.90, .42), (4.98, .42), (4.98, TB)]; tv = [(.5, 1.5), (.44, .5), (.5, .7), (0, .33), (.3, .5), (.44, .5), (.5, 1.5)]; k = [(.92, 1.05), (.8, .8), (1.1, 1.16), (1.16, 1.16), (1.16, 1.1), (.8, .8), (1.05, .9)]
        for i in range(7): (a, y), (b, w) = gx[i], gx[i + 1]; zz = np.linspace(Z1, Z0, 5); P = np.array([[(s * a, y, z) for z in zz], [(s * b, w, z) for z in zz]]); p.grade(P, c, [[(-s * z + (1.7 if i > 1 else 0), t) for z in zz] for t in tv[i]], np.array([[q] * 5 for q in k[i]]), liso=False)
        # mísulas sob a cornija
        for z in np.arange(-9.5, 10, 1.0): p.prisma([(0, 0), (.46, .22), (.46, .36), (0, .36)][::1] if s > 0 else [(0, 0), (0, .36), (-.46, .36), (-.46, .22)], (s * PF, h0 - .34 + .0, z), (1, 0, 0), (0, 1, 0), -.17, .17, c, 0, .95, lados=(0, 1) if s > 0 else (2, 3), fundo=True)
    # ventre do arco, em tijolo
    G = np.array([[(x, ELI(a)[1], ELI(a)[0]) for a in A] for x in (-PF - .1, 0, PF + .1)]); st = [[(c, x) for c in comp] for x in (-PF, 0, PF)]; p.grade(G, TIJOLO, st, np.array([[.95] * (n + 1), [.8] * (n + 1), [.95] * (n + 1)]))
    # tabuleiro e fundo do pilar
    W = np.array([[(x, TB, z) for z in (-10, 0, 10)] for x in (-4.98, 4.98)]); p.grade(W, Metros('Pedra', 5.), W[..., [2, 0]], .72)
    for q in (1, -1): f = [(-PF, -9, q * 8.6), (PF, -9, q * 8.6), (PF, -9, q * 10), (-PF, -9, q * 10)]; p.poli(f if q > 0 else f[::-1], Metros('Pedra', 5.), cor=.8)
    # topos nas emendas: ficam escondidos entre dois arcos e fecham o último
    for q in (1, -1): f = [(-PF, -9, q * 10), (PF, -9, q * 10), (PF, TB, q * 10), (-PF, TB, q * 10)]; p.poli(f if q > 0 else f[::-1], TIJOLO)
    def cor(q, n):
        x, y, z = q; k = .30 * np.exp(-((y - h0) / .9) ** 2) * (abs(x) > 4.4) + .25 * np.clip((-7.2 - y) / 1.8, 0, 1); return 1 - k * (1 - LIMO)
    tinge([p], cor)
    return [p], dict(copias=((0, 0, 0), (0, 0, 20), (0, 0, -20)), alcance=2.6, forca=.7)


def viaduto_pilar():
    p = Parte('SM_Pilar'); c = Metros('Pedra', 5.); ys = [-10, -7.5, -5, -2.5, 0]
    # cunhais de pedra nos cantos e, entre eles, pano de tijolo rebaixado; tudo repete a cada 5 m ou 2,5 m, sem emenda ao empilhar
    def pano(a, b, tex, giro): W = np.array([[(*(V(*a) if j == 0 else V(*b)), 0)[:0] or (a[0] if j == 0 else b[0], y, a[1] if j == 0 else b[1]) for j in (0, 1)] for y in ys]); L = hypot(b[0] - a[0], b[1] - a[1]); p.grade(W, tex, [[(giro, y), (giro + L, y)] for y in ys], liso=False)
    X, Z, q, r = PF, PZ, .95, .10
    pts = [(X, Z), (X, -Z), (X - q, -Z), (X - q, -Z + r), (-X + q, -Z + r), (-X + q, -Z), (-X, -Z), (-X, Z), (-X + q, Z), (-X + q, Z - r), (X - q, Z - r), (X - q, Z)]
    for i in range(12): a, b = pts[i], pts[(i + 1) % 12]; tij = i in (3, 9); pano(a, b, TIJOLO if tij else c, 0. if tij else (i * 1.37 % 5))
    for y, o in ((0, 1), (-10, -1)):
        for a, b, w in ((-X, -X + q, Z), (-X + q, X - q, Z - r), (X - q, X, Z)): f = [(a, y, w), (b, y, w), (b, y, -w), (a, y, -w)]; p.poli(f if o > 0 else f[::-1], c, cor=.9)
    tinge([p], lambda q, n: V(.97, .97, .94)); return [p], dict(copias=((0, 0, 0), (0, 10, 0), (0, -10, 0)), alcance=1.2, forca=.5)


# ------------------------------------------------------------------ gare
CX, EAVE, FLE = 9.4, 7.3, 3.9       # coluna, altura do apoio, flecha do arco
RA = (CX ** 2 + FLE ** 2) / 2 / FLE; YC = EAVE + FLE - RA
arco = lambda x, d=0.: V(x * (RA + d) / RA, YC + sqrt(RA ** 2 - x ** 2) * (RA + d) / RA)
ang = lambda x, d=0.: V(sin(x) * (RA + d), YC + cos(x) * (RA + d))
AM = np.arcsin(CX / RA); AB = np.arcsin(10.15 / (RA + .45)); LZ = 2.7; AL = np.arcsin(LZ / (RA + .45)); LY = ang(AL, .45)[1]; LV = LY + .46; LM = 12.40   # lanternim: pé, topo do montante, cumeeira


def coluna(p, x, z, topo, tex=FERRO, base=.75, r=.15):
    b = base; P = [(.30, b), (.30, b + .12), (.30, b + .12), (.24, b + .16), (.24, b + .62), (.24, b + .62), (.19, b + .70), (r, b + .86), (r, b + 1.9), (r * .86, topo - .55), (r * .86, topo - .55), (r * 1.25, topo - .45), (r * 1.5, topo - .2), (r * 2.1, topo - .10), (r * 2.1, topo)]
    p.torno(P, (x, 0, z), (0, 1, 0), FERRO.com(giro=True, estica=False), 8, [.8, .85, 1, .95, 1, 1.1, 1, .92, .95, 1, .95, 1., 1, 1.12, 1.05], fase=pi / 8, liso=False if r > .2 else True)
    for y, k in ((b + 1.95, 1.18), (topo - .62, 1.12)): p.torno([(r * k, y - .05), (r * k * 1.12, y), (r * k, y + .05)], (x, 0, z), (0, 1, 0), LATAO.com(estica=True), 8, fase=pi / 8)


def mao(p, a, b, c, w=.09, h=.10, tex=FERRO, n=4):
    """mão-francesa curva de a até b, puxada para c"""
    t = np.linspace(0, 1, n + 1)[:, None]; P = (1 - t) ** 2 * V(*a) + 2 * t * (1 - t) * V(*c) + t ** 2 * V(*b)
    for u, v in zip(P[:-1], P[1:]): p.viga(u, v, w, h, tex, cima=un(V(*a) + V(*b) - 2 * V(*c)))


def lambrequim(p, a, b, alt, passo_, tex=TABUA1, dupla=True, cor=1., y2=None):
    """tábua recortada pendurada entre a e b (mesma altura)"""
    a, b = V(*a), V(*b); L = np.linalg.norm(b - a); e = (b - a) / L; n = max(1, round(L / passo_)); w = L / n; g = tex.com(giro=True, estica=True); q = np.cross(e, V(0, 1, 0))
    for i in range(n):
        o = a + e * w * i; P = [o + V(0, -alt * .62, 0), o + e * w * .25 + V(0, -alt * .93, 0), o + e * w * .5 + V(0, -alt, 0), o + e * w * .75 + V(0, -alt * .93, 0), o + e * w + V(0, -alt * .62, 0), o + e * w, o]
        P = [P[0], P[1], P[3], P[4], P[5], P[6]] if not y2 else P
        st = [((v - o) @ e / w * .195 + .2 * i, -v[1]) for v in P]; st = [(s[0], s[1]) for s in st]
        p.poli(P, g, st, cor=[.86, .8, .8, .86, 1, 1] if not y2 else 1)
        if dupla: P2 = [v - q * .035 for v in P[::-1]]; p.poli(P2, g, st[::-1], cor=.7)


def tesoura(p, z, n=14, w=.16):
    """arco treliçado com os banzos rebitados"""
    AA = np.linspace(-AM, AM, n + 1); d0, d1 = -.52, .22; P0, P1 = [ang(a, d0) for a in AA], [ang(a, d1) for a in AA]; q = lambda v, k=0.: (v[0], v[1], z + k)
    for i in range(n):
        p.viga(q(P0[i]), q(P0[i + 1]), w, .11, REBITE, lados='abcd', st0=i * .9); p.viga(q(P1[i]), q(P1[i + 1]), w, .11, REBITE, lados='abd', st0=i * .9)
        a, b = (P0[i], P1[i + 1]) if i % 2 else (P1[i], P0[i + 1]); p.viga(q(a), q(b), .05, .08, FERRO, lados='abcd')
        if i % 2: p.viga(q(P0[i]), q(P1[i]), .05, .07, FERRO, lados='bd')


def gare_modulo():
    p = Parte('SM_Estrutura'); r = Parte('SM_Cobertura'); v = Parte('SM_Vidro'); Z = [-20 / 3, 0., 20 / 3]
    for z in Z:
        tesoura(p, z)
        for s in (1, -1):
            x = s * CX; coluna(p, x, z, EAVE - .55); p.caixa((x, EAVE - .30, z), (.34, .55, .34), FERRO, '-y')
            pe = V(x - s * .14, EAVE - 2.15, z); mao(p, pe, (*ang(s * AM * .77, -.56), z), (x - s * .35, EAVE - .35, z), n=4)
            for q in (1, -1): mao(p, (x, EAVE - 1.9, z + q * .13), (x, EAVE - .42, z + q * 1.75), (x, EAVE - .5, z + q * .30), n=3)
            mao(p, (x + s * .13, EAVE - 1.5, z), (*(V(*arco(s * CX, .12)) + V(s * .55, -.36)), z), (x + s * .2, EAVE - .5, z), .07, .08, n=2)
    # vigas de beiral e terças de ponta a ponta
    for s in (1, -1):
        x = s * CX
        for k in range(3): a, b = -10 + k * 20 / 3, -10 + (k + 1) * 20 / 3; p.viga((x, EAVE - .30, a), (x, EAVE - .30, b), .14, .26, REBITE, st0=k * 20 / 3)
        for f in (.42, .72): a = ang(s * AM * f, .22); p.viga((*a, -10), (*a, 10), .10, .16, FERRO, cima=(sin(s * AM * f), cos(s * AM * f), 0), lados='abd')
        # calha e lambrequim no beiral
        b = ang(s * AB, .45); q = 1 if s > 0 else -1; bx, by = b
        for (dx, dy), (ex, ey), k in (((0, .10), (.16, .10), .9), ((.16, .10), (.16, -.10), 1.), ((.16, -.10), (-.02, -.10), .8)): f = [(bx + s * dx, by + dy, -10), (bx + s * dx, by + dy, 10), (bx + s * ex, by + ey, 10), (bx + s * ex, by + ey, -10)]; p.poli(f if s > 0 else f[::-1], FERRO, [(w[2], abs(w[0]) + abs(w[1])) for w in (f if s > 0 else f[::-1])], cor=k)
        lambrequim(p, (bx + s * .06, by - .08, 10 * q), (bx + s * .06, by - .08, -10 * q), .55, .40)
    # telha ondulada por cima, forro de tábua por baixo
    zz = np.linspace(-10, 10, 7)
    for s in (1, -1):
        A = np.linspace(AL, AB, 7)
        for a, b in zip(A[:-1], A[1:]):
            P = np.array([[(*ang(s * t, .45), z) for z in zz] for t in (b, a)]); o = P if s < 0 else P[:, ::-1]; st = np.array([[(-s * z, k) for z in zz] for k in (0, 1)]); st = st if s < 0 else st[:, ::-1]
            N0 = len(r.p); r.grade(o, ONDULADA, st)
            for i in range(N0, len(r.p)): r.n[i] = np.array([un(V(w[0], w[1] - YC, 0)) for w in r.p[i]])
        for a, b in zip(A[:-1:2], A[2::2]):
            P = np.array([[(*ang(s * t, .37), z) for z in zz[::2]] for t in (b, a)]); o = P[:, ::-1] if s < 0 else P; st = np.array([[(z, k) for z in zz[::2]] for k in (0, 1)]); r.grade(o, TABUA.com(estica=True), st if s > 0 else st[:, ::-1], .78)
        a, b = ang(s * AL, .45), ang(s * AL, .37);
        # lanternim: montante envidraçado e base de ferro
        x, y = ang(s * AL, .45); y1 = LV; f = [(s * LZ, y - .1, -10), (s * LZ, y - .1, 10), (s * LZ, y + .14, 10), (s * LZ, y + .14, -10)]; p.poli(f[::-1] if s > 0 else f, REBITE, [(w[2], w[1]) for w in (f[::-1] if s > 0 else f)]); f2 = [(w[0] - s * .06, w[1], w[2]) for w in f]; p.poli(f2 if s > 0 else f2[::-1], REBITE, [(w[2], w[1]) for w in (f2 if s > 0 else f2[::-1])], cor=.7)
        f = [(s * LZ, y + .14, -10), (s * LZ, y + .14, 10), (s * LZ, y1, 10), (s * LZ, y1, -10)]; f = f[::-1] if s > 0 else f; v.poli(f, VIDRO, [(w[2] * 1.0, (w[1] - y) / .46 * 1.2) for w in f])
        p.viga((s * (LZ + .04), y1 + .02, -10), (s * (LZ + .04), y1 + .02, 10), .22, .12, FERRO)
        # vidro do telhado, em dois panos
        T0, T1 = V(s * (LZ + .02), y1 + .07), V(0, LM); M = (T0 + T1) / 2 + V(0, .07); L = 0
        for a, b in ((T0, M), (M, T1)): f = [(*a, -10), (*a, 10), (*b, 10), (*b, -10)]; f = f[::-1] if s > 0 else f; l = np.linalg.norm(b - a); v.poli(f, VIDRO, [(w[2], L if abs(w[0]) > abs(b[0]) + 1e-3 else L + 1.2) for w in f]); L += 1.2
        p.viga((*M, -10), (*M, 10), .07, .09, FERRO, lados='abcd')
        for z in [*Z, *(z + 10 / 3 for z in Z)]:
            if z > 9.99: z = -10 + .0
            if abs(abs(z) - 10) < 1e-6: continue
            for a, b in ((T0, M), (M, T1)): p.viga((*a, z), (*b, z), .09, .11, FERRO, lados='abcd')
            if z in Z: p.viga((s * (LZ + .02), y - .1, z), (s * (LZ + .02), y1, z), .12, .12, FERRO); p.viga((*T0, z), (0, y1 + .02, z), .07, .10, FERRO)
    p.viga((0, LM + .03, -10), (0, LM + .03, 10), .22, .16, LATAO, cor=.8)
    return [p, r, v], dict(copias=((0, 0, 0), (0, 0, 20), (0, 0, -20)), alcance=2.2, forca=.6, chao=None)


def gare_ponta():
    p = Parte('SM_Timpano'); v = Parte('SM_Vidro'); n = 20; AA = np.linspace(-AB, AB, n + 1); GY = EAVE - .55; q = lambda a, z=0.: (a[0], a[1], z)
    # arco de testa: cobre a borda do telhado
    for i in range(n):
        a, b = AA[i], AA[i + 1]; I, O = -.55, .56
        for z, f, tiras in ((.24, 1, ((I, I + .24, .24, REBITE, 1.), (I + .24, O - .26, .17, FERRO.com(per=4., estica=True), .9), (O - .26, O, .24, REBITE, 1.06))), (-.10, -1, ((I, O, -.10, FERRO.com(per=4., estica=True), .8),))):
            for u, w, zz, tx, k in tiras: P = [q(ang(a, u), zz), q(ang(b, u), zz), q(ang(b, w), zz), q(ang(a, w), zz)]; p.poli(P if f > 0 else P[::-1], tx, ([(a * RA, 0), (b * RA, 0), (b * RA, 1), (a * RA, 1)])[::f], cor=k)
        for d, f in ((I + .24, 1), (O - .26, -1)): P = [q(ang(a, d), .24), q(ang(b, d), .24), q(ang(b, d), .17), q(ang(a, d), .17)]; p.poli(P if f > 0 else P[::-1], FERRO, cor=.75 if f < 0 else 1.)
        for d, f, k in ((O, 1, 1.1), (I, -1, .75)): P = [q(ang(a, d), .24), q(ang(b, d), .24), q(ang(b, d), -.10 if f < 0 else -.45), q(ang(a, d), -.10 if f < 0 else -.45)]; p.poli(P if f > 0 else P[::-1], FERRO, [(a * RA, 0), (b * RA, 0), (b * RA, .3), (a * RA, .3)][::f], cor=k)
        # filete de latão
        P = [q(ang(a, .02), .20), q(ang(b, .02), .20), q(ang(b, .10), .20), q(ang(a, .10), .20)]; p.poli(P, LATAO, [(a * RA, 0), (b * RA, 0), (b * RA, .1), (a * RA, .1)])
    # colunas das pontas e viga treliçada
    for s in (1, -1): coluna(p, s * CX, .07, GY - .85, r=.17); p.caixa((s * CX, GY - .05, .07), (.5, 1.6, .42), ARMARIO, '', 1.); p.torno([(.05, 0), (.17, .10), (.13, .28), (.0, .55)], (s * CX, GY + .75, .07), (0, 1, 0), LATAO.com(estica=True), 6)
    X = CX - .2
    for y in (GY + .30, GY - .62): p.viga((-X, y, .07), (X, y, .07), .30, .14, REBITE)
    m = 22; w = 2 * X / m
    for i in range(m):
        a, b = -X + i * w, -X + (i + 1) * w
        p.viga((a, GY - .55, .10), (b, GY + .23, .10), .045, .07, FERRO); p.viga((a, GY + .23, .04), (b, GY - .55, .04), .045, .07, FERRO)
    lambrequim(p, (-X, GY - .66, .12), (X, GY - .66, .12), .62, .62)
    # leque de montantes e três anéis, com vidro atrás
    C = V(0, GY + .37); k = 17; H = [pi * i / k for i in range(1, k)]
    def limite(t, d=-.5):
        e = V(cos(t), sin(t)); o = C - V(0, YC); b = o @ e; return -b + sqrt(b * b - (o @ o - (RA + d) ** 2))
    for i, t in enumerate(H): e = V(cos(t), sin(t)); p.viga(q(C + e * 1.0, .06), q(C + e * limite(t), .06), .07, .10, FERRO, lados='abcd' if i % 2 else 'abcd')
    for f in (.40, .70):
        for i in range(k): a, b = pi * i / k, pi * (i + 1) / k; g = lambda t: C + V(cos(t), sin(t)) * (1.05 + f * (limite(max(.02, min(pi - .02, t))) - 1.05)); p.viga(q(g(a), .06), q(g(b), .06), .07, .10, FERRO, lados='abcd')
    for i in range(k):
        a, b = pi * i / k, pi * (i + 1) / k; F = lambda t: C + V(cos(t), sin(t)) * limite(t, -.45); Pa, Pb = F(a), F(b); c = [(0, 0), (.6, 0), (.6, 1.2), (0, 1.2)]
        for z, o in ((.02, 1),): v.poli([q(C, z), q(Pa, z), q(Pb, z)], VIDRO, [(.3 + .6 * (i % 4), .05), (.06 + .6 * (i % 4), 1.15), (.54 + .6 * (i % 4), 1.15)])
    # relógio dos dois lados, com aro de latão, e pináculo
    c = V(0, GY + 1.62); R = 1.02
    for z, f in ((.20, 1), (-.06, -1)):
        e = V(0, 0, f); A = np.arange(16) * 2 * pi / 16; P = [(c[0] + R * cos(a), c[1] + R * sin(a), z + f * .10) for a in A]; st = [(f * cos(a), sin(a)) for a in A]; p.poli(P if f > 0 else P[::-1], RELOGIO, st if f > 0 else st[::-1])
        p.torno([(R + .14, 0), (R + .16, .10), (R + .08, .17), (R * .985, .11)], (*c, z), e, LATAO.com(estica=True), 16, [.7, 1, 1.12, .8])
    p.torno([(R + .14, -.06), (R + .14, .20)], (*c, 0), (0, 0, 1), FERRO, 16)
    # frente do lanternim
    T0, M, T1 = V(LZ + .02, LV + .07), V((LZ + .02) / 2, (LV + .07 + LM) / 2 + .07), V(0, LM); yb = ang(0, .5)[1] - .02
    for s in (1, -1):
        g = lambda w, z=.07: (s * w[0], w[1], z); p.viga(g(T0), g(M), .16, .13, FERRO, pontas=True); p.viga(g(M), g(T1), .16, .13, FERRO); p.viga(g((LZ, LY - .1)), g((LZ, LV + .1)), .14, .14, FERRO); p.viga(g((M[0], ang(AL / 2, .5)[1] - .05)), g(M), .07, .07, FERRO)
        f = [g((0, yb), .05), g((LZ, LY), .05), g(T0, .05), g(M, .05), g(T1, .05)]; v.poli(f if s > 0 else f[::-1], VIDRO, [(w[0] * .6, w[1] * .9) for w in (f if s > 0 else f[::-1])])
    p.torno([(.30, 0), (.26, .12), (.10, .22), (.16, .38), (.16, .38), (.20, .46), (.05, .62), (.09, .72), (.0, 1.15)], (0, LM + .04, .07), (0, 1, 0), LATAO.com(estica=True), 8)
    return [p, v], dict(alcance=1.2, forca=.55)


# ------------------------------------------------------------------ abrigo
def abrigo():
    p = Parte('SM_Abrigo'); t = Parte('SM_Telhado'); L = 8.; xa, xb = 1.62, -1.75; ya, yb = 3.62, 2.62   # frente alta em +x (via), fundo baixo em -x
    f = lambda x: yb + (ya - yb) * (x - xb) / (xa - xb)
    ex = un(V(xa - xb, ya - yb, 0)); nn = V(-ex[1], ex[0], 0); O = lambda x, z, d: V(x, f(x), z) + nn * d; x0, x1 = -2.0, 2.0
    # telhado: três tiras de telha, cumeeira na frente, forro de tábua
    xs = np.linspace(x0, x1, 5); zz = np.linspace(-4, 4, 6)
    for a, b in zip(xs[:-1], xs[1:]): P = np.array([[O(x, z, .19) for z in zz] for x in (a, b)]); t.grade(P, BARRO, [[(z, k) for z in zz] for k in (0, 1)], liso=False)
    P = np.array([[O(x, z, .10) for z in zz[::5]] for x in (x1, 0, x0)]); t.grade(P, TABUA.com(giro=True), [[(z, x) for z in zz[::5]] for x in (0, 2, 4.)], .82, liso=False)
    for z, s in ((4, 1), (-4, -1)): q = [O(x0, z, .02), O(x1, z, .02), O(x1, z, .20), O(x0, z, .20)]; t.poli(q if s > 0 else q[::-1], TABUA1.com(estica=True), cor=1.02)
    q = [O(x0, -4, .06), O(x0, 4, .06), O(x0, 4, .19), O(x0, -4, .19)]; t.poli(q, TABUA1); q = [O(x1, 4, .06), O(x1, -4, .06), O(x1, -4, .19), O(x1, 4, .19)]; t.poli(q, TABUA1)
    t.torno([(.11, -4.04), (.11, 4.04)], (*O(x1 - .06, 0, .20)[:2], 0), (0, 0, 1), BARRO.com(estica=True, giro=True), 7, [.95, .95], (True, True), fase=.4)
    lambrequim(p, (x1 + .02, f(x1) + .08, 4), (x1 + .02, f(x1) + .08, -4), .30, .32); lambrequim(p, (x0 - .02, f(x0) + .08, -4), (x0 - .02, f(x0) + .08, 4), .24, .5, dupla=False)
    # caibros, frechais e colunas
    for z in np.linspace(-3.7, 3.7, 6): p.viga(O(x0 + .05, z, .03), O(x1 - .05, z, .03), .09, .14, TABUA1, cima=nn, lados='abd')
    p.viga((xa - .1, f(xa - .1) - .14, -3.95), (xa - .1, f(xa - .1) - .14, 3.95), .14, .18, TABUA1, pontas=True); X = xa - .1
    for z in (-3.45, -1.15, 1.15, 3.45):
        h = f(X) - .23; P = [(.15, 0), (.15, .12), (.15, .12), (.11, .16), (.10, .55), (.10, .55), (.065, .62), (.052, h - .5), (.052, h - .5), (.09, h - .42), (.075, h - .30), (.12, h - .06), (.12, h)]; p.torno(P, (X, 0, z), (0, 1, 0), FERRO.com(giro=True), 6, [.8, .9, 1.1, 1, 1, 1.1, 1, 1, 1, 1.1, .95, 1.1, 1])
        for s in (1, -1):
            if abs(z + s * .7) < 3.96: mao(p, (X, h - .75, z + s * .05), (X, h + .02, z + s * .66), (X, h - .08, z + s * .10), .04, .05, n=3)
        mao(p, (X - .05, h - .75, z), (X - .62, f(X - .62) - .06, z), (X - .1, h - .10, z), .04, .05, n=3)
    # parede de fundo e meias paredes laterais, rodapé vinho
    bx = xb + .1; H = f(bx) + .02; V_ = TABUA.com(giro=True)
    for x, s in ((bx + .06, 1), (bx - .06, -1)):
        for (y0, y1, tx) in ((.55, H, V_), (0, .55, VINHO)):
            W = np.array([[(x, y, z) for z in np.linspace(3.8, -3.8, 5) * (1 if s > 0 else 3.85 / 3.8)] for y in (y0, y1)]); W = W if s > 0 else W[:, ::-1]
            for j in range(4): p.poli([W[0, j], W[0, j + 1], W[1, j + 1], W[1, j]], tx, [(-w[2], w[1]) for w in (W[0, j], W[0, j + 1], W[1, j + 1], W[1, j])]) if tx is VINHO else [p.poli([V(x, y0, a), V(x, y0, b), V(x, y1, b), V(x, y1, a)], V_, [(-a, y0), (-b, y0), (-b, y1), (-a, y1)]) for a, b in [(W[0, j, 2] + (W[0, j + 1, 2] - W[0, j, 2]) * i / 3, W[0, j, 2] + (W[0, j + 1, 2] - W[0, j, 2]) * (i + 1) / 3) for i in range(3)]]
    for z, s in ((3.8, 1), (-3.8, -1)):
        xe = -.45
        for w, d in ((z + s * .05, s), (z - s * .05, -s)):
            for i in range(2): a, b = bx - .06 + (xe - bx + .06) * i / 2, bx - .06 + (xe - bx + .06) * (i + 1) / 2; q = [(a, .55, w), (b, .55, w), (b, f(b) + .02, w), (a, f(a) + .02, w)]; st = [(k[0], k[1]) for k in q]; p.poli(q if d > 0 else q[::-1], V_, st if d > 0 else st[::-1]);
            q = [(bx - .06, 0, w), (xe, 0, w), (xe, .55, w), (bx - .06, .55, w)]; p.poli(q if d > 0 else q[::-1], VINHO, ([(k[0], k[1]) for k in q])[::1 if d > 0 else -1])
        p.caixa((xe + .02, f(xe) / 2, z), (.12, f(xe), .14), TABUA1.com(giro=True), '-y +y');
    p.viga((bx + .09, .57, 3.74), (bx + .09, .57, -3.74), .07, .06, TABUA1, lados='abcd')
    # banco ripado com pés de ferro
    x = bx + .42
    for i, (dx, y, w, h) in enumerate(((-.02, .46, .11, .035), (.12, .47, .11, .035), (.26, .46, .11, .035))): p.viga((x + dx, y, -2.6), (x + dx, y, 2.6), w, h, BANCO, pontas=True, st0=i, cor=1.1)
    for i, y in enumerate((.64, .78, .92)): p.viga((x - .10 - i * .025, y, -2.6), (x - .10 - i * .025, y, 2.6), .03, .10, BANCO, pontas=True, st0=i * .7 + .4, cor=1.05)
    for z in (-2.35, 0, 2.35): p.viga((x - .12, 0, z), (x - .08, .5, z), .05, .06, FERRO, cima=(1, 0, 0)); p.viga((x + .30, 0, z), (x + .22, .45, z), .05, .06, FERRO, cima=(1, 0, 0)); p.viga((x - .10, .43, z), (x + .30, .43, z), .05, .05, FERRO, lados='abd'); p.viga((x - .10, .45, z), (x - .19, 1.0, z), .05, .05, FERRO, cima=(1, 0, 0), lados='bcd')
    return [p, t], dict(alcance=1.6, forca=.7, chao=0.)


# ------------------------------------------------------------------ sinal
def sinal():
    """os focos olham para +z"""
    p = Parte('SM_Sinal')
    p.prisma([(-.42, -.62), (.42, -.62), (.42, .50), (-.42, .50)], (0, 0, 0), (1, 0, 0), (0, 0, -1), 0, .22, CONCRETO, .03, 1., topo=True); p.caixa((0, .235, 0), (.46, .03, .46), PRETO, '-y')
    hp = 4.88; p.torno([(.12, .25), (.12, .30), (.075, .34), (.075, 1.9), (.07, 3.4), (.07, hp), (.07, hp), (.09, hp + .02), (.05, hp + .12)], (0, 0, 0), (0, 1, 0), CLARO, 8, [.8, .9, .95, 1, 1, 1, 1, 1.1, 1.05], (False, True), fase=pi / 8)
    for k in range(4): a = k * pi / 2; e = V(cos(a), 0, sin(a)); p.poli([e * .07 + V(0, .25, 0), e * .20 + V(0, .25, 0), e * .07 + V(0, .52, 0)], CLARO); p.poli([e * .07 + V(0, .52, 0), e * .20 + V(0, .25, 0), e * .07 + V(0, .25, 0)], CLARO)
    # alvo oval com borda clara
    R, h, cy = .40, .33, 4.12; A = np.concatenate([np.linspace(0, pi, 9), np.linspace(pi, 2 * pi, 9)]); oval = lambda r: [(r * cos(a), cy + (h if i < 9 else -h) + r * sin(a)) for i, a in enumerate(A)]; z0, z1 = .10, .15
    a, b = oval(R), oval(R - .045); n = len(a); p.poli([(*q, z1) for q in b], PRETO); p.poli([(*q, z0) for q in a[::-1]], PRETO, cor=.9)
    for i in range(n): j = (i + 1) % n; p.poli([(*a[i], z1), (*a[j], z1), (*b[j], z1), (*b[i], z1)], CLARO, cor=1.05); p.poli([(*a[i], z0), (*a[j], z0), (*a[j], z1), (*a[i], z1)], CLARO, cor=.95)
    p.caixa((0, 4.30, .06), (.12, .12, .10), PRETO, '-z +z'); p.caixa((0, 3.90, .06), (.12, .12, .10), PRETO, '-z +z')
    focos = []
    for nome, y, u in (('Verde', cy + .30, 0), ('Vermelho', cy - .30, 1)):
        r = .155; m = 10; F = np.arange(m) * 2 * pi / m; tubo = lambda q, z: [(q * cos(f), y + q * sin(f), z) for f in F]
        p.torno([(r + .035, 0), (r + .035, .09), (r + .035, .09), (r, .09), (r, .02)], (0, y, z1), (0, 0, 1), PRETO, m, [1, 1.3, 1.5, 1.3, .5], fase=0)
        # pala: meio tubo que avança em cima
        B = np.linspace(-.25, pi + .25, 8); q0 = [(r + .02) * V(cos(f), sin(f)) for f in B]; prof = [.10 + .30 * max(0., sin((f + .25) / (pi + .5) * pi)) ** .7 for f in B]
        G = np.array([[(w[0], y + w[1], z1 + .06) for w in q0], [(w[0], y + w[1], z1 + .06 + d) for w, d in zip(q0, prof)]]); st = [[(i, 0) for i in range(8)], [(i, 4) for i in range(8)]]; p.grade(G, PRETO, st, 1.5); G2 = G.copy(); G2[..., :2] = (G2[..., :2] - [0, y]) * .94 + [0, y]; p.grade(G2, PRETO, st, .7, vira=True)
        o = Parte(nome, (0, y, z1 + .03)); K = Selo('Foco', 128 * u, 0, 128 * (u + 1), 128, 128); K.uv = (lambda u: lambda st: np.stack([(u + .5 + np.asarray(st)[:, 0] * .47) / 2, .5 - np.asarray(st)[:, 1] * .47], 1))(u)
        for i in range(m): f, g = F[i], F[(i + 1) % m]; P = [(0, 0, .05), (r * cos(f), r * sin(f), 0), (r * cos(g), r * sin(g), 0)]; o.poli(P, K, [(0, 0), (cos(f), sin(f)), (cos(g), sin(g))], n=[(0, 0, 1), un(V(cos(f) * .6, sin(f) * .6, 1)), un(V(cos(g) * .6, sin(g) * .6, 1))])
        focos.append(o)
    # escada e guarda-corpo atrás
    zz = -.30
    for s in (1, -1): p.viga((s * .15, .22, zz), (s * .15, 3.30, zz), .03, .03, CLARO, cima=(0, 0, 1))
    for y in np.arange(.52, 3.3, .30): p.viga((-.15, y, zz), (.15, y, zz), .022, .022, CLARO, lados='abcd')
    p.caixa((0, 3.32, -.24), (.72, .04, .36), PRETO);
    for s in (1, -1):
        for a, b in (((s * .33, 3.32, -.40), (s * .33, 4.35, -.40)), ((s * .33, 4.35, -.40), (s * .07, 4.42, -.04))): p.viga(a, b, .028, .028, CLARO, cima=(0, 0, 1) if a[0] == b[0] else (0, 1, 0))
    p.viga((-.33, 4.35, -.40), (.33, 4.35, -.40), .028, .028, CLARO)
    for y in (1.12, 2.32): p.viga((0, y, -.06), (0, y, zz), .03, .03, CLARO)
    # armário de relés
    p.caixa((-.56, .30, 0), (.44, .60, .50), ARMARIO, '-y +y'); p.prisma([(-.81, -.28), (-.31, -.28), (-.31, .28), (-.81, .28)], (0, .60, 0), (1, 0, 0), (0, 0, -1), 0, .05, FERRO, .015, 1.1, fundo=True)
    return [p, *focos], dict(alcance=.6, forca=.6, chao=0.)
