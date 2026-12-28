extends Node
## Motos, quadriciclos, jipe e helicóptero. Regras: godot --headless --fixed-fps 60 --path . res://tests/veiculos.tscn -- guiar|jipe|voo|cerco|resgate|patio|descanso|assentos|comprido 2|trilha 2|comboio 1
## Fotos: godot --path . res://tests/veiculos.tscn -- fotos   Salva res://shots/veiculos.png e voo.png.

var fails := 0
var main: Node
var lend := true ## põe os três veículos da equipe na chegada, que as fases próximas não têm


func _ready() -> void:
	seed(3)
	Missions.file = "user://progresso_teste.cfg"
	Arsenal.file = "user://arsenal_teste.cfg"
	var part: String = (OS.get_cmdline_user_args() + PackedStringArray(["guiar"]))[0]
	for a: String in OS.get_cmdline_user_args(): # "comprido 4"
		if a.begins_with("tema="):
			Missions.file = "user://progresso_teste_%s.cfg" % a.trim_prefix("tema=")
			Themes.use(a.trim_prefix("tema="))
			Missions.save()
	await call("_" + part)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func start(where: String, air := false, mission := 0) -> void:
	if main:
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	var script: GDScript = load("res://scripts/main.gd")
	Missions.restore()
	if where == "missao" and lend and not Missions.LIST[mission].has("tracado"):
		Missions.LIST[mission] = Themes.join(Missions.LIST[mission], {"rides": ["quadri", "moto", "jipe_militar"]})
	script.set("mode", where)
	script.set("mission", mission)
	script.set("air", air)
	script.set("skip_title", true)
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = where == "missao"
	add_child(main)
	main.auto = true # perder o foco da janela não pausa
	main.play()
	await wait(0.3)


func wait(secs: float) -> void:
	for i in int(secs * 60.0):
		await get_tree().physics_frame


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func press(action: String, secs: float) -> void:
	Input.action_press(action)
	await wait(secs)
	Input.action_release(action)


func remove_enemies() -> void:
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()


## Leva o veículo do jogador por uma lista de pontos, só com as teclas.
func steer(to: Array, limit: float) -> float:
	var v := Game.player.mount as Vehicle
	var top := 0.0
	var i := 0
	var t := 0.0
	while i < to.size() and t < limit and v.driver() == Game.player:
		var d: Vector3 = to[i] - v.global_position
		if Vector2(d.x, d.z).length() < 2.6:
			i += 1
			continue
		var off := wrapf(atan2(-d.x, -d.z) - v._yaw, -PI, PI)
		Input.action_release("left")
		Input.action_release("right")
		if absf(off) > 0.05:
			Input.action_press("left" if off > 0.0 else "right", clampf(absf(off) * 2.2, 0.2, 1.0))
		var want := lerpf(v.spec.top, 2.5, smoothstep(0.15, 0.9, absf(off)))
		if v.speed < want:
			Input.action_release("back")
			Input.action_press("forward")
		else:
			Input.action_release("forward")
			if v.speed > want + 2.0:
				Input.action_press("back")
			else:
				Input.action_release("back")
		top = maxf(top, v.speed)
		t += 1.0 / 60.0
		await get_tree().physics_frame
	for a: String in ["forward", "back", "left", "right"]:
		Input.action_release(a)
	return top if i == to.size() else -1.0


# --- regras ------------------------------------------------------------------------------

func _guiar() -> void:
	await start("missao")
	remove_enemies()
	check("três veículos no mapa, em lugar livre", Game.vehicles.size() == 3 and Game.vehicles.all(func(v: Vehicle) -> bool: return _clear_spot(v)), Game.vehicles.map(func(v: Vehicle) -> Array: return [v.kind, _clear_spot(v)]))
	var quad := Game.vehicles[0]
	var bike := Game.vehicles[1]
	var lead := Game.player
	lead.global_position = quad.global_position + Vector3(1.4, 0.1, 0)
	await wait(0.4)
	check("perto do quadriciclo aparece a opção de subir", lead.interact.get("label", "") == "Subir no quadriciclo", lead.interact)
	await press("interact", 0.4)
	await wait(2.6)
	check("E sobe e assume o guidão", quad.driver() == lead and lead.mount == quad)
	await wait(6.0)
	check("um companheiro sobe na garupa e o outro liga a moto", Game.squad.all(func(o: Operative) -> bool: return o.mount is Vehicle) and quad.seats[1] != null and bike.driver() != null, Game.squad.map(func(o: Operative) -> String: return (o.mount as Vehicle).kind if o.mount else "a pé"))
	var noise := [0.0]
	var line: Array = World.PATHS[0].slice(1, 6).map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y))
	var top := await steer(line, 30.0)
	check("o quadriciclo segue o rastro até a ponte", top > 7.0, [top, quad.global_position])
	await wait(3.0)
	check("a moto vem atrás, pelo mesmo rastro", Game.flat_dist(bike.global_position, quad.global_position) < 9.0, Game.flat_dist(bike.global_position, quad.global_position))
	check("quem está em cima fica no banco", Game.flat_dist(lead.global_position, quad.global_position) < 0.7 and absf(lead.global_position.y - quad.global_position.y) < 0.3)
	# ponte e margem
	top = await steer([Vector3(World.BRIDGE_X, 0, 19), Vector3(World.BRIDGE_X, 0, 10), Vector3(World.BRIDGE_X, 0, -1)], 14.0)
	check("atravessa a ponte sem cair nem prender", top > 0.0 and quad.global_position.z < 2.5 and quad.global_position.y > -0.3, quad.global_position)
	await wait(4.0)
	check("a moto do companheiro também atravessa", bike.global_position.z < 6.0 and bike.global_position.y > -0.3, bike.global_position)
	quad.global_position = Vector3(World.BRIDGE_X - 14.0, 0, 0)
	quad._yaw = PI
	quad.speed = 0.0
	quad._settle(true)
	await press("forward", 4.0)
	check("na água funda o motor não entra", Relief.at(quad.global_position.x, quad.global_position.z) > Relief.WATER - 0.35 and quad.global_position.z < 10.0, quad.global_position)
	# trocar de personagem e descer
	var pal: Operative = quad.seats[1]
	Game.switch_to(pal)
	await wait(0.8)
	check("assumir a garupa passa o guidão para ela", quad.driver() == pal and quad.seats[1] == lead)
	await press("interact", 0.1)
	await wait(5.0)
	check("E desce, e a equipe desce junto", Game.squad.all(func(o: Operative) -> bool: return o.mount == null) and quad.driver() == null and absf(quad.speed) < 0.1, Game.squad.map(func(o: Operative) -> bool: return o.mount == null))
	check("ninguém desce dentro de uma árvore ou debaixo da terra", Game.squad.all(func(o: Operative) -> bool: return absf(o.global_position.y - Vehicle.height(o.global_position)) < 0.35), Game.squad.map(func(o: Operative) -> float: return o.global_position.y - Vehicle.height(o.global_position)))
	await wait(1.0)
	var was := pal.global_position
	await press("forward", 1.0)
	check("a pé, anda normalmente", pal.global_position.distance_to(was) > 1.5, pal.global_position.distance_to(was))
	# bater em árvore
	bike.mount(pal, 0, true)
	await wait(0.3)
	var tree: Dictionary = {}
	for r: Dictionary in Game.world.breaks.recs:
		if r.kind == "arvore" and not World.TREES[r.species].has("pole") and Game.world.path_dist(Vector2(r.pos.x, r.pos.z)) > 2.4 and Game.world.path_dist(Vector2(r.pos.x, r.pos.z)) < 5.0 and r.pos.z > 25.0 \
				and Game.world.breaks.recs.all(func(q: Dictionary) -> bool: return q == r or absf(q.pos.x - r.pos.x) > 1.6 or q.pos.z < r.pos.z or q.pos.z > r.pos.z + 8.0) \
				and range(9).all(func(k: int) -> bool: return absf(Relief.at(r.pos.x, r.pos.z + k) - Relief.at(r.pos.x, r.pos.z + 6.0)) < 0.45): # com os 8 m até ela livres e planos
			tree = r
			break
	bike.global_position = Relief.on(tree.pos + Vector3(0, 0, 6.0))
	bike._yaw = 0.0
	bike._settle(true)
	bike.speed = 11.0
	var hp := pal.hp
	await press("forward", 1.0)
	check("a árvore para a moto e machuca quem dirige", bike.global_position.z > tree.pos.z and absf(bike.speed) < 4.0 and pal.hp < hp, [bike.global_position.z - tree.pos.z, bike.speed, pal.hp - hp])
	# atropelar
	bike.global_position = Relief.on(Vector3(World.PATHS[0][1].x, 0, World.PATHS[0][1].y))
	bike._yaw = 0.0
	bike._settle(true)
	bike.speed = 0.0
	var e := Game.world.spawn_enemy(bike.global_position + Vector3(0, 0, -5), [bike.global_position + Vector3(0, 0, -5)] as Array[Vector3])
	e.rotation.y = 0.0
	await wait(0.2)
	bike.speed = 10.0
	await press("forward", 0.7)
	check("atropelar derruba o inimigo", e.dead, e.hp)
	# barulho
	var far := Game.world.spawn_enemy(Relief.on(bike.global_position + Vector3(12, 0, 14)), [bike.global_position + Vector3(12, 0, 14)] as Array[Vector3])
	far.rotation.y = PI
	await press("forward", 1.5)
	check("o motor chama a atenção de longe", far.state != Enemy.State.PATROL, far.state)
	far.queue_free()
	Game.enemies.clear()
	# cair em cima da moto
	bike.speed = 6.0
	pal.hurt(9999.0, bike.global_position + Vector3(0, 0, -5))
	await wait(2.0)
	check("quem cai da moto fica no chão, e o comando passa a outro", pal.downed and pal.mount == null and Game.player != pal and absf(pal.global_position.y - Vehicle.height(pal.global_position)) < 0.3, pal.global_position.y - Vehicle.height(pal.global_position))


