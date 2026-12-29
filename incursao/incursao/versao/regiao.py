"""Desenha a carta da região de uma fase, com relevo real, nas cores do jogo:
  python versao/regiao.py <pasta dos .hgt.gz> <lon> <lat> <saída.webp> [km] [x] [rios.json]
A pasta tem os quadrados de 1 grau em volta do lugar (N00W068 vai de 0 a 1 N e de 68 a 67 O), de
https://s3.amazonaws.com/elevation-tiles-prod/skadi/N00/N00W068.hgt.gz. Perto da borda são dois ou quatro, que
o programa junta; se faltar algum, ele diz qual. `km` é a largura; `x`, onde fica a
fase, de 0 (borda oeste) a 1. `rios.json` vem de versao/rios.py: com ele entram os rios
mapeados, que o radar não vê quando são estreitos, e o programa sugere a linha `region` da fase, com os nomes. Precisa de numpy, scipy, matplotlib e pillow. O jogo só usa a imagem pronta."""
import gzip
import heapq
import io
import json
import math
import pathlib
import re
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.colors import LinearSegmentedColormap
from PIL import Image, ImageChops, ImageDraw
from scipy.ndimage import binary_dilation, gaussian_filter, gaussian_filter1d, label, maximum_filter, minimum_filter, zoom

LARGO, ALTO, PASSO = 1600, 900, 30.87  # pixels da imagem; metros entre as alturas, perto do Equador

pasta, lon, lat, saida = pathlib.Path(sys.argv[1]), float(sys.argv[2]), float(sys.argv[3]), sys.argv[4]
km = float(sys.argv[5]) if len(sys.argv) > 5 else 16.0
fx = float(sys.argv[6]) if len(sys.argv) > 6 else 0.5
w = km * 1000 / (PASSO * math.cos(math.radians(lat)))
k = km * 1000 / PASSO * ALTO / LARGO
# em passos de 1/3600 de grau, contados do canto noroeste do quadrado que contém a fase
oeste, norte = math.floor(lon), math.floor(lat) + 1
x0, y0 = round((lon - oeste) * 3600 - w * fx), round((norte - lat) * 3600 - k / 2)
x1, y1 = round(x0 + w), round(y0 + k)
canto = (x0, y0)
rios = json.load(open(sys.argv[7], encoding="utf8")) if len(sys.argv) > 7 else []


def quadrado(i, j):
    o, a = oeste + i, norte - 1 - j
    nome = f"{'N' if a >= 0 else 'S'}{abs(a):02d}{'E' if o >= 0 else 'W'}{abs(o):03d}.hgt.gz"
    if not (pasta / nome).exists():
        sys.exit("falta o quadrado " + nome)
    return np.frombuffer(gzip.open(pasta / nome).read(), ">i2").reshape(3601, 3601).astype("f4")


i0, i1, j0, j1 = x0 // 3600, x1 // 3600, y0 // 3600, y1 // 3600
h = np.zeros(((j1 - j0 + 1) * 3600 + 1, (i1 - i0 + 1) * 3600 + 1), "f4")
for j in range(j0, j1 + 1):
    for i in range(i0, i1 + 1):
        h[(j - j0) * 3600:(j - j0 + 1) * 3600 + 1, (i - i0) * 3600:(i - i0 + 1) * 3600 + 1] = quadrado(i, j)
x0, x1, y0, y1 = x0 - i0 * 3600, x1 - i0 * 3600, y0 - j0 * 3600, y1 - j0 * 3600
crua = h[y0:y1 + 1, x0:x1 + 1]
crua = np.where(crua < -100, np.median(crua), crua)  # falha do radar

# água larga: o radar a mede lisa. Da mancha lisa, cresce até a margem, enquanto o chão não sobe
lisa, n = label(maximum_filter(crua, 5) - minimum_filter(crua, 5) <= 1)
tam = np.bincount(lisa.ravel())
agua = np.zeros(crua.shape, bool)
for i in [i for i in range(1, n + 1) if tam[i] > 400]:
    nivel = np.median(crua[lisa == i])
    agua |= binary_dilation(lisa == i, iterations=4, mask=crua <= nivel + 3)

# rios mapeados: os lagos e os leitos largos como mancha, os outros cursos como linha
def ponto(p, vezes=1.0):
    return ((p[0] - oeste) * 3600 - canto[0]) * vezes, ((norte - p[1]) * 3600 - canto[1]) * vezes


VEZES = 4
mancha = Image.new("1", (crua.shape[1] * VEZES, crua.shape[0] * VEZES))
cursos = []
for t in rios:
    if t["camada"] == "water" and t["tipo"] == 3:
        uma = Image.new("1", mancha.size)
        for anel in t["pontos"]:  # anel dentro de anel é ilha
            outra = Image.new("1", mancha.size)
            if len(anel) > 2:
                ImageDraw.Draw(outra).polygon([ponto(p, VEZES) for p in anel], fill=1)
            uma = ImageChops.logical_xor(uma, outra)
        mancha = ImageChops.logical_or(mancha, uma)
    elif t["camada"] == "waterway" and t["tipo"] == 2:
        cursos += [(t["nome"], t["classe"], np.array([ponto(p) for p in l])) for l in t["pontos"] if len(l) > 1]
largo = agua | (np.asarray(mancha.convert("L").resize(crua.shape[::-1], Image.BOX)) > 110)
fio = Image.new("1", crua.shape[::-1])
for _, classe, l in cursos:
    if classe in ("river", "canal"):
        ImageDraw.Draw(fio).line([tuple(p) for p in l], fill=1)
