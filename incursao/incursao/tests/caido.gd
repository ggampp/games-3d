extends Node
## Companheiro caído: fotos dele perto, no mato, longe e atrás da câmera, e o mapa.
## godot --path . res://tests/caido.tscn   Salva shots/caido_*.jpg


func _ready() -> void:
	seed(3)
	Missions.file = "user://progresso_caido.cfg"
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
	var other: Operative = Game.squad.filter(func(o: Operative) -> bool: return o != p and o.id != "pesado")[0]
	var down: Operative = Game.squad.filter(func(o: Operative) -> bool: return o.id == "pesado")[0]
	var at := Game.on_nav(World.CAMP + Vector3(1, 0, 14))
	p.global_position = Relief.on(at, 0.1)
	other.global_position = Relief.on(at + Vector3(60, 0, 40), 0.1) # longe, para não reanimar
	other.hold_pos = other.global_position
	Game.camera.yaw = 0.0
	Game.camera.pitch = -0.12
	Game.camera.snap()
	down.global_position = Relief.on(at + Vector3(3.0, 0, -8.0), 0.1)
	await wait(0.3)
	down.hurt(9999.0, at)
	await wait(2.5)
	await photo("perto")
	main.screen = main.Screen.FIELD
	await wait(0.2)
	await photo("mapa")
	main.play()
	p.global_position = Relief.on(Game.on_nav(at + Vector3(-22, 0, 14)), 0.1)
	Game.camera.snap()
	await wait(1.0)
	var d := down.global_position - p.global_position
	Game.camera.yaw = atan2(-d.x, -d.z)
	await wait(0.6)
	await photo("longe")
	Game.camera.yaw += PI * 0.8
	await wait(0.6)
	await photo("atras")
	get_tree().quit()


func photo(id: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://shots/caido_%s.jpg" % id, 0.9)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
