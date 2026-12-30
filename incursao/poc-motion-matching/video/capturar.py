"""Captura o movimento de uma pessoa em um vídeo e entrega 13 juntas por quadro, nos eixos do jogo.

  python capturar.py entrada/video.mp4 [inicio] [fim] [--sai nome] [--fps 60] [--vira graus]

Grava em saida/<nome>.json (dados) e saida/<nome>.jpg (folha de conferência, com o esqueleto por cima).
Precisa de mediapipe, opencv-python, numpy e scipy, e do modelo em modelo/pose_landmarker_heavy.task:
https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task

O que sai: metros, Y para cima, frente do corpo em -Z, X para a direita dele, chão em 0. A ordem é a de
scripts/ragdoll.gd e de BODY em mocap/converter.py: ombros, quadris, cabeça, cotovelos, mãos, joelhos, tornozelos
(esquerda e depois direita). `raiz` fica zerada: um vídeo de uma câmera só não diz quanto a pessoa andou."""
import argparse
import json
import os
import pathlib

os.environ.setdefault("GLOG_minloglevel", "3")
import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks.python import BaseOptions, vision
from scipy.ndimage import gaussian_filter1d, median_filter

AQUI = pathlib.Path(__file__).parent
NOMES = ["ombro_e", "ombro_d", "quadril_e", "quadril_d", "cabeca", "cotovelo_e", "cotovelo_d", "mao_e", "mao_d",
         "joelho_e", "joelho_d", "tornozelo_e", "tornozelo_d"]
MARCOS = [11, 12, 23, 24, (7, 8), 13, 14, 15, 16, 25, 26, 27, 28]  # índices do MediaPipe; cabeça: meio das orelhas
PONTAS = [31, 32]  # dedão de cada pé: dá a direção e a inclinação do pé
OSSOS = [(0, 5), (5, 7), (1, 6), (6, 8), (2, 9), (9, 11), (3, 10), (10, 12)]  # do pai para o filho
LIGA = [(0, 1), (2, 3), (0, 2), (1, 3), *OSSOS]
ESQUERDA = {0, 2, 5, 7, 9, 11}


def detectar(video, inicio, fim, cada=1):
    """Juntas de cada quadro: metros no espaço da câmera (x direita, y cima, z para quem filma), pixels e confiança."""
    cap = cv2.VideoCapture(str(video))
    fps = cap.get(cv2.CAP_PROP_FPS)
    a, b = int(inicio * fps), int(fim * fps) if fim else 10 ** 9
    op = vision.PoseLandmarkerOptions(
        base_options=BaseOptions(model_asset_buffer=(AQUI / "modelo/pose_landmarker_heavy.task").read_bytes()),
        running_mode=vision.RunningMode.VIDEO)
    mundo, tela, fe, imgs, n = [], [], [], [], -1
    with vision.PoseLandmarker.create_from_options(op) as olho:
        while True:
            ok = cap.grab()
            n += 1
            if not ok or n >= b:
                break
            if n < a or (n - a) % cada:
                continue
            q = cap.retrieve()[1]
            r = olho.detect_for_video(mp.Image(mp.ImageFormat.SRGB, cv2.cvtColor(q, cv2.COLOR_BGR2RGB)), int(n * 1000 / fps))
            if r.pose_world_landmarks:
                w = np.array([[k.x, -k.y, -k.z] for k in r.pose_world_landmarks[0]])
                s = np.array([[k.x * q.shape[1], k.y * q.shape[0]] for k in r.pose_landmarks[0]])
                v = np.array([k.visibility for k in r.pose_landmarks[0]])
            else:
                w, s, v = np.full((33, 3), np.nan), np.full((33, 2), np.nan), np.zeros(33)
            pega = lambda m: np.array([m[list(i)].mean(0) if isinstance(i, tuple) else m[i] for i in [*MARCOS, *PONTAS]])
            mundo.append(pega(w)); tela.append(pega(s)); fe.append(pega(v))
            if len(mundo) % 6 == 1:
                imgs.append((len(mundo) - 1, cv2.resize(q, (480, round(480 * q.shape[0] / q.shape[1])))))
    return np.array(mundo), np.array(tela), np.array(fe), fps / cada, imgs, cap.get(cv2.CAP_PROP_FRAME_WIDTH)


