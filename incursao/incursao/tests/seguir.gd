extends Node
## Ninguém fica para trás: os companheiros saem de vários pontos do acampamento, com inimigos chegando em
## ondas, e têm de alcançar quem se controla. Confere também as ordens do Líder e a troca de personagem.
## godot --headless --fixed-fps 60 --path . res://tests/seguir.tscn -- 1 [ordens]

var fails := 0


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	seed(7)
	Missions.file = "user://progresso_seguir.cfg"
	Themes.use(Themes.FIRST)
	Missions.hard = 1
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", int(args[0]) - 1 if args else 0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	await wait(1.0)
	for o in Game.squad:
		o.hp = 1e9
		o.max_hp = 1e9
	for e in Game.enemies.duplicate():
		Game.enemies.erase(e)
		e.queue_free()
	Game.boss = null
	Game.phase = Game.Phase.EXTRACT
	if "ordens" in args:
		await _orders()
	else:
		await _laggards()
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


## O jogador sai do acampamento andando; os outros partem de lugares sorteados.
func _laggards() -> void:
	Game.alarm = true
	var late := []
	var p := Game.player
	for turn in 9:
		var out := (World.EXTRACTION - World.CAMP) * Vector3(1, 0, 1)
		p.global_position = Game.on_nav(World.CAMP + out.normalized() * minf(out.length() * 0.6, 42.0)) + Vector3.UP * 0.1
		Game.camera.snap()
		Game.hunt_t = 0.5 if turn % 3 == 0 else 20.0
		var from := {}
		for o in Game.squad:
			if o != p:
				var a := randf() * TAU
				o.global_position = Game.on_nav(World.CAMP + Vector3(cos(a), 0, sin(a)) * randf_range(2.0, World.CAMP_R)) + Vector3.UP * 0.1
				o.on_control()
				from[o] = o.global_position
		var t := 0.0
		while t < 30.0 and Game.squad.any(func(o: Operative) -> bool: return Game.flat_dist(o.global_position, p.global_position) > 12.0):
			await get_tree().physics_frame
			t += 1.0 / 60.0
		for o: Operative in from:
			var gap := Game.flat_dist(o.global_position, p.global_position)
			if gap > 12.0:
				late.append("%s de %s parou em %s, a %d m; alvo %s, abrigo %s, vai a %s" % [o.id, from[o].snappedf(0.1), o.global_position.snappedf(0.1), gap, o._target != null, o.shield != null and o.shield.has(), o._post.snappedf(0.1)])
				_why(o)
		for e in Game.enemies:
			if not e.dead:
				e.hurt(9999.0, p.global_position)
	check("em 30 s todos alcançam quem se controla", late.is_empty(), "\n   ".join(late))


## No que ele encosta e o que ia fazer.
func _why(o: Operative) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := SphereShape3D.new()
	box.radius = 0.75
	q.shape = box
	q.transform.origin = o.global_position + Vector3.UP * 0.8
	q.collision_mask = Game.L_WORLD | Game.L_BARRIER | Game.L_VEHICLE
	for h in o.get_world_3d().direct_space_state.intersect_shape(q):
		print("   encosta em ", Game.world.breaks.by_body.get(h.collider, {}).get("kind", h.collider.name), " em ", (h.collider as Node3D).global_position.snappedf(0.1))
	print("   pulo: %s pendente %s, anda %.1f, passo %d de %d, próximo %s, trilha %s, pendente %s" % [o.leap.busy(), o.leap.pending, o.get_real_velocity().length(), o._path_i, o._path.size(),
		o._path[o._path_i].snappedf(0.1) if o._path_i < o._path.size() else "-", Operative.trail.is_empty(), o._pending])


func _orders() -> void:
	var team := {}
	for o in Game.squad:
		team[o.id] = o
	var base := Game.on_nav(World.CAMP)
	for o in Game.squad:
		o.global_position = Game.on_nav(base + Vector3(o.get_index() % 3 * 1.5, 0, 0)) + Vector3.UP * 0.1
	Game.switch_to(team.lider)
	var mark := Game.on_nav(base + Vector3(3, 0, 3))
	for id: String in ["batedora", "pesado"]: # como em give_order
		team[id].order = mark
	await wait(4.0)
	await _away("ordem de avançar cumprida e o Líder vai embora", team)
	for o in Game.squad:
		o.global_position = Game.on_nav(base + Vector3(o.get_index() % 3 * 1.5, 0, 0)) + Vector3.UP * 0.1
	for id: String in ["batedora", "pesado"]:
		team[id].order = mark
	Game.switch_to(team.batedora)
	await _away("ordem de avançar, troca de personagem e saída", team)
	Game.switch_to(team.lider)
	for o in Game.squad:
		o.global_position = Game.on_nav(base + Vector3(o.get_index() % 3 * 1.5, 0, 0)) + Vector3.UP * 0.1
	for id: String in ["batedora", "pesado"]:
		team[id].order = mark
	Game.player.toggle_hold()
	check("depois de uma ordem, G chama a equipe", Game.following and team.pesado.order == Vector3.INF and team.pesado.hold_pos == Vector3.INF)
	Game.player.toggle_hold()
	check("G de novo manda segurar posição", not Game.following and team.pesado.hold_pos != Vector3.INF)
	Game.player.toggle_hold()
	team.pesado.info.walk = 0.0 # preso de vez
	team.pesado.info.run = 0.0
	team.pesado.info.sneak = 0.0
	Game.camera.yaw = atan2(World.CAMP.x - World.EXTRACTION.x, World.CAMP.z - World.EXTRACTION.z) # de costas para o acampamento
	await _away("preso no lugar, fora da vista", team)


func _away(what: String, team: Dictionary) -> void:
	var out := (World.EXTRACTION - World.CAMP) * Vector3(1, 0, 1)
	Game.player.global_position = Game.on_nav(World.CAMP + out.normalized() * minf(out.length() * 0.6, 42.0)) + Vector3.UP * 0.1
	await wait(25.0)
	for id: String in team:
		var gap := Game.flat_dist(team[id].global_position, Game.player.global_position)
		check("%s: %s vem junto" % [what, id], gap < (21.0 if what.begins_with("preso") else 12.0), "a %d m" % gap)


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
