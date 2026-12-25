"""Modela os objetos do campo de tiro por código, com texturas geradas no Muse.
Uso, na pasta do jogo: python models/fontes/campo/modelos.py models/fontes/campo/tex models [nomes...]
Medidas em metros, origem no centro da base, frente em -Z. Uma malha e um material por objeto:
as texturas usadas são reunidas em um atlas."""
import sys, os, json, struct, io, glob
import numpy as np
from PIL import Image

TEX, OUT, SO = sys.argv[1], sys.argv[2], sys.argv[3:]
LADO = 512  # de cada textura no atlas
rng = np.random.default_rng(5)
PI = np.pi
# escurece e corrige as texturas, claras demais para a luz do jogo
TOM = {'vermelha': (.62, .50, .48), 'azul': (.42, .55, .80), 'melancia': (.62, .72, .60), 'estopa': (.62, .54, .44), 'barro': (.74, .62, .56), 'oliva': (.62, .64, .60),
       'esmalte': (.84, .87, .93), 'tijolo': (.80, .78, .78), 'tabuas': (.92, .92, .92), 'zinco': (.86, .85, .80), 'pneu': (.75, .75, .75)}
# miolo de seis tijolos dentro da textura: canto e tamanho, de 0 a 1
TIJOLOS = [((x * 2.56 - 287) / 962, (y * 1.7067 - 31) / 962, .285, .085) for x, y in ((247, 71), (369, 206), (186, 139), (308, 274), (247, 342), (369, 478))]


