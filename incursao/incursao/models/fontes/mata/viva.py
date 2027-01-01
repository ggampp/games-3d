"""Junta em art/mata/viva.png as folhas da Amazônia feitas no Muse: uma folha de 2048 só, para o sub-bosque inteiro
sair com um material. Uso: python viva.py <pasta das imagens> <art/mata> [conferir.png]
Cada imagem é <nome>.png em fundo magenta. O lugar de cada uma é o de CELULAS, que scripts/folhagem.gd repete.
As superfícies (casca, barranco, folhiço, pedra) passam pelo mesmo tratamento de texturas.py."""
import sys, pathlib
import numpy as np
from PIL import Image
from scipy import ndimage as nd

src, out = map(pathlib.Path, sys.argv[1:3])
LADO = 2048
## nome: [x, y, largura, altura] na folha, e como recortar: "pe" centra no talo, "todo" usa a imagem inteira
CELULAS = {
    "ramo_c": (0, 0, 512, 512, "pe"), "ramo_d": (512, 0, 512, 512, "pe"), "leque": (1024, 0, 512, 512, "pe"), "trepadeira": (1536, 0, 512, 512, "todo"),
    "muda": (0, 512, 512, 512, "pe"), "epifita": (512, 512, 512, 512, "pe"), "galhada": (1024, 512, 512, 512, "todo"), "folhas_chao": (1536, 512, 512, 512, "todo"),
    "cortina": (0, 1024, 768, 1024, "todo"), "folha_larga": (768, 1024, 128, 512, "pronta"), "ramo_a": (768, 1536, 256, 512, "pronta"),
    "raizes": (1024, 1024, 1024, 512, "todo"),
    "palha": (1024, 1536, 256, 512, "pe"), "flor_heliconia": (1280, 1536, 256, 512, "pe"), "palma": (1536, 1536, 256, 512, "pronta"), "samambaia": (1792, 1536, 256, 512, "pronta"),
}
SOLTAS = {"galhada", "folhas_chao", "cortina", "raizes", "trepadeira"}  # de vários pedaços: nenhum se joga fora
FOLGA = 6


def recorta(p, nome, modo):
    a = np.asarray(Image.open(p).convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    rosa = np.minimum(r, b) - g
    fundo = np.median(rosa[:20])
    alfa = np.clip(1 - (rosa - 0.14 * fundo) / (0.34 * fundo), 0, 1)
    cheio = nd.binary_erosion(alpha_ok := alfa > 0.95, iterations=2)
    if nome in SOLTAS: # só os farelos saem
        lab, n = nd.label(alfa > 0.4)
        peso = np.bincount(lab.ravel(), minlength=n + 1); peso[0] = 0
        alfa = alfa * (peso[lab] > 260)
        cheio = nd.binary_erosion(alpha_ok, iterations=1)
    else:
        lab, n = nd.label(nd.binary_dilation(alfa > 0.5, iterations=3))
        alfa = alfa * (lab == np.argmax(np.bincount(lab.ravel())[1:]) + 1)
    if nome == "folhas_chao": # o gerador pôs uma folha de bordo, que não existe na Amazônia
        lab, n = nd.label(alfa > 0.4)
        alfa = alfa * (lab != np.argmax(np.bincount(lab.ravel())[1:]) + 1)
    idx = nd.distance_transform_edt(~(cheio & (alfa > 0.5)), return_distances=False, return_indices=True)
    a = a[idx[0], idx[1]]
    sobra = np.maximum(0, a[..., 2] - np.minimum(a[..., 0], a[..., 1]) * 0.80) # rosa refletido
    a[..., 2] -= sobra
    a[..., 0] = np.minimum(a[..., 0], np.maximum(a[..., 1] * (1.5 if nome in ("flor_heliconia", "palha", "galhada", "raizes", "folhas_chao") else 1.15), a[..., 0] - sobra)) if nome != "flor_heliconia" else a[..., 0]
    if nome == "raizes": # menos vermelha
        a = (a * 0.55 + a.mean(-1, keepdims=True) * 0.45) * np.array([1.12, 1.02, 0.90])
    ys, xs = np.where(alfa > 0.5)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    if modo == "pe":
        pe = xs[ys > y1 - (y1 - y0) * 0.02].mean()
        meia = max(pe - x0, x1 - pe)
        x0, x1 = int(pe - meia), int(pe + meia)
    vao = max(0, -x0, x1 - a.shape[1])
    if vao:
        a = np.pad(a, ((0, 0), (vao, vao), (0, 0)), mode="edge"); alfa = np.pad(alfa, ((0, 0), (vao, vao)))
        x0 += vao; x1 += vao
    print(f"{nome}: largura/altura {(x1 - x0) / (y1 - y0):.2f}, cheio {(alfa[y0:y1, x0:x1] > 0.5).mean():.2f}, cor {a[alfa > 0.5].mean(0).round()}")
    return np.dstack([a, alfa * 255])[y0:y1, x0:x1].astype(np.uint8)


folha = np.zeros((LADO, LADO, 4), np.uint8)
folha[..., :3] = (60, 74, 34) # fundo verde: de longe, a borda não puxa para o preto
for nome, (x, y, w, h, modo) in CELULAS.items():
    p = (out if modo == "pronta" else src) / (nome + ".png")
    if not p.exists():
        print("falta", nome); continue
    im = np.asarray(Image.open(p).convert("RGBA")) if modo == "pronta" else recorta(p, nome, modo)
    topo = 0 if nome in ("cortina", "raizes") else FOLGA # estas encostam no que as segura
    pe = 0 if modo != "todo" else FOLGA
    tam = (w - 2 * FOLGA, h - topo - pe)
    cor = Image.fromarray(im[..., :3]).resize(tam, Image.LANCZOS); al = Image.fromarray(im[..., 3]).resize(tam, Image.LANCZOS)
    folha[y:y + h, x:x + w, :3] = np.asarray(cor)[np.clip(np.arange(h) - topo, 0, tam[1] - 1)][:, np.clip(np.arange(w) - FOLGA, 0, tam[0] - 1)]
    folha[y + topo:y + topo + tam[1], x + FOLGA:x + FOLGA + tam[0], 3] = np.asarray(al)
# a cor da planta avança por baixo da borda transparente
duro = folha[..., 3] > 200
i = nd.distance_transform_edt(~duro, return_distances=False, return_indices=True)
perto = nd.binary_dilation(duro, iterations=10)
folha[..., :3] = np.where(perto[..., None], folha[i[0], i[1], :3], folha[..., :3])
Image.fromarray(folha).save(out / "viva.png", optimize=True)
if len(sys.argv) > 3:
    f = Image.fromarray(folha); q = Image.new("RGB", f.size, (120, 120, 150)); q.paste(f, (0, 0), f); q.resize((1024, 1024)).save(sys.argv[3])