## O jipe leva a equipe inteira: cada um pela sua porta, pela ponte e de volta ao chão.
func _jipe() -> void:
	await start("missao")
	remove_enemies()
	var car: Vehicle = Game.vehicles.filter(func(v: Vehicle) -> bool: return v.car)[0]
	check("o jipe espera na clareira da chegada", Game.flat_dist(car.global_position, World.START) < World.START_R and _clear_spot(car))
	var lead := Game.player
	lead.global_position = car.global_transform * Vector3(1.7, 0.1, 0.3) # do lado do carona: precisa dar a volta
	await wait(0.4)
	check("perto dele aparece a opção de subir", lead.interact.get("label", "") == "Subir no jipe", lead.interact)
	await press("interact", 0.4)
	var through := 0
	for i in 420:
		await get_tree().physics_frame
		for o in Game.squad:
			var p := car.global_transform.affine_inverse() * o.global_position
			if o.mount == null and absf(p.x) < 0.7 and absf(p.z) < 1.6:
				through += 1
	check("quem dirige dá a volta e assume o volante", car.driver() == lead)
	check("os outros dois sobem no mesmo jipe", Game.squad.all(func(o: Operative) -> bool: return o.mount == car and o._hop <= 0.0), Game.squad.map(func(o: Operative) -> Array: return [o.id, o.mount != null, o.seat]))
	check("ninguém atravessa a lataria", through < 20, through)
	var line: Array = World.PATHS[0].slice(2, 6).map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y))
	line.push_front(Vector3(World.PATHS[0][1].x, 0, World.PATHS[0][1].y - 3.0))
	var top := await steer(line, 32.0)
	check("segue o rastro até a ponte", top > 7.0, [top, car.global_position])
	top = await steer([Vector3(World.BRIDGE_X, 0, 19), Vector3(World.BRIDGE_X, 0, 10), Vector3(World.BRIDGE_X, 0, -2)], 16.0)
	check("atravessa a ponte", top > 0.0 and car.global_position.z < 1.5 and car.global_position.y > -0.3, car.global_position)
	Game.switch_to(Game.squad[0])
	await wait(0.6)
	check("trocar de personagem passa o volante", car.driver() == Game.squad[0] and Game.squad.all(func(o: Operative) -> bool: return o.mount == car))
	await press("back", 1.2)
	await press("interact", 0.1)
	await wait(5.0)
	check("E desce, e todos descem, no chão e fora do jipe", Game.squad.all(func(o: Operative) -> bool:
		var p := car.global_transform.affine_inverse() * o.global_position
		return o.mount == null and absf(o.global_position.y - Vehicle.height(o.global_position)) < 0.35 and (absf(p.x) > 0.7 or absf(p.z) > 1.7)), Game.squad.map(func(o: Operative) -> Array: return [o.mount == null, car.global_transform.affine_inverse() * o.global_position]))


func _clear_spot(v: Vehicle) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = BoxShape3D.new()
	q.shape.size = Vector3(0.9, 0.7, 2.0)
	q.transform = Transform3D(Basis(Vector3.UP, v._yaw), v.global_position + Vector3.UP * 0.75)
	q.collision_mask = Game.L_WORLD | Game.L_BARRIER
	return v.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _voo() -> void:
	# chegada
	await start("missao", true)
	check("a missão começa em voo, com os três sentados", Game.flying and Game.squad.all(func(o: Operative) -> bool: return o.aboard()) and Game.heli.global_position.y > 15.0, Game.heli.global_position)
	await wait(13.0)
	check("ele paira sobre a clareira e solta duas cordas", Game.heli.mode == Heli.Mode.HOVER and Game.heli.ropes.size() == 2 and absf(Game.heli.global_position.y - Vehicle.height(World.START) - World.HOVER) < 0.6, Game.heli.global_position)
	await wait(10.5)
	check("todos descem pelas cordas e o comando volta", not Game.flying and Game.squad.all(func(o: Operative) -> bool: return o.mount == null and Game.flat_dist(o.global_position, World.START) < 9.0), [Game.flying, Game.squad.map(func(o: Operative) -> Vector3: return o.global_position)])
	check("a luva chiou na corda de cada um e parou no chão", Game.squad.all(func(o: Operative) -> bool: return o._hiss != null and not o._hiss.playing))
	check("ninguém percebeu a chegada", not Game.alarm and Game.enemies.all(func(e: Enemy) -> bool: return e.state != Enemy.State.COMBAT))
	await wait(14.0)
	check("o helicóptero vai embora", not is_instance_valid(Game.heli))
	# volta
	remove_enemies()
	Game.phase = Game.Phase.EXTRACT
	Game.following = true
	for k in 3:
		Game.squad[k].global_position = Relief.on(World.EXTRACTION + Vector3(-6 + k * 2.0, 0, 7.0), 0.1)
		Game.squad[k].hold_pos = Vector3.INF
	Game.vehicles[0].global_position = World.EXTRACTION + Vector3(20, 0, 0)
	await wait(Game.EXTRACT_TIME + 0.5)
	check("depois de 25 s ele está no chão da clareira", Game.boarding and Game.heli.on_ground() and absf(Game.heli.global_position.y) < 0.1, Game.heli.global_position)
	check("sem embarcar, a missão não acaba", Game.phase == Game.Phase.EXTRACT)
	await wait(9.0)
	check("os companheiros embarcam sozinhos", Game.squad.filter(func(o: Operative) -> bool: return o.aboard()).size() == 2, Game.squad.map(func(o: Operative) -> Vector3: return o.global_position - Game.heli.door()))
	check("ele espera o jogador", not Game.flying)
	Game.player.global_position = Game.heli.door() + Vector3(-0.8, 0.1, 0)
	await wait(0.3)
	check("na porta aparece a opção de embarcar", Game.player.interact.get("label", "") == "Embarcar no helicóptero", Game.player.interact)
	await press("interact", 0.4)
	await wait(6.0)
	check("com todos a bordo, decola", Game.flying and Game.player.aboard())
	await wait(8.0)
	check("a missão termina no ar, com os três", Game.phase == Game.Phase.ENDED and Game.victory and Game.end_text.begins_with("3 de 3"), Game.end_text)


