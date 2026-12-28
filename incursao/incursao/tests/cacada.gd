extends Node
## A caçada: depois do alarme não param de chegar inimigos, até a equipe entrar na clareira. Confere de onde
## saem, quantos ficam vivos, o que é recolhido e quanto custa pôr cada um em cena.
## godot --headless --fixed-fps 60 --path . res://tests/cacada.tscn -- 8 [estrada|calada]

var fails := 0


func _ready() -> void:
	seed(3)
	var args := Array(OS.get_cmdline_user_args())
	Missions.file = "user://progresso_cacada_%s.cfg" % "_".join(args)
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
	for o in Game.squad: # aqui ninguém morre: o que se mede é quem chega
		o.hp = 1e9
		o.max_hp = 1e9
	for e in Game.enemies.duplicate(): # só interessa quem vem depois
		Game.enemies.erase(e)
		e.queue_free()
	Game.boss = null
	var pace := Missions.pace(World.mission)
	print(World.mission.name, " ", pace, ", extração a %d m do acampamento" % Game.flat_dist(World.CAMP, World.EXTRACTION))
	Game.phase = Game.Phase.EXTRACT
	if "calada" in args:
		await _quiet()
	else:
		await _chase("estrada" in args, pace)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


## Saiu sem ninguém ver: o alarme toca sozinho pouco depois.
func _quiet() -> void:
	place(Game.on_nav(World.CAMP + Vector3(0, 0, 14)))
	await wait(Game.QUIET_SECS - 3.0)
	check("quem sai em silêncio tem uns segundos", not Game.alarm)
	await wait(5.0)
	check("depois dão pela falta", Game.alarm)


func _chase(road: bool, pace: Dictionary) -> void:
	var spot := Game.on_nav(World.CAMP + Vector3(0, 0, 30))
	if road:
		var p := Road.line[int(Road.line.size() * 0.72)]
		spot = Relief.on(Vector3(p.x, 0, p.y), 0.1)
	place(spot)
	Game.alarm = true
	Game.hunt_t = 0.5
	var seen := {}
	var close := INF
	var visible_ := 0
	var most := 0
	var rode := 0
	var slow := 0.0
	var apart: Array[float] = []
	var waves := {} ## onda -> quantos vieram nela
	var steps := 0
	while steps < 60 * 95:
		steps += 1
		var before := Game.enemies.size()
		var t0 := Time.get_ticks_usec()
		await get_tree().physics_frame
		if Game.enemies.size() > before:
			slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
		for e in Game.enemies:
			if not seen.has(e):
				seen[e] = steps
				waves[Game.escape_waves] = waves.get(Game.escape_waves, 0) + 1
				close = minf(close, Game.flat_dist(e.global_position, Game.player.global_position))
				rode += 1 if e.mount else 0
				var eye := Game.camera.eye()
				var d := e.head() - eye
				visible_ += 1 if d.length() < 90.0 and d.normalized().dot(Game.camera.look_dir()) > 0.6 and Game.can_see(eye, e.head()) else 0
		if steps % 30 == 0: # quem ainda vem correndo: a que distância está o mais próximo dele
			var far := Game.enemies.filter(func(e: Enemy) -> bool: return e.hunter and not e.dead and e.mount == null and Game.flat_dist(e.global_position, Game.player.global_position) > 18.0)
			for e: Enemy in far:
				var gap := INF
				for o: Enemy in far:
					if o != e:
						gap = minf(gap, Game.flat_dist(o.global_position, e.global_position))
				if gap < INF:
					apart.append(gap)
		most = maxi(most, Game.enemies.filter(func(e: Enemy) -> bool: return not e.dead).size())
		if steps % 900 == 0: # de quinze em quinze segundos, os que chegaram morrem
			for e in Game.enemies.duplicate():
				if not e.dead and Game.flat_dist(e.global_position, Game.player.global_position) < 40.0:
					e.hurt(9999.0, Game.player.global_position)
	check("não param de chegar", Game.hunts >= 3, "%d grupos, %d inimigos em %d s, %d de motor" % [Game.hunts, seen.size(), steps / 60, rode])
	check("surgem longe e fora da vista", close > 36.0 and visible_ == 0, "o mais perto a %d m, %d à vista" % [close, visible_])
	var full := range(1, Game.escape_waves + (0 if Game._coming or Game._due else 1)) # a última pode estar no meio
	check("cada onda traz um a mais, a partir de 4", full.size() >= 3 and full.all(func(w: int) -> bool: return waves.get(w, 0) == 3 + w), waves)
	apart.sort()
	if apart:
		print("a caminho, o vizinho mais próximo está a %.1f m na mediana; a menos de 2 m em %d%% das vezes" % [apart[apart.size() / 2], 100 * apart.filter(func(x: float) -> bool: return x < 2.0).size() / apart.size()])
	check("nunca passam do limite", most <= Game.ESCAPE_CROWD, [most, Game.ESCAPE_CROWD])
	if road:
		check("na estrada vêm de motor", rode > 0, rode)
	var foes := Game.enemies.filter(func(e: Enemy) -> bool: return not e.dead)
	print("quadro em que um surge: até %.1f ms" % slow)
	for k in 30: # corpos demais
		var e: Enemy = Game.world.hunter(Relief.on(spot + Vector3(40.0 + k % 5, 0, k % 6), 0.1))
		e.hurt(9999.0, spot)
	Game.camera.yaw = PI * 0.5
	place(Game.on_nav(spot + Vector3(-12, 0, 0)))
	await wait(1.0)
	Game.world.tidy()
	var dead := Game.enemies.filter(func(e: Enemy) -> bool: return e.dead).size()
	check("os corpos antigos são recolhidos", dead <= 30, dead)
	var saved: Hostage = Game.world.hostage
	if saved:
		saved.release()
		saved.global_position = Relief.on(World.EXTRACTION, 0.1)
	place(Relief.on(World.EXTRACTION + Vector3(2, 0, 2), 0.1))
	await wait(0.5)
	check("na clareira o helicóptero é chamado", Game.extract_left < Game.EXTRACT_TIME)
	var n := Game.hunts
	Game.hunt_t = 0.0
	await wait(3.0)
	check("e aí ninguém mais vem", Game.hunts == n, [n, Game.hunts, foes.size()])


func place(at: Vector3) -> void:
	for k in 3:
		var o := Game.squad[k]
		o.global_position = Relief.on(at + Vector3(k * 1.2 - 1.2, 0, 0), 0.1)
		o.hold_pos = o.global_position
	Game.camera.snap()


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
