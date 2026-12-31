"""Litorina e carro de passageiros. Um quarto da caixa é modelado e espelhado; o UV cai direto na pintura (perfil.py)."""
import os
from malha import *
from perfil import *
A_ = os.path.dirname(os.path.abspath(__file__)); D = lambda m='Pintura': Direto(m, N); K1 = SEC[:, 1]
_ang = np.array([atan2(-(b[0] - a[0]), b[1] - a[1]) for a, b in zip(SEC[:-1], SEC[1:])]); ANG = np.concatenate([[_ang[0]], (_ang[1:] + _ang[:-1]) / 2, [pi / 2]]); ANG[2:6] = 0
nsec = lambda y: (lambda a: V(cos(a), sin(a), 0))(float(np.interp(y, K1, ANG)))


def vira(p, P, d, uv, n=None, cor=1., m='Pintura'):
    """polígono voltado para a direção d"""
    P = [V(*q) for q in P]; f = sum(np.cross(P[i] - P[0], P[i + 1] - P[0]) for i in range(1, len(P) - 1)); o = 1 if f @ V(*d) > 0 else -1; cor = cores(cor, len(P)); p.poli(P[::o], D(m), list(uv)[::o], None if n is None else list(n)[::o], cor[::o])


def reg(nome, k=1.):
    """pedaço da folha, em metros a 300 px por metro, centrado"""
    x0, y0, x1, y1 = R[nome]
    class T_:
        mat = 'Pintura'
        def uv(s, st):
            st = np.asarray(st, float); c = (st.max(0) + st.min(0)) / 2; t = (st.max(0) - st.min(0)) * 300 * k; W = np.array([x1 - x0 - 6, y1 - y0 - 6]); e = np.minimum(1, W / np.maximum(t, 1e-6)); q = (st - c) * 300 * k * e; return (np.array([(x0 + x1) / 2, (y0 + y1) / 2]) + q * [1, -1]) / N
    return T_()


def cheio(nome, m='Pintura'): x0, y0, x1, y1 = R[nome]; t = Selo(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1, N); return t


def espelha(p, q, xs=(1, -1), zs=(1, -1)):
    for a in xs:
        for b in zs: p.copia(q, np.diag([a, 1, b]))


# ------------------------------------------------------------------ caixa
def lateral(q, vid):
    """um quarto: x > 0, z > 0; janelas recuadas com o vidro no fundo"""
    p = Parte('q'); fim = FIM[q]; J = JAN[q]
    zb = [0, 1.61, 3.23, 4.85, 6.6, 7.5, 8.7, 9.0] if q == 'litorina' else [0, .86, 2.58, 4.30, 6.02, 7.9, 8.45, 9.45, 9.55]; U = lambda z, s: lado(z, s)
    f = lambda y, z: y if q == 'litorina' or z < fim - 1e-6 or y <= 3.10 else 3.10 + (y - 3.10) * .74
    for i in range(len(SEC) - 1):
        (x0, y0), (x1, y1) = SEC[i], SEC[i + 1]
        for a, b in zip(zb[:-1], zb[1:]):
            j = next((w for w in J if a - 1e-6 <= w[0] <= b), None) if i == 4 else None
            if j is None: vira(p, [(x0, f(y0, a), a), (x0, f(y0, b), b), (x1, f(y1, b), b), (x1, f(y1, a), a)], (x0 + .1, y1 - y0 if i > 5 else 0, 0), [U(a, PER[i]), U(b, PER[i]), U(b, PER[i + 1]), U(a, PER[i + 1])], [nsec(y0), nsec(y0), nsec(y1), nsec(y1)]); continue
            C = janela(j); meia_ = j[0] == 0.; 
            if meia_: C = np.array([(0, C[C[:, 1] > j[1]][:, 1].max())][:0] + [c for c in C if c[0] > 0]); yt, yb = j[1] + j[3] / 2, j[1] - j[3] / 2; C = np.array(sorted([tuple(c) for c in C], key=lambda c: atan2(c[1] - j[1], c[0]))); C = np.concatenate([[(0, yb)], C, [(0, yt)]])
            X = 1.5; P3 = lambda c, x=X: (x, c[1], c[0]); uu = lambda c: U(c[0], per(c[1])); n = len(C); nx = V(1, 0, 0); T = lambda *cs: vira(p, [P3(c) for c in cs], nx, [uu(c) for c in cs])
            if meia_:
                k = n // 2; T((0, y0), (b, y0), C[1], C[0]); T((0, y1), (b, y1), C[-2], C[-1]); T((b, y0), (b, y1), C[k], C[k - 1])
                for i_ in range(1, k - 1): T((b, y0), C[i_], C[i_ + 1])
                for i_ in range(k, n - 2): T((b, y1), C[i_], C[i_ + 1])
            else:
                E = [(b, y1), (a, y1), (a, y0), (b, y0)]
                for c in range(4):
                    for i_ in range(3): T(E[c], C[c * 4 + i_], C[c * 4 + i_ + 1])
                    T(E[c], E[(c + 1) % 4], C[((c + 1) * 4) % 16], C[c * 4 + 3])
            r = .05
            for i_ in range(n - 1 if meia_ else n):
                c, d = C[i_], C[(i_ + 1) % n]; m = (c + d) / 2; dz, dy = j[0] - m[0], j[1] - m[1]; e = lambda w: V(j[0], j[1]) + (w - V(j[0], j[1])) * .955; vira(p, [P3(c), P3(d), P3(d, X - r), P3(c, X - r)], (0, dy, dz), [uu(e(c)), uu(e(d)), uu(e(d)), uu(e(c))], cor=[.95, .95, .6, .6])
            vira(vid, [P3(c, X - r) for c in C], nx, [uu(c) for c in C], m='VidroPintado')
    return p


