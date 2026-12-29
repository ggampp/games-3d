"""Desenha a fonte própria do jogo, letra por letra, e grava src/ui/limite.woff2 (e a cópia da tela de login).
Uso: PYTHONUTF8=1 python scripts/faz_fonte.py   (precisa de fonttools, brotli e shapely; FOLHA=1 também grava artifacts/fonte.png)
Letras pesadas e inclinadas, cantos chanfrados e pontas em lâmina, como na logo. Minúscula é a mesma maiúscula, mais baixa."""
import math, os, shutil
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely.affinity import affine_transform, scale, translate
from shapely.geometry import MultiPolygon, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
INCL, FOLGA = math.tan(math.radians(11)), 35
P = lambda *p: Polygon(p)
def desenha(H, V, B, k):
    """Todas as letras com altura H, haste V e barra B; k estreita a largura."""
    W = 430 * k; c = 78 * H / 700; L = 46 * k; m = H * .53; g = {}
    def caixa(x0, y0, x1, y1, q='abcd', c=c):   # retângulo com cantos chanfrados: a, b embaixo; c, d em cima
        p = []
        for n, (x, y, dx, dy) in zip('abcd', ((x0, y0, 1, 1), (x1, y0, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1))):
            if n in q: e, f = (x, y + dy * c), (x + dx * c, y); p += [e, f] if n in 'ac' else [f, e]
            else: p.append((x, y))
        return Polygon(p)
    def barra(x0, x1, y, h=B, l=L): return P((x0, y), (x1, y), (x1 + l, y + h), (x0, y + h))   # ponta direita em lâmina
    haste = lambda x, y0=0, y1=H, v=V: box(x, y0, x + v, y1)
    def aro(w=W, q='abcd', qi=None): return caixa(0, 0, w, H, q).difference(caixa(V, B, w - V, H - B, qi or q, c * .42))
    def diag(x0, y0, x1, y1, v=V): return P((x0, y0), (x0 + v, y0), (x1 + v, y1), (x1, y1))
    U = lambda *a: unary_union(a)
    g['A'] = P((-46 * k, 0), (W * .5, H), (W, H), (W, 0), (W - V, 0), (W - V, H * .19), (W * .37, H * .19), (W * .27, 0)).difference(P((W * .455, H * .19 + B * .96), (W - V, H * .19 + B * .96), (W - V, H * .80), (W * .625, H * .80)))
    g['B'] = U(caixa(0, 0, W, m + B * .3, 'bc'), caixa(0, m - B * .7, W * .96, H, 'bc')).difference(U(caixa(V, B, W - V, m - B * .62, 'bc', c * .4), caixa(V, m + B * .42, W * .96 - V, H - B, 'bc', c * .4)))
    ab = P((W - V - 4, B * 1.25), (W + 60, B * 1.25), (W + 60, H - B * 1.25), (W - V - 4, H - B * 1.25))
    g['C'] = aro().difference(ab); g['D'] = aro(q='bc')
    g['E'] = U(haste(0), barra(0, W * .88, H - B), barra(0, W * .78, m - B / 2, B * .94), barra(0, W * .88, 0))
    g['F'] = U(haste(0), barra(0, W * .88, H - B), barra(0, W * .76, m - B * .62, B * .94))
    g['G'] = U(aro().difference(ab), caixa(W - V, 0, W, m, 'b'), box(W * .5, m - B * .9, W, m))
    g['H'] = U(haste(0), haste(W - V), box(0, m - B / 2, W, m + B / 2)); g['I'] = haste(0)
    g['J'] = U(caixa(-10, 0, W * .8, H, 'ab').difference(box(-60, B, W * .8 - V, H + 9)), P((-10, 0 + c), (V * .86, c), (V * .86, H * .33), (-10, H * .33)))
    g['K'] = U(haste(0), P((V, m - B * .75), (V, m + B * .35), (W * .66, H), (W * 1.09, H), (W * .62, m - 4), (W * 1.06, 0), (W * .63, 0), (W * .37, m - B * .62)))
    g['L'] = U(haste(0), barra(0, W * .84, 0)); w = W * 1.3
    g['M'] = U(haste(0), haste(w - V), P((0, H), (V * 1.12, H), (w / 2, H * .52), (w - V * 1.12, H), (w, H), (w - V, H * .78), (w / 2 + 28 * k, H * .2), (w / 2 - 28 * k, H * .2), (V, H * .78)))
    g['N'] = U(haste(0), haste(W * 1.03 - V), P((0, H), (V * 1.1, H), (W * 1.03, 0), (W * 1.03 - V * 1.1, 0))); g['O'] = aro()
    g['P'] = U(haste(0), caixa(0, m - B * .95, W * .98, H, 'bc').difference(caixa(V, m + B * .05, W * .98 - V, H - B, 'bc', c * .4)))
    g['Q'] = U(aro(), P((W * .5, H * .24), (W * .8, H * .24), (W * 1.12, -H * .09), (W * .8, -H * .09)))
    g['R'] = U(g['P'], P((W * .34, m - B * .5), (W * .72, m - B * .5), (W * 1.07, 0), (W * .7, 0)))
    g['S'] = U(caixa(0, 0, W, m + B / 2, 'abc').difference(box(-9, B, W - V, m - B / 2)), caixa(0, m - B / 2, W, H, 'acd').difference(box(V, m + B / 2, W + 9, H - B)), P((W * .6, H - B), (W, H - B), (W + L * .8, H), (W * .6, H)), P((0, 0), (W * .4, 0), (W * .4, B), (-L * .8 + 0, B), (-L * .8, B * .9), (-6, 0))).difference(P((W, H + 1), (W + 99, H + 1), (W + 99, H - B - 1), (W + L * .8, H - B - 1)))
    g['T'] = U(haste(W * .5 - V / 2 + 8), P((-L * .6, H - B), (W + 4, H - B), (W + 4 + L, H), (0, H)))
    g['U'] = caixa(0, 0, W, H, 'ab').difference(caixa(V, B, W - V, H + 200, 'ab', c * .42))
    g['V'] = P((-30 * k, H), (V * .98, H), (W * .5, H * .3), (W * 1.02 - V * .9, H), (W * 1.07, H), (W * .64, 0), (W * .3, 0)); w = W * 1.5
    g['W'] = P((-24 * k, H), (V * .94, H), (w * .29, H * .32), (w * .42, H * .8), (w * .6, H * .8), (w * .72, H * .32), (w - V * .9, H), (w + 24 * k, H), (w * .84, 0), (w * .6, 0), (w * .505, H * .4), (w * .4, 0), (w * .16, 0))
    g['X'] = U(P((-26 * k, 0), (W * .34, 0), (W * 1.06, H), (W * .7, H)), P((-10 * k, H), (W * .37, H), (W * 1.05, 0), (W * .67, 0)))
    g['Y'] = U(P((-26 * k, H), (V * 1.02, H), (W * .5, H * .62), (W * 1.02 - V * .95, H), (W * 1.08, H), (W * .5 + V / 2, H * .36), (W * .5 - V / 2, H * .36)), haste(W * .5 - V / 2, 0, H * .42))
    g['Z'] = U(P((0, H - B), (W, H - B), (W + L * .5, H), (0, H)), barra(0, W * .97, 0), P((0, B * .7), (0, 0), (V, 0), (W + L * .5, H - B * .4), (W + L * .5, H), (W - V * .8, H)))
    # Algarismos: todos com a mesma largura, para o velocímetro não tremer.
    n = {}; w = W
    n['0'] = aro(); n['1'] = U(haste(w * .42), P((w * .06, H - B * 1.25), (w * .5, H), (w * .5, H - B * 1.2), (w * .06, H - B * 2.25)))
    n['2'] = U(caixa(0, H * .4, w, H, 'cd').difference(box(-9, H * .3, w - V, H - B)), box(0, H - B * 1.8, V * .92, H - c), P((0, 0), (0, B * 1.15), (w - V, H * .47), (w - V, H * .53), (w, H * .53), (w, H * .4), (V * 1.3, B * .9)), barra(0, w * .97, 0))
    n['3'] = U(caixa(0, 0, w, m + B * .4, 'abc').difference(box(-9, B, w - V, m - B * .5)), caixa(0, m - B * .5, w * .97, H, 'bcd').difference(box(-9, m + B * .4, w * .97 - V, H - B)), box(0, c, V * .92, B * 1.75), box(0, H - B * 1.75, V * .92, H - c)).difference(box(-9, m - B * .5, w * .26, m + B * .4))
    n['4'] = U(haste(w * .56), P((0, H * .2), (w * 1.02, H * .2), (w * 1.02, H * .2 + B), (0, H * .2 + B)), P((0, H * .2), (w * .33, H * .2 + B), (w * .56, H * .82), (w * .56, H), (w * .42, H), (0, H * .2 + B * 1.2)))
    n['5'] = U(caixa(0, 0, w, m + B * .55, 'abc').difference(box(-9, B, w - V, m - B * .45)), box(0, m - B * .45, V, H), barra(0, w * .9, H - B), box(0, c, V * .92, B * 1.75))
    n['6'] = U(caixa(0, 0, w, m + B * .55, 'abc').difference(caixa(V, B, w - V, m - B * .45, 'abc', c * .4)), caixa(0, B, V, H, ''), caixa(0, H - B * 1.6, w, H, 'd').difference(box(V, H - B * 1.7, w + 9, H - B)), P((w * .8, H - B), (w, H - B), (w + L * .7, H), (w * .8, H)))
    n['7'] = U(P((-L * .4, H - B), (w, H - B), (w + 8, H), (0, H)), P((w * .16, 0), (w * .16 + V * 1.06, 0), (w + 8, H - B * .5), (w + 8, H), (w - V * 1.06, H - B * .5)))
    n['8'] = U(caixa(0, 0, w, m + B * .4), caixa(w * .02, m - B * .6, w * .98, H)).difference(U(caixa(V, B, w - V, m - B * .5, c=c * .4), caixa(V, m + B * .45, w - V, H - B, c=c * .4)))
    n['9'] = affine_transform(n['6'], [-1, 0, 0, -1, w, H])
    for a, b in n.items(): x0 = b.bounds[0]; g[a] = b; larg[a + str(H)] = w
    return g