class Obj:
    """Triângulos soltos com UV de 0 a 1 dentro da textura `tex`; as normais saem depois."""
    def __init__(s): s.v, s.uv, s.tex, s.smooth = [], [], [], []

    def tris(s, v, uv, tex, smooth=45):
        v = np.asarray(v, float).reshape(-1, 3, 3); uv = np.asarray(uv, float).reshape(-1, 3, 2)
        s.v.append(v); s.uv.append(uv); s.tex += [tex] * len(v); s.smooth += [smooth] * len(v)

    def grade(s, P, UV, tex, smooth=45, fora=None):
        """P[i][j] pontos em grade; `fora` diz para que lado as faces olham."""
        P, UV = np.asarray(P, float), np.asarray(UV, float); a, b = P.shape[:2]; V, T = [], []
        for i in range(a - 1):
            for j in range(b - 1):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                for t in ((0, 1, 2), (0, 2, 3)):
                    V.append([P[q[k]] for k in t]); T.append([UV[q[k]] for k in t])
        V, T = np.array(V), np.array(T); ok = np.linalg.norm(np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]), axis=1) > 1e-10
        V, T = V[ok], T[ok]
        if fora is not None:
            n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); d = fora(V.mean(1)); f = np.einsum('ij,ij->i', n, d) < 0
            V[f] = V[f][:, ::-1]; T[f] = T[f][:, ::-1]
        s.tris(V, T, tex, smooth)

    def torno(s, perfil, tex, seg=32, voltas=1.0, alto=None, centro=(0, 0, 0), sx=1.0, sz=1.0, amassa=0.0, smooth=40, M=None, dentro=False):
        """Gira o perfil [(raio, altura)] em volta de Y."""
        p = np.array(perfil, float); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; d /= d[-1]; alto = alto or 1.0
        P, U = [], []; fase = rng.random(4) * 6
        for (r, y), k in zip(p, d):
            lin, lu = [], []
            for j in range(seg + 1):
                a = 2 * PI * (j % seg) / seg
                rr = r * (1 + amassa * (np.sin(3 * a + fase[0] + y * 5) * np.sin(y * 9 + fase[1]) + .6 * np.sin(5 * a + fase[2]) * np.sin(y * 14 + fase[3]))) if r > 0 else 0
                lin.append([np.cos(a) * rr * sx, y, np.sin(a) * rr * sz]); lu.append([voltas * j / seg, (1 - k) * alto])
            P.append(lin); U.append(lu)
        P = np.array(P)
        V0 = len(s.v); s.grade(P, U, tex, smooth); V = s.v[V0]
        n = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0])
        # o lado de fora é o da direita de quem percorre o perfil: normal (dy, -dr) girada
        alvo = []
        for a, (dr, dy) in enumerate(np.diff(p, axis=0)):
            for j in range(seg):
                f = (j + .5) / seg * 2 * PI; q = [P[a, j], P[a + 1, j], P[a + 1, j + 1], P[a, j + 1]]
                for A, B, C in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                    if np.linalg.norm(np.cross(B - A, C - A)) > 1e-10: alvo.append([np.cos(f) * dy, -dr, np.sin(f) * dy])  # grade() descarta os degenerados
        alvo = np.array(alvo) * (-1 if dentro else 1)
        vira = np.einsum('ij,ij->i', n, alvo) < 0
        V[vira] = V[vira][:, ::-1]; T = s.uv[V0]; T[vira] = T[vira][:, ::-1]
        if M is not None: V[:] = V @ np.asarray(M).T
        V += np.array(centro)

    def caixa(s, tam, pos, tex, uv=None, chanfro=0.0, giro=(0, 0, 0), smooth=30, escala=1.0):
        """Caixa com quinas chanfradas; cada face recebe um recorte da textura."""
        x, y, z = np.array(tam) / 2; c = min(chanfro, x * .49, y * .49, z * .49); R = rot(*giro)
        for ax in range(3):
            for sg in (-1, 1):
                u, w = [(2, 1), (0, 2), (0, 1)][ax]; h = [x, y, z]
                hu, hw = h[u] - c, h[w] - c; F = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = np.zeros(3); q[ax] = sg * h[ax]; q[u] = a * hu; q[w] = b * hw; F.append(q)
                lu, lw = min(1, 2 * hu * escala), min(1, 2 * hw * escala)
                ou, ow = (rng.random() * (1 - lu), rng.random() * (1 - lw)) if uv is None else (uv[0], uv[1])
                if uv is not None: lu, lw = uv[2], uv[3]
                t = [(ou, ow + lw), (ou + lu, ow + lw), (ou + lu, ow), (ou, ow)]
                if sg < 0: t = [t[1], t[0], t[3], t[2]]
                s._face(F, t, tex, np.eye(3)[ax] * sg, R, pos, smooth)
        if c > 0:
            for ax in range(3):  # arestas
                u, w = [(1, 2), (0, 2), (0, 1)][ax]; h = np.array([x, y, z])
                for a in (-1, 1):
                    for b in (-1, 1):
                        F = []
                        for e, (du, dw) in ((-1, (0, 1)), (1, (0, 1)), (1, (1, 0)), (-1, (1, 0))):
                            q = np.zeros(3); q[ax] = e * (h[ax] - c); q[u] = a * (h[u] - c * du); q[w] = b * (h[w] - c * dw); F.append(q)
                        n = np.zeros(3); n[u] = a; n[w] = b; k = rng.random() * .8
                        s._face(F, [(k, .1), (k, .9), (k + .02, .9), (k + .02, .1)], tex, n, R, pos, smooth)
            for a in (-1, 1):
                for b in (-1, 1):
                    for d in (-1, 1):
                        q = np.array([[a * x, b * (y - c), d * (z - c)], [a * (x - c), b * y, d * (z - c)], [a * (x - c), b * (y - c), d * z]])
                        n = np.array([a, b, d]); t = np.array([[.5, .5], [.51, .5], [.5, .51]])
                        if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), n) < 0: q = q[::-1]
                        s.tris(q @ R.T + pos, t, tex, smooth)

    def _face(s, F, t, tex, n, R, pos, smooth):
        F = np.array(F); t = np.array(t)
        if np.dot(np.cross(F[1] - F[0], F[2] - F[0]), n) < 0: F, t = F[::-1], t[::-1]
        F = F @ R.T + np.array(pos); s.tris([F[[0, 1, 2]], F[[0, 2, 3]]], [t[[0, 1, 2]], t[[0, 2, 3]]], tex, smooth)

    def cano(s, pts, r, tex, seg=8, smooth=60):
        """Tubo ao longo de pontos, fechado nas pontas."""
        pts = np.array(pts, float); P, U = [], []; up = np.array([.13, .97, .21])
        for i, p in enumerate(pts):
            d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d /= np.linalg.norm(d); a = np.cross(d, up); a /= np.linalg.norm(a); b = np.cross(d, a)
            P.append([p + r * (np.cos(2 * PI * (j % seg) / seg) * a + np.sin(2 * PI * (j % seg) / seg) * b) for j in range(seg + 1)]); U.append([[.3 + .2 * j / seg, i / len(pts)] for j in range(seg + 1)])
        P = np.array(P); eixo = P[:, :-1].mean(1)
        def fora(c): return c - eixo[np.argmin(((c[:, None] - eixo[None]) ** 2).sum(-1), axis=1)]
        s.grade(P, U, tex, smooth, fora)
        for e, o in ((0, 1), (-1, -2)):
            n = pts[e] - pts[o]
            for j in range(seg):
                q = np.array([pts[e], P[e, j], P[e, j + 1]])
                if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), n) < 0: q = q[::-1]
                s.tris(q, [[.4, .5], [.41, .5], [.4, .51]], tex, 20)

    def bola(s, raio, centro, tex, seg=20, an=12, exp=2.0, uv=(0, 0, 1, 1), giro=(0, 0, 0)):
        """Elipsoide; `exp` maior que 2 deixa mais quadrado (almofada, saco)."""
        R = rot(*giro); P, U = [], []; f = lambda t: np.sign(t) * abs(t) ** (2 / exp)
        for i in range(an + 1):
            b = -PI / 2 + PI * i / an
            P.append([R @ np.array([raio[0] * f(np.cos(b)) * f(np.cos(2 * PI * (j % seg) / seg)), raio[1] * f(np.sin(b)), raio[2] * f(np.cos(b)) * f(np.sin(2 * PI * (j % seg) / seg))]) + centro for j in range(seg + 1)])
            U.append([[uv[0] + uv[2] * j / seg, uv[1] + uv[3] * (1 - i / an)] for j in range(seg + 1)])
        c0 = np.array(centro); s.grade(P, U, tex, 80, lambda c: c - c0)