agua = largo | np.asarray(fio)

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
rio = zoom(gaussian_filter(largo.astype("f4"), 1.3), f, order=1) > 0.5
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
def fora(l):
    """Os pedaços do curso que não passam por dentro de água larga, onde a linha do meio não se vê."""
    fino = np.concatenate([np.linspace(a, b, max(2, int(np.hypot(*(b - a))) + 1))[:-1] for a, b in zip(l[:-1], l[1:])] + [l[-1:]])
    ix = np.clip(np.rint(fino).astype(int), 0, [crua.shape[1] - 1, crua.shape[0] - 1])
    seco_ = ~largo[ix[:, 1], ix[:, 0]]
    for p in np.split(np.arange(len(fino)), np.flatnonzero(np.diff(seco_.astype(int))) + 1):
        if len(p) > 1 and seco_[p[0]]:
            yield fino[max(0, p[0] - 2):p[-1] + 3]


cursos_ = [(n, c, p) for n, c, l in cursos if c in ("river", "canal") for p in fora(l)]
for _, classe, l in cursos_:  # o rio mapeado, mais forte que o igarapé calculado
    ax.plot(l[:, 0] * f, l[:, 1] * f, color="#101a16", alpha=0.8, linewidth=6.6, solid_capstyle="round", solid_joinstyle="round")
for _, classe, l in cursos_:
    ax.plot(l[:, 0] * f, l[:, 1] * f, color="#4f8084", linewidth=4.2, solid_capstyle="round", solid_joinstyle="round")
ax.set(xlim=(0, t.shape[1] - 1), ylim=(t.shape[0] - 1, 0))
ax.set_axis_off()
b = io.BytesIO()
fig.savefig(b)
Image.open(b).convert("RGB").save(saida, quality=86, method=6)
print(saida, pathlib.Path(saida).stat().st_size // 1024, "KB")


# sugestão de nomes: rios no trecho mais longo e reto, cidades, e "Morros" no alto. Longe da área da missão e uns dos outros.
# Povoados, sítios e chácaras ficam de fora de propósito: são casas de gente de verdade, e as fases são inventadas.
AGUA = re.compile(r"(Rio|Igarapé|Paraná|Córrego|Ribeirão|Riacho|Furo|Lago|Canal) ")  # há rota de barco mapeada como se fosse rio


def cabe(nome, x, y, g, postos, folga=0.13):
    meio = len(nome) * 0.0056 + 0.012  # meia largura do texto na tela
    mx, my = meio * abs(math.cos(math.radians(g))) + 0.01, meio * 1.78 * abs(math.sin(math.radians(g))) + 0.05
    if not (mx < x < 1 - mx and my < y < 1 - my) or abs(x - fx) < 0.13 and -0.14 < y - 0.5 < 0.20:
        return False
    return all(((x - q[1]) ** 2 + ((y - q[2]) * 0.56) ** 2) ** 0.5 > folga for q in postos)


if len(sys.argv) > 7:
    tam_ = np.array([crua.shape[1] - 1, crua.shape[0] - 1])
    postos, trechos = [], {}
    for nome, classe, l in cursos:
        nome = (nome or "").replace("Río", "Rio")
        if AGUA.match(nome) and classe in ("river", "canal", "stream"):
            trechos.setdefault(nome, []).append(l / tam_)
    compr = lambda ls: sum(np.hypot(*(np.diff(l, axis=0) * [1, 0.5625]).T).sum() for l in ls)
    for nome, ls in sorted(trechos.items(), key=lambda a: (not a[0].startswith(("Rio", "Paraná")), -compr(a[1])))[:5]:
        melhor = None
        for l in ls:
            for i in range(0, len(l) - 1):
                j = i + 1
                while j < len(l) - 1 and np.hypot(*((l[j] - l[i]) * [1, 0.5625])) < 0.07:
                    j += 1
                d = (l[j] - l[i]) * [1, 0.5625]
                reto = np.hypot(*d)
                x, y = (l[i] + l[j]) / 2
                g = math.degrees(math.atan2(d[1], d[0]))
                g = g - 180 if g > 90 else g + 180 if g < -90 else g
                lado = np.array([math.sin(math.radians(g)), -math.cos(math.radians(g))]) * 0.024  # por cima da linha, não em cima dela
                x, y = x + lado[0], y + lado[1] / 0.5625
                if cabe(nome, x, y, g, postos):
                    nota = min(reto, 0.07) - abs(g) / 3000 - 0.02 * abs(y - 0.5)
                    if melhor is None or nota > melhor[0]:
                        melhor = (nota, x, y, g)
        if melhor:
            postos.append([nome, round(float(melhor[1]), 3), round(float(melhor[2]), 3), round(melhor[3], 1)])
    for t in rios:
        if t["camada"] == "place" and t["classe"] in ("city", "town") and t["nome"]:
            x, y = np.array(ponto(t["pontos"][0][0])) / tam_
            if cabe(t["nome"], x, y, 0.0, postos):
                postos.append([t["nome"], round(float(x), 3), round(float(y), 3), 0.0])
    if np.percentile(liso, 99.5) - np.percentile(liso, 10) > 95:
        alto_ = gaussian_filter(crua, 9)
        for i in np.argsort(-alto_.ravel())[::60]:
            y, x = np.unravel_index(i, alto_.shape)
            if alto_[y, x] < np.percentile(alto_, 90):
                break
            if cabe("Morros", x / tam_[0], y / tam_[1], 0.0, postos):
                postos.append(["Morros", round(x / tam_[0], 3), round(y / tam_[1], 3), 0.0])
                break
    print('"region": {"km": %.1f, "x": %s, "names": %s},' % (km, fx, json.dumps(postos, ensure_ascii=False)))
