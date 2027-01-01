extends Node
## O rio navegável e o barco: provas e fotos.
## godot [--headless] --path . res://tests/barco.tscn -- <fase> [foto | ida | fuga | bordo]
## `foto` grava em shots/barco_*.png; `ida` segue de lancha até o trapiche com o companheiro no leme; `fuga` cumpre o
## objetivo na marra e foge; `bordo` confere lugares, troca de personagem, tiro e reanimação a bordo.

var main: Node
var fails := 0


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	if not ok:
		fails += 1


var _ms := 0
var _n := 0


func wait(secs: float) -> void:
	for i in int(secs * 60.0):
		await get_tree().physics_frame
		_n += 1
		if _n % 300 == 0: # quanto custa cada quadro de regras, para achar o que trava
			var now := Time.get_ticks_msec()
			if _ms:
				print("  . %d s de jogo, %.1f ms por quadro, %d nós, %d inimigos" % [_n / 60, (now - _ms) / 300.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Game.enemies.size()])
			_ms = now


func _ready() -> void:
	seed(11)
	Missions.file = "user://progresso_teste.cfg"
	Missions.free = true
	var args := OS.get_cmdline_user_args()
	Themes.use(Themes.FIRST)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", int(args[0]) - 1)
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	await wait(0.4)
	var what: String = args[1] if args.size() > 1 else "bordo"
	await call("_" + what)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _shoot(name_: String, eye: Vector3, at: Vector3, secs := 0.15) -> void:
	var c := Camera3D.new()
	c.fov = 62.0
	c.far = 400.0
	add_child(c)
	c.look_at_from_position(eye, at)
	c.make_current()
	Game.camera.set_process(false)
	Game.camera.cam = c
	main.hud.visible = false
	await wait(secs)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/barco_%s.png" % name_)


func _foto() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var b := Game.world.rio.ours
	var cam: Camera3D = Game.camera.cam
	Game.camera.yaw = b._yaw
	await wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/barco_jogo.png")
	var f := b.forward()
	var r := f.cross(Vector3.UP)
	var p := b.global_position
	await _shoot("proa", p + f * 9.0 - r * 6.0 + Vector3.UP * 3.0, p + Vector3.UP * 0.9)
	await _shoot("popa", p - f * 8.0 + r * 5.0 + Vector3.UP * 3.2, p + Vector3.UP * 0.9)
	await _shoot("bordo", p - f * 0.5 + r * 4.6 + Vector3.UP * 2.0, p + Vector3.UP * 1.2)
	await _shoot("alto", p + Vector3(20, 34, 40), p + Vector3(0, 0, -30))
	var n: Vector2 = Rio.ports.norte.shore
	var d: Vector2 = Rio.ports.norte.dir
	await _shoot("trapiche", Vector3(n.x + d.x * 17.0 + d.y * 9.0, 3.0, n.y + d.y * 17.0 - d.x * 9.0), Vector3(n.x + d.x * 3.0, 0.3, n.y + d.y * 3.0))
	cam.make_current()


## A margem vista de um barco, em seis pontos do curso, e as duas coisas que a cheia deixa nela.
func _margem() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	for k in 6:
		var i := lerpf(12.0, Rio.line.size() - 14.0, k / 5.0)
		var p := Rio.along(i)
		var h := Rio.heading(i)
		var lado := Vector2(-h.y, h.x) * (1.0 if k % 2 else -1.0)
		var olho := p + lado * (Rio.wide[int(i)] - 9.0)
		var alvo := olho + h * 13.0 + lado * 7.0
		Game.player.global_position = Vector3(olho.x, Relief.WATER + 0.5, olho.y)
		await _shoot("margem_%d" % k, Vector3(olho.x, 0.95, olho.y), Vector3(alvo.x, 0.9, alvo.y), 0.5)
	for qual: String in ["balseiro", "tombada"]:
		for t: Array in Rio.things:
			if t[0] == qual:
				var p: Vector2 = t[1]
				var q := Rio.along(Rio.near(p).y)
				var olho := p + (q - p).normalized() * 10.0
				await _shoot("margem_" + qual, Vector3(olho.x, 1.6, olho.y), Vector3(p.x, 0.0, p.y), 0.5)
				break