## Pular a chegada com Enter: todos no chão, armados e com o comando, sem nada pela metade.
func _pular() -> void:
	for when: float in [2.0, 11.6, 13.6, 16.0]:
		await start("missao", true)
		await wait(when)
		Game.skip = true
		await wait(1.0)
		check("pulando aos %.1f s, a equipe está no chão" % when, not Game.flying and Game.squad.all(func(o: Operative) -> bool: return o.mount == null and o._way.is_empty() and o.collision_layer == Game.L_SQUAD and absf(o.global_position.y - Vehicle.height(o.global_position)) < 0.3 and Game.flat_dist(o.global_position, World.START) < 9.0), Game.squad.map(func(o: Operative) -> Vector3: return o.global_position))
		await wait(4.0)
		var was := Game.player.global_position
		await press("forward", 1.0)
		check("e anda", Game.player.global_position.distance_to(was) > 1.0 and not Game.skip)


## Chegar à porta vindo de qualquer lado: os companheiros dão a volta no helicóptero sozinhos.
func _cerco() -> void:
	await start("missao")
	remove_enemies()
	Game.world.call_heli(0.4)
	await wait(1.0)
	var h := Game.heli
	Game.phase = Game.Phase.EXTRACT
	Game.extract_left = 0.0
	Game.boarding = true
	var lost := []
	for k in 6: # dois companheiros de cada vez, em doze direções
		for n in 2:
			var o: Operative = [Game.squad[0], Game.squad[2]][n]
			if o in h.seats:
				h.vacate(o)
			var a := (k + n * 6) * TAU / 12.0
			o.land(h.global_position + Vector3(cos(a), 0, sin(a)) * 8.4, 0.0)
			o._march = Vector3.INF
			o._pending = null
			o.collision_layer = Game.L_SQUAD
		h.line.clear()
		h.seats.fill(null)
		Game.player.global_position = h.global_position + Vector3(0, 0.1, 25)
		for i in 720:
			await get_tree().physics_frame
			if Game.squad[0].aboard() and Game.squad[2].aboard():
				break
		for n in 2:
			var o: Operative = [Game.squad[0], Game.squad[2]][n]
			if not o.aboard():
				lost.append([(k + n * 6) * 30, (h.global_transform.affine_inverse() * o.global_position).snappedf(0.1)])
	check("de doze direções, todos chegam à porta e embarcam", lost.is_empty(), lost)


## O pesquisador também embarca.
func _resgate() -> void:
	await start("missao", false, 2)
	remove_enemies()
	Game.world.hostage.release()
	for s: Soldier in Game.squad + [Game.world.hostage]:
		s.global_position = Relief.on(World.EXTRACTION + Vector3(randf_range(-3, 3), 0, 6.5), 0.1)
	await wait(Game.EXTRACT_TIME + 0.4)
	Game.heli.take(Game.player)
	await wait(13.0)
	check("o pesquisador embarca junto", Game.world.hostage.aboard() and (Game.flying or Game.victory), [Game.flying, Game.squad.map(func(o: Operative) -> Array: return [o.id, o.aboard(), o.downed, o.global_position - Game.heli.door(), o.velocity, o._hop])])


## No pátio da base: anda dentro da cerca, não atravessa ninguém e desce para embarcar.
func _patio() -> void:
	await start("base")
	var bike: Vehicle = Game.vehicles[1]
	Game.player.global_position = bike.global_position + Vector3(-0.65, 0.05, 0.2)
	await wait(0.3)
	await press("interact", 0.4)
	await wait(3.0)
	var was := bike.global_position
	await press("forward", 1.5)
	check("a moto anda no pátio", Game.flat_dist(bike.global_position, was) > 3.0 and absf(bike.global_position.y) < 0.05, bike.global_position)
	for i in 8:
		Input.action_press("forward")
		await press("left" if i % 2 else "right", 1.2)
	Input.action_release("forward")
	check("a cerca segura", Vector2(bike.global_position.x, bike.global_position.z).length() < Base.R, bike.global_position)
	(Game.world as Base).call_up()
	await wait(8.0)
	check("os outros dois embarcam", Game.squad.filter(func(o: Operative) -> bool: return o.aboard()).size() == 2)
	bike.speed = 0.0
	await press("interact", 0.1)
	await wait(2.4)
	check("desce com E no pátio", Game.player.mount == null and absf(Game.player.global_position.y) < 0.1, Game.player.global_position)


# --- fotos ----------------------------------------------------------------------------------

func _fotos() -> void:
	await start("base")
	var cam := Camera3D.new()
	cam.fov = 34
	add_child(cam)
	var sheet := Image.create(1920, 1620, false, Image.FORMAT_RGB8)
	var n := 0
	var kinds := ["moto", "quadri", "jipe_militar", "quadri_areia"]
	for k: String in kinds:
		var v := Game.world.park(k, Vector3(2.0, 0, 3.0), 0.0)
		var who: Array = [Game.squad[1], Game.squad[0], Game.squad[2]] if n % 2 == 0 else [Game.squad[2], Game.squad[1]]
		Game.switch_to(who[0])
		for i in mini(who.size(), v.seats.size()):
			v.mount(who[i], i, true)
		await wait(1.2)
		for a in 2:
			cam.look_at_from_position(v.global_position + ([Vector3(6.2, 1.9, -2.2), Vector3(-3.6, 2.6, -5.0)] if v.car else [Vector3(4.4, 1.5, -1.6), Vector3(-2.6, 1.9, -3.8)])[a], v.global_position + Vector3(0, 0.85, 0.1))
			cam.make_current()
			await wait(0.2)
			var at := n * 2 + a
			sheet.blit_rect(await _snap(640, 540), Rect2i(0, 0, 640, 540), Vector2i(at % 3 * 640, at / 3 * 540) if at < 9 else Vector2i(9999, 0))
		for i in range(mini(who.size(), v.seats.size()) - 1, -1, -1):
			v.leave(who[i], true)
		await wait(0.7)
		Game.vehicles.erase(v)
		v.queue_free()
		n += 1
	sheet.save_png("res://shots/veiculos.png")
	Engine.max_fps = 0


## Subir e descer, quadro a quadro, por trás e de lado. `-- montar quadri` troca o veículo.
func _montar() -> void:
	await start("base")
	main.hud.visible = false
	var kind: String = (OS.get_cmdline_user_args() + PackedStringArray(["", "moto"]))[1]
	var v := Game.world.park(kind if kind else "moto", Vector3(2.0, 0, 3.0), 0.0)
	var who := Game.player
	who.global_position = v.global_position + Vector3(-1.3, 0.05, 0.5)
	var cams: Array[Camera3D] = []
	for p: Vector3 in ([Vector3(-4.6, 2.2, -1.6), Vector3(-2.4, 2.2, 4.6)] if v.car else [Vector3(-3.3, 1.5, 1.2), Vector3(-0.9, 1.7, 3.6)]):
		var c := Camera3D.new()
		c.fov = 38
		add_child(c)
		c.look_at_from_position(v.global_position + p, v.global_position + Vector3(-0.1, 0.85, 0.2))
		cams.append(c)
	await wait(0.6)
	var sheet := Image.create(1920, 1500, false, Image.FORMAT_RGB8)
	for phase in 2:
		if phase == 0:
			v.mount(who, 0)
			while who.mount == null:
				await get_tree().physics_frame
		else:
			await wait(0.6)
			v.leave(who)
		for n in 8:
			for c in 2:
				cams[c].make_current()
				get_tree().paused = true
				await get_tree().process_frame
				var im := await _snap(240, 375)
				sheet.blit_rect(im, Rect2i(0, 0, 240, 375), Vector2i(n * 240, (phase * 2 + c) * 375))
				get_tree().paused = false
			await wait(0.235)
	sheet.save_png("res://shots/montar_%s.png" % v.kind)


