extends Node
## Os comandos na tela do celular, com dedos simulados: andar, correr, olhar, atirar, mirar, trocar, telas e opções.
## No aparelho: o APK de versao/montar.sh --android-teste já abre nele; as fotos ficam em user://shots.
## `-- menus base`: só essas partes (menus, base, missao, barco, carro, campo).
## godot --path . res://tests/toque.tscn     Sem janela, só as regras; com ela, salva shots/toque_*.png no tamanho dado em --resolution

var fails := 0


func _ready() -> void:
	if get_tree().current_scene == self: # sobrevive à troca de cena
		var d := Node.new()
		d.set_script(get_script())
		get_tree().root.add_child.call_deferred(d)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	Missions.file = "user://progresso_toque.cfg"
	Arsenal.file = "user://arsenal_toque.cfg"
	Options.file = "user://opcoes_toque.cfg"
	Missions.free = true
	Controls.touch = true
	for a: String in ["fire", "aim"]: # como em Controls._init no aparelho
		for e in InputMap.action_get_events(a):
			if e is InputEventMouseButton:
				InputMap.action_erase_event(a, e)
	Options.now = Options.standard()
	await wait(0.1)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await wait(1.5)
	Contato.active = false
	if "mede" in OS.get_cmdline_user_args():
		await _mede()
		get_tree().quit()
		return
	var parts := {"menus": _menus, "base": _base, "missao": _mission, "barco": _boat, "carro": _car, "campo": _range}
	var asked := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return parts.has(a))
	for id: String in parts:
		if asked.is_empty() or id in asked:
			print("PARTE %s, aos %d s" % [id, Time.get_ticks_msec() / 1000])
			if id == "base" and not asked.is_empty() and "menus" not in asked:
				await _go("base")
			await (parts[id] as Callable).call()
	for f in [Missions.file, Arsenal.file, Options.file]:
		DirAccess.remove_absolute(f)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


## `-- leve`: a mata em um quarto da resolução. O simulador da Apple desenha tudo no processador, e cada quadro leva segundos.
## Não nas telas: no OpenGL dele, mudar isso e abrir o arsenal derruba o jogo.
func _process(_delta: float) -> void:
	if "leve" in OS.get_cmdline_user_args():
		get_tree().root.scaling_3d_scale = 0.25


func _menus() -> void:
	var m: PauseMenu = main().menu
	check("o padrão do celular é o leve", Options.now.escala == 3 and Options.now.mata == 2 and Forest.FAR < 30.0, [Options.now.escala, Options.now.mata, Forest.FAR])
	var list := m.rows()
	check("não há botão de sair do jogo", not list.any(func(r: Dictionary) -> bool: return r.text == "Sair do jogo"))
	var boxes := m.boxes(list)
	check("a lista da tela inicial cabe", (boxes[-1] as Rect2).end.y < hud().size.y - 4.0, (boxes[-1] as Rect2).end.y)
	check("e cada linha tem altura de dedo", (boxes[0] as Rect2).size.y >= 50.0, (boxes[0] as Rect2).size.y)
	await snap("inicio")
	await click((boxes[5] as Rect2).get_center())
	check("tocar em Opções abre a página", m.page == "opcoes", m.page)
	await snap("opcoes")
	for g in 3:
		await click(Vector2(PauseMenu.LEFT + 130 + g * 256.0, 128))
		var rows := m.rows()
		check("o grupo %s cabe na tela" % PauseMenu.GROUPS[g], m.group == g and (m.boxes(rows)[-1] as Rect2).end.y < 838.0, [m.group, (m.boxes(rows)[-1] as Rect2).end.y])
	var i := m.rows().find_custom(func(r: Dictionary) -> bool: return r.get("id", "") == "toque")
	await click((m.boxes(m.rows())[i] as Rect2).position + Vector2(700, 25))
	check("a velocidade do toque aumenta à direita do valor", Options.now.toque == 6, Options.now.toque)
	await click((m.boxes(m.rows())[i] as Rect2).position + Vector2(400, 25))
	await click(m.back_box(hud()).get_center())
	check("Voltar fecha", m.page == "titulo", m.page)
	m.enter("comandos")
	await wait(0.2)
	check("o guia abre na folha da tela", m.at == 3)
	await snap("guia")
	await click(m.back_box(hud()).get_center())
	await click((m.boxes(m.rows())[0] as Rect2).get_center())
	check("tocar em Entrar na base entra", main().screen == 1 and main().mode == "base")


