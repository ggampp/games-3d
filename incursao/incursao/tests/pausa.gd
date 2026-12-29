extends Node
## A pausa com teclado e mouse de verdade: subtelas, opções, vagas, nova campanha e perguntas.
## Não toca nos arquivos de quem joga. Fotos em res://shots/pausa_*.png
## godot --path . res://tests/pausa.tscn [-- telas | campanha]   Sem nome, as duas partes; cada uma pode rodar à parte.

var HOME := "user://teste_pausa_%s/" % "_".join(OS.get_cmdline_user_args())
var fails := 0


func _ready() -> void:
	if get_tree().current_scene == self: # sobrevive à troca de cena
		var d := Node.new()
		d.set_script(get_script())
		get_tree().root.add_child.call_deferred(d)
		return
	DirAccess.make_dir_recursive_absolute(HOME)
	_clean()
	Missions.file = HOME + "progresso.cfg"
	Arsenal.file = HOME + "arsenal.cfg"
	Options.file = HOME + "opcoes.cfg"
	Campaign.folder = HOME
	# uma campanha com três fases cumpridas
	Themes.use(Themes.FIRST)
	for i in 3:
		Missions.best[Missions.LIST[Missions.of_base("harpia")[i]].id] = 200.0
		Missions.peak[Missions.LIST[Missions.of_base("harpia")[i]].id] = 1
	Missions.hard = 2
	Missions.save()
	process_mode = Node.PROCESS_MODE_ALWAYS
	await wait(0.1)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await wait(1.5)
	if "campanha" not in OS.get_cmdline_user_args():
		await _title()
	await tap(KEY_ENTER)
	check("Enter entra na base", main().screen == 1 and main().mode == "base")
	check("na base a arma pende e as mãos estão livres", Game.player.rig._sling == 1.0 and Game.squad.all(func(o: Operative) -> bool: return o.rig.sling))
	var args := OS.get_cmdline_user_args()
	if "campanha" not in args:
		await _screens()
	if "telas" not in args:
		await _campaign()
	print("RESULTADO: %d falha(s)" % fails)
	_clean()
	DirAccess.remove_absolute(HOME)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit(1 if fails else 0)


## A tela inicial: a mesma lista do menu sobre a capa, com os atalhos.
func _title() -> void:
	var m: PauseMenu = main().menu
	check("abre na tela inicial, na primeira linha", main().screen == 0 and m.page == "titulo" and m.at == 0 and get_tree().paused)
	check("a logo do tema aparece", main().hud.logo != null)
	var missing := ""
	for f: Font in [preload("res://fontes/incursao.ttf"), MenuSkin.TEXT]:
		for c: String in "ABCDEFGHIJKLMNOPQRSTUVWXYZÁÂÃÀÉÊÍÓÔÕÚÇabcdefghijklmnopqrstuvwxyzáâãàéêíóôõúç0123456789.,:;?!%()/+-":
			if not f.has_char(c.unicode_at(0)):
				missing += c
	check("as letras do menu têm todos os acentos", missing == "", missing)
	await snap("capa")
	await tap(KEY_ESCAPE)
	check("Esc na tela inicial não faz nada", main().screen == 0 and m.page == "titulo" and get_tree().paused)
	await tap(KEY_F1)
	check("F1 abre o guia", m.page == "comandos" and m.at == 0)
	await tap(KEY_F1)
	check("F1 fecha o guia", m.page == "titulo")
	for id: String in ["Nova campanha", "Carregar jogo", "Opções"]:
		await choose(id)
		check("abre " + id, m.page != "titulo" and main().screen == 0)
		if id == "Carregar jogo":
			await snap("capa_carregar")
		await tap(KEY_ESCAPE)
		check("Esc volta de " + id, m.page == "titulo" and m.rows()[m.at].text == id)
	click(m.boxes(m.rows())[3])
	await wait(0.15)
	check("clique abre o arsenal", main().screen == 4)
	await tap(KEY_ESCAPE)
	check("e volta à tela inicial", main().screen == 0 and m.page == "titulo")
	await choose("Sair do jogo")
	check("sair pergunta antes", not m.ask.is_empty())
	await snap("capa_sair")
	await tap(KEY_ESCAPE)
	await go_to("Entrar na base")


