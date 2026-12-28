extends Node
## Quem testa o jogo e quem o fez: código de instalação, registro da máquina e das partidas, e mensagens.
## Só existe quando há `dados/servidor.json` ({"url": "https://..."}), que `versao/montar.sh --demo` escreve e que fica
## fora do Git; sem ele nada aparece e nada é enviado. Sem código também nada é enviado, e o jogo roda igual.
## O que não chega (sem internet) fica guardado em user://contato.json e vai na próxima vez. O servidor é versao/site/servidor/.

signal changed ## chegou mensagem, ou mudou o que está por enviar

const PLACE := "res://dados/servidor.json"
const BEAT := 30.0 ## de quanto em quanto tempo guarda o tempo de jogo e tenta enviar
const POLL := 120.0 ## de quanto em quanto tempo procura resposta; com a conversa aberta, a cada 10 s

var url := ""
var file := "user://contato.json" ## os testes usam outro
var active := false
var me := {} ## codigo, nome, token, instalacao, fila (o que falta enviar), saida (mensagens por enviar), aberto, segundos, onde
var messages := [] ## a conversa, como veio do servidor
var screen: Control = null ## contato_tela.gd, quando aberta
var _later := false ## escolheu jogar sem código nesta abertura
var _busy := false
var _beat := 0.0
var _poll := 0.0
var _began := 0.0
var _machine := {}
var _told := 0 ## última resposta já avisada na tela
var _run := {} ## a missão em andamento: nome, dificuldade, quadros


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if FileAccess.file_exists(PLACE):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLACE))
		if d is Dictionary and d.get("url", ""):
			start(d.url)


func start(where: String) -> void:
	url = where.trim_suffix("/")
	active = true
	_began = Time.get_unix_time_from_system()
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	me = d if d is Dictionary else {}
	if String(me.get("instalacao", "")).length() != 32:
		me.instalacao = _random()
	for k: String in ["fila", "saida"]:
		if me.get(k) is not Array:
			me[k] = []
	if me.get("aberto", false): # da última vez, ninguém fechou: travou, caiu a luz ou foi morto
		note("fechou_sozinho", {"segundos": me.get("segundos", 0), "onde": me.get("onde", "")})
	me.aberto = true
	me.segundos = 0
	me.onde = "Tela inicial"
	note("inicio")
	save()
	set_process(true)
	_look_inside()


func save() -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(me))


func known() -> bool:
	return me.get("token", "") != ""


static func _random() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func version() -> String:
	return ProjectSettings.get_setting("application/config/version", "")


# --- a máquina -------------------------------------------------------------------------------

## Sem nome do computador, do usuário nem número de série.
func _look_inside() -> void:
	var size := DisplayServer.screen_get_size()
	_machine = {
		"sistema": ("%s %s" % [OS.get_distribution_name(), OS.get_version_alias()]).strip_edges(),
		"processador": OS.get_processor_name().strip_edges(), "nucleos": str(OS.get_processor_count()),
		"memoria_mb": str(int(OS.get_memory_info().get("physical", 0)) / 1048576),
		"placa": RenderingServer.get_video_adapter_name(), "fabricante": RenderingServer.get_video_adapter_vendor(),
		"video": "%s, %s %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()],
		"tela": "%d x %d, %d Hz" % [size.x, size.y, roundi(DisplayServer.screen_get_refresh_rate())], "idioma": OS.get_locale(),
	}
	if DisplayServer.get_name() != "headless":
		var box := [""] # perguntar o driver demora: fica em segundo plano
		var task := WorkerThreadPool.add_task(func() -> void: box[0] = " ".join(OS.get_video_adapter_driver_info()))
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		_machine.driver = box[0]
	flush()
	fetch()


# --- as partidas ----------------------------------------------------------------------------

## Anota um acontecimento para enviar. Sem código, não anota nada.
func note(kind: String, data := {}) -> void:
	if not active or not known():
		return
	me.fila.append({"chave": _random(), "tipo": kind, "quando": int(Time.get_unix_time_from_system()), "versao": version(), "dados": data})
	if me.fila.size() > 300:
		me.fila = me.fila.slice(-300)
	save()


## main.gd chama a cada lugar montado: base, campo ou missão.
func place(mode: String, m: Dictionary) -> void:
	if not active:
		return
	mission_over("saiu no meio")
	me.onde = m.name if mode == "missao" else ("Campo de tiro" if mode == "campo" else Themes.home())
	if mode == "missao":
		_run = {"missao": m.name, "dificuldade": Missions.level().name, "quadros": [], "conta": -4.0}
		note("missao_inicio", {"missao": _run.missao, "dificuldade": _run.dificuldade})
	save()
	flush()


func mission_over(how: String) -> void:
	if _run.is_empty():
		return
	var q: Array = _run.quadros
	q.sort()
	var data := {"missao": _run.missao, "dificuldade": _run.dificuldade, "resultado": how, "segundos": int(Game.elapsed), "abates": Game.kills}
	if q:
		data.fps = roundi(q.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / q.size())
		data.fps_baixo = roundi(q[q.size() / 20]) # um segundo em cada vinte foi pior que isto
	_run = {}
	note("missao_fim", data)


func _process(delta: float) -> void:
	if not _run.is_empty() and not get_tree().paused:
		_run.conta += delta
		if _run.conta >= 1.0:
			_run.conta = 0.0
			if _run.quadros.size() < 7200:
				_run.quadros.append(Engine.get_frames_per_second())
	_beat += delta
	if _beat >= BEAT:
		_beat = 0.0
		me.segundos = int(Time.get_unix_time_from_system() - _began)
		save()
		flush()
	_poll += delta
	if _poll >= (10.0 if screen else POLL):
		fetch()


