extends Node
## Lutar abrigado, na missão 1: inimigos, companheiros e o jogador atrás do que houver por perto.
##   tropa    seis inimigos do acampamento contra o jogador parado: quanto do tempo cada um fica à vista
##   mata     o mesmo no meio das árvores
##   equipe   os dois companheiros contra quatro inimigos
##   jogador  encostar nos sacos de areia e numa árvore, mirar, atirar e voltar; e quantos tiros o abrigo segura
## Com `foto` e janela, fotografa cada postura em res://shots/abrigo_*.jpg.
## Com `filme` (ou `filme de fora`) e --write-movie, grava o jogador lutando dos sacos de areia, ou os inimigos vistos de fora.
## godot --headless --fixed-fps 60 --path . res://tests/abrigo.tscn -- tropa|mata|equipe|jogador [semente]

var fails := 0
var p: Operative


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[-1]) if args and args[-1].is_valid_int() else 4)
	Arsenal.file = "user://arsenal_teste.cfg"
	Missions.file = "user://progresso_teste.cfg"
	(load("res://scripts/main.gd") as GDScript).set("mode", "missao")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	while not main._to_split.is_empty():
		await get_tree().process_frame
	main.play()
	p = Game.player
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()
	Game.hunt_t = 999.0
	for i in 60:
		await get_tree().physics_frame
	if "filme" in args:
		await _film("de fora" in " ".join(args))
		get_tree().quit()
		return
	if "tropa" in args or args.is_empty():
		await _troop(World.CAMP + Vector3(0, 0, 15), World.CAMP + Vector3(0, 0, -9), 6)
	if "mata" in args:
		await _troop(World.CAMP + Vector3(0, 0, 62), World.CAMP + Vector3(0, 0, 37), 5)
	if "equipe" in args:
		await _squad()
	if "atras" in args:
		await _behind()
	if "foto" in args:
		await _photos()
		get_tree().quit()
		return
	if "jogador" in args:
		await call("_player")
	print("RESULTADO: ", fails, " falha(s)")
	get_tree().quit(1 if fails else 0)


