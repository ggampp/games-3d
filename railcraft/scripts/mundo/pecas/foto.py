"""Fotografa os GLB como estão gravados, com sol da tarde e só a frente das faces (como o jogo).
blender -b --factory-startup -P foto.py -- pasta vista [vista...]     vistas em VISTAS"""
import sys, os, json
import bpy
from mathutils import Vector
from math import radians
A = os.path.dirname(os.path.abspath(__file__)); GLB = os.path.abspath(A + '/../../../public/models/mundo')
P = lambda *a: a
ARCOS = [('viaduto_arco', (0, 0, 20 * i)) for i in range(4)] + [('viaduto_pilar', (0, -9 - 10 * j, 10 + 20 * i)) for i in range(-1, 4) for j in range(2)]
GARES = [('gare_modulo', (0, 0, 20 * i)) for i in (-1, 0, 1)]
# nome: (peças, câmera, alvo, lente, cenário)
VISTAS = {
    'tunel': ([('tunel_portal', (0, 0, 0))], (15, 9, 29), (0, 4.6, 2), 32, 'via'),
    'tunel_frente': ([('tunel_portal', (0, 0, 0))], (0, 5, 40), (0, 5, 0), 45, 'via'),
    'tunel_perto': ([('tunel_portal', (0, 0, 0))], (4.5, 2.6, 13), (0, 8, 0), 30, 'via'),
    'viaduto': (ARCOS, (46, 6, -22), (0, -9, 30), 34, None),
    'viaduto_lado': (ARCOS, (62, -8, 30), (0, -8, 30), 30, None),
    'viaduto_perto': (ARCOS, (17, -4, 22), (3, -5, 10), 28, None),
    'gare': (GARES + [('gare_ponta', (0, 0, 30)), ('carro_serra', (2.2, .2, 0)), ('litorina', (-2.2, .2, 12))], (30, 17, 52), (0, 5.5, 8), 32, 'plat'),
    'gare_dentro': (GARES + [('gare_ponta', (0, 0, 30)), ('litorina', (-2.2, .2, 8))], (6.6, 2.7, -22), (0, 6.0, 12), 22, 'plat'),
    'gare_frente': (GARES + [('gare_ponta', (0, 0, 30))], (0, 5, 60), (0, 6.6, 30), 42, 'plat'),
    'gare_lado': (GARES, (45, 9, 0), (0, 7, 0), 30, 'plat'),
    'abrigo': ([('abrigo', (0, 0, 0))], (7.5, 3.4, 8.5), (0, 1.5, 0), 38, 'chao'),
    'abrigo_tras': ([('abrigo', (0, 0, 0))], (-8, 4.5, -7), (0, 1.5, 0), 38, 'chao'),
    'sinal': ([('sinal', (0, 0, 0))], (3.0, 3.0, 7.4), (0, 2.5, 0), 34, 'chao'),
    'sinal_tras': ([('sinal', (0, 0, 0))], (-3.6, 3.4, -6.6), (0, 2.5, 0), 34, 'chao'),
    'litorina': ([('litorina', (0, .2, 0))], (11.5, 5.6, 21), (0, 1.6, 2.6), 42, 'trilho'),
    'litorina_lado': ([('litorina', (0, .2, 0))], (30, 2.2, 0), (0, 2.0, 0), 44, 'trilho'),
    'litorina_frente': ([('litorina', (0, .2, 0))], (1.6, 2.9, 19), (0, 2.1, 9), 50, 'trilho'),
    'litorina_baixo': ([('litorina', (0, .2, 0))], (4.2, 1.1, 15.5), (0, 1.3, 9.2), 34, 'trilho'),
    'litorina_perto': ([('litorina', (0, .2, 0))], (6.5, 2.4, 9.5), (1.2, 1.5, 6.5), 34, 'trilho'),
    'carro_ponta': ([('carro_serra', (0, .2, 0))], (4.6, 2.6, 15.5), (0, 1.8, 9.2), 36, 'trilho'),
    'litorina_cima': ([('litorina', (0, .2, 0))], (8, 15, 14), (0, 2, 0), 34, 'trilho'),
    'litorina_lod': ([('litorina', (-2.2, .2, 0)), ('litorina_lod', (2.2, .2, 0))], (17, 9, 30), (0, 1.6, 0), 40, 'trilho'),
    'carro': ([('carro_serra', (0, .2, 0))], (11.5, 5.6, 20), (0, 1.6, 2.2), 42, 'trilho'),
    'carro_lado': ([('carro_serra', (0, .2, 0))], (30, 2.2, 0), (0, 2.0, 0), 44, 'trilho'),
    'carro_lod': ([('carro_serra', (-2.2, .2, 0)), ('carro_serra_lod', (2.2, .2, 0))], (17, 9, 30), (0, 1.6, 0), 40, 'trilho'),
    'trem': ([('litorina', (0, .2, 21.6)), ('carro_serra', (0, .2, 0)), ('carro_serra', (0, .2, -20.6))], (16, 6.5, 40), (0, 1.5, 12), 40, 'trilho'),
}
B = lambda v: Vector((v[0], -v[2], v[1]))


def material(nome, cor, r=.95):
    m = bpy.data.materials.new(nome); b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (*cor, 1); b.inputs['Roughness'].default_value = r; return m


def bloco(c, t, m):
    bpy.ops.mesh.primitive_cube_add(size=1, location=B(c)); o = bpy.context.object; o.scale = (t[0], t[2], t[1]); o.data.materials.append(m)