def rot(x, y, z):
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])


# --- objetos ---------------------------------------------------------------------------

def garrafa(o):
    # o vidro ganha transparência no jogo
    p = [(0, .012), (.024, .010), (.034, 0), (.0375, .004), (.0385, .02), (.0385, .19), (.036, .207), (.026, .228), (.0165, .245), (.0148, .262), (.0145, .292), (.0168, .294), (.0168, .305), (.0145, .308), (.010, .308), (.0095, .27)]
    o.torno(p, '#2a4a22', 20)

def melancia(o):
    o.bola((.155, .145, .155), (0, .145, 0), 'melancia', 32, 16, uv=(0, 0, 2, 1))
    o.cano([(0, .286, 0), (.006, .305, .004), (.022, .318, .008), (.036, .316, .006)], .0055, '#6b5a34', 6)

def barril(o):
    p = [(0, .02), (.265, .02), (.272, 0), (.290, 0), (.293, .012), (.284, .025), (.284, .275), (.297, .290), (.297, .302), (.284, .317), (.284, .572), (.297, .587), (.297, .599), (.284, .614), (.284, .862), (.293, .875), (.290, .888), (.274, .888), (.268, .868), (0, .868)]
    o.torno(p, 'vermelha', 36, voltas=1.0, amassa=.008)
    o.torno([(0, .884), (.026, .884), (.030, .866)][::-1], '#4a4038', 14, centro=(.17, 0, .06))
    o.torno([(0, .879), (.014, .879), (.017, .866)][::-1], '#4a4038', 12, centro=(-.19, 0, -.05))