def nfrente(t, y):
    a = t * pi; c, s = max(1e-4, abs(cos(a))), max(1e-4, abs(sin(a))); e = 2 / EXPO; x, z = c ** e, s ** e; W, E = max(.02, meia(y)), max(.02, ext(y)); ang_ = float(np.interp(y, K1, ANG))
    if y > 3.699: return V(0, 1, 0)
    Wl = -np.tan(min(ang_, 1.5)); El = (ext(min(3.7, y + .12)) - ext(y - .12)) / (min(3.7, y + .12) - y + .12); k = EXPO; g = V(x ** (k - 1) / W, -(x ** k * Wl / W + z ** k * El / E), z ** (k - 1) / E); g[0] *= 1 if t <= .5 else -1; return un(g)


TS = np.concatenate([np.linspace(0, .25, 6), np.linspace(.25, .5, 5)[1:]])


def nariz(p, vid, lod=False):
    ys = sorted({*K1.tolist(), 2.1}) if not lod else [.78, 1.16, 1.86, 2.72, 3.10, 3.50, 3.70]; T = TS if not lod else [0, .08, .2, .35, .5]
    for y0, y1 in zip(ys[:-1], ys[1:]):
        for a, b in zip(T[:-1], T[1:]):
            q = [(a, y0), (b, y0), (b, y1), (a, y1)]; q = q[:3] if y1 > 3.69 else q; vira(p, [ponto_frente(*w) for w in q], nfrente((a + b) / 2, (y0 + y1) / 2), [frente(t, per(y)) for t, y in q], [nfrente(*w) for w in q])
    # avental: desce na frente do truque
    yb = lambda t: .78 - .36 * float(np.clip((t - .10) / .10, 0, 1)); q = [t for t in T if t > .07]
    for a, b in zip(q[:-1], q[1:]):
        P = [ponto_frente(a, yb(a), w=1.30), ponto_frente(b, yb(b), w=1.30), ponto_frente(b, .78), ponto_frente(a, .78)]; u = [frente(a, yb(a) - .78), frente(b, yb(b) - .78), frente(b, 0), frente(a, 0)]; d = nfrente((a + b) / 2, 1.); d[1] = 0; vira(p, P, d, u, [un(V(*(nfrente(t, 1.) * [1, 0, 1]))) for t in (a, b, b, a)])
        if not lod: k = R['ferro']; vira(p, [w - un(d) * .03 for w in P], -d, [(k[0] + 20 + 60 * i, k[1] + 40) for i in range(4)], cor=.6)
    if lod: return
    S3 = lambda a, y, o: ponto_frente(t_de(a), y) + nfrente(t_de(a), y) * o; U = lambda a, y: frente(t_de(a), per(y))
    for a0, a1, y0, y1, r in VIDROS_F:
        meio = a1 > AMAX
        def cadeia(e):
            A0, A1, Y0, Y1, r_ = a0 - e, a1 + e, y0 - e, y1 + e, r + e; q = [(A0 + r_ * (1 - cos(b)), r_ * sin(b)) for b in np.linspace(0, pi / 2, 4)]; c = [(a, (Y1 - r_ + h), (Y0 + r_ - h)) for a, h in q]; m = [w for w in np.linspace(a0 + r, a1 - r, 5 if not meio else 7)[1:-1]]; c += [(a, Y1, Y0) for a in m] + [(A1 - (a - A0), b, d) for a, b, d in c[::-1]]
            return [w for w in c if w[0] <= AMAX + 1e-6]
        g = cadeia(0); aros = [(cadeia(.055), -.012, .7), (cadeia(.035), .036, 1.12), (cadeia(.0), .036, 1.05), (cadeia(.0), .016, .55)]; dn = nfrente(t_de(min(AMAX, (a0 + a1) / 2)), (y0 + y1) / 2)
        for (a, b, c), (d, e, f) in zip(g[:-1], g[1:]):
            m0, m1 = (b + c) / 2, (e + f) / 2
            for q in ([(a, m0), (d, m1), (d, e), (a, b)], [(a, c), (d, f), (d, m1), (a, m0)]): vira(vid, [S3(*w, .016) for w in q], dn, [U(*w) for w in q], [nfrente(t_de(w[0]), w[1]) for w in q], m='VidroPintado')
        la = R['latao']; ax = lambda i, k: (la[0] + 20 + i * 24, la[1] + 14 + k * 26)
        for k in range(3):
            (c0, o0, k0), (c1, o1, k1) = aros[k], aros[k + 1]
            for i in ((0,) if meio else (0, -1)):   # montante reto entre os dois cantos
                P = [S3(c0[i][0], c0[i][1], o0), S3(c0[i][0], c0[i][2], o0), S3(c1[i][0], c1[i][2], o1), S3(c1[i][0], c1[i][1], o1)]; ym = (y0 + y1) / 2; fo = S3(aros[0][0][i][0], ym, 0) - S3(aros[3][0][i][0], ym, 0); nl = nfrente(t_de(c1[i][0]), ym); vira(p, P, nl + (0 if k else un(fo)) if k < 2 else -fo, [ax(0, k), ax(2, k), ax(2, k + 1), ax(0, k + 1)], cor=[k0, k0, k1, k1])
            for s in (1, 2):
                for i in range(len(c0) - 1):
                    P = [S3(c0[i][0], c0[i][s], o0), S3(c0[i + 1][0], c0[i + 1][s], o0), S3(c1[i + 1][0], c1[i + 1][s], o1), S3(c1[i][0], c1[i][s], o1)]; o_, i_ = aros[0][0], aros[3][0]; fo = sum(S3(o_[w][0], o_[w][s], 0) - S3(i_[w][0], i_[w][s], 0) for w in (i, i + 1)); w = c1[i]; nl = nfrente(t_de(w[0]), w[s]); vira(p, P, nl + (0 if k else un(fo)) if k < 2 else -fo, [ax(i, k), ax(i + 1, k), ax(i + 1, k + 1), ax(i, k + 1)], cor=[k0, k0, k1, k1])


