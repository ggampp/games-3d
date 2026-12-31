"""Recorta os oito medalhões das obras de cidade (folha 4 x 2 gerada no ElevenLabs).
Uso: python scripts/mundo/recorta_obras.py <folha.png>"""
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

im = Image.open(sys.argv[1]).convert('RGBA')
px = np.asarray(im).astype(int)
# A folha pode vir com fundo transparente ou, na cópia de visualização, branco.
a = (px[..., 3] > 40) & (px[..., :3].min(-1) < 236)
lab, n = ndimage.label(ndimage.binary_closing(a, iterations=2))
bs = [(s[1].start, s[0].start, s[1].stop, s[0].stop) for s in ndimage.find_objects(lab) if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) > 30000]
assert len(bs) == 8, len(bs)
bs.sort(key=lambda b: b[1])
ids = ['casas', 'predios', 'torres', 'comercio', 'praca', 'escola', 'mercado', 'fabrica']
for b, i in zip(sorted(bs[:4]) + sorted(bs[4:]), ids):
    c = im.crop(b)
    if i == 'escola':
        # A torrinha veio com uma cruz, que é de capela: some no esmalte.
        w, h = c.size
        x0, x1, y0, y1 = round(w * .455), round(w * .545), round(h * .185), round(h * .262)
        q = np.asarray(c).copy()
        q[y0:y1, x0:x1] = q[y0:y1, x0 - (x1 - x0) - 4:x0 - 4]
        c = Image.fromarray(q)
    c = c.resize((192, 192), Image.LANCZOS)
    m = Image.new('L', (768, 768), 0)
    ImageDraw.Draw(m).ellipse((12, 12, 755, 755), fill=255)
    c.putalpha(Image.fromarray(np.minimum(np.asarray(c.getchannel('A')), np.asarray(m.resize((192, 192), Image.LANCZOS)))))
    c.save(f'public/arte/ui/med_{i}.webp', quality=90, method=6)
    print(i, b)