def tijolos(o):
    L, H, W, g = .235, .066, .40, .012; n = 5
    for f in range(12):
        x0 = -.675 + (0 if f % 2 == 0 else -(L + g) / 2); y = f * (H + g) + H / 2
        for i in range(n + 2):
            a, b = max(-.675, x0 + i * (L + g)), min(.675, x0 + i * (L + g) + L)
            if b - a < .05: continue
            for z in (-1, 1):
                k = rng.uniform(-.004, .004, 2); t = TIJOLOS[rng.integers(6)]
                o.caixa((b - a, H, W / 2 - g / 2), ((a + b) / 2, y, z * (W / 4 + g / 4) + k[0]), 'tijolo_face', uv=t, chanfro=.004, giro=(0, k[1], 0))
    o.caixa((1.325, 12 * (H + g) - .014, W - .022), (0, (12 * (H + g) - .014) / 2, 0), '#8d8780')

def manequim(o):
    cor = []
    for y, a, b in [(.80, .03, .03), (.80, .135, .095), (.86, .158, .112), (1.0, .165, .118), (1.14, .182, .126), (1.27, .200, .122), (1.35, .190, .108), (1.41, .125, .088), (1.445, .062, .060), (1.47, .056, .056)]:
        cor.append((a, b, y))
    P, U = [], []
    for i, (a, b, y) in enumerate(cor):
        P.append([[a * np.cos(t), y, b * np.sin(t)] for t in np.linspace(0, 2 * PI, 27) % (2 * PI)]); U.append([[j / 26, 1 - i / (len(cor) - 1)] for j in range(27)])
    o.grade(P, U, 'estopa', 80, lambda c: c * [1, 0, 1] + [0, 0, 0] + np.c_[c[:, 0] * 0, (c[:, 1] - 1.1) * .3, c[:, 0] * 0])
    o.bola((.108, .132, .118), (0, 1.575, 0), 'estopa', 22, 14, uv=(.1, .1, .7, .7))
    for sx in (-1, 1): o.bola((.105, .115, .098), (sx * .185, 1.275, 0), 'estopa', 18, 12, uv=(.2, .3, .5, .5))
    o.caixa((.075, .84, .075), (0, .43, 0), 'tabuas', chanfro=.006, escala=.9)
    o.caixa((.52, .07, .075), (0, .035, 0), 'tabuas', chanfro=.006, escala=.9)
    o.caixa((.075, .07, .52), (0, .036, 0), 'tabuas', chanfro=.006, escala=.9)
    for y in (1.02, 1.30): o.cano([(.195 * np.cos(t) * (1 if y > 1.1 else .87), y, .128 * np.sin(t) * (1 if y > 1.1 else .95)) for t in np.linspace(0, 2 * PI, 25)], .004, '#5a4a30', 5)

def vaso(o):
    p = [(.05, .0), (.128, 0), (.134, .012), (.152, .12), (.175, .24), (.188, .325), (.206, .328), (.210, .345), (.210, .385), (.203, .398), (.188, .398), (.181, .385), (.176, .33), (.160, .22), (.138, .10), (.118, .035), (0, .03)]
    o.torno(p, 'barro', 32)

def botijao(o):
    o.torno([(.110, .0), (.135, 0), (.138, .012), (.138, .05), (.128, .055), (.118, .05)], 'azul', 30, alto=.1)
    o.torno([(0, .035), (.10, .04), (.155, .075), (.178, .13), (.18, .20), (.1825, .245), (.18, .25), (.18, .32), (.172, .375), (.14, .415), (.08, .438), (0, .443)], 'azul', 32)
    for a0, a1 in ((.35, 2.79), (3.49, 5.93)):  # gola de proteção em duas metades
        P, U = [], []
        for y, r in ((.405, .118), (.56, .128), (.575, .125), (.56, .121), (.405, .111)):
            P.append([[r * np.cos(t), y, r * np.sin(t)] for t in np.linspace(a0, a1, 15)]); U.append([[j / 15 * .4, (.58 - y) * 2] for j in range(15)])
        P = np.array(P); o.grade(P[:3], U[:3], 'azul', 60, lambda c: c * [1, 0, 1]); o.grade(P[2:], U[2:], 'azul', 60, lambda c: -c * [1, 0, 1])
    o.torno([(0, .505), (.02, .505), (.022, .50), (.022, .465), (.032, .46), (.032, .435)][::-1], '#a5823c', 14)
    o.torno([(0, .535), (.03, .535), (.033, .53), (.033, .515), (.012, .51), (.012, .5)][::-1], '#8d7038', 14)
    o.cano([(0, .483, 0), (.055, .483, 0)], .011, '#a5823c', 10)

