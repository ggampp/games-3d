"""Põe no tamanho do jogo os três modelos da mata feitos no Meshy a partir das fichas do Muse: mata-pau, balseiro e árvore tombada.
Uso: python modelos.py <pasta dos .glb> <models>. Os originais, de 5 MB, não vão para o Git.
Origem no centro, na altura do chão: o que fica abaixo dela é o que se enterra, ou o que a água cobre."""
import io, json, pathlib, struct, sys
import numpy as np
from PIL import Image

src, out = map(pathlib.Path, sys.argv[1:3])
# nome: metros no lado maior, quanto da altura fica abaixo do chão, clareia, lado da textura
PECAS = {"matapau": (5.6, 0.04, 0.80, 1024), "balseiro": (7.6, 0.30, 0.78, 1024), "tombada": (11.0, 0.30, 0.80, 1024)}


def le(p):
    b = p.read_bytes(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); d = b[28 + n:]
    def a(i):
        c = j["accessors"][i]; v = j["bufferViews"][c["bufferView"]]; t = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[c["componentType"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[c["type"]]
        return np.frombuffer(d, t, c["count"] * k, v.get("byteOffset", 0) + c.get("byteOffset", 0)).reshape(-1, k)
    q = j["meshes"][0]["primitives"][0]; f = q["attributes"]; v = j["bufferViews"][j["images"][0]["bufferView"]]
    return a(f["POSITION"]).copy(), a(f["NORMAL"]).copy(), a(f["TEXCOORD_0"]).copy(), a(q["indices"]).ravel(), Image.open(io.BytesIO(d[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])).convert("RGB")


for nome, (lado, fundo, luz, S) in PECAS.items():
    v, n, uv, ix, im = le(src / (nome + ".glb"))
    lo, hi = v.min(0), v.max(0)
    v = (v - [(lo[0] + hi[0]) / 2, lo[1] + (hi[1] - lo[1]) * fundo, (lo[2] + hi[2]) / 2]) * (lado / (hi - lo).max())
    c = np.asarray(im.resize((S, S), Image.LANCZOS)).astype(float) * luz
    o = io.BytesIO(); Image.fromarray(c.clip(0, 255).astype("uint8")).save(o, "JPEG", quality=90)
    buf, vistas, acc = b"", [], []
    for a, t, ty, alvo in ((v, 5126, "VEC3", 34962), (n, 5126, "VEC3", 34962), (uv, 5126, "VEC2", 34962), (ix.astype("<u4"), 5125, "SCALAR", 34963)):
        d = a.astype("<f4" if t == 5126 else "<u4").tobytes(); vistas.append({"buffer": 0, "byteOffset": len(buf), "byteLength": len(d), "target": alvo}); buf += d
        acc.append({"bufferView": len(vistas) - 1, "componentType": t, "count": len(a), "type": ty, **({"min": a.min(0).tolist(), "max": a.max(0).tolist()} if len(acc) == 0 else {})})
    jb = o.getvalue(); vistas.append({"buffer": 0, "byteOffset": len(buf), "byteLength": len(jb)}); buf += jb + b"\0" * (-len(jb) % 4)
    g = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": nome, "mesh": 0}], "accessors": acc, "bufferViews": vistas, "buffers": [{"byteLength": len(buf)}],
         "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
         "materials": [{"name": nome, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.92}}], "textures": [{"source": 0}],
         "images": [{"name": nome + "_cor", "mimeType": "image/jpeg", "bufferView": 4}]}
    t = json.dumps(g).encode(); t += b" " * (-len(t) % 4)
    (out / (nome + ".glb")).write_bytes(struct.pack("<4sIIII", b"glTF", 2, 28 + len(t) + len(buf), len(t), 0x4E4F534A) + t + struct.pack("<II", len(buf), 0x004E4942) + buf)
    print(nome, v.min(0).round(2), v.max(0).round(2), len(ix) // 3, "triângulos", (28 + len(t) + len(buf)) // 1024, "KB")
