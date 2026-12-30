extends Node
## Quanto pesa cada efeito da placa de vídeo, em 1920x1080 de verdade, na base, no rio e no acampamento.
## godot --path . --rendering-method forward_plus res://tests/placa.tscn -- nome [foto]
## Sem --rendering-method, mede o renderizador do jogo (mobile). foto: guarda res://shots/placa_<nome>_<lugar>_<efeito>.jpg

## `-- nome fase=12` mede só o acampamento dessa fase, com e sem os objetos de campo.gd, da entrada e do meio.

const FRAMES := 60 ## quadros medidos em cada caso, por rodada
const ROUNDS := 3 ## os casos se alternam: o Forward+ compila shaders nos primeiros segundos, e a placa esquenta
var got := {}
var env: Environment
var label := "agora"


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	label = args[0] if args else label
	var one := 0
	for a: String in args.duplicate():
		if a.begins_with("fase="):
			one = int(a.trim_prefix("fase="))
			args.erase(a)
	Missions.file = "user://progresso_placa%d.cfg" % one
	Themes.use(Themes.FIRST)
	Missions.save()
	Engine.max_fps = 0
	get_window().size = Vector2i(1920, 1080)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	print("%s: %s, %s" % [label, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	var script: GDScript = load("res://scripts/main.gd")
	for where: String in ["base", "acampamento"] if one == 0 else ["entrada", "meio"]:
		seed(5)
		script.set("mode", "base" if where == "base" else "missao")
		script.set("mission", maxi(0, one - 1))
		script.set("skip_title", true)
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.auto = where != "base"
		add_child(main)
		main.auto = true
		main.play()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		env = Game.world.env
		if where != "base":
			for e in Game.enemies:
				e.process_mode = Node.PROCESS_MODE_DISABLED
			for k in 3:
				var o := Game.squad[k]
				o.global_position = Relief.on((World.in_camp(Vector2(0, 5)) if where == "meio" else World.in_camp(Vector2(0, 18))) + Vector3([-1.6, 0.0, 1.8][k], 0, [1.0, 0.0, 1.6][k]), 0.1)
				o.rotation.y = 0.0
				o.hold_pos = o.global_position
			Game.camera.yaw = 0.0
			Game.camera.pitch = -0.02
		var cases := {"puro": func() -> void: pass}
		if one > 0:
			var show := func(on: bool) -> void:
				for n in Game.world.get_children():
					if n.scene_file_path.begins_with(Campo.HOME):
						n.visible = on
			cases.puro = show.bind(true)
			cases.sem_objetos = show.bind(false)
		elif plus:
			var fsr := Viewport.SCALING_3D_MODE_FSR
			cases.puro_77 = func() -> void: _scale(0.77, fsr)
			cases.sombra_contato = _contact
			cases.nevoa = _haze
			cases.moderado = func() -> void: _contact(); _haze()
			cases.moderado_77 = func() -> void: _contact(); _haze(); _scale(0.77, fsr)
			cases.moderado_67 = func() -> void: _contact(); _haze(); _scale(0.67, fsr)
			cases.moderado_59 = func() -> void: _contact(); _haze(); _scale(0.59, fsr)
			cases.sdfgi = func() -> void: env.sdfgi_enabled = true
		else:
			cases.puro_77 = func() -> void: _scale(0.77, Viewport.SCALING_3D_MODE_BILINEAR)
		await get_tree().create_timer(3.0).timeout
		for r in ROUNDS + 1: # a primeira só aquece
			for id: String in cases:
				await _case(where, id, cases[id], r)
		for id: String in cases:
			var all: Array = got[id]
			var gpu := all.map(func(x: Array) -> float: return x[0])
			var frame := all.map(func(x: Array) -> float: return x[1])
			print("%-12s %-16s placa %5.1f ms (%.1f a %.1f)   quadro %5.1f ms   %3d FPS" % [where, id, _mid(gpu), gpu.min(), gpu.max(), _mid(frame), 1000.0 / _mid(frame)])
		got.clear()
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	DirAccess.remove_absolute(Missions.file)
	get_tree().quit()


func _mid(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return b[b.size() / 2]


## Sombra de contato em meia resolução.
func _contact() -> void:
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50, 300)
	env.ssao_enabled = true


## Névoa com volume, em grade pequena.
func _haze() -> void:
	RenderingServer.environment_set_volumetric_fog_volume_size(48, 48)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012


func _scale(k: float, how: Viewport.Scaling3DMode) -> void:
	get_viewport().scaling_3d_mode = how
	get_viewport().scaling_3d_scale = k


func _case(where: String, id: String, on: Callable, r: int) -> void:
	on.call()
	for i in 25:
		await get_tree().process_frame
	var gpu := []
	var t := Time.get_ticks_usec()
	for i in FRAMES:
		await get_tree().process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	if r > 0:
		got.get_or_add(id, []).append([_mid(gpu), (Time.get_ticks_usec() - t) / 1000.0 / FRAMES])
	if r == 1 and "foto" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.save_jpg("res://shots/placa_%s_%s_%s.jpg" % [label, where, id], 0.92)
	_scale(1.0, Viewport.SCALING_3D_MODE_BILINEAR)
	env.ssao_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false
