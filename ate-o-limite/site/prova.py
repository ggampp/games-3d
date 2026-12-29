"""Prova do site com login. python site/prova.py http://localhost:5195 [usuario senha]   Sem usuário, testa só o que deve ficar fechado."""
import http.client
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
if conta:
    s, h, b = pede("POST", "/entrar", {"usuario": conta[0].upper(), "senha": conta[1]}); ck = h.get("Set-Cookie", "")
    s2 = pede("POST", "/entrar", {"usuario": conta[0], "senha": conta[1]}, Origin=f"{alvo.scheme}://{alvo.netloc}")[1].get("Location"); ok("entra como o navegador envia", s2 == "/", str(s2))
    ok("entra com a senha certa", s == 303 and h["Location"] == "/", re.sub("=.*?;", "=…;", ck, count=1)); c = ck.split(";")[0]
    ok("cookie protegido", "HttpOnly" in ck and "SameSite=Lax" in ck)
    s, h, b = pede("GET", "/", Cookie=c); ok("jogo abre com sessão", s == 200 and b"<canvas" in b)
    s, h, b = pede("GET", js, Cookie=c, Accept_Encoding="gzip"); ok("código comprimido e guardado", s == 200 and h.get("Content-Encoding") == "gzip" and "immutable" in h["Cache-Control"], f"{len(b) / 1e6:.1f} MB")
    ok("quem diz o nome", b'"nome"' in pede("GET", "/quem", Cookie=c)[2])
    ok("sessão adulterada não entra", pede("GET", "/", Cookie=c[:-6] + "AAAAAA")[0] == 302)
    s, h, b = pede("POST", "/sair", {}, Cookie=c); ok("sair limpa a sessão", s == 303 and "Max-Age=0" in h["Set-Cookie"])
print(f"{ruim} falhas" if ruim else "tudo certo"); sys.exit(ruim > 0)
