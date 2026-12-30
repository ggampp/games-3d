"""Recorta folhagem e painéis pintados das fichas (originais/fichas, fora do Git) e monta public/texturas/folhagem.webp, 2048 x 1024.
Uso: python scripts/prepara_folhagem.py   Os retângulos daqui são os mesmos de src/render/rua.ts (LUGAR)."""
import numpy as np
from PIL import Image
from scipy import ndimage
W, H = 2048, 1024
abre = lambda n: Image.open(f'originais/fichas/{n}.png').convert('RGB')
def recorta(nome):
    a = np.asarray(abre(nome)).astype(float); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    fundo = (np.minimum(r, b) - g) > 55; m = ~fundo
    if nome != 'coqueiro_folha': m = ndimage.binary_opening(m, iterations=1)
    l, n = ndimage.label(m); m = l == 1 + np.argmax(ndimage.sum(m, l, range(1, n + 1))); m = ndimage.binary_erosion(m, iterations=1 if nome == 'coqueiro_folha' else 2)
    # A cor da folha mais próxima vaza para fora do recorte: a borda não fica rosa nem escura quando a imagem encolhe.
    i = ndimage.distance_transform_edt(~ndimage.binary_erosion(m, iterations=1), return_distances=False, return_indices=True); a = a[i[0], i[1]]
    y, x = np.where(m); q = np.s_[y.min():y.max() + 1, x.min():x.max() + 1]; return Image.fromarray(a[q].astype('uint8')), Image.fromarray((m[q] * 255).astype('uint8'))
tela = np.zeros((H, W, 4), 'uint8'); tela[..., :3] = (62, 104, 38)
def poe(nome, x, y, w, h, clara=.84):
    c, m = recorta(nome); c, m = c.resize((w, h), Image.LANCZOS), m.resize((w, h), Image.LANCZOS); q = np.s_[y:y + h, x:x + w]
    # A cor vaza também em volta do retângulo, para o encolhimento não puxar o fundo.
    e = np.pad(np.asarray(c), ((8, 8), (8, 8), (0, 0)), mode='edge'); y0, x0 = max(0, y - 8), max(0, x - 8); d = e[y0 - y + 8:, x0 - x + 8:][:H - y0, :W - x0]; tela[y0:y0 + d.shape[0], x0:x0 + d.shape[1], :3] = 255 * (d / 255) ** clara; tela[q][..., 3] = np.asarray(m)
def cola(im, x, y, w, h): e = np.pad(np.asarray(im.resize((w, h), Image.LANCZOS)), ((6, 6), (6, 6), (0, 0)), mode='edge'); tela[y - 6:y + h + 6, x - 6:x + w + 6, :3] = e; tela[y - 6:y + h + 6, x - 6:x + w + 6, 3] = 255
poe('folha_topo', 8, 8, 640, 640); poe('folha_lado', 8, 672, 1008, 340)
poe('oiti_copa', 1036, 10, 490, 306); poe('ipe_copa', 1546, 10, 492, 312, 1); poe('coqueiro_folha', 1036, 334, 1002, 412)
# Casca: riscos em pé, em dois tons.
R = np.random.default_rng(7); r = ndimage.gaussian_filter(R.random((640, 340)), (26, 2.2)); r = (r - r.min()) / np.ptp(r); cola(Image.fromarray((np.array([92, 78, 64]) + (r[..., None] ** 1.3) * np.array([62, 56, 48])).astype('uint8')), 672, 8, 340, 640)
# Painéis pintados: revistas da banca, cardápio do quiosque, arte e placa do ponto.
cola(abre('banca').crop((650, 783, 894, 940)), 1040, 764, 380, 246); cola(abre('quiosque').crop((1322, 742, 1452, 900)), 1440, 764, 180, 220); cola(abre('ponto').crop((984, 775, 1048, 895)), 1640, 764, 130, 246); cola(abre('ponto').crop((1318, 746, 1404, 851)), 1790, 764, 230, 246)
Image.fromarray(tela).save('public/texturas/folhagem.webp', quality=82, alpha_quality=90, method=6)
fundo = Image.new('RGB', (W, H), (150, 170, 200)); fundo.paste(Image.fromarray(tela[..., :3]), mask=Image.fromarray(tela[..., 3])); fundo.save('artifacts/folhagem.jpg', quality=88)