## Quanto pesa na placa cada camada do mato, parado no meio do rio: esconde uma de cada vez e compara com tudo à vista.
func _camadas() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var i := Rio.line.size() * 0.55
	var p := Rio.along(i)
	var h := Rio.heading(i)
	await _shoot("camadas", Vector3(p.x, 1.6, p.y), Vector3(p.x + h.x * 20.0, 1.4, p.y + h.y * 20.0), 1.0)
	var w := Game.world
	var grupos := {"nada": []}
	for n: MultiMeshInstance3D in w.find_children("*", "MultiMeshInstance3D", true, false):
		var id := "árvores" if n.get_parent() == w.forest else String(n.get_meta("mato", "outros"))
		if n.get_parent() == w.forest:
			for k: Dictionary in w.forest.kinds.values():
				if n.multimesh in [k.shadow_bark, k.shadow_leaf]:
					id = "sombra das árvores"
				elif n.multimesh == k.far:
					id = "árvores longe"
		grupos.get_or_add(id, []).append(n)
	var mede := func() -> float:
		var ms := []
		for f in 24:
			await get_tree().process_frame
			ms.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		ms.sort()
		return ms[12]
	for id: String in grupos:
		var vista: float = await mede.call()
		for n: Node3D in grupos[id]:
			n.visible = false
		var sem: float = await mede.call()
		for n: Node3D in grupos[id]:
			n.visible = true
		print("MEDIDA %-20s %5.1f ms de %.1f" % [id, vista - sem, vista])


## O que se vê da metralhadora: olhando para a proa, a câmera não pode ficar por cima da cabine.
func _mira() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var b := Game.world.rio.ours
	var gunner: Operative = null
	for s in b.crew():
		if b.role(s.seat) == "arma":
			gunner = s
	if gunner == null:
		print("  este barco não tem metralhadora")
		return
	Game.switch_to(gunner)
	for a: Array in [["proa", 0.0], ["bochecha", 0.8], ["lado", 1.3]]:
		for i in 40:
			Game.camera.yaw = b._yaw + a[1]
			Game.camera.pitch = -0.04
			await get_tree().process_frame
		var eye := b.frame.global_transform.affine_inverse() * Game.camera.cam.global_position
		check("para a %s, a câmera não entra na cabine" % a[0], not b.spec.has("tight") or eye.z < -0.60 or absf(eye.x) > 1.0, eye)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/barco_mira_%s.png" % a[0])


## Correndo pelo rio, com a esteira, e o que há no caminho.
func _corre() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var b := Game.world.rio.ours
	Game.switch_to(b.seats[2]) # o Líder pilota
	await wait(11.0)
	Game.switch_to(b.seats[0])
	Game.camera.yaw = b._yaw
	Input.action_press("forward")
	Input.action_press("right")
	await wait(0.9)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/barco_c1.png")
	Input.action_release("right")
	var f := b.forward()
	var r := f.cross(Vector3.UP)
	var p := b.global_position
	await _shoot("c2", p + f * 13.0 + r * 9.0 + Vector3.UP * 2.6, p + f * 2.0 + Vector3.UP * 0.7, 0.02)
	f = b.forward()
	r = f.cross(Vector3.UP)
	p = b.global_position
	await _shoot("c2b", p - f * 11.0 + r * 5.0 + Vector3.UP * 2.8, p + f * 3.0 + Vector3.UP * 0.5, 0.02)
	Input.action_release("left")
	Input.action_release("forward")
	b.set_physics_process(false)
	var k := 3
	for id: String in ["tronqueira", "pesqueiro", "canoa", "barreira"]:
		for t: Array in Rio.things:
			if t[0] == id:
				await _shoot("c%d" % k, Vector3(t[1].x + 8.0, 2.6, t[1].y + 9.0), Vector3(t[1].x, 0.2, t[1].y))
				k += 1
				break
	for id: String in Rio.ports:
		var q: Dictionary = Rio.ports[id]
		var mid: Vector2 = q.shore + q.dir * 3.0
		await _shoot("p_" + id, Vector3(mid.x + q.side.x * 9.0 + q.dir.x * 2.0, 2.4, mid.y + q.side.y * 9.0 + q.dir.y * 2.0), Vector3(mid.x, 0.0, mid.y))


