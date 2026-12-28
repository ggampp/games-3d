extends Node
## O corpo novo no jogo de verdade: o jogador anda, corre, mira, agacha, atira, recarrega, leva tiro,
## cai e é reanimado na trilha da missão 1, e o teste mede o que se vê e quanto custa.
## godot --headless --fixed-fps 60 --path . res://tests/passada.tscn [-- antigo lider|batedora|pesado filme]
## `antigo` mede o andar calculado, para comparar. Com `--write-movie x.avi` e `filme`, grava de lado.

const STEPS := [ # nome, segundos, teclas, mira para (graus), rumo da câmera (graus)
	["parado", 1.2, [], 0.0], ["andando", 2.2, ["forward"], 0.0], ["correndo", 2.4, ["forward", "run"], 0.0], ["freando", 1.0, [], 0.0],
	["meia-volta", 1.6, ["back"], 0.0], ["anda de lado", 1.4, ["right"], 0.0], ["para", 0.8, [], 0.0],
	["mirando", 1.0, ["aim"], 0.0], ["mira andando", 1.4, ["aim", "forward"], 0.0], ["mira de lado", 1.4, ["aim", "left"], 0.0], ["mira de ré", 1.4, ["aim", "back"], 0.0],
	["atira andando", 1.2, ["fire", "right"], 0.0], ["gira mirando", 1.6, ["aim"], 170.0], ["recarrega", 2.4, ["reload", "forward"], 170.0],
	["agacha", 1.2, ["crouch"], 170.0], ["agachado anda", 1.8, ["forward"], 170.0], ["levanta", 1.0, ["crouch"], 170.0],
	["leva tiro", 1.0, [], 170.0], ["cai", 1.8, [], 170.0], ["reanimado", 4.0, [], 170.0], ["anda depois", 1.6, ["forward"], 170.0]]

var fails := 0
var film := false
var past_tip := [false, false]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	film = "filme" in args
	Passada.on = "antigo" not in args
	seed(4)
	Arsenal.file = "user://arsenal_teste.cfg"
	Missions.file = "user://progresso_teste.cfg"
	(load("res://scripts/main.gd") as GDScript).set("mode", "campo" if film else "missao") # o campo de tiro é aberto: dá para filmar
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	while not main._to_split.is_empty():
		await get_tree().process_frame
	main.play()
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()
	for i in 3: # quem anda é o escolhido
		if Game.squad[i].id in args and Game.squad[i] != Game.player:
			Game.switch_to(Game.squad[i])
	var p := Game.player
	p.global_position = clearing(p) if not film else p.global_position + Vector3(0, 0, 0.0)
	p.rotation.y = 0.0
	for o in Game.squad:
		if o != p:
			o.global_position = Game.on_nav(Vector3(6, 0, 96)) if not film else p.global_position + Vector3(0, 0, 14)
			o.hold_pos = o.global_position
	Game.camera.yaw = 0.0
	Game.camera.pitch = -0.05
	var eye: Camera3D
	if film:
		eye = Camera3D.new()
		eye.fov = 40.0
		add_child(eye)
		eye.make_current()
	for t in 30:
		await get_tree().physics_frame
	var yaw := 0.0
	var all := {}
	for step: Array in STEPS:
		var name: String = step[0]
		for k: String in step[2]:
			Input.action_press(k)
		if name == "leva tiro":
			p.hurt(12.0, p.global_position + p.global_basis.x * 6.0)
			p._jolt(30.0, p.global_position + p.global_basis.x * 6.0)
		if name == "cai":
			p._jolt(40.0, p.global_position - p.global_basis.z * 5.0)
			p.hurt(9999.0, p.global_position - p.global_basis.z * 5.0)
		if name == "reanimado":
			p.revive()
		var o := {"slip": 0.0, "slips": 0, "hover": 0.0, "dig": 0.0, "torso": 0.0, "knee": 0.0, "hand": 0.0, "us": 0.0}
		var past := []
		var held := [0, 0]
		var last := [Vector3.ZERO, Vector3.ZERO]
		for t in int(float(step[1]) * 60):
			if t == 2:
				for k: String in ["reload", "crouch"]:
					Input.action_release(k)
			yaw = lerp_angle(yaw, deg_to_rad(step[3]), 0.12)
			Game.camera.yaw = yaw
			await get_tree().physics_frame
			if not film:
				await get_tree().process_frame
			measure(p, o, past, held, last)
			if eye:
				var at := p.global_position + Vector3.UP * 0.95
				eye.look_at_from_position(at + Vector3(4.6, 0.7, -1.2), at)
		for k: String in step[2]:
			Input.action_release(k)
		print("  %-15s desliza %5.1f mm (%d quadros) | sola %4.0f acima %4.0f dentro | tranco tronco %4.0f joelho %4.0f mão %4.0f | v %.1f %s" % [name, o.slip, o.slips, o.hover, o.dig, o.torso, o.knee, o.hand, Vector2(p.velocity.x, p.velocity.z).length(), "novo" if p.rig.captured else "antigo"])
		all[name] = o
		if Passada.on and p == Game.player: # caído, o comando passa a outro
			check(name + ": o corpo novo está ligado", p.rig.captured or p.rig.rag != null)
	if "custo" in args:
		cost(p)
	check("terminou de pé, fora do chão", film or p.rig.rag == null and p.rig._joints[4].y > 1.3)
	for j in p.rig.sk.get_bone_count():
		if not p.rig.sk.get_bone_pose(j).is_finite():
			check("pose válida", false)
			break
	print("QA passada ", fails == 0)
	get_tree().quit(1 if fails else 0)


