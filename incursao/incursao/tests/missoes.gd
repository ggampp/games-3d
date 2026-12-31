extends Node
## Cada missão de Missions.LIST: fotos, caminhos e o que o objetivo precisa.
## godot --path . res://tests/missoes.tscn [-- 2 [nivel]]   (o número é uma missão só, a partir de 1)
## Salva res://shots/missao_<n>.png, ou <tema>_<n>.png nos outros temas.

var fails := 0


func _ready() -> void:
	seed(5)
	var args := Array(OS.get_cmdline_user_args())
	var theme := Themes.FIRST
	for a: String in args.duplicate():
		if a.begins_with("tema="):
			theme = a.trim_prefix("tema=")
			args.erase(a)
	Missions.file = "user://progresso_teste.cfg"
	Missions.file = "user://progresso_teste_%s_%s.cfg" % [theme, args[0] if args else "todas"] # cada processo com o seu
	Themes.use(theme)
	Missions.hard = 1
	Missions.save()
	if args.size() > 1: # `-- 5 3`: missão 5 no Veterano
		Missions.save()
		Missions.hard = int(args[1])
		Missions.save()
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
		var map := get_viewport().find_world_3d().navigation_map # a malha do mapa comprido leva mais uns instantes para valer
		for k in 400:
			if NavigationServer3D.map_get_closest_point(map, World.START).distance_to(World.START) < 5.0:
				break
			OS.delay_msec(5)
			await get_tree().physics_frame
		_check()
		if DisplayServer.get_name() != "headless":
			await _photos(i)
		await _goal()
		main.queue_free()
		await wait(0.3)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


var _from := Vector3.ZERO ## de onde se anda até o acampamento: a chegada ou, no mapa comprido, o fim da estrada


