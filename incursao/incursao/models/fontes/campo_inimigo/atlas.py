"""Monta o atlas dos acampamentos: cor, relevo e aspereza/metal. Uso: python atlas.py <pasta de saída>"""
import sys, os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from ladrilhos import L, COLUNAS, LINHAS
AQUI, SAIDA, N, M = os.path.dirname(os.path.abspath(__file__)), sys.argv[1], 960, 32
T = N + 2 * M  # lado de um ladrilho no atlas


def emenda(a, k=64):
    """Cruza cada borda com a oposta, para repetir sem costura."""
    for eixo in (0, 1):
        a = np.moveaxis(a, eixo, 0); n = len(a) - k
        w = np.linspace(0, 1, k).reshape(-1, *[1] * (a.ndim - 1)); w = w * w * (3 - 2 * w)
        b = a[:n].copy(); b[:k] = a[:k] * w + a[n:] * (1 - w)
        a = np.moveaxis(b, 0, eixo)
    return a


cor = np.zeros((LINHAS * T, COLUNAS * T, 3), 'f4'); rel = cor.copy(); orm = cor.copy()
def ladrilho(i):
    nome, foto, tom, sat, metros, aspero, metal, fundo = L[i]
    im = Image.open(f'{AQUI}/tex/{foto}.jpg'); a = np.asarray(im, 'f4') / 255
    a = emenda(a, len(a) // 9) if foto not in ('anel', 'painel') else a; a = np.asarray(Image.fromarray((a * 255).astype('uint8')).resize((N, N), 3), 'f4') / 255
    luz = a @ [.3, .59, .11]
    largo = np.asarray(Image.fromarray(gaussian_filter(np.asarray(Image.fromarray(luz.astype('f4')).resize((60, 60), 4)), 8, mode='wrap')).resize((N, N), 3)); a = a * (luz.mean() / largo)[..., None] ** (.7 if foto not in ('anel', 'painel') else 0)  # sem manchas grandes que se repetem
    cinza = (a @ [.3, .59, .11])[..., None]; a = cinza + (a - cinza) * sat
    c = np.clip(a * tom, 0, 1)
    h = (gaussian_filter(luz, .8, mode='wrap') * 5 + gaussian_filter(luz, 3.5, mode='wrap') * 9) * fundo  # o grão e o relevo maior
    gx = np.roll(h, 1, 1) - np.roll(h, -1, 1); gy = np.roll(h, 1, 0) - np.roll(h, -1, 0)
    n = np.dstack([gx, -gy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    o = np.dstack([np.ones_like(luz), np.clip(aspero + (luz.mean() - luz) * .35, .04, 1), np.full_like(luz, metal)])
    y, x = i // COLUNAS * T, i % COLUNAS * T
    for alvo, t in ((cor, c), (rel, n * .5 + .5), (orm, o)):
        alvo[y:y + T, x:x + T] = np.pad(t, ((M, M), (M, M), (0, 0)), 'edge' if foto in ('anel', 'painel') else 'wrap')


with ThreadPoolExecutor(8) as ex: list(ex.map(ladrilho, range(len(L))))


def salva(a, nome, largo, **k): Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('uint8')).resize((largo, largo * LINHAS // COLUNAS), 3).save(f'{SAIDA}/{nome}', **k)
salva(cor, 'atlas.webp', 4096, quality=90, method=4); salva(rel, 'atlas_n.webp', 2048, quality=92, method=4); salva(orm, 'atlas_orm.webp', 1024, quality=90)
g = np.asarray(Image.open(f'{AQUI}/tex/sujeira.jpg').convert('L'), float) / 255; g = emenda(g, len(g) // 6)  # manchas grandes, em outra escala, por cima de tudo
g = np.clip((g - np.percentile(g, 1)) / (np.percentile(g, 97) - np.percentile(g, 1)), 0, 1) * .52 + .48
Image.fromarray((g * 255).astype('uint8')).resize((1024, 1024), 3).convert('RGB').save(f'{SAIDA}/sujeira.webp', quality=88)