# ------------------------------------------------------------------ truque, com origem no pino
def uvt(z, y): x0, y0, x1, y1 = R['truque']; e = (x1 - x0) / 3.3; return x0 + (z + 1.65) * e, y1 - y * e


def truque(nome, z, lod=False):
    p = Parte(nome, (0, 0, z)); fe = reg('ferro'); x0, y0, x1, y1 = R['roda']; cx, cy, rr = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2
    def placa(P, a, b, s, q=0.):
        """peça da lateral: contorno (z, y) convexo, de |x| = a até b"""
        P = np.array(P, float); c = P.mean(0); F = P if not q else c + (P - c) * (1 - q); vira(p, [(s * b, y, w) for w, y in F], (s, 0, 0), [uvt(w, y) for w, y in F]); n = len(P)
        for i in range(n):
            j = (i + 1) % n; m = (P[i] + P[j]) / 2 - c
            if q: vira(p, [(s * (b - .02), P[i][1], P[i][0]), (s * (b - .02), P[j][1], P[j][0]), (s * b, F[j][1], F[j][0]), (s * b, F[i][1], F[i][0])], (s * .3, m[1], m[0]), [uvt(*P[i]), uvt(*P[j]), uvt(*F[j]), uvt(*F[i])], cor=1.5)
            u = fe.uv([(0, 0), (.4, 0), (.4, .1), (0, .1)]) * N; vira(p, [(s * a, P[i][1], P[i][0]), (s * a, P[j][1], P[j][0]), (s * (b - (.02 if q else 0)), P[j][1], P[j][0]), (s * (b - (.02 if q else 0)), P[i][1], P[i][0])], (0, m[1], m[0]), u, cor=1.3 if m[1] > .05 else .8)
        if not lod: vira(p, [(s * a, y, w) for w, y in P], (-s, 0, 0), fe.uv(P) * N, cor=.7)
    n = 8 if lod else 16
    for s in (1, -1):
        if lod: placa([(-1.6, .20), (1.6, .20), (1.6, .74), (-1.6, .74)], .95, 1.2, s)
        else:
            placa([(-1.62, .56), (-1.05, .50), (1.05, .50), (1.62, .56), (1.62, .66), (1.45, .74), (-1.45, .74), (-1.62, .66)], 1.08, 1.17, s, .03)
            for w in (-ZE, ZE): placa([(w - .19, .22), (w + .19, .22), (w + .19, .63), (w - .19, .63)], .95, 1.24, s, .10); p.torno([(.115, 0), (.115, .05), (.115, .05), (.07, .07), (.0, .07)], (s * 1.24, .42, w), (s, 0, 0), fe, 8, [1.6, 1.9, 2.2, 1.9, 1.6])
            placa([(-.21, .17), (.21, .17), (.25, .60), (-.25, .60)], 1.0, 1.21, s, .08)
            for w in (-.62, -.38, .38, .62): p.torno([(.07, .16), (.095, .25), (.07, .34), (.095, .43), (.07, .52)], (s * 1.12, 0, w), (0, 1, 0), fe, 6, [1.1, 2.2, 1., 2.3, 1.])
            p.caixa((s * 1.12, .155, 0), (.12, .03, 1.44), fe, cor=1.4)
        for w in (-ZE, ZE):
            A = np.arange(n + 1) * 2 * pi / n; pt = lambda r, a, x: (s * x, RODA + r * sin(a), w + r * cos(a)); uv = lambda r, a: (cx + rr * r / RODA * cos(a) * .99, cy - rr * r / RODA * sin(a) * .99)
            for a, b in zip(A[:-1], A[1:]):
                vira(p, [pt(RODA, a, .72), pt(RODA, b, .72), pt(RODA, b, .87), pt(RODA, a, .87)], (0, sin((a + b) / 2), cos((a + b) / 2)), [(R['prata'][0] + 40 + 9 * k, R['prata'][1] + 60) for k in (0, 1, 1, 0)], [V(0, sin(k), cos(k)) for k in (a, b, b, a)], cor=.62)
                if lod: vira(p, [pt(0, 0, .87), pt(RODA, a, .87), pt(RODA, b, .87)], (s, 0, 0), [uv(0, 0), uv(RODA, a), uv(RODA, b)], cor=1.3); continue
                vira(p, [pt(RODA, a, .87), pt(RODA, b, .87), pt(.36, b, .87), pt(.36, a, .87)], (s, 0, 0), [uv(RODA, a), uv(RODA, b), uv(.36, b), uv(.36, a)], cor=1.5); vira(p, [pt(.36, a, .87), pt(.36, b, .87), pt(.12, b, .83), pt(.12, a, .83)], (s, 0, 0), [uv(.36, a), uv(.36, b), uv(.12, b), uv(.12, a)], cor=1.2)
                vira(p, [pt(0, 0, .72), pt(RODA, a, .72), pt(RODA, b, .72)], (-s, 0, 0), [uv(0, 0), uv(RODA, a), uv(RODA, b)], cor=.8)
    if not lod:
        for w in (-ZE, ZE): p.torno([(.075, -.72), (.075, .72)], (0, RODA, w), (1, 0, 0), fe, 8)
        p.caixa((0, .58, 0), (2.1, .24, .46), fe); p.caixa((0, .42, .85), (1.2, .20, .30), fe); p.caixa((0, .42, -.85), (1.2, .20, .30), fe)
    return p