larg = {}
def acento(t, w, H, k):
    x = w / 2; y = H + 44; a = 135 * k
    if t == 'agudo': return P((x - a * .42, y), (x + a * .28, y), (x + a * 1.05, y + a), (x + a * .1, y + a))
    if t == 'grave': return P((x - a * .1, y), (x + a * .6, y), (x + a * .02, y + a), (x - a * .92, y + a))
    if t == 'circ': return P((x - a * 1.15, y), (x - a * .4, y), (x, y + a * .46), (x + a * .4, y), (x + a * 1.15, y), (x + a * .42, y + a), (x - a * .42, y + a))
    if t == 'til': return P((x - a * 1.3, y), (x - a * .72, y + a * .02), (x - a * .5, y + a * .3), (x + a * .35, y + 0), (x + a * .95, y + a * .05), (x + a * 1.35, y + a * .85), (x + a * .78, y + a * .85), (x + a * .58, y + a * .56), (x - a * .26, y + a * .86), (x - a * .86, y + a * .8))
    if t == 'ced': return P((x - a * .3, 30), (x + a * .35, 30), (x + a * .25, -a * .3), (x + a * .62, -a * .3), (x + a * .5, -a * 1.12), (x - a * .75, -a * 1.12), (x - a * .62, -a * .68), (x + a * .02, -a * .68), (x - a * .02, -a * .52), (x - a * .4, -a * .52))
    return unary_union([box(x - a * .85, y, x - a * .2, y + a * .72), box(x + a * .2, y, x + a * .85, y + a * .72)])
