"""Prepara a trilha e as falas geradas no ElevenLabs (eleven_music_v2_5 e eleven_v4) para o jogo:
  sons/voz_<quem>_<fala>_<n>.ogg    uma frase por arquivo, cortada pelos silêncios da gravação
  sons/musica_<nome>_1.ogg          laços sem emenda (base, mata, combate, fuga) e dois fechos (vitoria, derrota)
Uso: python sons.py [conferir] [batedora lider pesado radio musica]      Com `conferir`, o Whisper ouve cada frase e a compara com o texto.
As gravações ficam em ../originais/sons_vozes e sons_musica, fora do Git. Precisa de numpy, scipy e ffmpeg."""
import concurrent.futures
import difflib
import os
import re
import subprocess
import sys
import unicodedata

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.signal import butter, sosfilt, sosfiltfilt

AQUI = os.path.dirname(os.path.abspath(__file__))
SONS = os.path.join(AQUI, "..", "..", "..", "sons")
DE = os.environ.get("ORIGINAIS", os.path.join(AQUI, "..", "..", "..", "..", "originais"))
R = 44100

# Quem fala, com a voz do ElevenLabs, e as frases na ordem da gravação: (fala no jogo, texto). Cada gravação tem duas tomadas.
COMUNS = ["recarga", "recarga", "abate", "abate", "ferido", "volta", "socorre", "certo", "certo", "alarme", "acampamento", "onda", "motor", "municao"]
TEXTOS = {
    "batedora": ("Shaiane", ["marca"] + COMUNS, """Inimigos marcados.|Recarregando!|Trocando o carregador, me cubram!|Alvo abatido.|Menos um.|Fui atingida!|Obrigada. Estou de volta.
        |Aguenta firme, já vou te levantar!|Entendido.|Estou indo.|Eles nos viram!|Acampamento à vista. Silêncio agora.|Vem mais gente!|Estou ouvindo motores!|Estou quase sem munição!"""),
    "lider": ("Felipe Pires", ["morteiro", "avancem", "fogo", "comigo", "segurem"] + COMUNS, """Morteiro a caminho, afastem-se!|Avancem para a posição!|Fogo no alvo!|Equipe, comigo!|Segurem a posição!
        |Recarregando!|Trocando o carregador, me cubram!|Alvo abatido.|Menos um.|Fui atingido!|Obrigado. Estou de volta.|Aguenta firme, já vou te levantar!|Entendido.|Estou indo.
        |Fomos vistos! Preparem-se!|Acampamento à vista. Com calma, equipe.|Lá vem mais gente!|Motores! Estão vindo de carro!|Estou quase sem munição!"""),
    "pesado": ("Lucas, Deep & Profound", ["supressao"] + COMUNS, """Fogo de supressão! Vão, vão!|Recarregando!|Trocando a fita, me cubram!|Alvo abatido.|Menos um.|Fui atingido!|Valeu. Estou de volta.
        |Aguenta firme, já vou te levantar!|Entendido.|Estou indo.|Eles viram a gente!|Olha o acampamento ali na frente.|Tem mais gente chegando!|Escutem, são motores!|Estou quase sem munição!"""),
    "radio": ("Nassif", ["pronto", "terra", "cumprido", "fuga", "onda", "vindo", "chao", "decola", "perda", "derrota", "posto", "defesa", "base"],
        """Missão recebida. O helicóptero está pronto.|Equipe em terra. Boa sorte aí embaixo.|Objetivo cumprido. Sigam para a extração.|Objetivo cumprido, mas a extração está longe. Corram!
        |Atenção, equipe: mais inimigos na sua direção.|Helicóptero a caminho. Segurem a clareira.|Estamos no chão. Embarquem, embarquem!|Decolando. Vamos para casa.|Perdemos contato com um dos operadores.
        |Equipe, respondam... Alguém na escuta?|O posto está sob ataque. Cheguem lá depressa!|Preparem-se, lá vem outra onda.|Bom trabalho, equipe. Descansem."""),
}
LACOS = ["base", "mata", "combate", "fuga"]
FECHOS = ["vitoria", "derrota"]


