"""Ícones do celular, tirados da onça da logo, e a imagem de abertura: python versao/celular/icones.py (na pasta do projeto)."""
import pathlib
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FORA = pathlib.Path(__file__).parent
logo = Image.open("art/menu/logo.webp").convert("RGBA")
cara = logo.crop((425, 0, 1065, 436)) # acima das letras


def fundo(lado: int) -> Image.Image:
    f = Image.new("RGB", (lado, lado), (10, 16, 8))
    luz = Image.new("L", (lado, lado), 0)
    ImageDraw.Draw(luz).ellipse([lado * 0.08, -lado * 0.05, lado * 0.92, lado * 0.85], fill=255)
    luz = luz.filter(ImageFilter.GaussianBlur(lado * 0.16))
    return Image.composite(Image.new("RGB", (lado, lado), (58, 70, 26)), f, luz)


def onca(lado: int, largura: float, meio: float) -> Image.Image:
    """A cara numa folha vazia; embaixo ela se perde no escuro."""
    w = round(lado * largura)
    c = cara.resize((w, round(w * cara.height / cara.width)), Image.LANCZOS)
    some = Image.new("L", c.size, 255)
    d = ImageDraw.Draw(some)
    for y in range(c.height):
        d.line([(0, y), (c.width, y)], fill=round(255 * min(1.0, (c.height - y) / (c.height * 0.14))))
    c.putalpha(Image.composite(c.getchannel("A"), Image.new("L", c.size, 0), some))
    f = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    f.alpha_composite(c, ((lado - w) // 2, max(0, round(lado * meio - c.height / 2))))
    return f


grande = fundo(1024).convert("RGBA")
grande.alpha_composite(onca(1024, 1.0, 0.52)) # a Apple corta os cantos sozinha
grande.convert("RGB").save(FORA / "ios_1024.png", optimize=True)
grande.resize((192, 192), Image.LANCZOS).convert("RGB").save(FORA / "android_192.png", optimize=True)
onca(432, 0.72, 0.50).save(FORA / "android_frente_432.png", optimize=True) # o Android só garante o miolo, de 264
fundo(432).save(FORA / "android_fundo_432.png", optimize=True)

# a abertura: o jogo leva alguns segundos para montar a base, e até lá é isto que se vê
capa = Image.open("art/capa_amazonia.webp").convert("RGB")
k = max(1920 / capa.width, 1080 / capa.height)
capa = capa.resize((round(capa.width * k), round(capa.height * k)), Image.LANCZOS)
x, y = (capa.width - 1920) // 2, round((capa.height - 1080) * 0.12)
capa = capa.crop((x, y, x + 1920, y + 1080))
escuro = Image.linear_gradient("L").rotate(90).resize((1920, 1080)).point(lambda v: round(v * 0.85))
capa = Image.composite(Image.new("RGB", capa.size, (2, 10, 5)), capa, escuro).convert("RGBA")
w = 760
capa.alpha_composite(logo.resize((w, round(w * logo.height / logo.width)), Image.LANCZOS), (150, 250))
letra = ImageFont.truetype("fontes/texto.ttf", 40)
ImageDraw.Draw(capa).text((150 + w / 2, 790), "Preparando a base...", font=letra, fill=(237, 230, 204), anchor="mm")
capa.convert("RGB").save(FORA / "abertura.png", optimize=True)
