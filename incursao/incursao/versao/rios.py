"""Busca os rios, lagos e nomes verdadeiros em volta de cada fase, para a carta da região (versao/regiao.py):
  python versao/rios.py <pasta de saída> [id da fase ...]
Lê `id` e `at` de temas/amazonia/fases/ e grava <id>.json com o traçado em longitude e latitude. A fonte são os blocos
do OpenFreeMap (tiles.openfreemap.org), com dados do OpenStreetMap: quem usa a carta precisa citar
"© OpenStreetMap contributors", como faz versao/creditos.gd. Onde ninguém mapeou rio com nome, o arquivo sai sem nomes."""
import concurrent.futures
import gzip
import json
import math
import pathlib
import re
import sys
import urllib.request

FASES = pathlib.Path(__file__).parent.parent / "temas/amazonia/fases"
KM, FX, ALTO = 16.0, 0.4, 9.0 / 16.0  # os mesmos de regiao.py
ZOOM = 13


def varint(b, i):
    n = s = 0
    while True:
        c = b[i]
        i += 1
        n |= (c & 127) << s
        s += 7
        if c < 128:
            return n, i


def campos(b):
    """Lê uma mensagem protobuf: (número do campo, valor), com texto e submensagem como bytes."""
    i = 0
    while i < len(b):
        k, i = varint(b, i)
        t = k & 7
        if t == 0:
            v, i = varint(b, i)
        elif t == 2:
            n, i = varint(b, i)
            v, i = b[i:i + n], i + n
        else:
            n = 8 if t == 1 else 4
            v, i = b[i:i + n], i + n
        yield k >> 3, v


def lista(b):
    out, i = [], 0
    while i < len(b):
        v, i = varint(b, i)
        out.append(v)
    return out


def linhas(cmds):
    x = y = i = 0
    out = []
    while i < len(cmds):
        op, n = cmds[i] & 7, cmds[i] >> 3
        i += 1
        if op == 7:
            if out and out[-1]:
                out[-1].append(out[-1][0])
            continue
        for _ in range(n):
            x += (cmds[i] >> 1) ^ -(cmds[i] & 1)
            y += (cmds[i + 1] >> 1) ^ -(cmds[i + 1] & 1)
            i += 2
            if op == 1:
                out.append([])
            out[-1].append((x, y))
    return out


def bloco(url, x, y):
    r = urllib.request.Request(url.format(z=ZOOM, x=x, y=y), headers={"User-Agent": "map-script/1.0", "Accept-Encoding": "gzip"})
    try:
        b = urllib.request.urlopen(r, timeout=30).read()
    except urllib.error.HTTPError as e:
        if e.code in (204, 404):  # bloco vazio
            return []
        raise
    if b[:2] == b"\x1f\x8b":
        b = gzip.decompress(b)
    out = []
    lado = 2 ** ZOOM
    for n, camada in campos(b):
        if n != 3:
            continue
        nome, chaves, valores, feicoes, ext = "", [], [], [], 4096
        for k, v in campos(camada):
            if k == 1:
                nome = v.decode()
            elif k == 2:
                feicoes.append(v)
            elif k == 3:
                chaves.append(v.decode())
            elif k == 4:
                valores.append(next((w.decode() for q, w in campos(v) if q == 1), None))
            elif k == 5:
                ext = v
        if nome not in ("water", "waterway", "place", "mountain_peak"):
            continue
        for f in feicoes:
            tags, tipo, geo = [], 0, []
            for k, v in campos(f):
                if k == 2:
                    tags = lista(v)
                elif k == 3:
                    tipo = v
                elif k == 4:
                    geo = linhas(lista(v))
            t = {chaves[a]: valores[c] for a, c in zip(tags[::2], tags[1::2])}
            pts = [[(round(((x + p / ext) / lado) * 360 - 180, 6),
                     round(math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * (y + q / ext) / lado)))), 6)) for p, q in l] for l in geo]
            out.append({"camada": nome, "classe": t.get("class"), "nome": t.get("name"), "tipo": tipo, "pontos": pts})
    return out


def fase(url, saida, i, lon, lat):
    w = KM / (111.32 * math.cos(math.radians(lat)))
    h = KM * ALTO / 110.6
    o, l, s, n = lon - w * FX, lon + w * (1 - FX), lat - h / 2, lat + h / 2
    lado = 2 ** ZOOM
    linha = lambda a: int((1 - math.asinh(math.tan(math.radians(a))) / math.pi) / 2 * lado)
    itens = []
    for x in range(int((o + 180) / 360 * lado), int((l + 180) / 360 * lado) + 1):
        for y in range(linha(n), linha(s) + 1):
            itens += bloco(url, x, y)
    json.dump(itens, open(saida / f"{i}.json", "w", encoding="utf8"), ensure_ascii=False)
    nomes = sorted({t["nome"] for t in itens if t["nome"]})
    return f"{i}: {sum(t['camada'] == 'water' for t in itens)} águas, {sum(t['camada'] == 'waterway' for t in itens)} cursos; {', '.join(nomes)[:200]}"


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    saida = pathlib.Path(sys.argv[1])
    saida.mkdir(parents=True, exist_ok=True)
    url = json.load(urllib.request.urlopen(urllib.request.Request("https://tiles.openfreemap.org/planet", headers={"User-Agent": "map-script/1.0"}), timeout=30))["tiles"][0]
    lista_ = []
    for f in sorted(FASES.glob("*.gd")):
        t = f.read_text("utf8")
        i = re.search(r'"id": "(\w+)"', t)[1]
        lon, lat = map(float, re.search(r'"at": Vector2\(([-\d.]+), ([-\d.]+)\)', t).groups())
        if not sys.argv[2:] or i in sys.argv[2:]:
            lista_.append((i, lon, lat))
    with concurrent.futures.ThreadPoolExecutor(5) as e:
        for r in e.map(lambda a: fase(url, saida, *a), lista_):
            print(r, flush=True)