def carrega(k):
    a = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{GLB}/{k}.glb'); n = [o for o in bpy.data.objects if o not in a]
    for o in n:
        if o.type != 'MESH': continue
        for m in o.data.materials:
            if m.get('ok'): continue
            m['ok'] = 1; m.use_backface_culling = True; t = m.node_tree; b = next(x for x in t.nodes if x.type == 'BSDF_PRINCIPLED'); e = b.inputs['Base Color']
            # a frente da face aparece; o avesso fica transparente, como no jogo
            if e.links and not any(x.type in ('VERTEX_COLOR', 'ATTRIBUTE') for x in t.nodes) and o.data.color_attributes:
                s = e.links[0].from_socket; c = t.nodes.new('ShaderNodeVertexColor'); c.layer_name = o.data.color_attributes[0].name; x = t.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; t.links.new(s, x.inputs[6]); t.links.new(c.outputs[0], x.inputs[7]); t.links.new(x.outputs[2], e)
            if m.name.split('.')[0] == 'Vidro' and 'gare' in k: b.inputs['Alpha'].default_value = .55
            else:
                sai = next(x for x in t.nodes if x.type == 'OUTPUT_MATERIAL'); g = t.nodes.new('ShaderNodeNewGeometry'); tr = t.nodes.new('ShaderNodeBsdfTransparent'); mx = t.nodes.new('ShaderNodeMixShader'); t.links.new(g.outputs['Backfacing'], mx.inputs[0]); t.links.new(b.outputs[0], mx.inputs[1]); t.links.new(tr.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], sai.inputs[0])
    return n


def foto(sai, nome, W=1200, H=760, am=32):
    bpy.ops.wm.read_factory_settings(use_empty=True); c = bpy.context.scene; pec, cam, alvo, lente, cen = VISTAS[nome]; feito = {}
    for k, o in pec:
        if not os.path.exists(f'{GLB}/{k}.glb'): continue
        if k not in feito: feito[k] = carrega(k); [setattr(x, 'location', x.location) for x in feito[k]]; ns = feito[k]
        else:
            ns = []; mapa = {}
            for x in feito[k]: y = x.copy(); c.collection.objects.link(y); mapa[x] = y; ns.append(y)
            for x, y in mapa.items():
                if x.parent in mapa: y.parent = mapa[x.parent]; y.location = x['l0'] if 'l0' in x else x.location
        for x in ns:
            if x.parent is None:
                if 'l0' not in x: x['l0'] = list(x.location)
                x.location = Vector(x['l0']) + B(o)
            elif 'l0' not in x: x['l0'] = list(x.location)
    grama, brita, plat, tr = material('g', (.13, .20, .06)), material('b', (.24, .20, .16)), material('p', (.42, .36, .28)), material('t', (.16, .11, .08), .5)
    if cen: bloco((0, -.35 if cen in ('via', 'plat', 'trilho') else -.05, 0), (260, .1, 260), grama if cen != 'chao' else plat)
    if cen in ('via', 'plat', 'trilho'):
        vs = (0,) if cen == 'trilho' and len(pec) == 1 or nome == 'trem' else (-2.2, 2.2); bloco((0, -.2, 20 if cen == 'via' else 0), (9.6 if len(vs) > 1 else 4.4, .32, 60 if cen == 'via' else 130), brita)
        for v in vs:
            for s in (-.56, .56): bloco((v + s, .1, 20 if cen == 'via' else 0), (.07, .2, 60 if cen == 'via' else 130), tr)
    if cen == 'plat': [bloco((s * 6.98, .2, 0), (6.05, 1.1, 64), plat) for s in (1, -1)]
    s = bpy.data.objects.new('sol', bpy.data.lights.new('sol', 'SUN')); c.collection.objects.link(s); s.data.energy = 4.2; s.data.angle = radians(1.5); s.data.color = (1, .84, .62); s.rotation_euler = Vector((-.75, .55, -.62)).to_track_quat('-Z', 'Y').to_euler()
    w = bpy.data.worlds.new('L'); c.world = w; bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND'); bg.inputs[0].default_value = (.62, .74, .92, 1); bg.inputs[1].default_value = .75
    k = bpy.data.objects.new('C', bpy.data.cameras.new('C')); c.collection.objects.link(k); k.location = B(cam); k.rotation_euler = (B(alvo) - B(cam)).to_track_quat('-Z', 'Y').to_euler(); k.data.lens = lente; k.data.clip_end = 900; c.camera = k
    c.render.engine = 'CYCLES'; c.cycles.device = 'CPU'; c.cycles.samples = am; c.cycles.use_denoising = True; c.cycles.max_bounces = 4; c.cycles.transparent_max_bounces = 16; c.render.threads_mode = 'FIXED'; c.render.threads = 12; c.render.resolution_x, c.render.resolution_y = W, H; c.view_settings.view_transform = 'AgX'; c.view_settings.look = 'AgX - Medium High Contrast'; c.render.image_settings.file_format = 'JPEG'; c.render.image_settings.quality = 90; c.render.filepath = os.path.abspath(f'{sai}/{nome}.jpg'); bpy.ops.render.render(write_still=True); print('@@ foto', nome)


if __name__ == '__main__':
    sai, *vs = sys.argv[sys.argv.index('--') + 1:]
    for v in vs: foto(sai, v)
