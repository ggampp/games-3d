"""Registro de quem testa o Incursão: códigos de instalação, máquinas, partidas e mensagens.

Só biblioteca padrão e SQLite. Quem cuida das senhas é o nginx na frente:
  /registro   com a senha dos amigos: nome -> código de instalação
  /painel     com a senha do dono: jogadores, máquinas, partidas, conversas
  /api/       sem senha do nginx: o jogo se identifica pelo código e, depois, por um token
Rodar aqui: DADOS=pasta PORTA=8765 python app.py
"""
import csv
import hashlib
import hmac
import html
import io
import json
import os
import pathlib
import re
import secrets
import sqlite3
import threading
import time
from collections import defaultdict, deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

DADOS = pathlib.Path(os.environ.get("DADOS", "/dados"))
PORTA = int(os.environ.get("PORTA", "8000"))
LETRAS = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  # sem I, L, O, 0 e 1, que se confundem
MAQUINAS_POR_CODIGO = 3
MAIOR_PEDIDO = 32 * 1024
GUARDA_DIAS = 365
TIPOS = {"inicio", "missao_inicio", "missao_fim", "fim", "fechou_sozinho"}
CAMPOS = ("sistema", "processador", "nucleos", "memoria_mb", "placa", "fabricante", "driver", "video", "tela", "idioma")

ESQUEMA = """
create table if not exists jogadores (id integer primary key, nome text not null, contato text not null default '',
  codigo text not null unique, criado integer not null);
create table if not exists instalacoes (id integer primary key, jogador integer not null references jogadores on delete cascade,
  instalacao text not null, token text not null unique, maquina text not null, versao text not null, criado integer not null,
  visto integer not null, unique (jogador, instalacao));
create table if not exists eventos (id integer primary key, instalacao integer not null references instalacoes on delete cascade,
  chave text not null, tipo text not null, quando integer not null, versao text not null, dados text not null, unique (instalacao, chave));
create table if not exists mensagens (id integer primary key, jogador integer not null references jogadores on delete cascade,
  autor text not null check (autor in ('jogador', 'dono')), texto text not null, contexto text not null default '',
  chave text, quando integer not null, lida integer not null default 0, unique (jogador, chave));
create index if not exists eventos_por_instalacao on eventos (instalacao, quando);
create index if not exists mensagens_por_jogador on mensagens (jogador, id);
"""


def agora() -> int:
    return int(time.time())


def banco() -> sqlite3.Connection:
    db = sqlite3.connect(DADOS / "registro.db", timeout=10)
    db.row_factory = sqlite3.Row
    db.execute("pragma foreign_keys = on")
    return db


def preparar() -> None:
    DADOS.mkdir(parents=True, exist_ok=True)
    db = banco()
    db.execute("pragma journal_mode = wal")
    db.executescript(ESQUEMA)
    db.commit()
    db.close()


def cuidar() -> None:
    """Uma vez por dia: apaga partidas antigas e guarda uma cópia do banco, das últimas sete."""
    while True:
        try:
            db = banco()
            with db:
                db.execute("delete from eventos where quando < ?", (agora() - GUARDA_DIAS * 86400,))
            pasta = DADOS / "copias"
            pasta.mkdir(exist_ok=True)
            copia = sqlite3.connect(pasta / f"registro-{time.strftime('%Y%m%d')}.db")
            db.backup(copia)
            copia.close()
            db.close()
            for velha in sorted(pasta.glob("registro-*.db"))[:-7]:
                velha.unlink()
        except Exception as e:  # a cópia de hoje falhou; o serviço continua
            print("cuidar:", repr(e), flush=True)
        time.sleep(86400)


def embaralha(token: str) -> str:
    return hashlib.sha256(token.encode()).hexdigest()


def limpa(texto, maximo: int, linhas=False) -> str:
    texto = str(texto if texto is not None else "")
    texto = "".join(c for c in texto.replace("\r", "") if c.isprintable() or (linhas and c == "\n"))
    return texto.strip()[:maximo]


