"""Porteiro do Até o Limite: confere usuário e senha e mantém a sessão. Só biblioteca padrão.

  POST /entrar   usuário e senha -> cookie de sessão
  GET  /ver      o nginx pergunta antes de entregar cada arquivo do jogo: 204 entra, 401 não
  GET  /quem     nome de quem está jogando
  POST /sair     encerra a sessão
  POST /entrar-app   usuário e senha -> {nome, chave}, para o aplicativo de Android, que não tem cookie nosso
  POST /sessao-app   chave -> {nome}, para o aplicativo e para a sala saberem se ela ainda vale
A chave do aplicativo é a mesma sessão do cookie: vence igual e cai igual. O aplicativo guarda a chave, nunca a senha.
O arquivo de usuários tem uma linha por pessoa, nome:sal:hash (scrypt), e só existe no servidor. Trocar a senha ou tirar a
pessoa derruba as sessões dela na hora. Fazer uma linha: python porteiro.py linha NOME  (a senha é lida da entrada).
"""
import base64
import hashlib
import hmac
import json
import os
import pathlib
import re
import secrets
import sys
import threading
import time
from collections import defaultdict, deque
from http.cookies import CookieError, SimpleCookie
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

ACESSO = pathlib.Path(os.environ.get("ACESSO", "/acesso"))
PORTA = int(os.environ.get("PORTA", "8000"))
SEGURO = os.environ.get("SEM_HTTPS") != "1"
COOKIE = "__Host-limite" if SEGURO else "limite"
APP = "https://ateolimite.invalid"  # de onde as páginas de dentro do aplicativo dizem que vêm
DIAS = 30
NOME = re.compile(r"[a-z0-9][a-z0-9._-]{1,39}")
JANELA, POR_ORIGEM, POR_NOME = 600, 10, 30
CONTA = threading.Semaphore(2)  # o scrypt usa 16 MB por conta: duas por vez
trava = threading.Lock()
erros: dict[str, deque] = defaultdict(deque)


def resumo(senha: str, sal: bytes) -> bytes:
    with CONTA:
        return hashlib.scrypt(senha.encode(), salt=sal, n=2**14, r=8, p=1, dklen=32)


def linha(nome: str, senha: str) -> str:
    sal = secrets.token_bytes(16)
    return f"{nome}:{sal.hex()}:{resumo(senha, sal).hex()}"


def usuarios() -> dict[str, tuple[bytes, bytes]]:
    try:
        texto = (ACESSO / "usuarios").read_text("utf8")
    except FileNotFoundError:
        return {}
    r = {}
    for parte in (x.strip().split(":") for x in texto.splitlines()):
        if len(parte) == 3 and NOME.fullmatch(parte[0]):
            r[parte[0]] = (bytes.fromhex(parte[1]), bytes.fromhex(parte[2]))
    return r


def assina(corpo: str) -> str:
    return hmac.new((ACESSO / "chave").read_bytes(), corpo.encode(), hashlib.sha256).hexdigest()


def sessao(nome: str, guardado: bytes, vence: int) -> str:
    # um pedaço do hash entra na assinatura: senha nova, sessão velha não vale
    corpo = f"{nome}|{vence}"
    return base64.urlsafe_b64encode(f"{corpo}|{assina(corpo + '|' + guardado.hex())}".encode()).decode()


def quem(cookie: str) -> str | None:
    try:
        return confere(SimpleCookie(cookie)[COOKIE].value)
    except (KeyError, CookieError):
        return None


def confere(valor: str) -> str | None:
    try:
        nome, vence, marca = base64.urlsafe_b64decode(valor).decode().split("|")
        if int(vence) < time.time():
            return None
        guardado = usuarios()[nome][1]
    except (KeyError, ValueError):
        return None
    return nome if hmac.compare_digest(marca, assina(f"{nome}|{vence}|{guardado.hex()}")) else None


def cheio(chave: str, limite: int) -> bool:
    with trava:
        fila = erros[chave]
        while fila and fila[0] < time.time() - JANELA:
            fila.popleft()
        if not fila:
            del erros[chave]
            return False
        return len(fila) >= limite


def errou(*chaves: str) -> None:
    with trava:
        if len(erros) > 20000:
            erros.clear()
        for c in chaves:
            erros[c].append(time.time())


