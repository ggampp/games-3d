"""Prepara para o jogo os sons gerados no ElevenLabs (projeto "Até o Limite: sons do jogo").

Uso: python scripts/prepara_sons.py   (SO=menu refaz só um grupo; SO=radios refaz as duas rádios)
Lê    originais/sons/*.mp3   gravações como vieram, fora do Git
Grava public/audio/<grupo>/<nome>_<n>.ogg e public/audio/manifesto.json

- Laços (motores, turbo, pneu, vento, raspão): o fim se funde ao começo, sem emenda.
- Sons únicos: perdem o silêncio das pontas.
- Rádios: data/radios.json diz o que há em originais/radios; cada música leva o segundo em que a voz entra.
- Falas: cada gravação traz oito frases separadas por pausas longas; aqui viram um arquivo por frase.
"""
import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np

RAIZ = Path(__file__).resolve().parent.parent
DE = RAIZ / 'originais' / 'sons'
PARA = RAIZ / 'public' / 'audio'
R = 44100
Q = 441  # 10 ms

GRUPOS = {
    'motores': ['motor_velocidade_lenta', 'motor_velocidade_media', 'motor_velocidade_alta', 'motor_agressao_lenta',
                'motor_agressao_media', 'motor_agressao_alta', 'motor_manobra_lenta', 'motor_manobra_media',
                'motor_manobra_alta', 'motor_caminhao', 'turbo_liga', 'turbo_laco'],
    'pista': ['pneu_derrapa', 'vento', 'raspa_lataria', 'arrasta_parachoque', 'buzina_carro', 'buzina_caminhao', 'passa_raspando'],
    'batidas': ['batida_leve', 'batida_media', 'batida_forte', 'grave_impacto', 'vidro_quebra', 'peca_cai', 'calota_rola',
                'capota', 'mureta_quebra', 'explosao', 'cai_na_baia', 'tempo_impacto'],
    'menu': ['menu_passa', 'menu_escolhe', 'menu_partida'],
    'radio': ['radio_vinheta', 'radio_sintoniza'],
}
LACOS = {n for n in GRUPOS['motores'] if n.startswith('motor_')} | {'turbo_laco', 'pneu_derrapa', 'vento', 'raspa_lataria', 'arrasta_parachoque'}
# Nos laços só vai para o jogo a gravação mais estável de cada som, com a rotação alta soando mais aguda que a média.
ESCOLHA = json.loads((RAIZ / 'data' / 'lacos_escolhidos.json').read_text(encoding='utf-8'))
FALAS = json.loads((RAIZ / 'data' / 'falas.json').read_text(encoding='utf-8'))


def le(arq):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(arq), '-f', 'f32le', '-ac', '1', '-ar', str(R), '-'],
                       capture_output=True, check=True).stdout
    return np.frombuffer(b, '<f4').astype(float)


def grava(rel, x):
    arq = PARA / rel
    arq.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(R), '-ac', '1', '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', '4', str(arq)], input=np.clip(x, -0.98, 0.98).astype('<f4').tobytes(), check=True)


def volume(x):
    n = len(x) // Q
    return 20 * np.log10(np.sqrt(np.mean(x[:n * Q].reshape(-1, Q) ** 2, 1)) + 1e-6)


def nivel(x, db):
    """Leva a parte sonora ao volume médio pedido, sem passar do teto."""
    e = volume(x)
    ativo = e > e.max() - 25
    g = 10 ** ((db - 10 * np.log10(np.mean(10 ** (e[ativo] / 10)))) / 20)
    return x * min(g, 0.95 / np.abs(x).max())