def novo_codigo() -> str:
    parte = lambda: "".join(secrets.choice(LETRAS) for _ in range(4))
    return f"HARPIA-{parte()}-{parte()}"


def acerta_codigo(texto) -> str:
    """Aceita minúsculas, espaços e a falta dos traços ou da palavra HARPIA."""
    s = re.sub(r"[^A-Z0-9]", "", str(texto).upper())
    s = s.removeprefix("HARPIA")
    return f"HARPIA-{s[:4]}-{s[4:]}" if len(s) == 8 else ""


class Freio:
    """Limite de pedidos por origem, só na memória."""

    def __init__(self):
        self.vezes = defaultdict(deque)
        self.trava = threading.Lock()

    def passou(self, chave, maximo: int, segundos: int) -> bool:
        t = time.monotonic()
        with self.trava:
            if len(self.vezes) > 5000:
                self.vezes.clear()
            fila = self.vezes[chave]
            while fila and fila[0] < t - segundos:
                fila.popleft()
            if len(fila) >= maximo:
                return True
            fila.append(t)
            return False


freio = Freio()


class Erro(Exception):
    def __init__(self, codigo: int, texto: str):
        super().__init__(texto)
        self.codigo, self.texto = codigo, texto


class Pedido(BaseHTTPRequestHandler):
    server_version = "registro"
    sys_version = ""
    timeout = 20

    def log_message(self, formato, *args):  # sem IP no registro do serviço
        print(time.strftime("%Y-%m-%d %H:%M:%S"), self.command, urlsplit(self.path).path, args[1] if len(args) > 1 else "", flush=True)

    # --- entrada e saída -------------------------------------------------------------

    def origem(self) -> str:
        return (self.headers.get("X-Forwarded-For") or self.client_address[0]).split(",")[-1].strip()

    def corpo(self) -> bytes:
        try:
            tamanho = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            raise Erro(400, "Pedido inválido.")
        if tamanho < 0 or tamanho > MAIOR_PEDIDO:
            raise Erro(413, "Mensagem grande demais.")
        return self.rfile.read(tamanho)

    def json(self) -> dict:
        try:
            d = json.loads(self.corpo() or b"{}")
        except ValueError:
            raise Erro(400, "Pedido inválido.")
        if not isinstance(d, dict):
            raise Erro(400, "Pedido inválido.")
        return d

    def responde(self, codigo: int, corpo: bytes, tipo: str, mais=()) -> None:
        self.send_response(codigo)
        self.send_header("Content-Type", tipo)
        self.send_header("Content-Length", str(len(corpo)))
        self.send_header("Cache-Control", "no-store")
        for k, v in mais:
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(corpo)

    def manda(self, dados, codigo=200) -> None:
        self.responde(codigo, json.dumps(dados, ensure_ascii=False).encode(), "application/json; charset=utf-8")

    def pagina(self, titulo: str, miolo: str, codigo=200) -> None:
        self.responde(codigo, MOLDE.replace("@TITULO@", html.escape(titulo)).replace("@MIOLO@", miolo).encode(), "text/html; charset=utf-8",
                      [("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'")])

    def vai_para(self, onde: str) -> None:
        self.responde(303, b"", "text/plain", [("Location", onde)])

    def do_GET(self):
        self.atende(GET)

    def do_POST(self):
        self.atende(POST)

    def atende(self, rotas) -> None:
        caminho = urlsplit(self.path).path.rstrip("/") or "/"
        try:
            for molde, faz in rotas:
                m = re.fullmatch(molde, caminho)
                if m:
                    db = banco()
                    try:
                        with db:
                            saida = faz(self, db, *m.groups())
                    finally:
                        db.close()
                    if saida:
                        saida()
                    return
            raise Erro(404, "Não encontrado.")
        except Erro as e:
            self.manda({"erro": e.texto}, e.codigo)
        except (BrokenPipeError, ConnectionResetError, TimeoutError):
            pass
        except Exception as e:
            print("erro:", repr(e), flush=True)
            self.manda({"erro": "O servidor falhou. Tente de novo daqui a pouco."}, 500)

    def instalacao(self, db) -> sqlite3.Row:
        cabeca = self.headers.get("Authorization") or ""
        achado = db.execute("select * from instalacoes where token = ?", (embaralha(cabeca.removeprefix("Bearer ")),)).fetchone() if cabeca.startswith("Bearer ") else None
        if not achado:
            if freio.passou(("token", self.origem()), 60, 600):
                raise Erro(429, "Tentativas demais. Espere alguns minutos.")
            raise Erro(401, "Código não reconhecido neste computador.")
        if freio.passou(("uso", achado["id"]), 120, 60):
            raise Erro(429, "Pedidos demais. Espere um pouco.")
        db.execute("update instalacoes set visto = ? where id = ?", (agora(), achado["id"]))
        return achado

    def mesma_casa(self) -> None:
        """O painel só aceita formulários da própria página."""
        de = self.headers.get("Origin")
        if de is None or not hmac.compare_digest(urlsplit(de).netloc, self.headers.get("Host") or ""):
            raise Erro(403, "Pedido de outra página.")


