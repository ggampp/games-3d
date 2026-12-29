"""Junta as texturas do Muse (originais/texturas) em duas pilhas: o chão e as fachadas. Uso: npm run texturas"""
from PIL import Image
D, S = 'originais/texturas/', 'public/texturas/'
abre = lambda n: Image.open(f'{D}{n}.png').convert('RGB')
def pilha(ims, lado, saida, q):
    f = Image.new('RGB', (lado, lado * len(ims)))
    for i, im in enumerate(ims): f.paste(im.resize((lado, lado), Image.LANCZOS), (0, i * lado))
    f.save(S + saida, quality=q, method=6); print(saida, f.size)
# A ordem é a das camadas em src/render/texturas.ts.
pilha([abre(n) for n in ('asfalto', 'calcada_onda', 'calcada_pedra', 'areia', 'grama', 'mata', 'rocha', 'concreto', 'placas', 'telha', 'laje', 'container', 'folha')], 512, 'chao.webp', 82)
# As seis lojas viram duas fileiras de três, para caber numa camada quadrada.
l = abre('lojas'); w = l.width // 2; lojas = Image.new('RGB', (1024, 1024))
for i in range(2): lojas.paste(l.crop((i * w, 0, (i + 1) * w, l.height)).resize((1024, 512), Image.LANCZOS), (0, i * 512))
pilha([abre('fachada_' + n) for n in 'abcd'] + [lojas], 1024, 'fachadas.webp', 82)
