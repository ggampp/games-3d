"""Reduz os modelos de cidade e trens (Meshy, CC0) para uso no jogo.

Para cada id da TABELA: importa o GLB cru, gira a frente para +Z do glTF, põe em metros
reais com a base em y=0, tira o que não se vê de fora (interior e fundo), decima, abre uma
UV nova e assa a cor do modelo original na malha leve. Assar evita o borrão que a decimação
direta deixa quando a UV original é toda picada.

Uso:
  blender --background --factory-startup --python scripts/mundo/reduz_modelos.py -- [ids...]
Sem ids, processa todos. Entrada: generated_models/_raw/mundo/<id>.glb
Saída: public/models/mundo/<id>.glb, <id>_lod.glb e manifest.json
"""
import json
import math
import os
import subprocess
import sys
import tempfile
import time

import bmesh
import bpy
import numpy as np
import openvdb as vdb
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(os.path.dirname(AQUI))
CRUS = os.path.join(RAIZ, "generated_models", "_raw", "mundo")
SAIDA = os.path.join(RAIZ, "public", "models", "mundo")

# Medidas em metros: (largura X, altura Y, profundidade Z) no sistema do glTF.
# None = proporcional ao que foi dado. giro = graus em torno do eixo vertical.
# tri/tex = malha principal; lod = (triângulos, textura) ou None.
# opções: fundo = metros acrescentados atrás (prédios rasos demais);
#         casca / casca_lod = (tapa vãos de até 2x isto, tira lâminas de até 2x isto), em metros;
#         corta = caixa (x0,x1,y0,y1,z0,z1) em frações da caixa do modelo a remover.
PREDIO = dict(tri=1800, tex=1024, lod=(250, 256), casca=(0.12, 0.08), casca_lod=(1.3, 0.35))
CASA = dict(tri=1500, tex=512, lod=(250, 256), casca=(0.06, 0), casca_lod=(0.5, 0.15))
TORRE = dict(tri=2500, tex=1024, lod=(250, 256), casca_lod=(1.4, 0.4))
MARCO = dict(tri=5000, tex=1024, lod=(600, 256), casca_lod=(0.7, 0.1))
TREM = dict(tri=8500, tex=1024, lod=(1200, 512), giro=90, veic=True, casca_lod=(0.12, 0.03))
RUA = dict(tri=900, tex=256, lod=None, giro=90, veic=True, casca=(0.05, 0.02))

