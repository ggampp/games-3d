extends Node
## Luz e tempo de cada fase, em três lugares: fotos sem a tela de jogo e o tempo da placa de vídeo.
## godot --path . res://tests/clima.tscn -- nome [tema=serra] [1 4 8] [foto | partes]
## foto: só as fotos, sem medir (várias podem rodar juntas). partes: quanto pesa cada camada, no acampamento.
## Salva res://shots/clima_<nome>_<tema>_<n>.jpg. Rodar antes e depois de mexer em climas, céu ou shaders.

func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var label: String = args.pop_front() if args else "agora"
	var theme := Themes.FIRST
	var shoot := "foto" in args
	var parts := "partes" in args
	var only: Array[int] = []
	for a: String in args:
		if a.begins_with("tema="):
			theme = a.trim_prefix("tema=")
		elif a.is_valid_int():
			only.append(int(a) - 1)
	Missions.file = "user://progresso_clima_%s.cfg" % theme
	Themes.use(theme)
	Missions.save()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var script: GDScript = load("res://scripts/main.gd")
	for i in Missions.LIST.size():
		if only and i not in only:
			continue
		seed(5)
		script.set("mode", "missao")
		script.set("mission", i)
		script.set("skip_title", true)
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.auto = true
		add_child(main)
		main.play()
		for e in Game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		main.hud.visible = false
		var sheet: Image
		var took := []
		var spots := [World.START, Vector3(World.BRIDGE_X, 0, 21), World.warp(0, -27)]
		for n in 3:
			for k in 3:
				var o := Game.squad[k]
				o.global_position = Relief.on(spots[n] + Vector3([-1.6, 0.0, 1.8][k], 0, [1.0, 0.0, 1.6][k]), 0.1)
				o.rotation.y = 0.0
				o.hold_pos = o.global_position
			Game.camera.yaw = 0.0
			Game.camera.pitch = -0.02
			await get_tree().create_timer(1.6).timeout
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			if sheet == null:
				sheet = Image.create(960 * 3, 540, false, Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(n * 960, 0))
			if not shoot and not (parts and n < 2):
				took.append("%.1f" % await _gpu(120))
		sheet.save_jpg("res://shots/clima_%s_%s_%d.jpg" % [label, theme, i + 1], 0.95)
		print("%s %d %-12s placa, em ms, na partida, no rio e no acampamento: %s" % [theme, i + 1, Missions.LIST[i].clima, ", ".join(took)])
		if parts:
			await _parts()
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	DirAccess.remove_absolute(Missions.file)
	get_tree().quit()


## Mediana do tempo da placa de vídeo.
func _gpu(frames: int) -> float:
	var ms := []
	for f in frames:
		await get_tree().process_frame
		ms.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	ms.sort()
	return ms[ms.size() / 2]


## Tira uma camada de cada vez, sempre comparando com a cena inteira medida logo antes.
func _parts() -> void:
	var w := Game.world
	var dome := w.env.sky.sky_material
	var grade := w.env.adjustment_color_correction
	var plain := ProceduralSkyMaterial.new()
	var cuts := {
		"nuvens": [func() -> void: w.env.sky.sky_material = plain, func() -> void: w.env.sky.sky_material = dome],
		"cor de filme": [func() -> void: w.env.adjustment_color_correction = null, func() -> void: w.env.adjustment_color_correction = grade],
	}
	var haze := Vector3(World.CLIMAS[w.clima].density, World.CLIMAS[w.clima].mist, World.CLIMAS[w.clima].mist_high)
	cuts["névoa"] = [func() -> void: RenderingServer.global_shader_parameter_set("nevoa", Vector3(0, 0, 2)); w.env.fog_enabled = false, func() -> void: RenderingServer.global_shader_parameter_set("nevoa", haze); w.env.fog_enabled = true]
	cuts["luzes"] = [func() -> void: _lamps(false), func() -> void: _lamps(true)]
	for n: Node in get_tree().get_nodes_in_group("ar"): # chuva, neve e respingos
		cuts[n.name] = [n.set.bind("visible", false), n.set.bind("visible", true)]
	for id: String in cuts:
		var gain := []
		for k in 3:
			var full: float = await _gpu(70)
			cuts[id][0].call()
			await _gpu(12)
			gain.append(full - await _gpu(70))
			cuts[id][1].call()
			await _gpu(12)
		gain.sort()
		print("   %s: %.2f ms" % [id, gain[1]])


func _lamps(on: bool) -> void:
	for l: Light3D in Game.world.find_children("*", "OmniLight3D", true, false) + Game.world.find_children("*", "SpotLight3D", true, false):
		l.visible = on
