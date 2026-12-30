"""Compara a captura de um vídeo com a verdade gravada pelo Godot (tests/captura_video.gd).
  python medir_erro.py saida/lider_lado_cru.npz entrada/lider_lado.json 0.6 2
Argumentos: captura crua, verdade, segundo em que a captura começou e o --cada usado."""
import json
import sys

import numpy as np

from capturar import NOMES, limpar

sys.stdout.reconfigure(encoding="utf8")
z = np.load(sys.argv[1])
fps, inicio, cada = float(z["fps"]), float(sys.argv[3]), int(sys.argv[4])
limpa = limpar(z["cru"], z["fe"], fps)
verdade = json.load(open(sys.argv[2], encoding="utf8"))
quadro = {r["n"]: r for r in verdade}


def par(p, atraso):
    a, b, f = [], [], []
    for i in range(len(p)):
        r = quadro.get(round(inicio * 60) + i * cada + atraso)
        if r:
            cam = np.array(r["cam"]).reshape(3, 3)  # linhas: x, y, z da câmera
            v = np.array(r["j"]).reshape(13, 3)
            v = (v - v[2:4].mean(0)) @ cam.T  # no espaço da câmera, a partir do meio dos quadris
            a.append(p[i, :13] - p[i, 2:4].mean(0)); b.append(v); f.append(r["fase"])
    return np.array(a), np.array(b), np.array(f)


def angulo(p, a, b, c):
    u, v = p[:, a] - p[:, b], p[:, c] - p[:, b]
    return np.degrees(np.arccos(np.clip((u * v).sum(1) / np.linalg.norm(u, axis=1) / np.linalg.norm(v, axis=1), -1, 1)))


erros = {d: np.linalg.norm(np.subtract(*par(limpa, d)[:2])[:, 5:], axis=2).mean() for d in range(-6, 7)}
atraso = min(erros, key=erros.get)
print(f"melhor encaixe no tempo: {atraso} quadros de 1/60 s")
for rotulo, p in (("crua", z["cru"]), ("limpa", limpa)):
    a, b, f = par(p, atraso)
    k = np.median(np.linalg.norm(b[:, 0] - b[:, 2], axis=1)) / np.median(np.linalg.norm(a[:, 0] - a[:, 2], axis=1))
    # O detector marca pontos um pouco diferentes dos nossos (orelhas no lugar do alto da cabeça): tira a diferença fixa
    d = a * k - b
    e = np.abs(d - np.median(d, axis=0)) * 1000
    fixo = np.linalg.norm(np.median(d, axis=0), axis=1) * 1000
    print(f"\n{rotulo}: escala {k:.2f}; erro médio em mm (na imagem / em profundidade)")
    for j, n in enumerate(NOMES):
        if j not in (2, 3):
            print(f"  {n:12} {np.hypot(e[:, j, 0], e[:, j, 1]).mean():5.0f} / {e[:, j, 2].mean():4.0f}   diferença fixa {fixo[j]:.0f}; confiança {z['fe'][:, j].mean():.2f}")
    for fase in dict.fromkeys(f):
        m = f == fase
        dif = [np.abs(angulo(a, 2 + s, 9 + s, 11 + s) - angulo(b, 2 + s, 9 + s, 11 + s))[m].mean() for s in (0, 1)]
        tremor = lambda q: np.linalg.norm(np.diff(q[m][:, 5:], 2, axis=0), axis=2).mean() * 1000 if m.sum() > 3 else 0
        print(f"  {fase:9} total {np.linalg.norm(e[m][:, [0, 1, *range(4, 13)]], axis=2).mean():4.0f} mm; joelho erra {dif[0]:.0f}° (longe da câmera) e {dif[1]:.0f}° (perto); tremor {tremor(a * k):.0f} mm, na verdade {tremor(b):.0f}")
