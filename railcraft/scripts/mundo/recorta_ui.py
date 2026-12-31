"""Recorta as folhas da interface (geradas no ElevenLabs) em peças prontas para o CSS.
Uso: python scripts/mundo/recorta_ui.py <pasta com os PNG crus>"""
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

SRC, OUT = sys.argv[1], 'public/arte/ui'
def load(n):
    return Image.open(f'{SRC}/{n}.png').convert('RGBA')
def boxes(im, least=4000):
    a = np.asarray(im)[..., 3] > 40
    lab, n = ndimage.label(ndimage.binary_dilation(a, iterations=3))
    out = []
    for s in ndimage.find_objects(lab):
        h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
        if h * w > least: out.append((s[1].start, s[0].start, s[1].stop, s[0].stop))
    return out
def save(im, n, q=90):
    im.save(f'{OUT}/{n}.webp', quality=q, method=6); print(n, im.size)

def sheet(name, cols, ids):
    im = load(name); bs = boxes(im, 40000)
    assert len(bs) == len(ids), (name, len(bs))
    bs.sort(key=lambda b: (b[1] + b[3]) / 2)
    rows = [sorted(bs[i:i + cols]) for i in range(0, len(bs), cols)]
    for b, i in zip([b for r in rows for b in r], ids):
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2; r = max(b[2] - b[0], b[3] - b[1]) / 2
        c = im.crop((round(cx - r), round(cy - r), round(cx + r), round(cy + r))).resize((192, 192), Image.LANCZOS)
        # Só o disco: tira qualquer resto de sombra em volta.
        m = Image.new('L', (768, 768), 0); ImageDraw.Draw(m).ellipse((6, 6, 761, 761), fill=255)
        a = np.minimum(np.asarray(c.getchannel('A')), np.asarray(m.resize((192, 192), Image.LANCZOS)))
        c.putalpha(Image.fromarray(a)); save(c, f'med_{i}')
sheet('medalhoes1', 3, ['construir', 'linhas', 'trens', 'cidades', 'financas', 'missoes'])
sheet('medalhoes2', 4, ['parada', 'estacao', 'terminal', 'trilhos', 'remover', 'mapa', 'camera', 'som', 'menu', 'apito', 'freio', 'maquinista'])

def crop(name, width, out=None):
    im = load(name); bs = boxes(im); b = (min(q[0] for q in bs), min(q[1] for q in bs), max(q[2] for q in bs), max(q[3] for q in bs))
    c = im.crop(b); c = c.resize((width, round(c.height * width / c.width)), Image.LANCZOS)
    if out is None: save(c, name)
    return c
crop('console', 1200)
crop('relogio', 1100)
p = crop('placa', 720)
# Placa vinho: a mesma, com o esmalte trocado e o latão preservado.
a = np.asarray(p).astype(float); teal = np.clip((np.maximum(a[..., 1], a[..., 2]) - a[..., 0] - 12) / 40, 0, 1)[..., None]
lum = a[..., :3].mean(-1, keepdims=True); wine = np.clip(lum * np.array([1.72, .36, .44]) + np.array([14, 0, 4]), 0, 255)
b = a.copy(); b[..., :3] = a[..., :3] * (1 - teal) + wine * teal; save(Image.fromarray(b.astype('uint8')), 'placa_vinho')

im = load('botoes'); bs = sorted([q for q in boxes(im, 100000)], key=lambda q: q[1])
for q, n in zip(bs, ['vinho', 'verde', 'creme', 'latao']):
    c = im.crop(q); save(c.resize((round(c.width * 108 / c.height), 108), Image.LANCZOS), f'botao_{n}')
im = load('cabine'); bs = sorted(boxes(im, 20000))
g = im.crop(bs[0]); save(g.resize((420, 420), Image.LANCZOS), 'mostrador')
l = im.crop(bs[1]); save(l.resize((round(l.width * 300 / l.height), 300), Image.LANCZOS), 'alavanca')

# Papel: miolo do bilhete com a moldura vermelha, sem as perfurações (elas são feitas no CSS).
im = load('bilhete'); a = np.asarray(im).astype(int); red = (a[..., 0] - a[..., 1] > 60) & (a[..., 0] > 120) & (a[..., 1] < 110) & (a[..., 3] > 200)
xs = np.where(red.sum(0) > red.shape[0] * .4)[0]; ys = np.where(red.sum(1) > red.shape[1] * .4)[0]
m = 34; box = (xs.min() - m, ys.min() - m, xs.max() + m, ys.max() + m); c = im.crop(box); print('moldura', box, c.size)
bg = Image.new('RGBA', c.size, (222, 196, 152, 255)); bg.alpha_composite(c); c = bg.convert('RGB')
w = 640; c = c.resize((w, round(c.height * w / c.width)), Image.LANCZOS)
# Clareia para o texto escuro ler bem.
q = np.asarray(c).astype(float); q = 255 - (255 - q) * np.where(q[..., :1] - q[..., 1:2] > 60, 1, .56); Image.fromarray(q.astype('uint8')).save(f'{OUT}/papel.jpg', quality=88); print('papel', c.size)
q2 = Image.fromarray(q.astype('uint8')).crop((90, 120, 90 + 400, 120 + 400)); q2.save(f'{OUT}/papel_liso.jpg', quality=86)