func _base() -> void:
	await wait(0.6)
	check("em jogo, o dedo não vira mouse", not Input.emulate_mouse_from_touch)
	var o := Game.player
	var from := o.global_position
	var home := Vector2(260, hud().size.y - 220)
	finger(0, home, true)
	drag(0, home, home + Vector2(0, -90))
	await wait(0.8)
	var walked := Game.flat_dist(o.global_position, from)
	check("o direcional anda", walked > 1.0 and not Input.is_action_pressed("run"), "%.1f m" % walked)
	drag(0, home + Vector2(0, -90), home + Vector2(0, -190))
	await wait(0.2)
	check("empurrado até a seta, corre", Input.is_action_pressed("run"))
	await snap("base")
	finger(0, home, false)
	await wait(0.2)
	check("solto, para", not Input.is_action_pressed("forward") and not Input.is_action_pressed("run"))
	var yaw := Game.camera.yaw
	var right := Vector2(hud().size.x * 0.6, 420)
	finger(1, right, true)
	drag(1, right, right + Vector2(200, 0))
	await wait(0.1)
	finger(1, right, false)
	check("arrastar à direita gira a câmera", yaw - Game.camera.yaw > 0.6, "%.2f rad" % (yaw - Game.camera.yaw))
	check("na base não há botão de tiro", not ids().has("tiro") and ids().has("pausa"), ids())
	await touch(button("pausa"))
	check("o botão de pausa pausa", main().screen == 2)
	var m: PauseMenu = main().menu
	var boxes := m.boxes(m.rows())
	check("a lista da pausa cabe", (boxes[-1] as Rect2).end.y < m.back_box(hud()).position.y, [(boxes[-1] as Rect2).end.y, m.back_box(hud()).position.y])
	await snap("pausa")
	await click(m.back_box(hud()).get_center())
	check("Continuar volta ao jogo", main().screen == 1)
	await touch(button("pausa"))
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.2)
	check("o voltar do Android fecha a pausa", main().screen == 1, main().screen)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.2)
	check("e em jogo, pausa", main().screen == 2, main().screen)
	main().play()
	await wait(0.2)
	main().open_map()
	await wait(0.4)
	await snap("mapa")
	var now: int = main().mission
	await click(spot("right"))
	check("a seta passa para outra missão", main().mission != now, [now, main().mission])
	await click(spot("crouch"))
	check("Carta da região abre", hud().region)
	await click(spot("crouch"))
	await click(spot("pause"))
	check("Voltar fecha o mapa", main().screen == 1)
	main().open_arsenal()
	await wait(0.6)
	await click(hud()._arsenal_tab(2).get_center())
	check("tocar no nome troca o operador do arsenal", main().pick == 2)
	await snap("arsenal")
	await click(spot("confirm"))
	check("Pronto fecha o arsenal", main().screen == 1, main().screen)


func _mission() -> void:
	main().mission = 2
	main().go("missao")
	await wait(2.0)
	while main().screen != 1 or Game.flying:
		await wait(0.2)
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await wait(0.5)
	var o := Game.player
	await clash()
	await snap("missao")
	var ammo := o.ammo
	finger(0, button("tiro"), true)
	var yaw := Game.camera.yaw
	drag(0, button("tiro"), button("tiro") + Vector2(-60, 0))
	await wait(0.5)
	check("o botão de tiro atira", o.ammo < ammo, [ammo, o.ammo])
	check("e o mesmo dedo leva a mira", Game.camera.yaw - yaw > 0.1, Game.camera.yaw - yaw)
	finger(0, button("tiro"), false)
	await wait(0.2)
	check("solto, para de atirar", not Input.is_action_pressed("fire"))
	await touch(button("mira"))
	check("mirar fica preso", Input.is_action_pressed("aim"))
	await snap("mira")
	await touch(button("mira"))
	check("outro toque solta", not Input.is_action_pressed("aim"))
	await touch(button("recarga"))
	check("recarrega", o.reload_left > 0.0)
	await touch(button("agacha"))
	check("agacha", o.crouching)
	await touch(button("agacha"))
	await wait(3.0)
	var slot := o.slot
	await touch(spot("swap"))
	await wait(0.3)
	check("tocar na arma troca", o.slot != slot)
	await touch(spot("char_3"))
	check("tocar no retrato troca de operador", Game.player == Game.squad[2])
	# andar e olhar ao mesmo tempo, com dois dedos
	var from := Game.player.global_position
	yaw = Game.camera.yaw
	var home := Vector2(260, hud().size.y - 220)
	var right := Vector2(hud().size.x * 0.55, 300)
	finger(0, home, true)
	drag(0, home, home + Vector2(0, 90))
	finger(1, right, true)
	for i in 10:
		drag(1, right, right + Vector2(12, 0))
		await wait(0.05)
	check("dois dedos: anda e olha", Game.flat_dist(Game.player.global_position, from) > 0.4 and yaw - Game.camera.yaw > 0.3, [Game.flat_dist(Game.player.global_position, from), yaw - Game.camera.yaw])
	main()._pause()
	await wait(0.2)
	check("a pausa larga os dedos", not Input.is_action_pressed("back") and Input.emulate_mouse_from_touch)
	main().play()
	await wait(0.2)
	await touch(spot("map"))
	check("tocar no minimapa abre a carta", main().screen == 7, main().screen)
	await snap("carta")
	await click(spot("map"))
	check("Fechar volta", main().screen == 1)
	Controls._button(JOY_BUTTON_RIGHT_SHOULDER, true)
	Controls.pad = true
	await wait(0.2)
	check("com um controle na mão, os botões da tela somem", not hud().get_children().any(func(c: Node) -> bool: return c is Toque and c.visible))
	finger(3, right, true)
	await wait(0.1)
	finger(3, right, false)
	check("tocar na tela os traz de volta", Controls.touching())