## Milésimos de milissegundo por passo, em um soldado: a busca com o apoio, e a montagem do corpo.
func cost(p: Operative) -> void:
	var m: Vector3 = Vector3.FORWARD * 3.4
	for mode: Array in [["corpo novo, andando", true, false], ["corpo novo, mirando", true, true], ["andar calculado", false, false]]:
		var r := p.rig
		if p.pace == null:
			p.pace = Passada.new(r)
		r.captured = mode[1]
		r.matched_pose = {}
		r.rifle_pose = {}
		var a := 0
		var b := 0
		var top := 0
		for t in 600:
			var want := (m * (0.65 if mode[2] else 1.0)).rotated(Vector3.UP, floorf(t / 90.0) * 1.1)
			p.pace.m.velocity = p.pace.m.velocity.lerp(want, 0.118)
			p.pace.m.aiming = mode[2]
			p.pace.m.yaw = lerp_angle(p.pace.m.yaw, atan2(-want.x, -want.z), 0.16)
			var t0 := Time.get_ticks_usec()
			if mode[1]:
				p.pace.step(want)
			var t1 := Time.get_ticks_usec()
			r.update(1.0 / 60, Vector3.FORWARD * want.length(), false, mode[2], 0.0, false)
			var t2 := Time.get_ticks_usec()
			a += t1 - t0
			b += t2 - t1
			top = maxi(top, t2 - t0)
		print("custo, %s: busca e apoio %d us, corpo %d us, pior passo %d us" % [mode[0], a / 600, b / 600, top])


## Um lugar sem nada por perto: 13 m livres em oito direções.
func clearing(p: Operative) -> Vector3:
	var best := Vector3.ZERO
	var most := -1.0
	for i in 400:
		var at := Game.on_nav(Vector3(randf_range(-30, 30), 0, randf_range(45, 110))) + Vector3.UP * 0.25
		var free := 0.0
		for k in 8:
			var way := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4) * 13.0
			var c := KinematicCollision3D.new()
			free += 13.0 if not p.test_move(Transform3D(Basis.IDENTITY, at), way + Vector3.UP * 0.5, c) else c.get_travel().length()
		if free > most:
			most = free
			best = at
	print("lugar ", best, " livre em média ", most / 8.0, " m")
	return best


func check(label: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("FALHA ", label)


## O que se vê: pé que desliza, flutua ou afunda, e trancos de um quadro para o outro.
func measure(p: Operative, o: Dictionary, past: Array, held: Array, last: Array) -> void:
	var r := p.rig
	if r.rag or r._joints.size() < 13:
		past.clear()
		return
	for i in 2:
		var foot: Basis = r._turns[["LeftFoot", "RightFoot"][i]]
		var at: Vector3 = r.global_transform * (r._joints[11 + i] + foot * (r.ball_at if r.heel[i] > 0.02 else r.sole_at))
		var h := at.y - Ragdoll.ground(at, true)
		o.dig = maxf(o.dig, -h * 1000)
		var tip: bool = r.heel[i] > 0.02 # apoiado na ponta, o ponto medido é outro
		held[i] = held[i] + 1 if h < 0.006 and tip == past_tip[i] and (r.matched_pose.is_empty() or r.matched_pose.feet[i].down) else 0
		past_tip[i] = tip
		if held[i] > 3:
			var d := Vector2(at.x - last[i].x, at.z - last[i].z).length() * 1000
			o.slip = maxf(o.slip, d)
			o.slips += int(d > 8.0)
		last[i] = at
	var low := INF
	for i in 2:
		var at: Vector3 = r.global_transform * (r._joints[11 + i] + (r._turns[["LeftFoot", "RightFoot"][i]] as Basis) * r.sole_at)
		low = minf(low, at.y - Ragdoll.ground(at, true))
	if Vector2(p.velocity.x, p.velocity.z).length() < 4.0: # correndo, há voo
		o.hover = maxf(o.hover, low * 1000)
	var now := [r.global_transform * r.torso.position, r.global_transform * r._joints[9], r.global_transform * r._joints[10], r.global_transform * r._joints[7], r.global_transform * r._joints[8]]
	past.append(now)
	if past.size() > 3:
		past.pop_front()
	if past.size() == 3:
		for k in 5:
			var j: float = (past[2][k] - 2.0 * past[1][k] + past[0][k]).length() * 1000
			var key: String = ["torso", "knee", "knee", "hand", "hand"][k]
			o[key] = maxf(o[key], j)