## Entrar e sair do helicóptero, quadro a quadro, de lado e por trás. `-- embarque 1` usa o lugar 1.
func _embarque() -> void:
	await start("base")
	main.hud.visible = false
	var h := Game.heli
	h.spin = 1.0
	h.power = 1.0
	h.solid(false)
	var who := Game.player
	var place := int((OS.get_cmdline_user_args() + PackedStringArray(["", "0"]))[1])
	for i in place:
		h.seats[i] = Game.squad[2]
	who.global_position = h.global_transform * Vector3(-3.9, 0.05, -4.5)
	var cams: Array[Camera3D] = []
	for p: Array in [[Vector3(-2.6, 1.7, -8.9), 44.0], [Vector3(-6.0, 2.0, -2.2), 44.0]]:
		var c := Camera3D.new()
		c.fov = p[1]
		h.add_child(c)
		c.transform = Transform3D(Basis.IDENTITY, p[0]).looking_at(Vector3(-1.35, 1.35, -4.2), Vector3.UP)
		cams.append(c)
	await wait(0.4)
	var sheet := Image.create(3360, 1640, false, Image.FORMAT_RGB8)
	for phase in 2:
		if phase == 0:
			h.take(who)
			while who.mount == null:
				await get_tree().physics_frame
		else:
			await wait(0.8)
			h.unload(who, h.global_transform * Vector3(-6.2, 0, -4.0), 0.0)
		var step := float(who._way.secs) / 13.6
		print("gesto %d: %.1f s" % [phase, who._way.secs])
		for n in 14:
			for c in 2:
				cams[c].make_current()
				get_tree().paused = true
				await get_tree().process_frame
				sheet.blit_rect(await _snap(240, 410), Rect2i(0, 0, 240, 410), Vector2i(n * 240, (phase * 2 + c) * 410))
				get_tree().paused = false
			await wait(step)
	sheet.save_png("res://shots/embarque.png")


## A descida por corda: de perto, seguindo quem desce, e a cena como o jogador a vê. `-- corda 3` é a missão 3.
func _corda() -> void:
	var mission := int((OS.get_cmdline_user_args() + PackedStringArray(["", "1"]))[1]) - 1
	await start("missao", true, mission)
	main.hud.visible = false
	var h := Game.heli
	var sheet := Image.create(2400, 1660, false, Image.FORMAT_RGB8)
	var n := [0]
	var scene := func() -> void:
		if n[0] < 8:
			sheet.blit_rect(await _snap(600, 420), Rect2i(0, 0, 600, 420), Vector2i(n[0] % 4 * 600, 820 + n[0] / 4 * 420))
	await wait(1.6)
	await scene.call()
	n[0] += 1
	await wait(2.2)
	await scene.call()
	n[0] += 1
	h.t = 0.56
	await wait(1.0)
	await scene.call()
	n[0] += 1
	h.t = 0.99
	while h.ropes.is_empty() or h.ropes[1].who == null:
		await get_tree().physics_frame
	var who := Game.squad[0]
	var near := Camera3D.new()
	near.fov = 36.0
	add_child(near)
	var step := float(who._way.secs) / 18.5
	for i in 20:
		if i == 9:
			await scene.call()
			n[0] += 1
		get_tree().paused = true
		var p := who.global_position + Vector3.UP * 1.0
		near.look_at_from_position(p + Vector3(-3.4, 0.7, 3.2), p)
		near.make_current()
		await get_tree().process_frame
		sheet.blit_rect(await _snap(240, 410), Rect2i(0, 0, 240, 410), Vector2i(i % 10 * 240, i / 10 * 410))
		h.film.make_current()
		await get_tree().process_frame
		get_tree().paused = false
		await wait(step)
	for i in 4:
		await scene.call()
		n[0] += 1
		await wait([1.0, 1.4, 1.6, 0.0][i])
	sheet.save_png("res://shots/corda_%d.png" % (mission + 1))


## Da base até o mapa: decolagem vista de fora e o voo no mapa. `-- viagem 2` é a missão 2.
func _viagem() -> void:
	var mission := int((OS.get_cmdline_user_args() + PackedStringArray(["", "1"]))[1]) - 1
	await start("base", false, mission)
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	var n := [0]
	var put := func() -> void:
		sheet.blit_rect(await _snap(640, 360), Rect2i(0, 0, 640, 360), Vector2i(n[0] % 3 * 640, n[0] / 3 * 360))
		n[0] += 1
	(Game.world as Base).call_up()
	await wait(4.5)
	await put.call() # os outros na fila da porta
	Game.player.global_position = Game.heli.door() + Vector3(0, 0.05, 1.2)
	await wait(0.5)
	Game.heli.take(Game.player)
	await wait(1.6)
	await put.call() # o que o jogador vê ao subir
	while not Game.flying:
		await get_tree().physics_frame
	for t: float in [1.0, 2.4, 1.2, 1.4]:
		await wait(t)
		await put.call()
	while main.trip < 0.0:
		await get_tree().physics_frame
	for x: float in [0.04, 0.3, 0.5, 0.7, 0.9]:
		while main.trip < x:
			await get_tree().process_frame
		await put.call()
	while main.screen != main.Screen.LOADING:
		await get_tree().process_frame
	await put.call()
	sheet.save_png("res://shots/viagem_%d.png" % (mission + 1))


## De volta à base: a equipe desce pela porta.
func _volta() -> void:
	Base.returning = true
	await start("base")
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for i in 9:
		await wait(0.85)
		sheet.blit_rect(await _snap(640, 360), Rect2i(0, 0, 640, 360), Vector2i(i % 3 * 640, i / 3 * 360))
	sheet.save_png("res://shots/volta_cena.png")
	await wait(1.5)
	check("todos no chão e o comando de volta", not Game.flying and Game.squad.all(func(o: Operative) -> bool: return o.mount == null and absf(o.global_position.y) < 0.2), Game.squad.map(func(o: Operative) -> Vector3: return o.global_position))