def pneus(o):
    for i in range(3):
        c = (rng.uniform(-.018, .018), i * .272, rng.uniform(-.018, .018))
        lado = [(.262, .035), (.300, .012), (.38, .0), (.445, .012), (.478, .035)]
        banda = [(.478, .035), (.492, .06), (.492, .215), (.478, .24)]
        topo = [(.478, .24), (.445, .263), (.38, .275), (.300, .263), (.262, .24)]
        o.torno(lado, '#26241f', 40, centro=c); o.torno(topo, '#2a2823', 40, centro=c)
        o.torno([(.262, .24), (.250, .2), (.250, .075), (.262, .035)], '#171614', 40, centro=c)
        o.torno(banda, 'pneu', 40, voltas=1.0, centro=c, smooth=20)
        for k in range(30):  # cravos saltados
            a = 2 * PI * k / 30
            for y, d in ((.09, 0), (.185, PI / 30)):
                o.caixa((.02, .07, .062), (c[0] + np.cos(a + d) * .494, c[1] + y, c[2] + np.sin(a + d) * .494), '#211f1b', giro=(0, -a - d, 0), chanfro=.004)

def geladeira(o):
    o.caixa((.66, 1.42, .56), (0, .77, .04), 'esmalte', uv=(.02, .02, .96, .96), chanfro=.045, smooth=70)
    o.caixa((.65, 1.38, .075), (0, .775, -.285), 'esmalte', uv=(.02, .02, .96, .96), chanfro=.03, smooth=70)
    o.caixa((.63, 1.36, .02), (0, .775, -.243), '#2b2a27')
    o.caixa((.58, .07, .50), (0, .045, .04), '#33312d')
    o.cano([(-.245, .82, -.325), (-.245, .83, -.365), (-.245, .90, -.375), (-.245, 1.10, -.375), (-.245, 1.17, -.365), (-.245, 1.18, -.325)], .012, '#a9aaa6', 10)
    for y in (.14, 1.40): o.caixa((.03, .07, .05), (.325, y, -.262), '#8d8d88', chanfro=.005)

def bancada(o):
    for i in range(5): o.caixa((1.5, .045, .142), (0, .7575 + rng.uniform(-.002, .002), -.30 + i * .15), 'tabuas', uv=(.0, [.02, .22, .42, .62, .80][i], 1, .15), chanfro=.005)
    for sx in (-1, 1):
        for sz in (-1, 1): o.caixa((.09, .735, .09), (sx * .65, .3675, sz * .29), 'tabuas', chanfro=.006, escala=.9)
        o.caixa((.06, .09, .50), (sx * .65, .20, 0), 'tabuas', chanfro=.005, escala=.9); o.caixa((.05, .09, .60), (sx * .65, .69, 0), 'tabuas', chanfro=.005, escala=.9)
    o.bola((.20, .055, .12), (-.38, .83, -.02), '#4a5134', 24, 12, exp=3.2, giro=(0, .25, 0))  # almofada de apoio
    for sz in (-1, 1): o.caixa((1.22, .09, .045), (0, .69, sz * .30), 'tabuas', chanfro=.005, escala=.8)
    o.caixa((1.22, .08, .05), (0, .20, 0), 'tabuas', chanfro=.005, escala=.8)

def lata(o):
    o.torno([(0, .008), (.098, .008), (.102, 0), (.106, .004), (.108, .03), (.121, .235), (.127, .238), (.129, .246), (.127, .254), (.118, .254), (.116, .247), (0, .247)], 'zinco', 30, voltas=1.0, amassa=.012)
    o.cano([(.122 * np.cos(t), .20 - .13 * np.sin(t), -.03 - .115 * np.sin(t)) for t in np.linspace(0, PI, 17)], .0028, '#55544f', 6)
    for sx in (-1, 1): o.caixa((.012, .028, .028), (sx * .121, .20, -.02), '#77766f', chanfro=.004)