func need(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("   FALHA ", what)


func _far(o: Operative) -> void:
	o.global_position = Game.on_nav(World.CAMP + Vector3(0, 0, 90)) + Vector3.UP * 0.1
	o.hold_pos = o.global_position


## O tiro de `from` acerta `s`, no peito ou na cabeça?
func _seen(from: Vector3, s: Soldier) -> bool:
	return Game.can_see(from, s.chest(), true)


func _foes(center: Vector3, n: int, wide: float) -> Array:
	var all := []
	for i in n:
		var a := TAU * i / n
		var at := Game.on_nav(center + Vector3(cos(a), 0, sin(a) * 0.6) * wide)
		var e: Enemy = Game.world.spawn_enemy(at, [at] as Array[Vector3])
		e.alert(p.global_position)
		all.append(e)
	return all


func _troop(mine: Vector3, theirs: Vector3, n: int) -> void:
	for o in Game.squad:
		if o != p:
			_far(o)
	p.global_position = Game.on_nav(mine) + Vector3.UP * 0.1
	Game.camera.yaw = 0.0
	var all := _foes(theirs, n, 8.0)
	var seen := {}
	var shots := {}
	var ammo := {}
	var ticks := 25 * 60
	var how_long := {}
	var spent := 0
	var worst := 0
	for t in ticks:
		p.hp = p.max_hp
		for e: Enemy in all:
			e.hp = 75.0
		var t0 := Time.get_ticks_usec()
		await get_tree().physics_frame
		var dt := Time.get_ticks_usec() - t0
		spent += dt
		worst = maxi(worst, dt)
		for e: Enemy in all:
			if t > 4 * 60:
				var s := int(_seen(p.global_position + Vector3.UP * 1.5, e))
				seen[e] = seen.get(e, 0) + s
				if e.get("shield"):
					var now := ("encolhido" if e.shield.tucked() else ("espia" if e.shield.out else "a caminho")) if e.shield.has() else "sem"
					if not how_long.has(e):
						how_long[e] = {}
					if not how_long[e].has(now):
						how_long[e][now] = [0, 0]
					how_long[e][now][0] += 1
					how_long[e][now][1] += s
			if e.ammo < ammo.get(e, 999) and ammo.has(e):
				shots[e] = shots.get(e, 0) + 1
			ammo[e] = e.ammo
	var total := 0.0
	var fired := 0
	for e: Enemy in all:
		var k: float = 100.0 * seen[e] / (ticks - 4 * 60)
		total += k
		fired += shots.get(e, 0)
		var how := ""
		if e.get("shield") and e.shield.has():
			how = "atrás de algo com %s, %s" % ["%.2f m" % e.shield.top if e.shield.top < 50.0 else "mais que um homem", "por cima" if e.shield.low else "pelo lado"]
		print("  %-14s à vista %3.0f%% do tempo, %3d tiros, a %2.0f m %s" % [e.look, k, shots.get(e, 0), Game.flat_dist(e.global_position, p.global_position), how])
		if "log" in OS.get_cmdline_user_args():
			print("        abrigo à vista [passos, à vista]: ", how_long.get(e, {}), " estado ", e.state)
	total /= all.size()
	print("à vista em média %.0f%% | %.1f tiros por segundo | quadro %.2f ms, pior %.1f" % [total, fired / (ticks / 60.0), spent / 1000.0 / ticks, worst / 1000.0])
	need(total < 60.0, "os inimigos se abrigam")
	need(fired > ticks / 60 * 1.0, "e continuam atirando")
	for e: Enemy in all:
		e.queue_free()
	Game.enemies.clear()


func _squad() -> void:
	p.global_position = Game.on_nav(World.CAMP + Vector3(0, 0, 22)) + Vector3.UP * 0.1
	var mates := Game.squad.filter(func(o: Operative) -> bool: return o != p)
	for i in 2:
		mates[i].global_position = Game.on_nav(p.global_position + Vector3(-2 + i * 4, 0, 2)) + Vector3.UP * 0.1
	var all := _foes(World.CAMP + Vector3(0, 0, -4), 4, 6.0)
	var seen := {}
	var shots := {}
	var ammo := {}
	var ticks := 22 * 60
	for t in ticks:
		p.hp = p.max_hp
		for o: Operative in mates:
			o.hp = o.max_hp
		for e: Enemy in all:
			e.hp = 75.0
		await get_tree().physics_frame
		for o: Operative in mates:
			if t > 4 * 60:
				for e: Enemy in all:
					seen[o] = seen.get(o, 0.0) + (0.25 if _seen(e.global_position + Vector3.UP * 1.4, o) else 0.0)
			if ammo.has(o) and o.ammo < ammo[o]:
				shots[o] = shots.get(o, 0) + 1
			ammo[o] = o.ammo
	for o: Operative in mates:
		var k: float = 100.0 * seen.get(o, 0.0) / (ticks - 240)
		print("  %-9s à vista de cada inimigo %3.0f%% do tempo, %d tiros, a %.0f m do jogador, abrigo: %s" % [o.id, k, shots.get(o, 0), Game.flat_dist(o.global_position, p.global_position), o.get("shield") and o.shield.has()])
		need(k < 60.0, "companheiro se abriga")
		need(shots.get(o, 0) > 15, "companheiro atira")


func _wait(secs: float) -> void:
	for i in int(secs * 60):
		p.hp = p.max_hp
		await get_tree().physics_frame


## O jogador passa por cima dos sacos de areia; os companheiros têm de passar atrás, sem dar a volta.
func _behind() -> void:
	var bags: Dictionary = Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "sacos")[0]
	var out: Vector3 = ((bags.body as Node3D).global_basis.z * Vector3(1, 0, 1)).normalized()
	var start: Vector3 = bags.pos + out * 3.0
	p.global_position = Game.on_nav(start) + Vector3.UP * 0.1
	Game.camera.yaw = atan2(out.x, out.z)
	Game.camera.snap()
	var mates := Game.squad.filter(func(o: Operative) -> bool: return o != p)
	for i in 2:
		mates[i].global_position = Game.on_nav(start + out * 1.8 + out.cross(Vector3.UP) * (1.4 - i * 2.8)) + Vector3.UP * 0.1
	await _wait(1.0)
	Input.action_press("forward")
	await _wait(0.3)
	Input.action_press("jump")
	await _wait(0.1)
	Input.action_release("jump")
	var over := {}
	for t in 9 * 60:
		await get_tree().physics_frame
		if t == 200:
			Input.action_release("forward")
		for o: Operative in Game.squad:
			if o.leap.cross and not over.has(o):
				over[o] = t / 60.0
	Input.action_release("forward")
	for o: Operative in Game.squad:
		print("  %-9s passou por cima %s, terminou a %.1f m do jogador" % [o.id, "aos %.1f s" % over[o] if over.has(o) else "não", Game.flat_dist(o.global_position, p.global_position)])
		need(over.has(o), "todos passam")
		need((o.global_position - bags.pos as Vector3).dot(out) < 0.0, "todos do outro lado")