## Depois de voltar: ninguém se agacha, o comando é do líder e os outros dois vão a pé sentar na
## fogueira e no refeitório; chamados, levantam e embarcam. Com janela, salva res://shots/descanso.png.
func _descanso() -> void:
	Base.returning = true
	await start("base")
	var windowed := DisplayServer.get_name() != "headless"
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var shot := 0
	var low := {}
	var top := 0.0
	var freed := -1.0
	var t := 0.0
	while t < 60.0 and not (Game.squad[0].seated and Game.squad[2].seated):
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if freed < 0.0 and not Game.flying:
			freed = t
		for o in Game.squad:
			if o.crouching or o.rig.crouch_t > 0.2 or o.rig.stoop > 0.2:
				low[o.id] = snappedf(t, 0.1)
			if o != Game.player and o.mount == null:
				top = maxf(top, Vector2(o.velocity.x, o.velocity.z).length())
		if windowed and shot < 4 and t > [2.6, 5.0, 8.0, 12.0][shot]:
			sheet.blit_rect(await _snap(640, 540), Rect2i(0, 0, 640, 540), Vector2i(shot % 3 * 640, shot / 3 * 540))
			shot += 1
	check("ninguém se agacha na volta", low.is_empty(), low)
	check("o comando volta logo, e é do líder", freed > 0.0 and freed < 9.0 and Game.player.id == "lider", freed)
	check("os outros dois chegam andando e se sentam", Game.squad[0].seated and Game.squad[2].seated and top < 2.6, [t, top, Game.squad.map(func(o: Operative) -> Vector3: return o.global_position.snappedf(0.1))])
	check("um na fogueira e o outro no refeitório", absf(Game.flat_dist(Game.squad[0].global_position, Base.MESS) - Game.flat_dist(Game.squad[2].global_position, Base.MESS)) > 8.0)
	await wait(1.2)
	if windowed:
		var cam := Camera3D.new()
		cam.fov = 50
		add_child(cam)
		cam.make_current()
		main.hud.visible = false
		for k: int in [0, 2]:
			var o := Game.squad[k]
			cam.look_at_from_position(o.global_position + o.global_basis * (Vector3(1.9, 1.7, -2.4) if Game.flat_dist(o.global_position, Base.MESS) > 8.0 else Vector3(1.7, 1.6, 1.9)), o.global_position + Vector3.UP * 0.8)
			await wait(0.4)
			sheet.blit_rect(await _snap(640, 540), Rect2i(0, 0, 640, 540), Vector2i(640 + k / 2 * 640, 540))
		sheet.save_png("res://shots/descanso.png")
		return
	Game.camera.yaw = PI * 0.5
	var me := Game.player
	me.global_position = Vector3(8.0, 0.05, 14.0) # pátio aberto
	await press("forward", 0.5)
	var was := me.steps
	await press("forward", 2.0)
	var walk := me.steps - was
	Input.action_press("run")
	await press("forward", 0.4)
	was = me.steps
	await press("forward", 1.0)
	Input.action_release("run")
	var fast := me.steps - was
	check("passos ao andar e ao correr", walk >= 4 and walk <= 9 and fast >= 2 and fast <= 6, "%d em 2 s andando, %d em 1 s correndo" % [walk, fast])
	await wait(0.6)
	was = me.steps
	await wait(1.0)
	check("parado, nenhum passo", me.steps == was, me.steps - was)
	var base := Game.world as Base
	check("cada piso com o seu som", base.floor_of(Base.PAD) == "piso" and base.floor_of(Vector3(1.2, 0, 2)) == "tabua" and base.floor_of(Vector3(6, 0, 12)) == "terra")
	Game.switch_to(Game.squad[0])
	await wait(0.8)
	check("quem estava sentado levanta quando você o assume", not Game.squad[0].seated and Game.squad[0].rig.ride.is_empty() and absf(Game.squad[0].global_position.y) < 0.15, Game.squad[0].global_position)
	Game.switch_to(Game.squad[1])
	base.call_up()
	await wait(16.0)
	check("chamados, levantam e embarcam", Game.squad[0].aboard() and Game.squad[2].aboard(), Game.squad.map(func(o: Operative) -> Vector3: return o.global_position.snappedf(0.1)))
	# pular a cena: todos já no lugar
	Base.returning = true
	await start("base")
	Game.skip = true
	await wait(0.5)
	check("pulando a cena, os dois já estão sentados", not Game.flying and Game.player.id == "lider" and Game.squad[0].seated and Game.squad[2].seated and Game.squad.all(func(o: Operative) -> bool: return o.mount == null))
	Base.returning = false
	await start("base")
	check("ao abrir a base, esperam sentados no fogo", Game.squad[0].seated and Game.squad[2].seated and Game.flat_dist(Game.squad[0].global_position, Vector3(-6, 0, 6.6)) < 3.0)


## Os assentos da base, um a um. Com janela, salva res://shots/assentos.png.
func _assentos() -> void:
	Base.returning = false
	await start("base")
	var windowed := DisplayServer.get_name() != "headless"
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	cam.fov = 45
	if windowed:
		add_child(cam)
		cam.make_current()
		main.hud.visible = false
	var base := Game.world as Base
	var shot := 0
	for turn in 3: # os dois no fogo; depois, cada um na mesa
		if turn > 0:
			var o := Game.squad[turn * 2 - 2]
			o.get_up()
			base.settle(o, 1, turn - 1, true)
		_check_seats(["os dois na fogueira", "batedora na mesa", "pesado na mesa"][turn])
		if windowed:
			var views := [[Game.squad[0], Vector3(-2.2, 0.8, -0.3)], [Game.squad[2], Vector3(2.4, 0.8, -0.3)], [Game.squad[0], Vector3(0.6, 1.3, 2.4)], [_near_fire(), Vector3(2.2, 0.8, -0.5)]]
			if turn > 0:
				views = [[Game.squad[turn * 2 - 2], Vector3(1.6, 1.5, 2.0)]]
			for v: Array in views:
				var o: Soldier = v[0]
				cam.look_at_from_position(o.global_position + o.global_basis * (v[1] as Vector3), o.global_position + Vector3.UP * 0.65)
				await wait(0.5)
				sheet.blit_rect(await _snap(640, 540), Rect2i(0, 0, 640, 540), Vector2i(shot % 3 * 640, shot / 3 * 540))
				shot += 1
		if turn > 0:
			Game.squad[turn * 2 - 2].get_up()
			base.settle(Game.squad[turn * 2 - 2], 0, turn - 1, true)
	if windowed:
		sheet.save_png("res://shots/assentos.png")


## Quem está sentado se apoia no assento de verdade, sem afundar nem flutuar, e nada lhe atravessa o corpo.
## Mede no modelo, e não na caixa de colisão.
func _check_seats(where: String) -> void:
	var bad := []
	var n := 0
	for s: Soldier in get_tree().root.find_children("*", "Soldier", true, false):
		var high: float = s.bench if s is Guard else (s.rest.seat if s is Operative and s.seated else 0.0)
		if high <= 0.0:
			continue
		n += 1
		var here := s.global_transform.orthonormalized()
		var back := 0.40 if s is Operative else 0.18 # a mochila
		var trunk := AABB(Vector3(-0.20, high + 0.16, -0.12), Vector3(0.40, 0.62, 0.12 + back))
		var top := -1.0
		var most := bad.size() + 1 # basta um exemplo de cada pessoa
		for m: MeshInstance3D in Game.world.find_children("*", "MeshInstance3D", true, false):
			if not m.visible or m.mesh == null or not (m.global_transform * m.get_aabb()).grow(0.1).has_point(here * Vector3(0, high, 0.05)):
				continue
			if _of_soldier(m):
				continue
			var to := here.affine_inverse() * m.global_transform
			var f := m.mesh.get_faces()
			for i in range(0, f.size(), 3):
				var t := [to * f[i], to * f[i + 1], to * f[i + 2]]
				var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0, high + 0.5, 0.05), Vector3.DOWN, t[0], t[1], t[2])
				if hit != null:
					top = maxf(top, (hit as Vector3).y)
				for e in 3:
					if trunk.intersects_segment(t[e], t[(e + 1) % 3]):
						bad.append([s.rig.kind, "atravessado por", m.get_parent().name, (t[e] as Vector3).snappedf(0.01)])
						break
				if bad.size() > most:
					break
		if absf(top - high) > 0.06:
			bad.append([s.rig.kind, "assento a %.2f, sentado a %.2f" % [top, high], here.origin.snappedf(0.01)])
	check("todos bem sentados (%s)" % where, n >= 5 and bad.is_empty(), [n, bad])


## O soldado da base sentado no outro tronco.
func _near_fire() -> Soldier:
	return Game.world.find_children("*", "Guard", true, false).filter(func(g: Guard) -> bool: return g.bench > 0.0 and Game.flat_dist(g.global_position, Vector3(-6, 0, 6.6)) < 4.0)[0]