TABELA = {
    "torre_a": dict(TORRE, m=(None, 110, None)),
    "torre_b": dict(TORRE, m=(None, 95, None)),
    "torre_c": dict(TORRE, m=(None, 130, None)),
    "torre_d": dict(TORRE, m=(None, 100, None)),
    "torre_e": dict(TORRE, m=(None, 72, None)),
    "predio_a": dict(PREDIO, m=(None, 17.5, None)),
    "predio_b": dict(PREDIO, m=(None, 16.5, None)),
    "predio_c": dict(PREDIO, m=(None, 42, None), tri=3000),
    "predio_d": dict(PREDIO, m=(None, 15, None), fundo=5.0),
    "predio_e": dict(PREDIO, m=(None, 23, None)),
    "predio_f": dict(PREDIO, m=(None, 16.5, None)),
    "loja_a": dict(CASA, m=(10, None, None)),
    "loja_b": dict(CASA, m=(12, 10.2, None)),
    "loja_c": dict(CASA, m=(11, 10.2, None)),
    "casa_a": dict(CASA, m=(9, None, None)),
    "casa_b": dict(CASA, m=(9, 10, None)),
    "casa_c": dict(CASA, m=(11, None, None)),
    "casa_d": dict(CASA, m=(9, None, None)),
    "igreja": dict(MARCO, m=(None, 28, None)),
    "prefeitura": dict(MARCO, m=(36, None, 13)),
    "fabrica": dict(MARCO, m=(55, None, None)),
    "escola": dict(MARCO, m=(40, None, None), casca=(0.5, 0.05), casca_lod=(0.8, 0.1),
                   corta=[(0.42, 0.52, 0, 1, 0.86, 1)]),
    "mercado": dict(MARCO, m=(45, None, None)),
    "fazenda": dict(MARCO, m=(18, None, None), casca_lod=(0.5, 0), lod=(700, 256)),
    "estacao_grande": dict(MARCO, m=(60, None, None)),
    "farol": dict(MARCO, m=(None, 22, None), tri=2500),
    "vagao_creme": dict(TREM, m=(3.05, 4.3, 20), casca=(0.08, 0), casca_lod=(0.4, 0)),
    "carro_rapido": dict(TREM, m=(3.05, 4.1, 20)),
    "loco_diesel": dict(TREM, m=(3.05, 4.4, 16)),
    "loco_aerodinamica": dict(TREM, m=(3.05, 4.3, 18)),
    "trem_rapido": dict(TREM, m=(3.1, 3.95, 22)),
    "bonde": dict(TREM, m=(None, None, 9.5), tri=6500, casca=(0.03, 0.01), casca_lod=(0.35, 0)),
    "carro_a": dict(RUA, m=(2.0, 1.62, 4.3)),
    "carro_b": dict(RUA, m=(1.95, 1.5, 4.3)),
    "carro_c": dict(RUA, m=(1.95, None, 4.3)),
    "onibus": dict(RUA, m=(2.9, 3.3, 11)),
    "caminhao": dict(RUA, m=(2.8, None, 8)),
    "navio": dict(MARCO, m=(None, None, 70), giro=90, tri=5000, lod=(700, 256), veic=True),
    # Peças do jogo que já existiam em public/models, agora em metros e com frente em +Z.
    "estacao_pequena": dict(MARCO, m=(26, None, None), fonte="estacao", giro=90, casca=(0.15, 0)),
    "armazem": dict(MARCO, m=(24, None, None), fonte="armazem", tri=3500,
                    corta=[(0.925, 1, 0, 1, 0, 0.2), (0.61, 1, 0, 0.2, 0, 0.1)], casca=(0.15, 0)),
    "loco_serra": dict(TREM, m=(None, None, 15.5), giro=0, fonte="locomotiva", tri=9000),
    "loco_cafeeira": dict(TREM, m=(3.1, 4.2, 12.5), giro=0, fonte="locomotiva_vapor", tri=10000,
                          casca_lod=(0.12, 0)),
    "carro_antigo": dict(TREM, m=(3.05, None, 16.5), giro=0, fonte="carro_passageiros", tri=6000, lod=(900, 512)),
}
# Cada caixa é (x0,x1, y0,y1, z0,z1, R,G,B): o que estiver dentro dela fica dessa cor lisa.
# Letreiros, marcas, nomes de lugar e placas de carro que vinham nas texturas (metros, glTF).
APAGA = {
    "predio_a": [(8, 11, 6.6, 11.4, -1.3, 2.7, 148, 143, 137), (-11, -8, 6.6, 11.4, -2.7, 2.7, 148, 143, 137)],
    "estacao_grande": [(-4.4, 4.4, 17.72, 18.72, 0, 14, 5, 8, 45)],
    "fabrica": [(-2.95, 2.65, 13.82, 14.95, 0, 14, 206, 202, 196)],
    "mercado": [(-3.7, 3.8, 5.2, 6.05, 5, 16, 222, 120, 66)],
    "bonde": [c for lado in (1, -1) for c in (
        (*sorted((-0.77 * lado, -0.42 * lado)), 2.28, 2.62, *sorted((3.5 * lado, 5 * lado)), 14, 14, 14),
        (*sorted((-0.36 * lado, 0.35 * lado)), 2.31, 2.54, *sorted((3.5 * lado, 5 * lado)), 14, 14, 14),
        (-1.2, -0.45, 1.17, 1.34, *sorted((4.2 * lado, 5 * lado)), 141, 89, 28),
        (0.45, 1.2, 1.17, 1.34, *sorted((4.2 * lado, 5 * lado)), 141, 89, 28),
    )] + [(-1.3, 1.3, 0.85, 1.29, -0.2, 0.2, 141, 89, 28)],
    "onibus": [(-0.33, 0.16, 0.3, 0.54, 4, 6, 225, 225, 225), (-0.29, 0.19, 0.96, 1.22, -6, -4, 215, 215, 215)],
    "caminhao": [(-0.24, 0.24, 0.64, 0.82, -5, -3, 220, 220, 220)],
    "carro_b": [(-0.08, 0.07, 0.5, 0.66, 1, 3, 45, 45, 48), (-0.13, 0.14, 0.68, 0.85, -3, -1, 122, 122, 124)],
    "carro_c": [(-0.08, 0.08, 0.54, 0.7, 1, 3, 28, 28, 28), (-0.27, 0.27, 0.34, 0.49, 1, 3, 222, 222, 222),
                (-0.21, 0.21, 0.76, 0.9, -3, -1, 222, 222, 222), (-0.09, 0.09, 0.92, 1.06, -3, -1, 60, 6, 9)],
    "loco_diesel": [(0.08, 0.78, 2.07, 2.29, -9, -7, 224, 211, 184)],
}
VEICULOS = {k for k, v in TABELA.items() if v.get("veic")}