func _check() -> void:
	_from = World.START
	if World.ROADS: # mapa comprido: a pé se anda do fim da estrada em diante; ela mesma é conferida aos pedaços
		var road: Array = World.ROADS[0]
		var cut := 0
		var total := 0.0
		for i in range(1, road.size() - 2, 2):
			var a := Vector3(road[i].x, 0, road[i].y)
			var b := Vector3(road[i + 2].x, 0, road[i + 2].y)
			total += a.distance_to(b)
			cut += 1 if length(a, b) > a.distance_to(b) * 1.6 else 0
		check("a estrada inteira está na malha de navegação", cut == 0, "%d trechos cortados em %d m" % [cut, total])
		check("a chegada fica a mais de 700 m do rastro", Game.flat_dist(World.START, Vector3(road[-1].x, 0, road[-1].y)) > 700.0)
		_from = Vector3(road[-1].x, 0, road[-1].y)
	var boat: bool = Rio.on()
	if boat: # quem vem de barco, ou foge nele, anda a partir do trapiche do norte
		var pier: Dictionary = Rio.ports.norte
		var tip := Vector3(pier.land.x, 0, pier.land.y)
		_from = Vector3(World.PATHS[0][2].x, 0, World.PATHS[0][2].y)
		check("do trapiche ao rastro", length(tip, _from) < 50.0, length(tip, _from))
		var bad := []
		for i in range(2, Rio.line.size() - 2): # o canal inteiro dá passagem à lancha, já com troncos e barreira
			var p := Rio.way(i)
			if p.y > World.SOUTH or absf(p.x) > World.HALF_X: # já fora do mapa
				continue
			if Rio.depth(Vector3(p.x, 0, p.y)) < 1.2 or Rio.things.any(func(t: Array) -> bool: return (t[1] as Vector2).distance_to(p) < 2.6):
				bad.append([i, p.round()])
		check("a lancha passa por todo o canal", bad.is_empty() and Rio.line.size() * Rio.STEP > 900.0, [bad.size(), Rio.line.size() * Rio.STEP, bad.slice(0, 3)])
		check("a lancha espera no porto certo", Game.world.rio.ours.docked() and Rio.depth(Game.world.rio.ours.global_position) > 1.4, Game.world.rio.ours.global_position)
		var crowns := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind in ["arvore", "bambu"] and Rio.inside(Vector2(r.pos.x, r.pos.z)) > -0.5)
		check("nenhum tronco dentro do rio", crowns.is_empty(), crowns.size())
	check("caminho até o acampamento", length(_from, World.DATA_POS) < 300.0, length(_from, World.DATA_POS))
	var out := length(World.DATA_POS, World.EXTRACTION)
	if World.mission.get("escape", false) and World.ROADS: # longe demais para uma busca só: até a estrada, por ela (já conferida acima) e dela à clareira
		var near := Vector3(World.PATHS[2][0].x, 0, World.PATHS[2][0].y)
		out = length(World.DATA_POS, _from) + Game.flat_dist(_from, near) + length(near, World.EXTRACTION)
	if boat and World.mission.barco != "ida": # do trapiche do sul à clareira
		var pier: Dictionary = Rio.ports.sul
		out = length(World.DATA_POS, _from) + 700.0 + length(Vector3(pier.land.x, 0, pier.land.y), World.EXTRACTION) # a tábua em si é conferida em tests/barco (malha)
	if World.mission.get("escape", false):
		check("a extração é longe, e dá para chegar a ela", out > 140.0 and out < (900.0 if World.ROADS else (1050.0 if boat else 260.0)), out)
		check("a clareira é plana", range(12).all(func(i: int) -> bool: return absf(Relief.at(World.EXTRACTION.x + 8.0 * cos(i * TAU / 12.0), World.EXTRACTION.z + 8.0 * sin(i * TAU / 12.0)) - World.EXTRACTION.y) < 0.25), range(12).map(func(i: int) -> float: return snappedf(Relief.at(World.EXTRACTION.x + 8.0 * cos(i * TAU / 12.0), World.EXTRACTION.z + 8.0 * sin(i * TAU / 12.0)) - World.EXTRACTION.y, 0.01)))
	else:
		check("caminho até a extração", out < 140.0, out)
	check("os inimigos previstos, em lugar onde se anda", Game.enemies.filter(func(e: Enemy) -> bool: return e.mount == null and not e.rooted).size() == mini(Missions.foes(World.mission), 14 if Game.goal() == "defesa" else 99) and Game.enemies.all(func(e: Enemy) -> bool: return e.mount or e.rooted or e.route.all(func(p: Vector3) -> bool: return Game.flat_dist(Game.on_nav(p), p) < 2.5)), [Game.enemies.size(), Game.enemies.filter(func(e: Enemy) -> bool: return not e.route.all(func(p: Vector3) -> bool: return Game.flat_dist(Game.on_nav(p), p) < 2.5)).map(func(e: Enemy) -> Array: return e.route)])
	check("a ponte leva de um lado a outro", length(Vector3(World.BRIDGE_X, 0, 18), Vector3(World.BRIDGE_X, 0, 2)) < 18.0, length(Vector3(World.BRIDGE_X, 0, 18), Vector3(World.BRIDGE_X, 0, 2)))
	var tight := Game.vehicles.filter(func(v: Vehicle) -> bool:
		if v is Boat:
			return false
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = BoxShape3D.new()
		q.shape.size = Vector3(0.9, 0.7, 2.0)
		q.transform = Transform3D(Basis(Vector3.UP, v._yaw), v.global_position + Vector3.UP * 0.75)
		q.collision_mask = Game.L_WORLD | Game.L_BARRIER
		return not v.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() or Game.flat_dist(Game.on_nav(v.global_position), v.global_position) > 2.0)
	check("cinco veículos onde há estrada e nenhum onde não há, em lugar livre e alcançável", Game.vehicles.filter(func(v: Vehicle) -> bool: return v is not Boat).size() == (5 if World.ROADS else 0) and tight.is_empty(), tight.map(func(v: Vehicle) -> Array:
		var near := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return Game.flat_dist(r.pos, v.global_position) < 3.5)
		return [v.kind, v.global_position, Game.flat_dist(Game.on_nav(v.global_position), v.global_position), near.map(func(r: Dictionary) -> Array: return [r.kind, r.pos])]))
	var poles := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "arvore" and minf(999.0 if boat and World.mission.barco != "fuga" else Game.flat_dist(r.pos, World.START), Game.flat_dist(r.pos, World.EXTRACTION)) < 8.5)
	check("nenhum tronco onde o helicóptero pousa", poles.is_empty(), poles.map(func(r: Dictionary) -> Vector3: return r.pos))
	match Game.goal():
		"combustivel", "maquinas", "laboratorio": check("três depósitos ao alcance", Game.depots.size() == 3 and Game.depots.all(func(d: Dictionary) -> bool: return Game.flat_dist(Game.on_nav(d.pos), d.pos) < d.offer.radius - 0.2), Game.depots.map(func(d: Dictionary) -> float: return Game.flat_dist(Game.on_nav(d.pos), d.pos)))
		"cargas", "amostras", "animais": check("três tarefas ao alcance", Game.tasks.size() == 3 and Game.tasks.all(func(t: Dictionary) -> bool: return Game.flat_dist(Game.on_nav(t.pos), t.pos) < (3.0 if t.goal == "animais" else 2.2) and length(_from, Game.on_nav(t.pos)) < 330.0), Game.tasks.map(func(t: Dictionary) -> Array: return [Game.flat_dist(Game.on_nav(t.pos), t.pos), length(_from, Game.on_nav(t.pos))]))
		"refem": check("o pesquisador está na tenda", Game.world.hostage != null and Game.flat_dist(Game.world.hostage.global_position, World.DATA_POS) < 1.0)
		"escavadeira":
			var end := Game.machine.global_position
			var off := World.TREADS.slice(0, -4).filter(func(p: Vector2) -> bool: return Game.flat_dist(Game.on_nav(Vector3(p.x, 0, p.y)), Vector3(p.x, 0, p.y)) > 0.8)
			check("anda-se por toda a marca da esteira", World.TREADS.size() > 20 and off.is_empty(), [World.TREADS.size(), off])
			var trail := Game.world.path_dist(World.TREADS[0])
			check("a marca começa na trilha e acaba longe dela", trail < 3.0 and Game.world.path_dist(World.TREADS[-1]) > 15.0, [trail, Game.world.path_dist(World.TREADS[-1])])
			var side := Game.on_nav(end + Game.machine.global_basis.x * 3.2)
			check("chega-se ao lado da máquina", Game.flat_dist(side, end) < 5.2 and length(_from, side) < 330.0, [Game.flat_dist(side, end), length(_from, side)])
			var over := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "arvore" and Game.flat_dist(r.pos, end) < 4.5)
			check("nenhum tronco dentro da máquina", over.is_empty(), over.map(func(r: Dictionary) -> Vector3: return r.pos))
		"chefe": check("há um chefe no acampamento", Game.boss != null and Game.flat_dist(Game.boss.global_position, World.CAMP) < 20.0)