func _of_soldier(n: Node) -> bool:
	while n:
		if n is Soldier:
			return true
		n = n.get_parent()
	return false


## Dirigindo no rastro: a vista de quem joga, de fora, e o tempo por quadro. `-- estrada 3` é a missão 3.
func _estrada() -> void:
	var mission := int((OS.get_cmdline_user_args() + PackedStringArray(["", "1"]))[1]) - 1
	await start("missao", false, mission)
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var line: Array = World.PATHS[0].slice(1, 6).map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y))
	Game.vehicles[1].mount(Game.player, 0)
	await wait(8.5)
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	sheet.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i.ZERO)
	steer(line, 20.0)
	await wait(2.6)
	sheet.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i(960, 0))
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	Engine.max_fps = 0
	var v := Game.player.mount as Vehicle
	var worst := 0
	var t := Time.get_ticks_usec()
	for i in 200:
		var was := Time.get_ticks_usec()
		await get_tree().process_frame
		worst = maxi(worst, Time.get_ticks_usec() - was)
	print("missão %d, dirigindo a %d km/h: %.1f ms por quadro, pior %.1f" % [mission + 1, v.speed * 3.6, (Time.get_ticks_usec() - t) / 200e3, worst / 1e3])
	Engine.max_fps = 60
	cam.make_current()
	cam.look_at_from_position(v.global_position + v.forward() * 6.0 + Vector3(1.6, 1.5, 0), v.global_position + Vector3.UP * 0.9)
	await wait(0.12)
	sheet.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i(0, 540))
	await wait(1.2)
	var w := Game.vehicles[0]
	cam.look_at_from_position(w.global_position + w.forward().cross(Vector3.UP) * 3.6 + w.forward() * 2.0 + Vector3.UP * 1.6, w.global_position + Vector3.UP * 0.9)
	await wait(0.1)
	sheet.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i(960, 540))
	sheet.save_png("res://shots/estrada_%d.png" % (mission + 1))


## Reforços que chegam dirigindo: `-- comboio 3`. No mapa curto não há veículo parado; com o
## alarme, o comboio vem pelo rastro, para perto da equipe, todos descem e a equipe pode tomar os veículos.
## Com janela, salva res://shots/comboio_<tema>_<n>.jpg.
func _comboio() -> void:
	lend = false
	var mission := int((OS.get_cmdline_user_args() + PackedStringArray(["", "1"]))[1]) - 1
	var windowed := DisplayServer.get_name() != "headless"
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for turn in 2: # na segunda, o primeiro que dirige cai no caminho
		await start("missao", false, mission)
		var road := World.ROADS.size() > 0
		check("veículos parados só onde há estrada", Game.vehicles.is_empty() != road, Game.vehicles.size())
		remove_enemies()
		for k in 3: # no meio do acampamento
			var o := Game.squad[k]
			o.global_position = Relief.on(World.CAMP + Vector3(k * 1.5 - 1.5, 0, 6.0), 0.1)
			o.hold_pos = o.global_position
			o.max_hp = 9000.0
			o.hp = 9000.0
			o.weapon = o.weapon.duplicate()
			o.weapon.damage = 0.0 # só interessa a chegada
		await wait(0.3)
		var before := Game.vehicles.size()
		var clock := Time.get_ticks_usec()
		Game.raise_alarm()
		if windowed:
			var ms := []
			for i in 90:
				await get_tree().process_frame
				ms.append((Time.get_ticks_usec() - clock) / 1000.0)
				clock = Time.get_ticks_usec()
			print("alarme: primeiro quadro %.0f ms, pior dos seguintes %.0f ms" % [ms[0], ms.slice(1).max()])
		var came: Array = Game.vehicles.slice(before)
		var riders := Game.enemies.filter(func(e: Enemy) -> bool: return e.mount != null)
		check("os reforços vêm dirigindo", came.size() > 0 and riders.size() >= 3 and Game.enemies.size() == Missions.level().backup, "%d em %d veículos, de %d" % [riders.size(), came.size(), Game.enemies.size()])
		if came.is_empty():
			return
		check("surgem longe da equipe", came.all(func(v: Vehicle) -> bool: return Game.flat_dist(v.global_position, Game.player.global_position) > 35.0))
		check("ninguém da equipe pode subir com eles em cima", came.all(func(v: Vehicle) -> bool: return v.offer(Game.player).is_empty()))
		var cam := Camera3D.new()
		cam.fov = 50
		if windowed and turn == 0:
			add_child(cam)
			cam.make_current()
			main.hud.visible = false
		var t := 0.0
		var top := 0.0
		var off := 0.0
		var close := INF
		var shot := 0
		var down := -1.0
		while t < 45.0 and down < 0.0:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if turn == 1 and absf(t - 2.0) < 0.01:
				came[0].driver().hurt(999.0, came[0].global_position + came[0].forward() * 5.0)
			for i in came.size():
				var v: Vehicle = came[i]
				top = maxf(top, v.speed)
				if v.speed > 1.0:
					off = maxf(off, Game.world.path_dist(Vector2(v.global_position.x, v.global_position.z)))
				for j in i:
					close = minf(close, Game.flat_dist(v.global_position, came[j].global_position))
			if Game.enemies.all(func(e: Enemy) -> bool: return e.dead or e.mount == null and e._hop <= 0.0):
				down = t
			if windowed and turn == 0:
				var v: Vehicle = came[0]
				cam.look_at_from_position(Relief.on(v.global_position + v.forward() * 5.5 + v.global_basis.x * 2.2, 1.7), v.global_position + Vector3.UP * 0.8)
				if shot < 4 and (t > [1.2, 3.5][shot] if shot < 2 else (v._halt and v.speed < 0.2 if shot == 2 else riders[0].mount == null or riders[0]._hop < 0.55 and riders[0]._off)):
					sheet.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i(shot % 2 * 960, shot / 2 * 540))
					shot += 1
		check("andam de verdade e não saem do rastro", top > 5.0 and off < 2.6, "%.1f m/s, até %.1f m do rastro" % [top, off])
		check("não se atropelam", close > 1.6, "%.1f m" % close)
		check("todos descem", down > 0.0, "%.1f s, a %d m da equipe" % [down, Game.flat_dist(came[0].global_position, Game.player.global_position)])
		if turn == 1:
			check("quem dirigia caiu e a garupa segue a pé", riders[0].dead and came[0].seats.count(null) == came[0].seats.size())
		await wait(3.0)
		check("ficam no chão e atrás da equipe", Game.enemies.all(func(e: Enemy) -> bool: return e.dead or absf(e.global_position.y - Vehicle.height(e.global_position)) < 0.5 and e.state != Enemy.State.PATROL))
		remove_enemies()
		await wait(0.2)
		Game.player.global_position = Relief.on(came[0].global_position + came[0].global_basis.x * -1.3, 0.1)
		await wait(0.4)
		check("depois, a equipe pode tomar o veículo", String(Game.player.interact.get("label", "")).begins_with("Subir"), Game.player.interact.get("label", ""))
		if windowed: # com janela, só a primeira vez, que é a das fotos
			sheet.save_jpg("res://shots/comboio_%s_%d.jpg" % [Themes.id, mission + 1], 0.9)
			return


