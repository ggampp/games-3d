extends Node
## As plantas das bases: nada em cima de nada, tudo dentro da cerca, e do lugar em que se começa chega-se a todos os
## postos a pé. Com janela, fotografa cada uma de cima e do chão: res://shots/planta_<base>.jpg e bases_novas.jpg.
## godot --path . res://tests/plantas.tscn [-- arara curio]
## Com `gente`, em cada base a equipe é chamada e embarca, e depois volta de uma missão, desce e vai descansar.

var fails := 0


func _ready() -> void:
	Missions.free = true
	Missions.file = "user://progresso_plantas_%s.cfg" % "_".join(OS.get_cmdline_user_args())
	Arsenal.file = "user://arsenal_plantas.cfg"
	Options.file = "user://opcoes_plantas.cfg"
	Themes.use(Themes.FIRST)
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("skip_title", true)
	script.set("mode", "base")
	var only := Array(OS.get_cmdline_user_args())
	var living := "gente" in only
	only.erase("gente")
	for b: Dictionary in Themes.now.bases:
		if only and b.id not in only:
			continue
		Themes.move_to(b.id)
		Missions.save()
		if living:
			await _live(b)
			continue
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.auto = false
		add_child(main)
		main.auto = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for i in 12:
			await get_tree().physics_frame
		await _look(b)
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	DirAccess.remove_absolute(Missions.file)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _look(b: Dictionary) -> void:
	var w := Game.world as Base
	print("%s, %d x %d m, %s, %d coisas" % [b.name, w.layout.half[0] * 2, w.layout.half[1] * 2, w.layout.fence, w.prints.size()])
	var bad := []
	for i in w.prints.size():
		var a: Array = w.prints[i]
		for c in _corners(a):
			if w.path_dist(c) > -0.9:
				bad.append("%s fora da cerca em %s" % [a[0], c.snappedf(0.1)])
				break
		for j in range(i + 1, w.prints.size()):
			var d: Array = w.prints[j]
			if "toldo" in [a[0], d[0]] or a[0] == "helicóptero" and d[0] == "rotor" or not _touch(a, d): # debaixo do toldo se guarda veículo
				continue
			bad.append("%s em cima de %s, em %s" % [a[0], d[0], (d[1] as Vector2).snappedf(0.1)])
	check("cada coisa no seu lugar", bad.is_empty(), "\n        " + "\n        ".join(bad))
	var map := get_viewport().find_world_3d().navigation_map
	for i in 300: # a malha entra no mapa alguns passos depois
		if NavigationServer3D.map_get_iteration_id(map) > 0 and Game.flat_dist(NavigationServer3D.map_get_closest_point(map, w.start), w.start) < 1.0:
			break
		await get_tree().physics_frame
	var from := NavigationServer3D.map_get_closest_point(map, w.start)
	var far := []
	var goals := {"mesa": Base.TABLE_XF * Vector3(0, 0, 2.2), "armas": Base.ARMORY_XF * Vector3(1.6, 0, 0), "campo de tiro": Base._frame(w.layout.range) * Vector3(0, 0, 1.0), "porta do helicóptero": w.heli.door(),
		"fogueira": w._rests(0)[0].way[1], "mesa do refeitório": w._rests(1)[0].way[1], "porta do alojamento": Base._frame(w.layout.bunk.slice(1)) * Vector3(0, 0, (Base.OPEN[w.layout.bunk[0]][0] as Vector2).y * 0.5 + 0.9), "enfermaria": Base._frame(w.layout.ward).origin}
	for n in w.get_children():
		if n is Guard and (n as Guard).bench == 0.0:
			for k in (n as Guard).route.size():
				goals["%s %d da ronda em %s" % [n.title if n.title else "soldado", k + 1, (n as Guard).route[0].snappedf(0.1)]] = (n as Guard).route[k]
	for id: String in goals:
		var to: Vector3 = goals[id]
		var way := NavigationServer3D.map_get_path(map, from, to, true)
		var gap := Game.flat_dist(way[-1], to) if way else 99.0
		if gap > 1.1:
			far.append("%s, a %.1f m" % [id, gap])
	check("chega-se a tudo a pé", far.is_empty(), "\n        " + "\n        ".join(far))
	if DisplayServer.get_name() == "headless":
		return
	await get_tree().create_timer(0.8).timeout
	(w.main.hud as CanvasItem).visible = false
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	cam.far = 400.0
	add_child(cam)
	var span := maxf(w.layout.half[0], w.layout.half[1]) + 5.0
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = span * 2.0
	cam.position = Vector3(0, 120, 0)
	cam.rotation = Vector3(-PI / 2, 0, 0)
	cam.make_current()
	w.env.fog_enabled = false
	await _put(sheet, Vector2i(0, 0), Vector2i(1080, 1080))
	w.env.fog_enabled = true
	Game.camera.cam.make_current()
	Game.camera.snap()
	await get_tree().create_timer(0.3).timeout
	await _put(sheet, Vector2i(1080, 0), Vector2i(840, 472))
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 62.0
	var gate: Array = w.layout.gates[0]
	cam.look_at_from_position(Vector3(gate[0] + w.layout.half[0] * 0.55, 13.0, gate[1] - 1.0), Vector3(-2.0, 0.0, -4.0))
	cam.make_current()
	await _put(sheet, Vector2i(1080, 540), Vector2i(840, 472))
	sheet.save_jpg("res://shots/planta_%s.jpg" % b.id, 0.9)
	Game.camera.cam.make_current()
	Engine.max_fps = 0
	var t := Time.get_ticks_usec()
	for i in 60:
		await get_tree().process_frame
	print("       da partida: %.1f ms por quadro" % ((Time.get_ticks_usec() - t) / 60e3))
	cam.queue_free()


