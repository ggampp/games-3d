"""Recorta os passos das caminhadas gravadas no ElevenLabs (modelo eleven_text_to_sound_v3) e os prepara para
o jogo: sons/passo_<piso>_<n>.ogg andando e sons/corre_<piso>_<n>.ogg correndo, um passo por arquivo.
Uso: python sons.py     As gravações ficam em ../originais/sons_passos/, fora do Git. Precisa de numpy, scipy e ffmpeg."""
import os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt

AQUI = os.path.dirname(os.path.abspath(__file__))
SONS = os.path.join(AQUI, '..', '..', '..', 'sons')
DE = os.path.join(AQUI, '..', '..', '..', '..', 'originais', 'sons_passos')
R = 44100
Q = 220 # amostras por medida do volume: 5 ms
# gravação: (nome no jogo, menor tempo entre passos, maior duração)     O que se pediu:
FITAS = {
    'terra': ('passo_terra', 0.34, 0.36),       # Hiking boots walking at a steady pace on a dirt trail, firm gritty footsteps, loud close-mic foley, dry
    'folha': ('passo_folha', 0.34, 0.42),       # Hiking boots walking at a steady pace over fallen leaves and twigs, crunchy leafy footsteps, loud close-mic foley, dry
    'tabua': ('passo_tabua', 0.60, 0.34),       # Slow single boot footsteps on outdoor wooden planks, hollow woody knock, clear silence between each step
    'piso': ('passo_piso', 0.50, 0.30),         # Slow single rubber-soled boot footsteps on outdoor concrete, firm dull tap, clear silence between each step
    'terra_corre': ('corre_terra', 0.28, 0.28), # Person running in heavy boots on packed dirt, strong distinct gritty footfalls
    'folha_corre': ('corre_folha', 0.50, 0.34), # Person running in heavy boots through forest leaf litter, strong distinct crunchy footfalls
}


def le(f):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{DE}/{f}.mp3', '-f', 'f32le', '-ac', '1', '-ar', str(R), '-'], capture_output=True, check=True).stdout
    return sosfilt(butter(2, 50, 'highpass', fs=R, output='sos'), np.frombuffer(b, np.float32).astype(float))


def volume(x):
    n = len(x) // Q
    return 20 * np.log10(np.sqrt(np.mean(x[:n * Q].reshape(-1, Q) ** 2, 1)) + 1e-6)


def passos(x, vao, dur):
    """Começo de cada passo: onde o volume sobe depois do silêncio. O calcanhar e a ponta ficam juntos."""
    e = volume(x)
    alto = np.percentile(e, 99) - 17
    out = []
    ate = -1.0
    for i in np.flatnonzero(e > alto):
        t = i * Q / R
        if t < ate:
            continue
        ate = t + vao
        a = max(0, int((t - 0.012) * R))
        p = x[a:a + int(dur * R)].copy()
        if len(p) < int(dur * R):
            continue
        if np.argmax(volume(p)) * Q / R > 0.16: # pegou o começo do passo seguinte
            continue
        p[:int(0.006 * R)] *= np.linspace(0, 1, int(0.006 * R))
        f = int(dur * 0.4 * R)
        p[-f:] *= np.cos(np.linspace(0, np.pi / 2, f)) ** 2
        out.append(p)
    return out


def main():
    for fita, (nome, vao, dur) in FITAS.items():
        ps = passos(le(fita), vao, dur)
        ps.sort(key=lambda p: -np.sum(p ** 2)) # os mais nítidos
        achados = len(ps)
        for n, p in enumerate(ps[:6], 1):
            forte = np.sort(volume(p))[-8:].mean() # os 40 ms mais fortes: é o que se ouve como força do passo
            y = np.tanh(p * 10 ** ((-15 - forte) / 20) * 1.1)
            subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(R), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', f'{SONS}/{nome}_{n}.ogg'],
                input=(y * 32000).astype('<i2').tobytes(), check=True)
            print(f'{nome}_{n}  força {forte:.0f} dB  pico {np.abs(y).max():.2f}  ', ''.join(' .:-=+*#%@'[int(np.clip((v + 50) / 40 * 9, 0, 9))] for v in volume(y)[::2]))
        print(f'  {achados} passos em {fita}')


if __name__ == '__main__':
    main()
