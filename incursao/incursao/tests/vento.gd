extends Node
## Vento e passos no mato. Regras: godot --headless --fixed-fps 60 --audio-driver Dummy --path . res://tests/vento.tscn
## Com janela, salva res://shots/vento_mato.jpg (alguém atravessa o mato: antes, durante e depois),
## vento_onda.jpg (o campo em quatro instantes) e vento_rotor.jpg (debaixo do helicóptero).

var fails := 0
var cam: Camera3D


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(secs: float) -> void:
	for i in int(secs * 60.0):
		await get_tree().physics_frame


func snap(sheet: Image, n: int) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(n % 2 * 960, n / 2 * 540))


## Força do empurrão guardado no mapa em um ponto, agora.
func bent(at: Vector3) -> float:
	var v := Game.world.vento
	var i := (posmod(floori(at.z / Vento.CELL), Vento.N) * Vento.N + posmod(floori(at.x / Vento.CELL), Vento.N)) * 4
	return Vector2(v._map[i], v._map[i + 1]).length() * exp(-1.7 * maxf(0.0, v._now - v._map[i + 2]) / v._map[i + 3])


## Olha de `eye` para `to`, e corta o mato que taparia a vista perto da câmera.
func look(eye: Vector3, to: Vector3, clear := 2.6) -> void:
	var b := Game.world.breaks
	for key: Vector2i in b.plants.keys():
		for p: Dictionary in b.plants[key].duplicate():
			if Game.flat_dist(p.pos, eye) < clear:
				if p.node:
					p.node.queue_free()
				else:
					p.mm.set_instance_transform(p.i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 9.0))
				b.plants[key].erase(p)
	cam.look_at_from_position(eye, to)


func _ready() -> void:
	seed(3)
	Missions.file = "user://progresso_vento.cfg"
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", 0)
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var windowed := DisplayServer.get_name() != "headless"
	# um lugar com bastante mato e chão plano, perto da partida
	var best := Vector3.ZERO
	var most := 0
	for x in range(-40, 41, 4):
		for z in range(40, 90, 4):
			var p := Vector3(x, 0, z)
			var n := 0
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					n += (Game.world.breaks.plants.get(Vector2i(floori(x / 4.0) + dx, floori(z / 4.0) + dz), []) as Array).size()
			if n > most and Relief.normal(x, z).y > 0.985 and Game.covers.all(func(c: Vector3) -> bool: return Vector2(c.x - p.x, c.z - p.z).length() > c.y + 1.6):
				most = n
				best = p
	var me := Game.player
	for o in Game.squad:
		o.process_mode = Node.PROCESS_MODE_DISABLED
		o.global_position = Relief.on(best + Vector3(3.0, 0, 14.0 + o.get_index()))
	cam = Camera3D.new()
	cam.fov = 48
	add_child(cam)
	if windowed:
		cam.make_current()
		main.hud.visible = false
		look(Relief.on(best + Vector3(0, 0, 4.4), 3.1), Relief.on(best, 0.5), 3.0)
	await wait(1.0)
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	if windowed:
		await snap(sheet, 0)
	check("o mato está solto antes de alguém passar", bent(best) < 0.02, bent(best))
	var on_it := 0.0
	var beside := 0.0
	for i in 121: # atravessa a 2,4 m/s
		me.global_position = Relief.on(best + Vector3(-2.4 + i * 0.04, 0, 0))
		me.rotation.y = -PI * 0.5
		me.velocity = Vector3(2.4, 0, 0)
		me.rig.update(1.0 / 60.0, Vector3(0, 0, -2.4), false, false, 0.0, false)
		await get_tree().physics_frame
		on_it = maxf(on_it, bent(best + Vector3(0, 0, 0.3)))
		beside = maxf(beside, bent(best + Vector3(0, 0, 1.6)))
		if windowed and i == 62:
			await snap(sheet, 1)
	check("quem passa empurra o mato", on_it > 0.6, on_it)
	check("a mais de um metro ele não sente", beside < 0.05, beside)
	me.global_position = Relief.on(best + Vector3(8, 0, 12))
	if windowed:
		await snap(sheet, 2)
	await wait(4.0)
	check("depois ele se levanta sozinho", bent(best + Vector3(0, 0, 0.3)) < 0.05, bent(best + Vector3(0, 0, 0.3)))
	if windowed:
		await snap(sheet, 3)
		sheet.save_jpg("res://shots/vento_mato.jpg", 0.92)
		me.global_position = Relief.on(best + Vector3(0, 0, 9.5))
		look(Relief.on(best + Vector3(-1.0, 0, 7.0), 1.5), Relief.on(best + Vector3(0.5, 0, 0), 0.5), 2.2)
		for i in 4: # em cima, a brisa desta fase; embaixo, o vento de um temporal
			Game.world.vento.strength = 0.55 if i < 2 else 1.7
			await wait(1.1)
			await snap(sheet, i)
		sheet.save_jpg("res://shots/vento_onda.jpg", 0.92)
	var v := Game.world.vento
	v.press(best, 1.75, 2.2)
	check("veículo deita mais longe", bent(best + Vector3(1.2, 0, 0)) > 0.3, bent(best + Vector3(1.2, 0, 0)))
	await wait(1.5)
	check("e por mais tempo", bent(best + Vector3(0.7, 0, 0)) > 0.15, bent(best + Vector3(0.7, 0, 0)))
	Game.world.call_heli(1.0)
	await wait(1.3)
	check("o helicóptero sopra o mato", Game.world.vento.air.w > 0.5, Game.world.vento.air)
	if windowed:
		var e := World.EXTRACTION
		me.global_position = Relief.on(e + Vector3(-10, 0, 10))
		look(Relief.on(e + Vector3(-13, 0, 11), 2.6), Relief.on(e + Vector3(-7, 0, 2), 0.6))
		for i in 3:
			await wait(0.15)
			await snap(sheet, i)
		Game.world.vento.set_process(false)
		RenderingServer.global_shader_parameter_set("rotor", Vector4.ZERO)
		await snap(sheet, 3) # o mesmo lugar sem o sopro
		sheet.save_jpg("res://shots/vento_rotor.jpg", 0.92)
	print("RESULTADO: %d falha(s)" % fails)
	DirAccess.remove_absolute(Missions.file)
	get_tree().quit(1 if fails else 0)