func _open() -> Node:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = false
	add_child(main)
	main.auto = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in 12:
		await get_tree().physics_frame
	return main


func _live(b: Dictionary) -> void:
	var main: Node = await _open()
	(Game.world as Base).call_up()
	var t := 0.0
	while t < 30.0 and Game.squad.filter(func(o: Operative) -> bool: return o.aboard()).size() < 2:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	check("%s: os companheiros embarcam (%.1f s)" % [b.name, t], t < 26.0, str(Game.squad.map(func(o: Operative) -> Vector3: return o.global_position.snappedf(0.1))))
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	Base.returning = true
	main = await _open()
	t = 0.0
	var worst := -99.0
	while t < 75.0 and not (Game.squad[0].seated and Game.squad[2].seated):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		for o in Game.squad:
			if o.mount == null:
				worst = maxf(worst, (Game.world as Base).path_dist(Vector2(o.global_position.x, o.global_position.z)))
	check("   na volta, os dois descem e se sentam (%.1f s)" % t, t < 74.0, str(Game.squad.map(func(o: Operative) -> Vector3: return o.global_position.snappedf(0.1))))
	check("   o líder fica livre no pátio", not Game.flying and Game.player.id == "lider" and Game.player.mount == null and worst < 0.0, str([Game.flying, worst]))
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _put(sheet: Image, at: Vector2i, size: Vector2i) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var k := maxf(float(size.x) / im.get_width(), float(size.y) / im.get_height())
	im.resize(ceili(im.get_width() * k), ceili(im.get_height() * k), Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im, Rect2i((im.get_width() - size.x) / 2, (im.get_height() - size.y) / 2, size.x, size.y), at)


func _corners(a: Array) -> Array:
	var out := []
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append((a[1] as Vector2) + (s * (a[2] as Vector2)).rotated(-float(a[3])))
	return out


## Dois retângulos girados se tocam? Procura um eixo que os separe.
func _touch(a: Array, b: Array) -> bool:
	var p := _corners(a)
	var q := _corners(b)
	for yaw: float in [a[3], a[3] + PI / 2, b[3], b[3] + PI / 2]:
		var axis := Vector2.RIGHT.rotated(-yaw)
		var pa := p.map(func(v: Vector2) -> float: return v.dot(axis))
		var qa := q.map(func(v: Vector2) -> float: return v.dot(axis))
		if pa.max() < qa.min() + 0.02 or qa.max() < pa.min() + 0.02:
			return false
	return true


func check(what: String, ok: bool, more: String = "") -> void:
	print("%s  %s%s" % ["ok   " if ok else "FALHA", what, "" if ok else more])
	fails += 0 if ok else 1