# --- o jogo ---------------------------------------------------------------------------------

def conversa(db, jogador: int) -> list:
    linhas = db.execute("select id, autor, texto, quando, lida from mensagens where jogador = ? order by id desc limit 100", (jogador,)).fetchall()
    return [dict(x) for x in reversed(linhas)]


def registro(p: Pedido, db):
    if freio.passou(("registro", p.origem()), 10, 3600):
        raise Erro(429, "Cadastros demais deste lugar. Tente daqui a uma hora.")
    d = p.json()
    nome = limpa(d.get("nome"), 60)
    if len(nome) < 2:
        raise Erro(400, "Escreva o seu nome ou apelido.")
    if d.get("aceito") is not True:
        raise Erro(400, "Marque que você concorda com o que o jogo envia.")
    if db.execute("select count(*) from jogadores").fetchone()[0] >= 1000:
        raise Erro(503, "O cadastro está cheio.")
    codigo = novo_codigo()
    db.execute("insert into jogadores (nome, contato, codigo, criado) values (?, ?, ?, ?)", (nome, limpa(d.get("contato"), 120), codigo, agora()))
    return lambda: p.manda({"codigo": codigo, "nome": nome})


def ativar(p: Pedido, db):
    if freio.passou(("ativar", p.origem()), 15, 600):
        raise Erro(429, "Tentativas demais. Espere dez minutos.")
    d = p.json()
    jogador = db.execute("select * from jogadores where codigo = ?", (acerta_codigo(d.get("codigo", "")),)).fetchone()
    if not jogador:
        raise Erro(404, "Este código não existe. Confira as letras.")
    qual = limpa(d.get("instalacao"), 64)
    if not re.fullmatch(r"[0-9a-f]{32}", qual):
        raise Erro(400, "Pedido inválido.")
    dela = d.get("maquina") if isinstance(d.get("maquina"), dict) else {}
    maquina = json.dumps({k: limpa(dela.get(k), 120) for k in CAMPOS}, ensure_ascii=False)
    token, t, versao = secrets.token_urlsafe(32), agora(), limpa(d.get("versao"), 30)
    antiga = db.execute("select id from instalacoes where jogador = ? and instalacao = ?", (jogador["id"], qual)).fetchone()
    if antiga:
        db.execute("update instalacoes set token = ?, maquina = ?, versao = ?, visto = ? where id = ?", (embaralha(token), maquina, versao, t, antiga["id"]))
    else:
        if db.execute("select count(*) from instalacoes where jogador = ?", (jogador["id"],)).fetchone()[0] >= MAQUINAS_POR_CODIGO:
            raise Erro(409, f"Este código já está em {MAQUINAS_POR_CODIGO} computadores. Peça outro.")
        db.execute("insert into instalacoes (jogador, instalacao, token, maquina, versao, criado, visto) values (?, ?, ?, ?, ?, ?, ?)",
                   (jogador["id"], qual, embaralha(token), maquina, versao, t, t))
    lista = conversa(db, jogador["id"])
    return lambda: p.manda({"token": token, "nome": jogador["nome"], "mensagens": lista})


