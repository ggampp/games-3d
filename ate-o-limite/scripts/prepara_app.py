"""Ícones da página instalável e do aplicativo de Android, e a faixa que a TV mostra na lista de aplicativos.
Uso: python scripts/prepara_app.py   (depois de prepara_menu.py; usa originais/menu, fora do Git)"""
from PIL import Image, ImageDraw
import pathlib
from prepara_menu import recorta
R, UI = pathlib.Path('android/app/src/main/res'), pathlib.Path('public/ui'); T = pathlib.Path('artifacts/simbolo_grande.png'); T.parent.mkdir(exist_ok=True)
recorta('simbolo', 0, (T, 1400)); carro, logo = Image.open(T).convert('RGBA'), Image.open(UI / 'logo.webp').convert('RGBA')
def fundo(w, h):
    """Preto do jogo com a retícula amarela do pôster."""
    im = Image.new('RGBA', (w * 4, h * 4), (18, 19, 23, 255)); g = ImageDraw.Draw(im); p = max(8, h * 4 // 26)
    for y in range(p // 2, h * 4, p):
        for x in range(p // 2, w * 4, p): r = p * .15; g.ellipse((x - r, y - r, x + r, y + r), fill=(58, 48, 22, 255))
    return im.resize((w, h), Image.LANCZOS)
def poe(base, im, larg, dy=0.0):
    w = round(base.width * larg); q = im.resize((w, round(w * im.height / im.width)), Image.LANCZOS); base.alpha_composite(q, ((base.width - q.width) // 2, round((base.height - q.height) / 2 + dy * base.height))); return base
def salva(im, f): f = pathlib.Path(f); f.parent.mkdir(parents=True, exist_ok=True); im.save(f, optimize=True); print(f, im.size)
for n in (192, 512): salva(poe(fundo(n, n), carro, .8).convert('RGB'), UI / f'icone-{n}.png')
for d, k in (('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)):
    salva(poe(fundo(round(48 * k), round(48 * k)), carro, .92).convert('RGB'), R / f'mipmap-{d}/icone.png')
    salva(poe(Image.new('RGBA', (round(108 * k),) * 2, (0, 0, 0, 0)), carro, .6), R / f'mipmap-{d}/icone_frente.png')   # o Android corta fora do miolo de 66 em 108
for d, k in (('xhdpi', 1), ('xxxhdpi', 2)): salva(poe(fundo(320 * k, 180 * k), logo, .84).convert('RGB'), R / f'drawable-{d}/faixa_tv.png')