## Quantos de 300 tiros do inimigo `e`, com a mira e o erro dele, chegam ao jogador.
func _hits(e: Enemy) -> int:
	var n := 0
	for i in 300:
		var from := e.global_position + Vector3.UP * 1.35
		var aim := (p.chest() - from).normalized()
		var dir := aim.rotated(aim.cross(Vector3.UP).normalized(), deg_to_rad(2.0) * sqrt(randf())).rotated(aim, randf() * TAU)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 80.0, Game.L_WORLD | Game.L_SQUAD)
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		n += int(hit and hit.collider == p)
	return n


func _player() -> void:
	for o in Game.squad:
		if o != p:
			_far(o)
	# sacos de areia, com o inimigo do outro lado
	var bags: Dictionary = Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "sacos")[0]
	await _against("sacos", bags.pos, (bags.body as Node3D).global_basis.z, 0.4)
	var tree := {}
	for r: Dictionary in Game.world.breaks.recs:
		if r.kind == "arvore" and r.r > 0.22 and r.r < 0.5 and Game.flat_dist(r.pos, World.CAMP) < 45.0 and Game.flat_dist(r.pos, World.CAMP) > 24.0:
			var clear := true
			for k in 9:
				clear = clear and Game.can_see(r.pos + Vector3(-1.0 + k * 0.25, 1.3, -1.0), r.pos + Vector3(-1.0 + k * 0.25, 1.3, -11.0), true)
			if clear and Game.flat_dist(Game.on_nav(r.pos + Vector3(0, 0, 1.0)), r.pos + Vector3(0, 0, 1.0)) < 0.6:
				tree = r
				break
	need(not tree.is_empty(), "achar uma árvore")
	if tree:
		await _against("árvore", tree.pos, Vector3(0, 0, 1), tree.r)