def farol(p, L, c, eixo, r, lente, n=14, aro='latao'):
    """aro no corpo e lente à parte"""
    c = V(*c); e = un(V(*eixo)); p.torno([(r * 1.32, -.10), (r * 1.32, .015), (r * 1.32, .015), (r * 1.20, .05), (r * 1.02, .05), (r * 1.0, .012)], c, e, reg(aro), n, [.8, 1, 1.15, 1.15, 1.05, .6]); x = un(np.cross(V(0, 1, 0), e)); y = np.cross(e, x); A = np.arange(n) * 2 * pi / n; x0, y0, x1, y1 = R[lente]; cx, cy, q = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2 * .94
    for a, b in zip(A, np.roll(A, -1)):
        f = lambda k, s, h: c + e * h + (x * cos(k) + y * sin(k)) * s * r; vira(L, [f(0, 0, .055), f(a, 1.02, .016), f(b, 1.02, .016)], e, [(cx, cy), (cx + q * cos(a), cy - q * sin(a)), (cx + q * cos(b), cy - q * sin(b))], [e, un(e + .5 * (x * cos(a) + y * sin(a))), un(e + .5 * (x * cos(b) + y * sin(b)))], m='Farol')


def fundo(p, q, lod=False):
    """assoalho, caixas e engates"""
    fe, fim = reg('ferro'), FIM[q]; k = R['ferro']; uf = lambda x, z: (k[0] + 30 + (x + 1.5) * 90, k[1] + 30 + (z % 3) * 90)
    p.poli([(-1.36, .785, -fim), (1.36, .785, -fim), (1.36, .785, fim), (-1.36, .785, fim)], fe, cor=.7)
    if q == 'litorina':
        for s in (1, -1): T = TS if not lod else [0, .2, .35, .5]; T = [*T, *[1 - t for t in list(T)[-2::-1]]]; P = [ponto_frente(t, .78) * [1, 1, s] for t in T]; c = V(0, .78, s * Z0); [vira(p, [c, a, b], (0, -1, 0), [uf(0, 0), uf(1, 0), uf(1, 1)], cor=.7) for a, b in zip(P[:-1], P[1:])]
    M = [np.diag([1, 1, 1]), np.diag([-1, 1, -1])]; b = Parte('b'); mo, ta = cheio('motor'), reg('tanque', .9)
    b.caixa((.98, .50, 0), (.72, .56, 3.1), fe, '+x +y', cor=1.3); vira(b, [(1.34, .22, 1.55), (1.34, .22, -1.55), (1.34, .78, -1.55), (1.34, .78, 1.55)], (1, 0, 0), mo.uv([(0, 0), (3.1, 0), (3.1, .56), (0, .56)]) * N, cor=1.25)
    if not lod:
        b.torno([(.0, 0), (.20, .0), (.27, .07), (.27, .07), (.27, 2.13), (.27, 2.13), (.20, 2.2), (0, 2.2)], (1.0, .47, 1.95), (0, 0, 1), Selo('Pintura', *R['tanque'], N, giro=True), 12, [.8, 1, 1.2, 1.2, 1.2, 1.2, 1, .8])
        for z in (2.3, 3.8): b.caixa((1.0, .72, z), (.08, .16, .10), fe)
        b.caixa((.95, .55, -2.6), (.7, .46, 1.3), fe, '+y', cor=1.5); b.caixa((.95, .60, -4.0), (.55, .34, .8), fe, '+y', cor=1.35)
    else: b.caixa((1.0, .47, 3.05), (.5, .5, 2.2), fe, '+y', cor=1.3)
    for m in M: p.copia(b, m)
    ponta = 11. if q == 'litorina' else 10.
    for s in (1, -1):
        p.caixa((0, .56, s * (ponta - .62)), (.20, .20, .90), fe, cor=1.2)
        if not lod: p.caixa((0, .56, s * (ponta - .14)), (.36, .34, .28), fe, cor=1.6); p.caixa((.10, .56, s * (ponta - .02 - .10)), (.12, .46, .16), fe, cor=1.9)
    if not lod: p.viga((0, .66, -fim), (0, .66, fim), .5, .22, fe)


