extends Node
## O posto amigo: soldados no lugar, lutam, caem, são levantados, e o posto pode ser perdido.
## godot --headless --fixed-fps 60 --path . res://tests/posto.tscn -- 7 [fotos]

var fails := 0


func _ready() -> void:
	seed(4)
	var args := Array(OS.get_cmdline_user_args())
	Missions.file = "user://progresso_posto_%s.cfg" % "_".join(args)
	Themes.use(Themes.FIRST)
	Missions.hard = 1
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", int(args[0]) - 1 if args else 6)
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	await wait(1.0)
	var all := Game.allies
	check("há soldados no posto, com socorrista", all.size() >= 5 and all.any(func(a: Ally) -> bool: return a.medic), all.size())
	check("cada um atrás da sua barricada, em lugar onde se anda", all.all(func(a: Ally) -> bool: return Game.flat_dist(a.global_position, Game.world.posts[a.post][0]) < 1.2 and Game.flat_dist(Game.on_nav(a.global_position), a.global_position) < 0.8),
		all.map(func(a: Ally) -> Array: return [a.post, Game.flat_dist(a.global_position, Game.world.posts[a.post][0]), Game.flat_dist(Game.on_nav(a.global_position), a.global_position)]))
	check("o lugar do posto já se conhece", FieldMap.found() and Game.phase == Game.Phase.LOCATE and Game.objective_pos() == World.CAMP)
	await wait(6.0)
	check("de longe, ninguém se machuca", all.all(func(a: Ally) -> bool: return a.hp == a.max_hp) and not Game.post_awake())
	if DisplayServer.get_name() != "headless":
		await _photos(main)
	for e in Game.enemies.duplicate():
		Game.enemies.erase(e)
		e.queue_free()
	for k in 3:
		var o := Game.squad[k]
		o.global_position = Game.on_nav(World.CAMP + Vector3(-2 + k * 2.0, 0, 9)) + Vector3.UP * 0.1
		o.hold_pos = o.global_position
	await wait(0.3)
	check("ao chegar, o posto dá o alarme e conta o tempo", Game.phase == Game.Phase.DATA and Game.alarm and Game.wave == 0 and Game.wave_t > 5.0, Game.objective_text())
	# cair e levantar
	var one: Ally = all[2]
	one.hurt(500.0, Vector3.ZERO)
	Game.player.global_position = one.global_position + Vector3(0.9, 0.1, 0)
	await wait(0.2)
	check("ferido, pode ser socorrido com E", one.downed and String(Game.player.interact.get("label", "")).begins_with("Socorrer"), Game.player.interact.get("label", ""))
	one.revive()
	check("socorrido, volta a lutar", one.active() and one.hp > 0.0)
	var two: Ally = all[3]
	two.hurt(500.0, Vector3.ZERO)
	var secs := 0.0
	var doc: Ally = all.filter(func(a: Ally) -> bool: return a.medic)[0]
	while two.downed and secs < 30.0:
		if "olha" in OS.get_cmdline_user_args() and int(secs * 2) % 6 == 0:
			print(secs, " ", doc.global_position.snappedf(0.1), " alvo ", two.global_position.snappedf(0.1), " vida ", doc.hp, " caminho ", doc._path.size(), " cura ", doc._heal, " ", doc._patient())
		await wait(0.5)
		secs += 0.5
	check("o socorrista levanta quem cai", two.active(), secs)
	# um ataque de verdade, com a equipe só olhando
	for o in Game.squad:
		o.process_mode = Node.PROCESS_MODE_DISABLED
	Game.wave_t = 0.1
	await wait(0.4)
	var came := Game.attackers.size()
	check("o primeiro ataque chega", came >= roundi(World.mission.waves[0] * float(Missions.level().foes)) - 3, came)
	var hit := 0.0
	for i in 90:
		await wait(0.5)
		hit = maxf(hit, all.map(func(a: Ally) -> float: return a.max_hp - a.hp).max())
		if Game.attackers.is_empty():
			break
	var down := came - Game.attackers.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not e.dead).size()
	check("os soldados derrubam alguém sozinhos, e levam tiro", down > 0 and hit > 0.0, "%d de %d abatidos, %d de %d soldados de pé" % [down, came, Game.allies_up(), all.size()])
	for a in all:
		if a.active():
			a.hurt(500.0, Vector3.ZERO)
		a.bleed = 0.0
	await wait(0.3)
	check("sem ninguém vivo, o posto cai e a missão acaba", Game.phase == Game.Phase.ENDED and not Game.victory, Game.end_text)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _photos(main: Node) -> void:
	var cam := Camera3D.new()
	cam.fov = 60
	add_child(cam)
	main.hud.visible = false
	cam.make_current()
	var c := Relief.on(World.CAMP)
	var n := 0
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for s: Array in [[Vector3(-3.6, 1.7, 13.6), Vector3(-6, 1.2, 17)], [Vector3(-1.0, 2.0, 13.0), Vector3(5.5, 1.2, 17)], [Vector3(9.0, 1.9, -13.6), Vector3(16.4, 1.0, -7)], [Vector3(1, 2.4, 11), Vector3(3, 2.0, -8)]]:
		cam.look_at_from_position(c + s[0], c + s[1])
		await wait(0.6)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(n % 2 * 960, n / 2 * 540))
		n += 1
	sheet.save_jpg("res://shots/posto.jpg", 0.9)
	Game.camera.cam.make_current()
	main.hud.visible = true


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
