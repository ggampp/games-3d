"""Prova do site com login. python site/prova.py http://localhost:5195 [usuario senha]   Sem usuário, testa só o que deve ficar fechado."""
import http.client
import json
import pathlib
import re
import sys
import urllib.parse as U

sys.stdout.reconfigure(encoding="utf8")
alvo = U.urlsplit(sys.argv[1]); conta = sys.argv[2:4]; ruim = 0
jogo = pathlib.Path(__file__).parent / "teste/site/atual/jogo"


def pede(metodo, caminho, corpo=None, **cab):
    c = (http.client.HTTPSConnection if alvo.scheme == "https" else http.client.HTTPConnection)(alvo.netloc, timeout=20)
    if corpo is not None:
        corpo = U.urlencode(corpo); cab["Content-Type"] = "application/x-www-form-urlencoded"
    c.request(metodo, caminho, corpo, {k.replace("_", "-"): v for k, v in cab.items()})
    r = c.getresponse(); return r.status, dict(r.getheaders()), r.read()


APP = "https://ateolimite.invalid"


def sala(origem=f"{alvo.scheme}://{alvo.netloc}", caminho="/sala", **cab):
    """Bate na porta da sala como o navegador faria. Devolve o código da resposta e, se abriu, o que ela diz ao pedido de criar."""
    c = (http.client.HTTPSConnection if alvo.scheme == "https" else http.client.HTTPConnection)(alvo.netloc, timeout=10)
    c.request("GET", caminho, headers={"Connection": "Upgrade", "Upgrade": "websocket", "Sec-WebSocket-Version": "13", "Sec-WebSocket-Key": "dGhlIHNhbXBsZSBub25jZQ==", **({"Origin": origem} if origem else {}), **cab})
    canal = c.sock; r = http.client.HTTPResponse(canal, method="GET"); r.begin()
    if r.status != 101:
        return r.status, None
    corpo = json.dumps({"t": "cria", "carro": "fubica", "cor": 1}).encode(); chave = b"\x01\x02\x03\x04"
    canal.sendall(bytes([0x81, 0x80 | len(corpo)]) + chave + bytes(b ^ chave[i % 4] for i, b in enumerate(corpo)))
    a = r.fp.read(2); m = json.loads(r.fp.read(a[1] if a[1] < 126 else int.from_bytes(r.fp.read(2), "big"))); canal.close(); return 101, m


def ok(nome, vale, extra=""):
    global ruim
    ruim += not vale; print("ok  " if vale else "RUIM", nome, extra)


js = "/assets/" + next((jogo / "assets").glob("index-*.js")).name
for p in ["/", "/index.html", js, js + ".gz", "/texturas/chao.webp", "/audio/", "/audio/../index.html", "/%2e%2e/jogo/index.html", "/entrada/../jogo/index.html", "/entrada/%2e%2e/jogo/index.html", "/entrada../jogo/index.html", "/naoexiste", "/_ver", "/_entrar"]:
    s, h, b = pede("GET", p); ok("fechado sem senha: " + p[:46], s in (302, 404, 400) and (s != 302 or h.get("Location") == "/entrar") and b"<canvas" not in b, str(s))
s, h, b = pede("GET", "/entrar"); ok("tela de login abre", s == 200 and b"name=\"senha\"" in b and "text/html" in h["Content-Type"], h["Content-Type"])
for a, t in [("fundo.mp4", "video/mp4"), ("fundo.webm", "video/webm"), ("fundo.webp", "image/webp"), ("entrar.css", "text/css"), ("barlow-800.woff2", "font/woff2")]:
    s, h, b = pede("GET", "/entrada/" + a); ok("arquivo da tela: " + a, s == 200 and h["Content-Type"].startswith(t), h["Content-Type"])