def tris_de(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def coords(me):
    a = np.empty(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def grava_coords(me, a):
    me.vertices.foreach_set("co", a.astype(np.float32).ravel())
    me.update()


def ativa(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def imagem_de_cor(mat):
    """A textura ligada ao Base Color (os GLBs trazem também normal, ORM e emissão)."""
    for n in mat.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            fila = [l.from_node for l in n.inputs["Base Color"].links]
            while fila:
                x = fila.pop()
                if x.type == "TEX_IMAGE":
                    return x.image
                fila += [l.from_node for e in x.inputs for l in e.links]
    return None


def importa(ident, cfg):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=(
        os.path.join(RAIZ, "public", "models", cfg["fonte"] + ".glb") if cfg.get("fonte")
        else os.path.join(CRUS, ident + ".glb")))
    malhas = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in malhas:
        mw = o.matrix_world.copy()
        o.parent = None
        o.data.transform(mw)
        o.matrix_world = Matrix()
    for o in list(bpy.context.scene.objects):
        if o not in malhas:
            bpy.data.objects.remove(o)
    ativa(malhas[0])
    for o in malhas:
        o.select_set(True)
    if len(malhas) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    me = ob.data
    if me.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()

    if cfg.get("corta"):
        c = coords(me)
        lo, hi = c.min(0), c.max(0)
        f = (c - lo) / (hi - lo)
        bm = bmesh.new()
        bm.from_mesh(me)
        fora = set()
        for x0, x1, y0, y1, z0, z1 in cfg["corta"]:
            m = ((f >= (x0, y0, z0)) & (f <= (x1, y1, z1))).all(1)
            fora |= set(np.nonzero(m)[0].tolist())
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index in fora], context="VERTS")
        bm.to_mesh(me)
        bm.free()

    # Blender: X = X do glTF, Y = -Z do glTF, Z = Y do glTF. Frente do jogo = -Y daqui.
    c = coords(me)
    g = math.radians(cfg.get("giro", 0))
    if g:
        c = c @ np.array([[math.cos(g), math.sin(g), 0], [-math.sin(g), math.cos(g), 0], [0, 0, 1]])
    lo, hi = c.min(0), c.max(0)
    d = hi - lo
    larg, alt, prof = cfg["m"]
    pedido = np.array([larg or 0, prof or 0, alt or 0], float)
    esc = np.where(pedido > 0, pedido / d, 0)
    livre = esc[esc > 0]
    # eixo sem medida acompanha o comprimento dado (ou a única medida)
    base = esc[1] if (cfg.get("veic") and esc[1] > 0) else livre[0]
    esc = np.where(esc > 0, esc, base)
    c = (c - lo) * esc
    if cfg.get("fundo"):
        meio = c[:, 1].max() * 0.6
        c[c[:, 1] > meio, 1] += cfg["fundo"]
    lo, hi = c.min(0), c.max(0)
    c -= np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]])
    grava_coords(me, c)
    return ob


