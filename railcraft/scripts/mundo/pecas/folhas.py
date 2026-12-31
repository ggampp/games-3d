"""Folhas de textura das árvores: recorta o que o Muse pintou sobre magenta e monta cartões de folhagem com cor na margem.
python folhas.py  ->  tex/arvore_*.png (RGBA)"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, label, find_objects, binary_dilation
A = os.path.dirname(os.path.abspath(__file__)); passo = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def recorta(n, flores=False):
    """tira o magenta e devolve os elementos da imagem, do maior para o menor"""
    c = np.asarray(Image.open(f'{A}/mat/f_{n}.jpg').convert('RGB'), float) / 255; bg = np.median(c[:40].reshape(-1, 3), 0); m = lambda q: np.minimum(q[..., 0], q[..., 2] * 1.5) - q[..., 1]
    k = m(c) / m(bg); a = 1 - passo(.22, .62, k); c = np.where(a[..., None] > .05, (c - bg * (1 - a[..., None])) / np.maximum(a[..., None], .05), c); R, G, B = np.moveaxis(np.clip(c, 0, 1), -1, 0); fl = (R > .62) & (B > .2) & (G < .5) if flores else np.zeros(R.shape, bool)
    B = np.where(fl, B, np.minimum(B, G * .85)); R = np.where(fl, R, np.minimum(R, G * (1.9 if n == 'ipe' else 1.15))); c = np.stack([R, G, B], -1); L, q = label(binary_dilation(a > .5, iterations=4)); ob = find_objects(L); t = sorted(range(q), key=lambda i: -(L[ob[i]] == i + 1).sum()); r = []
    for i in t[:4 if n != 'palma' else 2]: s = ob[i]; r.append(np.dstack([c[s], a[s] * (L[s] == i + 1)]))
    return r


def poe(T, im, cx, cy, larg, giro=0, luz=1., esp=False):
    """cola um elemento (RGBA de 0 a 1) centrado em cx, cy"""
    q = im[:, ::-1] if esp else im; k = larg / q.shape[1]; pm = np.dstack([q[..., :3] * q[..., 3:], q[..., 3]]); ch = [Image.fromarray(pm[..., i].astype(np.float32)).resize((max(1, round(q.shape[1] * k)), max(1, round(q.shape[0] * k))), Image.LANCZOS).rotate(giro, expand=True, resample=Image.BICUBIC) for i in range(4)]; p = np.stack([np.asarray(x) for x in ch], -1); h, w = p.shape[:2]; x, y = round(cx - w / 2), round(cy - h / 2)
    x0, y0, x1, y1 = max(0, x), max(0, y), min(T.shape[1], x + w), min(T.shape[0], y + h)
    if x1 <= x0 or y1 <= y0: return
    p = p[y0 - y:y1 - y, x0 - x:x1 - x]; a = np.clip(p[..., 3:], 0, 1); d = T[y0:y1, x0:x1]; d[..., :3] = d[..., :3] * (1 - a) + np.clip(p[..., :3], 0, 1) * luz; d[..., 3:] = d[..., 3:] * (1 - a) + a


def tufo(els, S, esc, n, sem, ov=.82):
    """cartão de S px: muitos raminhos pequenos formando um tufo, os de baixo no escuro, os de cima na luz"""
    r = np.random.default_rng(sem); T = np.zeros((S, S, 4)); L = S * esc; R = S / 2 - L * .47; P = []
    for i in range(n): d = np.sqrt((i + .5) / n); t = i * 2.39996 + sem; P.append((d * np.cos(t) * R * (.90 + .1 * r.random()), d * np.sin(t) * R * ov * (.9 + .1 * r.random())))
    P.sort(key=lambda p: p[1] * .6 - np.hypot(*p) * .8 + r.normal(0, S * .04))
    for x, y in P[::-1] if False else sorted(P, key=lambda p: -np.hypot(p[0], p[1]) + r.normal(0, S * .06)):
        luz = np.clip(1.0 - .20 * (y / R) + r.normal(0, .06), .72, 1.18); poe(T, els[r.integers(len(els))], S / 2 + x, S / 2 + y, L * r.uniform(.88, 1.1), np.degrees(np.arctan2(-x, R * 1.6)) * .55 + r.normal(0, 10), luz, r.random() < .5)
    return T


def margem(T):
    """espalha a cor da folha para fora do recorte: sem halo nos mipmaps"""
    c, a = T[..., :3], T[..., 3]; cor = c / np.maximum(a[..., None], 1e-3); ok = a > .55; i = distance_transform_edt(~ok, return_distances=False, return_indices=True); cheio = cor[i[0], i[1]]; b = cor[ok].mean(0) * .9 if ok.any() else np.zeros(3); d = distance_transform_edt(~ok)[..., None]; f = passo(4, 22, d); return np.dstack([cheio * (1 - f) + b * f, np.clip(a * 1.25, 0, 1)])


def casca(i, W, H, ganho=1., tom=(1, 1, 1)):
    """faixa de casca sem emenda na largura (dá a volta no tronco); na altura o UV vai e volta"""
    im = Image.open(f'{A}/mat/f_cascas.jpg').convert('RGB'); w, h = im.size; x0, x1 = [(20, 470), (515, 1025), (1065, 1520)][i]; a = np.asarray(im.crop((x0, 10, x1, h - 10)).resize((W + W // 4, H), Image.LANCZOS), float) / 255; q = W // 4; k = np.linspace(0, 1, q)[None, :, None]; b = a[:, :W].copy(); b[:, :q] = a[:, W:] * (1 - k) + a[:, :q] * k; L = gaussian_filter(b.mean((0, 2)), W / 6, mode='wrap'); Lv = gaussian_filter(b.mean((1, 2)), H / 9, mode='nearest'); return b * (b.mean() / L)[None, :, None] * (b.mean() / Lv)[:, None, None] * ganho * np.array(tom)


def salva(T, n, N=768, sat=.86):
    T = np.stack([np.asarray(Image.fromarray(T[..., k].astype(np.float32)).resize((N, N), Image.LANCZOS)) for k in range(4)], -1); L = T[..., :3] @ np.array([.3, .59, .11]); T[..., :3] = L[..., None] + (T[..., :3] - L[..., None]) * sat
    c = np.clip(T[..., :3], 0, 1) * 255; c = np.clip(np.round(c / 4) * 4, 0, 255); im = Image.fromarray(np.dstack([c, np.clip(T[..., 3], 0, 1) * 255]).round().astype(np.uint8), 'RGBA'); im.save(f'{A}/tex/{n}.png', optimize=True); print(n, im.size, os.path.getsize(f'{A}/tex/{n}.png') // 1024, 'KB')


def folha(cartoes, casc, tom=1., N=1024):
    """três cartões de N/2 e a casca no canto"""
    T = np.zeros((N, N, 4)); h = N // 2
    for t, (x, y) in zip(cartoes, ((0, 0), (h, 0), (0, h))): T[y:y + h, x:x + h] = t
    T = np.concatenate([np.concatenate([margem(T[y:y + h, x:x + h]) if (x, y) != (h, h) else np.zeros((h, h, 4)) for x in (0, h)], 1) for y in (0, h)]); T[..., :3] *= tom; T[h:, h:, :3] = casc; T[h:, h:, 3] = 1; return T


if __name__ == '__main__':
    h = 512; m = recorta('mata'); m = [np.dstack([np.clip(e[..., :3] ** .72 * [.90, .93, .72], 0, 1), e[..., 3]]) for e in m]
    salva(folha([tufo(m, h, .36, 17, 1), tufo(m, h, .36, 17, 2), tufo(m, h, .33, 20, 3)], casca(0, h, h, 1.25, (1.05, .98, .9))), 'arvore_mata')
    i = recorta('ipe'); i = [np.dstack([np.clip(e[..., :3] ** .88 * [.93, 1.07, .60], 0, 1), e[..., 3]]) for e in i]
    salva(folha([tufo(i, h, .27, 26, 4), tufo(i, h, .27, 24, 5), tufo(i, h, .25, 30, 6)], casca(0, h, h, .85, (1., .95, .9))), 'arvore_ipe', sat=1.12)
    a = recorta('araucaria'); a = [np.dstack([np.clip(e[..., :3] ** .64 * [.84, 1.04, .80], 0, 1), e[..., 3]]) for e in a]; C = []
    for k in range(2): T = np.zeros((h, h, 4)); poe(T, a[k], h / 2, h / 2, h * .97); C.append(T)
    T = np.zeros((h, h, 4)); [poe(T, a[k % 4], h / 2 + np.cos(t) * h * .20, h / 2 + np.sin(t) * h * .20, h * .52, np.degrees(-t) - 90, 1.05) for k, t in enumerate(np.arange(7) * 2 * np.pi / 7)]; poe(T, a[2], h / 2, h / 2, h * .50, 0, 1.18); C.append(T)   # visto de cima
    salva(folha(C, casca(1, h, h, 1.35, (.80, .95, 1.08)) * .5 + np.array([.40, .29, .22]) * .5), 'arvore_araucaria')
    b = recorta('arbusto', True); b = [np.dstack([np.clip(e[..., :3] ** .85 * [.88, .90, .78], 0, 1), e[..., 3]]) for e in b]; fl = max(b, key=lambda e: ((e[..., 0] > .6) & (e[..., 1] < .45) & (e[..., 3] > .5)).sum()); vs = [e for e in b if e is not fl]
    salva(folha([tufo(vs, h, .46, 11, 7), tufo(vs, h, .46, 11, 8), tufo(vs + [fl], h, .46, 12, 9)], casca(0, h, h, 1.1)), 'arvore_arbusto')
    p = recorta('palma'); N = 1024; T = np.zeros((N, N, 4))
    for k in range(2): q = p[k]; s = 1010 / q.shape[1]; poe(T, np.dstack([np.clip(q[..., :3] ** .86 * [1.0, 1.04, .85], 0, 1), q[..., 3]]), N / 2, 150 + 300 * k, 1010)
    o = [np.dstack([np.clip(e[..., :3] * [.95, .72, .5], 0, 1), e[..., 3]]) for e in i]; U = tufo(o, 400, .30, 16, 11, 1.); T[610:1010, 600:1000] = U; T = margem(T); T[606:, :520, :3] = casca(2, 520, N - 606, 1.0, (1., .97, .90)); T[606:, :520, 3] = 1; salva(T, 'arvore_palmeira')