## Cumpre o objetivo à força e vê se a fase muda; no resgate, também o que dá errado.
func _goal() -> void:
	for o in Game.squad:
		if o.mount: # desce no trapiche do acampamento
			(o.mount as Boat).forget(o)
			o.mount = null
			o.rig.stand()
		o.global_position = (_from if Rio.on() else World.START) + Vector3.UP * 0.1
		o.hold_pos = o.global_position
	Game.phase = Game.Phase.DATA
	Game.alarm = Game.goal() == "defesa"
	for g: String in Missions.goals(World.mission): # as etapas, em ordem
		check("etapa: " + g, Game.goal() == g and Game.phase == Game.Phase.DATA, [Game.goal(), Game.phase])
		await _stage()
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
	sheet.save_png("res://shots/%s_%d.png" % ["missao" if Themes.id == Themes.FIRST else Themes.id, i + 1])
	Engine.max_fps = 0
	var t := Time.get_ticks_usec()
	for f in 200:
		await get_tree().process_frame
	print("no acampamento, %d inimigos: %.1f ms por quadro" % [Game.enemies.size(), (Time.get_ticks_usec() - t) / 200e3])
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


func _stage() -> void:
	match Game.goal():
		"dados": Game.take_data()
		"combustivel", "maquinas", "laboratorio":
			for n in 2:
				Game.world._blow(Game.depots[n])
			check("com dois depósitos queimados ainda falta um", Game.depots_left() == 1 and Game.phase == Game.Phase.DATA, Game.objective_text())
			Game.world.breaks.hurt(Game.depots[2].recs[-1], 9999.0, Vector3.UP, Game.depots[2].pos) # um tiro em um tambor basta
			await wait(0.4)
			check("nenhum tambor sobra inteiro", Game.depots.all(func(d: Dictionary) -> bool: return d.recs.all(func(r: Dictionary) -> bool: return r.broken)))
		"refem":
			var davi := Game.world.hostage
			check("sem soltar, ele não sai do lugar", not davi.free_ and davi.velocity.length() < 0.1)
			davi.release()
			Game.player.global_position = World.CAMP + Vector3(0, 0.1, 6)
			await wait(5.0)
			check("solto, ele segue o jogador", Game.flat_dist(davi.global_position, Game.player.global_position) < 6.0, Game.flat_dist(davi.global_position, Game.player.global_position))
			Game.player.global_position = World.EXTRACTION + Vector3.UP * 0.1
			await wait(0.5)
			check("sem ele na clareira, o helicóptero não vem", Game.extract_left == Game.EXTRACT_TIME)
		"escavadeira":
			var m := Game.machine
			var from := Game.player.global_position
			check("escondida, a marca da tela segue o rastro", not m.found and Game.flat_dist(Game.objective_pos(), m.global_position) > 10.0, Game.objective_text())
			m.arm()
			check("sem tirar a palha não se arma a carga", m.state == Machine.State.HIDDEN)
			Game.player.global_position = Relief.on(m.global_position - m.global_basis.x * 6.0, 0.1)
			await wait(0.3)
			check("de perto, a equipe a vê", m.found and Game.objective_pos() == m.global_position)
			m.uncover()
			await wait(2.0)
			check("a palha cai e ela aparece", m.state == Machine.State.BARE and m._fall < 0.0, Game.objective_text())
			m.arm()
			await wait(1.0)
			check("com a carga armada, a missão ainda espera", m.state == Machine.State.ARMED and Game.phase == Game.Phase.DATA, Game.objective_text())
			for o in Game.squad:
				o.global_position = from
			await wait(Machine.FUSE)
			check("a carga a destrói", m.state == Machine.State.BURNT and m._rec.broken)
			var q := PhysicsRayQueryParameters3D.create(m.global_position + m.global_basis.x * 5.0 + Vector3.UP, m.global_position + Vector3.UP, Game.L_WORLD)
			check("a carcaça continua no lugar", not m.get_world_3d().direct_space_state.intersect_ray(q).is_empty())
		"chefe": Game.boss.hurt(9999.0, Game.player.global_position)
		"cargas", "amostras", "animais":
			Game.task_done(Game.tasks[0])
			Game.task_done(Game.tasks[0])
			check("repetir a mesma tarefa não conta duas vezes", Game.tasks_left() == 2 and Game.phase == Game.Phase.DATA)
			Game.task_done(Game.tasks[1])
			Game.task_done(Game.tasks[2])
			if Game.world._cages:
				await wait(2.6)
				var free := []
				for c in Game.world._cages:
					free.append_array(c.who)
				check("os bichos saíram das gaiolas", free.size() > 3 and free.all(func(b: Bicho) -> bool: return b.state != "preso"), free.map(func(b: Bicho) -> String: return b.kind + " " + b.state))
				await wait(9.0)
				check("e chegaram à mata", free.all(func(b: Bicho) -> bool: return Game.flat_dist(b.global_position, World.CAMP) > (16.0 if b.state == "galho" else 22.0) and b.state != "solto"), free.map(func(b: Bicho) -> Array: return [b.kind, b.state, roundi(Game.flat_dist(b.global_position, World.CAMP))]))
		"defesa":
			Game.wave_t = 0.1
			for w in 3:
				await wait(0.4)
				check("onda %d chega" % (w + 1), Game.wave == w + 1 and Game.attackers.size() == roundi(World.mission.waves[w] * float(Missions.level().foes)), [Game.wave, Game.attackers.size()])
				for e: Enemy in Game.attackers.duplicate():
					e.hurt(9999.0, Vector3.ZERO)
				await wait(0.2)
				Game.wave_t = minf(Game.wave_t, 0.1)
