"""Números comuns da litorina e do carro de passageiros: seção, frente, janelas e lugares na folha de pintura (2048).
Usado pela malha (trem.py) e pela pintura (pinta_trem.py). Metros, y=0 no topo do trilho."""
import numpy as np
from math import sin, cos, pi, hypot
N = 2048; S = 186.          # px por metro na faixa da lateral (11 m = 2046 px)
NS = 280.                   # px por metro na frente
# seção da caixa (x, y) de baixo para cima; reta entre y 1,20 e 2,76, onde ficam as janelas
SEC = np.array([(1.36, .78), (1.46, .92), (1.5, 1.16), (1.5, 1.62), (1.5, 1.86), (1.5, 2.72), (1.475, 2.93), (1.40, 3.10), (1.22, 3.31), (.92, 3.50), (.50, 3.65), (0., 3.70)])
PER = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(SEC, axis=0).T))]); PT = PER[-1]
meia = lambda y: float(np.interp(y, SEC[:, 1], SEC[:, 0]))         # meia largura naquela altura
per = lambda y: float(np.interp(y, SEC[:, 1], PER))                 # caminho desde a barra até a altura y
ALT = PT * S                                                        # altura da faixa em px
def lado(z, s): return abs(z) * S + 1, (PT - s) * S                 # (z, caminho) -> px; os dois lados e as duas metades usam a mesma pintura
# frente da litorina: começa em Z0 e avança `ext(y)`
Z0, FRENTE, EXPO = 9.0, 11., 2.7
EXT = np.array([(.40, 1.64), (.78, 1.76), (1.16, 1.87), (1.62, 1.90), (1.86, 1.87), (2.1, 1.78), (2.72, 1.48), (2.93, 1.36), (3.10, 1.23), (3.31, 1.02), (3.50, .76), (3.65, .43), (3.70, 0.)])
ext = lambda y: float(np.interp(y, EXT[:, 1 - 1], EXT[:, 1]))
def ponto_frente(t, y, fora=0., w=None):
    """t de 0 (lado +x) a 1 (lado -x), 0,5 no meio"""
    a = t * pi; c, s = cos(a), sin(a); W = (meia(y) if w is None else w) + fora; E = ext(y) + fora; e = 2 / EXPO
    return np.array([W * np.sign(c) * abs(c) ** e, y, Z0 + E * abs(s) ** e])
_t = np.linspace(0, .5, 400); _q = np.array([ponto_frente(t, 1.6) for t in _t]); _a = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(_q, axis=0), axis=1))]); AMAX = float(_a[-1])
arco_de = lambda t: float(np.interp(min(t, 1 - t), _t, _a)); t_de = lambda a: float(np.interp(a, _a, _t))   # metros a partir da emenda com a lateral
FX, FY = 6, 756                                                     # canto da frente na folha
def frente(t, s): return FX + min(arco_de(t) * NS, 838), FY + (PT - s) * NS   # s pode ser negativo no avental
# retângulos arredondados na frente: (a0, a1, y0, y1, raio), metade espelhada; o do meio atravessa o eixo
VIDROS_F = [(.14, .54, 2.04, 2.62, .15), (.70, AMAX - .86, 2.02, 2.70, .18), (AMAX - .70, AMAX + .70, 2.02, 2.70, .15)]
# janelas da lateral: (z, y, largura, altura, raio), só a metade z > 0
JAN = {'litorina': [(z, 2.29, 1.12, .66, .13) for z in (.80, 2.42, 4.04, 5.66)] + [(8.10, 2.27, .50, .74, .15)],
       'carro_serra': [(z, 2.29, 1.05, .68, .13) for z in (0., 1.72, 3.44, 5.16, 6.88)] + [(8.95, 2.25, .46, .78, .16)]}
PORTA = {'litorina': (8.10, .92), 'carro_serra': (8.95, .84)}      # centro e largura; vai da barra até y 2,82
FIM = {'litorina': 9.0, 'carro_serra': 9.55}
# demais lugares da folha (x0, y0, x1, y1)
R = dict(truque=(866, 760, 2042, 1120), roda=(866, 1136, 1242, 1512), motor=(1262, 1136, 2042, 1400), tanque=(1262, 1416, 2042, 1640), ferro=(866, 1532, 1242, 1900), latao=(1262, 1656, 1640, 1740), prata=(1262, 1756, 1640, 1960), borracha=(1656, 1656, 2042, 1896), lente=(1656, 1912, 1780, 2036), vermelha=(1790, 1912, 1914, 2036), branca=(1924, 1912, 2042, 2036), vinho=(866, 1916, 1242, 2040))
TOPO = (6, 756, 846, 1980)                                          # cabeceira do carro: 3,1 m de largura por PT+... ; mesma área da frente
ZT, ZE = 7.35, 1.22                                                 # centro do truque e meia distância entre eixos (litorina); no carro ZT = 6.75
RODA = .46; BITOLA = .80
def janela(j, n=4):
    """contorno anti-horário (z, y) de uma janela"""
    z, y, w, h, r = j; P = []
    for cx, cy, a0 in ((1, 1, 0), (-1, 1, pi / 2), (-1, -1, pi), (1, -1, 3 * pi / 2)):
        for i in range(n): a = a0 + pi / 2 * i / (n - 1); P.append((z + cx * (w / 2 - r) + r * cos(a), y + cy * (h / 2 - r) + r * sin(a)))
    return np.array(P)