func _exit_tree() -> void:
	if not active:
		return
	mission_over("saiu no meio")
	note("fim", {"segundos": int(Time.get_unix_time_from_system() - _began)})
	me.aberto = false
	save()


# --- a conversa com o servidor -----------------------------------------------------------------

func _ask(path: String, data: Variant = null) -> Dictionary:
	var r := HTTPRequest.new()
	r.use_threads = DisplayServer.get_name() != "headless"
	r.timeout = 15.0
	r.max_redirects = 0
	r.body_size_limit = 1048576
	add_child(r)
	var heads := PackedStringArray(["Content-Type: application/json"])
	if known():
		heads.append("Authorization: Bearer " + String(me.token))
	var out := {"code": 0, "data": {}}
	if r.request(url + path, heads, HTTPClient.METHOD_GET if data == null else HTTPClient.METHOD_POST, "" if data == null else JSON.stringify(data)) == OK:
		var back: Array = await r.request_completed
		if back[0] == HTTPRequest.RESULT_SUCCESS:
			out.code = back[1]
			var d: Variant = JSON.parse_string((back[3] as PackedByteArray).get_string_from_utf8())
			if d is Dictionary:
				out.data = d
	r.queue_free()
	if out.code == 401 and path != "/api/ativar": # o código passou a valer em outra instalação, ou foi apagado
		me.erase("token")
		save()
		changed.emit()
	return out


## Troca o código por uma chave deste computador. Devolve "" se deu certo, senão o motivo.
func enter(code: String) -> String:
	me.erase("token")
	var a: Dictionary = await _ask("/api/ativar", {"codigo": code, "instalacao": me.instalacao, "maquina": _machine, "versao": version()})
	if a.code != 200:
		return a.data.get("erro", "Sem conexão com o servidor. Você pode jogar e tentar depois.")
	me.codigo = code.strip_edges().to_upper()
	me.nome = a.data.nome
	me.token = a.data.token
	_take(a.data)
	note("inicio")
	flush()
	return ""


## Envia o que está guardado, partidas e mensagens.
func flush() -> void:
	if _busy or not known() or (me.fila.is_empty() and me.saida.is_empty()):
		return
	_busy = true
	while known() and not me.fila.is_empty():
		var some: Array = me.fila.slice(0, 50)
		var a: Dictionary = await _ask("/api/eventos", {"eventos": some, "maquina": _machine, "versao": version()})
		if a.code == 0 or a.code == 401 or a.code == 429 or a.code >= 500:
			break
		me.fila = me.fila.slice(some.size())
		save()
	while known() and not me.saida.is_empty():
		var one: Dictionary = me.saida[0]
		var a: Dictionary = await _ask("/api/mensagens", one)
		if a.code == 0 or a.code == 401 or a.code == 429 or a.code >= 500:
			break
		me.saida.erase(one)
		save()
		if a.code == 200:
			_take(a.data)
	_busy = false
	changed.emit()


func say(text: String) -> void:
	me.saida.append({"chave": _random(), "texto": text.left(2000), "contexto": context()})
	save()
	changed.emit()
	flush()


## Onde se estava ao escrever: ajuda a entender a mensagem.
func context() -> String:
	var out: String = me.get("onde", "")
	if not _run.is_empty():
		out += " (%s), %d:%02d de missão" % [_run.dificuldade, int(Game.elapsed) / 60, int(Game.elapsed) % 60]
		if _run.quadros:
			out += ", %d quadros por segundo" % roundi(_run.quadros[-1])
	return out + ", versão " + version()


func fetch() -> void:
	_poll = 0.0
	if not known():
		return
	var a: Dictionary = await _ask("/api/mensagens")
	if a.code == 200:
		_take(a.data)


func _take(data: Dictionary) -> void:
	if data.get("mensagens") is not Array:
		return
	messages = data.mensagens
	if screen and unread():
		seen()
	elif unread() and _last() > _told:
		_told = _last()
		Game.message.emit("O autor respondeu. Aperte Esc e abra “Falar com o autor”.", 7.0)
	changed.emit()


func _last() -> int:
	return messages.reduce(func(n: int, m: Dictionary) -> int: return maxi(n, int(m.id)), 0)


func unread() -> int:
	return messages.filter(func(m: Dictionary) -> bool: return m.autor == "dono" and int(m.lida) == 0).size()


func seen() -> void:
	for m: Dictionary in messages:
		m.lida = 1
	_ask("/api/vistas", {"ate": _last()})


# --- as telas -------------------------------------------------------------------------------------

## A linha dos menus.
func title() -> String:
	var n := unread()
	return "Falar com o autor" + ("" if n == 0 else "  (%d nova%s)" % [n, "s" if n > 1 else ""])


## Na tela inicial, quem ainda não pôs o código é convidado a pôr, uma vez por abertura.
func welcome() -> void:
	if active and not known() and not _later:
		show_screen(true)


func show_screen(first := false) -> void:
	if screen:
		return
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	screen = preload("res://scripts/contato_tela.gd").new()
	screen.first = first
	layer.add_child(screen)
	if known():
		fetch()
		if unread():
			seen()


func hide_screen() -> void:
	if screen:
		_later = _later or not known()
		screen.get_parent().queue_free()
		screen = null
