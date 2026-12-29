"""Baixa uma vez os dados abertos das prefeituras: casas de favela do Rio (DATA.RIO, CC BY 4.0), árvores e comunidades de Niterói (SIGeo).
Uso: PYTHONUTF8=1 python scripts/baixa_prefeituras.py   -> originais/mapas/prefeituras/*.json (fora do Git)"""
import json, sys, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
from baixa_mapa import CEL, KX, KZ, LAT, LON, RAIZ, TNX, TNZ, TX0, TZ0
D = RAIZ / 'prefeituras'; D.mkdir(parents=True, exist_ok=True)
CAIXA = f'{LON + TX0 / KX},{LAT - (TZ0 + TNZ * CEL) / KZ},{LON + (TX0 + TNX * CEL) / KX},{LAT - TZ0 / KZ}'
SUL = f'{LON + TX0 / KX},{LAT - (TZ0 + TNZ * CEL) / KZ},{LON - 4600 / KX},{LAT - 5900 / KZ}'
FONTES = {
    'rio_favelas': ('https://services5.arcgis.com/mgrvZxGU0bSJbVld/arcgis/rest/services/Quadras_Lotes_Edificacoes/FeatureServer/0', "Tipo='A102 - EDIFICACAO_FAVELA'", 'ALTURA', 'FID'),
    'rio_favelas_sul': ('https://services1.arcgis.com/OlP4dGNtIcnD3RYf/arcgis/rest/services/Crescimento_vertical_em_favelas_do_RIo_de_Janeiro_2013_2019_e_2024/FeatureServer/0', '1=1', 'ALTURA', 'OBJECTID'),   # a primeira camada para no Catete
    'niteroi_arvores': ('https://sig.niteroi.rj.gov.br/server/rest/services/Hosted/NGP_SECONSER_ARBORIBUS_P_ARBORIBUS_PUBLICO/FeatureServer/0', '1=1', 'tx_especie,tx_nomepop,db_altura,tx_copa,tx_classificacao', 'objectid'),
    'niteroi_comunidades': ('https://services8.arcgis.com/TpaOLI1HCh5AcRQB/arcgis/rest/services/Grouplayer_SMU_UDU_AGOL/FeatureServer/110', '1=1', 'tx_nome', 'OBJECTID_1'),
}
def pede(u, p):
    for t in range(3):
        try:
            r = json.load(urllib.request.urlopen(urllib.request.Request(u + '/query', urllib.parse.urlencode({**p, 'f': 'json'}).encode(), {'User-Agent': 'mapa-de-jogo/0.1'}), timeout=60))
            if 'error' not in r: return r
            erro = r['error']
        except Exception as e: erro = e
    raise RuntimeError(erro)
def baixa(n):
    u, onde, campos, chave = FONTES[n]; f = D / f'{n}.json'
    if f.exists(): return f'{n}: já estava'
    b = dict(where=onde, geometry=SUL if n.endswith('_sul') else CAIXA, geometryType='esriGeometryEnvelope', inSR=4326)
    total = pede(u, {**b, 'returnCountOnly': 'true'})['count']; pg = 1000
    q = lambda i: pede(u, {**b, 'outFields': campos, 'outSR': 4326, 'geometryPrecision': 6, 'orderByFields': chave, 'resultOffset': i, 'resultRecordCount': pg})['features']
    with ThreadPoolExecutor(4) as e: tudo = [x for l in e.map(q, range(0, total, pg)) for x in l]
    f.write_text(json.dumps(tudo, ensure_ascii=False, separators=(',', ':')), encoding='utf8'); return f'{n}: {len(tudo)} de {total}, {f.stat().st_size / 1e6:.1f} MB'
if __name__ == '__main__':
    with ThreadPoolExecutor(2) as e: print(*e.map(baixa, FONTES), sep='\n')