## Quanto pesa cada quadro de uma fase, com o padrão do celular e com o do computador, e o que cada parte custa. Com janela.
## `-- mede 15`: na fase 15.
func _mede() -> void:
	Engine.max_fps = 0
	var n := int(OS.get_cmdline_user_args()[-1])
	main().mission = n - 1
	main().go("missao")
	await wait(2.5)
	while main().screen != 1 or Game.flying:
		await wait(0.2)
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var root := get_tree().root
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for mobile: bool in [false, true]:
		Controls.touch = mobile
		Options.now = Options.standard()
		Options.now.quadros = 3
		Options.apply()
		await wait(1.0)
		await _weigh("fase %d, %s" % [n, "celular" if mobile else "computador"])
	var world := Game.world
	var sun: DirectionalLight3D = world.find_children("*", "DirectionalLight3D", true, false)[0]
	sun.shadow_enabled = false
	await _weigh("  sem sombra")
	sun.shadow_enabled = true
	var parts := {"sem árvores": world.find_children("*", "Forest", true, false), "sem mato": get_tree().get_nodes_in_group("mato"), "sem capim": get_tree().get_nodes_in_group("gramado"), "sem gente": Game.squad + Game.enemies}
	for id: String in parts:
		for x: Node3D in parts[id]:
			x.visible = false
		await _weigh("  " + id)
		for x: Node3D in parts[id]:
			x.visible = true
	Controls.touch = true
	await snap("peso_%d" % n)


func _weigh(what: String) -> void:
	await wait(0.3)
	var gpu := 0.0
	for i in 40:
		await get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_tree().root.get_viewport_rid())
	var vp := get_tree().root.get_viewport_rid()
	print("  %-24s placa %.1f ms, triângulos %d mil (sombra %d mil), desenhos %d, vídeo %d MB (texturas %d)" % [what, gpu / 40.0,
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])


func _go(where: String, n := 0) -> void:
	main().mission = n
	main().go(where)
	await wait(2.0)
	while main().screen != 1 or Game.flying:
		await wait(0.2)
	Contato.active = false
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await wait(1.0)


func _boat() -> void:
	await _go("missao", 44)
	var b: Boat = Game.world.rio.ours
	Game.switch_to(b.driver() if b.driver() is Operative else Game.squad[1])
	await wait(0.4)
	check("no barco, quem pilota só tem o direcional e a pausa", Game.player.mount == b and Game.player.seat == 0 and ids() == ["pausa"], [Game.player.seat, ids()])
	var home := Vector2(260, hud().size.y - 220)
	var from := b.global_position
	finger(0, home, true)
	drag(0, home, home + Vector2(20, -100))
	await wait(3.0)
	check("o direcional leva o barco", Game.flat_dist(b.global_position, from) > 4.0, "%.1f m" % Game.flat_dist(b.global_position, from))
	await snap("barco_leme")
	finger(0, home, false)
	for i in 3:
		if b.seats.has(Game.squad[i]) and b.role(Game.squad[i].seat) == "arma":
			await touch(spot("char_%d" % (i + 1)))
	await wait(0.6)
	check("tocar no retrato passa para a metralhadora", b.role(Game.player.seat) == "arma", Game.player.seat)
	await clash()
	var heat := b.heat
	finger(0, button("tiro"), true)
	await wait(0.6)
	check("e o botão de tiro a dispara", b.heat > heat, [heat, b.heat])
	await snap("barco_arma")
	finger(0, button("tiro"), false)


