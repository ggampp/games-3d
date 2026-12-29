extends Node
## Fotos de todas as telas de dentro do jogo e quanto cada uma pesa na placa: base, mapa das missões, carta da região,
## arsenal, missão, mapa de campo, fim de missão, campo de tiro. Precisa de janela.
## godot --path . --resolution 1600x900 res://tests/telas.tscn [-- missao|base|campo]   Salva res://shots/tela_*.png

func _ready() -> void:
	if get_tree().current_scene == self: # sobrevive à troca de cena
		var d := Node.new()
		d.set_script(get_script())
		get_tree().root.add_child.call_deferred(d)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	Missions.file = "user://telas_1.cfg"
	Options.file = "user://telas_2.cfg"
	Arsenal.file = "user://telas_3.cfg"
	Themes.use(Themes.FIRST)
	for i in 3:
		Missions.best[Missions.LIST[Missions.of_base("harpia")[i]].id] = 200.0
	Missions.save()
	var args := OS.get_cmdline_user_args()
	Engine.max_fps = 0
	await wait(0.1)
	var script := load("res://scripts/main.gd") as GDScript
	var where: String = args[0] if args else "base"
	script.set("mode", where)
	script.set("mission", Missions.of_base("harpia")[3])
	script.set("skip_title", true)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await wait(2.5)
	RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), true)
	var m: Node = get_tree().current_scene
	while m == null or m.get("hud") == null:
		await wait(0.2)
		m = get_tree().current_scene
	await call("_" + where, m)
	for i in 3:
		DirAccess.remove_absolute("user://telas_%d.cfg" % (i + 1))
	get_tree().quit()


func _base(m: Node) -> void:
	await snap("base")
	m.open_map()
	await wait(1.2)
	await snap("mapa")
	m.pick_mission(Missions.of_base("harpia")[-1])
	await wait(1.0)
	await snap("mapa_bloqueada")
	var worst := -INF
	for i in Missions.LIST.size(): # a ficha de todas as fases cabe acima dos botões
		m.pick_mission(i)
		await get_tree().process_frame
		await get_tree().process_frame
		var over: float = m.hud.sheet_end - (m.hud._level_button(0).position.y - 36.0)
		worst = maxf(worst, over)
		if over > 0.0:
			print("FALHA  a ficha de %s passa %d pontos" % [Missions.LIST[i].name, over])
	print("ficha mais comprida: sobram %d pontos" % -worst)
	m.pick_mission(Missions.of_base("harpia")[-1])
	await wait(1.0)
	m.hud.region = true
	await snap("mapa_regiao")
	m.hud.region = false
	m.screen = m.Screen.PLAY
	m._open_arsenal()
	await wait(1.0)
	await snap("arsenal")
	m.pick = 2
	m.pick_slot = 1
	await wait(0.6)
	await snap("arsenal_2")


func _missao(m: Node) -> void:
	await snap("missao")
	Game.squad[0].hp = 30.0
	Game.squad[2].hp = Game.squad[2].max_hp * 0.6
	Game.player.interact = {"label": "Pegar os documentos", "time": 1.0}
	Game.player.set_physics_process(false)
	Game.player.interact_t = 0.4
	await snap("missao_uso")
	m.open_field_map()
	await snap("campo_mapa")
	m.screen = m.Screen.PLAY
	Game.elapsed = 372.0
	Game.kills = 14
	Game.end_text = "Os dados estão com a equipe, e o helicóptero já saiu da área."
	Missions.gain = 250
	Missions.opened.assign(["Febre do Ouro", "Cerco no Trombetas"])
	for won: bool in [true, false]:
		Game.victory = won
		m.end_left = 3.4
		m.set_process(false)
		m.screen = m.Screen.END
		await snap("fim_" + ("vitoria" if won else "derrota"))
	m.screen = m.Screen.LOADING
	await snap("carregando")


func _campo(_m: Node) -> void:
	await snap("tiro")


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func snap(id: String) -> void:
	await wait(0.4)
	var vp := get_tree().root.get_viewport_rid()
	var g := 0.0
	for i in 30:
		await get_tree().process_frame
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp) / 30.0
	print("%-16s placa %.1f ms" % [id, g])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/tela_%s.png" % id)
