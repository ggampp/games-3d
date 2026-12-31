"""Folha de contato dos modelos prontos, em três quartos de frente, com o id escrito.
Uso: blender --background --factory-startup --python scripts/mundo/folha.py -- saida.png colunas [--lod] ids...
"""
import math
import os
import sys

import bpy
from mathutils import Vector

RAIZ = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PASTA = os.path.join(RAIZ, "public", "models", "mundo")
a = sys.argv[sys.argv.index("--") + 1:]
lod = "--lod" in a
costas = "--costas" in a
a = [x for x in a if not x.startswith("--")]
saida, col, ids = a[0], int(a[1]), a[2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
s.render.engine = "BLENDER_EEVEE"
s.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w")
s.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.72, 0.85, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.75
sol = bpy.data.objects.new("sol", bpy.data.lights.new("sol", "SUN"))
sol.data.energy = 3
s.collection.objects.link(sol)
v = Vector((0.75, 1 if costas else -1, 0.55)).normalized()
sol.rotation_euler = (Vector((0.9, v.y * 0.8, 1.1))).to_track_quat("Z", "Y").to_euler()
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
s.collection.objects.link(cam)
s.camera = cam
cam.data.type = "ORTHO"
cam.rotation_euler = v.to_track_quat("Z", "Y").to_euler()
R = cam.rotation_euler.to_matrix()
dx, dy = R @ Vector((1, 0, 0)), R @ Vector((0, 1, 0))
txt = bpy.data.materials.new("t")
txt.use_nodes = True
nt = txt.node_tree
nt.nodes.clear()
e = nt.nodes.new("ShaderNodeEmission")
e.inputs[0].default_value = (0.02, 0.02, 0.02, 1)
o = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(e.outputs[0], o.inputs[0])
for n, i in enumerate(ids):
    arq = os.path.join(PASTA, i + ("_lod" if lod else "") + ".glb")
    if not os.path.exists(arq):
        continue
    antes = set(s.objects)
    bpy.ops.import_scene.gltf(filepath=arq)
    novos = [x for x in s.objects if x not in antes and x.type == "MESH"]
    bpy.context.view_layer.update()
    pts = [x.matrix_world @ Vector(c) for x in novos for c in x.bound_box]
    us, vs = [p.dot(dx) for p in pts], [p.dot(dy) for p in pts]
    esc = 0.86 / max(max(us) - min(us), (max(vs) - min(vs)) * 1.05)
    c = sum(pts, Vector()) / len(pts)
    alvo = dx * (n % col) - dy * (n // col)
    for x in novos:
        x.location = (x.location - c) * esc + alvo
        x.scale = x.scale * esc
    tris = sum(len(p.vertices) - 2 for x in novos for p in x.data.polygons)
    t = bpy.data.curves.new(i, "FONT")
    t.body = "%s  %d" % (i, tris)
    t.size = 0.065
    t.materials.append(txt)
    to = bpy.data.objects.new(i, t)
    to.location = alvo - dx * 0.48 + dy * 0.42 + v * 3
    to.rotation_euler = cam.rotation_euler
    s.collection.objects.link(to)
lin = math.ceil(len(ids) / col)
cam.location = dx * ((col - 1) / 2) - dy * ((lin - 1) / 2) + v * 30
cam.data.ortho_scale = max(col, lin)
px = 1900 // col
s.render.resolution_x, s.render.resolution_y = px * col, px * lin
os.makedirs(os.path.dirname(saida), exist_ok=True)
s.render.filepath = saida
bpy.ops.render.render(write_still=True)