def le(f, canais=1):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(DE, f), "-f", "f32le", "-ac", str(canais), "-ar", str(R), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, np.float32).astype(float).reshape(-1, canais)


def grava(nome, x, q):
    x = np.clip(x, -1, 1).astype(np.float32)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", str(x.shape[1]), "-ar", str(R), "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), os.path.join(SONS, nome + ".ogg")], input=x.tobytes(), check=True)


def volume(x, q):
    n = len(x) // q
    return 20 * np.log10(np.sqrt(np.mean(x[:n * q].reshape(n, -1) ** 2, 1)) + 1e-6)


def frases(x, quantas):
    """Trechos com voz, juntando os que têm pouco silêncio entre si até sobrarem exatamente `quantas` frases."""
    q = R // 100
    fala = volume(x, q) > -45
    bordas = np.flatnonzero(np.diff(np.concatenate([[0], fala.astype(int), [0]])))
    t = [[a, b] for a, b in zip(bordas[::2], bordas[1::2]) if b - a > 3]
    while len(t) > quantas:
        i = min(range(len(t) - 1), key=lambda k: t[k + 1][0] - t[k][1])
        t[i][1] = t.pop(i + 1)[1]
    if len(t) != quantas:
        sys.exit(f"achei {len(t)} frases, e não {quantas}")
    vaos = [t[k + 1][0] - t[k][1] for k in range(len(t) - 1)]
    return [x[max(0, (a - 4) * q):(b + 12) * q] for a, b in t], min(vaos) / 100


