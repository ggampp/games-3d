"""python folha_arvores.py pasta saida.png"""
import sys, json, os
from PIL import Image, ImageDraw, ImageFont
A = os.path.dirname(os.path.abspath(__file__)); D = json.load(open(A + '/../../../public/models/mundo/pecas.json')); S, sai = sys.argv[1:3]; K = ['mata', 'ipe', 'araucaria', 'palmeira', 'arbusto']; Q = 420; im = Image.new('RGB', (Q * 5, Q * 3 + 34), (28, 26, 24)); d = ImageDraw.Draw(im); f = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 18)
for i, k in enumerate(K):
    n = 'arvore_' + k; m = D[n]; d.text((i * Q + 6, Q * 3 + 4), f"{n}: {m['w']:.1f} x {m['h']:.1f} x {m['d']:.1f} m, {m['tris']} tri", font=f, fill=(234, 223, 198))
    for j, v in enumerate(('lado', '35', 'cima')): im.paste(Image.open(f'{S}/{n}_{v}.jpg').resize((Q - 4, Q - 4), Image.LANCZOS), (i * Q, j * Q))
im.save(sai)