class Porteiro(BaseHTTPRequestHandler):
    server_version, sys_version, timeout = "porteiro", "", 15

    def log_message(self, *a) -> None:
        pass

    def responde(self, codigo: int, corpo: bytes = b"", **cab: str) -> None:
        self.send_response(codigo)
        for k, v in {"Cache-Control": "no-store", "Content-Length": str(len(corpo)), **cab}.items():
            self.send_header(k.replace("_", "-"), v)
        self.end_headers()
        if corpo:
            self.wfile.write(corpo)

    def cookie(self, valor: str, segundos: int) -> str:
        return f"{COOKIE}={valor}; Path=/; Max-Age={segundos}; HttpOnly; SameSite=Lax" + ("; Secure" if SEGURO else "")

    def do_GET(self) -> None:
        if self.path == "/saude":
            return self.responde(200, b"ok\n")
        nome = quem(self.headers.get("Cookie", ""))
        if self.path == "/ver":
            return self.responde(204 if nome else 401)
        if self.path == "/quem":
            return self.responde(200 if nome else 401, json.dumps({"nome": nome}).encode(), Content_Type="application/json")
        self.responde(404)

    def do_POST(self) -> None:
        tamanho = int(self.headers.get("Content-Length") or 0) if (self.headers.get("Content-Length") or "0").isdigit() else 9999
        if tamanho > 4096:
            self.close_connection = True
            return self.responde(413)
        campos = parse_qs(self.rfile.read(tamanho).decode("utf8", "replace"))
        origem = self.headers.get("Origin")
        if self.path in ("/entrar-app", "/sessao-app"):
            # a sala pergunta de dentro da rede, sem origem; de fora, só o aplicativo
            if origem not in (None, APP):
                return self.responde(403)
            return self.app(campos)
        if origem and origem.split("//")[-1] != self.headers.get("Host"):
            return self.responde(403)
        if self.path == "/sair":
            return self.responde(303, Location="/entrar", Set_Cookie=self.cookie("", 0))
        if self.path != "/entrar":
            return self.responde(404)
        nome, certo = self.senha(campos)
        if certo is None:
            return self.responde(303, Location="/entrar?espera=1")
        if not certo:
            return self.responde(303, Location="/entrar?erro=1")
        segundos = DIAS * 86400
        self.responde(303, Location="/", Set_Cookie=self.cookie(sessao(nome, certo, int(time.time()) + segundos), segundos))

    def senha(self, campos: dict) -> tuple[str, bytes | None]:
        """O nome e o hash guardado, se a senha confere; vazio se não confere, None se houve erros demais."""
        nome, senha = campos.get("usuario", [""])[0].strip().lower(), campos.get("senha", [""])[0]
        ip = "ip " + self.headers.get("X-Forwarded-For", self.client_address[0]).split(",")[-1].strip()
        if cheio(ip, POR_ORIGEM) or cheio("nome " + nome[:40], POR_NOME):
            return nome, None
        # sem a pessoa, faz a mesma conta com um valor qualquer: o tempo não conta quem existe
        sal, guardado = usuarios().get(nome, (b"0" * 16, b""))
        if not hmac.compare_digest(resumo(senha[:200], sal), guardado):
            errou(ip, "nome " + nome[:40])
            return nome, b""
        return nome, guardado

    def app(self, campos: dict) -> None:
        def diz(codigo: int, **m: str) -> None:
            self.responde(codigo, json.dumps(m).encode(), Content_Type="application/json", Access_Control_Allow_Origin=APP, Vary="Origin")
        if self.path == "/sessao-app":
            valor = campos.get("chave", [""])[0]
            nome = confere(valor + "=" * (-len(valor) % 4))
            return diz(200, nome=nome) if nome else diz(401, erro="sessao")
        nome, certo = self.senha(campos)
        if not certo:
            return diz(429, erro="espera") if certo is None else diz(401, erro="senha")
        # sem o enchimento do base64: a chave viaja num lugar que não aceita "="
        diz(200, nome=nome, chave=sessao(nome, certo, int(time.time()) + DIAS * 86400).rstrip("="))


if __name__ == "__main__":
    if sys.argv[1:2] == ["linha"]:
        n, s = sys.argv[2].lower(), sys.stdin.read().rstrip("\r\n")
        if not NOME.fullmatch(n):
            sys.exit("nome: de 2 a 40 letras sem acento, números, ponto, traço")
        if len(s) < 8:
            sys.exit("a senha precisa de pelo menos 8 caracteres")
        print(linha(n, s))
    else:
        ThreadingHTTPServer(("0.0.0.0", PORTA), Porteiro).serve_forever()
