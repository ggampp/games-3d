"""Ícones da página instalável, do programa de Windows e do aplicativo de Android, a partir do medalhão da locomotiva.
Uso: python scripts/app/icones.py"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

R = Path('android/app/src/main/res')
med = Image.open('public/arte/ui/med_trens.webp').convert('RGBA')
med = med.crop(med.getbbox())


def medalhao(n):
    q = med.resize((n, n), Image.LANCZOS)
    if n <= med.width:
        return q
    a = q.getchannel('A')
    q = q.convert('RGB').filter(ImageFilter.UnsharpMask(n / 150, 90, 2)).convert('RGBA')
    q.putalpha(a)
    return q


def fundo(n):
    """Esmalte verde da placa do jogo, mais claro no alto."""
    im = Image.new('RGBA', (n, n))
    g = ImageDraw.Draw(im)
    for y in range(n):
        k = y / n
        g.line((0, y, n, y), fill=(round(28 - 14 * k), round(96 - 36 * k), round(94 - 34 * k), 255))
    return im


def junta(base, k):
    n = round(base.width * k)
    q = medalhao(n)
    p = (base.width - n) // 2
    base.alpha_composite(q, (p, p))
    return base


def salva(im, f):
    f = Path(f)
    f.parent.mkdir(parents=True, exist_ok=True)
    im.save(f, optimize=True)
    print(f, im.size)


vazio = lambda n: Image.new('RGBA', (n, n), (0, 0, 0, 0))
for n in (192, 512):
    salva(junta(vazio(n), 0.98), f'public/icones/icone-{n}.png')
salva(junta(fundo(512), 0.78).convert('RGB'), 'public/icones/icone-inteiro-512.png')
salva(junta(fundo(180), 0.86).convert('RGB'), 'public/icones/icone-apple.png')
Path('windows/recursos').mkdir(parents=True, exist_ok=True)
junta(vazio(256), 0.98).save('windows/recursos/icone.ico', sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
for d, k in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)):
    salva(junta(vazio(round(48 * k)), 0.98), R / f'mipmap-{d}/icone.png')
    # O Android corta fora do miolo de 66 em 108.
    salva(junta(vazio(round(108 * k)), 0.6), R / f'mipmap-{d}/icone_frente.png')
    salva(fundo(round(108 * k)).convert('RGB'), R / f'mipmap-{d}/icone_fundo.png')
