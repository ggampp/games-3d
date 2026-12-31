"""Traz os barcos da POC (games-3d/rio-amazonas/public/arte) para o jogo.
Uso: python traz.py <pasta com os .glb da POC> <models/rio>
- vira a proa para -Z, que é a frente no jogo;
- junta em uma malha só ("casco") tudo o que não se mexe; motor, hélice, volante e metralhadora seguem soltos;
- tira as peças que a POC guarda fora do barco (fuzil, caniço, chapéu);
- grava as texturas ao lado, para a placa as receber comprimidas. O material é montado em scripts/boat.gd."""
import io, json, struct, sys
import numpy as np
from PIL import Image

DE, PARA = sys.argv[1:3]
FORA = ('SM_Fuzil', 'SM_Canico', 'SM_Chapeu')
SOLTAS = {'SM_Motor_1': 'motor_1', 'SM_Motor_2': 'motor_2', 'SM_OutboardMotor': 'motor_1', 'SM_Roda': 'volante', 'SM_Metralha': 'metralha', 'SM_Helice_1': 'helice_1', 'SM_Helice_2': 'helice_2', 'SM_Propeller': 'helice_1'}
LADO = {'patrulha': (2048, 1024), 'inimiga': (2048, 1024), 'voadeira': (1024, 1024), 'canoa': (1024, 512), 'pesqueiro': (2048, 1024)}
TIPO = {5123: '<u2', 5125: '<u4', 5126: '<f4'}; LARGO = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}
VIRA = np.array([-1, 1, -1], 'f4')


def leva(nome):
    b = open(f'{DE}/{nome}.glb', 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]
    def le(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = np.dtype(TIPO[a['componentType']]); k = LARGO[a['type']]
        assert v.get('byteStride', t.itemsize * k) == t.itemsize * k
        return np.frombuffer(B, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    def malha(i):
        return [(p['material'], le(p['attributes']['POSITION']), le(p['attributes']['NORMAL']), le(p['attributes']['TEXCOORD_0']), le(p['indices']).ravel()) for p in j['meshes'][j['nodes'][i]['mesh']]['primitives']]
    nos = []  # nome, lugar, filho de, partes
    fixo = []
    def anda(i, base, dono):
        x = j['nodes'][i]; q = x.get('name', '')
        if q in FORA: return
        assert not x.get('rotation') and not x.get('scale') and not x.get('matrix'), q
        t = np.array(x.get('translation', [0, 0, 0]), 'f4')
        if q in SOLTAS:
            nos.append((SOLTAS[q], t * VIRA, dono, [(m, p * VIRA, k * VIRA, u, f) for m, p, k, u, f in malha(i)])); eu = len(nos) - 1
            for c in x.get('children', []): anda(c, np.zeros(3, 'f4'), eu)
            return
        partes = [(m, (p + base + t) * VIRA, k * VIRA, u, f) for m, p, k, u, f in malha(i)] if 'mesh' in x else []
        if dono is None: fixo.extend(partes)
        else: nos[dono][3].extend(partes)  # a alavanca vai com o motor
        for c in x.get('children', []): anda(c, base + t, dono)
    for i in j['scenes'][0]['nodes']: anda(i, np.zeros(3, 'f4'), None)
    nos.insert(0, ('casco', np.zeros(3), None, fixo)); nos = [(a, t, d if d is None else d + 1, p) for a, t, d, p in nos]
    views, corpo, acc = [], bytearray(), []
    def poe(d, alvo, tipo, comp, **k):
        corpo.extend(b'\0' * (-len(corpo) % 4)); views.append({'buffer': 0, 'byteOffset': len(corpo), 'byteLength': d.nbytes, 'target': alvo}); corpo.extend(d.tobytes()); acc.append({'bufferView': len(views) - 1, 'componentType': comp, 'count': len(d), 'type': tipo, **k}); return len(acc) - 1
    malhas, total = [], 0
    for q, t, d, partes in nos:
        prims = []
        for m in sorted({p[0] for p in partes}):
            de = [p for p in partes if p[0] == m]; soma = np.cumsum([0] + [len(p[1]) for p in de]); P, N, U = (np.concatenate([p[k] for p in de]).astype('<f4') for k in (1, 2, 3)); F = np.concatenate([p[4].astype('u4') + s for p, s in zip(de, soma)]).astype('<u4'); total += len(F) // 3
            prims.append({'attributes': {'POSITION': poe(P, 34962, 'VEC3', 5126, min=P.min(0).tolist(), max=P.max(0).tolist()), 'NORMAL': poe(N, 34962, 'VEC3', 5126), 'TEXCOORD_0': poe(U, 34962, 'VEC2', 5126)}, 'indices': poe(F, 34963, 'SCALAR', 5125), 'material': m})
        malhas.append({'name': f'{nome}_{q}', 'primitives': prims})
    N = [{'name': q, 'mesh': i, 'translation': [float(x) for x in t]} for i, (q, t, d, _) in enumerate(nos)]
    for i, (_, _, d, _) in enumerate(nos):
        if d is not None: N[d].setdefault('children', []).append(i)
    g = {'asset': {'version': '2.0', 'generator': 'incursao/traz.py'}, 'scene': 0, 'scenes': [{'nodes': [i for i, x in enumerate(nos) if x[2] is None]}], 'nodes': N, 'meshes': malhas, 'materials': [{'name': m['name'], 'doubleSided': True} for m in j['materials']], 'accessors': acc, 'bufferViews': views}
    corpo.extend(b'\0' * (-len(corpo) % 4)); g['buffers'] = [{'byteLength': len(corpo)}]; js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
    with open(f'{PARA}/{nome}.glb', 'wb') as a: a.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(corpo)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(corpo), 0x004E4942) + corpo)
    def foto(i):
        im = j['images'][j['textures'][i]['extensions']['EXT_texture_webp']['source']]; v = j['bufferViews'][im['bufferView']]; o = v.get('byteOffset', 0); return Image.open(io.BytesIO(B[o:o + v['byteLength']])).convert('RGB')
    for k, m in enumerate(j['materials']):
        fim = '' if k == 0 else f'_{k + 1}'; p = m['pbrMetallicRoughness']; a, c = LADO[nome]
        for q, i, l in (('cor', p['baseColorTexture']['index'], a), ('n', m['normalTexture']['index'], c), ('orm', p['metallicRoughnessTexture']['index'], c)):
            foto(i).resize((l, l), 1).save(f'{PARA}/{nome}{fim}_{q}.webp', quality=90, method=4)
    print(f'{nome:10s} {total} triângulos, peças: {", ".join(x[0] for x in nos)}')


for nome in LADO: leva(nome)