MAI, MIN = desenha(700, 150, 134, 1), desenha(556, 136, 116, .86)
glifos = {}   # nome -> (forma, avanço); mapa: código -> nome
mapa = {}
def poe(ch, forma, av=None, nome=None):
    f = affine_transform(forma.buffer(0), [1, INCL, 0, 1, 0, 0]); nome = nome or f'u{ord(ch[0]):04X}'
    if av is None: x0, _, x1, _ = forma.bounds; x0 = max(x0, -34); f = translate(f, FOLGA - max(0, x0) + (-x0 if x0 < 0 else 0) * .35, 0); av = x1 - max(0, x0) + FOLGA * 2
    else: f = translate(f, FOLGA, 0); av += FOLGA * 2
    glifos[nome] = (f, round(av))
    for q in ch: mapa[ord(q)] = nome
for fonte, H, k, faz in ((MAI, 700, 1, str.upper), (MIN, 556, .86, str.lower)):
    for l, f in fonte.items():
        if l.isdigit():
            if H == 700: poe(l, f, 430)
            continue
        poe(faz(l), f, max(f.bounds[2] - 30 * k, 60) if l in 'ELFTKRXVYWZ' else None)
        w = f.bounds[2] + min(0, f.bounds[0]) * 0
        for base, t, cs in (('A', 'agudo', 'Á'), ('A', 'grave', 'À'), ('A', 'circ', 'Â'), ('A', 'til', 'Ã'), ('E', 'agudo', 'É'), ('E', 'circ', 'Ê'), ('I', 'agudo', 'Í'), ('O', 'agudo', 'Ó'), ('O', 'circ', 'Ô'), ('O', 'til', 'Õ'), ('U', 'agudo', 'Ú'), ('U', 'trema', 'Ü'), ('C', 'ced', 'Ç'), ('N', 'til', 'Ñ')):
            if base == l: poe(faz(cs), unary_union([f, acento(t, w * (1.12 if l == 'A' else 1), H, k)]), max(f.bounds[2] - 30 * k, 60) if l in 'ELF' else (f.bounds[2] if l != 'I' else 150 * k + 20))