def eventos(p: Pedido, db):
    eu = p.instalacao(db)
    d = p.json()
    lista = d.get("eventos")
    if not isinstance(lista, list) or len(lista) > 50:
        raise Erro(400, "Pedido inválido.")
    if isinstance(d.get("maquina"), dict):
        db.execute("update instalacoes set maquina = ?, versao = ? where id = ?",
                   (json.dumps({k: limpa(d["maquina"].get(k), 120) for k in CAMPOS}, ensure_ascii=False), limpa(d.get("versao"), 30), eu["id"]))
    for e in lista:
        if not isinstance(e, dict) or e.get("tipo") not in TIPOS:
            continue
        quando = e.get("quando")
        quando = int(quando) if isinstance(quando, (int, float)) and abs(quando - agora()) < 400 * 86400 else agora()
        dados = e.get("dados") if isinstance(e.get("dados"), dict) else {}
        dados = {limpa(k, 30): v if isinstance(v, (int, float, bool)) else limpa(v, 200) for k, v in list(dados.items())[:20]}
        db.execute("insert or ignore into eventos (instalacao, chave, tipo, quando, versao, dados) values (?, ?, ?, ?, ?, ?)",
                   (eu["id"], limpa(e.get("chave"), 64) or secrets.token_hex(8), e["tipo"], quando, limpa(e.get("versao"), 30), json.dumps(dados, ensure_ascii=False)))
    db.execute("delete from eventos where instalacao = ? and id not in (select id from eventos where instalacao = ? order by id desc limit 5000)", (eu["id"], eu["id"]))
    return lambda: p.manda({"certo": True})


def ler(p: Pedido, db):
    eu = p.instalacao(db)
    lista = conversa(db, eu["jogador"])
    return lambda: p.manda({"mensagens": lista})


def vistas(p: Pedido, db):
    eu = p.instalacao(db)
    ate = p.json().get("ate")
    db.execute("update mensagens set lida = 1 where jogador = ? and autor = 'dono' and id <= ?", (eu["jogador"], ate if isinstance(ate, int) else 0))
    return lambda: p.manda({"certo": True})


def escrever(p: Pedido, db):
    eu = p.instalacao(db)
    d = p.json()
    texto = limpa(d.get("texto"), 2000, linhas=True)
    if not texto:
        raise Erro(400, "Escreva alguma coisa antes de enviar.")
    if db.execute("select count(*) from mensagens where jogador = ? and autor = 'jogador' and quando > ?", (eu["jogador"], agora() - 86400)).fetchone()[0] >= 100:
        raise Erro(429, "Mensagens demais por hoje. Continue amanhã.")
    db.execute("insert or ignore into mensagens (jogador, autor, texto, contexto, chave, quando) values (?, 'jogador', ?, ?, ?, ?)",
               (eu["jogador"], texto, limpa(d.get("contexto"), 300), limpa(d.get("chave"), 64) or secrets.token_hex(8), agora()))
    lista = conversa(db, eu["jogador"])
    return lambda: p.manda({"mensagens": lista})


# --- o painel do dono ---------------------------------------------------------------------------

E = lambda x: html.escape(str(x if x is not None else ""))
DIA = lambda t: time.strftime("%d/%m/%Y %H:%M", time.gmtime(t - 3 * 3600)) if t else "nunca"  # horário de Brasília


def duracao(s) -> str:
    s = int(s or 0)
    return f"{s // 3600} h {s % 3600 // 60:02d} min" if s >= 3600 else f"{s // 60} min"