func _against(label: String, at: Vector3, out: Vector3, half: float) -> void:
	out = (out * Vector3(1, 0, 1)).normalized()
	var foe_at := at - out * 11.0
	foe_at.y = Vehicle.height(foe_at)
	var e: Enemy = Game.world.spawn_enemy(foe_at, [foe_at] as Array[Vector3])
	e.set_physics_process(false)
	e.global_position = foe_at
	e.state = Enemy.State.COMBAT
	var start := at + out * (half + 2.2)
	p.global_position = Vector3(start.x, Vehicle.height(start) + 0.1, start.z)
	p.crouching = false
	Game.camera.yaw = atan2(out.x, out.z)
	Game.camera.pitch = 0.0
	Game.camera.snap()
	await _wait(0.4)
	p.global_position += out.cross(Vector3.UP) * (0.0 if label == "sacos" else 1.3)
	await _wait(0.1)
	var open := _hits(e)
	p.global_position -= out.cross(Vector3.UP) * (0.0 if label == "sacos" else 1.3)
	Input.action_press("forward")
	await _wait(1.1)
	Input.action_release("forward")
	await _wait(0.6)
	var hid := _hits(e)
	print("%s: encostou a %.2f m, abrigado %s, agachado %s | de 300 tiros, acertam %d em campo aberto e %d abrigado" % [label, Game.flat_dist(p.global_position, at) - half, p.tucked, p.crouching, open, hid])
	need(p.tucked, "abrigado")
	need(p.crouching == (label == "sacos"), "agacha só atrás do que é baixo")
	need(hid < open * 0.25, "o abrigo segura os tiros")
	var spot := p.global_position
	
	var d := e.chest() - Game.camera.eye()
	Game.camera.yaw = atan2(-d.x, -d.z)
	Game.camera.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await _snap(label + " encolhido")
	Input.action_press("aim")
	await _wait(0.9)
	d = e.chest() - Game.camera.eye()
	Game.camera.yaw = atan2(-d.x, -d.z)
	Game.camera.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await _wait(0.2)
	var moved := Game.flat_dist(spot, p.global_position)
	var up := not p.crouching
	await _snap(label + " mirando")
	e.hp = 5000.0
	Input.action_press("fire")
	await _wait(0.8)
	Input.action_release("fire")
	var hurt := 5000.0 - e.hp
	Input.action_release("aim")
	await _wait(2.0)
	print("   mirando: em pé %s, andou %.2f m para o lado, tirou %.0f de vida | soltou: agachado %s, a %.2f m de onde estava" % [up, moved, hurt, p.crouching, Game.flat_dist(spot, p.global_position)])
	need(hurt > 20.0, "acerta por cima ou pelo lado")
	need(Game.flat_dist(spot, p.global_position) < 0.35 and p.tucked, "volta para trás")
	need(p.crouching == (label == "sacos"), "volta a se encolher")
	Input.action_press("back")
	await _wait(0.8)
	Input.action_release("back")
	print("   saiu: a %.2f m, encostado em %s, agachado %s" % [Game.flat_dist(spot, p.global_position), p.wall, p.crouching])
	need(Game.flat_dist(spot, p.global_position) > 0.8 and not p.crouching, "sai andando para trás")
	e.queue_free()
	Game.enemies.clear()
	await _wait(3.2)


# --- fotos -----------------------------------------------------------------------------------------

const CELL := Vector2i(420, 400)
var eye: Camera3D
var cells: Array[Image] = []
var subject: Soldier


## Dois ângulos de quem está sendo olhado: de trás, por cima do ombro, e de lado.
func _snap(label: String) -> void:
	if eye == null:
		return
	var s: Soldier = subject if subject else p
	var b := s.global_basis
	for from: Vector3 in [b * Vector3(1.5, 1.0, 3.0), b * Vector3(-3.4, 0.5, -0.3), b * Vector3(1.6, 0.9, -3.0)]:
		var look := s.global_position + Vector3.UP * 0.85
		eye.look_at_from_position(look + from, look)
		eye.make_current()
		for i in 2:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var h := img.get_height()
		var w := h * CELL.x / CELL.y
		img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, h))
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		cells.append(img)
	print("foto ", label)


func _save(name_: String) -> void:
	var sheet := Image.create(CELL.x * 3, CELL.y * (cells.size() / 3), false, Image.FORMAT_RGB8)
	for i in cells.size():
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % 3 * CELL.x, i / 3 * CELL.y))
	DirAccess.make_dir_absolute("res://shots")
	sheet.save_jpg("res://shots/abrigo_%s.jpg" % name_, 0.9)
	cells.clear()


func _photos() -> void:
	get_child(0).hud.visible = false
	eye = Camera3D.new()
	eye.fov = 42.0
	add_child(eye)
	await _player()
	_save("jogador")
	p.global_position = Game.on_nav(World.CAMP + Vector3(0, 0, 15)) + Vector3.UP * 0.1
	var all := _foes(World.CAMP + Vector3(0, 0, -9), 6, 8.0)
	var got := {}
	for t in 40 * 60:
		p.hp = p.max_hp
		for e: Enemy in all:
			e.hp = 75.0
		await get_tree().physics_frame
		for e: Enemy in all:
			if not e.shield or not e.shield.has() or got.size() >= 4:
				continue
			var still: bool = e.shield.tucked() and e._port > 0.44 and (not e.shield.low or e.rig.duck == 1.0 and e.rig.kneel_t == 1.0)
			var key := ("baixo" if e.shield.low else "alto") + (" encolhido" if still else (" atirando" if e.shield.out and e._shot_ago < 0.05 and e.aiming else ""))
			if " " in key and not got.has(key):
				got[key] = true
				subject = e
				await _snap("inimigo " + key)
		if got.size() >= 4:
			break
	_save("inimigo")
	for e: Enemy in all:
		e.queue_free()
	Game.enemies.clear()
	subject = null
	var walls := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "palicada")
	print("paliçadas no acampamento: ", walls.size(), " | toras finas: ", Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "tronco" and r.hp < 300.0).size())
	if walls:
		var w: Dictionary = walls[0]
		var n: Vector3 = (w.body as Node3D).global_basis.z
		p.global_position = w.pos + n * 1.1 + Vector3.UP * 0.1
		p.rotation.y = atan2(n.x, n.z)
		Game.camera.yaw = p.rotation.y
		await _wait(0.8)
		await _snap("paliçada inteira")
		for i in 14:
			Game.world.breaks.hit(w.body, w.pos + Vector3(randf_range(-0.4, 0.4), randf_range(0.7, 1.5), 0), n, -n, 34.0)
			await _wait(0.1)
		await _snap("paliçada furada")
		Game.world.breaks.hurt(w, 900.0, -n, w.pos + Vector3.UP)
		await _wait(1.2)
		await _snap("paliçada caída")
		_save("palicada")