## Mapa comprido: a estrada está livre, tem rampa que se sobe e o jipe a percorre inteira.
## Com janela, mede o quadro durante a viagem e salva res://shots/comprido_<n>.jpg.
func _comprido() -> void:
	var mission := int((OS.get_cmdline_user_args() + PackedStringArray(["", "2"]))[1]) - 1
	await start("missao", false, mission)
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	check("o traçado da fase tem estrada", World.ROADS.size() > 0)
	if World.ROADS.is_empty():
		return
	if "relevo" in OS.get_cmdline_user_args(): # só as fotos do relevo
		await _relevo(mission)
		return
	var road: Array = World.ROADS[0]
	var length := 0.0
	var steep := 0.0
	var tight := 99.0
	for i in road.size() - 1:
		length += road[i].distance_to(road[i + 1])
		var n := int(road[i].distance_to(road[i + 1]))
		for k in n:
			var a: Vector2 = road[i].lerp(road[i + 1], float(k) / n)
			var b: Vector2 = road[i].lerp(road[i + 1], float(k + 1) / n)
			steep = maxf(steep, absf(Relief.at(a.x, a.y) - Relief.at(b.x, b.y)) / a.distance_to(b))
	for r: Dictionary in Game.world.breaks.recs:
		if r.kind in ["arvore", "bambu"]:
			tight = minf(tight, World.road_at(Vector2(r.pos.x, r.pos.z)).z)
	var afoot := length / float(Operative.DATA.lider.run)
	check("a estrada passa de 900 m", length > 900.0, "%d m; correndo, %d s" % [length, afoot])
	check("rampa que o jipe sobe", steep < 0.45, "%.2f m por metro" % steep)
	check("nenhuma árvore a menos de 3,4 m do meio da estrada", tight > 3.4, "%.1f m" % tight)
	var jeep: Vehicle = Game.vehicles.filter(func(v: Vehicle) -> bool: return v.car)[0]
	Game.player.global_position = jeep.global_transform * Vector3(-1.7, 0.1, 0.3)
	await wait(0.4)
	await press("interact", 0.4)
	for i in 600:
		await get_tree().physics_frame
		if Game.squad.all(func(o: Operative) -> bool: return o.mount == jeep and o._hop <= 0.0):
			break
	check("a equipe inteira sobe no jipe", jeep.driver() == Game.player and Game.squad.all(func(o: Operative) -> bool: return o.mount == jeep))
	check("a mochila grande vai atrás, e ninguém fica atravessado", Game.squad[2].seat == 2 and _pierced(jeep).is_empty(), [Game.squad.map(func(o: Operative) -> int: return o.seat), _pierced(jeep)])
	var line: Array = road.slice(2).map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y))
	var windowed := DisplayServer.get_name() != "headless"
	var state := {"top": -2.0}
	var drive := func() -> void: state.top = await steer(line, 240.0)
	var from := Engine.get_physics_frames()
	drive.call()
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var shots := 0
	var ms := []
	var t := 0.0
	var was := Time.get_ticks_usec()
	if windowed:
		Engine.max_fps = 0
	while state.top == -2.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - was) / 1000.0)
		t += (now - was) / 1e6
		was = now
		if windowed and shots < 4 and jeep.global_position.z < [800.0, 600.0, 400.0, 200.0][shots]:
			sheet.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i(shots % 2 * 960, shots / 2 * 540))
			shots += 1
			was = Time.get_ticks_usec()
	Engine.max_fps = 60
	var took := (Engine.get_physics_frames() - from) / 60.0
	var last: Vector2 = road[-1]
	check("o jipe chega ao fim da estrada", state.top > 0.0 and Game.flat_dist(jeep.global_position, Vector3(last.x, 0, last.y)) < 6.0, "a %d m do fim" % Game.flat_dist(jeep.global_position, Vector3(last.x, 0, last.y)))
	check("de jipe se chega bem antes, mesmo na buraqueira", took < afoot * 0.85, "%d s de jipe, %d s correndo" % [took, afoot])
	if windowed:
		ms.sort()
		print("%s %d, viagem inteira: %.1f ms por quadro na mediana, %.1f em 95%% dos quadros, pior %.1f; árvores perto %d, médias %d, imagens %d" % [Themes.id, mission + 1, ms[ms.size() / 2], ms[int(ms.size() * 0.95)], ms[-1],
			Game.world.forest.count[0], Game.world.forest.count[1], Game.world.forest.count[2]])
		sheet.save_jpg("res://shots/comprido_%s_%d.jpg" % [Themes.id, mission + 1], 0.9)
		await _relevo(mission)


## A trilha e o peso do carro: buracos e sulcos de verdade, rodas que não saem do chão, carroceria que
## balança, marcas de pneu, mudas que caem e ninguém atravessado pelo jipe.
func _trilha() -> void:
	var mission := int((OS.get_cmdline_user_args() + PackedStringArray(["", "2"]))[1]) - 1
	await start("missao", false, mission)
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var deep := Road.pits.filter(func(p: Dictionary) -> bool: return -Road.dent(p.at.x, p.at.y) > 0.08)
	check("há um buraco a cada poucos metros", Road.pits.size() > 90 and deep.size() > Road.pits.size() * 0.8, [Road.pits.size(), deep.size()])
	var bends := 0.0
	for i in range(20, Road.line.size() - 40, 20):
		bends = maxf(bends, absf((Road.line[i] - Road.line[i - 20]).angle_to(Road.line[i + 20] - Road.line[i])))
	check("a trilha serpenteia, mas dá para fazer a curva", bends > 0.25 and bends < 1.2, "%.0f graus em 10 m" % rad_to_deg(bends))
	var v: Vehicle = Game.vehicles.filter(func(x: Vehicle) -> bool: return x.car)[0]
	for k in 3:
		v.mount(Game.squad[[1, 0, 2][k]], k, true)
	await wait(1.0)
	check("a equipe cabe no jipe sem atravessar nada", _pierced(v).is_empty(), _pierced(v))
	for k: int in [2, 0]: # cada um deles ao volante
		Game.switch_to(Game.squad[k])
		await wait(0.8)
		check("com %s ao volante, também" % Game.player.id, v.driver() == Game.squad[k] and _pierced(v).is_empty(), _pierced(v))
	Game.switch_to(Game.squad[1])
	await wait(0.8)
	var at := 60
	var a := Road.line[at]
	var d := (Road.line[at + 4] - a).normalized()
	v.global_position = Vector3(a.x, Relief.at(a.x, a.y), a.y)
	v._yaw = atan2(-d.x, -d.y)
	v._settle(true)
	var gaps := []
	var sway := Vector3.ZERO
	var clean := v._dirt
	var skid := 0.0
	var stirs := 0
	var sum := 0.0
	var lean := 0.0
	var frames := 1500
	for n in frames:
		while at < Road.line.size() - 1 and Vector2(v.global_position.x, v.global_position.z).distance_to(Road.line[at]) < 4.0:
			at += 1
		var to := Road.line[at] - Vector2(v.global_position.x, v.global_position.z)
		var off := wrapf(atan2(-to.x, -to.y) - v._yaw, -PI, PI)
		Input.action_release("left")
		Input.action_release("right")
		if absf(off) > 0.04:
			Input.action_press("left" if off > 0.0 else "right", clampf(absf(off) * 2.4, 0.2, 1.0))
		Input.action_press("forward")
		await get_tree().physics_frame
		sum += v.speed
		sway = sway.max(v._sag.abs())
		skid = maxf(skid, absf(v._skid))
		stirs = maxi(stirs, Game.world._stirs.size())
		if n > 30:
			lean = maxf(lean, absf(v._push))
			for w: Dictionary in v._wheels:
				var p: Vector3 = (w.node as Node3D).global_position
				gaps.append(absf(p.y - float(w.r) - Vehicle.height(p)))
	var fast := v.speed
	for action: String in ["forward", "left", "right"]:
		Input.action_release(action)
	Input.action_press("back")
	var dive := 0.0
	for n in 40:
		await get_tree().physics_frame
		dive = minf(dive, v._sag.y)
	Input.action_release("back")
	gaps.sort()
	var gap: float = gaps[int(gaps.size() * 0.95)]
	check("as rodas acompanham o chão", gap < 0.06 and gaps[-1] < 0.30, "%.3f m em 95%% do tempo, no pior instante %.3f" % [gap, gaps[-1]])
	check("a carroceria balança nas molas", sway.x > 0.05 and sway.x < 0.40 and sway.y > 0.03 and sway.z > 0.03, sway)
	check("anda como em trilha", sum / frames > 6.5 and sum / frames < 12.0, "%.0f km/h em média" % (sum / frames * 3.6))
	check("ao frear, o nariz mergulha", dive < -0.03, "%.1f graus, vindo a %.0f km/h" % [rad_to_deg(dive), fast * 3.6])
	check("nas curvas a traseira escorrega, sem perder o carro", skid > 0.2 and skid < 2.5, "%.2f m/s" % skid)
	check("o barro sobe pela lataria", v._dirt > clean + 0.05, "%.2f para %.2f" % [clean, v._dirt])
	check("a água das poças se mexe à passagem", stirs > 4, stirs)
	check("ao frear, acende a luz de freio", v._glows.size() == 4 and v._glows[-1].visible)
	check("ficam marcas de pneu", Game.world.marks().count > 500, Game.world.marks().count)
	check("mudas caem à passagem", Game.world.breaks.flattened > 4, Game.world.breaks.flattened)


