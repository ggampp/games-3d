"""Folha de conferência: cada foto com o nome e os números. python folha.py pasta_das_fotos saida.png"""
import sys, json, os
from PIL import Image, ImageDraw, ImageFont
A = os.path.dirname(os.path.abspath(__file__)); D = json.load(open(A + '/../../../public/models/mundo/pecas.json')); S, sai = sys.argv[1:3]
L = [('tunel', 'tunel_portal'), ('tunel_perto', 'tunel_portal'), ('viaduto', 'viaduto_arco viaduto_pilar'), ('viaduto_perto', 'viaduto_arco viaduto_pilar'), ('gare', 'gare_modulo gare_ponta'), ('gare_dentro', 'gare_modulo gare_ponta'), ('gare_lado', 'gare_modulo'), ('gare_frente', 'gare_ponta'), ('abrigo', 'abrigo'), ('sinal', 'sinal'), ('litorina', 'litorina'), ('litorina_baixo', 'litorina'), ('carro', 'carro_serra'), ('carro_ponta', 'carro_serra'), ('litorina_lod', 'litorina_lod'), ('carro_lod', 'carro_serra_lod')]
W, H = 800, 507; c = 3; l = -(-len(L) // c); im = Image.new('RGB', (W * c, (H + 34) * l), (28, 26, 24)); d = ImageDraw.Draw(im); f = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 19)
for i, (n, ids) in enumerate(L):
    x, y = i % c * W, i // c * (H + 34); im.paste(Image.open(f'{S}/{n}.jpg').resize((W - 4, H)), (x, y)); d.text((x + 8, y + H + 3), '   '.join(f"{k}: {D[k]['w']:.2f} x {D[k]['h']:.2f} x {D[k]['d']:.2f} m, {D[k]['tris']} tri" for k in ids.split()), font=f, fill=(234, 223, 198))
os.makedirs(os.path.dirname(os.path.abspath(sai)), exist_ok=True); im.save(sai)