B, V = 134, 150; pt = lambda x, y, s=V: box(x, y, x + s, y + s)
poe('.', pt(0, 0)); poe(',', P((0, 0), (V, 0), (V, V), (0, V)).union(P((V * .3, 0), (V, 0), (V * .45, -95), (0, -95)))); poe(':', unary_union([pt(0, 60), pt(0, 380)])); poe(';', unary_union([pt(0, 380), P((0, 0), (V, 0), (V, V), (0, V)), P((V * .3, 0), (V, 0), (V * .45, -95), (0, -95))]))
poe('·•', pt(0, 280, 130)); poe('!', unary_union([pt(0, 0), P((-8, 700), (V + 8, 700), (V * .8, 215), (V * .2, 215))])); poe('?', unary_union([pt(120, 0), box(120, 215, 270, 330), MAI['2'].intersection(box(-99, 300, 999, 900))]))
poe('-‐', box(0, 290, 250, 415)); poe('–', box(0, 290, 380, 415)); poe('—', box(0, 290, 560, 415)); poe('−', box(0, 290, 330, 415)); poe('+', unary_union([box(0, 290, 370, 415), box(122, 168, 247, 537)])); poe('×', unary_union([P((0, 180), (150, 180), (370, 520), (220, 520)), P((0, 520), (150, 520), (370, 180), (220, 180))]))
poe('/', P((-40, -40), (100, -40), (330, 740), (190, 740))); poe('(', P((200, 760), (60, 620), (60, 80), (200, -60), (290, -60), (185, 120), (185, 580), (290, 760))); poe(')', P((-20, 760), (120, 620), (120, 80), (-20, -60), (70, -60), (240, 100), (240, 600), (70, 760)))
mini = lambda l, s=.52: scale(MAI[l], s, s, origin=(0, 0))
poe('%', unary_union([mini('0', .5).buffer(0), P((60, -10), (190, -10), (520, 710), (390, 710)), translate(mini('0', .5), 365, 0)]).difference(box(0, 0, 0, 0)).union(translate(mini('0', .5), 0, 350)).difference(box(-20, -20, 217, 330).difference(P((60, -10), (190, -10), (520, 710), (390, 710)))), 580)
poe('º', unary_union([translate(mini('0', .5), 0, 350), box(0, 220, 215, 300)])); poe('ª', unary_union([translate(mini('A', .5), 0, 350), box(0, 220, 215, 300)])); poe("'’‘", P((0, 700), (V, 700), (V * .7, 440), (V * .15, 440))); poe('"“”', unary_union([P((d, 700), (d + V * .85, 700), (d + V * .6, 440), (d + V * .12, 440)) for d in (0, 185)]))
poe('$', unary_union([MAI['S'], box(160, -80, 275, 60), box(160, 640, 275, 780)])); poe('&', unary_union([MAI['8'].intersection(box(-9, 0, 400, 999)), P((190, 330), (330, 330), (520, 0), (350, 0))]))
estrela = Polygon([(330 + (360 if i % 2 == 0 else 158) * math.sin(i * math.pi / 5), 330 + (360 if i % 2 == 0 else 158) * math.cos(i * math.pi / 5)) for i in range(10)]); poe('★', estrela); poe('☆', estrela.difference(scale(estrela, .62, .62)))
poe('…', unary_union([pt(d, 0, 125) for d in (0, 200, 400)])); poe('°', translate(mini('0', .5), 0, 350)); poe('↑', P((150, 0), (150, 360), (0, 360), (215, 700), (430, 360), (280, 360), (280, 0))); poe('↓', P((150, 700), (150, 340), (0, 340), (215, 0), (430, 340), (280, 340), (280, 700))); poe('⏮', unary_union([box(0, 60, 110, 600), P((560, 60), (560, 600), (130, 330))]))
poe('◀', P((380, 40), (380, 620), (0, 330))); poe('▶', P((0, 40), (0, 620), (380, 330)))
def contornos(f, pen):
    for q in (f.geoms if isinstance(f, MultiPolygon) else [f]):
        if q.geom_type != 'Polygon' or q.area < 60: continue
        q = orient(q.simplify(.6), -1)
        for r in [q.exterior, *q.interiors]:
            p = [(round(x), round(y)) for x, y in list(r.coords)[:-1]]; pen.moveTo(p[0]); [pen.lineTo(v) for v in p[1:]]; pen.closePath()
