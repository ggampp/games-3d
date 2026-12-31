"""Texturas repetíveis das peças de cenário, a partir das superfícies do Muse em mat/. Saída: tex/*.jpg
python texturas.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter, zoom, map_coordinates
A = os.path.dirname(os.path.abspath(__file__)); os.makedirs(A + '/tex', exist_ok=True)
cor = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float) / 255
VINHO, PETROLEO, CREME, LATAO, TIJOLO, PEDRA, TELHA = map(cor, ('#7a1f2b', '#1f5c5a', '#eadfc6', '#c9a45a', '#9a5a45', '#8d8a83', '#b5553a'))
rng = np.random.default_rng(7)


def mat(n, W, H, giro=False, forca=1., tom=.35):
    """superfície do Muse sem emenda, dividida pela média: cinza com um pouco da cor da foto"""
    im = Image.open(f'{A}/mat/{n}.jpg').convert('RGB')
    if giro: im = im.rotate(90, expand=True)
    k = max(W / im.width, H / im.height, .5); im = im.resize((max(W, round(im.width * k)), max(H, round(im.height * k))), Image.LANCZOS).crop((0, 0, W, H)); a = np.asarray(im, float) / 255
    a = a / a.mean((0, 1)); L = a.mean(2, keepdims=True); a = L * (1 - tom) + a * tom; a -= gaussian_filter(a, (min(H, W) / 3, min(H, W) / 3, 0), mode='wrap') - 1
    b = np.roll(a, (H // 2, W // 2), (0, 1)); y, x = np.mgrid[0:H, 0:W]; w = np.clip(np.minimum(np.minimum(x, W - 1 - x) / (W * .16), np.minimum(y, H - 1 - y) / (H * .16)), 0, 1)[..., None]; w = w * w * (3 - 2 * w)
    a = a * w + b * (1 - w); return 1 + (a - 1) * forca


def ruido(W, H, esc, s=0):
    """ruído liso que se repete, de -1 a 1"""
    r = np.random.default_rng(s); w, h = max(2, round(W / esc)), max(2, round(H / esc)); g = r.standard_normal((h, w)); g = np.pad(g, 3, mode='wrap')
    y, x = np.mgrid[0:H, 0:W]; a = map_coordinates(g, [y / H * h + 3, x / W * w + 3], order=3); return a / max(1e-6, np.abs(a).max())


def media(a, c):
    """leva a média da área à cor da paleta"""
    return a * (np.asarray(c) / a.reshape(-1, 3).mean(0))


def passo(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def alvenaria(W, H, fiadas, blocos, junta, cor_, corj, grao, semente, var=.10, matiz=.03, relevo=.22, irreg=2.2, raio=6):
    """blocos com luz pintada: quina de cima clara, de baixo escura, junta funda. `blocos(i)` devolve as larguras da fiada (somam 1)"""
    r = np.random.default_rng(semente); img = np.zeros((H, W, 3)); y0s = np.round(np.arange(fiadas + 1) * H / fiadas).astype(int); n1 = ruido(W, H, 14, semente + 1) + .5 * ruido(W, H, 5, semente + 2); G = 3
    for i in range(fiadas):
        larg = blocos(i, r); xs = np.concatenate([[0], np.cumsum(larg)]) / sum(larg) * W + (r.random() * W if i % 2 else r.random() * W * .3); y0, y1 = y0s[i], y0s[i + 1]; h = y1 - y0
        for a, b in zip(xs[:-1], xs[1:]):
            a, b = int(round(a)), int(round(b)); w = b - a; yy, xx = np.mgrid[0:h, 0:w]; ix, iy = (np.arange(a, b) % W), np.arange(y0, y1); n = n1[iy][:, ix] * irreg
            dx, dy = np.minimum(xx, w - 1 - xx) + .5, np.minimum(yy, h - 1 - yy) + .5
            canto = raio - np.hypot(np.maximum(raio - dx, 0), np.maximum(raio - dy, 0)); d = np.where((dx < raio) & (dy < raio), canto, np.minimum(dx, dy)) + n * .6
            m = passo(junta * .5, junta * .5 + 2., d)                                     # 0 na junta, 1 na pedra
            q = np.clip(1 - (d - junta) / (h * .16), 0, 1) ** 1.5                          # quina
            luz = q * (np.where(yy + n < h * .25, 1., 0) * .9 + np.where(xx + n < h * .16, .5, 0) - np.where(yy + n > h * .75, 1.1, 0) - np.where(xx + n > w - h * .16, .5, 0))
            ox, oy = r.integers(0, grao.shape[1]), r.integers(0, grao.shape[0]); g = np.roll(grao, (oy, ox), (0, 1))[:h][:, np.arange(w) % grao.shape[1]]
            t = 1 + r.normal(0, var); c = cor_ * t * (1 + r.normal(0, matiz) * np.array([1, .1, -1])); vol = 1 + .05 * (1 - 2 * yy / h)
            p = c * g * (vol * (1 + relevo * luz))[..., None]; img[np.ix_(iy, ix)] = p * m[..., None] + corj * (.8 + .2 * g) * (1 - m[..., None])
    return img


def salva(a, n, q=86):
    im = Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8)); im.save(f'{A}/tex/{n}.jpg', quality=q, optimize=True); print(n, im.size, os.path.getsize(f'{A}/tex/{n}.jpg') // 1024, 'KB')


def manchas(a, s, limo=.25, claro=.10):
    H, W = a.shape[:2]; n = ruido(W, H, 260, s) * .6 + ruido(W, H, 90, s + 1) * .4; a = a * (1 + claro * n)[..., None]
    esc = passo(.25, .8, ruido(W, H, 180, s + 3) + .35 * ruido(W, H, 22, s + 4)) * limo; return a * (1 - esc[..., None] * (1 - np.array([.72, .78, .52])))


def pedra():
    N = 1024; g = mat('granito', N, N, forca=.75, tom=.25); f = lambda i, r: r.uniform(.72, 1.3, 5)
    a = alvenaria(N, N, 10, f, 5, PEDRA * [1.05, 1.0, .93], PEDRA * .42, g, 3, var=.085, matiz=.025); salva(media(manchas(a, 11, .30), PEDRA * [1.0, .975, .92]), 'pedra')


def cantaria():
    N = 512; g = mat('granito', N, N, forca=.8, tom=.25); a = PEDRA * [1.16, 1.10, 1.0] * g; salva(manchas(np.repeat(np.repeat(a, 1, 0), 1, 1), 31, .22, .09), 'cantaria')


def tijolo():
    N = 1024; g = mat('reboco', N, N, forca=.8, tom=.3); f = lambda i, r: np.array([1.] * 7)
    r0 = np.random.default_rng(5); a = alvenaria(N, N, 20, lambda i, r: np.ones(7), 5, TIJOLO * [1.0, 1.0, .98], np.array([.62, .55, .46]), g, 5, var=.13, matiz=.04, relevo=.20, irreg=1.5, raio=4); salva(media(manchas(a, 21, .28), TIJOLO * [.96, 1.04, 1.04]), 'tijolo')


def estacao():
    N = 1024; T = np.zeros((N, N, 3)); y, x = np.mgrid[0:N, 0:N].astype(float)
    # telha ondulada: 24 ondas, uma sobreposição de chapa por tira
    H = 256; g = mat('zinco', N, H, forca=.9, tom=.3); fase = x[:H] / N * 24 * 2 * np.pi; o = np.sin(fase); luz = 1 + .20 * np.cos(fase + .7) + .10 * o - .22 * passo(-.6, -1, o)
    a = TELHA * [1.02, .92, .9] * g * luz[..., None]; ch = np.floor(x[:H] / N * 6); a *= (1 + .05 * np.sin(ch * 2.4 + 1))[..., None]
    yy = y[:H]; a *= (1 - .5 * np.exp(-((yy - 6) / 4) ** 2) + .16 * np.exp(-((yy - 15) / 5) ** 2) - .16 * passo(170, 256, yy) * (.6 + .4 * ruido(N, H, 24, 8)))[..., None]
    paraf = ((np.abs((x[:H] * 24 / N * 1.0) % 4 - .25) < .11) & (np.abs(yy - 22) < 2.6)); a[paraf] = a[paraf] * .45; T[:H] = media(a, TELHA * [.86, .95, .95])
    # telha capa e canal: 16 no comprimento, 3 fiadas por tira
    g = mat('reboco', N, H, forca=.9, tom=.35); r = np.random.default_rng(4); fi = yy / H * 3; i = np.floor(fi); fy = fi - i; j = np.floor(x[:H] / N * 16); fx = x[:H] / N * 16 - j
    tom = r.normal(1, .11, (3, 16)); mz = r.normal(0, .05, (3, 16)); I, J = i.astype(int), j.astype(int); onda = np.sin(fx * np.pi); capa = passo(.10, .22, fx) * passo(.90, .78, fx)
    v = .52 + .55 * capa * (.55 + .45 * np.cos((fx - .38) * np.pi)); borda = fy + .10 * (1 - onda) ; v *= 1 - .55 * passo(.90, .99, borda) + .22 * passo(.72, .86, borda) * (1 - passo(.86, .93, borda)); v *= .82 + .18 * passo(0, .35, fy)
    a = TELHA * [1.06, .98, .92] * g * (v * tom[I, J])[..., None] * (1 + mz[I, J][..., None] * np.array([1, 0, -1])); T[256:512] = media(manchas(a, 41, .25, .08), TELHA * [.84, .90, .88])
    # tábuas creme (3), madeira do banco, vinho
    g = mat('madeira', N, 96, forca=.8, tom=.6); f = (np.arange(96) / 32) % 1; s = 1 - .42 * passo(.10, 0, f) - .30 * passo(.93, 1, f) + .06 * passo(.08, .16, f) * (1 - passo(.16, .3, f)); T[512:608] = CREME * [1.0, .985, .95] * g * s[:, None, None] * np.repeat(r.normal(1, .02, 3), 32)[:, None, None]
    g = mat('madeira', N, 48, forca=1.3, tom=.2); T[608:656] = np.array([.47, .315, .20]) * g * (1 + .10 * ruido(N, 48, 9, 77))[..., None]
    T[656:704] = VINHO * mat('zinco', N, 48, forca=.7, tom=.1) * 1.05
    # ferro liso, ferro com rebites, latão
    T[704:752] = media(PETROLEO * mat('ferro', N, 48, forca=1., tom=.2), PETROLEO * [1.28, 1.02, 1.0])
    a = PETROLEO * mat('ferro', N, 40, forca=.9, tom=.35) * 1.08; yy, xx = np.mgrid[0:40, 0:N]; dx = (xx % 32) - 16
    for c in (8, 32): d = np.hypot(dx, yy - c); a *= (1 - .45 * np.exp(-(np.hypot(dx - 1.5, yy - c - 2) / 4.4) ** 2))[..., None]; k = passo(4.6, 3.4, d)[..., None]; a = a * (1 - k) + PETROLEO * (1.25 - .16 * (yy - c) / 4)[..., None] * k
    T[752:792] = media(a, PETROLEO * [1.28, 1.02, 1.0]); yy = np.arange(40)[:, None, None] / 40; T[792:832] = LATAO * mat('tinta', N, 40, forca=1.4, tom=.2) * (1.12 - .35 * np.abs(yy - .4))
    # linha de baixo: relógio, concreto, armário, preto, tinta clara do poste, vão escuro
    R = 192; S = 4; im = Image.new('RGB', (R * S, R * S), tuple((LATAO * 255).astype(int))); d = ImageDraw.Draw(im); c = R * S / 2; cir = lambda q, f: d.ellipse([c - q * c, c - q * c, c + q * c, c + q * c], fill=tuple((np.clip(f, 0, 1) * 255).astype(int)))
    cir(1., LATAO * .62); cir(.98, LATAO * 1.08); cir(.90, LATAO * .55); cir(.875, CREME * 1.0); cir(.83, CREME * .55); cir(.82, CREME * 1.02); fo = ImageFont.truetype('C:/Windows/Fonts/timesbd.ttf', int(26 * S))
    for k in range(60):
        t = k * np.pi / 30; q = .70 if k % 5 == 0 else .76; w = 3 * S if k % 5 == 0 else S; d.line([c + np.sin(t) * c * q, c - np.cos(t) * c * q, c + np.sin(t) * c * .81, c - np.cos(t) * c * .81], fill=(28, 24, 20), width=w)
    for k, t in enumerate(['XII', 'I', 'II', 'III', 'IIII', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI']):
        l = Image.new('L', (60 * S, 40 * S)); ImageDraw.Draw(l).text((30 * S, 20 * S), t, font=fo, fill=255, anchor='mm'); l = l.resize((int(34 * S), int(34 * S))).rotate(-k * 30, expand=True, resample=Image.BICUBIC); t = k * np.pi / 6; im.paste((28, 24, 20), (int(c + np.sin(t) * c * .58 - l.width / 2), int(c - np.cos(t) * c * .58 - l.height / 2)), l)
    for t, q, w in ((10 + 9 / 60) * 30, .44, 7), (9 * 6, .70, 5): t = np.radians(t); d.line([c - np.sin(t) * c * .12, c + np.cos(t) * c * .12, c + np.sin(t) * c * q, c - np.cos(t) * c * q], fill=(20, 18, 16), width=w * S)
    cir(.055, LATAO * .8); a = np.asarray(im.resize((R, R), Image.LANCZOS), float) / 255; T[832:, :192] = a * (1 + (mat('tinta', R, R, forca=1.2, tom=.5) - 1))
    g = mat('granito', R, R, forca=.45, tom=.2); T[832:, 192:384] = np.array([.66, .63, .57]) * g * (1 + .06 * ruido(R, R, 60, 91))[..., None]
    a = PETROLEO * mat('ferro', R, R, forca=.9, tom=.35) * 1.06; yy, xx = np.mgrid[0:R, 0:R]; b = np.minimum(np.minimum(xx, R - xx), np.minimum(yy, R - yy)); a *= (1 - .4 * np.exp(-((b - 16) / 2.) ** 2) + .25 * np.exp(-((b - 20) / 2.) ** 2) + .18 * (b < 4))[..., None]
    a[86:106, 86:106] = LATAO * .8; a[92:100, 92:100] = LATAO * .35; T[832:, 384:576] = media(a, PETROLEO)
    T[832:, 576:768] = np.array([.115, .115, .12]) * mat('ferro', R, R, forca=1.1, tom=.1); T[832:, 768:896] = np.array([.80, .77, .69]) * mat('tinta', 128, R, forca=1.6, tom=.6); T[832:, 896:] = np.array([.30, .27, .24]) * mat('madeira', 128, R, forca=.9, tom=.1)
    salva(T, 'estacao', 88)


def vidro():
    N = 512; g = mat('tinta', N, N, forca=1.5, tom=.1); a = np.array([.60, .72, .70]) * g; y, x = np.mgrid[0:N, 0:N].astype(float); r = np.random.default_rng(2); c, l = 4, 2; J, I = (x // (N / c)).astype(int), (y // (N / l)).astype(int); a *= r.normal(1, .06, (l, c))[I, J][..., None]
    fx, fy = x % (N / c), y % (N / l); bx, by = np.minimum(fx, N / c - fx), np.minimum(fy, N / l - fy); a *= (1 + .14 * passo(.2, .9, 1 - (fx / 128 + fy / 256) / 2 + .1 * ruido(N, N, 40, 3)))[..., None]; suj = np.exp(-np.minimum(bx, by) / 9); a = a * (1 - .28 * suj[..., None]) ; b = np.minimum(bx, by); k = passo(4.5, 2.8, b)[..., None]; a = a * (1 - k) + PETROLEO * .95 * k; salva(a, 'vidro', 84)


def foco():
    N = 128; a = np.zeros((N, N * 2, 3)); y, x = np.mgrid[0:N, 0:N]; d = np.hypot(x - 63.5, y - 63.5) / 64
    for i, c in enumerate((np.array([.10, .78, .30]), np.array([.90, .10, .08]))):
        m = 1.05 - .45 * d ** 2 + .12 * np.cos(d * 30) * (d < .95); p = c * m[..., None]; b = np.exp(-(np.hypot(x - 46, y - 42) / 15) ** 2)[..., None]; a[:, i * N:(i + 1) * N] = p * (1 - .55 * b) + .55 * b
    salva(a, 'foco', 90)


if __name__ == '__main__': pedra(); cantaria(); tijolo(); estacao(); vidro(); foco()