## Quem está no jipe com o tronco ou a mochila atravessado por alguma peça dele.
func _pierced(v: Vehicle) -> Array:
	var bad := []
	for s: Soldier in v.seats:
		if s == null:
			continue
		var pack := float(Rig.PACK.get(s.rig.kind, 0.0))
		var here := s.global_transform.orthonormalized() * s.rig.torso.transform
		var trunk := AABB(Vector3(-0.16, 0.10, -0.08), Vector3(0.32, 0.50, 0.18 + pack * 1.5))
		for m: MeshInstance3D in v.frame.find_children("*", "MeshInstance3D", true, false):
			if not m.is_visible_in_tree():
				continue
			var to := here.affine_inverse() * m.global_transform
			var f := m.mesh.get_faces()
			for i in range(0, f.size(), 3):
				var t := [to * f[i], to * f[i + 1], to * f[i + 2]]
				if range(3).any(func(e: int) -> bool: return trunk.intersects_segment(t[e], t[(e + 1) % 3]) != null):
					bad.append([s.rig.kind, m.name, (t[0] as Vector3).snappedf(0.01)])
					break
	return bad


## Fotos do relevo do mapa comprido: a encosta mais íngreme perto da estrada, um rochedo, a estrada
## vista do alto e o mapa de cima. Salva res://shots/comprido_<n>_relevo.jpg.
func _relevo(mission: int) -> void:
	main.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 62
	cam.far = 260.0
	add_child(cam)
	cam.make_current()
	var steep := Vector3.ZERO
	var least := 1.0
	for z in range(200, 860, 3):
		for x in range(-80, 81, 3):
			var d := World.road_at(Vector2(x, z)).z
			var n := Relief.normal(x, z, 1.0)
			if d > 6.0 and d < 16.0 and n.y < least:
				least = n.y
				steep = Vector3(x, 0, z)
	var rock: Dictionary = {}
	for r: Dictionary in Game.world.breaks.recs:
		if r.kind == "pedra" and r.pos.z > 200.0 and (r.node as Node3D).scale.x > 2.2:
			rock = r
	var road: Vector2 = World.ROADS[0][12]
	var high := Vector3(road.x, Relief.at(road.x, road.y) + 38.0, road.y + 30.0)
	var views := [
		[Relief.on(steep, 1.7) + Relief.normal(steep.x, steep.z, 1.0) * Vector3(7, 0, 7), Relief.on(steep, 0.6)],
		[Relief.on(rock.pos + Vector3(5.5, 0, 4.0), 2.2), rock.pos + Vector3.UP * 1.0] if rock else [high, Vector3(road.x, 0, road.y)],
		[high, Vector3(road.x, Relief.at(road.x, road.y), road.y - 40.0)],
		[Vector3(0, 150.0, 520.0), Vector3(0, 0, 519.0)],
	]
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for i in views.size():
		Game.player.global_position = Relief.on(views[i][1] + Vector3(0, 0, 3.0)) # a grama e a mata seguem quem joga
		cam.look_at_from_position(views[i][0], views[i][1])
		await wait(0.8)
		sheet.blit_rect(await _snap(960, 540), Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	print("encosta mais íngreme perto da estrada: %.2f m por metro em %s" % [sqrt(1.0 / (least * least) - 1.0), steep])
	sheet.save_jpg("res://shots/comprido_%s_%d_relevo.jpg" % [Themes.id, mission + 1], 0.9)


## Bancos da cabine de perto, no pátio da base.
func _cabine() -> void:
	await start("base")
	for o in Game.squad:
		Game.heli.take(o)
	await wait(1.5)
	main.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 50
	Game.heli.add_child(cam)
	cam.make_current()
	var sheet := Image.create(1920, 540, false, Image.FORMAT_RGB8)
	var from := [Vector3(-3.6, 2.5, -6.4), Vector3(-1.9, 2.4, -5.2), Vector3(-0.2, 2.5, -5.4)]
	for i in 3:
		cam.position = from[i]
		cam.transform = Transform3D(Basis.IDENTITY, from[i]).looking_at(Vector3(0.0, 1.9, -2.9), Vector3.UP)
		await wait(0.3)
		sheet.blit_rect(await _snap(640, 540), Rect2i(0, 0, 640, 540), Vector2i(i * 640, 0))
	sheet.save_png("res://shots/cabine.png")


## Os voos quadro a quadro: chegada, espera na clareira, embarque e decolagem; e a partida da base.
func _cena() -> void:
	var sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	var shots := [0]
	var put := func() -> void:
		sheet.blit_rect(await _snap(640, 360), Rect2i(0, 0, 640, 360), Vector2i(shots[0] % 3 * 640, shots[0] / 3 * 360))
		Engine.max_fps = 0
		var t := Time.get_ticks_usec()
		for i in 25:
			await get_tree().process_frame
		print("quadro %d: %.1f ms" % [shots[0] + 1, (Time.get_ticks_usec() - t) / 25e3])
		Engine.max_fps = 60
		shots[0] += 1
	var mission := int((OS.get_cmdline_user_args() + PackedStringArray(["", "1"]))[1]) - 1
	await start("missao", true, mission)
	for t: float in [1.2, 2.4, 3.2, 3.0, 3.2]:
		await wait(t)
		await put.call()
	await wait(1.8)
	await put.call()
	remove_enemies()
	Game.phase = Game.Phase.EXTRACT
	for k in 3:
		Game.squad[k].global_position = Relief.on(World.EXTRACTION + Vector3(-7 * World.lay.flip, 0, 6.0 + k), 0.1)
	Game.extract_left = 13.0
	await wait(6.5)
	var d := World.EXTRACTION - Game.player.global_position
	Game.camera.yaw = atan2(-d.x, -d.z)
	Game.camera.pitch = 0.12
	await wait(2.0)
	await put.call()
	await wait(7.0)
	await put.call()
	Game.camera.pitch = -0.05
	await wait(3.0)
	await put.call()
	Game.heli.take(Game.player)
	await wait(3.4)
	await put.call()
	await wait(2.6)
	await put.call()
	await wait(2.0)
	await put.call()
	sheet.save_png("res://shots/voo_%d.png" % (mission + 1))


func _snap(w: int, h: int) -> Image:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var k := maxf(float(w) / im.get_width(), float(h) / im.get_height())
	im.resize(ceili(im.get_width() * k), ceili(im.get_height() * k), Image.INTERPOLATE_LANCZOS)
	return im.get_region(Rect2i((im.get_width() - w) / 2, (im.get_height() - h) / 2, w, h))