def resumo(db, jogador: int) -> dict:
    r = {"tempo": 0, "vitorias": 0, "tentativas": 0, "quedas": 0, "fps": []}
    for e in db.execute("select e.tipo, e.dados from eventos e join instalacoes i on i.id = e.instalacao where i.jogador = ?", (jogador,)):
        d = json.loads(e["dados"])
        num = lambda k: d.get(k) if isinstance(d.get(k), (int, float)) else 0
        if e["tipo"] in ("fim", "fechou_sozinho"):
            r["tempo"] += max(0, min(num("segundos"), 86400))
            r["quedas"] += e["tipo"] == "fechou_sozinho"
        elif e["tipo"] == "missao_fim":
            r["tentativas"] += 1
            r["vitorias"] += d.get("resultado") == "vitória"
            if num("fps") > 0:
                r["fps"].append(num("fps"))
    r["fps"] = round(sum(r["fps"]) / len(r["fps"])) if r["fps"] else None
    return r


def painel(p: Pedido, db):
    linhas = []
    for j in db.execute("""select j.*, (select max(visto) from instalacoes where jogador = j.id) visto,
        (select count(*) from mensagens where jogador = j.id and autor = 'jogador' and lida = 0) novas,
        (select maquina from instalacoes where jogador = j.id order by visto desc limit 1) maquina from jogadores j
        order by novas > 0 desc, coalesce(visto, criado) desc"""):
        r, m = resumo(db, j["id"]), json.loads(j["maquina"] or "{}")
        novas = f'<b class="novas">{j["novas"]} nova{"s" if j["novas"] > 1 else ""}</b>' if j["novas"] else ""
        linhas.append(f'<tr><td><a href="/painel/jogador/{j["id"]}">{E(j["nome"])}</a> {novas}<small>{E(j["contato"])}</small></td><td><code>{E(j["codigo"])}</code></td>'
                      f'<td>{DIA(j["visto"]) if j["visto"] else "ainda não entrou"}</td><td>{duracao(r["tempo"])}</td><td>{r["vitorias"]} de {r["tentativas"]}</td>'
                      f'<td>{E(m.get("placa"))}</td><td>{r["fps"] or ""}</td><td>{r["quedas"] or ""}</td></tr>')
    miolo = f"""<h1>Quem está testando</h1><p class="nota">{len(linhas)} cadastrado{"s" if len(linhas) != 1 else ""}. Atualize a página para ver o que chegou. <a href="/painel/partidas.csv">Baixar as partidas em planilha</a></p>
<div class="rola"><table><tr><th>Jogador<th>Código<th>Última vez<th>Tempo de jogo<th>Missões vencidas<th>Placa de vídeo<th>Quadros/s<th>Fechou sozinho</tr>{"".join(linhas)}</table></div>"""
    return lambda: p.pagina("Painel", miolo)


NOMES = {"inicio": "Abriu o jogo", "fim": "Fechou o jogo", "fechou_sozinho": "O jogo fechou sozinho", "missao_inicio": "Começou uma missão", "missao_fim": "Terminou uma missão"}


def conta(tipo: str, d: dict) -> str:
    """Uma partida em uma frase."""
    num = lambda k: int(d[k]) if isinstance(d.get(k), (int, float)) else None
    if tipo in ("fim", "fechou_sozinho"):
        return f"depois de {duracao(num('segundos'))}" + (f", em {d['onde']}" if d.get("onde") else "")
    if tipo not in ("missao_inicio", "missao_fim"):
        return ""
    s = f"{d.get('missao', '')}, {d.get('dificuldade', '')}"
    if tipo == "missao_fim":
        t = num("segundos") or 0
        s += f": {d.get('resultado', '')} em {t // 60}:{t % 60:02d}, {num('abates') or 0} abates"
        if num("fps"):
            s += f", {num('fps')} quadros/s ({num('fps_baixo') or 0} nos piores momentos)"
    return s


