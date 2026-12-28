extends Node
## A munição que os inimigos largam: foto na mata e nos mapas e, com `regras`, quem vê o quê.
## godot --path . res://tests/municao.tscn [-- regras]   Salva shots/municao_<lugar>.jpg

var fails := 0


func _ready() -> void:
	seed(3)
	Missions.file = "user://progresso_municao.cfg"
	Themes.use(Themes.FIRST)
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", 0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	await wait(1.0)
	for e in Game.enemies.duplicate():
		Game.enemies.erase(e)
		e.queue_free()
	Game.boss = null
	var p := Game.player
	if "regras" in OS.get_cmdline_user_args():
		p.reserve = p.weapon.reserve
		p.bags[1 - p.slot][1] = p.guns[1 - p.slot].reserve
		check("com tudo cheio, não falta munição", p.ammo_room() == 0, p.ammo_room())
		check("e recolher não dá nada", p.take_ammo() == 0)
		p.reserve -= 7
		check("falta pouco", p.ammo_room() == 7, p.ammo_room())
		check("recolhe o que falta", p.take_ammo() == 7 and p.ammo_room() == 0)
		p.bags[1 - p.slot][1] = 0
		check("a outra arma também conta", p.ammo_room() > 0, p.ammo_room())
		print("RESULTADO: %d falha(s)" % fails)
		get_tree().quit(1 if fails else 0)
		return
	p.reserve = 30
	for spot: Array in [["mata", Vector3(0, 0, 84)], ["acampamento", World.CAMP + Vector3(1, 0, 14)]]:
		var at: Vector3 = Game.on_nav(spot[1])
		for k in 3:
			var o := Game.squad[k]
			o.global_position = Relief.on(at + Vector3((k - 1) * 2.4, 0, 0.0 if o == p else 3.0), 0.1)
			o.hold_pos = o.global_position
		Game.camera.yaw = 0.0
		Game.camera.pitch = -0.12
		Game.camera.snap()
		for d in Game.ammo_drops:
			d.queue_free()
		Game.ammo_drops.clear()
		for way: Vector3 in [Vector3(1.5, 0, -5), Vector3(-3, 0, -9), Vector3(4.5, 0, -15), Vector3(-6, 0, -22), Vector3(1, 0, -30)]:
			Game.world.drop_ammo(Relief.on(at + way, 0.0))
		await wait(1.5)
		await photo(spot[0])
		Input.action_press("aim")
		await wait(0.8)
		await photo(spot[0] + "_mira")
		Input.action_release("aim")
	main.screen = main.Screen.FIELD
	await wait(0.3)
	await photo("mapa")
	get_tree().quit()


func photo(id: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://shots/municao_%s.jpg" % id, 0.9)
	print("foto ", id)


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
