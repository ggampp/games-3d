extends Node
## Seis pessoas paradas lado a lado, na base: ninguém pode se mover em compasso com outro nem repetir o
## próprio movimento, e os pés não escorregam. Também confere quem está ajoelhado e quem está sentado.
## godot --headless --fixed-fps 60 --path . res://tests/parado.tscn [-- filme]   Com `filme` e --write-movie, só grava.

const SECS := 40.0
var fails := 0
var film := false


func _ready() -> void:
	film = "filme" in OS.get_cmdline_user_args()
	seed(4)
	Missions.file = "user://progresso_teste.cfg"
	Arsenal.file = "user://arsenal_teste.cfg"
	Options.file = "user://opcoes_teste.cfg"
	var script: GDScript = load("res://scripts/main.gd")
	script.set("skip_title", true)
	script.set("mode", "base")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.auto = true
	main.hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in 20:
		await get_tree().physics_frame
	var guards := Game.world.get_children().filter(func(n: Node) -> bool: return n is Guard)
	var sat: Array = guards.filter(func(g: Guard) -> bool: return g.bench > 0.0) + [Game.squad[0], Game.squad[2]]
	if not film:
		await _watch("sentados", sat, false)
	var row: Array = [Game.squad[1], guards[0], Game.squad[0], guards[1], Game.squad[2], guards[2]]
	for i in row.size():
		var s: Soldier = row[i]
		if s is Operative:
			(s as Operative).get_up()
		s.set_physics_process(false)
		s.global_position = Vector3(-2.2 + 1.15 * i, 0.05, 14.0)
		s.rotation.y = PI
		s.velocity = Vector3.ZERO
	Game.player = Game.squad[1]
	Game.camera.set_process(false)
	Game.camera.global_position = Vector3(0.7, 1.5, 19.5)
	Game.camera.yaw = 0.0
	if film:
		var eye := Camera3D.new()
		eye.fov = 42.0
		add_child(eye)
		eye.look_at_from_position(Vector3(0.7, 1.25, 20.4), Vector3(0.7, 0.98, 14.0))
		eye.make_current()
		for t in 60 * 16:
			await get_tree().physics_frame
			_step(row, false)
		get_tree().quit()
		return
	await _watch("em pé", row, true)
	await _watch("ajoelhados", row.filter(func(s: Soldier) -> bool: return s is Operative), true, true)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _step(who: Array, low: bool) -> void:
	for s: Soldier in who:
		s.crouching = low
		s._tick(1.0 / 60.0)
		s._move(Vector3.ZERO, 0.0, 1.0 / 60.0)
		s._animate(1.0 / 60.0)


## Guarda o tronco (rumo, inclinação, lado) de cada um a cada passo e compara.
func _watch(name_: String, who: Array, drive: bool, low := false) -> void:
	for t in 150:
		await get_tree().physics_frame
		if drive:
			_step(who, low)
	var curves := who.map(func(_s: Soldier) -> Array: return [[], [], []])
	var slip := 0.0
	var jump := 0.0
	var steps := 0
	var was := {}
	for t in int(SECS * 60):
		await get_tree().physics_frame
		if drive:
			_step(who, low)
		for i in who.size():
			var s: Soldier = who[i]
			var at := s.rig.torso.rotation
			curves[i][0].append(at.y)
			curves[i][1].append(at.x)
			curves[i][2].append(s.rig.torso.position.x)
			if was.has(s):
				jump = maxf(jump, (s.rig.torso.transform * Vector3(0, 0.5, 0)).distance_to(was[s][0]) * 1000.0)
			if drive and s.pace:
				var g: RefCounted = s.pace.support.giro
				var feet := [s.rig._joints[11], s.rig._joints[12]]
				if was.has(s) and g.foot < 0 and was[s][2] < 0:
					for k in 2:
						var far := Vector2(feet[k].x - was[s][1][k].x, feet[k].z - was[s][1][k].z).length() * 1000.0
						if far > 1.0 and "onde" in OS.get_cmdline_user_args():
							print("   %s, pé %d, %.2f s: %.2f mm, calcanhar %.3f, mistura %d, clipe %s, base %s" % [s.rig.kind, k, t / 60.0, far, s.rig.heel[k], s.pace.search.fade, s.pace.search.clips[s.pace.search.clip].name, s.pace.rig.idle.feet[k]])
						slip = maxf(slip, far)
				steps += 1 if was.has(s) and g.foot >= 0 and was[s][2] < 0 else 0
				was[s] = [s.rig.torso.transform * Vector3(0, 0.5, 0), feet, g.foot]
			else:
				was[s] = [s.rig.torso.transform * Vector3(0, 0.5, 0), [], -1]
	var pair := 0.0 # o par mais parecido
	var own := 0.0 # o que mais se repete
	var beat := 0.0
	var wide := [INF, 0.0]
	for i in who.size():
		var big: Array = curves[i][0] if drive else curves[i][1]
		var reach: float = rad_to_deg(big.max() - big.min())
		wide = [minf(wide[0], reach), maxf(wide[1], reach)]
		for j in range(i + 1, who.size()):
			pair = maxf(pair, _match(big, curves[j][0] if drive else curves[j][1], 0))
		var apart := false # movimento lento se parece consigo mesmo logo adiante: só conta depois de mudar e voltar
		for lag in range(12, 60 * 14, 6):
			var c := _match(big, big, lag)
			apart = apart or c < 0.3
			if apart and c > own:
				own = c
				beat = lag / 60.0
	print("%s: par mais parecido %.2f, repetição %.2f a cada %.1f s, tronco varia de %.1f a %.1f graus, passo do tronco até %.1f mm, pé até %.2f mm, %d passinhos" % [name_, pair, own, beat, wide[0], wide[1], jump, slip, steps])
	check(name_ + ": ninguém em compasso com outro", pair < 0.80)
	check(name_ + ": ninguém se repete", own < 0.80)
	check(name_ + ": há movimento", wide[0] > 0.4)
	check(name_ + ": sem tranco", jump < 6.0)
	if drive:
		check(name_ + ": pés presos", slip < 1.0)


## Semelhança de duas curvas, de -1 a 1, com a segunda atrasada `lag` passos.
func _match(a: Array, b: Array, lag: int) -> float:
	var n := a.size() - lag
	var ma := 0.0
	var mb := 0.0
	for i in range(0, n, 3):
		ma += a[i]
		mb += b[i + lag]
	var count := ceili(n / 3.0)
	ma /= count
	mb /= count
	var ab := 0.0
	var aa := 1e-12
	var bb := 1e-12
	for i in range(0, n, 3):
		var x: float = a[i] - ma
		var y: float = b[i + lag] - mb
		ab += x * y
		aa += x * x
		bb += y * y
	return ab / sqrt(aa * bb)


func check(what: String, ok: bool) -> void:
	print("%s  %s" % ["ok   " if ok else "FALHA", what])
	fails += 0 if ok else 1
