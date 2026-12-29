"""Junta as prévias do Sculta numa folha só. Uso: python scripts/folha_carros.py id id ..."""
import sys
from PIL import Image, ImageDraw
ids = sys.argv[1:]
f = Image.new('RGB', (1500, 500 * ((len(ids) + 1) // 2)), 'white')
for i, n in enumerate(ids):
    p = Image.open(f'artifacts/carros/{n}.png').convert('RGB')
    x, y = (i % 2) * 750, (i // 2) * 500
    f.paste(p.crop((500, 500, 1000, 1000)), (x, y))
    f.paste(p.crop((500, 0, 1000, 500)).resize((250, 250)), (x + 500, y))
    f.paste(p.crop((0, 0, 500, 500)).resize((250, 250)), (x + 500, y + 250))
    ImageDraw.Draw(f).text((x + 40, y + 10), n, fill='red')
f.save('artifacts/folha.png')
