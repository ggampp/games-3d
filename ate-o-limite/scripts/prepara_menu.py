"""Prepara os desenhos do menu (originais/menu, fora do Git) para o jogo: recorta a logo do fundo cinza e pinta as pinceladas, que o jogo usa como máscara de qualquer cor.
Uso: python scripts/prepara_menu.py   -> public/ui e site/entrada"""
from PIL import Image
import numpy as np, pathlib, shutil
from scipy import ndimage as nd
O, S = pathlib.Path('originais/menu'), pathlib.Path('public/ui'); S.mkdir(parents=True, exist_ok=True)
def recorta(n, larg, *saidas):
    a = np.array(Image.open(O / f'{n}.png').convert('RGB')).astype(float); b = np.concatenate([a[:30].reshape(-1, 3), a[-30:].reshape(-1, 3)]).mean(0)
    d = np.abs(a - b).max(2); cinza = d < 12; perto = nd.uniform_filter(cinza.astype(float), 13)
    # Onde o cinza do fundo aparece entre riscos e pontos, a tinta é translúcida; no miolo do desenho nada é.
    alfa = np.clip((d - 9) / 44, 0, 1); alfa[perto < .1] = 1; alfa[perto > .985] = 0; alfa[:14] = alfa[-14:] = 0; alfa[:, :14] = alfa[:, -14:] = 0
    r, k = nd.label(alfa > .15); tam = nd.sum(alfa > .15, r, range(k + 1)); alfa[(tam < 14)[r] & (r > 0)] = 0
    q = np.clip((a - b * (1 - alfa[..., None])) / np.maximum(alfa[..., None], .05), 0, 255); im = Image.fromarray(np.dstack([np.where(alfa[..., None] > 0, q, 0), alfa * 255]).astype('uint8'), 'RGBA')
    im = im.crop(im.getchannel('A').point(lambda v: 255 * (v > 20)).getbbox())
    for f, w in saidas: im.resize((w, round(w * im.height / im.width)), Image.LANCZOS).save(f, quality=90, method=6) if str(f).endswith('webp') else im.resize((w, round(w * im.height / im.width)), Image.LANCZOS).save(f)
    print(n, im.size)
def salva(n, al, q=70):
    im = Image.new('RGBA', al.shape[::-1], (0, 0, 0, 0)); im.putalpha(Image.fromarray((np.clip(al, 0, 1) * 255).astype('uint8'))); im.save(S / f'{n}.webp', quality=q, method=6, alpha_quality=80); print(n, im.size)
def mascara(n, larg):
    g = Image.open(O / f'{n}.png').convert('L'); g = g.resize((larg, round(larg * g.height / g.width)), Image.LANCZOS); salva(n, (235 - np.array(g).astype(float)) / 200)
def cerdas(h, w, incl, semente, fio=150, grosso=1.3):
    """Rastro de pincel seco: ruído esticado ao longo da pincelada, de 0 a 1 em cada ponto."""
    r = np.random.default_rng(semente); y, x = np.mgrid[0:h, 0:w].astype(float); v = y + x * incl; u = x - y * incl; H = int(h + w * abs(incl)) + 40; s = 0
    for g, L, p in ((grosso, fio, .5), (grosso * 4, fio * 2, .8), (grosso * 14, fio * 4, .9)):
        m = nd.gaussian_filter(r.random((H, w // 4 + 60)), (g, L / 4)); m = (m - m.mean()) / m.std(); s = s + p * nd.map_coordinates(m, [v, (u + h * abs(incl)) / 4], order=1, mode='reflect')
    return 1 / (1 + np.exp(-s * 1.5))
def pinceladas():
    h, w = 733, 1100; y, x = np.mgrid[0:h, 0:w].astype(float); c = cerdas(h, w, .22, 7, 260); borda = (x + y * .24 - 560) / 480   # tinta cheia até a metade; daí em diante só as cerdas mais carregadas
    salva('pincelada', np.clip((c - np.clip(borda, -.2, 1.05)) * 9 + .5, 0, 1) * np.clip((w - 6 - x) / 60, 0, 1))
    h, w = 200, 1000; y, x = np.mgrid[0:h, 0:w].astype(float); c = cerdas(h, w, 0, 21, 170, 1.1); lado = np.maximum((150 - x) / 150, (x - w + 250) / 250); alto = np.maximum((26 + 9 * np.sin(x * .021) - y) / 14, (y - h + 26 + 8 * np.sin(x * .017 + 2)) / 14)
    salva('faixa', np.clip((c - np.clip(np.maximum(lado, alto * .7), -.2, 1.05)) * 9 + .5, 0, 1))
    h, w = 230, 1100; y, x = np.mgrid[0:h, 0:w].astype(float); d = np.abs(y - h / 2); z = (x + d * .62) % 46; b = ((d < 88) & (z > 11) & (np.abs(d - 30) > 4) & (np.abs(d - 60) > 4)) | ((d < 4))   # blocos em V, com sulcos
    c = cerdas(h, w, 0, 33, 120, 1.2); f = np.clip(x / 1100, 0, 1) ** 1.6 * 1.02; ruido = nd.gaussian_filter(np.random.default_rng(5).random((h, w)), 1.4); ruido = (ruido - ruido.mean()) / ruido.std()
    salva('marca_pneu', nd.gaussian_filter(b.astype(float), .8) * np.clip((c + ruido * .07 - f) * 7 + .5, 0, 1))
if __name__ == '__main__':
    recorta('logo_v2', 0, (S / 'logo.webp', 1000), ('site/entrada/logo.webp', 900)); recorta('simbolo', 0, (S / 'simbolo.webp', 256), ('site/entrada/icone.png', 96), (S / 'icone.png', 96))
    pinceladas(); mascara('respingo', 700)
    for n in ('album', 'festa', 'opcoes'):
        f = O / f'fundo_{n}.png'
        if f.exists(): Image.open(f).convert('RGB').resize((1600, 900), Image.LANCZOS).save(S / f'fundo_{n}.webp', quality=76, method=6)
    for n in ('pincelada', 'marca_pneu', 'respingo'): shutil.copy(S / f'{n}.webp', 'site/entrada/')
    print({p.name: p.stat().st_size // 1024 for p in S.iterdir()})
