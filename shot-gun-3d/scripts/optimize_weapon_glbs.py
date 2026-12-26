#!/usr/bin/env python3
"""Otimiza os GLBs gerados (generated_models/) para uso no jogo.

Os GLBs crus trazem um PNG orfao nao referenciado e texturas 2048x2048,
somando ~10 MB por arma. Este script:
  - descarta bufferViews nao referenciados por accessors/imagens;
  - reduz a textura base para 1024px JPEG q80 e o normal map para 512px JPEG q85;
  - remonta o GLB em public/assets/models/weapons/<id>.glb.

Uso: python scripts/optimize_weapon_glbs.py
"""
import io
import json
import os
import struct
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "generated_models")
DST = os.path.join(ROOT, "public", "assets", "models", "weapons")

# Pasta gerada -> id da arma no catalogo (src/weapons/catalog.ts)
WEAPONS = {
    "call_01a255fb55cd71759d52f72c1f7d095a": "bullet",
    "call_01a255fd50f87566a907a33e59876131": "shotgun",
    "call_01a255fe795f76578b16d19a194b1884": "rifle",
    "call_01a255ff7b057184a1451f5c204882e2": "bomb",
    "call_01a25601c22c7697b12b052ffd86aa04": "laser",
    "call_01a25602f506775aba204a0e449051b5": "machinegun",
    "call_01a2560455317420bec20cbd6f4c6a66": "hook",
    "call_01a25605616d7255bdaf453a2e726430": "detonator",
}

BASE_SIZE, BASE_Q = 1024, 80
NORMAL_SIZE, NORMAL_Q = 512, 85


def pad4(n: int) -> int:
    return (4 - n % 4) % 4


def reencode(data: bytes, size: int, quality: int) -> bytes:
    img = Image.open(io.BytesIO(data)).convert("RGB")
    if max(img.size) > size:
        img.thumbnail((size, size), Image.LANCZOS)
    out = io.BytesIO()
    img.save(out, "JPEG", quality=quality)
    return out.getvalue()


def image_roles(js: dict) -> dict:
    """bufferView -> (tamanho, qualidade) conforme o uso no material."""
    textures = js.get("textures", [])
    roles = {}
    for mat in js.get("materials", []):
        pbr = mat.get("pbrMetallicRoughness", {})
        if "baseColorTexture" in pbr:
            src = textures[pbr["baseColorTexture"]["index"]]["source"]
            roles[js["images"][src]["bufferView"]] = (BASE_SIZE, BASE_Q)
        if "normalTexture" in mat:
            src = textures[mat["normalTexture"]["index"]]["source"]
            roles[js["images"][src]["bufferView"]] = (NORMAL_SIZE, NORMAL_Q)
    return roles


def optimize(src_path: str, dst_path: str) -> tuple:
    data = open(src_path, "rb").read()
    magic, _ver, _total = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67, "nao e GLB"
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

    roles = image_roles(js)
    new_bin = bytearray()
    remap = {}
    new_views = []
    for idx, bv in enumerate(js["bufferViews"]):
        if idx not in referenced:
            continue
        raw = reencode(bv_bytes(idx), *roles[idx]) if idx in roles else bv_bytes(idx)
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
            img["bufferView"] = remap[img["bufferView"]]
            img["mimeType"] = "image/jpeg"
    js["bufferViews"] = new_views
    js["buffers"][0]["byteLength"] = len(new_bin)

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
    return len(data), total


def main() -> int:
    os.makedirs(DST, exist_ok=True)
    missing = []
    for folder, wid in WEAPONS.items():
        src = os.path.join(SRC, folder, "mesh.glb")
        if not os.path.exists(src):
            missing.append(wid)
            continue
        before, after = optimize(src, os.path.join(DST, wid + ".glb"))
        print(f"{wid:11s} {before / 1e6:6.2f} MB -> {after / 1e6:5.2f} MB")
    if missing:
        print("faltando:", ", ".join(missing), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