def decima(ob, alvo):
    """Troca a malha pela versão simplificada (meshoptimizer via node, em simplifica.mjs)."""
    me = ob.data
    if tris_de(me) <= alvo:
        return
    me.calc_loop_triangles()
    idx = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", idx)
    pos = coords(me)
    with tempfile.TemporaryDirectory() as t:
        fp, fi, fo = (os.path.join(t, n) for n in ("p", "i", "o"))
        pos.tofile(fp)
        idx.astype(np.uint32).tofile(fi)
        r = subprocess.run(["node", os.path.join(AQUI, "simplifica.mjs"), fp, fi, fo, str(alvo)],
                           capture_output=True, text=True, cwd=RAIZ)
        if r.returncode:
            raise RuntimeError(r.stderr[-800:])
        print(ob.name, r.stdout.strip(), flush=True)
        novo = np.fromfile(fo, np.uint32).astype(np.int64)
    usados, inv = np.unique(novo, return_inverse=True)
    nova = bpy.data.meshes.new(me.name + "_s")
    nova.from_pydata(pos[usados].tolist(), [], inv.reshape(-1, 3).tolist())
    nova.validate()
    nova.update()
    ob.data = nova


def limpa(ob, tam):
    """Tira o fundo encostado no chão, o que está escondido por dentro e as migalhas."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.normal_update()
    bvh = BVHTree.FromBMesh(bm)
    # direções espalhadas na esfera (espiral de Fibonacci)
    dirs = []
    N = 48
    for i in range(N):
        z = 1 - 2 * (i + 0.5) / N
        r = math.sqrt(1 - z * z)
        a = i * 2.399963
        dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    dirs = [d for d in dirs if d.z > -0.35]
    eps = tam * 1e-3
    chao = tam * 0.004
    fora = []
    for f in bm.faces:
        n = f.normal
        if n.length < 0.5:
            fora.append(f)
            continue
        if n.z < -0.8 and all(v.co.z < chao for v in f.verts):
            fora.append(f)
            continue
        p = f.calc_center_median() + n * eps
        visto = False
        for d in dirs:
            # casca fina: aceita ver qualquer um dos lados
            if d.dot(n) <= 0.02:
                continue
            if bvh.ray_cast(p, d, tam * 4)[0] is None:
                visto = True
                break
        if not visto:
            fora.append(f)
    # apaga em região: uma face escondida só sai se a vizinhança também está escondida
    esc = set(fora)
    sai = [f for f in fora if sum(1 for e in f.edges for g in e.link_faces if g is not f and g in esc) >= 1]
    tirou = len(sai)
    bmesh.ops.delete(bm, geom=sai, context="FACES")
    # migalhas: componentes minúsculos
    bm.faces.ensure_lookup_table()
    visto = set()
    lixo = []
    for f in bm.faces:
        if f in visto:
            continue
        pilha, comp = [f], []
        visto.add(f)
        while pilha:
            x = pilha.pop()
            comp.append(x)
            for e in x.edges:
                for g in e.link_faces:
                    if g not in visto:
                        visto.add(g)
                        pilha.append(g)
        vs = [v.co for x in comp for v in x.verts]
        dmax = max(max(v[k] for v in vs) - min(v[k] for v in vs) for k in range(3))
        if dmax < tam * 0.012:
            lixo += comp
    bmesh.ops.delete(bm, geom=lixo, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    return tirou, len(lixo)


def triangulos(me):
    me.calc_loop_triangles()
    f = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", f)
    return f.reshape(-1, 3).astype(np.uint32)


def so_de_fora(p, f, minimo):
    """Fica com as peças viradas para fora; cavidades (volume invertido) e migalhas saem."""
    rot = np.arange(len(p))
    for _ in range(200):
        m = rot[f].min(1)
        novo = rot.copy()
        for k in range(3):
            np.minimum.at(novo, f[:, k], m)
        novo = novo[novo]
        if (novo == rot).all():
            break
        rot = novo
    peca = rot[f[:, 0]]
    v = p[f].astype(np.float64)
    vol = np.einsum("ij,ij->i", v[:, 0], np.cross(v[:, 1], v[:, 2])) / 6
    n = len(p)
    vols = np.bincount(peca, vol, n)
    lo, hi = np.full((n, 3), 1e9), np.full((n, 3), -1e9)
    np.minimum.at(lo, rot, p)
    np.maximum.at(hi, rot, p)
    ext = (hi - lo).max(1)
    sinal = np.sign(vols[np.argmax(ext)])
    bom = (vols * sinal > 0) & (ext > minimo)
    f = f[bom[peca]]
    if not len(f):
        return p[:0], f
    if sinal < 0:
        f = f[:, ::-1]
    usados, inv = np.unique(f, return_inverse=True)
    return p[usados], inv.reshape(-1, 3).astype(np.uint32)


def casca(ob, vox, fecha, abre, minimo, espelha):
    """Casca fechada por campo de distância (OpenVDB).

    Engordar e emagrecer (fecha) tapa frestas, sacadas rasas e paredes sem espessura; emagrecer
    e engordar (abre) tira grades, antenas e lâminas finas. Os cantos de fora ficam no lugar.
    O resultado é fechado, sem cavidades, e simplifica até onde for preciso.
    """
    t = vdb.createLinearTransform(vox)
    p, f = coords(ob.data), triangulos(ob.data)
    if espelha:
        # prédio sem piso: o espelho abaixo do chão fecha o interior e deixa a barra reta em y=0
        f = np.concatenate([f, f[:, ::-1] + len(p)]).astype(np.uint32)
        p = np.concatenate([p, p * np.array([1, 1, -1], np.float32)])

    def passo(p, f, iso):
        banda = abs(iso) / vox + 3
        g = vdb.FloatGrid.createLevelSetFromPolygons(np.ascontiguousarray(p, np.float32),
                                                     triangles=np.ascontiguousarray(f, np.uint32),
                                                     transform=t, halfWidth=banda)
        q, tri, quad = g.convertToPolygons(isovalue=iso, adaptivity=0)
        if not len(q):
            return p[:0], f[:0]
        fs = [tri] if len(tri) else []
        if len(quad):
            fs += [quad[:, [0, 1, 2]], quad[:, [0, 2, 3]]]
        return so_de_fora(np.array(q), np.concatenate(fs), minimo)

    p0, f0 = p, f
    for _ in range(4):
        p, f = passo(p0, f0, fecha)
        if len(p):
            p, f = passo(p, f, -(fecha + abre))
        if abre and len(p):
            p, f = passo(p, f, abre)
        if len(p) and (np.ptp(p, 0) > np.ptp(p0, 0) * 0.85).all():
            break
        # parede sem espessura com um vão maior que a folga: o interior vazou, fecha mais
        fecha *= 1.7
        print(ob.name, "vazou, fecha", round(fecha, 2), flush=True)
    if espelha:
        f = f[(p[f][:, :, 2] > 0).any(1)]
        usados, inv = np.unique(f, return_inverse=True)
        p, f = p[usados], inv.reshape(-1, 3)
        p[:, 2] = np.maximum(p[:, 2], 0)
    me = bpy.data.meshes.new(ob.name)
    me.from_pydata(p.tolist(), [], f.tolist())
    me.update()
    ob.data = me


def tira_fundo(ob, tam, assenta):
    """Apaga o fundo encostado no chão; nos prédios, desce a barra da parede até y=0."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    if assenta:
        for v in bm.verts:
            if v.co.z < tam * assenta:
                v.co.z = 0
    bm.normal_update()
    fora = [f for f in bm.faces if f.normal.z < -0.8 and all(v.co.z < tam * 0.012 for v in f.verts)]
    bmesh.ops.delete(bm, geom=fora, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def solda(ob, dist):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=dist * 0.5)
    bm.to_mesh(ob.data)
    bm.free()


