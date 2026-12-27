"""Prepara os sons dos veículos gerados no ElevenLabs (eleven_text_to_sound_v3): os motores viram laços sem
emenda, ligar e desligar perdem o silêncio das pontas, e as gravações com várias pancadas são recortadas.
Uso: python sons.py     As gravações ficam em ../originais/sons_veiculos/leva2/, fora do Git."""
import os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt

AQUI = os.path.dirname(os.path.abspath(__file__))
SONS = os.path.join(AQUI, '..', '..', '..', 'sons')
DE = os.path.join(AQUI, '..', '..', '..', '..', 'originais', 'sons_veiculos', 'leva2')
R = 44100
Q = 220
LACOS = ['moto_lenta', 'moto_acelera', 'quadri_lenta', 'quadri_acelera', 'jipe_lenta', 'jipe_acelera', 'pneu']
UNICOS = ['moto_liga', 'moto_desliga', 'quadri_liga', 'quadri_desliga', 'jipe_liga', 'jipe_desliga']
FITAS = {'suspensao': (0.5, 0.55), 'poca': (0.6, 0.85), 'muda': (0.45, 0.65)} # menor tempo entre duas e duração


def le(f):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{DE}/{f}.mp3', '-f', 'f32le', '-ac', '1', '-ar', str(R), '-'], capture_output=True, check=True).stdout
    return sosfilt(butter(2, 35, 'highpass', fs=R, output='sos'), np.frombuffer(b, np.float32).astype(float))


def grava(nome, y):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(R), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', f'{SONS}/{nome}.ogg'],
        input=(np.clip(y, -0.98, 0.98) * 32000).astype('<i2').tobytes(), check=True)


def volume(x):
    n = len(x) // Q
    return 20 * np.log10(np.sqrt(np.mean(x[:n * Q].reshape(-1, Q) ** 2, 1)) + 1e-6)


def acerta(x, db):
    y = x * 10 ** (db / 20) / np.sqrt(np.mean(x ** 2))
    return np.tanh(y * 1.05) if np.abs(y).max() > 0.95 else y


def desenho(x, passo=8):
    return ''.join(' .:-=+*#%@'[int(np.clip((v + 50) / 40 * 9, 0, 9))] for v in volume(x)[::passo])


def main():
    for f in LACOS:
        x = le(f)
        e = volume(x)
        plano = np.convolve(10 ** (e / 20), np.ones(60) / 60, 'same') # tira a oscilação lenta: num laço ela vira ciclo
        ganho = np.interp(np.arange(len(x)), np.arange(len(plano)) * Q, np.median(plano) / np.maximum(plano, np.median(plano) * 0.4))
        x = (x * ganho)[int(0.15 * R):-int(0.15 * R)]
        n = int(0.6 * R)
        k = np.linspace(0, np.pi / 2, n)
        y = x[:-n].copy()
        y[:n] = x[:n] * np.sin(k) + x[-n:] * np.cos(k) # o fim se funde ao começo
        y = acerta(y, -18)
        grava(f + '_1', y)
        print(f'{f:15s} {len(y) / R:.2f} s  oscila {volume(y).std():.1f} dB  emenda {abs(y[0] - y[-1]):.3f}  {desenho(y)}')
    for f in UNICOS:
        x = le(f)
        e = volume(x)
        vivo = np.flatnonzero(e > e.max() - 34)
        x = x[max(0, vivo[0] * Q - 400):min(len(x), (vivo[-1] + 8) * Q)]
        n = int(0.25 * R)
        x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
        y = acerta(x, -16)
        grava(f + '_1', y)
        print(f'{f:15s} {len(y) / R:.2f} s  {desenho(y)}')
    for f, (vao, dur) in FITAS.items():
        x = le(f)
        e = volume(x)
        alto = np.percentile(e, 99) - (24 if f == 'muda' else 14)
        ps = []
        ate = -1.0
        for i in np.flatnonzero(e > alto):
            t = i * Q / R
            if t < ate:
                continue
            ate = t + vao
            a = max(0, int((t - 0.015) * R))
            p = x[a:a + int(dur * R)].copy()
            if len(p) < int(dur * 0.6 * R) or np.argmax(volume(p)) * Q / R > 0.3:
                continue
            n = int(len(p) * 0.45)
            p[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2
            p[:300] *= np.linspace(0, 1, 300)
            ps.append(p)
        ps.sort(key=lambda p: -np.sum(p ** 2))
        for n, p in enumerate(ps[:4], 1):
            forte = np.sort(volume(p))[-16:].mean()
            y = np.tanh(p * 10 ** ((-12 - forte) / 20) * 1.05)
            grava(f'{f}_{n}', y)
            print(f'{f}_{n:<12d} {len(y) / R:.2f} s  {desenho(y, 3)}')
        print(f'  {len(ps)} em {f}')


if __name__ == '__main__':
    main()