def limpar(p, fe, fps, corte=6.0):
    """Tampa falhas, tira picos, amacia e devolve ossos de comprimento fixo."""
    p = p.copy()
    t = np.arange(len(p))
    vazio = np.isnan(p[:, :, 0])
    for j in range(p.shape[1]):
        # Só troca por interpolação o que sumiu ou falhou por um instante. Junta escondida por muito tempo fica
        # como o detector supôs: interpolar um trecho longo deu erro bem maior (joelho de 18 para 57 graus).
        fraco = (fe[:, j] < 0.35) & ~vazio[:, j]
        for g in np.split(np.flatnonzero(fraco), np.flatnonzero(np.diff(np.flatnonzero(fraco)) > 1) + 1):
            if len(g) > fps * 0.2:
                fraco[g] = False
        bom = ~(vazio[:, j] | fraco)
        if bom.sum() < 2:
            continue
        for c in range(3):
            p[:, j, c] = np.interp(t, t[bom], p[bom, j, c])
    p = median_filter(p, (max(3, int(fps * 0.05) | 1), 1, 1))
    p = gaussian_filter1d(p, fps / (2 * np.pi * corte), axis=0)  # guarda o que muda até uns `corte` Hz
    meio = np.median(np.linalg.norm(p[:, [b for _, b in OSSOS]] - p[:, [a for a, _ in OSSOS]], axis=2), axis=0)
    for lado in range(0, len(OSSOS), 1):  # os dois lados do corpo têm o mesmo tamanho
        par = lado + 2 if lado % 4 < 2 else lado - 2
        if lado < par:
            meio[lado] = meio[par] = (meio[lado] + meio[par]) / 2
    q = p.copy()
    for (a, b), L in zip(OSSOS, meio):
        d = p[:, b] - p[:, a]
        q[:, b] = q[:, a] + d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6) * L
    q[:, 13:] = q[:, 11:13] + p[:, 13:] - p[:, 11:13]
    return q


def orientar(p, vira=None):
    """Gira tudo de uma vez para a frente do corpo ficar em -Z e põe o chão em 0."""
    lado = (p[:, 1] - p[:, 0]) + (p[:, 3] - p[:, 2])
    frente = np.cross([0, 1, 0], lado)[:, [0, 2]]
    rumo = np.degrees(np.arctan2(*-frente.mean(0))) if vira is None else vira
    a = np.radians(-rumo)
    R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    q = p @ R.T
    q[:, :, [0, 2]] -= (q[:, 2:3, [0, 2]] + q[:, 3:4, [0, 2]]) / 2
    q[:, :, 1] -= q[:, 11:, 1].min(1, keepdims=True)  # o pé mais baixo encosta no chão: não vale para quem está no ar
    return q, rumo


def folha(arquivo, imgs, tela, largura):
    k = 480 / largura
    pinta = []
    passo = max(1, len(imgs) // 20)
    for n, im in imgs[::passo][:20]:
        for a, b in LIGA:
            if not np.isnan(tela[n][[a, b]]).any():
                cor = (80, 200, 255) if {a, b} <= ESQUERDA else (255, 160, 60)  # esquerda amarela, direita azul
                cv2.line(im, tuple(int(x * k) for x in tela[n][a]), tuple(int(x * k) for x in tela[n][b]), cor, 2, cv2.LINE_AA)
        cv2.putText(im, str(n), (6, 22), 0, 0.7, (0, 230, 255), 2)
        pinta.append(im)
    while len(pinta) % 5:
        pinta.append(np.zeros_like(pinta[0]))
    cv2.imwrite(str(arquivo), np.vstack([np.hstack(pinta[i:i + 5]) for i in range(0, len(pinta), 5)]), [1, 85])


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("video"); ap.add_argument("inicio", nargs="?", type=float, default=0); ap.add_argument("fim", nargs="?", type=float)
    ap.add_argument("--sai"); ap.add_argument("--fps", type=float, default=60); ap.add_argument("--vira", type=float); ap.add_argument("--cada", type=int, default=1)
    A = ap.parse_args()
    nome = A.sai or pathlib.Path(A.video).stem
    cru, tela, fe, fps, imgs, largura = detectar(A.video, A.inicio, A.fim, A.cada)
    achou = float((~np.isnan(cru[:, 0, 0])).mean())
    if achou < 0.5:
        raise SystemExit(f"só achei a pessoa em {achou:.0%} dos quadros")
    p, rumo = orientar(limpar(cru, fe, fps), A.vira)
    n = max(2, round((len(p) - 1) * A.fps / fps) + 1)
    t = np.linspace(0, len(p) - 1, n)
    q = np.array([[np.interp(t, np.arange(len(p)), p[:, j, c]) for c in range(3)] for j in range(p.shape[1])]).transpose(2, 0, 1)
    (AQUI / "saida").mkdir(exist_ok=True)
    (AQUI / f"saida/{nome}.json").write_text(json.dumps({
        "video": pathlib.Path(A.video).name, "trecho": [A.inicio, A.fim], "hz": A.fps, "rumo": round(float(rumo), 1), "juntas": [*NOMES, "ponta_e", "ponta_d"],
        "confianca": dict(zip([*NOMES, "ponta_e", "ponta_d"], fe.mean(0).round(2).tolist())),
        "samples": q.reshape(n, -1).round(4).tolist()}), encoding="utf8")
    np.savez_compressed(AQUI / f"saida/{nome}_cru.npz", cru=cru, tela=tela, fe=fe, fps=fps)
    folha(AQUI / f"saida/{nome}.jpg", imgs, tela, largura)
    print(f"{nome}: {len(cru)} quadros a {fps:.0f}/s, pessoa em {achou:.0%}; menos confiável: "
          + ", ".join(f"{a} {b:.2f}" for a, b in sorted(zip(NOMES, fe.mean(0)), key=lambda x: x[1])[:3]))