def sombreia(ob, graus):
    ativa(ob)
    bpy.ops.object.shade_smooth()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.mark_sharp(clear=True)
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.mesh.edges_select_sharp(sharpness=math.radians(graus))
    bpy.ops.mesh.mark_sharp()
    bpy.ops.object.mode_set(mode="OBJECT")


def abre_uv(ob, tex):
    me = ob.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")
    ativa(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=2.5 / tex,
                             area_weight=0.6, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, rotate_method="AXIS_ALIGNED", margin_method="FRACTION",
                            margin=2.5 / tex, shape_method="CONCAVE" if len(me.polygons) < 3000 else "AABB")
    bpy.ops.object.mode_set(mode="OBJECT")


def material_de_assar(alto, img, veiculo, apaga=()):
    """Emissão = cor original vezes uma oclusão suave (devolve o relevo que a malha leve perde)."""
    mat = bpy.data.materials.new("fonte")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.35 if veiculo else 1.2
    faixa = nt.nodes.new("ShaderNodeMapRange")
    faixa.inputs["To Min"].default_value = 0.5
    faixa.inputs["From Max"].default_value = 0.9
    mix = nt.nodes.new("ShaderNodeVectorMath")
    mix.operation = "SCALE"
    em = nt.nodes.new("ShaderNodeEmission")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(ao.outputs["AO"], faixa.inputs["Value"])
    # letreiros: dentro de cada caixa (metros, eixos do glTF) a cor vira lisa
    cor = t.outputs["Color"]
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    for x0, x1, y0, y1, z0, z1, r, g, b in apaga:
        dist = nt.nodes.new("ShaderNodeVectorMath")
        dist.operation = "SUBTRACT"
        nt.links.new(geo.outputs["Position"], dist.inputs[0])
        dist.inputs[1].default_value = ((x0 + x1) / 2, -(z0 + z1) / 2, (y0 + y1) / 2)
        div = nt.nodes.new("ShaderNodeVectorMath")
        div.operation = "DIVIDE"
        nt.links.new(dist.outputs[0], div.inputs[0])
        div.inputs[1].default_value = ((x1 - x0) / 2, (z1 - z0) / 2, (y1 - y0) / 2)
        ab = nt.nodes.new("ShaderNodeVectorMath")
        ab.operation = "ABSOLUTE"
        nt.links.new(div.outputs[0], ab.inputs[0])
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(ab.outputs[0], sep.inputs[0])
        m1, m2, dentro = (nt.nodes.new("ShaderNodeMath") for _ in range(3))
        m1.operation = m2.operation = "MAXIMUM"
        dentro.operation = "LESS_THAN"
        dentro.inputs[1].default_value = 1
        nt.links.new(sep.outputs[0], m1.inputs[0])
        nt.links.new(sep.outputs[1], m1.inputs[1])
        nt.links.new(m1.outputs[0], m2.inputs[0])
        nt.links.new(sep.outputs[2], m2.inputs[1])
        nt.links.new(m2.outputs[0], dentro.inputs[0])
        lisa = nt.nodes.new("ShaderNodeMix")
        lisa.data_type = "RGBA"
        nt.links.new(dentro.outputs[0], lisa.inputs["Factor"])
        nt.links.new(cor, lisa.inputs[6])
        lisa.inputs[7].default_value = tuple((c / 255) ** 2.2 for c in (r, g, b)) + (1,)
        cor = lisa.outputs[2]
    nt.links.new(cor, mix.inputs[0])
    nt.links.new(faixa.outputs["Result"], mix.inputs["Scale"])
    nt.links.new(mix.outputs[0], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    alto.data.materials.clear()
    alto.data.materials.append(mat)


def material_final(ob, img):
    mat = bpy.data.materials.new("mat")
    mat.use_nodes = True
    nt = mat.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Metallic"].default_value = 0
    b.inputs["Roughness"].default_value = 0.8
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = img
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    nt.nodes.active = t
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return mat


def assa(alto, baixo, img, tex, folga, alcance):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 8
    sc.cycles.use_denoising = False
    alto.hide_render = False
    material_final(baixo, img)
    ativa(baixo)
    alto.select_set(True)
    bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=folga,
                        max_ray_distance=alcance, margin=max(3, tex // 128),
                        margin_type="EXTEND", use_clear=True)


def exporta(ob, caminho, quali):
    ativa(ob)
    bpy.ops.export_scene.gltf(filepath=caminho, export_format="GLB", use_selection=True,
                              export_image_format="JPEG", export_image_quality=quali,
                              export_jpeg_quality=quali,
                              export_yup=True, export_apply=False, export_animations=False,
                              export_skins=False, export_morph=False, export_tangents=False,
                              export_cameras=False, export_lights=False)


def nova_imagem(nome, tex, cor=(0.5, 0.5, 0.5, 1)):
    img = bpy.data.images.new(nome, tex, tex, alpha=False)
    img.generated_color = cor
    return img


def processa(ident):
    t0 = time.time()
    cfg = TABELA[ident]
    veic = ident in VEICULOS
    alto = importa(ident, cfg)
    alto.name = "alto"
    img = imagem_de_cor(alto.data.materials[0])
    dims = coords(alto.data)
    dims = dims.max(0) - dims.min(0)
    tam = float(max(dims))
    crus = tris_de(alto.data)

    med = alto.copy()
    med.data = alto.data.copy()
    bpy.context.collection.objects.link(med)
    solda(med, tam * 2e-5)
    decima(med, 80000)
    cascas = {}
    direto = veic and not cfg.get("casca")  # trem e carro: a malha original já simplifica bem
    for sufixo, vox in (("", tam / 420), ("_lod", tam / 170)):
        if (direto and not sufixo) or (sufixo and not cfg["lod"]):
            continue
        c = med.copy()
        c.data = med.data.copy()
        c.name = "casca" + sufixo
        bpy.context.collection.objects.link(c)
        fecha, abre = cfg["casca_lod"] if sufixo else cfg.get("casca", (0, 0))
        casca(c, vox, max(fecha, 1.5 * vox), abre, tam * 0.02, not veic)
        cascas[sufixo] = c
    tirou = limpa(med, tam) if direto else (0, 0)

    os.makedirs(SAIDA, exist_ok=True)
    if cfg.get("assa", True):
        material_de_assar(alto, img, veic, APAGA.get(ident, ()))
    res = {}
    for sufixo, par in (("", (cfg["tri"], cfg["tex"])), ("_lod", cfg["lod"])):
        if par is None:
            continue
        tri, tex = par
        origem = cascas.get(sufixo, med)
        ob = origem.copy()
        ob.data = origem.data.copy()
        ob.name = ident + sufixo
        ob.data.name = ident + sufixo
        bpy.context.collection.objects.link(ob)
        decima(ob, tri)
        tira_fundo(ob, tam, 0 if veic else 0.015 if sufixo else 0.005)
        sombreia(ob, 40 if veic else 28)
        if cfg.get("assa", True):
            abre_uv(ob, tex)
            nova = nova_imagem(ident + sufixo, tex)
            folga = cfg.get("folga", 0.012 if not sufixo else 0.03) * tam
            for o in bpy.context.scene.objects:
                if o not in (alto, ob):
                    o.hide_render = True
            ob.hide_render = False
            funda = 3 * (cfg["casca_lod"] if sufixo else cfg.get("casca", (0, 0)))[0]
            assa(alto, ob, nova, tex, folga, folga * 1.3 + max(folga, funda))
        else:
            # malha já leve: guarda a UV original e só reduz a textura
            nova = img.copy()
            nova.scale(tex, tex)
            material_final(ob, nova)
        nova.pack()
        destino = os.path.join(SAIDA, ident + sufixo + ".glb")
        exporta(ob, destino, 84 if not sufixo else 78)
        res[sufixo] = tris_de(ob.data)
        if not sufixo:
            fim = coords(ob.data)
            fim = fim.max(0) - fim.min(0)
    info = {"w": round(float(fim[0]), 2), "h": round(float(fim[2]), 2), "d": round(float(fim[1]), 2),
            "tris": res[""], "lodTris": res.get("_lod", 0)}
    if not res.get("_lod"):
        info.pop("lodTris")
    with open(os.path.join(tempfile.gettempdir(), "mundo_" + ident + ".json"), "w") as f:
        json.dump(info, f)
    print("PRONTO", ident, "crus", crus, "tirou", tirou, info, "%.0fs" % (time.time() - t0), flush=True)


def junta_manifesto():
    """Refaz o manifest.json com o que estiver pronto na pasta de saída."""
    cam = os.path.join(SAIDA, "manifest.json")
    m = {}
    if os.path.exists(cam):
        with open(cam, encoding="utf-8") as f:
            m = json.load(f)
    for ident in TABELA:
        p = os.path.join(tempfile.gettempdir(), "mundo_" + ident + ".json")
        if os.path.exists(p):
            with open(p) as f:
                m[ident] = json.load(f)
    m = {k: v for k, v in m.items() if os.path.exists(os.path.join(SAIDA, k + ".glb"))}
    with open(cam, "w", encoding="utf-8") as f:
        json.dump(m, f, indent=1)


if __name__ == "__main__":
    pedidos = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for ident in pedidos or list(TABELA):
        try:
            processa(ident)
        except Exception as e:  # um modelo ruim não para o resto
            import traceback
            traceback.print_exc()
            print("FALHOU", ident, e, flush=True)
    junta_manifesto()
