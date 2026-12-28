extends Node
## O código de instalação, o registro das partidas e as mensagens, contra o servidor de verdade (versao/site/servidor/app.py),
## aberto aqui em uma pasta temporária. Precisa de python. Com janela, fotografa em res://shots/contato_*.png
## godot --path . res://tests/contato.tscn

const URL := "http://127.0.0.1:8792"
var HOME := "user://teste_contato/"
var fails := 0
var pid := -1


func _ready() -> void:
	if get_tree().current_scene == self: # sobrevive à troca de cena
		var d := Node.new()
		d.set_script(get_script())
		get_tree().root.add_child.call_deferred(d)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_clean()
	DirAccess.make_dir_recursive_absolute(HOME)
	Missions.file = HOME + "progresso.cfg"
	Arsenal.file = HOME + "arsenal.cfg"
	Options.file = HOME + "opcoes.cfg"
	Campaign.folder = HOME
	Contato.file = HOME + "contato.json"
	check("sem dados/servidor.json, nada existe", not Contato.active or FileAccess.file_exists(Contato.PLACE))
	_serve()
	for i in 60:
		if (await ask("/saude"))[0] == 200:
			break
		await wait(0.1)
	var code: String = (await ask("/registro", {"nome": "Ana Souza", "contato": "", "aceito": true}))[1].codigo
	Contato.start(URL)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await wait(2.0)
	await _code(code)
	await _talk()
	await _mission()
	await _offline()
	await _crash()
	OS.kill(pid)
	print("RESULTADO: %d falha(s)" % fails)
	Contato.active = false
	_clean()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit(1 if fails else 0)


func _code(code: String) -> void:
	var m: PauseMenu = main().menu
	check("na primeira vez, pede o código", Contato.screen != null and Contato.screen.first and not Contato.known())
	await snap("codigo")
	await tap(KEY_ENTER)
	check("Enter sem código não entra na base", main().screen == 0 and Contato.screen != null)
	await type("HARPIA-AAAA-AAAA")
	await tap(KEY_ENTER)
	await until(func() -> bool: return "não existe" in Contato.screen._status.text)
	check("código errado diz por quê", "não existe" in Contato.screen._status.text and not Contato.known(), Contato.screen._status.text)
	await tap(KEY_ESCAPE)
	check("Esc deixa jogar sem código", Contato.screen == null and main().screen == 0)
	Contato.welcome()
	check("e não insiste nesta abertura", Contato.screen == null)
	check("sem código, nada é anotado", Contato.me.fila.is_empty())
	check("o menu tem a linha das mensagens", m.rows().any(func(r: Dictionary) -> bool: return r.text == "Falar com o autor"))
	Contato.show_screen(true)
	await wait(0.2)
	await type(code.to_lower())
	await tap(KEY_ENTER)
	await until(func() -> bool: return Contato.known())
	await wait(0.4)
	check("e diz que deu certo, sem abrir a conversa", Contato.screen != null and not Contato.screen._talk and "Tudo certo" in Contato.screen._status.text)
	check("código certo entra, com o nome", Contato.known() and Contato.me.nome == "Ana Souza")
	await until(func() -> bool: return Contato.screen == null)
	check("e volta à tela inicial", Contato.screen == null and main().screen == 0)
	await snap("menu")


func _talk() -> void:
	Contato.show_screen()
	await wait(0.4)
	await type("WASD e espaço: ação!")
	check("dá para escrever qualquer letra, sem mexer no menu", Contato.screen._text.text == "WASD e espaço: ação!" and main().screen == 0, Contato.screen._text.text)
	await tap(KEY_ENTER, true)
	await until(func() -> bool: return Contato.messages.size() == 1)
	check("a mensagem chega ao servidor", Contato.messages.size() == 1 and Contato.messages[0].texto == "WASD e espaço: ação!" and Contato.me.saida.is_empty(), Contato.messages)
	await reply("Obrigado, Ana! Vou olhar isso hoje. Em que missão foi, e qual era a dificuldade?")
	Contato.fetch()
	await until(func() -> bool: return Contato.messages.size() == 2)
	await wait(0.4)
	check("com a conversa aberta, a resposta já conta como lida", Contato.unread() == 0 and (await ask("/painel/jogador/1"))[2].contains("lida"))
	await snap("conversa")
	await tap(KEY_ESCAPE)
	check("Esc fecha a conversa", Contato.screen == null and main().screen == 0)
	await reply("Já corrigi.")
	Contato.fetch()
	await until(func() -> bool: return Contato.unread() == 1)
	check("o menu avisa da resposta nova", Contato.title() == "Falar com o autor  (1 nova)")
	await snap("nova")


