extends Node
## Mede o FPS com inimigos ativos: em pé, caindo todos juntos, deitados e em tiroteio.
## godot --path . res://tests/fps.tscn [-- limite trilha acampamento]
## cheia: a missão 8 com todos os inimigos (`-- cheia normal 3`: a 3, no Normal; `partes`: o que pesa; `tema=serra` antes de `cheia` muda o tema)
## limite: com os 60 quadros do jogo. Sem nome de lugar, mede os dois.

const N := 6


func _ready() -> void:
	var limited := "limite" in OS.get_cmdline_user_args()
	Engine.max_fps = 60 if limited else 0
	seed(3)
	for a in OS.get_cmdline_user_args(): # `cheia`: a última missão, no Veterano, com todos os inimigos no mapa
		if a.begins_with("tema="):
			Missions.file = "user://progresso_teste.cfg"
			Themes.use(a.trim_prefix("tema="))
		if a == "cheia":
			Missions.file = "user://progresso_teste.cfg"
			Missions.hard = 1 if "normal" in OS.get_cmdline_user_args() else 3
			Missions.save()
			(load("res://scripts/main.gd") as GDScript).set("mission", Array(OS.get_cmdline_user_args()).reduce(func(k: int, x: String) -> int: return int(x) - 1 if x.is_valid_int() else k, 7))
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	while not main._to_split.is_empty(): # no jogo, isto acontece na tela de título
		await get_tree().process_frame
	main.play()
	if "cheia" in OS.get_cmdline_user_args():
		var got := {}
		place(World.warp(1, -27), 0.0)
		for o in Game.squad:
			o.global_position = Game.on_nav(o.global_position)
		await get_tree().create_timer(1.5).timeout
		await sample(got, "1 à espreita", 3.0)
		if "partes" in OS.get_cmdline_user_args(): # o que pesa: a IA e o esqueleto, ou o desenho?
			for e in Game.enemies:
				e.process_mode = Node.PROCESS_MODE_DISABLED
			await sample(got, "1b inimigos parados", 2.0)
			for e in Game.enemies:
				e.visible = false
			await sample(got, "1c inimigos invisíveis", 2.0)
			Game.world.fauna.process_mode = Node.PROCESS_MODE_DISABLED
			await sample(got, "1d sem bichos", 2.0)
			if Game.world._rain:
				Game.world._rain.visible = false
			await sample(got, "1e sem chuva", 2.0)
			for v in Game.vehicles:
				v.visible = false
			await sample(got, "1f sem veículos", 2.0)
			report("partes", got)
			get_tree().quit()
			return
		Game.locate_camp()
		Game.raise_alarm()
		for e in Game.enemies:
			if Game.flat_dist(e.global_position, World.CAMP) < 60.0:
				e.alert(Game.player.global_position)
		Input.action_press("fire")
		await sample(got, "2 todos atacando", 8.0)
		Input.action_release("fire")
		report("%d inimigos" % Game.enemies.size(), got)
		get_tree().quit()
		return
	for v: Array in [["trilha", Vector3(0, 0, 90), 0.0], ["acampamento", Vector3(1, 0, -27), 0.0], ["destruicao", Vector3(1, 0, -27), 0.0]]:
		var only := Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool: return x != "limite")
		if not only.is_empty() and v[0] not in only:
			continue
		var got := {}
		if v[0] == "destruicao":
			await _wreck(got, v[1])
			report(v[0], got)
			continue
		for round in 3:
			for e in Game.enemies: # só o grupo desta rodada na cena
				e.queue_free()
			Game.enemies.clear()
			var group: Array[Enemy] = []
			for i in N:
				var p := Game.on_nav((v[1] as Vector3) + Vector3(-3.0 + i * 1.2, 0, -7.0 - (i % 2) * 1.5))
				group.append(Game.world.spawn_enemy(p, [p] as Array[Vector3]))
			place(v[1], v[2])
			await get_tree().create_timer(0.8).timeout
			await sample(got, "1 em pé", 1.2)
			for i in N:
				group[i].hurt(999.0, Game.player.global_position)
			await sample(got, "2 caindo", 1.2)
			await get_tree().create_timer(2.5).timeout
			await sample(got, "3 deitados", 1.2)
			var alive: Array[Enemy] = []
			for i in 4:
				var p := Game.on_nav((v[1] as Vector3) + Vector3(-4.0 + i * 2.6, 0, -16.0))
				alive.append(Game.world.spawn_enemy(p, [p] as Array[Vector3]))
				alive[i].alert(Game.player.global_position)
			Input.action_press("fire")
			await sample(got, "4 tiroteio", 3.0)
			Input.action_release("fire")
		report(v[0], got)
	get_tree().quit()


## Seis árvores tombando e quatro morteiros nas caixas, tudo quase junto.
func _wreck(got: Dictionary, at: Vector3) -> void:
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()
	place(at, 0.0)
	await get_tree().create_timer(1.2).timeout
	await sample(got, "1 antes", 2.0)
	var b := Game.world.breaks
	var trees := b.recs.filter(func(r: Dictionary) -> bool: return r.kind == "arvore" and r.pos.z < at.z - 4.0)
	trees.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return Game.flat_dist(x.pos, at) < Game.flat_dist(y.pos, at))
	for i in 6:
		b.hurt(trees[i], 99999.0, World.CAMP - trees[i].pos, trees[i].pos + Vector3.UP)
	for i in 4:
		Game.explode([Vector3(6, 0, -40), Vector3(-6, 0, -29), Vector3(4, 0, -34), Vector3(-9, 0, -42)][i], 6.0, 130.0)
		await sample(got, "2 quebrando", 0.6)
	await sample(got, "2 quebrando", 2.0)
	await get_tree().create_timer(3.0).timeout
	await sample(got, "3 destroços no chão", 2.0)
	Input.action_press("fire")
	await sample(got, "4 atirando nos destroços", 2.0)
	Input.action_release("fire")


func report(where: String, got: Dictionary) -> void:
	for k: String in got:
		var a: Array = got[k]
		a.sort()
		var sum := 0.0
		for x: float in a:
			sum += x
		var slow := a.filter(func(x: float) -> bool: return x > 17.5).size()
		print("%s, %s: média %.1f ms (%d FPS), 1%% pior %.1f ms (%d FPS), máximo %.1f ms, %d de %d acima de 17,5 ms" % [where, k,
			sum / a.size(), 1000.0 * a.size() / sum, a[int(a.size() * 0.99)], 1000.0 / a[int(a.size() * 0.99)], a[-1], slow, a.size()])


func place(p: Vector3, yaw: float) -> void:
	for i in 3:
		var o := Game.squad[i]
		o.global_position = p + Vector3((i - 1) * 1.8, 0.05, 0.0 if o == Game.player else 1.0)
		o.rotation.y = yaw
		o.velocity = Vector3.ZERO
		o.hold_pos = o.global_position
	Game.camera.yaw = yaw
	Game.camera.pitch = -0.12


func sample(got: Dictionary, id: String, secs: float) -> void:
	if not got.has(id):
		got[id] = []
	var end := Time.get_ticks_usec() + int(secs * 1e6)
	var last := Time.get_ticks_usec()
	while last < end:
		for o in Game.squad: # ninguém da equipe cai no meio da medição
			o.hp = o.max_hp
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		got[id].append((now - last) / 1000.0)
		last = now
