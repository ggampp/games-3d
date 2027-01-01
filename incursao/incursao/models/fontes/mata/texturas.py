"""Prepara as texturas da mata geradas no Muse. Uso: python texturas.py <pasta das imagens> <art/mata>
Superfícies: tira a emenda e gera <id>_n.png (R e G = relevo, B = altura). Folhagem: recorta o fundo magenta."""
import sys, pathlib
import numpy as np
from PIL import Image
from scipy import ndimage as nd

src, out = map(pathlib.Path, sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
SURF = {"folhico": 2.2, "musgo": 1.8, "lama": 1.6, "casca_escura": 2.6, "casca_clara": 1.2, "casca_palmeira": 2.0, "rocha": 2.6, "cascalho": 2.0,
        "casca_liquen": 1.3, "barranco": 2.4, "folhico_b": 2.2, "pedra_musgo": 2.4}
TONE = {"cascalho": (0.50, (0.80, 0.84, 0.90)), "rocha": (0.15, (0.95, 0.95, 0.93)),
        "barranco": (0.52, (0.88, 0.80, 0.70)), "folhico_b": (0.0, (1.28, 1.14, 0.98)), "pedra_musgo": (0.15, (1.25, 1.22, 1.15))}  # quanto perde de cor, e a cor que multiplica
CUT = {"ramo_a": (512, 512), "ramo_b": (512, 512), "palma": (256, 512), "samambaia": (256, 512),
       "folha_larga": (128, 512), "embauba": (256, 256), "bambu": (256, 256), "capim": (512, 256)}
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=%s
mipmaps/generate=true
process/fix_alpha_border=true
detect_3d/compress_to=0
"""


def find(name):
    hits = [p for p in src.glob(name + ".*") if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp")]
    return hits[0] if hits else None


def save(arr, name, hq=False):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(out / (name + ".png"), optimize=True)
    cfg = out / (name + ".png.import")
    if not cfg.exists():
        cfg.write_text(IMPORT % ("true" if hq else "false"))


def flat(a, sigma):  # iluminação igual em toda a imagem
    low = np.stack([nd.gaussian_filter(a[..., i], sigma, mode="wrap") for i in range(3)], -1)
    return a * (a.mean((0, 1)) / np.maximum(low, 1)) ** 0.85


def seamless(a):  # mistura com a própria imagem deslocada; a emenda segue o claro-escuro
    n = a.shape[0]
    for ax in (0, 1):
        b = np.roll(a, n // 2, ax)
        t = np.abs(np.linspace(-1, 1, n))  # 1 na borda
        t = t[:, None] if ax == 0 else t[None, :]
        rough = nd.gaussian_filter(a.mean(-1), 2)
        rough = (rough - rough.mean()) / (rough.std() + 1e-3)
        k = np.clip((t - 0.72 + rough * 0.05) / 0.12, 0, 1)
        k = np.where(t > 0.97, 1, k)[..., None]
        a = a * (1 - k) + b * k
    return a


for name, force in SURF.items():
    p = find(name)
    if not p:
        print("falta", name); continue
    im = Image.open(p).convert("RGB")
    m = min(im.size)
    im = im.crop(((im.width - m) // 2, (im.height - m) // 2, (im.width + m) // 2, (im.height + m) // 2))
    a = np.asarray(im.resize((1024, 1024), Image.LANCZOS)).astype(float)
    a = seamless(flat(a, 90))
    if name in TONE:
        k, mul = TONE[name]
        a = (a * (1 - k) + a.mean(-1, keepdims=True) * k) * np.array(mul)
    g = a.mean(-1)
    h = 0.55 * nd.gaussian_filter(g, 1.2, mode="wrap") + 0.45 * nd.gaussian_filter(g, 5, mode="wrap")
    lo, hi = np.percentile(h, [1, 99])
    h = np.clip((h - lo) / (hi - lo), 0, 1)
    dx = nd.sobel(h, 1, mode="wrap") * force
    dy = nd.sobel(h, 0, mode="wrap") * force
    ln = np.sqrt(dx * dx + dy * dy + 1)
    save(a, name)
    save(np.stack([(-dx / ln * .5 + .5) * 255, (-dy / ln * .5 + .5) * 255, h * 255], -1), name + "_n", True)
    print(name, a.mean((0, 1)).round())

for name, size in CUT.items():
    p = find(name)
    if not p:
        print("falta", name); continue
    a = np.asarray(Image.open(p).convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    pink = np.minimum(r, b) - g  # quanto tem de magenta
    alpha = np.clip(1 - (pink - 25) / 60, 0, 1)
    solid = nd.binary_erosion(alpha > 0.95, iterations=2)
    if name != "capim":
        lab, n = nd.label(nd.binary_dilation(alpha > 0.5, iterations=3))
        big = np.argmax(np.bincount(lab.ravel())[1:]) + 1
        alpha = alpha * (lab == big)
    idx = nd.distance_transform_edt(~(solid & (alpha > 0.5)), return_distances=False, return_indices=True)
    a = a[idx[0], idx[1]]  # a cor da folha avança sob a borda, sem franja rosa
    spill = np.maximum(0, a[..., 2] - np.minimum(a[..., 0], a[..., 1]) * 0.75)  # rosa refletido nas folhas
    a[..., 2] -= spill
    a[..., 0] = np.minimum(a[..., 0], np.maximum(a[..., 1] * 1.15, a[..., 0] - spill))
    ys, xs = np.where(alpha > 0.5)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    if name in ("palma", "samambaia", "folha_larga", "ramo_a", "ramo_b", "bambu"):  # talo no centro da base
        foot = xs[ys > y1 - (y1 - y0) * 0.02].mean()
        half = max(foot - x0, x1 - foot)
        x0, x1 = int(foot - half), int(foot + half)
    pad = max(0, -x0, x1 - a.shape[1])
    if pad:
        a = np.pad(a, ((0, 0), (pad, pad), (0, 0)), mode="edge")
        alpha = np.pad(alpha, ((0, 0), (pad, pad)))
        x0 += pad; x1 += pad
    ratio = (x1 - x0) / (y1 - y0)
    rgb = Image.fromarray(a[y0:y1, x0:x1].astype(np.uint8)).resize(size, Image.LANCZOS)
    al = Image.fromarray((alpha[y0:y1, x0:x1] * 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    rgba = np.dstack([np.asarray(rgb), np.asarray(al)])
    if name != "capim":  # borda vazia: a folha não vaza na margem do cartão
        rgba[0, :, 3] = rgba[:, 0, 3] = rgba[:, -1, 3] = 0
    save(rgba, name)
    print(name, "largura/altura %.2f" % ratio, "cheio %.2f" % (np.asarray(al) > 127).mean(), rgba[rgba[..., 3] > 127][:, :3].mean(0).round())
