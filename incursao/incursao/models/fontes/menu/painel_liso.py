"""A chapa lisa do menu (art/menu/painel_liso.webp): a metade esquerda de painel.webp, sem folhas nem garras, espelhada até 2140
pontos, com os riscos do meio alisados para o espelho não aparecer. Rodar na pasta do jogo."""
from PIL import Image, ImageOps
import numpy as np, cv2
p = Image.open("art/menu/painel.webp").convert("RGBA")
a = p.crop((0, 0, 600, 740)); b = p.crop((130, 0, 600, 740)); m = ImageOps.mirror
o = Image.new("RGBA", (2140, 740))
for im, x in [(a, 0), (m(b), 600), (b, 1070), (m(a), 1540)]:
    o.paste(im, (x, 0))
c = np.array(o).astype(np.float32)
soft = cv2.GaussianBlur(c, (0, 0), sigmaX=150, sigmaY=2.5)
grain = c - cv2.GaussianBlur(c, (0, 0), 3)
grain = np.roll(np.clip(grain, -9, 9), 377, 1)
soft[..., :3] += grain[..., :3] * 0.7
x = np.arange(2140)
w = np.clip((np.minimum(x, 2139 - x) - 260) / 260, 0, 1)[None, :, None]
w = w * w * (3 - 2 * w)
Image.fromarray(np.clip(c * (1 - w) + soft * w, 0, 255).astype("uint8")).save("art/menu/painel_liso.webp", quality=90, method=6)
