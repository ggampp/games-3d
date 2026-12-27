"""Prepara os veículos feitos no Meshy (imagens do Muse, dezembro de 2026) para o jogo.
Uso, na pasta do jogo: python models/fontes/veiculos/preparar.py ../originais/veiculos/nossos models [nome...]
Sai em metros, frente em -Z, chão em zero. O que gira vira peça própria, com a origem no eixo:
roda_fe, roda_fd, roda_te, roda_td (ou roda_f e roda_t), volante, rotor e cauda."""
import io, json, os, struct, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from malha import ler, soltas

# nome no jogo: arquivo, comprimento em metros, onde fica o meio do corpo (z do original), lado da textura
LISTA = {'jipe_militar': ('jipe', 3.55, 0.0, 2048), 'quadri': ('quadriciclo', 2.15, 0.0, 2048), 'quadri_areia': ('quadriciclo', 2.15, 0.0, 2048), 'moto': ('moto', 2.12, 0.0, 2048), 'helicoptero': ('helicoptero', 17.0, -0.0295, 2048), 'escavadeira': ('escavadeira', 6.4, 0.0, 2048)}
FRENTE_Z = ('escavadeira',) # nestes, a frente do Meshy veio em +Z; nos outros, em -X


def circulo(p):
    """Centro (z, y) e raio de uma roda apoiada no chão, pelos vértices do pneu."""
    r = (p[:, 2].max() - p[:, 2].min()) / 2; r = (r + (p[:, 1].max() - p[:, 1].min()) / 2) / 2
    return (p[:, 2].max() + p[:, 2].min()) / 2, p[:, 1].min() + r, r


def rodas(v, ix, g, onde):
    """`onde`: nome -> (z e x aproximados do meio, meia largura, raio aproximado)."""
    out = []; m = v[ix]; livre = np.ones(len(ix), bool)
    for nome, (z, x, meia, raio) in onde.items():
        perto = np.abs(m[:, :, 0] - x).max(1) < meia; d = np.hypot(m[:, :, 2] - z, m[:, :, 1] - raio).max(1)
        cz, cy, r = circulo(m[perto & (d < raio * 1.06)].reshape(-1, 3))
        f = np.zeros(len(ix), bool); d = np.hypot(m[:, :, 2] - cz, m[:, :, 1] - cy).max(1)
        dentro = perto & (d < r * 1.03); ks, quantas = np.unique(g[dentro], return_counts=True); maior = ks[quantas.argmax()]
        for k in ks: # a parte solta inteira, se cabe na roda; se as rodas vieram todas em uma parte só, o pedaço dela que está aqui
            q = g == k; f |= q if (perto & (d < r * 1.12))[q].all() else (q & dentro if k == maior else False)
        for k in np.unique(g): # disco e coroa ficam ao lado do pneu, no mesmo eixo
            q = g == k; p = m[q].reshape(-1, 3); c = (p.max(0) + p.min(0)) / 2
            if np.hypot(c[2] - cz, c[1] - cy) < .02 and np.hypot(p[:, 2] - cz, p[:, 1] - cy).max() < r and np.abs(p[:, 0] - x).max() < meia * 1.9: f |= q
        f &= livre; livre &= ~f; p = m[f].reshape(-1, 3)
        print(f'   {nome}: eixo z {cz:.3f} y {cy:.3f}, raio {r:.3f}, x {p[:, 0].min():.3f} a {p[:, 0].max():.3f}, {f.sum()} faces'); out.append((nome, f, [x, cy, cz]))
    return out


