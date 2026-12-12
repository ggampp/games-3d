#!/usr/bin/env python3
"""Otimiza os GLBs gerados pelo Muse para uso no jogo.

Os GLBs crus trazem texturas grandes (10-16 MB por peça). Este script:
  - guarda o original em generated_models/_raw/<id>.glb (fora do git);
  - descarta bufferViews não referenciados;
  - reduz a textura de cor para 1024 px (512 px nas peças pequenas e LODs) em JPEG
    e as demais (normal, rugosidade) para 512/256 px;
  - regrava public/models/<id>.glb e public/models/manifest.json.

Uso: python scripts/optimize_models.py
"""
import io
import json
import os
import shutil
import struct
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DST = os.path.join(ROOT, "public", "models")
RAW = os.path.join(ROOT, "generated_models", "_raw")

SMALL = {"arbusto", "rocha", "cerca", "poste", "banco", "placa", "carro"}
RAW_THRESHOLD = 3_000_000  # acima disso o arquivo em public/models ainda é o cru


def pad4(n: int) -> int:
    return (4 - n % 4) % 4


def reencode(data: bytes, size: int, quality: int) -> tuple:
    img = Image.open(io.BytesIO(data))
    has_alpha = img.mode in ("RGBA", "LA") and img.getchannel("A").getextrema()[0] < 250
    if max(img.size) > size:
        img.thumbnail((size, size), Image.LANCZOS)
    out = io.BytesIO()
    if has_alpha:
        img.convert("RGBA").save(out, "PNG", optimize=True)
        return out.getvalue(), "image/png"
    img.convert("RGB").save(out, "JPEG", quality=quality)
    return out.getvalue(), "image/jpeg"


def image_roles(js: dict, base_size: int) -> dict:
    textures = js.get("textures", [])
    roles = {}
    other = max(256, base_size // 2)
    for img in js.get("images", []):
        if "bufferView" in img:
            roles[img["bufferView"]] = (other, 82)
    for mat in js.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        if "baseColorTexture" in pbr:
            src = textures[pbr["baseColorTexture"]["index"]].get("source")
            if src is not None and "bufferView" in js["images"][src]:
                roles[js["images"][src]["bufferView"]] = (base_size, 84)
    return roles


def optimize(src_path: str, dst_path: str, base_size: int) -> tuple:
    data = open(src_path, "rb").read()
    magic, _ver, _total = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67, "não é GLB"
    clen, _ct = struct.unpack("<II", data[12:20])
    js = json.loads(data[20:20 + clen])
    bin_off = 20 + clen
    blen, _bt = struct.unpack("<II", data[bin_off:bin_off + 8])
    bin0 = bin_off + 8
    old_bin = data[bin0:bin0 + blen]

    def bv_bytes(idx: int) -> bytes:
        bv = js["bufferViews"][idx]
        off = bv.get("byteOffset", 0)
        return old_bin[off:off + bv["byteLength"]]

    referenced = set()
    for acc in js.get("accessors", []):
        if "bufferView" in acc:
            referenced.add(acc["bufferView"])
        sparse = acc.get("sparse", {})
        for part in ("indices", "values"):
            if part in sparse:
                referenced.add(sparse[part]["bufferView"])
    for img in js.get("images", []):
        if "bufferView" in img:
            referenced.add(img["bufferView"])

    roles = image_roles(js, base_size)
    mimes = {}
    new_bin = bytearray()
    remap = {}
    new_views = []
    for idx, bv in enumerate(js["bufferViews"]):
        if idx not in referenced:
            continue
        if idx in roles:
            raw, mime = reencode(bv_bytes(idx), *roles[idx])
            mimes[idx] = mime
        else:
            raw = bv_bytes(idx)
        new_bin += b"\x00" * pad4(len(new_bin))
        view = dict(bv)
        view["byteOffset"] = len(new_bin)
        view["byteLength"] = len(raw)
        remap[idx] = len(new_views)
        new_views.append(view)
        new_bin += raw

    for acc in js.get("accessors", []):
        if "bufferView" in acc:
            acc["bufferView"] = remap[acc["bufferView"]]
        sparse = acc.get("sparse", {})
        for part in ("indices", "values"):
            if part in sparse:
                sparse[part]["bufferView"] = remap[sparse[part]["bufferView"]]
    for img in js.get("images", []):
        if "bufferView" in img:
            old = img["bufferView"]
            img["bufferView"] = remap[old]
            img["mimeType"] = mimes.get(old, img.get("mimeType", "image/png"))
    js["bufferViews"] = new_views
    js["buffers"][0]["byteLength"] = len(new_bin)

    tris = 0
    for mesh in js.get("meshes", []):
        for prim in mesh.get("primitives", []):
            if "indices" in prim:
                tris += js["accessors"][prim["indices"]]["count"] // 3

    js_bytes = json.dumps(js, separators=(",", ":")).encode("utf-8")
    js_bytes += b" " * pad4(len(js_bytes))
    bin_bytes = bytes(new_bin) + b"\x00" * pad4(len(new_bin))
    total = 12 + 8 + len(js_bytes) + 8 + len(bin_bytes)
    with open(dst_path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(js_bytes), 0x4E4F534A))
        f.write(js_bytes)
        f.write(struct.pack("<II", len(bin_bytes), 0x004E4942))
        f.write(bin_bytes)
    return len(data), total, tris


def main() -> int:
    os.makedirs(RAW, exist_ok=True)
    names = sorted(f[:-4] for f in os.listdir(DST) if f.endswith(".glb"))
    for name in names:
        path = os.path.join(DST, name + ".glb")
        raw = os.path.join(RAW, name + ".glb")
        if os.path.getsize(path) > RAW_THRESHOLD or not os.path.exists(raw):
            shutil.copyfile(path, raw)
        base = 512 if (name in SMALL or name.endswith("_lod")) else 1024
        before, after, tris = optimize(raw, path, base)
        print(f"{name:20s} {before / 1e6:6.1f} MB -> {after / 1e6:5.2f} MB  {tris:6d} tri")
    with open(os.path.join(DST, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump({"models": names}, f, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
