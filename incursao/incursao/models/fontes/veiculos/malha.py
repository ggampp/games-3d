"""Leitura de um GLB de uma malha só e as partes soltas dela."""
import io, json, struct
import numpy as np
from PIL import Image


def ler(arq):
    """Vértices, normais, UV, faces e a imagem de cor."""
    b = open(arq, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); bo = 20 + n + 8
    def dado(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5125: '<u4', 5123: '<u2'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        o = bo + v.get('byteOffset', 0) + a.get('byteOffset', 0); return np.frombuffer(b, t, a['count'] * k, o).reshape(-1, k)
    p = j['meshes'][0]['primitives'][0]; at = p['attributes']
    im = j['bufferViews'][j['images'][0]['bufferView']]; o = bo + im.get('byteOffset', 0)
    return dado(at['POSITION']).astype(float), dado(at['NORMAL']).astype(float), dado(at['TEXCOORD_0']).astype(float), dado(p['indices']).reshape(-1, 3).astype(int), Image.open(io.BytesIO(b[o:o + im['byteLength']])).convert('RGB')


def soltas(v, ix):
    """Número da parte solta de cada face: o que não divide vértice (no espaço) com o resto."""
    _, w = np.unique(np.round(v, 5), axis=0, return_inverse=True); w = w.ravel()[ix]; pai = np.arange(w.max() + 1)
    def raiz(a):
        while pai[a] != a: pai[a] = pai[pai[a]]; a = pai[a]
        return a
    for a, b, c in w:
        x, y, z = raiz(a), raiz(b), raiz(c); pai[y] = x; pai[raiz(z)] = raiz(x)
    r = np.array([raiz(a) for a in w[:, 0]]); _, r = np.unique(r, return_inverse=True); return r
