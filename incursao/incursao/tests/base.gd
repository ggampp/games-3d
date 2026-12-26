extends Node
## A base e o mapa das missões. Salva res://shots/base.png, mapa.png e mapa_mesa.png.
## godot --path . res://tests/base.tscn

func _ready() -> void:
	Missions.file = "user://progresso_teste.cfg"
	Arsenal.file = "user://arsenal_teste.cfg"
	var script: GDScript = load("res://scripts/main.gd")
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(1.5)
	var sheet := Image.create(1600, 1350, false, Image.FORMAT_RGB8)
	var views := [[Vector3(1.5, 0, 12), 0.0, -0.10], [Vector3(-3, 0, 1), 0.35, -0.12], [Vector3(-9, 0, 0), 1.3, -0.12], [Vector3(6, 0, 3), -0.75, -0.06], [Vector3(-2, 0, 11), 0.95, -0.10], [Vector3(3, 0, -14), 2.7, -0.12]]
	for i in views.size():
		Game.player.global_position = views[i][0] + Vector3.UP * 0.05
		Game.player.rotation.y = views[i][1]
		Game.camera.yaw = views[i][1]
		Game.camera.pitch = views[i][2]
		await wait(0.7)
		sheet.blit_rect(await _snap(), Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
	sheet.save_png("res://shots/base.png")
	# de perto: mesa do mapa com o capitão, bancada de armas e guarnição
	var near := Image.create(1600, 900, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	Game.player.global_position = Vector3(1.6, 0.05, -5.4)
	Game.player.rotation.y = 0.5
	cam.make_current()
	var close := [[Vector3(0.6, 2.35, -3.4), Vector3(-0.5, 0.95, -7.4)], [Vector3(-10.6, 2.1, -2.2), Vector3(-13.6, 0.75, -3.2)], [Vector3(-1.0, 1.65, -4.4), Vector3(-2.3, 1.45, -6.6)], [Vector3(8.4, 1.7, 4.4), Vector3(10.2, 1.2, 1.6)]]
	for i in 4:
		cam.look_at_from_position(close[i][0], close[i][1])
		await wait(0.5)
		near.blit_rect(await _snap(), Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
	near.save_png("res://shots/base_perto.png")
	Game.camera.cam.make_current()
	Engine.max_fps = 0
	Game.player.global_position = views[0][0]
	Game.camera.yaw = 0.0
	await wait(0.5)
	var t := Time.get_ticks_usec()
	for i in 150:
		await get_tree().process_frame
	print("base: %.1f ms por quadro" % ((Time.get_ticks_usec() - t) / 150e3))
	main.open_map()
	main.mission = 2
	await wait(0.5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/mapa.png")
	get_tree().quit()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _snap() -> Image:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	return im