## Milissegundos por quadro correndo pelo rio, com a janela aberta.
func _mede() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var b := Game.world.rio.ours
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	Game.switch_to(b.seats[2])
	await wait(4.0)
	for part in 6:
		var gpu := 0.0
		var cpu := 0.0
		var t0 := Time.get_ticks_usec()
		var n := 0
		while Time.get_ticks_usec() - t0 < 5000000:
			await get_tree().process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
			n += 1
		print("  %s  quadro %.1f ms  placa %.1f ms  desenho %.1f ms  chamadas %d  triângulos %d mil" % [b.global_position.round(), (Time.get_ticks_usec() - t0) / 1000.0 / n, gpu / n, cpu / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


## O peso de cada parte da cena, com o barco parado no meio do rio.
func _peso() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var b := Game.world.rio.ours if Game.world.rio else null
	if b:
		var n := Rio.line.size() * 0.45
		var at := Rio.along(n)
		var h := Rio.heading(n)
		b.global_position = Vector3(at.x, Relief.WATER, at.y)
		b._yaw = atan2(-h.x, -h.y)
		b.moored = true
		b._rope = []
		Game.camera.yaw = b._yaw
	await wait(1.0)
	var w := Game.world
	var sun: DirectionalLight3D = w.find_children("*", "DirectionalLight3D", true, false)[0]
	var sets := {"nada": [], "água": get_tree().get_nodes_in_group("cheia"), "floresta": [w.forest], "capim": [w.grass], "gramíneas e moitas": w.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D), "barco": [b] if b else []}
	for round_ in 2:
		for k: String in sets:
			for n: Node3D in sets[k]:
				n.visible = false
			await _gpu("sem " + k)
			for n: Node3D in sets[k]:
				n.visible = true
		sun.shadow_enabled = false
		await _gpu("sem sombra")
		sun.shadow_enabled = true


func _gpu(what: String) -> void:
	for i in 12:
		await get_tree().process_frame
	var all := []
	for i in 40:
		await get_tree().process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	all.sort()
	print("  %-24s placa %.1f ms" % [what, all[20]])


## A cena de abertura das fases em que se chega pelo rio, e a carta do lugar.
func _abre() -> void:
	Game.skip = false
	Game.world.insertion()
	for k in 4:
		await wait([0.35, 1.5, 1.6, 2.2][k])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/abre_%d.png" % k)
	main.open_field_map()
	await get_tree().create_timer(0.6, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/abre_mapa.png")
	get_tree().paused = false


## A lancha deles: emparelhada, com a tripulação caindo, explodindo e afundando.
func _afunda() -> void:
	var b := Game.world.rio.ours
	var n := Rio.near(Vector2(b.global_position.x, b.global_position.z)).y + 18.0
	var h := Rio.heading(n)
	var at := Rio.way(n)
	b.moored = false
	b._rope = []
	b.global_position = Vector3(at.x, Relief.WATER, at.y)
	b._yaw = atan2(-h.x, -h.y)
	var foe: Boat = Game.world.rio.send(n + 3.0, 1.0, Boat.Duty.CHASE, 3)
	check("a lancha deles entra na água com três", foe != null and foe.crew().size() == 3)
	foe.global_position += Vector3(-h.y, 0, h.x) * 5.0
	for e: Enemy in foe.crew():
		e.hp = 9999.0
	await wait(1.2)
	var pics := DisplayServer.get_name() != "headless"
	var snap := func(name_: String) -> void:
		if pics:
			var f := foe.forward()
			await _shoot(name_, foe.global_position + f * 8.0 + f.cross(Vector3.UP) * 6.5 + Vector3.UP * 2.6, foe.global_position + Vector3.UP * 0.8, 0.02)
	await snap.call("a1")
	var gunner: Enemy = foe.seats[1]
	gunner.hp = 1.0
	gunner.hurt(50.0, b.global_position)
	await wait(0.35)
	await snap.call("a2")
	check("quem morre cai do barco", gunner.dead and gunner.mount == null and foe.seats[1] == null)
	foe.struck(5000.0, foe.global_position)
	await wait(0.25)
	await snap.call("a3")
	check("casco no fim: explode com todos", foe.sunk and Game.vehicles.has(foe))
	await wait(4.0)
	if is_instance_valid(foe):
		await snap.call("a4")
	await wait(10.5)
	check("e some no fundo", not is_instance_valid(foe) or not Game.vehicles.has(foe))
	b.struck(99999.0, b.global_position)
	check("o casco da equipe zera sem afundar", b.hull == 0.0 and not b.sunk)


## O companheiro leva o barco até o trapiche deles.
func _ida() -> void:
	var b := Game.world.rio.ours
	check("equipe a bordo", b.crew().size() == 3, b.crew().size())
	Game.switch_to(b.seats[2]) # outro no leme: quem pilota é o Líder
	var t := 0.0
	var slow := 0.0
	var dock: Vector2 = Rio.ports.norte.head
	while t < 120.0 and not (b.docked() and dock.distance_to(Vector2(b.global_position.x, b.global_position.z)) < 7.0):
		await wait(0.5)
		t += 0.5
		slow = slow + 0.5 if absf(b.speed) < 0.6 else 0.0
		if fmod(t, 10.0) < 0.4:
			print("  %3.0f s  %s  %.1f m/s  casco %d  inimigos %d" % [t, b.global_position.round(), b.speed, b.hull, Game.enemies.filter(func(e: Enemy) -> bool: return not e.dead).size()])
			for v in Game.vehicles:
				if v is Boat and v != b:
					print("       lancha deles %s %.1f m/s  tarefa %d  casco %d  %s" % [v.global_position.round(), v.speed, v.duty, v.hull, v.crew().map(func(e: Enemy) -> String: return "%d/%.1f" % [e.state, e.detect])])
		if Game.phase == Game.Phase.ENDED:
			break
	check("o companheiro leva a lancha ao trapiche", b.docked() and dock.distance_to(Vector2(b.global_position.x, b.global_position.z)) < 7.0, "%.0f s, %s" % [t, b.global_position])


func _bordo() -> void:
	var b := Game.world.rio.ours
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()
	check("três a bordo", b.crew().size() == 3)
	Input.action_press("forward")
	await wait(6.0)
	check("o Líder acelera", b.speed > 8.0, b.speed)
	Input.action_release("forward")
	var gunner := b.seats[1] as Operative
	Game.switch_to(gunner)
	check("trocar de personagem não troca de lugar", gunner.seat == 1 and Game.player == gunner)
	await wait(3.0)
	check("o companheiro segue no leme", b.speed > 6.0, b.speed)
	check("e a metralhadora está livre para virar", b.role(1) == "arma" and b.has_gun() or b.role(1) == "tiro")
	# tiro com a arma do barco
	var foe := Game.world.spawn_enemy(Vector3(b.global_position.x, 0, b.global_position.z) + b.forward() * 30.0, [] as Array[Vector3])
	foe.rooted = true
	b.moored = true
	await wait(1.0)
	for i in 240:
		if not foe.dead:
			foe.global_position = b.global_position + b.forward() * 26.0 + Vector3.UP * 0.4
		if b.role(1) == "arma":
			b.fire(gunner, foe.chest())
		else:
			b.want_aim(1, foe.chest())
			if b.loose(1) and b.facing(1, foe.chest()) and gunner.can_fire():
				gunner._shoot(foe.chest(), 0.3)
		await get_tree().physics_frame
		if foe.dead:
			break
	check("quem não pilota acerta de bordo", foe.dead, foe.hp)
	# quem atira do convés se levanta, e depois se senta
	var third := b.seats[2] as Operative
	for i in 60:
		b.want_aim(2, b.global_position - b.forward() * 30.0 + Vector3.UP)
		await get_tree().physics_frame
	check("quem está no banco se levanta e se vira para trás", b.loose(2) and b.facing(2, b.global_position - b.forward() * 30.0))
	Game.alarm = false
	await wait(6.0)
	check("e volta a se sentar", not b.loose(2) and not third.rig.ride.is_empty())
	# caído a bordo: fica no barco, outro pilota, e alguém o reanima
	b.moored = false
	var pilot := b.seats[0] as Operative
	pilot.hurt(9999.0, b.global_position + Vector3(9, 0, 0))
	await wait(3.0)
	check("caído, continua a bordo", pilot.downed and pilot.mount == b)
	check("outro assume o leme", b.driver() != null and b.driver() != pilot, b.driver())
	var medic := Game.player
	if medic == pilot or not medic.active():
		medic = b.seats.filter(func(s: Soldier) -> bool: return s is Operative and s.active())[0]
		Game.switch_to(medic)
	Input.action_press("interact")
	await wait(3.6)
	Input.action_release("interact")
	check("reanimado a bordo", pilot.active(), pilot.hp)
	# descer no trapiche
	var q := Rio.berth("norte", b.spec.beam)
	b.global_position = q[0]
	b._yaw = q[1]
	b.speed = 0.0
	b.moored = true
	await wait(0.5)
	b.leave(Game.player)
	await wait(6.0)
	check("todos descem no trapiche", b.crew().is_empty(), b.crew().size())
	for o in Game.squad:
		check("%s fica em pé fora da água" % o.id, o.mount == null and o.global_position.y > Relief.WATER - 0.9 and Rio.stand(o.global_position), o.global_position)
	b.mount(Game.player, 0)
	await wait(9.0)
	check("e todos voltam a subir", b.crew().size() == 3, b.crew().size())


## Dá para ir a pé da clareira de cada porto até a cabeça do trapiche?
func _malha() -> void:
	var map := get_viewport().find_world_3d().navigation_map
	await wait(1.0)
	for id: String in Rio.ports:
		var p: Dictionary = Rio.ports[id]
		if p.raft:
			continue
		for k in 13:
			var q: Vector2 = p.shore + p.dir * (k - 5.0)
			var at := Vector3(q.x, 0, q.y)
			at.y = Vehicle.height(at)
			var on := NavigationServer3D.map_get_closest_point(map, at)
			print("      %s %+d m  chão %.2f  tábua %.2f  malha a %.2f m, altura %.2f" % [id, k - 5, Relief.at(at.x, at.z), Rio.deck(at), Game.flat_dist(on, at), on.y])
		var head := Vector3(p.head.x, Relief.WATER + Rio.DECK, p.head.y)
		var from := Game.on_nav(Vector3(p.clearing.x, 0, p.clearing.y))
		var way := NavigationServer3D.map_get_path(map, from, head, true)
		check("da clareira ao trapiche do %s" % id, not way.is_empty() and Game.flat_dist(way[-1], head) < 1.0, way[-1] if way else "sem caminho")


## Cumprido o objetivo, corre para a lancha, foge com os outros atirando, desce e embarca no helicóptero.
func _fuga() -> void:
	var b := Game.world.rio.ours
	var n: Vector2 = Rio.ports.norte.land
	for e in Game.enemies.duplicate():
		if e.mount == null and not e.rooted:
			Game.enemies.erase(e)
			e.queue_free()
	if World.mission.barco == "ida_volta": # o barco já ficou no trapiche deles
		var q := Rio.berth("norte", b.spec.beam, Vector2(0, 1))
		b.global_position = q[0]
		b._yaw = q[1]
		for i in b.seats.size():
			if b.seats[i]:
				b.seats[i].mount = null
				b.seats[i].rig.stand()
				b.seats[i] = null
	var k := 0
	for o in Game.squad:
		var at := Vector3(n.x + k * 1.2 - 1.2, 0, n.y - 7.0 - k)
		o.global_position = at + Vector3.UP * (Vehicle.height(at) + 0.1)
		o.on_nav_reset()
		k += 1
	Game.phase = Game.Phase.DATA
	Game.stage = Missions.goals(World.mission).size() - 1
	if Game.world.hostage:
		Game.world.hostage.release()
		await wait(1.2)
		Game.world.hostage.global_position = Vector3(n.x, Vehicle.height(Vector3(n.x, 0, n.y - 9.0)) + 0.1, n.y - 9.0)
	if Game.phase != Game.Phase.EXTRACT:
		Game.leave("Feito!")
	Game.raise_alarm()
	check("o objetivo manda para a lancha", Game.river_leg() == "lancha" and Game.flat_dist(Game.objective_pos(), b.global_position) < 1.0, Game.objective_text())
	await wait(1.0)
	var t := 0.0
	var step := ""
	var still := 0.0
	var spot := Vector3.ZERO
	var most := 0
	var sunk := 0
	while Game.phase != Game.Phase.ENDED and t < 200.0:
		await wait(0.1)
		t += 0.1
		still = still + 0.1 if spot.distance_to(Game.player.global_position) < 2.0 and not Game.flying and not Game.boarding and not Game.in_extraction(Game.player) else 0.0
		spot = Game.player.global_position if still == 0.0 else spot
		if still > 30.0:
			print("  parado há 22 s: desisto")
			for o in Game.squad:
				if o.mount == null:
					var ride := Game.ride_for(o)
					var to: Vector3 = b.meet(ride[1], o) if ride else Vector3.ZERO
					print("      %s em %s vel %s quer %s lugar %s ponto %s malha %s caminho %s alvo %s parede %s bate em %s" % [o.id, o.global_position, o.velocity, o._want, ride, to, Game.on_nav(to), o._path, o._target, o.is_on_wall(), o.get_last_slide_collision().get_collider() if o.get_last_slide_collision() else null])
			break
		if fmod(t, 12.0) < 0.1:
			print("      %3.0f s  %s %.0f m/s  %s" % [t, Vector2(b.global_position.x, b.global_position.z).round(), b.speed, Game.crew().map(func(s: Soldier) -> String: return "%s %s lugar %d hop %.1f %s" % ["no barco" if s.mount == b else ("vem" if s._pending else "a pé"), s.global_position.round(), s.seat, s._hop, "" if s.active() else "CAIDO"])])
		var me := Game.player
		if DisplayServer.get_name() != "headless" and me.mount == b and fmod(t, 7.0) < 0.1: # fotos da perseguição, como o jogador vê
			var near: Enemy = null
			for e in Game.enemies:
				if not e.dead and e.mount and (near == null or e.global_position.distance_to(me.global_position) < near.global_position.distance_to(me.global_position)):
					near = e
			if near:
				var d := near.global_position - Game.camera.eye()
				Game.camera.yaw = atan2(-d.x, -d.z)
				Game.camera.pitch = -0.06
			await wait(0.35)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/fuga_%02d.png" % int(t))
		var foes := Game.vehicles.filter(func(v: Vehicle) -> bool: return v is Boat and v != b)
		most = maxi(most, foes.filter(func(v: Boat) -> bool: return v.hostile()).size())
		for v: Boat in foes:
			if v.sunk and not v.has_meta("conta"):
				v.set_meta("conta", true)
				sunk += 1
		var now := "voo" if Game.flying else ("%s %s" % [Game.objective_text(), "a bordo" if me.mount else "a pé"])
		if now != step:
			step = now
			print("  %3.0f s  %s  casco %d  equipe %s" % [t, step, b.hull, Game.squad.map(func(o: Operative) -> int: return roundi(o.hp))])
		if me.mount is Boat:
			Input.action_release("forward")
			Marujo.act(b)
			continue
		if me._pending or me._hop > 0.0 or me.mount or not me.active():
			Input.action_release("forward")
			continue
		var to := b.global_position if Game.river_leg() == "lancha" else (Game.heli.door() if Game.boarding else World.EXTRACTION)
		if Game.river_leg() == "lancha" and Game.flat_dist(to, me.global_position) < Vehicle.REACH + 0.6:
			b.mount(me, 0)
			continue
		if Game.boarding and Game.flat_dist(to, me.global_position) < Heli.REACH:
			Game.heli.take(me)
			continue
		var dir := me._nav_dir(Game.on_nav(to))
		if dir == Vector3.ZERO or Game.flat_dist(to, me.global_position) < 4.0:
			dir = (to - me.global_position) * Vector3(1, 0, 1)
		if Game.boarding and Game.flat_dist(Game.heli.global_position, me.global_position) < 9.6: # a malha não sabe do helicóptero
			dir = (Game.heli.round_to_door(me.global_position) - me.global_position) * Vector3(1, 0, 1)
		if Game.flat_dist(to, me.global_position) < 1.2:
			Input.action_release("forward")
		else:
			Game.camera.yaw = atan2(-dir.x, -dir.z)
			Input.action_press("forward")
			Input.action_press("run")
	Input.action_release("run")
	print("  lanchas ao mesmo tempo %d, afundadas %d, abatidos %d, casco %d" % [most, sunk, Game.kills, b.hull])
	check("missão cumprida pelo rio", Game.victory, "%.0f s: %s" % [t, Game.end_text])
	check("as lanchas deles perseguiram", most > 0, most)


## Pedra da encosta solta no ar: em cada uma, o vão entre a borda de baixo do desenho e o chão. Com janela, fotografa três da beira.
func _pedras() -> void:
	var worst := 0.0
	var where := Vector3.ZERO
	var loose := 0
	var total := 0
	for r: Dictionary in Game.world.breaks.recs:
		if r.kind != "pedra" or not r.get("node") or r.pos.z < 20.0:
			continue
		total += 1
		var gap := _under(r.node)
		if gap > 0.12:
			loose += 1
		if gap > worst:
			worst = gap
			where = r.pos
	check("nenhuma pedra da encosta fica no ar", loose == 0, "%d de %d; a pior, %.2f m em %s" % [loose, total, worst, where])
	if DisplayServer.get_name() == "headless":
		return
	var k := 0
	for r: Dictionary in Game.world.breaks.recs: # três rochedos da beira do rio, vistos de quem está na água
		if k < 3 and r.kind == "pedra" and r.get("node") and r.node.scale.x > 1.4 and Rio.inside(Vector2(r.pos.x, r.pos.z)) > -14.0:
			k += 1
			var n := Relief.normal(r.pos.x, r.pos.z, 2.5)
			await _shoot("pedra_%d" % k, r.pos + Vector3(n.x, 0, n.z).normalized().rotated(Vector3.UP, 0.5) * 7.0 + Vector3.UP * 1.6, r.pos + Vector3.UP * 0.5)


## O maior vão, em volta, entre o desenho e o chão: em cada um dos oito lados, o ponto mais baixo da casca contra o relevo.
func _under(node: Node3D) -> float:
	var low := []
	low.resize(8)
	low.fill(INF)
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for v: Vector3 in m.mesh.get_faces():
			var p := m.global_transform * v
			var d := p - node.global_position
			if Vector2(d.x, d.z).length() < 0.35 * node.scale.x:
				continue
			var k := int(floorf((atan2(d.z, d.x) + PI) / TAU * 7.999))
			low[k] = minf(low[k], p.y - Relief.at(p.x, p.z))
	return low.filter(func(x: float) -> bool: return x < INF).reduce(func(a: float, x: float) -> float: return maxf(a, x), 0.0)
