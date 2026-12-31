"""Monta, sombreia, confere e grava. blender -b --factory-startup -P constroi.py -- id [id...]
Saída: public/models/mundo/<id>.glb e a linha do id em public/models/mundo/pecas.json"""
import sys, os, json
A = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, A); sys.dont_write_bytecode = True
import numpy as np
from malha import *
import malha
RAIZ = os.path.abspath(A + '/../../..'); SAI = RAIZ + '/public/models/mundo'; os.makedirs(SAI, exist_ok=True)
J = lambda n: open(f'{A}/tex/{n}.jpg', 'rb').read()
CEN = {'Pedra': dict(tex='pedra', rough=.92), 'Tijolo': dict(tex='tijolo', rough=.92), 'Cantaria': dict(tex='cantaria', rough=.9), 'Estacao': dict(tex='estacao', rough=.62), 'Vidro': dict(tex='vidro', rough=.18, dupla=True), 'Foco': dict(tex='foco', rough=.25, emissivo=[.55, .55, .55])}
LIMITE = dict(tunel_portal=3500, gare_modulo=4500, gare_ponta=2500, abrigo=1500, viaduto_arco=1200, viaduto_pilar=200, sinal=900, litorina=9000, litorina_lod=1200, carro_serra=8000, carro_serra_lod=1200, **{'arvore_' + k: 900 for k in ('mata', 'ipe', 'araucaria', 'palmeira', 'arbusto')})


def viradas(partes):
    """raio de fora para dentro: uma face é virada quando, dos dois lados dela, só o avesso está livre"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    P = np.concatenate([np.array(o.p) + o.origem for o in partes]); b = BVHTree.FromPolygons([Vector(v) for v in P.reshape(-1, 3)], [(i, i + 1, i + 2) for i in range(0, len(P) * 3, 3)]); g = np.random.default_rng(1); D = g.standard_normal((40, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True); mau = []
    for i, t in enumerate(P):
        n = np.cross(t[1] - t[0], t[2] - t[0]); n /= np.linalg.norm(n); c = t.mean(0); liv = [0, 0]
        for d in D:
            s = d @ n
            if abs(s) < .1: continue
            if b.ray_cast(Vector(c + n * np.sign(s) * .004), Vector(d), 60)[0] is None: liv[0 if s > 0 else 1] += 1
        if liv[1] > 6 and liv[0] == 0: mau.append((i, np.round(c, 2).tolist(), np.round(n, 2).tolist()))
    return mau


def normais(partes):
    r = 0
    for o in partes:
        for P, N in zip(o.p, o.n): r += int((N @ np.cross(P[1] - P[0], P[2] - P[0]) < 0).any())
    return r


def main(ids):
    for k in ids:
        if k.startswith(('litorina', 'carro_serra')): import trem; partes, op, mats, sem = trem.monta(k)
        elif k.startswith('arvore'): import arvores; partes, op, mats = arvores.monta(k); sem = False
        else: import cenario; partes, op = getattr(cenario, k)(); mats = {n: {**m, 'tex': J(m['tex'])} for n, m in CEN.items()}; sem = False
        v, nn = ([], 0) if k.startswith('arvore') else (viradas(partes), normais(partes))   # folha tem os dois lados
        if op is not None: sombra(partes, **op)
        m = grava(f'{SAI}/{k}.glb', partes, mats, k, cor=not k.startswith('arvore')); kb = os.path.getsize(f'{SAI}/{k}.glb') // 1024
        arq = f'{SAI}/pecas.json'; d = json.load(open(arq)) if os.path.exists(arq) else {}; d[k] = {q: m[q] for q in ('w', 'h', 'd', 'tris')}; json.dump(d, open(arq, 'w'), indent=1)
        print('@@', k, m, kb, 'KB', 'mats', sorted({x for o in partes for x in o.m}), 'viradas', len(v), v[:6], 'normais contra', nn, 'ACIMA DO LIMITE' if m['tris'] > LIMITE[k] else 'ok', {o.nome: o.tris() for o in partes})


if __name__ == '__main__': main(sys.argv[sys.argv.index('--') + 1:])