def separar(nome, v, ix, g, e):
    if nome == 'escavadeira': return [] # não anda: uma peça só
    m = v[ix]; c = np.array([(m[g == k].reshape(-1, 3).min(0) + m[g == k].reshape(-1, 3).max(0)) / 2 for k in range(g.max() + 1)])
    lo = np.array([m[g == k].reshape(-1, 3).min(0) for k in range(g.max() + 1)]); hi = np.array([m[g == k].reshape(-1, 3).max(0) for k in range(g.max() + 1)])
    if nome == 'moto': return rodas(v, ix, g, {'roda_f': (-.3355 * e, 0, .0345 * e, .167 * e), 'roda_t': (.3335 * e, 0, .0345 * e, .167 * e)})
    if nome.startswith('quadri'):
        return rodas(v, ix, g, {a + l: (z * e, s * .206 * e, .068 * e, .134 * e) for a, z in (('roda_f', -.310), ('roda_t', .327)) for l, s in (('e', -1), ('d', 1))})
    if nome == 'jipe_militar':
        out = rodas(v, ix, g, {a + l: (z * e, s * .202 * e, .036 * e, .1065 * e) for a, z in (('roda_f', -.337), ('roda_t', .278)) for l, s in (('e', -1), ('d', 1))})
        vol = int(np.argmin(np.linalg.norm(c - np.array([-.1145, .372, -.064]) * e, axis=1))); p = m[g == vol].reshape(-1, 3); meio = (p.max(0) + p.min(0)) / 2
        n = np.linalg.svd(p - p.mean(0))[2][2]; print('   volante em', meio.round(3), 'normal', n.round(3), 'raio', round(float(np.linalg.norm(p - meio, axis=1).max()), 3), (g == vol).sum(), 'faces')
        return out + [('volante', g == vol, meio.tolist())]
    # helicóptero
    eixo = np.array([0, .293 * e, -.1605 * e]); f = np.zeros(len(ix), bool); r = np.hypot(c[:, 0] - eixo[0], c[:, 2] - eixo[2])
    alto = (lo[:, 1] > .220 * e) & (hi[:, 2] < .25 * e) & ((hi - lo).max(1) > .1 * e); cubo = (lo[:, 1] > .262 * e) & (r < .045 * e)
    f = (alto | cubo)[g]; print('   rotor', eixo.round(3), f.sum(), 'faces em', (alto | cubo).sum(), 'partes; mais baixo', round(float(m[f][:, :, 1].min()), 2))
    pas = (c[:, 2] > .34 * e) & (lo[:, 0] < -.050 * e) & (hi[:, 0] < -.047 * e) & (c[:, 1] > .2 * e); h = pas[g]; p = m[h].reshape(-1, 3)
    print('   cauda', h.sum(), 'faces em', pas.sum(), 'partes', p.min(0).round(2), p.max(0).round(2)); return [('rotor', f, eixo.tolist()), ('cauda', h, [float(p[:, 0].mean()), .281 * e, .4155 * e])]


def gravar(nome, arq, v, nr, uv, partes, im):
    buf = b''; vs = []; ac = []; nos = []; ms = []
    def add(a, ct, ty, tg, mm=False):
        nonlocal buf
        d = a.tobytes(); vs.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(d), 'target': tg}); buf += d + b'\0' * (-len(d) % 4)
        ac.append({'bufferView': len(vs) - 1, 'componentType': ct, 'count': len(a), 'type': ty, **({'min': a.min(0).tolist(), 'max': a.max(0).tolist()} if mm else {})}); return len(ac) - 1
    for n, f, eixo in partes:
        q, loc = np.unique(f, return_inverse=True)
        ap = {'POSITION': add((v[q] - eixo).astype('<f4'), 5126, 'VEC3', 34962, True), 'NORMAL': add(nr[q].astype('<f4'), 5126, 'VEC3', 34962), 'TEXCOORD_0': add(uv[q].astype('<f4'), 5126, 'VEC2', 34962)}
        ms.append({'primitives': [{'attributes': ap, 'indices': add(loc.astype('<u4').ravel(), 5125, 'SCALAR', 34963), 'material': 0}]}); nos.append({'name': n, 'mesh': len(ms) - 1, 'translation': [float(e) for e in eixo]})
    b = io.BytesIO(); im.save(b, 'JPEG', quality=90); jb = b.getvalue(); vs.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(jb)}); buf += jb + b'\0' * (-len(jb) % 4)
    j = {'asset': {'version': '2.0', 'generator': 'incursao', 'copyright': 'Feito para o jogo no Meshy, a partir de imagens do Muse'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nos)))}], 'nodes': nos, 'meshes': ms,
         'materials': [{'name': nome, 'doubleSided': True, 'pbrMetallicRoughness': {'baseColorTexture': {'index': 0}, 'metallicFactor': 0, 'roughnessFactor': .85}}], 'textures': [{'source': 0}],
         'images': [{'bufferView': len(vs) - 1, 'mimeType': 'image/jpeg', 'name': 'cor'}], 'accessors': ac, 'bufferViews': vs, 'buffers': [{'byteLength': len(buf)}]}
    js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4)
    open(arq, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(buf)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(buf), b'BIN\0') + buf)


