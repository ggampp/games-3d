"""Desenha a carta da região de uma fase, com relevo real, nas cores do jogo:
  python versao/regiao.py <arquivo.hgt.gz> <lon> <lat> <saída.webp> [km] [x]
O .hgt.gz é o quadrado de 1 grau que contém o lugar (N00W068 vai de 0 a 1 N e de 68 a 67 O), de
https://s3.amazonaws.com/elevation-tiles-prod/skadi/N00/N00W068.hgt.gz. `km` é a largura; `x`, onde fica a
fase, de 0 (borda oeste) a 1. Precisa de numpy, scipy, matplotlib e pillow. O jogo só usa a imagem pronta."""
import gzip
import heapq
import io
import pathlib
import re
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.colors import LinearSegmentedColormap
from PIL import Image
from scipy.ndimage import binary_dilation, gaussian_filter, gaussian_filter1d, label, maximum_filter, minimum_filter, zoom

LARGO, ALTO, PASSO = 1600, 900, 30.87  # pixels da imagem; metros entre as alturas, perto do Equador

arq, lon, lat, saida = pathlib.Path(sys.argv[1]), float(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
km = float(sys.argv[5]) if len(sys.argv) > 5 else 16.0
fx = float(sys.argv[6]) if len(sys.argv) > 6 else 0.5
ns, a, we, o = re.match(r"([NS])(\d+)([EW])(\d+)", arq.name).groups()
sul, oeste = int(a) * (1 if ns == "N" else -1), int(o) * (1 if we == "E" else -1)
h = np.frombuffer(gzip.open(arq).read(), ">i2").reshape(3601, 3601).astype("f4")
cx, cy = (lon - oeste) * 3600, (sul + 1 - lat) * 3600
w, k = km * 1000 / PASSO, km * 1000 / PASSO * ALTO / LARGO
x0, y0 = round(cx - w * fx), round(cy - k / 2)
x1, y1 = round(x0 + w), round(y0 + k)
if min(x0, y0) < 0 or max(x1, y1) > 3600:
    sys.exit("a carta passa da borda do quadrado; mude km ou x")
crua = h[y0:y1 + 1, x0:x1 + 1]

# água larga: o radar a mede lisa. Da mancha lisa, cresce até a margem, enquanto o chão não sobe
lisa, n = label(maximum_filter(crua, 5) - minimum_filter(crua, 5) <= 1)
tam = np.bincount(lisa.ravel())
agua = np.zeros(crua.shape, bool)
for i in [i for i in range(1, n + 1) if tam[i] > 400]:
    nivel = np.median(crua[lisa == i])
    agua |= binary_dilation(lisa == i, iterations=4, mask=crua <= nivel + 3)

# igarapés: por onde a água escorre. Enche os buracos do relevo a partir das saídas (borda e rio) e soma o que desce
liso = gaussian_filter(crua, 1.6)
alt, larg = liso.shape
pai = np.full(alt * larg, -1)
cheio, ordem, visto = liso.copy(), [], agua.copy()
fila = [(liso[y, x], y * larg + x) for y in range(alt) for x in range(larg)
        if y in (0, alt - 1) or x in (0, larg - 1) or agua[y, x]]
visto[[0, -1], :] = visto[:, [0, -1]] = True
heapq.heapify(fila)
while fila:
    z, i = heapq.heappop(fila)
    ordem.append(i)
    y, x = divmod(i, larg)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            v, u = y + dy, x + dx
            if 0 <= v < alt and 0 <= u < larg and not visto[v, u]:
                visto[v, u] = True
                pai[v * larg + u] = i
                cheio[v, u] = max(liso[v, u], z + 1e-4)
                heapq.heappush(fila, (cheio[v, u], v * larg + u))
soma = np.ones(alt * larg)
for i in reversed(ordem):
    if pai[i] >= 0:
        soma[pai[i]] += soma[i]
area = soma * PASSO * PASSO / 1e6  # km² que escorrem por ali
print(f"alturas de {crua.min():.0f} a {crua.max():.0f} m, rio em {agua.mean() * 100:.0f}% da carta, maior igarapé com {area[~agua.ravel()].max():.0f} km²")

f = 5
t = zoom(gaussian_filter(crua, 2.2), f, order=3)
rio = zoom(gaussian_filter(agua.astype("f4"), 1.3), f, order=1) > 0.5
p = PASSO / f
gz, gx = np.gradient(t, p)
luz = np.clip((gx + gz) * 5.0, -0.42, 0.34)
lo, hi = np.percentile(t, [1, 99.7])
tom = LinearSegmentedColormap.from_list("jogo", ["#26382a", "#33492f", "#4a5a35", "#6a6a3d", "#8a7a48"])
cor = tom(np.clip((t - lo) / (hi - lo), 0, 1))[:, :, :3] * (1 + luz[:, :, None])
cor[rio] = (0.24, 0.39, 0.41)
fig = plt.figure(figsize=(LARGO / 100, ALTO / 100), dpi=100)
ax = fig.add_axes([0, 0, 1, 1])
ax.imshow(np.clip(cor, 0, 1), aspect="auto", interpolation="bilinear")
seco = np.ma.masked_where(rio, t)
passo = 10
niveis = np.arange(np.ceil(t.min() / passo) * passo, t.max(), passo)
finas, mestras = [n for n in niveis if n % 50], [n for n in niveis if n % 50 == 0]
if finas:
    ax.contour(seco, levels=finas, colors="#aeb87e", linewidths=0.7, alpha=0.45)
if mestras:
    ax.contour(seco, levels=mestras, colors="#d8d2a0", linewidths=1.3, alpha=0.7)
ax.contour(rio.astype("f4"), levels=[0.5], colors="#101a16", linewidths=1.6)
nasce = [i for i in ordem if area[i] >= 1.2 and not agua.ravel()[i]]
filhos = {pai[i] for i in nasce}
feito = set()
for i in sorted((i for i in nasce if i not in filhos), key=lambda i: -area[i]):  # de cada nascente até o rio
    linha = [i]
    while pai[linha[-1]] >= 0 and linha[-1] not in feito:
        feito.add(linha[-1])
        linha.append(pai[linha[-1]])
    if len(linha) < 12:
        continue
    y, x = np.divmod(np.array(linha), larg)
    lx, ly = (gaussian_filter1d(c.astype("f4"), 2.0, mode="nearest") * f for c in (x, y))
    for j in range(len(linha) - 1):
        ax.plot(lx[j:j + 2], ly[j:j + 2], color="#5b8c8c", alpha=0.85, solid_capstyle="round", linewidth=min(4.2, 0.7 + 0.42 * area[linha[j]] ** 0.5))
ax.set(xlim=(0, t.shape[1] - 1), ylim=(t.shape[0] - 1, 0))
ax.set_axis_off()
b = io.BytesIO()
fig.savefig(b)
Image.open(b).convert("RGB").save(saida, quality=86, method=6)
print(saida, pathlib.Path(saida).stat().st_size // 1024, "KB")