def jogador(p: Pedido, db, qual):
    j = db.execute("select * from jogadores where id = ?", (int(qual),)).fetchone()
    if not j:
        raise Erro(404, "Jogador não encontrado.")
    falas = "".join(f'<div class="fala {E(m["autor"])}"><p>{E(m["texto"])}</p><small>{"Você" if m["autor"] == "dono" else E(j["nome"])}, {DIA(m["quando"])}'
                    f'{" · lida" if m["autor"] == "dono" and m["lida"] else ""}{" · " + E(m["contexto"]) if m["contexto"] else ""}</small></div>'
                    for m in db.execute("select * from mensagens where jogador = ? order by id", (j["id"],)))
    db.execute("update mensagens set lida = 1 where jogador = ? and autor = 'jogador'", (j["id"],))
    maquinas = ""
    for i in db.execute("select * from instalacoes where jogador = ? order by visto desc", (j["id"],)):
        m = json.loads(i["maquina"])
        rotulos = {"sistema": "Sistema", "processador": "Processador", "nucleos": "Núcleos", "memoria_mb": "Memória (MB)", "placa": "Placa de vídeo", "fabricante": "Fabricante", "driver": "Driver", "video": "Modo gráfico", "tela": "Tela", "idioma": "Idioma"}
        maquinas += "<table class=ficha>" + "".join(f"<tr><td>{r}<td>{E(m.get(k))}</tr>" for k, r in rotulos.items()) + f"<tr><td>Versão do jogo<td>{E(i['versao'])}</tr><tr><td>Última vez<td>{DIA(i['visto'])}</tr></table>"
    partidas = ""
    for e in db.execute("select e.* from eventos e join instalacoes i on i.id = e.instalacao where i.jogador = ? order by e.quando desc, e.id desc limit 200", (j["id"],)):
        partidas += f"<tr><td class=junto>{DIA(e['quando'])}<td class=junto>{NOMES[e['tipo']]}<td>{E(conta(e['tipo'], json.loads(e['dados'])))}<td>{E(e['versao'])}</tr>"
    miolo = f"""<p><a href="/painel">Voltar à lista</a></p><h1>{E(j["nome"])}</h1><p class="nota">{E(j["contato"]) or "Sem contato"} · <code>{E(j["codigo"])}</code> · cadastro em {DIA(j["criado"])}</p>
<h2>Conversa</h2><div class="conversa">{falas or '<p class="nota">Nenhuma mensagem ainda.</p>'}</div>
<form method="post" action="/painel/jogador/{j["id"]}/responder"><label for="texto">Responder (aparece dentro do jogo)</label><textarea id="texto" name="texto" maxlength="2000" rows="3" required></textarea><button>Enviar resposta</button></form>
<h2>Computador</h2>{maquinas or '<p class="nota">O código ainda não foi usado.</p>'}
<h2>Partidas</h2><div class="rola"><table>{partidas or '<tr><td class="nota">Nada ainda.</tr>'}</table></div>
<h2>Apagar</h2><form method="post" action="/painel/jogador/{j["id"]}/apagar"><label><input type="checkbox" name="certeza" value="sim" required> Apagar {E(j["nome"])}, com o código, o computador, as partidas e a conversa. Não dá para desfazer.</label><button class="perigo">Apagar</button></form>"""
    return lambda: p.pagina(j["nome"], miolo)


def responder(p: Pedido, db, qual):
    p.mesma_casa()
    texto = limpa(parse_qs(p.corpo().decode("utf-8", "replace")).get("texto", [""])[0], 2000, linhas=True)
    if not db.execute("select 1 from jogadores where id = ?", (int(qual),)).fetchone():
        raise Erro(404, "Jogador não encontrado.")
    if texto:
        db.execute("insert into mensagens (jogador, autor, texto, quando) values (?, 'dono', ?, ?)", (int(qual), texto, agora()))
    return lambda: p.vai_para(f"/painel/jogador/{int(qual)}")


def apagar(p: Pedido, db, qual):
    p.mesma_casa()
    if parse_qs(p.corpo().decode("utf-8", "replace")).get("certeza") != ["sim"]:
        raise Erro(400, "Marque a caixa para apagar.")
    db.execute("delete from jogadores where id = ?", (int(qual),))
    return lambda: p.vai_para("/painel")