gl, av = {}, {}
for n, (f, a) in {'.notdef': (box(0, 0, 200, 700), 260), 'space': (Polygon(), 190), **glifos}.items():
    pen = TTGlyphPen(None); f.is_empty or contornos(f, pen); gl[n] = pen.glyph(); av[n] = a
mapa |= {32: 'space', 160: 'space', 0x202F: 'space'}
fb = FontBuilder(1000, isTTF=True); fb.setupGlyphOrder(list(gl)); fb.setupCharacterMap(mapa); fb.setupGlyf(gl); fb.setupHorizontalMetrics({n: (av[n], gl[n].xMin if hasattr(gl[n], 'xMin') and gl[n].numberOfContours else 0) for n in gl})
fb.setupHorizontalHeader(ascent=930, descent=-190); fb.setupNameTable({'familyName': 'Limite', 'styleName': 'Regular', 'copyright': 'Ate o Limite, 2026'}); fb.setupOS2(sTypoAscender=930, sTypoDescender=-190, sTypoLineGap=0, usWinAscent=930, usWinDescent=190, usWeightClass=800, sCapHeight=700, sxHeight=556); fb.setupPost(italicAngle=-11)
fea = 'feature kern {\n' + ''.join(f'  pos {mapa[ord(a)]} {mapa[ord(b)]} {v};\n' for a, b, v in [(a, b, v) for ps, v in ((('AT', 'TA', 'LT', 'AV', 'VA', 'LV', 'LY', 'TO', 'PA', 'FA', 'YA', 'AY', 'RT', 'KO'), -26), (('RA', 'DA', 'OV', 'CA'), -10)) for p in ps for a, b in {(p[0], p[1]), (p[0].lower(), p[1].lower()), (p[0], p[1].lower())}]) + '} kern;'
from fontTools.feaLib.builder import addOpenTypeFeaturesFromString
addOpenTypeFeaturesFromString(fb.font, fea); fb.font.flavor = 'woff2'; fb.save('src/ui/limite.woff2'); shutil.copy('src/ui/limite.woff2', 'site/entrada/limite.woff2'); print(len(gl), 'letras,', os.path.getsize('src/ui/limite.woff2'), 'bytes')
if os.environ.get('FOLHA'):
    from PIL import Image, ImageDraw, ImageFont
    fb.font.flavor = None; fb.save('artifacts/limite.ttf'); im = Image.new('RGB', (1900, 1180), (22, 22, 22)); d = ImageDraw.Draw(im); F = lambda s: ImageFont.truetype('artifacts/limite.ttf', s)
    for y, s, t, c in ((20, 150, 'Até o Limite', '#ffc400'), (190, 110, 'ABCDEFGHIJKLM', '#fff'), (310, 110, 'NOPQRSTUVWXYZ', '#fff'), (430, 110, '0123456789 ÁÉÇÕÂÚ', '#ffc400'), (560, 90, 'Jogar  Mapa e missões  Garagem', '#fff'), (670, 90, 'Álbum de batidas  Festa  Opções', '#fff'), (780, 70, 'Missão cumprida! R$ 475.000 · 3º lugar 0:57,9', '#ffc400'), (870, 60, 'Velocidade Arrancada Curva Pancada (licença Novato) 50% ★★☆', '#fff'), (950, 40, 'Um controle, várias pessoas. Cinco desafios curtos; você joga? “Boas-Vindas” x+−×/', '#ddd'), (1010, 100, 'àèìòùãõêôçüñ & 1234', '#fff')): d.text((30, y), t, font=F(s), fill=c)
    im.save('artifacts/fonte.png')
