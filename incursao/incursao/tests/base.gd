extends Node
## A base e o mapa das missões. Salva res://shots/base.png, mapa.png e mapa_mesa.png.
## godot --path . res://tests/base.tscn

func _ready() -> void:
	Missions.free = true # aqui se entra em qualquer fase
	Missions.file = "user://progresso_teste.cfg"
	Arsenal.file = "user://arsenal_teste.cfg"
	var script: GDScript = load("res://scripts/main.gd")
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.auto = true # sem isto, perder o foco da janela pausa o jogo
	await wait(1.5)
	if "bandeira" in OS.get_cmdline_user_args():
		await _flag()
		return
	var sheet := Image.create(1600, 1350, false, Image.FORMAT_RGB8)
	var views := [[Vector3(1.5, 0, 12), 0.0, -0.10], [Vector3(-3, 0, 1), 0.35, -0.12], [Vector3(-9, 0, 0), 1.3, -0.12], [Vector3(6, 0, 3), -0.75, -0.06], [Vector3(-15, 0, 4), 1.55, -0.08], [Vector3(-14, 0, -8.6), 1.0, -0.06],
		[Vector3(-22.6, 0, -13.2), 1.04, -0.10], [Vector3(-7.6, 0, -15.5), 0.45, -0.06], [Vector3(-9.4, 0, -20.8), 0.3, -0.10], [Vector3(5, 0, 14), -2.2, -0.08], [Vector3(-2, 0, -12.6), -0.12, -0.05], [Vector3(-1, 0, 20), 0.5, -0.10]]
	sheet = Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	for i in views.size():
		Game.player.global_position = views[i][0] + Vector3.UP * 0.05
		Game.player.rotation.y = views[i][1]
		Game.camera.yaw = views[i][1]
		Game.camera.pitch = views[i][2]
		await wait(0.7)
		var im := await _snap()
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(i % 3 * 640, i / 3 * 360))
	sheet.save_png("res://shots/base.png")
	# de perto: mesa do mapa com o capitão, bancada de armas e guarnição
	var near := Image.create(1600, 900, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	Game.player.global_position = Vector3(1.6, 0.05, -5.4)
	Game.player.rotation.y = 0.5
	cam.make_current()
	var close := [[Vector3(-20.2, 1.75, 6.0), Vector3(-25.5, 0.9, 6.9)], [Vector3(-0.2, 1.7, -13.6), Vector3(-0.4, 1.0, -18.5)], [Vector3(-9.4, 1.9, 3.6), Vector3(-7.6, 0.7, 6.6)], [Vector3(13.6, 2.2, 14.8), Vector3(11.0, 0.7, 19.6)]]
	for i in 4:
		cam.look_at_from_position(close[i][0], close[i][1])
		await wait(0.5)
		near.blit_rect(await _snap(), Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, i / 2 * 450))
	near.save_png("res://shots/base_perto.png")
	Game.camera.cam.make_current()
	Engine.max_fps = 0
	for v: int in [0, 4, 11]:
		Game.player.global_position = views[v][0]
		Game.camera.yaw = views[v][1]
		await wait(0.5)
		var t := Time.get_ticks_usec()
		for i in 120:
			await get_tree().process_frame
		print("base, vista %d: %.1f ms por quadro" % [v + 1, (Time.get_ticks_usec() - t) / 120e3])
	main.open_map()
	main.mission = 2
	await wait(0.5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/mapa.png")
	get_tree().quit()


## `-- bandeira`: o mastro de longe, de perto, pelas costas e em dois instantes do vento.
func _flag() -> void:
	main_hud_off()
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var top := Vector3(7.8, 10.1, -10.5)
	var views := [[Vector3(1.5, 1.7, 6.0), 60.0], [Vector3(7.5, 6.0, -3.0), 45.0], [Vector3(7.2, 8.2, -18.0), 45.0], [Vector3(6.4, 10.6, -6.6), 45.0]]
	for i in 4:
		cam.fov = views[i][1]
		cam.look_at_from_position(views[i][0], top if i else Vector3(6.4, 6.0, -10.5))
		await wait(0.6)
		var im := await _snap()
		im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(i % 2 * 960, i / 2 * 540))
	sheet.save_png("res://shots/bandeira.png")
	get_tree().quit()


func main_hud_off() -> void:
	for h in find_children("*", "CanvasLayer", true, false):
		(h as CanvasLayer).visible = false


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _snap() -> Image:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(800, 450, Image.INTERPOLATE_LANCZOS)
	return im