func _car() -> void:
	Missions.LIST[2] = Themes.join(Missions.LIST[2], {"rides": ["quadri", "moto", "jipe_militar"]})
	await _go("missao", 2)
	var v: Vehicle = Game.vehicles[0]
	Game.player.global_position = v.global_position + Vector3(1.4, 0.1, 0)
	await wait(0.6)
	check("perto do quadriciclo aparece o aviso de subir", Toque.spots.any(func(s: Array) -> bool: return str(s[1]) == "interact"), Game.player.interact)
	await snap("aviso")
	await clash()
	await touch(spot("interact"))
	await wait(3.2)
	check("tocar nele sobe", Game.player.mount == v)
	var home := Vector2(260, hud().size.y - 220)
	var from := v.global_position
	finger(0, home, true)
	drag(0, home, home + Vector2(0, -100))
	await wait(1.6)
	check("o direcional dirige", Game.flat_dist(v.global_position, from) > 2.0, "%.1f m" % Game.flat_dist(v.global_position, from))
	await snap("veiculo")
	finger(0, home, false)
	await wait(2.5)
	await touch(spot("interact"))
	await wait(1.5)
	check("parado, o aviso desce", Game.player.mount == null or Game.player._off)


func _range() -> void:
	await _go("campo")
	await clash()
	var field := Game.world as ShootingRange
	var was := field.pick
	await touch(spot("order"))
	check("no campo de tiro, Objeto troca o da mesa", field.pick != was, [was, field.pick])
	var gun: String = Game.player.weapon.model
	await touch(spot("range"))
	check("Arma troca a arma", Game.player.weapon.model != gun, [gun, Game.player.weapon.model])
	finger(0, button("tiro"), true)
	await wait(0.4)
	finger(0, button("tiro"), false)
	await snap("campo")
	await touch(spot("arsenal"))
	check("Arsenal abre", main().screen == 4, main().screen)


## Nenhum botão em cima de outro, nem de um aviso.
func clash() -> void:
	await wait(0.2)
	var bad := []
	var all: Array = pad().buttons()
	for i in all.size():
		for j in range(i + 1, all.size()):
			if (all[i].at as Vector2).distance_to(all[j].at) < all[i].r + all[j].r:
				bad.append([all[i].id, all[j].id])
		for s: Array in Toque.spots:
			if (s[0] as Rect2).grow(all[i].r * 0.9).has_point(all[i].at):
				bad.append([all[i].id, s[1]])
		if not Rect2(Vector2.ZERO, hud().size).grow(-all[i].r + 1.0).has_point(all[i].at):
			bad.append([all[i].id, "fora da tela"])
	check("nenhum botão encosta em outro", bad.is_empty(), bad)


# --- dedos --------------------------------------------------------------------------------------

func finger(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _win(at)
	e.pressed = down
	Input.parse_input_event(e)


func drag(i: int, from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _win(to)
	e.relative = _win(to) - _win(from)
	Input.parse_input_event(e)


func touch(at: Vector2) -> void:
	await wait(0.05)
	finger(5, at, true)
	await wait(0.12)
	finger(5, at, false)
	await wait(0.12)


## Nas telas o toque chega como clique do mouse.
func click(at: Vector2) -> void:
	await touch(at)
	await wait(0.1)


## Do espaço da tela do jogo para os pontos da janela.
func _win(at: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * at


func pad() -> Toque:
	return hud().get_children().filter(func(c: Node) -> bool: return c is Toque)[0]


func ids() -> Array:
	return pad().buttons().map(func(b: Dictionary) -> String: return b.id)


func button(id: String) -> Vector2:
	for b: Dictionary in pad().buttons():
		if b.id == id:
			return b.at
	check("existe o botão " + id, false, ids())
	return Vector2.ZERO


func spot(does: String) -> Vector2:
	for s: Array in Toque.spots:
		if s[1] is String and s[1] == does:
			return (s[0] as Rect2).get_center()
	check("existe o toque " + does, false, Toque.spots.map(func(s: Array) -> String: return str(s[1])))
	return Vector2.ZERO


func main() -> Node:
	return get_tree().current_scene


func hud() -> Hud:
	return main().hud


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func snap(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await wait(0.25)
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var to := "user://shots" if OS.has_feature("mobile") else "res://shots" # no aparelho, o jogo não pode ser alterado
	DirAccess.make_dir_recursive_absolute(to)
	im.save_png("%s/toque_%s_%d.png" % [to, id, im.get_width()])


func check(what: String, ok: bool, info: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, info])
	if not ok:
		fails += 1