def planilha(p: Pedido, db):
    saida = io.StringIO()
    w = csv.writer(saida, delimiter=";")
    w.writerow(["quando", "jogador", "versao", "o que", "missao", "dificuldade", "resultado", "segundos", "fps", "fps_baixo", "abates", "placa", "processador", "memoria_mb"])
    seguro = lambda v: "'" + str(v) if str(v)[:1] in ("=", "+", "-", "@", "\t") else v  # planilha não executa o que o jogador escreveu
    for e in db.execute("select e.*, i.maquina, j.nome from eventos e join instalacoes i on i.id = e.instalacao join jogadores j on j.id = i.jogador order by e.quando"):
        d, m = json.loads(e["dados"]), json.loads(e["maquina"])
        w.writerow([seguro(x) for x in [DIA(e["quando"]), e["nome"], e["versao"], NOMES[e["tipo"]], *(d.get(k, "") for k in ("missao", "dificuldade", "resultado", "segundos", "fps", "fps_baixo", "abates")),
                                        m.get("placa"), m.get("processador"), m.get("memoria_mb")]])
    corpo = ("\ufeff" + saida.getvalue()).encode()
    return lambda: p.responde(200, corpo, "text/csv; charset=utf-8", [("Content-Disposition", 'attachment; filename="incursao-partidas.csv"')])


GET = [
    ("/saude", lambda p, db: lambda: p.manda({"certo": True})),
    ("/api/mensagens", ler),
    ("/painel", painel),
    ("/painel/partidas.csv", planilha),
    (r"/painel/jogador/(\d{1,9})", jogador),
]
POST = [
    ("/registro", registro),
    ("/api/ativar", ativar),
    ("/api/eventos", eventos),
    ("/api/mensagens", escrever),
    ("/api/vistas", vistas),
    (r"/painel/jogador/(\d{1,9})/responder", responder),
    (r"/painel/jogador/(\d{1,9})/apagar", apagar),
]

MOLDE = """<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>@TITULO@, Incursão</title><style>
:root{color-scheme:dark}*{box-sizing:border-box}body{margin:0 auto;padding:28px 20px 60px;max-width:1180px;background:#0a120d;color:#eee8d6;font:17px/1.5 Bahnschrift,"Segoe UI",system-ui,sans-serif}
h1{font-size:38px;line-height:1.1;margin:0 0 8px}h2{font-size:25px;margin:38px 0 12px}a{color:#f5b334}.nota,small{color:#a9b39c}small{display:block;font-size:14px}
.rola{overflow-x:auto}table{border-collapse:collapse;width:100%}th{text-align:left;color:#a9b39c;font-weight:400}td,th{padding:9px 14px 9px 0;border-bottom:1px solid #26352c;vertical-align:top}code{white-space:nowrap}
.ficha{max-width:640px;margin-bottom:22px}.ficha td:first-child{color:#a9b39c;width:180px}.junto,.novas{white-space:nowrap}.novas{background:#f5b334;color:#17130a;padding:1px 8px;font-size:14px}
.fala{max-width:640px;margin:0 0 10px;padding:10px 14px;background:#14211a}.fala.dono{margin-left:auto;background:#33290f}.fala p{margin:0 0 4px;white-space:pre-wrap;overflow-wrap:anywhere}
form{margin-top:18px}label{display:block;margin-bottom:8px}textarea{width:100%;background:#14211a;color:inherit;border:1px solid #4a5a4f;padding:10px;font:inherit}
button{margin-top:8px;background:#f5b334;color:#17130a;border:0;padding:11px 22px;font:inherit;font-weight:700;cursor:pointer}.perigo{background:#b8432f;color:#fff}:focus-visible{outline:3px solid #eee8d6;outline-offset:2px}
</style></head><body>@MIOLO@</body></html>"""


if __name__ == "__main__":
    preparar()
    threading.Thread(target=cuidar, daemon=True).start()
    ThreadingHTTPServer.daemon_threads = True
    print("ouvindo na porta", PORTA, flush=True)
    ThreadingHTTPServer(("", PORTA), Pedido).serve_forever()