## O jogador chega aos sacos de areia e luta dali, com a câmera e a tela do jogo; `outside`: os inimigos, de fora.
func _film(outside: bool) -> void:
	for o in Game.squad:
		if o != p and outside:
			_far(o)
	var all := _foes(World.CAMP + Vector3(0, 0, -9), 6, 8.0)
	var list := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.kind == "sacos")
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Game.flat_dist(a.pos, World.CAMP + Vector3(6, 0, 18)) < Game.flat_dist(b.pos, World.CAMP + Vector3(6, 0, 18)))
	var bags: Dictionary = list[0]
	var out: Vector3 = ((bags.body as Node3D).global_basis.z * Vector3(1, 0, 1)).normalized()
	if out.dot(bags.pos - World.CAMP) < 0.0:
		out = -out
	p.global_position = Game.on_nav(bags.pos + out * 5.0) + Vector3.UP * 0.1
	Game.camera.yaw = atan2(out.x, out.z)
	Game.camera.pitch = -0.04
	Game.camera.snap()
	var cam: Camera3D
	if outside:
		get_child(0).hud.visible = false
		cam = Camera3D.new()
		cam.fov = 50.0
		add_child(cam)
		cam.make_current()
	var foe: Enemy = null
	for t in (17 if outside else 24) * 60:
		p.hp = p.max_hp
		if outside:
			for e: Enemy in all:
				e.hp = 75.0
			var e: Enemy = all[2 if t < 500 else 0] # de perto, primeiro um e depois outro
			var to := ((p.global_position - e.global_position) * Vector3(1, 0, 1)).normalized()
			var at := e.global_position + Vector3.UP * 1.0 + to * 1.0
			var from := e.global_position - to * 3.4 + to.cross(Vector3.UP) * 2.3 + Vector3.UP * 1.9
			var k := 1.0 if t in [0, 500] else 0.06
			cam.look_at_from_position(cam.global_position.lerp(from, k), at)
		if t == 60:
			Input.action_press("forward")
		if t == 60 + 95:
			Input.action_release("forward")
		if not outside and t > 230:
			var beat := (t - 230) % 200
			if beat == 0 or foe == null or foe.dead:
				foe = null
				var near := INF
				for e: Enemy in all:
					var d := e.global_position.distance_to(p.global_position)
					if not e.dead and d < near and Game.can_see(p.global_position + Vector3.UP * 1.45, e.global_position + Vector3.UP * 1.5):
						near = d
						foe = e
			if foe:
				var d := foe.chest() - Game.camera.eye()
				Game.camera.yaw = lerp_angle(Game.camera.yaw, atan2(-d.x, -d.z), 0.14)
				Game.camera.pitch = lerpf(Game.camera.pitch, atan2(d.y, Vector2(d.x, d.z).length()), 0.14)
			if beat == 25:
				Input.action_press("aim")
			if beat in [60, 95]:
				Input.action_press("fire")
			if beat in [80, 118]:
				Input.action_release("fire")
			if beat == 125:
				Input.action_release("aim")
		await get_tree().physics_frame
