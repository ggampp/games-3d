"""Pintura de 2048 da litorina e do carro de passageiros, desenhada em metros e gasta com as superfícies do Muse.
python pinta_trem.py  ->  tex/litorina.jpg, tex/carro_serra.jpg e as versões de 512"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
from perfil import *
from texturas import mat, ruido, passo, media, VINHO, PETROLEO, CREME, LATAO, A
Q = 2; PRATA = np.array([.66, .665, .66]); FERRO = np.array([.135, .130, .128]); BORR = np.array([.10, .10, .105])
c8 = lambda c: tuple(int(round(v)) for v in np.clip(np.asarray(c, float) * 255, 0, 255))
g_tinta, g_zinco, g_ferro = mat('tinta', 1024, 1024, forca=1.0, tom=.4), mat('zinco', 1024, 1024, forca=.30, tom=.03), mat('ferro', 1024, 1024, forca=.9, tom=.15)
def rep(g, H, W): return np.tile(g, (H // g.shape[0] + 1, W // g.shape[1] + 1, 1))[:H, :W]


class Tela:
    """tela em metros: fx(a), fy(s) -> px da tela, desenhada no dobro do tamanho"""
    def __init__(s, W, H, esc, x0=0., topo=PT): s.W, s.H, s.e, s.x0, s.t = W, H, esc * Q, x0, topo; s.im = Image.new('RGB', (W * Q, H * Q)); s.d = ImageDraw.Draw(s.im)
    def p(s, a, y, cam=None): return ((a - s.x0) * s.e, (s.t - (per(y) if cam is None else cam)) * s.e)
    def faixa(s, y0, y1, cor): a = s.p(0, y1)[1]; b = s.p(0, y0)[1]; s.d.rectangle([0, a, s.W * Q, b], fill=c8(cor))
    def ret(s, a0, a1, y0, y1, r, cor, borda=None, larg=0.):
        q = [*s.p(a0, y1), *s.p(a1, y0)]; s.d.rounded_rectangle(q, r * s.e, fill=None if cor is None else c8(cor), outline=None if borda is None else c8(borda), width=max(1, int(larg * s.e)))
    def linha(s, P, cor, larg): s.d.line([s.p(*q) for q in P], fill=c8(cor), width=max(1, int(round(larg * s.e))), joint='curve')
    def pinta(s): return np.asarray(s.im.resize((s.W, s.H), Image.LANCZOS), float) / 255


def vidro(t, a0, a1, y0, y1, r, semente, cena='banco', cort=True, aro=.055):
    """janela inteira: borracha, aro de latão, vidro com o que se vê dentro e reflexo do céu"""
    rg = np.random.default_rng(semente); t.ret(a0 - aro - .02, a1 + aro + .02, y0 - aro - .02, y1 + aro + .02, r + aro, CREME * .62); t.ret(a0 - aro, a1 + aro, y0 - aro, y1 + aro, r + aro * .8, LATAO * .92); t.ret(a0 - aro * .45, a1 + aro * .45, y0 - aro * .45, y1 + aro * .45, r + aro * .4, BORR * .8)
    W, H = int((a1 - a0) * t.e), int((per(y1) - per(y0)) * t.e); y, x = np.mgrid[0:H, 0:W].astype(float); u, v = x / W, y / H; L = (a1 - a0)
    g = np.array([.115, .15, .165]) * (1.15 - .5 * v)[..., None]                       # interior escuro
    luz = np.exp(-(((u - .5) * L / .55) ** 2 + ((v + .05) / .35) ** 2)); g = g + luz[..., None] * np.array([.34, .23, .10]) * .75
    if cena == 'banco':
        for c in np.arange(.25 + rg.random() * .15, L + .3, .62): k = passo(.24, .20, np.abs(u * L - c)) * passo(.60, .66, v + .10 * ((u * L - c) / .24) ** 2); g = g * (1 - k[..., None]) + (VINHO * .85 + .02) * (.7 + .3 * (1 - v))[..., None] * k[..., None]
    if cort:
        for m in (u * L, (1 - u) * L): w = .13 + .03 * np.sin(v * 5 + semente); k = passo(w, w - .02, m)[..., None]; g = g * (1 - k) + CREME * [.80, .72, .60] * (.62 + .22 * np.sin(m * 95) + .1 * (1 - v))[..., None] * k
    d = u * L * 1.0 + v * (y1 - y0) * .75; ref = passo(.30, .36, d) * passo(.62, .56, d) + .6 * passo(.68, .70, d) * passo(.78, .76, d); ceu = np.array([.56, .66, .70]); k = (.26 * ref + .16 * (1 - v) ** 2)[..., None]; g = g * (1 - k) + ceu * k
    m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, W - 1, H - 1], r * t.e, fill=255); s = gaussian_filter(np.asarray(m, float) / 255, 5); g = g * (.55 + .45 * passo(.5, .95, s))[..., None]
    q = t.p(a0, y1); t.im.paste(Image.fromarray((np.clip(g, 0, 1) * 255).astype(np.uint8)), (int(q[0]), int(q[1])), m)


def gasta(a, esc, sem, topo, sujo=1.):
    """tom largo, escorridos, poeira de baixo para cima; `topo`: caminho em metros por linha"""
    H, W = a.shape[:2]; cam = topo - np.arange(H)[:, None] / esc; n = ruido(W, H, 1.3 * esc, sem) * .55 + ruido(W, H, .35 * esc, sem + 1) * .45; a = a * (1 + .055 * n)[..., None]
    c = np.random.default_rng(sem).standard_normal(W); c = gaussian_filter(c, esc * .012, mode='wrap'); c = np.clip(c / c.std() - .6, 0, 2.2); lim = PER[6]
    esco = c[None] * np.exp(-np.clip(lim - cam, 0, 9) / .9) * (cam < lim) * (.6 + .4 * n); a = a * (1 - .085 * sujo * np.clip(esco, 0, 2))[..., None]
    po = passo(.75, -.05, cam) * (.55 + .35 * n + .25 * ruido(W, H, .06 * esc, sem + 5)); k = np.clip(po, 0, 1)[..., None] * .62 * sujo; return a * (1 - k) + np.array([.36, .28, .20]) * k


def base_lado(q, cor_tab=True):
    """faixas de cor da caixa, iguais nos dois veículos"""
    t = Tela(N, int(np.ceil(ALT)), S); t.faixa(.0, 9, CREME); t.d.rectangle([0, 0, t.W * Q, t.p(0, 3.06)[1]], fill=c8(PRATA)); t.faixa(.70, 1.60, VINHO); return t


def frisos(t, a0, a1):
    for y, l, c in ((1.655, .016, CREME * .55), (1.62, .05, LATAO * 1.02), (1.634, .012, LATAO * 1.3), (1.588, .014, VINHO * .45), (.99, .018, LATAO * .95), (3.055, .022, PRATA * .45), (3.02, .03, LATAO * .8), (2.995, .012, CREME * .6)): t.linha([(a0, y), (a1, y)], c, l)


def caixa_lado(q):
    t = base_lado(q); d = t.d; W = N / S
    # emendas de chapa e rebites
    for z in np.arange(.0, W, 1.62) if q == 'litorina' else np.arange(.86, W, 1.72):
        if abs(z - PORTA[q][0]) < .6: continue
        t.linha([(z, .8), (z, 1.58)], VINHO * .62, .010); t.linha([(z + .012, .8), (z + .012, 1.58)], VINHO * 1.35, .006); t.linha([(z, 1.66), (z, 3.0)], CREME * .80, .008)
    for z in np.arange(.40, W, 1.45):
        t.linha([(z, 3.06), (z, 3.70)], PRATA * .72, .014); t.linha([(z + .016, 3.06), (z + .016, 3.70)], PRATA * 1.22, .008)
        for s in np.arange(per(3.10), PT, .075): x, y = t.p(z - .035, 0, s); d.ellipse([x - 1.6, y - 1.6, x + 1.6, y + 1.6], fill=c8(PRATA * .78))
    t.linha([(0, 3.50), (W, 3.50)], PRATA * .78, .012)
    frisos(t, 0, W)
    # grelhas do motor, na barra
    if q == 'litorina':
        for z0 in (.30, 1.05):
            t.ret(z0, z0 + .62, 1.10, 1.48, .03, VINHO * .55)
            for i in range(7): y = 1.14 + i * .046; t.linha([(z0 + .03, y), (z0 + .59, y)], VINHO * 1.25, .012); t.linha([(z0 + .03, y + .018), (z0 + .59, y + .018)], VINHO * .30, .014)
    else:
        t.ret(2.9, 3.6, 1.08, 1.46, .03, None, VINHO * .5, .012)
    # porta
    z, w = PORTA[q]; a, b = z - w / 2, z + w / 2; cor = VINHO if q == 'carro_serra' else None
    if cor is not None: t.ret(a, b, .84, 2.86, .10, VINHO * 1.02); t.linha([(a, 1.62), (b, 1.62)], LATAO * 1.0, .035)
    t.ret(a, b, .80, 2.86, .12, None, np.array([.16, .10, .09]), .022); t.ret(a + .022, b - .022, .82, 2.84, .10, None, (VINHO if cor is not None else CREME) * 1.12, .008)
    t.ret(a + .10, b - .10, 1.08, 1.48, .05, None, VINHO * .55, .012); t.ret(a + .112, b - .088, 1.068, 1.468, .05, None, VINHO * 1.4, .006)
    x, y = t.p(a + .10, 1.80); d.ellipse([x - 11, y - 11, x + 11, y + 11], fill=c8(LATAO * .6)); d.ellipse([x - 8, y - 9, x + 7, y + 6], fill=c8(LATAO * 1.25)); t.linha([(a + .10, 1.80), (a + .24, 1.80)], LATAO * 1.15, .022)
    for i, (z, y, w, h, r) in enumerate(JAN[q]):
        porta = i == len(JAN[q]) - 1; L = w
        if z == 0.:   # a janela do meio do carro atravessa o espelho: desenha só a metade
            vidro(t, -w / 2, w / 2, y - h / 2, y + h / 2, r, 3); continue
        vidro(t, z - w / 2, z + w / 2, y - h / 2, y + h / 2, r, 7 + i, cena='' if porta else 'banco', cort=not porta)
        if not porta: k = y + h / 2 - .20; t.linha([(z - w / 2, k), (z + w / 2, k)], LATAO * .7, .022); t.linha([(z - w / 2, k + .009), (z + w / 2, k + .009)], LATAO * 1.15, .007)
    a = t.pinta(); H = a.shape[0]
    # manchas do vidro não recebem escorrido: a sujeira entra leve em tudo e a textura da tinta só na chapa
    y = PT - np.arange(H) / S; te = y > per(3.06); a = a * np.where(te[:, None, None], rep(g_zinco, H, N), 1 + (rep(g_tinta, H, N) - 1) * 1.0)
    a[te] *= (1 - .10 * passo(PT - .5, PT, y[te]) - .10 * passo(per(3.2), per(3.06), y[te]))[:, None, None]   # fuligem na cumeeira, escuro na calha
    a[~te] *= (1 - .24 * np.exp(-np.clip(per(3.0) - y[~te], 0, 9) / .10))[:, None, None]                       # sombra do beiral
    return gasta(a, S, 5, PT)


def frente_litorina():
    H = min(N - FY, int((PT + .45) * NS)); t = Tela(840, H, NS, 0., PT); d = t.d; am = AMAX; t.faixa(0, 9, CREME); d.rectangle([0, 0, t.W * Q, t.p(0, 3.06)[1]], fill=c8(PRATA))
    fr = lambda a: 1.62 - .62 * passo(am * .30, am, a) ** 1.35     # o friso desce em bico
    P = [(a, fr(a)) for a in np.linspace(0, 3.2, 80)]; pol = [t.p(a, y) for a, y in P] + [(t.W * Q, H * Q), (0, H * Q)]; d.polygon(pol, fill=c8(VINHO))
    for dy, l, c in ((.035, .016, CREME * .55), (0, .055, LATAO * 1.02), (.014, .014, LATAO * 1.3), (-.034, .014, VINHO * .45)): t.linha([(a, y + dy) for a, y in P], c, l)
    for y, l, c in ((3.055, .022, PRATA * .45), (3.02, .03, LATAO * .8), (2.995, .012, CREME * .6)): t.linha([(0, y), (3.2, y)], c, l)
    t.linha([(0, .99), (am * .45, .99)], LATAO * .95, .018)
    for a in (am * .5,): t.linha([(a, .8), (a, fr(a) - .04)], VINHO * .62, .008)
    for i, (a0, a1, y0, y1, r) in enumerate(VIDROS_F): vidro(t, a0, a1, y0, y1, r, 30 + i, cena='', cort=False, aro=.06)
    x, y = t.p(am, 1.80); r = .30 * t.e; d.ellipse([x - r, y - r, x + r, y + r], fill=c8(CREME * .72))                 # sombra do farol; por baixo do aro e da lente fica o desenho deles, usado de longe
    for k, c in ((.27, LATAO * .7), (.255, LATAO * 1.1), (.215, np.array([.97, .92, .74])), (.12, np.array([1., .97, .86]))): r = k * t.e; d.ellipse([x - r, y - r, x + r, y + r], fill=c8(c))
    x, y = t.p(am - 1.02, 1.17); r = .15 * t.e; d.ellipse([x - r, y - r, x + r, y + r], fill=c8(VINHO * .55))
    for k, c in ((.12, LATAO), (.095, np.array([.93, .90, .80]))): r = k * t.e; d.ellipse([x - r, y - r, x + r, y + r], fill=c8(c))
    a = t.pinta(); y = PT - np.arange(H) / NS; te = y > per(3.06); a = a * np.where(te[:, None, None], rep(g_zinco, H, 840), rep(g_tinta, H, 840)); a[~te] *= (1 - .22 * np.exp(-np.clip(per(3.0) - y[~te], 0, 9) / .10))[:, None, None]; return gasta(a, NS, 9, PT)


def cabeceira_carro():
    x0, y0, x1, y1 = TOPO; W, H = x1 - x0, y1 - y0; e = W / 3.1; t = Tela(W, H, e, -1.55); f = lambda x, y: ((x + 1.55) * e * Q, (3.75 - y) * e * Q); d = t.d
    ret = lambda a, b, c, g, r, cor=None, bo=None, l=.0: d.rounded_rectangle([*f(a, g), *f(b, c)], r * e * Q, fill=None if cor is None else c8(cor), outline=None if bo is None else c8(bo), width=max(1, int(l * e * Q)))
    d.rectangle([0, 0, W * Q, H * Q], fill=c8(CREME)); d.rectangle([0, 0, W * Q, f(0, 3.10)[1]], fill=c8(PRATA)); d.rectangle([0, f(0, 1.60)[1], W * Q, H * Q], fill=c8(VINHO))
    for y, l, c in ((1.62, .05, LATAO), (1.588, .014, VINHO * .45), (.99, .018, LATAO * .95), (3.09, .03, LATAO * .8)): d.line([*f(-1.55, y), *f(1.55, y)], fill=c8(c), width=int(l * e * Q))
    for s in (-1, 1):
        a, b = sorted((s * .72, s * 1.24)); ret(a - .06, b + .06, 1.94, 2.68, .15, LATAO * .92); ret(a - .03, b + .03, 1.97, 2.65, .13, BORR); ret(a, b, 2.0, 2.62, .11, np.array([.12, .155, .17])); d.polygon([f(a + .1, 2.6), f(a + .26, 2.6), f(a + .12, 2.02), f(a + .02, 2.02)], fill=c8([.30, .36, .38]))
        x, y = f(s * 1.20, 1.28); r = .07 * e * Q; d.ellipse([x - r, y - r, x + r, y + r], fill=c8([.72, .08, .06]))
    ret(-.52, .52, .8, 2.95, .10, BORR * .9); a = t.pinta(); a = a * (1 + (rep(g_tinta, H, W) - 1)); n = ruido(W, H, 120, 4); a = a * (1 + .06 * n)[..., None]; y = 3.75 - np.arange(H) / e; k = (passo(1.5, .75, y)[:, None] * (.5 + .4 * n))[..., None] * .5; return a * (1 - np.clip(k, 0, 1)) + np.array([.36, .28, .20]) * np.clip(k, 0, 1)


def miudos(T):
    def area(n): x0, y0, x1, y1 = R[n]; return x0, y0, x1 - x0, y1 - y0
    def poe(n, a): x0, y0, w, h = area(n); T[y0 - 4:y0 + h + 4, x0 - 4:x0 + w + 4] = np.pad(a, ((4, 4), (4, 4), (0, 0)), mode='edge')[:, :min(w + 8, N - x0 + 4)]
    po = np.array([.36, .28, .20])
    # truque: lateral fundida de 3,3 x 1,0 m, com caixas de mancal, molas e parafusos
    x0, y0, w, h = area('truque'); t = Image.new('RGB', (w * 2, h * 2), c8(FERRO)); d = ImageDraw.Draw(t); e = w * 2 / 3.3; f = lambda a, b: ((a + 1.65) * e, h * 2 - b * e); ret = lambda a0, a1, b0, b1, c, r=.02: d.rounded_rectangle([*f(a0, b1), *f(a1, b0)], r * e, fill=c8(c))
    ret(-1.65, 1.65, 0, 1.1, FERRO * .55); ret(-1.6, 1.6, .52, .74, FERRO * 1.55, .05); ret(-1.6, 1.6, .70, .74, FERRO * 2.3); ret(-1.6, 1.6, .52, .55, FERRO * .8)
    for s in (-1, 1):
        ret(s * ZE - .19, s * ZE + .19, .20, .64, FERRO * 1.75, .04); ret(s * ZE - .19, s * ZE + .19, .60, .64, FERRO * 2.4)
        for q, c in ((.13, .9), (.115, 2.2), (.07, 1.2)): a, b = f(s * ZE, .42); d.ellipse([a - q * e, b - q * e, a + q * e, b + q * e], fill=c8(FERRO * c))
        for k in range(4): a, b = f(s * ZE + .09 * np.cos(k * pi / 2 + .78), .42 + .09 * np.sin(k * pi / 2 + .78)); d.ellipse([a - 5, b - 5, a + 5, b + 5], fill=c8(FERRO * 3))
        for m in (.36, .62):
            for i in range(6): y = .18 + i * .062; ret(s * m - .09, s * m + .09, y, y + .036, FERRO * (2.0 - .12 * i), .015)
    ret(-.22, .22, .16, .60, FERRO * 1.35, .03); ret(-.17, .17, .22, .40, FERRO * .8); 
    for i in range(13): a, b = f(-1.5 + i * .25, .63); d.ellipse([a - 6, b - 6, a + 6, b + 6], fill=c8(FERRO * 2.8))
    a = np.asarray(t.resize((w, h), Image.LANCZOS), float) / 255 * 1.35 * rep(g_ferro, h, w); n = ruido(w, h, 50, 3); k = np.clip(.22 + .22 * n + .15 * np.linspace(-1, 1, h)[:, None], 0, .6)[..., None]; poe('truque', a * (1 - k) + po * k)
    # roda vista de frente
    x0, y0, w, h = area('roda'); y, x = np.mgrid[0:h, 0:w]; q = np.hypot(x - w / 2 + .5, y - h / 2 + .5) / (w / 2); L = np.interp(q, [0, .16, .18, .24, .28, .5, .70, .74, .80, .84, .90, .96, 1.], [2.2, 2.0, .7, 1.6, 1.1, .95, 1.15, .6, 1.9, 2.6, 3.0, 2.4, 1.4]); a = FERRO * L[..., None] * rep(g_ferro, h, w); an = np.arctan2(y - h / 2, x - w / 2)
    fu = np.exp(-((q - .50) / .085) ** 2) * (np.cos(an * 6) > .72); a *= (1 - .75 * fu)[..., None]; k = (.25 * passo(.9, .3, q) * (.8 + .5 * ruido(w, h, 40, 6)))[..., None]; poe('roda', a * (1 - k) + po * k)
    # caixa do motor, tanque, ferro, latão, prata, borracha, lentes
    x0, y0, w, h = area('motor'); a = np.ones((h, w, 3)) * FERRO * 1.35; y, x = np.mgrid[0:h, 0:w]
    for c in range(4): X = 24 + c * 190; m = (x > X) & (x < X + 160) & (y > 40) & (y < h - 40); a[m] = (FERRO * (.7 + 1.5 * ((y[m] - 40) % 22 < 9))[:, None]); b = (np.abs(x - X + 8) < 2) & (y > 10) & (y < h - 10); a[b] *= .5
    a[:10] *= 1.8; n = ruido(w, h, 60, 13); k = np.clip(.18 + .25 * n + .25 * passo(.4, 1, y / h), 0, .7)[..., None]; poe('motor', (a * rep(g_ferro, h, w)) * (1 - k) + po * k)
    x0, y0, w, h = area('tanque'); y, x = np.mgrid[0:h, 0:w]; a = np.ones((h, w, 3)) * FERRO * 1.6 * (1.15 - .4 * np.abs(y / h - .35))[..., None]
    for c in (.18, .5, .82): m = np.abs(x - c * w); a[m < 13] = LATAO * .42; a[(m >= 13) & (m < 17)] *= .4
    k = np.clip(.15 + .25 * ruido(w, h, 60, 14), 0, .6)[..., None]; poe('tanque', (a * rep(g_ferro, h, w)) * (1 - k) + po * k)
    for n, c, g, fo in (('ferro', FERRO * 1.25, g_ferro, 1.), ('latao', LATAO * 1.0, g_tinta, 1.6), ('prata', PRATA, g_zinco, 1.), ('vinho', VINHO, g_tinta, 1.)): x0, y0, w, h = area(n); poe(n, c * (1 + (rep(g, h, w) - 1) * fo) * (1 + .06 * ruido(w, h, 60, 17))[..., None])
    x0, y0, w, h = area('borracha'); y, x = np.mgrid[0:h, 0:w]; poe('borracha', BORR * (1.25 + .75 * np.cos(x / w * 2 * pi * 8))[..., None] * rep(g_ferro, h, w))
    for n, c in (('lente', np.array([.98, .92, .72])), ('vermelha', np.array([.72, .08, .06])), ('branca', np.array([.93, .90, .80]))):
        x0, y0, w, h = area(n); y, x = np.mgrid[0:h, 0:w]; q = np.hypot((x - w / 2 + .5) / w, (y - h / 2 + .5) / h) * 2; a = c * (1.08 - .40 * q ** 2 + .07 * np.cos(x / w * 40) - .5 * passo(.90, 1., q))[..., None]; b = np.exp(-(np.hypot(x / w - .36, y / h - .32) / .11) ** 2)[..., None]; poe(n, a * (1 - .6 * b) + .6 * b)
    return T


for q in ('litorina', 'carro_serra'):
    T = np.ones((N, N, 3)) * FERRO; a = caixa_lado(q); T[:a.shape[0]] = a; T[a.shape[0]:a.shape[0] + 3] = a[-1]
    if q == 'litorina': a = frente_litorina(); T[FY:FY + a.shape[0], FX:FX + 840] = a[:N - FY]; T[FY:FY + a.shape[0], :FX] = a[:N - FY, :1]
    else: a = cabeceira_carro(); T[TOPO[1]:TOPO[3], TOPO[0]:TOPO[2]] = a
    im = Image.fromarray((np.clip(miudos(T), 0, 1) * 255).round().astype(np.uint8)); im.save(f'{A}/tex/{q}.jpg', quality=89, optimize=True); im.resize((512, 512), Image.LANCZOS).save(f'{A}/tex/{q}_512.jpg', quality=88, optimize=True); print(q, 'pintada')