func _mission() -> void:
	main().go("missao")
	await wait(3.0)
	await until(func() -> bool: return main() != null and main().screen == 1)
	await wait(6.0)
	check("a missão está sendo medida", Contato._run.get("quadros", []).size() >= 1, Contato._run)
	check("a mensagem leva o lugar e o momento", World.mission.name in Contato.context() and "missão" in Contato.context() and "0.2" in Contato.context(), Contato.context())
	Game.finish(false, "Toda a equipe foi abatida.")
	await wait(2.0)
	check("o fim da missão fecha a medida", Contato._run.is_empty())
	Contato.flush()
	await until(func() -> bool: return Contato.me.fila.is_empty())
	var page: String = (await ask("/painel/jogador/1"))[2]
	check("o painel mostra a partida e a máquina", "Terminou uma missão" in page and "derrota" in page and OS.get_processor_name().strip_edges() in page and "quadros" not in page.to_lower().get_slice("<h2>Partidas", 1).left(10))


func _offline() -> void:
	OS.kill(pid)
	await wait(0.5)
	Contato.say("Escrevi sem internet")
	await until(func() -> bool: return not Contato._busy)
	check("sem internet, a mensagem fica guardada", Contato.me.saida.size() == 1 and "sem internet" in FileAccess.get_file_as_string(Contato.file))
	Contato.show_screen()
	await wait(0.6)
	await snap("sem_internet")
	Contato.hide_screen()
	_serve()
	await wait(1.5)
	Contato.flush()
	await until(func() -> bool: return Contato.me.saida.is_empty())
	check("quando volta, ela vai", Contato.me.saida.is_empty() and Contato.messages[-1].texto == "Escrevi sem internet")


func _crash() -> void:
	Contato.me.segundos = 90
	Contato.me.onde = "Eco no Rio Negro"
	Contato.save()
	Contato.start(URL) # abre de novo sem ter fechado
	Contato.flush()
	await until(func() -> bool: return Contato.me.fila.is_empty())
	check("abrir depois de travar registra que o jogo fechou sozinho", "fechou sozinho" in (await ask("/painel/jogador/1"))[2])
	await ask_form("/painel/jogador/1/apagar", "certeza=sim")
	Contato.fetch()
	await until(func() -> bool: return not Contato.known())
	check("apagado no painel, o jogo volta a pedir o código", not Contato.known())


# --- ferramentas ---------------------------------------------------------------------------

func _serve() -> void:
	OS.set_environment("DADOS", ProjectSettings.globalize_path(HOME + "servidor"))
	OS.set_environment("PORTA", URL.get_slice(":", 2))
	pid = OS.create_process("python", [ProjectSettings.globalize_path("res://versao/site/servidor/app.py")])


func ask(path: String, data: Variant = null) -> Array:
	return await _http(path, ["Content-Type: application/json"], "" if data == null else JSON.stringify(data))


func ask_form(path: String, body: String) -> Array:
	return await _http(path, ["Content-Type: application/x-www-form-urlencoded", "Origin: " + URL], body)


func reply(text: String) -> void:
	await ask_form("/painel/jogador/1/responder", "texto=" + text.uri_encode())


func _http(path: String, heads: Array, body: String) -> Array:
	var r := HTTPRequest.new()
	r.max_redirects = 0
	add_child(r)
	r.request(URL + path, PackedStringArray(heads), HTTPClient.METHOD_POST if body else HTTPClient.METHOD_GET, body)
	var back: Array = await r.request_completed
	r.queue_free()
	var text := (back[3] as PackedByteArray).get_string_from_utf8()
	var d: Variant = JSON.parse_string(text) if text.begins_with("{") else null
	return [back[1], d, text]


func until(ok: Callable) -> void:
	for i in 100:
		if ok.call():
			return
		await wait(0.1)


func wait(secs: float) -> void:
	await get_tree().create_timer(secs, true, false, true).timeout


func main() -> Node:
	return get_tree().current_scene


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, "" if ok else extra])
	fails += 0 if ok else 1


func tap(code: Key, ctrl := false) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.ctrl_pressed = ctrl
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func type(text: String) -> void:
	for c in text:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.unicode = c.unicode_at(0)
			e.keycode = OS.find_keycode_from_string(c.to_upper()) if c != " " else KEY_SPACE
			e.physical_keycode = e.keycode
			e.pressed = down
			Input.parse_input_event(e)
		await get_tree().process_frame


func snap(what: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/contato_%s.png" % what)


func _clean() -> void:
	_wipe(HOME)


func _wipe(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + f)
	for d in DirAccess.get_directories_at(dir):
		_wipe(dir + d + "/")
	DirAccess.remove_absolute(dir)