def pas_retas(v, nr, uv, ix, f, eixo, im, desde=1.05, ate=6.05, corda=.40, grossa=.045):
    """As pás do rotor vieram com a borda ondulada: ficam o cubo e a raiz delas, e o resto é refeito, reto."""
    c = v[ix].mean(1) - eixo; r = np.hypot(c[:, 0], c[:, 2]); longe = f & (r > desde); a = np.arctan2(c[:, 0], c[:, 2])
    h, b = np.histogram(a[longe & (r > 3)], 72, (-np.pi, np.pi)); vez = np.convolve(np.r_[h[-1], h, h[0]], [1, 1, 1], 'valid'); rumos = []
    for k in np.argsort(-vez): # o rumo de cada pá: os cinco montes de faces mais distantes entre si
        g = (b[k] + b[k + 1]) / 2
        if all(abs((g - o + np.pi) % (2 * np.pi) - np.pi) > .8 for o in rumos) and len(rumos) < 5:
            d = (a - g + np.pi) % (2 * np.pi) - np.pi; rumos.append(g + float(np.median(d[longe & (np.abs(d) < .3) & (r > 3)])))
    cor = np.asarray(im).astype(float); t = uv[np.unique(ix[longe & (r > 2) & (r < 5)])] % 1; px = cor[(t[:, 1] * (im.size[1] - 1)).astype(int), (t[:, 0] * (im.size[0] - 1)).astype(int)]
    alvo = np.median(px, 0); escuro = t[np.abs(px - alvo).sum(1).argmin()]; claro = t[(px @ [1, 1, -1.5]).argmax()] # cinza da pá e a ponta amarelada
    y0 = float(np.median(c[longe & (r < desde + .35)][:, 1])); V, N, U, I = [], [], [], []
    for g in rumos:
        d = np.array([np.sin(g), 0, np.cos(g)]); l = np.array([d[2], 0, -d[0]]); R = np.linspace(desde - .08, ate, 9); base = len(v) + len(V)
        for i, x in enumerate(R):
            k = (x - desde) / (ate - desde); w = corda * (1 - .18 * k) * (.55 if i == 0 else 1); y = y0 - .55 * k * k # flecha para baixo, com o peso
            for lado, cima in ((-.32, 0), (0, 1), (.68, 0), (0, -1)): # bordo de ataque, em cima, bordo de fuga, embaixo
                V.append(eixo + d * x + l * w * lado + [0, y + grossa * .5 * cima + .06 * lado, 0]); n = l * np.sign(lado) * .8 + [0, .6 if lado else cima, 0]; N.append(n / np.linalg.norm(n)); U.append(claro if x > ate - .35 else escuro)
        for i in range(len(R) - 1):
            for m in range(4):
                p, q = base + i * 4 + m, base + i * 4 + (m + 1) % 4; I += [[p, q, p + 4], [q, q + 4, p + 4]]
        e = base + (len(R) - 1) * 4; I += [[e, e + 1, e + 2], [e, e + 2, e + 3]]
    print('   pás refeitas nos rumos', np.degrees(rumos).round(), 'altura', round(y0, 2)); novo = np.arange(len(ix), len(ix) + len(I))
    I = np.array(I); P, Q = np.vstack([v, V])[I], np.vstack([nr, N])[I].sum(1); vira = (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * Q).sum(1) < 0; I[vira] = I[vira][:, ::-1]
    ix = np.vstack([ix, I]); f = np.r_[f & ~longe, np.ones(len(I), bool)]
    return np.vstack([v, V]), np.vstack([nr, N]), np.vstack([uv, U]), ix, f, np.r_[longe, np.zeros(len(I), bool)]


def areia(im):
    """Troca o verde da pintura por cor de areia, sem mexer em pneu, metal e barro."""
    c = np.asarray(im).astype(float) / 255; r, g, b = c[..., 0], c[..., 1], c[..., 2]
    verde = np.clip((g - np.maximum(r * .97, b)) * 14, 0, 1)[..., None] * np.clip((g - b) * 9, 0, 1)[..., None]
    return Image.fromarray(((c * (1 - verde) + (c @ [.3, .6, .1])[..., None] * np.array([1.42, 1.18, .80]) * verde).clip(0, 1) * 255).astype('uint8'))


if __name__ == '__main__':
    de, para, so = sys.argv[1], sys.argv[2], sys.argv[3:]
    for nome, (orig, comp, meio, lado) in LISTA.items():
        if so and nome not in so: continue
        v, nr, uv, ix, im = ler(f'{de}/{orig}.glb'); g = soltas(v, ix); z = nome in FRENTE_Z; e = comp / np.ptp(v[:, 2 if z else 0])
        im = areia(im) if nome == 'quadri_areia' else im
        gira = (lambda a: a * [-1, 1, -1]) if z else (lambda a: np.stack([-a[:, 2], a[:, 1], a[:, 0]], 1)) # a frente fica em -Z
        nr = gira(nr); w = gira(v - [0, v[:, 1].min(), meio]) * e
        print(f'{nome}: {np.ptp(w[:, 0]):.2f} x {np.ptp(w[:, 1]):.2f} x {np.ptp(w[:, 2]):.2f} m, {len(ix)} faces')
        moveis = separar(nome, w, ix, g, e); fora = np.zeros(len(ix), bool)
        if nome == 'helicoptero':
            (_, rot_, c), (_, cau, d) = moveis; w, nr, uv, ix, rot_, fora = pas_retas(w, nr, uv, ix, rot_, np.array(c), im); moveis = [('rotor', rot_, c), ('cauda', np.r_[cau, np.zeros(len(ix) - len(cau), bool)], d)]
        livre = ~fora
        for _, f, _ in moveis: livre &= ~f
        gravar(nome, f'{para}/{nome}.glb', w, nr, uv, [('corpo', ix[livre], [0, 0, 0])] + [(n, ix[f], c) for n, f, c in moveis], im.resize((lado, lado), Image.LANCZOS) if im.size[0] != lado else im)
        print(f'   {os.path.getsize(f"{para}/{nome}.glb") // 1024} KB')
