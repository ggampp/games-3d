extends Node
## Cada missão de Missions.LIST: fotos, caminhos e o que o objetivo precisa.
## godot --path . res://tests/missoes.tscn [-- 2]   (o número é uma missão só, a partir de 1)
## Salva res://shots/missao_<n>.png.

var fails := 0


func _ready() -> void:
	seed(5)
	var args := OS.get_cmdline_user_args()
	var script: GDScript = load("res://scripts/main.gd")
	for i in Missions.LIST.size():
		if args.size() and int(args[0]) != i + 1:
			continue
		script.set("mode", "missao")
		script.set("mission", i)
		var t0 := Time.get_ticks_msec()
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.auto = true
		add_child(main)
		print("== %d %s, montada em %.1f s" % [i + 1, Missions.LIST[i].name, (Time.get_ticks_msec() - t0) / 1000.0])
		await wait(0.8)
		main.play()
		for e in Game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		await wait(0.4)
		_check()
		if DisplayServer.get_name() != "headless":
			await _photos(i)
		await _goal()
		main.queue_free()
		await wait(0.3)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _check() -> void:
	check("caminho até o acampamento", length(World.START, World.DATA_POS) < 300.0, length(World.START, World.DATA_POS))
	check("caminho até a extração", length(World.DATA_POS, World.EXTRACTION) < 140.0, length(World.DATA_POS, World.EXTRACTION))
	check("treze inimigos, em lugar onde se anda", Game.enemies.size() == 13 and Game.enemies.all(func(e: Enemy) -> bool: return e.route.all(func(p: Vector3) -> bool: return Game.flat_dist(Game.on_nav(p), p) < 2.5)), Game.enemies.filter(func(e: Enemy) -> bool: return not e.route.all(func(p: Vector3) -> bool: return Game.flat_dist(Game.on_nav(p), p) < 2.5)).map(func(e: Enemy) -> Array: return e.route))
	check("a ponte leva de um lado a outro", length(Vector3(World.BRIDGE_X, 0, 18), Vector3(World.BRIDGE_X, 0, 2)) < 18.0, length(Vector3(World.BRIDGE_X, 0, 18), Vector3(World.BRIDGE_X, 0, 2)))
	var tight := Game.vehicles.filter(func(v: Vehicle) -> bool:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = BoxShape3D.new()
		q.shape.size = Vector3(0.9, 0.7, 2.0)
		q.transform = Transform3D(Basis(Vector3.UP, v._yaw), v.global_position + Vector3.UP * 0.75)
		q.collision_mask = Game.L_WORLD | Game.L_BARRIER
		return not v.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() or Game.flat_dist(Game.on_nav(v.global_position), v.global_position) > 1.0)
	check("quatro veículos, em lugar livre e alcançável", Game.vehicles.size() == 4 and tight.is_empty(), tight.map(func(v: Vehicle) -> String: return v.kind))
	var poles := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "arvore" and minf(Game.flat_dist(r.pos, World.START), Game.flat_dist(r.pos, World.EXTRACTION)) < 8.5)
	check("nenhum tronco onde o helicóptero pousa", poles.is_empty(), poles.map(func(r: Dictionary) -> Vector3: return r.pos))
	match Game.goal():
		"combustivel": check("três depósitos ao alcance", Game.depots.size() == 3 and Game.depots.all(func(d: Dictionary) -> bool: return Game.flat_dist(Game.on_nav(d.pos), d.pos) < 2.4), Game.depots.map(func(d: Dictionary) -> float: return Game.flat_dist(Game.on_nav(d.pos), d.pos)))
		"refem": check("o pesquisador está na tenda", Game.world.hostage != null and Game.flat_dist(Game.world.hostage.global_position, World.DATA_POS) < 1.0)
		"chefe": check("há um chefe no acampamento", Game.boss != null and Game.flat_dist(Game.boss.global_position, World.CAMP) < 20.0)


## Cumpre o objetivo à força e vê se a fase muda; no resgate, também o que dá errado.
func _goal() -> void:
	for o in Game.squad:
		o.global_position = World.START + Vector3.UP * 0.1
		o.hold_pos = o.global_position
	Game.phase = Game.Phase.DATA
	match Game.goal():
		"dados": Game.take_data()
		"combustivel":
			for n in 2:
				Game.world._blow(Game.depots[n])
			check("com dois depósitos queimados ainda falta um", Game.depots_left() == 1 and Game.phase == Game.Phase.DATA, Game.objective_text())
			Game.world.breaks.hurt(Game.depots[2].recs[3], 9999.0, Vector3.UP, Game.depots[2].pos) # um tiro em um tambor basta
			await wait(0.4)
			check("nenhum tambor sobra inteiro", Game.depots.all(func(d: Dictionary) -> bool: return d.recs.all(func(r: Dictionary) -> bool: return r.broken)))
		"refem":
			var davi := Game.world.hostage
			check("sem soltar, ele não sai do lugar", not davi.free_ and davi.velocity.length() < 0.1)
			davi.release()
			Game.player.global_position = World.CAMP + Vector3(0, 0.1, 6)
			await wait(3.0)
			check("solto, ele segue o jogador", Game.flat_dist(davi.global_position, Game.player.global_position) < 6.0, Game.flat_dist(davi.global_position, Game.player.global_position))
			Game.player.global_position = World.EXTRACTION + Vector3.UP * 0.1
			await wait(0.5)
			check("sem ele na clareira, o helicóptero não vem", Game.extract_left == Game.EXTRACT_TIME)
		"chefe": Game.boss.hurt(9999.0, Game.player.global_position)
	await wait(0.2)
	check("objetivo cumprido leva à extração", Game.phase == Game.Phase.EXTRACT, Game.objective_text())
	if Game.goal() == "refem":
		Game.world.hostage.hurt(999.0, Vector3.ZERO)
		check("se ele morre, a missão acaba", Game.phase == Game.Phase.ENDED and not Game.victory)


func _photos(i: int) -> void:
	var sheet := Image.create(1600, 900, false, Image.FORMAT_RGB8)
	var spots := [[World.START, 0.0], [Vector3(World.BRIDGE_X, 0, 21), 0.0], [World.warp(0, -27), 0.0], [World.warp(-3, -46), 0.0]]
	for n in 4:
		for k in 3:
			var o := Game.squad[k]
			o.global_position = Relief.on(spots[n][0] + Vector3([-1.6, 0.0, 1.8][k], 0, [1.0, 0.0, 1.6][k]), 0.1)
			o.rotation.y = spots[n][1]
			o.hold_pos = o.global_position
		Game.camera.yaw = spots[n][1]
		Game.camera.pitch = -0.07
		await wait(1.3)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(800, 450, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 800, 450), Vector2i(n % 2 * 800, n / 2 * 450))
	sheet.save_png("res://shots/missao_%d.png" % (i + 1))
	Engine.max_fps = 0
	var t := Time.get_ticks_usec()
	for f in 200:
		await get_tree().process_frame
	print("no acampamento: %.1f ms por quadro" % ((Time.get_ticks_usec() - t) / 200e3))
	Engine.max_fps = 60


func length(a: Vector3, b: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(get_viewport().find_world_3d().navigation_map, Relief.on(a), Relief.on(b), true)
	if path.is_empty() or Game.flat_dist(path[-1], b) > 2.0:
		return INF
	var n := 0.0
	for i in path.size() - 1:
		n += path[i].distance_to(path[i + 1])
	return n


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