func _screens() -> void:
	await pause()
	await snap("inicio")
	var m: PauseMenu = main().menu
	var last: Rect2 = m.boxes(m.rows())[-1]
	check("a lista cabe acima do rodapé", last.end.y < m.back_box(main().hud).position.y, [last.end.y, m.back_box(main().hud).position.y])
	check("a pausa abre na lista principal", m.page == "inicio" and m.at == 0 and get_tree().paused)
	# comandos
	await choose("Comandos")
	check("abre os comandos", m.page == "comandos")
	await snap("comandos")
	await tap(KEY_D)
	check("D passa a folha do guia", m.at == 1)
	await snap("comandos_2")
	click(m.next_box(main().hud))
	await wait(0.15)
	check("clique passa à folha do controle", m.at == 2)
	await tap(KEY_D)
	check("e D volta à primeira", m.at == 0)
	await tap(KEY_ESCAPE)
	check("Esc volta à lista, na mesma linha", m.page == "inicio" and m.rows()[m.at].text == "Comandos" and get_tree().paused)
	# opções
	await choose("Opções")
	await go_to("Resolução interna")
	await tap(KEY_D)
	await tap(KEY_D)
	check("D baixa a resolução interna", Options.now.escala == 2 and is_equal_approx(get_tree().root.scaling_3d_scale, 0.77), get_tree().root.scaling_3d_scale)
	await snap("opcoes")
	await go_to("Volume geral")
	for i in 5:
		await tap(KEY_A)
	check("A baixa o volume", Options.now.geral == 5 and absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) < 0.1)
	await go_to("Mata e chuva")
	for i in 11:
		await tap(KEY_A)
	check("zero cala só o fundo", Options.now.ambiente == 0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambiente")) and not AudioServer.is_bus_mute(0))
	await go_to("Velocidade do mouse")
	for i in 6:
		await tap(KEY_D)
	await go_to("Gramado")
	await tap(KEY_D)
	check("o gramado muda na hora", Grass.level == 1)
	Options.now = Options.standard()
	Options.restore()
	check("as opções ficam guardadas", Options.now.escala == 2 and Options.now.geral == 5 and Options.now.mouse == 10 and Options.now.grama == 1, Options.now)
	check("mouse mais rápido gira mais", is_equal_approx(Options.turn().x, 2.0))
	await go_to("Voltar ao padrão")
	await tap(KEY_ENTER)
	check("volta ao padrão", Options.now == Options.standard() and is_equal_approx(get_tree().root.scaling_3d_scale, 1.0))
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	check("Esc volta ao jogo", main().screen == 1)
	await tap(KEY_F1)
	check("F1 no jogo pausa e abre o guia", main().screen == 2 and main().menu.page == "comandos" and get_tree().paused)
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	check("dois Esc voltam ao jogo", main().screen == 1 and not get_tree().paused)


func _campaign() -> void:
	await pause()
	var m: PauseMenu = main().menu
	await choose("Salvar jogo")
	await tap(KEY_S)
	await tap(KEY_ENTER)
	check("vaga vazia salva direto", m.ask.is_empty() and Campaign.summary(2).get("done", -1) == 3 and Campaign.summary(2).level == 2, Campaign.summary(2))
	await snap("salvar")
	await tap(KEY_ENTER)
	check("vaga cheia pergunta antes", not m.ask.is_empty() and not m.ask.sure)
	await snap("pergunta")
	await tap(KEY_ENTER)
	check("o botão aceso é Cancelar", m.ask.is_empty() and m.page == "salvar")
	await tap(KEY_ESCAPE)
	# bases
	await choose("Trocar de base")
	check("abre na base atual", Themes.now.bases[m.at] == Themes.post)
	await tap(KEY_S)
	await snap("bases")
	await tap(KEY_ENTER)
	await wait(0.3)
	await loaded("base")
	check("troca de base", Themes.post.id == "arara" and main().mode == "base" and main().screen == 1 and not get_tree().paused, Themes.post.id)
	# nova campanha
	await pause()
	m = main().menu
	await choose("Nova campanha")
	check("abre no nível em uso", m.at == 2)
	await tap(KEY_W)
	await snap("nova")
	await tap(KEY_ENTER)
	await tap(KEY_D)
	await tap(KEY_ENTER)
	await wait(0.3)
	await loaded("base")
	check("campanha do zero", Missions.best.is_empty() and Missions.experience() == 0 and Missions.hard == 1 and Themes.post.id == "harpia" and main().screen in [1, 2], [Missions.best, Missions.hard, Themes.post.id, main().screen]) # 2: outra janela tomou o foco
	check("a anterior ficou na cópia automática", Campaign.summary(0).get("done", -1) == 3)
	# carregar, com o mouse
	await pause()
	m = main().menu
	await choose("Carregar jogo")
	await tap(KEY_S)
	await snap("carregar")
	click(m.boxes(m.rows())[0])
	await until(func() -> bool: return m.said != "")
	check("vaga vazia só avisa", m.ask.is_empty() and m.said != "" and m.page == "carregar", [m.page, m.at, m.said, m.ask, main().screen])
	click(m.boxes(m.rows())[1])
	await until(func() -> bool: return not m.ask.is_empty())
	check("clique pergunta antes de carregar", not m.ask.is_empty())
	click(m.ask_box(main().hud, 1))
	await wait(0.3)
	await loaded("base")
	check("carrega a vaga 2", Missions.best.size() == 3 and Missions.hard == 2 and Themes.post.id == "harpia" and main().screen == 1, [Missions.best.size(), Missions.hard])
	check("o progresso em uso também mudou no arquivo", FileAccess.get_file_as_string(Missions.file).contains("tempos"))
	# arma escolhida na base vai para a missão
	main().choose(1, 1)
	var gun: String = Game.squad[1].guns[0].model
	main().mission = Missions.of_base("harpia")[0]
	main().go("missao")
	await wait(0.3)
	await loaded("missao")
	check("a arma escolhida na base vai para a missão", Game.squad[1].guns[0].model == gun, [gun, Game.squad[1].guns[0].model])
	check("na missão a arma vai na mão", Game.squad.all(func(o: Operative) -> bool: return not o.rig.sling and o.rig._sling == 0.0))
	await pause()
	m = main().menu
	await snap("missao")
	check("na missão não se troca de base", m.rows().all(func(r: Dictionary) -> bool: return r.text != "Trocar de base"))
	await tap(KEY_T)
	check("T pergunta antes de abandonar", not m.ask.is_empty() and main().mode == "missao")
	await tap(KEY_ESCAPE)
	check("Esc fecha só a pergunta", m.ask.is_empty() and get_tree().paused)
	await tap(KEY_ESCAPE)
	check("Esc continua a missão", main().screen == 1 and not get_tree().paused)
	await pause()
	m = main().menu
	await choose("Tela inicial")
	await tap(KEY_D)
	await tap(KEY_ENTER)
	await wait(0.3)
	await loaded("base")
	check("volta à tela inicial", main().screen == 0 and main().mode == "base" and main().menu.page == "titulo")


func _clean() -> void:
	for f in DirAccess.get_files_at(HOME):
		DirAccess.remove_absolute(HOME + f)


func main() -> Node:
	return get_tree().current_scene


func pause() -> void:
	if main().screen != 2:
		await tap(KEY_ESCAPE)


## Desce até a linha pelo nome e aperta Enter.
func choose(text: String) -> void:
	await go_to(text)
	await tap(KEY_ENTER)


func go_to(text: String) -> void:
	var m: PauseMenu = main().menu
	for i in 24:
		if m.rows()[m.at].text == text:
			return
		await tap(KEY_S)
	check("achar a linha " + text, false)


func check(what: String, ok: bool, more: Variant = "") -> void:
	print("%s  %s%s" % ["ok   " if ok else "FALHA", what, "" if ok else "  " + str(more)])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Espera a condição, até seis segundos: com o computador ocupado, o tempo fixo não basta.
func until(ok: Callable) -> void:
	for i in 240:
		if ok.call():
			return
		await get_tree().create_timer(0.025).timeout


## A cena nova já montada, no modo pedido.
func loaded(mode: String) -> void:
	await until(func() -> bool: return main() != null and main().get("hud") != null and main().mode == mode and main().screen != 6)
	await wait(0.5)


func tap(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
	await wait(0.06)


func click(box: Rect2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = main().get_viewport().get_screen_transform() * main().hud.get_global_transform_with_canvas() * box.get_center()
		Input.parse_input_event(e)


func snap(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/pausa_%s.png" % id)
