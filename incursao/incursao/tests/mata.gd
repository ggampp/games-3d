extends Node
## A mata vista de quem anda: seis lugares do rastro de cada fase, com o tempo da placa de vídeo em cada um.
## godot --path . res://tests/mata.tscn -- 1 4 [partes] [nome=antes]   Salva res://shots/mata_<nome>_<n>.jpg.
## partes: quanto custa cada camada (árvores finas, mato, cipó...), no meio do rastro.

func _ready() -> void:
	var label := "agora"
	var only: Array[int] = []
	var parts := false
	for a: String in OS.get_cmdline_user_args():
		if a.is_valid_int():
			only.append(int(a) - 1)
		elif a.begins_with("nome="):
			label = a.trim_prefix("nome=")
		elif a == "partes":
			parts = true
	Missions.file = "user://progresso_mata_%d.cfg" % (only[0] if only else 0)
	Themes.use(Themes.FIRST)
	Missions.save()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var script: GDScript = load("res://scripts/main.gd")
	for i: int in only if only else [0]:
		seed(5)
		script.set("mode", "missao")
		script.set("mission", i)
		script.set("skip_title", true)
		var t0 := Time.get_ticks_msec()
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.auto = true
		add_child(main)
		main.play()
		t0 = Time.get_ticks_msec() - t0
		for e in Game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		main.hud.visible = false
		var line: Array = World.PATHS[0]
		var views := []
		for k: Array in [[1, 0.35, 0.0], [2, 0.5, 0.5], [3, 0.4, -0.7], [4, 0.6, 0.0], [6, 0.5, 0.4], [7, 0.55, 0.0]]:
			var a: Vector2 = line[k[0]]
			var b: Vector2 = line[k[0] + 1]
			var p := a.lerp(b, k[1])
			views.append([Vector3(p.x, 0, p.y), atan2(-(b - a).x, -(b - a).y) + float(k[2])])
		views[3] = [Vector3(World.BRIDGE_X - 5.0, 0, 16.6), PI * 0.5 - 0.55] # a beira do rio
		var sheet := Image.create(960 * 3, 540 * 2, false, Image.FORMAT_RGB8)
		var took := []
		var work := []
		for n in views.size():
			await _go(views[n], 1.3)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(n % 3 * 960, n / 3 * 540))
			var cpu := 0.0
			took.append("%.1f" % await _gpu(60))
			for f in 30:
				await get_tree().process_frame
				cpu += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 / 30.0
			work.append("%.1f" % cpu)
		sheet.save_jpg("res://shots/mata_%s_%d.jpg" % [label, i + 1], 0.93)
		print("%d %s: carga %.1f s, placa em ms: %s; processador: %s" % [i + 1, Missions.LIST[i].name, t0 / 1000.0, ", ".join(took), ", ".join(work)])
		if parts:
			for v: int in [1, 4]:
				await _go(views[v], 1.0)
				await _parts()
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	DirAccess.remove_absolute(Missions.file)
	get_tree().quit()


func _go(view: Array, secs: float) -> void:
	for k in 3:
		var o := Game.squad[k]
		o.global_position = Relief.on(view[0] + Basis(Vector3.UP, view[1]) * Vector3([-2.4, 0.0, 2.6][k], 0, [3.4, 0.0, 4.2][k]), 0.1)
		o.rotation.y = view[1]
		o.hold_pos = o.global_position
	Game.camera.yaw = view[1]
	Game.camera.pitch = 0.02
	await get_tree().create_timer(secs).timeout


func _gpu(frames: int) -> float:
	var ms := []
	for f in frames:
		await get_tree().process_frame
		ms.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	ms.sort()
	return ms[ms.size() / 2]


## Esconde uma camada de cada vez.
func _parts() -> void:
	var w := Game.world
	var groups := {}
	for n: MultiMeshInstance3D in w.find_children("*", "MultiMeshInstance3D", true, false):
		var id := "outros"
		if n.get_parent() == w.forest:
			for kind: String in w.forest.kinds:
				for level: String in ["near_bark", "near_leaf", "mid_bark", "mid_leaf", "far", "shadow_bark", "shadow_leaf"]:
					if w.forest.kinds[kind].get(level) == n.multimesh:
						id = "sombra das árvores" if "shadow" in level else ("árvores finas" if World.TREES[kind].has("pole") else "árvores grandes") + (" longe" if level == "far" else "")
		elif n.get_parent() == w.grass:
			id = "capim"
		elif n.has_meta("mato"):
			id = n.get_meta("mato")
		if not groups.has(id):
			groups[id] = []
		groups[id].append(n)
	var full: float = await _gpu(60)
	var out := ["tudo %.1f" % full]
	for id: String in groups:
		for n: Node3D in groups[id]:
			n.visible = false
		await _gpu(8)
		out.append("%s %.1f" % [id, full - await _gpu(45)])
		for n: Node3D in groups[id]:
			n.visible = true
		await _gpu(8)
	print("   ms de cada parte: " + ", ".join(out))