def laco(x, trecho=None, velocidade=1.0):
    a, b = trecho or (0.05, len(x) / R - 0.05)
    x = x[int(a * R):int(b * R)]
    if velocidade != 1:  # rotação mais alta a partir da mesma gravação
        x = np.interp(np.arange(0, len(x) - 1, velocidade), np.arange(len(x)), x)
    m = np.sqrt(np.convolve(x ** 2, np.ones(R // 4) / (R // 4), 'same') + 1e-9)
    x = x * np.clip(np.median(m) / m, 0.5, 2.0)  # iguala o volume: num laço, qualquer oscilação lenta vira ciclo
    n = int(min(0.4, len(x) / R / 4) * R)
    k = np.linspace(0, np.pi / 2, n)
    y = x[:-n].copy()
    y[:n] = x[:n] * np.sin(k) + x[-n:] * np.cos(k)
    return nivel(y, -18)


def unico(x):
    e = volume(x)
    vivo = np.flatnonzero(e > e.max() - 45)
    x = x[max(0, vivo[0] * Q - Q // 2):(vivo[-1] + 2) * Q].copy()
    n = min(len(x) // 5, int(0.15 * R))
    x[-n:] *= np.cos(np.linspace(0, np.pi / 2, n))
    return nivel(x, -14)


def escolhe(vaos, a, b, tam):
    """Pausas que separam as frases: as mais longas que também dão a cada frase um tempo proporcional ao tamanho do texto."""
    v = sorted(q for q in vaos if q[0] >= 12)
    v.sort(key=lambda q: q[1])
    n, ritmo = len(tam), (b - a) / sum(tam)
    # custo[i][k]: melhor jeito de a frase k terminar na pausa i.
    melhor = {(-1, -1): (0.0, None)}
    for k in range(n):
        for i in range(len(v)) if k < n - 1 else [len(v)]:
            fim, pausa = (v[i][1], v[i][0]) if i < len(v) else (b, 0)
            for j in range(-1, i):
                if (j, k - 1) not in melhor:
                    continue
                ini = a if j < 0 else v[j][2]
                c = melhor[j, k - 1][0] + 6 * np.log(max(1, fim - ini) / (tam[k] * ritmo)) ** 2 - 0.02 * min(pausa, 120)
                if (i, k) not in melhor or c < melhor[i, k][0]:
                    melhor[i, k] = (c, j)
    r, i, k = [], len(v), n - 1
    while k > 0:
        i = melhor[i, k][1]
        r.append(v[i])
        k -= 1
    return r


def frases(x, quantas, tam=None):
    """Corta nas (quantas - 1) pausas mais longas, ou, com `tam` (letras de cada frase), nas que `escolhe` achar. Devolve as frases e a folga entre a menor pausa usada e a maior ignorada."""
    e = volume(x)
    fala = np.flatnonzero(e > np.percentile(e, 95) - 32)
    vaos = sorted(((fala[i + 1] - fala[i], fala[i], fala[i + 1]) for i in range(len(fala) - 1)), reverse=True)
    usados = sorted(escolhe(vaos, fala[0], fala[-1], tam) if tam else vaos[:quantas - 1], key=lambda v: v[1])
    folga = (usados and min(v[0] for v in usados) / 100, max([v[0] for v in vaos if v not in usados] or [0]) / 100)
    ini = [fala[0]] + [v[2] for v in usados]
    fim = [v[1] for v in usados] + [fala[-1]]
    saida = []
    for a, b in zip(ini, fim):
        y = x[max(0, (a - 4) * Q):(b + 12) * Q].copy()
        n = 8 * Q
        y[-n:] *= np.linspace(1, 0, n)
        saida.append(nivel(y, -16))
    return saida, folga


def radios(manifesto):
    """As duas rádios: 56 falas de cada locutor e as músicas."""
    dados, de = json.loads((RAIZ / 'data' / 'radios.json').read_text(encoding='utf-8')), RAIZ / 'originais' / 'radios'
    avisos = []
    for n in [n for n in manifesto if n.startswith(('rock_', 'samba_', 'musica_rock_', 'musica_samba_'))]:
        manifesto.pop(n)

    def lote(est, b, ids):
        x = le(de / f'fala_{est}_{b + 1}.mp3')
        cortes, folga = ([nivel(unico(x), -16)], (9, 0)) if len(ids) == 1 else frases(x, len(ids), [len(dados[est]['falas'][i]) for i in ids] if len(ids) > 1 else None)
        if ids[0] != 'missao_101' and folga[0] < folga[1] * 1.25:
            avisos.append(f'{est} lote {b + 1}: corte incerto, {folga[0]:.2f} e {folga[1]:.2f} s')
        saida = []
        for i, y in zip(ids, cortes):
            t, s = dados[est]['falas'][i], len(y) / R
            if not 8 < len(t) / s < 26:
                avisos.append(f'{est} {i}: {len(t)} letras em {s:.1f} s')
            grava(f'radios/{est}/{i}.ogg', y)
            saida.append((f'{est}_{i}', [{'arquivo': f'radios/{est}/{i}.ogg', 'laco': False, 'segundos': round(s, 2), 'texto': t}]))
        return saida

    def musica(est, m):
        rel, arq = f'radios/{est}/{m["id"]}.ogg', PARA / f'radios/{est}/{m["id"]}.ogg'
        arq.parent.mkdir(parents=True, exist_ok=True)
        # O silêncio do fim deixaria a rádio muda entre uma música e a fala.
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(de / f'musica_{est}_{m["id"]}.mp3'), '-af', 'areverse,silenceremove=start_periods=1:start_threshold=-46dB,areverse,loudnorm=I=-15:TP=-1.5',
                        '-ar', str(R), '-c:a', 'libvorbis', '-q:a', '2', str(arq)], check=True)
        s = float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', str(arq)], capture_output=True, check=True, text=True).stdout)
        return [(f'musica_{est}_{m["id"]}', [{'arquivo': rel, 'laco': False, 'segundos': round(s, 2), 'texto': m['nome'], 'entra': m['entra']}])]

    with ThreadPoolExecutor(4) as ex:
        f = []
        for est, d in dados.items():
            ids = [i for i in d['falas']]
            f += [ex.submit(lote, est, b, ids[b * 8:b * 8 + 8]) for b in range(7)] + [ex.submit(musica, est, m) for m in d['musicas']]
        for q in f:
            manifesto.update(q.result())
        # Regravadas sozinhas, depois do lote.
        for est in dados:
            manifesto.update(lote(est, 7, ['missao_101']))
    return avisos


def main():
    # SO=menu refaz só um grupo e deixa o resto do manifesto como está.
    so = os.environ.get('SO')
    manifesto, avisos = (json.loads((PARA / 'manifesto.json').read_text(encoding='utf-8')) if so else {}), []
    for n in GRUPOS.get(so, []):
        manifesto.pop(n, None)

    def som(grupo, nome, arq):
        x = le(arq)
        e = ESCOLHA.get(nome, {})
        y = laco(x, e.get('trecho'), e.get('velocidade', 1.0)) if nome in LACOS else unico(x)
        rel = f'{grupo}/{nome}.ogg' if nome in LACOS else f'{grupo}/{arq.stem}.ogg'
        grava(rel, y)
        return nome, {'arquivo': rel, 'laco': nome in LACOS, 'segundos': round(len(y) / R, 2), 'oscila_db': round(float(volume(y).std()), 1)}

    def fala(quem, ids, arq):
        cortes, folga = frases(le(arq), len(ids))
        tomada = arq.stem.rsplit('_', 1)[1]
        saida = []
        for i, y in zip(ids, cortes):
            rel = f'{quem}/{i}_{tomada}.ogg'
            grava(rel, y)
            saida.append((i, {'arquivo': rel, 'laco': False, 'segundos': round(len(y) / R, 2), 'texto': FALAS[quem][i]}))
        return arq.stem, folga, saida

    def musica(arq):
        rel = f'musica/{arq.stem}.ogg'
        (PARA / 'musica').mkdir(parents=True, exist_ok=True)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(arq), '-af', 'loudnorm=I=-17:TP=-1.5', '-ar', str(R), '-c:a', 'libvorbis', '-q:a', '3', str(PARA / rel)], check=True)
        return arq.stem, {'arquivo': rel, 'laco': True, 'segundos': 0}

    with ThreadPoolExecutor(6) as ex:
        for nome, d in ex.map(musica, [] if so else sorted(DE.glob('musica_*.mp3'))):
            manifesto[nome] = [d]
        sons = [ex.submit(som, g, n, a) for g, ns in GRUPOS.items() if so in (None, g) for n in ns for a in
                ([DE / (ESCOLHA[n]['gravacao'] + '.mp3')] if n in LACOS else sorted(DE.glob(f'{n}_[0-9].mp3')))]
        falas = []
        for quem in () if so else ('narrador',):
            ids = list(FALAS[quem])
            for b in range(0, len(ids), 8):
                falas += [ex.submit(fala, quem, ids[b:b + 8], a) for a in sorted(DE.glob(f'falas_{quem}_{b // 8 + 1}_[0-9].mp3'))]
        for f in sons:
            nome, d = f.result()
            manifesto.setdefault(nome, []).append(d)
        for f in falas:
            nome, folga, saida = f.result()
            print(f'{nome}: menor pausa usada {folga[0]:.2f} s, maior ignorada {folga[1]:.2f} s')
            if folga[0] < folga[1] * 1.25:
                avisos.append(f'{nome}: corte incerto')
            for i, d in saida:
                manifesto.setdefault(f'{nome.split("_")[1]}_{i}', []).append(d)

    if so in (None, 'radios'):
        avisos += radios(manifesto)
    faltam = [n for ns in GRUPOS.values() for n in ns if n not in manifesto]
    (PARA / 'manifesto.json').write_text(json.dumps(manifesto, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
    arqs = list(PARA.rglob('*.ogg'))
    print(f'{len(manifesto)} sons, {len(arqs)} arquivos, {sum(a.stat().st_size for a in arqs) / 1e6:.1f} MB')
    for a in avisos + [f'falta {n}' for n in faltam]:
        print('AVISO', a)
    return 1 if faltam else 0


if __name__ == '__main__':
    sys.exit(main())
