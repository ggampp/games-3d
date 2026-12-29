"""Calcula o casco e os para-lamas da Fubica e grava modelos/fubica.sculta. Uso: python scripts/casco_fusca.py
As curvas abaixo são o desenho do carro: mexa nelas, rode este arquivo e depois `npm run carros`.
Os vidros, as peças e os detalhes ficam em modelos/fubica_extra.sculta. Precisa de numpy e scipy."""
import numpy as np
from scipy.interpolate import PchipInterpolator

def curva(*p): p = sorted(p); return PchipInterpolator([a for a, _ in p], [b for _, b in p])
ss = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
le = lambda a, b, t: a + (b - a) * t
arco = lambda u, k: (1 - u ** k) ** (1 / k)

# s = metros à frente do centro. Silhueta de lado: teto até o alto do para-brisa, depois o capô.
topo = curva((-1.97, .44), (-1.93, .58), (-1.82, .75), (-1.62, .93), (-1.35, 1.105), (-1.05, 1.275), (-.75, 1.395), (-.4, 1.485), (-.05, 1.515), (.25, 1.495), (.46, 1.415))
capo = curva((.80, 1.0), (1.0, .972), (1.25, .905), (1.5, .80), (1.7, .675), (1.84, .55), (1.93, .43))
meia = curva((-1.97, .27), (-1.85, .40), (-1.6, .52), (-1.3, .60), (-1.0, .655), (-.6, .70), (0, .722), (.4, .715), (.8, .665), (1.1, .585), (1.4, .50), (1.65, .42), (1.82, .33), (1.93, .22))
fundo = curva((-1.97, .40), (-1.8, .32), (-1.5, .26), (-1.2, .24), (1.3, .24), (1.6, .28), (1.8, .34), (1.93, .38))
quadra = curva((-1.97, 2.4), (-1.5, 2.8), (-1.0, 4.0), (-.5, 5.0), (.46, 5.4), (.8, 4.0), (1.0, 3.0), (1.4, 2.5), (1.93, 2.3))
ESTACOES = [-1.97, -1.94, -1.88, -1.79, -1.67, -1.53, -1.37, -1.2, -1.02, -.84, -.65, -.45, -.24, -.02, .18, .34, .46, .80, .93, 1.08, 1.24, 1.4, 1.55, 1.68, 1.79, 1.87, 1.93]
fecha = lambda z: 1 - .24 * ss(.88, 1.56, z)  # a cabine inclina para dentro acima do cinto

def secao(s, d):
    """Contorno de uma fatia, encolhido de d metros."""
    w, b, t, k = meia(s) - d, fundo(s) + d, (topo(s) if s < .6 else capo(s)) - d, quadra(s)
    m = le(b, t, .3); lado = [(w * .45, b), (w * .86, b), (w * .965, le(b, m, .35))]
    for u in (0, .2, .4, .56, .69, .79, .87, .93, .97, .993): z = le(m, t, u); lado.append((w * fecha(z) * arco(u, k), z))
    return lado + [(-x, z) for x, z in reversed(lado)]

# Para-lamas: distância, lado de dentro, lado de fora, barra e topo.
FRENTE = [(.60, .54, .735, .29, .40), (.68, .54, .775, .28, .53), (.79, .52, .82, .27, .675), (.93, .50, .853, .26, .805), (1.08, .48, .868, .25, .885), (1.24, .45, .872, .25, .915), (1.40, .41, .870, .26, .905), (1.56, .36, .860, .28, .86), (1.70, .31, .838, .31, .80), (1.81, .26, .80, .34, .735), (1.89, .21, .74, .37, .66), (1.935, .17, .66, .41, .57)]
TRAS = [(-1.945, .18, .62, .45, .54), (-1.905, .22, .70, .41, .63), (-1.83, .28, .77, .37, .73), (-1.71, .35, .825, .33, .82), (-1.56, .42, .857, .29, .885), (-1.40, .47, .870, .26, .92), (-1.24, .50, .872, .25, .92), (-1.08, .52, .866, .25, .88), (-.93, .54, .850, .26, .795), (-.79, .55, .818, .27, .665), (-.68, .55, .775, .28, .53), (-.60, .55, .735, .29, .40)]
def aba(x0, x1, b, t):
    return [(x0, b), (le(x0, x1, .9), b), (le(x0, x1, .975), le(b, t, .07))] + [(le(x0, x1, arco(u, 2.9)), le(b, t, u)) for u in (.2, .36, .5, .62, .73, .82, .9, .96, .99)] + [(x0, t)]

def loft(nome, fatias): return f"{nome} = loft([" + ', '.join(f"({s:g}, [" + ', '.join(f"({x:.4f}, {z:.4f})" for x, z in p) + '])' for s, p in fatias) + ']) | rot(90, 0, 0)\n'
casco = lambda nome, d: loft(nome, [(s, secao(s, d)) for s in ESTACOES])
saida = '# Fubica: um Fusca. Arquivo gerado por scripts/casco_fusca.py; as peças estão em fubica_extra.sculta.\n'
saida += casco('_casco', 0) + casco('_por_dentro', .022) + casco('_por_fora', -.007) + loft('_nucleo', [(s, secao(s, .075)) for s in ESTACOES[2::3]])
saida += loft('_abaF0', [(s, aba(*q)) for s, *q in FRENTE]) + loft('_abaT0', [(s, aba(*q)) for s, *q in TRAS])
open('modelos/fubica.sculta', 'w', encoding='utf8', newline='\n').write(saida)