def porta_apoios(p, q):
    z, w = PORTA[q]; la, fe = reg('latao'), reg('ferro'); b = Parte('b')
    for k in (-1, 1):
        zz = z + k * (w / 2 + .09); b.viga((1.525, .98, zz), (1.525, 2.02, zz), .028, .028, la, cima=(0, 0, 1), cor=1.1)
        for y in (1.0, 2.0): b.viga((1.48, y, zz), (1.53, y, zz), .03, .03, la)
    for y, x, l in ((.50, 1.30, .30), (.24, 1.36, .26)) if q == 'carro_serra' else ((.46, 1.30, .28),): b.caixa((x, y, z), (l, .035, w * .86), fe, cor=1.9)
    for k in (-1, 1): b.viga((1.24, .80, z + k * w * .43), (1.32, .22 if q == 'carro_serra' else .44, z + k * w * .43), .03, .16, fe, cima=(1, 0, 0), cor=1.4)
    espelha(p, b)


def monta(k):
    lod = k.endswith('_lod'); q = k.replace('_lod', ''); tex = open(f'{A_}/tex/{q}{"_512" if lod else ""}.jpg', 'rb').read()
    mats = {'Pintura': dict(tex=tex, rough=.46), 'VidroPintado': dict(tex=tex, rough=.10), 'Farol': dict(tex=tex, rough=.2, emissivo=[.45, .45, .45])}; zt = ZT if q == 'litorina' else 6.75
    pr, fe, la = reg('prata'), reg('ferro'), reg('latao'); al = dict(alcance=.9, forca=.6, chao=-.25)
    if lod:
        p = Parte('SM_' + q.title().replace('_', '') + '_Lod'); b = Parte('b'); I = [0, 2, 5, 7, 9, 11]; f = FIM[q]
        for i, j in zip(I[:-1], I[1:]): (x0, y0), (x1, y1) = SEC[i], SEC[j]; g = lambda y, z: y if q == 'litorina' or z < f - .1 or y <= 3.1 else 3.1 + (y - 3.1) * .74; [vira(b, [(x0, g(y0, a), a), (x0, g(y0, c), c), (x1, g(y1, c), c), (x1, g(y1, a), a)], (x0 + .1, y1 - y0 if y0 > 2.8 else 0, 0), [lado(a, PER[i]), lado(c, PER[i]), lado(c, PER[j]), lado(a, PER[j])], [nsec(y0), nsec(y0), nsec(y1), nsec(y1)]) for a, c in ((0, f - .35), (f - .35, f))]
        if q == 'litorina': nariz(b, None, True)
        espelha(p, b); fundo(p, q, True)
        if q == 'carro_serra': [cabeceira(p, s, True) for s in (1, -1)]
        for z in (zt, -zt): t = truque('t', 0, True); p.copia(t, None, (0, 0, z))
        teto(p, q, True); return [p], al, mats, True
    p, v, L = Parte('SM_Carroceria'), Parte('SM_Vidros'), Parte('SM_Farois'); vq = Parte('v'); b = lateral(q, vq)
    if q == 'litorina': nariz(b, vq)
    espelha(p, b); espelha(v, vq); fundo(p, q); porta_apoios(p, q); teto(p, q)
    for s in (1, -1):
        if q == 'litorina':
            y = 1.80; farol(p, L, (0, y, s * (Z0 + ext(y) + .045)), (0, 0, s), .215, 'lente', 16)
            for d in (1, -1): t = t_de(AMAX - 1.02); c, n = ponto_frente(t, 1.17), nfrente(t, 1.17); farol(p, L, (c + n * .02) * [d, 1, s], n * [d, 1, s], .095, 'branca', 10)
        else:
            cabeceira(p, s)
            for d in (1, -1): farol(p, L, (d * 1.20, 1.28, s * 9.57), (0, 0, s), .062, 'vermelha', 10); farol(p, L, (d * 1.24, 2.86, s * 9.57), (0, 0, s), .05, 'branca', 8)
    return [p, v, truque('SM_Truque_1', zt), truque('SM_Truque_2', -zt), L], al, mats, True


