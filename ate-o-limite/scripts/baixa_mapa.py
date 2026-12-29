"""Baixa uma vez os dados abertos do mapa real: OpenStreetMap (ODbL) pelo Overpass e o relevo do Terrain Tiles (AWS).
Uso: python scripts/baixa_mapa.py   -> uma pasta por parte em originais/mapas (fora do Git)"""
import json, math, pathlib, sys, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
LAT, LON = -22.8842, -43.1133
KX, KZ = 111320 * math.cos(math.radians(LAT)), 110574
RAIZ = pathlib.Path('originais/mapas')
CEL, TX0, TZ0, TNX, TNZ = 12, -11520, -2688, 1536, 1216   # a grade de terreno do mapa: canto, e quantos quadrados de 12 m
# Cada parte é baixada uma vez: x de, x até, z de, z até, em metros a partir da origem.
PARTES = {'niteroi': (-2688, 6912, -1152, 8832), 'rio': (-11520, -2688, -2688, 4300), 'mocangue': (-2700, 1500, -2688, -1140), 'sul': (-9300, -4200, 4250, 11700)}
def pedidos(parte):
    x0, x1, z0, z1 = PARTES[parte]; S, N, O, L = LAT - z1 / KZ, LAT - z0 / KZ, LON + x0 / KX, LON + x1 / KX
    CAIXA = f'{S:.5f},{O:.5f},{N:.5f},{L:.5f}'; FOLGA = f'{S - .01:.5f},{O - .01:.5f},{N + .01:.5f},{L + .01:.5f}'
    return {
        'agua': f"[out:json][timeout:90];(way[natural=water]({CAIXA});relation[natural=water]({CAIXA}););out body geom;",
        'ruas': f"[out:json][timeout:90];way[highway~'^(motorway|trunk|primary|secondary|tertiary|residential|unclassified|living_street)(_link)?$']({CAIXA});out body geom;",
        'costa': f"[out:json][timeout:90];way[natural=coastline]({FOLGA});out geom;",
        'predios': f"[out:json][timeout:90];way[building]({CAIXA});out tags geom;",
        'lugares': f"[out:json][timeout:90];(nwr[amenity~'^(place_of_worship|school|kindergarten|college|university|hospital|clinic|fuel|bus_station|ferry_terminal|police|fire_station|theatre|cinema|arts_centre|library|marketplace|townhall|courthouse)$']({CAIXA});nwr[tourism~'^(museum|hotel|gallery|attraction)$']({CAIXA});nwr[railway~'^(station|halt)$']({CAIXA});nwr[shop~'^(mall|department_store|supermarket)$']({CAIXA}););out tags center;",
        'predios_rel': f"[out:json][timeout:90];relation[building]({CAIXA});out geom;",
        'arvores': f"[out:json][timeout:90];(node[natural=tree]({CAIXA});way[natural=tree_row]({CAIXA}););out tags geom;",
        'rua': f"[out:json][timeout:90];(node[highway=bus_stop]({CAIXA});node[shop~'^(newsagent|kiosk)$']({CAIXA}););out;",
        'verde': f"[out:json][timeout:90];(way[natural~'^(wood|scrub|grassland|heath)$']({CAIXA});way[landuse~'^(forest|grass|recreation_ground|cemetery)$']({CAIXA});way[leisure~'^(park|garden|pitch)$']({CAIXA}););out tags geom;",
    }
def abre(u, dados=None): return urllib.request.urlopen(urllib.request.Request(u, dados, {'User-Agent': 'mapa-de-jogo/0.1'}), timeout=100).read()
def osm(par):
    parte, nome, q = par; f = RAIZ / parte / f'{nome}.json'; f.parent.mkdir(parents=True, exist_ok=True)
    if f.exists(): return f'{parte} {nome}: já estava'
    for u in ('https://overpass-api.de/api/interpreter', 'https://overpass.private.coffee/api/interpreter', 'https://overpass.kumi.systems/api/interpreter'):
        try:
            b = abre(u, urllib.parse.urlencode({'data': q}).encode()); n = len(json.loads(b)['elements'])
            if n == 0 and nome != 'costa': continue
            f.write_bytes(b); return f'{parte} {nome}: {n} elementos, {len(b) / 1e6:.1f} MB'
        except Exception as e: print(nome, u.split('/')[2], type(e).__name__, e, file=sys.stderr)
    return f'{parte} {nome}: FALHOU'
def tile(p):
    z, x, y = p; f = RAIZ / 'relevo' / f'relevo_{z}_{x}_{y}.png'
    if not f.exists(): f.write_bytes(abre(f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'))
def num(lat, lon, z): n = 2 ** z; return int((lon + 180) / 360 * n), int((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n)
if __name__ == "__main__":
    with ThreadPoolExecutor(2) as e: print(*e.map(osm, [(p, n, q) for p in PARTES for n, q in pedidos(p).items()]), sep='\n')
    (RAIZ / 'relevo').mkdir(exist_ok=True); Z = 14; a, b = num(LAT - TZ0 / KZ, LON + TX0 / KX, Z), num(LAT - (TZ0 + TNZ * CEL) / KZ, LON + (TX0 + TNX * CEL) / KX, Z); T = [(Z, x, y) for x in range(a[0], b[0] + 1) for y in range(a[1], b[1] + 1)]
    with ThreadPoolExecutor(6) as e: list(e.map(tile, T))
    print("relevo:", len(T), 'pedaços')
