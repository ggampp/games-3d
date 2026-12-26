"""Desenha a bandeira do Brasil nas proporções da Lei 5.700: 20 x 14 módulos.
python models/fontes/cenario/bandeira.py   ->   art/texturas/bandeira.webp
As costuras (barra, losango e disco) já vêm no desenho; o vento e o brilho são do shader."""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).resolve().parents[3] / "art/texturas/bandeira.webp"
M = 306  # pixels por módulo, com sobra: reduz-se pela metade ou mais no fim
W, H = 20 * M, 14 * M
GREEN, YELLOW, BLUE, WHITE = (0, 122, 51), (255, 205, 0), (14, 46, 148), (244, 244, 238)

# x, y a partir do centro do disco (y para baixo) e grandeza de cada uma das 27 estrelas
SIZES = [0, 0.30, 0.27, 0.23, 0.18, 0.13]
STARS = [
    (1.06, -1.22, 1), (-2.99, -0.74, 1), (0.93, -0.18, 2), (-1.26, 0.00, 2), (-2.35, 0.38, 4), (0.02, 0.45, 2), (-2.69, 0.68, 1),
    (0.53, 0.80, 2), (-0.35, 0.81, 3), (-3.06, 1.05, 3), (-1.97, 1.11, 3), (-0.18, 1.16, 4), (2.52, 1.27, 1), (3.05, 1.32, 3),
    (-1.96, 1.37, 3), (0.03, 1.54, 1), (2.69, 1.64, 2), (-1.43, 1.82, 1), (2.34, 1.82, 3), (0.90, 1.95, 3), (1.27, 1.97, 3),
    (2.14, 1.99, 3), (1.91, 2.00, 3), (1.93, 2.31, 2), (1.10, 2.32, 2), (1.91, 2.70, 2), (0.02, 2.79, 5),
]


def px(x, y):
    return (W / 2 + x * M, H / 2 + y * M)


def circle(d, x, y, r, **k):
    a, b = px(x, y)
    d.ellipse([a - r * M, b - r * M, a + r * M, b + r * M], **k)


def stitches(d, pts, color, width=5, on=26, off=14):
    """Linha de costura: tracinhos ao longo de um caminho em pixels."""
    run = 0.0
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = math.hypot(x1 - x0, y1 - y0)
        at = 0.0
        while at < n:
            left = (on - run) if run < on else (on + off - run)
            step = min(max(left, 0.5), n - at)
            if run < on:
                a, b = at / n, (at + step) / n
                d.line([x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b], fill=color, width=width)
            at += step
            run = (run + step) % (on + off)


def ring(r):
    return [px(r * math.cos(a), r * math.sin(a)) for a in np.linspace(0, math.tau, 400)]


def lozenge(inset):
    x, y = 8.3 - inset * 1.86, 5.3 - inset * 1.19
    return [px(-x, 0), px(0, -y), px(x, 0), px(0, y), px(-x, 0)]


def main():
    im = Image.new("RGB", (W, H), GREEN)
    d = ImageDraw.Draw(im)
    d.polygon(lozenge(0), fill=YELLOW)
    circle(d, 0, 0, 3.5, fill=BLUE)
    # faixa: arco de raios 8 e 8,5 com centro dois módulos à esquerda, na barra de baixo
    band = Image.new("L", (W, H), 0)
    b = ImageDraw.Draw(band)
    circle(b, -2, 7, 8.5, fill=255)
    circle(b, -2, 7, 8.0, fill=0)
    disc = Image.new("L", (W, H), 0)
    circle(ImageDraw.Draw(disc), 0, 0, 3.5, fill=255)
    im.paste(WHITE, mask=Image.fromarray(np.minimum(np.asarray(band), np.asarray(disc))))
    # letras ao longo do arco, com o P no meio
    text = "ORDEM E PROGRESSO"
    font = ImageFont.truetype("arialbd.ttf", int(0.46 * M))
    mid = math.asin(2 / 8.25)
    at = [0.0]
    for a, b in zip(text, text[1:]):
        at.append(at[-1] + (0.30 if " " in a + b else 0.40))
    for ch, x in zip(text, at):
        if ch == " ":
            continue
        a = mid + (x - at[text.index("P")]) / 8.25
        tile = Image.new("L", (M, M), 0)
        ImageDraw.Draw(tile).text((M / 2, M / 2), ch, font=font, fill=255, anchor="mm")
        tile = tile.rotate(-math.degrees(a), resample=Image.BICUBIC)
        x, y = px(-2 + 8.25 * math.sin(a), 7 - 8.25 * math.cos(a))
        im.paste(GREEN, (int(x - M / 2), int(y - M / 2)), tile)
    for x, y, k in STARS:
        r = SIZES[k] / 2 * 1.12
        cx, cy = px(x, y)
        d.polygon([(cx + math.sin(n * math.pi / 5) * M * r * (1 if n % 2 == 0 else 0.40), cy - math.cos(n * math.pi / 5) * M * r * (1 if n % 2 == 0 else 0.40)) for n in range(10)], fill=WHITE)
    # costuras
    stitches(d, lozenge(0.10), (214, 168, 0))
    stitches(d, lozenge(-0.10), (0, 96, 40))
    stitches(d, ring(3.42), (8, 24, 88))
    stitches(d, ring(3.60), (216, 170, 0))
    for e in (0.16, 0.30):
        stitches(d, [px(-10 + e, -7 + e), px(10 - e, -7 + e), px(10 - e, 7 - e), px(-10 + e, 7 - e), px(-10 + e, -7 + e)], (0, 92, 38))
    im.resize((2048, 1434), Image.LANCZOS).save(OUT, quality=94, method=6)
    print(OUT, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    sys.exit(main())