def teto(p, q, lod=False):
    pr, la, fe = reg('prata'), reg('latao'), reg('ferro')
    if q == 'litorina':
        for z in (-3.6, 3.6): p.prisma([(-.46, -z - .62), (.46, -z - .62), (.46, -z + .62), (-.46, -z + .62)], (0, 3.56, 0), (1, 0, 0), (0, 0, -1), 0, .24, pr, 0 if lod else .05, 1.04)
        if not lod:
            p.torno([(.15, 0), (.15, .06), (.15, .06), (.10, .08), (.10, .19), (.10, .19), (.15, .20), (.12, .26), (.0, .26)], (.45, 3.63, -1.5), (0, 1, 0), fe, 10, [1.6, 1.9, 2, 1.6, 1.5, 1.4, 2.1, 1.9, 1.7])
            for s in (1, -1): p.torno([(.02, 0), (.03, .16), (.09, .30), (.09, .30), (.02, .26)], (s * .26, 3.80, s * 8.0), (0, 0, s), la, 8, [1, 1, 1.1, .5, .3]); p.caixa((s * .26, 3.73, s * 8.08), (.05, .12, .10), fe)
    else:
        for z in (-6., 0., 6.): p.torno([(.17, 0), (.17, .08), (.17, .08), (.24, .10), (.24, .17), (.24, .17), (.11, .23), (.0, .24)] if not lod else [(.22, 0), (.22, .18), (.22, .18), (0, .22)], (0, 3.66, z), (0, 1, 0), pr, 12 if not lod else 6, [.8, .9, .7, 1, 1.05, 1.1, 1.1, 1.] if not lod else [1, 1, 1, 1])
        if not lod:
            for s in (1, -1): p.viga((s * 1.0, 3.47, -8.6), (s * 1.0, 3.47, 8.6), .05, .05, pr, cor=.8)


