"""Confere o servidor do registro, em uma pasta temporária: python teste.py"""
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

PORTA = 8791
U = f"http://127.0.0.1:{PORTA}"
falhas = 0


def pede(caminho, dados=None, token=None, mais=None, form=False):
    cab = dict(mais or {})
    if token:
        cab["Authorization"] = "Bearer " + token
    corpo = None if dados is None else dados if isinstance(dados, bytes) else json.dumps(dados).encode()
    r = urllib.request.Request(U + caminho, corpo, cab, method="GET" if dados is None else "POST")
    class Fica(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, *a):
            return None
    try:
        with urllib.request.build_opener(Fica).open(r, timeout=10) as x:
            s, t = x.status, x.read().decode()
    except urllib.error.HTTPError as e:
        s, t = e.code, e.read().decode()
    try:
        return s, json.loads(t)
    except ValueError:
        return s, t


def confere(o_que, certo, extra=""):
    global falhas
    print("ok   " if certo else "FALHA", o_que, "" if certo else extra)
    falhas += not certo


with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as pasta:
    serv = subprocess.Popen([sys.executable, str(pathlib.Path(__file__).with_name("app.py"))], env={**os.environ, "DADOS": pasta, "PORTA": str(PORTA)}, stdout=subprocess.DEVNULL)
    try:
        for _ in range(50):
            try:
                pede("/saude"); break
            except OSError:
                time.sleep(0.1)
        maq = {"placa": "Placa <b>X</b>", "memoria_mb": 16000, "segredo": "nao guardar"}
        eu = "a" * 32
        confere("sem concordar, não cadastra", pede("/registro", {"nome": "Ana"})[0] == 400)
        s, r = pede("/registro", {"nome": "Ana <script>", "contato": "=1+1", "aceito": True})
        cod = r["codigo"]
        confere("cadastro dá o código", s == 200 and cod.startswith("HARPIA-") and len(cod) == 16, r)
        confere("código errado é recusado", pede("/api/ativar", {"codigo": "HARPIA-AAAA-AAAA", "instalacao": eu})[0] == 404)
        s, r = pede("/api/ativar", {"codigo": cod.lower().replace("-", " "), "instalacao": eu, "maquina": maq, "versao": "0.2.0"})
        tok = r.get("token")
        confere("código sem traços e em minúsculas entra", s == 200 and tok, r)
        confere("sem token, nada", pede("/api/mensagens")[0] == 401 and pede("/api/mensagens", token="x")[0] == 401)
        ev = [{"chave": "1", "tipo": "inicio", "dados": {}}, {"chave": "2", "tipo": "missao_fim", "versao": "0.2.0", "dados": {"missao": "=HYPERLINK(1)", "resultado": "vitória", "fps": 58, "lista": [1]}},
              {"chave": "3", "tipo": "fim", "dados": {"segundos": 3700}}, {"chave": "4", "tipo": "inventado"}, "lixo"]
        confere("partidas entram", pede("/api/eventos", {"eventos": ev, "maquina": maq}, tok)[0] == 200)
        pede("/api/eventos", {"eventos": ev}, tok)
        s, r = pede("/api/mensagens", {"texto": "Oi!\nTravou <img src=x>", "contexto": "missão 1", "chave": "m1"}, tok)
        s, r = pede("/api/mensagens", {"texto": "Oi!\nTravou <img src=x>", "contexto": "missão 1", "chave": "m1"}, tok)
        confere("mensagem repetida entra uma vez só", len(r["mensagens"]) == 1 and r["mensagens"][0]["texto"].startswith("Oi!\nTravou"), r)
        confere("mensagem vazia é recusada", pede("/api/mensagens", {"texto": "  "}, tok)[0] == 400)
        s, t = pede("/painel")
        confere("painel mostra jogador, tempo e placa, sem código solto", s == 200 and "1 nova" in t and "1 h 01 min" in t and "1 de 1" in t and "<script>" not in t and "Placa &lt;b&gt;" in t, t[-1500:])
        s, t = pede("/painel/jogador/1")
        confere("ficha escapa o que o jogador escreve", s == 200 and "<img" not in t and "&lt;img" in t and "nao guardar" not in t)
        confere("abrir a ficha marca como lida", "1 nova" not in pede("/painel")[1])
        confere("resposta de outra página é recusada", pede("/painel/jogador/1/responder", b"texto=oi")[0] == 403 and pede("/painel/jogador/1/responder", b"texto=oi", mais={"Origin": "https://outro.com"})[0] == 403)
        confere("resposta do dono", pede("/painel/jogador/1/responder", "texto=Obrigado%2C+olho+j%C3%A1".encode(), mais={"Origin": U})[0] == 303)
        m = pede("/api/mensagens", token=tok)[1]["mensagens"]
        confere("a resposta chega ao jogo, não lida", m[-1]["autor"] == "dono" and m[-1]["texto"] == "Obrigado, olho já" and m[-1]["lida"] == 0, m)
        pede("/api/vistas", {"ate": m[-1]["id"]}, tok)
        confere("e fica lida", pede("/api/mensagens", token=tok)[1]["mensagens"][-1]["lida"] == 1)
        t = pede("/painel/partidas.csv")[1]
        confere("planilha não leva fórmula", "'=HYPERLINK" in t and ";=HYPERLINK" not in t, t)
        confere("quarto computador é recusado", [pede("/api/ativar", {"codigo": cod, "instalacao": c * 32})[0] for c in "bcd"] == [200, 200, 409])
        confere("trocar o token desativa o antigo", pede("/api/ativar", {"codigo": cod, "instalacao": eu})[0] == 200 and pede("/api/mensagens", token=tok)[0] == 401)
        confere("pedido grande é recusado", pede("/registro", {"nome": "x" * 40000})[0] == 413)
        confere("pedido torto não derruba", pede("/api/ativar", b"{{{")[0] == 400 and pede("/api/ativar", b"[]")[0] == 400 and pede("/nada")[0] == 404)
        confere("apagar pede certeza", pede("/painel/jogador/1/apagar", b"", mais={"Origin": U})[0] == 400)
        pede("/painel/jogador/1/apagar", b"certeza=sim", mais={"Origin": U})
        confere("apagar leva tudo", pede("/painel/jogador/1")[0] == 404 and pede("/painel/partidas.csv")[1].count("\n") == 1)
        confere("adivinhar código esbarra no limite", 429 in [pede("/api/ativar", {"codigo": "HARPIA-AAAA-AAAA", "instalacao": eu})[0] for _ in range(16)])
        confere("cópia de segurança do dia", len(list(pathlib.Path(pasta, "copias").glob("*.db"))) == 1)
    finally:
        serv.kill(); serv.wait()
print(f"RESULTADO: {falhas} falha(s)")
sys.exit(1 if falhas else 0)