def falas(quem):
    _, nomes, texto = TEXTOS[quem]
    texto = [s.strip() for s in texto.split("|")]
    conta, out = {}, []
    for tomada in "ab":
        partes, vao = frases(le(f"sons_vozes/{quem}_{tomada}.mp3"), len(nomes))
        for nome, dito, p in zip(nomes, texto, partes):
            p = sosfilt(butter(2, 90, "highpass", fs=R, output="sos"), p, axis=0)
            if quem == "radio": # aparelho de campo: faixa estreita, um pouco de saturação e o chiado que abre e fecha
                p = sosfiltfilt(butter(3, [380, 3300], "bandpass", fs=R, output="sos"), p, axis=0)
                p = np.tanh(p / np.abs(p).max() * 2.6)
                rng = np.random.default_rng(len(out))
                chia = sosfilt(butter(2, [700, 4200], "bandpass", fs=R, output="sos"), rng.normal(0, 0.16, (len(p) + int(0.22 * R), 1)), axis=0)
                env = np.full(len(chia), 0.10)
                env[:int(0.07 * R)] = env[-int(0.10 * R):] = 1.0
                p = np.pad(p, ((int(0.09 * R), int(0.13 * R)), (0, 0))) + chia[:len(p) + int(0.09 * R) + int(0.13 * R)][:, :1] * env[:len(p) + int(0.09 * R) + int(0.13 * R), None]
            alto = volume(p, R // 50)
            p = p * 10 ** ((-17 - np.percentile(alto, 85)) / 20)
            p = np.tanh(p * 1.05) * 0.95 # segura os picos dos gritos
            f = int(0.012 * R)
            p[:f] *= np.linspace(0, 1, f)[:, None]
            p[-f * 3:] *= np.linspace(1, 0, f * 3)[:, None]
            conta[nome] = conta.get(nome, 0) + 1
            grava(f"voz_{quem}_{nome}_{conta[nome]}", p, 4)
            out.append((f"voz_{quem}_{nome}_{conta[nome]}", dito))
        print(f"{quem}_{tomada}: {len(nomes)} frases, menor silêncio entre elas {vao:.2f} s")
    return out


def laco(nome):
    """Acha onde o fim se parece mais com o começo (batida com batida) e cruza os dois ali."""
    x = le(f"sons_musica/{nome}.mp3", 2)
    m = x.mean(1)
    alto = np.flatnonzero(np.abs(m) > 10 ** (-42 / 20))
    x, m = x[alto[0]:alto[-1]], m[alto[0]:alto[-1]]
    q = R // 200
    env = np.maximum(0, np.diff(gaussian_filter1d(10 ** (volume(m, q) / 20), 3))) # só os ataques, com 15 ms de folga
    ini, jan = 200 * 3, 200 * 6 # compara 6 s, a partir do terceiro segundo
    a = env[ini:ini + jan] - env[ini:ini + jan].mean()
    melhor = max(range(len(env) - ini - jan - 200 * 22, len(env) - ini - jan - 200 * 3), key=lambda L: _parecido(a, env[ini + L:ini + L + jan]))
    nota = _parecido(a, env[ini + melhor:ini + melhor + jan])
    L, i0, c = melhor * q, ini * q, int(1.5 * R)
    k = np.linspace(0, np.pi / 2, c)[:, None]
    y = x[i0:i0 + L].copy()
    y[:c] = x[i0:i0 + c] * np.sin(k) + x[i0 + L:i0 + L + c] * np.cos(k)
    y *= 10 ** ((-19 - np.percentile(volume(y.mean(1), R // 10), 80)) / 20)
    pico = np.abs(y).max()
    grava(f"musica_{nome}_1", y * min(1.0, 0.97 / pico), 3)
    # a emenda não pode saltar mais do que a música já salta sozinha
    salto, normal = np.abs(y[0] - y[-1]).max(), np.percentile(np.abs(np.diff(y, axis=0)), 99.9)
    print(f"musica_{nome}: {L / R:.1f} s, semelhança {nota:.2f}, salto na emenda {salto:.3f} (normal até {normal:.3f})")


def _parecido(a, b):
    b = b - b.mean()
    return float(a @ b / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-9))


def fecho(nome):
    y = le(f"sons_musica/{nome}.mp3", 2)
    y = y * 10 ** ((-18 - np.percentile(volume(y.mean(1), R // 10), 90)) / 20)
    f = int(0.8 * R)
    y[-f:] *= np.linspace(1, 0, f)[:, None]
    grava(f"musica_{nome}_1", y * min(1.0, 0.97 / np.abs(y).max()), 3)
    print(f"musica_{nome}: {len(y) / R:.1f} s")


def limpo(s):
    s = unicodedata.normalize("NFD", s.lower())
    return re.sub(r"[^a-z ]", "", "".join(c for c in s if not unicodedata.combining(c)))


def confere(lista):
    import whisper
    m = whisper.load_model("small")
    ruins = 0
    for arq, dito in lista:
        ouviu = m.transcribe(os.path.join(SONS, arq + ".ogg"), language="pt", fp16=False)["text"].strip()
        nota = difflib.SequenceMatcher(None, limpo(dito), limpo(ouviu)).ratio()
        if nota < 0.86:
            ruins += 1
            print(f"DUVIDA {nota:.2f} {arq}: “{dito}” / “{ouviu}”")
    print(f"{lista[0][0].split('_')[1]}: {len(lista)} frases ouvidas, {ruins} em dúvida")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    pedido = [a for a in sys.argv[1:] if a != "conferir"]
    alvo = [a for a in TEXTOS if a in pedido or not pedido]
    with concurrent.futures.ProcessPoolExecutor(6) as e:
        listas = list(e.map(falas, alvo))
        if "musica" in pedido or not pedido:
            list(e.map(laco, LACOS))
            list(e.map(fecho, FECHOS))
    if "conferir" in sys.argv:
        with concurrent.futures.ProcessPoolExecutor(4) as e:
            list(e.map(confere, listas))