ok("vídeo em partes", pede("GET", "/entrada/fundo.mp4", Range="bytes=0-99")[0] == 206)
s, h, b = pede("GET", "/quem"); ok("quem, sem sessão", s == 401)
ok("sair só por POST", pede("GET", "/sair")[0] == 405)
s, h, b = pede("POST", "/entrar", {"usuario": "ninguem", "senha": "errada-de-prova"}); ok("senha errada não entra", s == 303 and h["Location"] == "/entrar?erro=1" and "Set-Cookie" not in h)
ok("pedido vindo de outro site é recusado", pede("POST", "/entrar", {"usuario": "x", "senha": "y"}, Origin="https://outro.exemplo")[0] == 403)
ok("cookie inventado não entra", pede("GET", "/", Cookie="limite=YXxifGM=; __Host-limite=dGVzdGV8OTk5OTk5OTk5OXxhYmM=")[0] == 302)
ok("sala fechada sem sessão", sala()[0] == 401); ok("sala fechada com cookie inventado", sala(Cookie="limite=YXxifGM=; __Host-limite=dGVzdGV8OTk5OTk5OTk5OXxhYmM=")[0] == 401)
s, h, b = pede("POST", "/entrar-app", {"usuario": "ninguem", "senha": "errada-de-prova"}, Origin=APP); ok("aplicativo: senha errada não entra", s == 401 and b"chave" not in b and h.get("Access-Control-Allow-Origin") == APP, str(s))
ok("aplicativo: outro site não usa a porta dele", pede("POST", "/entrar-app", {"usuario": "x", "senha": "y"}, Origin="https://outro.exemplo")[0] == 403 and pede("GET", "/entrar-app")[0] == 405)
ok("aplicativo: chave inventada não vale", pede("POST", "/sessao-app", {"chave": "A" * 120}, Origin=APP)[0] == 401)
ok("aplicativo: sala fechada sem chave", sala(APP, "/sala-app")[0] == 403 and sala(APP, "/sala-app", **{"Sec-WebSocket-Protocol": "limite, " + "A" * 120})[0] == 401)
s, h, b = pede("GET", "/?sala=BCDF"); ok("convite espera o login", s == 302 and "convite=BCDF;" in h.get("Set-Cookie", "")); ok("endereço torto não vira cabeçalho", "Set-Cookie" not in pede("GET", "/?sala=BC%0d%0aX")[1] and "Set-Cookie" not in pede("GET", "/?sala=<b>x")[1])
if conta:
    s, h, b = pede("POST", "/entrar-app", {"usuario": conta[0], "senha": conta[1]}, Origin=APP); m = json.loads(b); ok("aplicativo: entra e ganha a chave", s == 200 and m["nome"] == conta[0].lower() and "Set-Cookie" not in h); k = m["chave"]
    ok("aplicativo: chave vale", pede("POST", "/sessao-app", {"chave": k}, Origin=APP)[0] == 200); s, r = sala(APP, "/sala-app", **{"Sec-WebSocket-Protocol": "limite, " + k}); ok("aplicativo: sala abre com a chave", s == 101 and r["t"] == "sala")
    ok("aplicativo: a chave só serve vinda dele", sala("https://outro.exemplo", "/sala-app", **{"Sec-WebSocket-Protocol": "limite, " + k})[0] == 403)
    s, h, b = pede("POST", "/entrar", {"usuario": conta[0].upper(), "senha": conta[1]}); ck = h.get("Set-Cookie", "")
    s2 = pede("POST", "/entrar", {"usuario": conta[0], "senha": conta[1]}, Origin=f"{alvo.scheme}://{alvo.netloc}")[1].get("Location"); ok("entra como o navegador envia", s2 == "/", str(s2))
    ok("entra com a senha certa", s == 303 and h["Location"] == "/", re.sub("=.*?;", "=…;", ck, count=1)); c = ck.split(";")[0]
    ok("cookie protegido", "HttpOnly" in ck and "SameSite=Lax" in ck)
    s, h, b = pede("GET", "/", Cookie=c); ok("jogo abre com sessão", s == 200 and b"<canvas" in b)
    s, h, b = pede("GET", js, Cookie=c, Accept_Encoding="gzip"); ok("código comprimido e guardado", s == 200 and h.get("Content-Encoding") == "gzip" and "immutable" in h["Cache-Control"], f"{len(b) / 1e6:.1f} MB")
    s, m = sala(Cookie=c); ok("sala abre com sessão", s == 101 and m["t"] == "sala" and len(m["cod"]) == 4, str(m and m.get("cod")))
    ok("sala recusa página de outro site", sala("https://outro.exemplo", Cookie=c)[0] == 403 and sala(None, Cookie=c)[0] == 403)
    ok("nome falso no pedido não vale", sala(Cookie=c, X_Quem="outra")[0] == 101)
    ok("quem diz o nome", b'"nome"' in pede("GET", "/quem", Cookie=c)[2])
    ok("sessão adulterada não entra", pede("GET", "/", Cookie=c[:-6] + "AAAAAA")[0] == 302)
    s, h, b = pede("POST", "/sair", {}, Cookie=c); ok("sair limpa a sessão", s == 303 and "Max-Age=0" in h["Set-Cookie"])
print(f"{ruim} falhas" if ruim else "tudo certo"); sys.exit(ruim > 0)