def roda(o, c, gira=0.0):
    M = rot(0, gira, PI / 2)
    w = .21
    o.torno([(.215, -w / 2), (.30, -w / 2 - .004), (.355, -w / 2 + .012)], '#211f1c', 28, centro=c, M=M)
    o.torno([(.355, -w / 2 + .012), (.378, -w / 2 + .035), (.378, w / 2 - .035), (.355, w / 2 - .012)], 'pneu', 28, centro=c, M=M, smooth=20)
    o.torno([(.355, w / 2 - .012), (.30, w / 2 + .004), (.215, w / 2)], '#211f1c', 28, centro=c, M=M)
    for sg in (-1, 1):
        p = [(.215, sg * w / 2), (.205, sg * .07), (.12, sg * .055), (.07, sg * .09), (0, sg * .095)]
        o.torno(p if sg > 0 else p[::-1], 'oliva', 24, centro=c, M=M, alto=.4)

def jipe(o):
    T = 'oliva'; cx = lambda t, p, **k: o.caixa(t, p, T, chanfro=k.pop('c', .015), smooth=40, escala=.45, **k)
    for x in (-.74, .74):
        for z in (-1.28, 1.30): roda(o, (x, .378, z), 0)
    o.caixa((.09, .12, 3.5), (-.36, .52, 0), '#24231f'); o.caixa((.09, .12, 3.5), (.36, .52, 0), '#24231f')
    for z in (-1.28, 1.30): o.cano([(-.66, .40, z), (.66, .40, z)], .045, '#24231f', 8)
    cx((1.10, .36, 1.05), (0, .82, -1.27), c=.05); cx((1.06, .05, 1.0), (0, 1.015, -1.27), c=.02, giro=(-.03, 0, 0))   # capô
    cx((1.18, .42, .05), (0, .80, -1.82), c=.012)                                                        # grade
    for i in range(7): o.caixa((.045, .27, .012), (-.24 + i * .08, .82, -1.848), '#15140f')
    for sx in (-1, 1):
        o.torno([(0, .0), (.078, .0), (.088, .012), (.088, .03)][::-1], '#c9c6b4', 18, centro=(sx * .46, .86, -1.86), M=rot(-PI / 2, 0, 0)); o.torno([(.088, .03), (.10, .02), (.10, 0)], T, 18, centro=(sx * .46, .86, -1.85), M=rot(-PI / 2, 0, 0), alto=.1)
        cx((.34, .04, .98), (sx * .72, .86, -1.28)); cx((.34, .20, .04), (sx * .72, .77, -1.77), giro=(.35, 0, 0)); cx((.34, .22, .04), (sx * .72, .76, -.79), giro=(-.45, 0, 0))  # para-lamas
        cx((.05, .34, .80), (sx * .80, .72, -.36), c=.01); cx((.05, .56, .30), (sx * .80, .83, -.72), c=.01)      # laterais baixas da porta
        cx((.05, .50, 1.86), (sx * .84, .97, 1.02), c=.01); cx((.09, .04, 1.90), (sx * .84, 1.23, 1.02), c=.008)   # caçamba
        o.cano([(sx * .84, .42, -.72), (sx * .88, .36, -.60), (sx * .88, .36, .02), (sx * .84, .42, .12)], .022, '#2a2924', 8)
    cx((1.62, .05, .92), (0, .57, -.36), c=.008); cx((1.66, .05, 1.86), (0, .74, 1.02), c=.008); cx((1.66, .50, .05), (0, .97, .10), c=.01); cx((1.66, .50, .05), (0, .97, 1.94), c=.01)
    cx((1.56, .40, .05), (0, .88, -.76), c=.01); o.caixa((1.50, .16, .10), (0, 1.0, -.70), '#2c2c25', chanfro=.02)
    for i in range(5): cx((.05, .44, .02), (-.66 + i * .33, .97, 1.975), c=.004)
    for sx in (-1, 1):  # bancos
        o.caixa((.46, .12, .46), (sx * .38, .80, -.28), '#33332a', chanfro=.03, smooth=60); o.caixa((.46, .48, .11), (sx * .38, 1.05, -.02), '#33332a', chanfro=.03, giro=(.16, 0, 0), smooth=60); cx((.40, .16, .40), (sx * .38, .66, -.28))
    W = [(-.74, 1.08, -.74), (-.72, 1.50, -.60), (.72, 1.50, -.60), (.74, 1.08, -.74)]
    for a, b in ((0, 1), (1, 2), (2, 3)): o.cano([W[a], W[b]], .022, T, 8)
    o.cano([(0, 1.08, -.74), (0, 1.50, -.60)], .014, T, 8)
    o.cano([(-.38 + .17 * np.cos(t), 1.17 + .15 * np.sin(t), -.50 + .07 * np.sin(t)) for t in np.linspace(0, 2 * PI, 21)], .013, '#191815', 7); o.cano([(-.38, 1.17, -.50), (-.38, 1.0, -.70)], .014, '#191815', 7); o.cano([(-.54, 1.17, -.50), (-.22, 1.17, -.50)], .009, '#191815', 6)
    o.caixa((1.66, .13, .08), (0, .56, -1.99), T, chanfro=.02); o.caixa((1.5, .10, .06), (0, .55, 2.02), T, chanfro=.015)
    for sx in (-1, 1): o.caixa((.06, .10, .22), (sx * .36, .55, -1.88), '#24231f'); o.caixa((.10, .07, .03), (sx * .72, .86, 1.985), '#7c1d14', chanfro=.006)


