extends Node
## Quem anda sozinho: companheiros seguindo o jogador e inimigos em ronda e em combate, na missão 1.
## Mede pé que desliza e tremor em cada um, e quanto custa a tropa inteira por quadro.
## godot --headless --fixed-fps 60 --path . res://tests/tropa.tscn [-- antigo]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Passada.on = "antigo" not in args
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
	var p := Game.player
	var eye: Camera3D
	if "filme" in args: # com --write-movie: acompanha um deles de lado
		eye = Camera3D.new()
		eye.fov = 45.0
		add_child(eye)
		eye.make_current()
	var fails := 0
	for part: Array in [["seguindo", 9.0], ["ronda", 8.0], ["combate", 9.0]]:
		var who: Array = []
		if part[0] == "seguindo":
			for e in Game.enemies:
				e.queue_free()
			Game.enemies.clear()
			who = Game.squad.filter(func(o: Operative) -> bool: return o != p)
		else:
			for i in 4:
				var at := Game.on_nav(p.global_position + Vector3(-5 + i * 3.0, 0, -13.0 - i))
				var e: Enemy = Game.world.spawn_enemy(at, [at, Game.on_nav(at + Vector3(9, 0, 3)), Game.on_nav(at + Vector3(2, 0, -8))] as Array[Vector3])
				who.append(e)
				if part[0] == "combate":
					e.alert(p.global_position)
		var got := {}
		var spent := 0
		var ticks := int(float(part[1]) * 60)
		for t in ticks:
			for o in Game.squad:
				o.hp = o.max_hp
			for e in Game.enemies:
				e.hp = maxf(e.hp, 80.0)
				if part[0] == "ronda": # não o vê
					e.state = Enemy.State.PATROL
			if part[0] == "seguindo": # o jogador anda em zigue-zague, para e volta
				Input.action_press("forward") if t % 300 < 200 else Input.action_release("forward")
				Game.camera.yaw = sin(t * 0.012) * 1.6
			var t0 := Time.get_ticks_usec()
			await get_tree().physics_frame
			spent += Time.get_ticks_usec() - t0
			if eye and is_instance_valid(who[1]):
				var at: Vector3 = who[1].global_position + Vector3.UP * 0.95
				eye.look_at_from_position(at + Vector3(3.6, 0.8, 2.2), at)
			for s: Soldier in who:
				if is_instance_valid(s) and s.active():
					_look(s, got)
		Input.action_release("forward")
		print("%s: %d corpos" % [part[0], who.size()])
		for s: Soldier in who:
			if not got.has(s):
				continue
			var o: Dictionary = got[s]
			print("  %-14s novo em %3.0f%% | desliza: %d de %d apoios acima de 15 mm, pior %.0f | tranco, 1%% pior: tronco %.0f joelho %.0f | %s" % [s.rig.kind, 100.0 * o.live / maxi(1, o.n), o.bad, o.held, o.slip, _worst(o.torso), _worst(o.knee), o.clips])
			if Passada.on and o.held > 40 and float(o.bad) / o.held > 0.03:
				fails += 1
				print("FALHA ", part[0], ": pés deslizam em ", s.rig.kind)
	print("QA tropa ", fails == 0)
	get_tree().quit(1 if fails else 0)


func _worst(a: Array) -> float:
	if a.is_empty():
		return 0.0
	a.sort()
	return a[int(a.size() * 0.99)]


func _look(s: Soldier, got: Dictionary) -> void:
	var r := s.rig
	if r._joints.size() < 13 or r.rag:
		return
	if not got.has(s):
		got[s] = {"n": 0, "live": 0, "held": 0, "bad": 0, "slip": 0.0, "torso": [], "knee": [], "last": [Vector3.ZERO, Vector3.ZERO], "other": [Vector3.ZERO, Vector3.ZERO], "run": [0, 0], "tip": [false, false], "past": [], "clips": {}}
	var o: Dictionary = got[s]
	o.n += 1
	if not r.captured and Passada.on:
		o.run = [0, 0]
		o.past = []
		return
	o.live += 1
	for i in 2:
		var foot: Basis = r._turns[["LeftFoot", "RightFoot"][i]]
		var at: Vector3 = r.global_transform * (r._joints[11 + i] + foot * (r.ball_at if r.heel[i] > 0.02 else r.sole_at))
		var other: Vector3 = r.global_transform * (r._joints[11 + i] + foot * (r.sole_at if r.heel[i] > 0.02 else r.ball_at))
		var h := at.y - Ragdoll.ground(at, true)
		var tip: bool = r.heel[i] > 0.02
		var on: bool = h < 0.006 and tip == o.tip[i] and (r.matched_pose.is_empty() or r.matched_pose.feet[i].down and s.pace.support.contact[i])
		o.run[i] = o.run[i] + 1 if on else 0
		o.tip[i] = tip
		if o.run[i] > 3:
			var d := Vector2(at.x - o.last[i].x, at.z - o.last[i].z).length() * 1000
			d = minf(d, Vector2(other.x - o.other[i].x, other.z - o.other[i].z).length() * 1000) # girar sobre a sola ou a ponta não é deslizar
			o.held += 1
			o.slip = maxf(o.slip, d)
			if d > 15.0:
				o.bad += 1
				if s.pace and r.captured:
					var c: String = s.pace.search.clips[s.pace.search.clip].name
					o.clips[c] = o.clips.get(c, 0) + 1
		o.last[i] = at
		o.other[i] = other
	var now := [r.global_transform * r.torso.position, r.global_transform * r._joints[9], r.global_transform * r._joints[10]]
	o.past.append(now)
	if o.past.size() > 3:
		o.past.pop_front()
	if o.past.size() == 3:
		for k in 3:
			(o.torso if k == 0 else o.knee).append((o.past[2][k] - 2.0 * o.past[1][k] + o.past[0][k]).length() * 1000)
