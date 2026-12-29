extends Node
## Mata alagada, fumaça, friagem e contêiner: confere a cheia (rastro seco, mata debaixo d'água, caminhos) e fotografa.
## godot --path . res://tests/alagada.tscn -- 15       a fase (com `dia`, sob o sol); sem janela, só as regras. Salva shots/alagada_<n>_*.jpg

var fails := 0
var n := 14


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			n = int(a) - 1
	Missions.file = "user://progresso_alagada_%d.cfg" % n
	Themes.use(Themes.FIRST)
	if "dia" in OS.get_cmdline_user_args(): # a mesma fase com sol, para ver melhor a água
		Missions.LIST[n] = Missions.LIST[n].merged({"clima": "sol"}, true)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", n)
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await wait(1.0)
	main.hud.visible = false
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	if Relief.flood > 0.0:
		await _flood()
	else:
		check("fora da cheia o rio está no nível de sempre", Relief.WATER == Relief.LOW and get_tree().get_nodes_in_group("cheia").is_empty())
	await _photos()
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _flood() -> void:
	var under := 0
	var all := 0
	var deepest := 0.0
	for x in range(-50, 51, 2):
		for z in range(-90, 91, 2):
			if absf(z - 10.0) < 8.0:
				continue
			all += 1
			var deep := Relief.WATER - Relief.at(x, z)
			under += 1 if deep > 0.05 else 0
			deepest = maxf(deepest, deep)
	check("boa parte da mata está debaixo d'água", under > all * 0.25 and under < all * 0.8, "%d%%, até %.2f m" % [100.0 * under / all, deepest])
	check("a água fora do rio não passa do joelho", deepest < 0.62)
	var wet_trail := 0
	for line: Array in World.PATHS:
		for i in line.size() - 1:
			for k in 10:
				var p: Vector2 = (line[i] as Vector2).lerp(line[i + 1], k / 10.0)
				if absf(p.y - 10.0) > 6.5 and Relief.at(p.x, p.y) < Relief.WATER + 0.05:
					wet_trail += 1
	check("o rastro fica seco", wet_trail == 0, wet_trail)
	for a: Array in [["partida", World.START, 8.0], ["acampamento", World.CAMP, World.CAMP_R - 2.0], ["extração", World.EXTRACTION, World.EXTRACTION_R]]:
		var low := INF
		for i in 24:
			for r: float in [0.3, 0.7, 1.0]:
				var q: Vector3 = a[1] + Vector3(cos(i * TAU / 24.0), 0, sin(i * TAU / 24.0)) * a[2] * r
				low = minf(low, Relief.at(q.x, q.z))
		check("%s em terra seca" % a[0], low > Relief.WATER, "%.2f" % low)
	var map := get_viewport().find_world_3d().navigation_map
	for goal: Vector3 in [World.CAMP, World.EXTRACTION]:
		var way := NavigationServer3D.map_get_path(map, Game.on_nav(World.START), Game.on_nav(goal), true, 3)
		check("dá para chegar", way.size() > 1 and Game.flat_dist(way[-1], goal) < 4.0, way.size())
	# andando dentro dela
	var o := Game.player
	var at := _pool()
	o.global_position = Relief.on(at, 0.1)
	await wait(0.5)
	check("quem entra na água se molha", o.wade > 0.08 and o._soak > 0.1, "%.2f m" % o.wade)
	o.crouching = true
	await wait(0.2)
	check("e ainda pode se agachar", o.wade > 0.45 or o.crouching)
	o.crouching = false
	Game.world.drop_ammo(at)
	check("a munição boia", Game.ammo_drops[-1].position.y > Relief.WATER - 0.1)
	check("a água tem malha só onde precisa", get_tree().get_nodes_in_group("cheia").size() in range(10, 110), get_tree().get_nodes_in_group("cheia").size())


## Um lugar alagado perto do rastro, do lado de cá do rio.
func _pool() -> Vector3:
	var best := Vector3.ZERO
	var top := -1.0
	for x in range(-45, 46, 2):
		for z in range(24, 86, 2):
			var around := 0.0
			for d: Vector2 in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -8), Vector2(0, -14)]:
				around += clampf(Relief.WATER - Relief.at(x + d.x, z + d.y), -0.1, 0.25)
			if around > top:
				top = around
				best = Vector3(x, 0, z)
	return best


func _photos() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var spots := {"partida": [World.START, 0.0], "acampamento": [World.CAMP + Vector3(0, 0, 15), 0.0]}
	if Relief.flood > 0.0:
		spots["alagado"] = [_pool(), 0.0]
	if Game.depots:
		var d: Vector3 = Game.depots[0].pos
		spots["diesel"] = [d + Vector3(-1.0, 0, 3.6), -0.25]
	for id: String in spots:
		for k in 3:
			var o := Game.squad[k]
			o.global_position = Relief.on(spots[id][0] + Vector3([-1.6, 0.0, 1.8][k], 0, [1.0, 0.0, 1.6][k]), 0.1)
			o.rotation.y = 0.0
			o.hold_pos = o.global_position
		Game.camera.yaw = spots[id][1]
		Game.camera.pitch = -0.28 if id == "alagado" else -0.10
		await wait(1.8)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://shots/alagada_%d_%s.jpg" % [n + 1, id], 0.88)


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
