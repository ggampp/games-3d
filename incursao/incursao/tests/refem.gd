extends Node
## O pesquisador amarrado, de quatro lados, e o instante em que é solto. Salva res://shots/refem.png.
## godot --path . res://tests/refem.tscn

func _ready() -> void:
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", 2)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	main.hud.visible = false
	Game.player.global_position = World.DATA_POS + Vector3(1.6, 0.1, 5.0)
	Game.player.hold_pos = Game.player.global_position
	var davi := Game.world.hostage
	var cam := Camera3D.new()
	cam.fov = 42
	add_child(cam)
	cam.make_current()
	var lamp := OmniLight3D.new() # só para a foto: a tenda à noite é escura
	lamp.position = World.DATA_POS + Vector3(0.8, 2.2, 1.6)
	lamp.light_energy = 2.5
	add_child(lamp)
	await wait(1.0)
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var from := [Vector3(0.5, 1.3, 2.0), Vector3(-2.0, 1.2, 0.5), Vector3(0.6, 1.5, -1.7), Vector3(0.0, 0.75, 1.5), Vector3(1.4, 1.3, 1.6), Vector3(1.4, 1.3, 1.6)]
	for i in 6:
		if i == 4:
			davi.release()
			await wait(0.45)
		elif i == 5:
			await wait(1.4)
		cam.look_at_from_position(World.DATA_POS + from[i], World.DATA_POS + Vector3(0, 0.62 if i != 3 else 0.45, 0.0 if i < 4 else 0.3))
		await wait(0.1)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(160, 0, 640, 540), Vector2i(i % 3 * 640, i / 3 * 540))
	sheet.save_png("res://shots/refem.png")
	get_tree().quit()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