# --- gravação --------------------------------------------------------------------------

def cor(tex):
    if tex[0] == '#':
        c = np.array([int(tex[i:i + 2], 16) for i in (1, 3, 5)], float); n = np.asarray(Image.fromarray((rng.random((16, 16)) * 255).astype('uint8')).resize((64, 64), Image.BICUBIC), float) / 255
        return Image.fromarray((c * (.86 + .28 * n[..., None])).clip(0, 255).astype('uint8'))
    im = Image.open(glob.glob(os.path.join(TEX, tex.replace('_face', '') + '.*'))[0]).convert('RGB'); w, h = im.size; l = int(min(w, h) * .94)
    im = im.crop(((w - l) // 2, (h - l) // 2, (w + l) // 2, (h + l) // 2)).resize((LADO, LADO), Image.LANCZOS)
    im = Image.fromarray((np.asarray(im, float) * TOM[tex.replace('_face', '')]).clip(0, 255).astype('uint8'))
    if tex in ('melancia', 'vermelha', 'azul', 'barro', 'zinco', 'estopa', 'pneu'):  # dá a volta no objeto: emenda as pontas
        a = np.asarray(im, float); n = LADO // 10; k = np.linspace(0, 1, n)[None, :, None]; m = a.copy(); m[:, -n:] = a[:, -n:] * (1 - k) + a[:, :n][:, ::-1] * k; im = Image.fromarray(m.astype('uint8'))
    return im


def gravar(nome, o):
    V = np.concatenate(o.v); T = np.concatenate(o.uv); tex = np.array(o.tex); lim = np.array(o.smooth)
    # atlas: texturas grandes em cima, cores lisas em uma faixa embaixo
    ts = list(dict.fromkeys(o.tex)); G = [t for t in ts if t[0] != '#']; C = [t for t in ts if t[0] == '#']
    col = max(1, int(np.ceil(np.sqrt(len(G))))); lin = int(np.ceil(len(G) / col)); L = max(col, 1) * LADO; A = lin * LADO + (64 if C else 0); L = max(L, 64 * len(C)); at = Image.new('RGB', (L, A)); reg = {}
    for i, t in enumerate(G): x, y = i % col * LADO, i // col * LADO; at.paste(cor(t), (x, y)); reg[t] = (x, y, LADO)
    for i, t in enumerate(C): at.paste(cor(t), (i * 64, lin * LADO)); reg[t] = (i * 64, lin * LADO, 64)
    for t in ts:
        x, y, l = reg[t]; m = tex == t; q = T[m]; q = q - np.floor(q.min(1, keepdims=True) + 1e-6); q = np.clip(q, 0, 1); b = 1.5 / l
        T[m] = np.stack([(x + (b + q[..., 0] * (1 - 2 * b)) * l) / L, (y + (b + q[..., 1] * (1 - 2 * b)) * l) / A], -1)
    fn = np.cross(V[:, 1] - V[:, 0], V[:, 2] - V[:, 0]); ar = np.linalg.norm(fn, axis=1); ok = ar > 1e-11; V, T, fn, lim, ar = V[ok], T[ok], fn[ok], lim[ok], ar[ok]
    fu = fn / ar[:, None]; _, w = np.unique(np.round(V.reshape(-1, 3), 4), axis=0, return_inverse=True); w = w.ravel(); face = np.repeat(np.arange(len(V)), 3); od = np.argsort(w, kind='stable'); N = np.zeros((len(V) * 3, 3))
    for g in np.split(od, np.flatnonzero(np.diff(w[od])) + 1):
        f = face[g]; m = (fu[f] @ fu[f].T) > np.cos(np.radians(np.minimum(lim[f][:, None], lim[f][None]))); N[g] = m @ fn[f]
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    P = np.hstack([V.reshape(-1, 3), N, T.reshape(-1, 2)]).astype('<f4'); U, inv = np.unique(np.round(P, 5), axis=0, return_inverse=True); ix = inv.ravel().astype('<u4')
    b = io.BytesIO(); at.save(b, 'JPEG', quality=90); jb = b.getvalue(); buf = b''; vs = []; ac = []
    def add(a, ct, ty, tg, mm=False):
        nonlocal buf
        d = a.tobytes(); vs.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(d), 'target': tg}); buf += d + b'\0' * (-len(d) % 4)
        ac.append({'bufferView': len(vs) - 1, 'componentType': ct, 'count': len(a), 'type': ty, **({'min': a.min(0).tolist(), 'max': a.max(0).tolist()} if mm else {})}); return len(ac) - 1
    # o glTF usa faces anti-horárias, como aqui
    atr = {'POSITION': add(U[:, :3], 5126, 'VEC3', 34962, True), 'NORMAL': add(U[:, 3:6], 5126, 'VEC3', 34962), 'TEXCOORD_0': add(U[:, 6:], 5126, 'VEC2', 34962)}; idx = add(ix, 5125, 'SCALAR', 34963)
    vs.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(jb)}); buf += jb + b'\0' * (-len(jb) % 4)
    met = {'barril': .15, 'botijao': .15, 'lata': .45, 'geladeira': .05, 'jipe': .1}.get(nome, 0); ru = {'garrafa': .1, 'melancia': .45, 'geladeira': .4, 'lata': .5, 'barril': .6, 'botijao': .55}.get(nome, .85)
    j = {'asset': {'version': '2.0', 'generator': 'incursao', 'copyright': 'Modelado para o jogo; texturas geradas no Muse'}, 'scene': 0, 'scenes': [{'nodes': [0]}], 'nodes': [{'name': 'corpo', 'mesh': 0}], 'meshes': [{'primitives': [{'attributes': atr, 'indices': idx, 'material': 0}]}],
         'materials': [{'name': nome, 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': met, 'roughnessFactor': ru}}], 'textures': [{'source': 0}], 'images': [{'bufferView': len(vs) - 1, 'mimeType': 'image/jpeg', 'name': 'cor'}], 'accessors': ac, 'bufferViews': vs, 'buffers': [{'byteLength': len(buf)}]}
    js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4); f = os.path.join(OUT, nome + '.glb')
    open(f, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(buf)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(buf), b'BIN\0') + buf)
    z = U[:, :3].max(0) - U[:, :3].min(0); print(f'{nome:10s} {len(V):6d} faces  {z[0]:.2f} x {z[1]:.2f} x {z[2]:.2f} m  base {U[:, 1].min():+.3f}  {os.path.getsize(f) // 1024} KB')


for f in (garrafa, melancia, barril, tijolos, manequim, vaso, botijao, pneus, geladeira, bancada, lata, jipe):
    if not SO or f.__name__ in SO:
        rng = np.random.default_rng(5); o = Obj(); f(o); gravar(f.__name__, o)
