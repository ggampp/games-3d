"""Confere por números se os módulos emendam: as pontas dos dois lados têm de ter os mesmos vértices, cor e textura. python emenda.py"""
import json, struct, os
import numpy as np
M = os.path.dirname(os.path.abspath(__file__)) + '/../../../public/models/mundo/'
def le(k):
    b = open(M + k + '.glb', 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); o = b[28 + n:]; r = []
    def a(i): c = j['accessors'][i]; v = j['bufferViews'][c['bufferView']]; t = {5126: '<f4', 5121: 'u1'}[c['componentType']]; d = {'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[c['type']]; return np.frombuffer(o, t, c['count'] * d, v['byteOffset']).reshape(-1, d).astype(float)
    for m in j['meshes']:
        for p in m['primitives']: q = p['attributes']; r.append(np.concatenate([a(q['POSITION']), a(q['TEXCOORD_0']), a(q['COLOR_0'])[:, :3], np.full((j['accessors'][q['POSITION']]['count'], 1), p['material']), a(q['NORMAL'])], 1))
    return np.concatenate(r)
for k, e, h in (('gare_modulo', 2, 10), ('viaduto_arco', 2, 10), ('viaduto_pilar', 1, None)):
    v = le(k); lo, hi = v[:, e].min(), v[:, e].max(); o = [i for i in range(3) if i != e]; v = v[abs(v[:, 9 + e]) < .9]; A, B = v[abs(v[:, e] - lo) < 1e-3], v[abs(v[:, e] - hi) < 1e-3]; pior = [0, 0]; sem = 0
    for p, q in ((A, B), (B, A)):
        for w in p:
            c = q[(np.abs(q[:, o] - w[o]).max(1) < 2e-3) & (q[:, 8] == w[8]) & (q[:, 9:12] @ w[9:12] > .98)]
            if not len(c): sem += 1; continue
            du = (c[:, 3:5] - w[3:5]); du = np.abs(du - np.round(du)).max(1); dc = np.abs(c[:, 5:8] - w[5:8]).max(1); i = np.argmin(du * 200 + dc / 255); pior = [max(pior[0], du[i]), max(pior[1], dc[i])]
    print(k, f'de {lo:.3f} a {hi:.3f}; vertices na ponta', len(A), len(B), 'sem par', sem, 'maior salto de textura', round(pior[0], 3), 'de cor (0-255)', pior[1])