def cabeceira(p, s, lod=False):
    """parede da ponta e sanfona do carro"""
    x0, y0, x1, y1 = TOPO; e = (x1 - x0) / 3.1; uv = lambda x, y: (x0 + (s * x + 1.55) * e, y0 + (3.75 - y) * e); f = lambda y: y if y <= 3.1 else 3.1 + (y - 3.1) * .74; z = s * 9.55; I = [0, 2, 5, 7, 9, 11] if lod else range(len(SEC))
    for i, j in zip(list(I)[:-1], list(I)[1:]): (a, c), (b, d) = SEC[i], SEC[j]; q = [(-a, f(c)), (a, f(c)), (b, f(d)), (-b, f(d))]; q = q[:3] if b == 0 else q; vira(p, [(x, y, z) for x, y in q], (0, 0, s), [uv(x, y) for x, y in q])
    bo = R['borracha']; C = lambda w, h: [(w, .84), (w, 2.72 + h), (w - .14, 2.88 + h), (-w + .14, 2.88 + h), (-w, 2.72 + h), (-w, .84)]; an = [(9.55, .50, 0), (10., .52, 0)] if lod else [(9.55, .50, 0), (9.62, .57, .06), (9.69, .48, -.02), (9.76, .57, .06), (9.83, .48, -.02), (9.90, .57, .06), (9.97, .50, 0), (10., .50, 0)]; sh = [1.4 if k[1] > .53 else .55 for k in an]; u = lambda k, i: (bo[0] + 30 + i * 40, bo[1] + 40 + k * 20)
    for k in range(len(an) - 1):
        (za, wa, ha), (zb, wb, hb) = an[k], an[k + 1]; A, B = C(wa, ha), C(wb, hb)
        for i in range(6): j = (i + 1) % 6; m = (V(*A[i]) + V(*A[j])) / 2 - V(0, 1.85); vira(p, [(*A[i], s * za), (*A[j], s * za), (*B[j], s * zb), (*B[i], s * zb)], (*m, 0), [u(k, i), u(k, i + 1), u(k + 1, i + 1), u(k + 1, i)], cor=[sh[k], sh[k], sh[k + 1], sh[k + 1]])
    F = C(an[-1][1], 0); vira(p, [(*q, s * 10.) for q in F], (0, 0, s), [(bo[0] + 10 + (x + .55) / 1.1 * (bo[2] - bo[0] - 20), bo[3] - 10 - (y - .84) / 2.1 * (bo[3] - bo[1] - 20)) for x, y in F], cor=1.6)
