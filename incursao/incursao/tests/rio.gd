extends Node
## Travessia do rio a pé, com a tecla de andar: fotos e caminhos da IA.
## godot --path . res://tests/rio.tscn [-- X]   Salva res://shots/rio.png. X é onde atravessar (padrão -20).

const W := 800
const H := 450


func _ready() -> void:
	seed(3)
	var args := OS.get_cmdline_user_args()
	var x := float(args[0]) if args.size() else -20.0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().create_timer(0.8).timeout
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 3:
		var o := Game.squad[i]
		o.global_position = Relief.on(Vector3(x + [-1.8, 0.0, 1.8][i], 0, [18.0, 16.5, 18.5][i]), 0.1)
		o.rotation.y = 0.0
	Game.camera.yaw = 0.0
	Game.camera.pitch = -0.12
	await get_tree().create_timer(0.6).timeout
	for px: float in [x, 8.0, -47.0]:
		var path := NavigationServer3D.map_get_path(get_viewport().find_world_3d().navigation_map, Relief.on(Vector3(px, 0, 18)), Relief.on(Vector3(px, 0, 2)), true)
		var n := 0.0
		var low := 9.0
		for i in path.size() - 1:
			n += path[i].distance_to(path[i + 1])
			low = minf(low, path[i].y)
		print("caminho em x=%d: %.1f m, ponto mais baixo %.2f, chega em %s" % [px, n, low, path[-1].snappedf(0.1) if path.size() else "nada"])
	var sheet := Image.create(W * 2, H * 3, false, Image.FORMAT_RGB8)
	var p := Game.player
	Input.action_press("forward")
	var t := 0.0
	var shot := 0
	var deepest := 0.0
	while shot < 6 and t < 25.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		deepest = maxf(deepest, p.wade)
		if shot == 2:
			Game.camera.yaw = 0.9
		if shot == 3:
			Game.camera.yaw = 2.6
			Input.action_release("forward")
			Input.action_press("back")
		if p.global_position.z < [15.2, 12.6, 10.6, 9.0, 6.6, 3.0][shot]:
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(W, H, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(shot % 2 * W, shot / 2 * H))
			print("z %.1f  t %.1f s  água %.2f m  velocidade %.1f  pés %.2f" % [p.global_position.z, t, p.wade, p.velocity.length(), p.global_position.y])
			shot += 1
			if shot == 3:
				Game.camera.yaw = 0.0
	Input.action_release("forward")
	Input.action_release("back")
	sheet.save_png("res://shots/rio.png")
	await get_tree().create_timer(5.0).timeout
	for o in Game.squad:
		print("%s em %s, água %.2f" % [o.id, o.global_position.snappedf(0.1), o.wade])
	await _fight(x)
	get_tree().quit()


## Inimigo no rio, tiros na água e corpo boiando; mede o quadro com a equipe toda dentro.
func _fight(x: float) -> void:
	for i in 3:
		Game.squad[i].global_position = Relief.on(Vector3(x + i * 1.5, 0, [10.5, 12.0, 9.5][i]), 0.05)
		Game.squad[i].hold_pos = Game.squad[i].global_position
	var foes := []
	for i in 2:
		var e := Game.world.spawn_enemy(Vector3(x + 5.5 + i * 1.6, 0, 8.6 + i * 2.0), [] as Array[Vector3])
		e.process_mode = Node.PROCESS_MODE_INHERIT
		foes.append(e)
	Game.camera.yaw = -1.45
	Game.camera.pitch = -0.10
	await get_tree().create_timer(1.0).timeout
	foes[0].hurt(999.0, Game.player.global_position)
	Input.action_press("aim")
	Input.action_press("fire")
	await get_tree().create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/rio_combate.png")
	Input.action_release("fire")
	Input.action_release("aim")
	Engine.max_fps = 0
	Input.action_press("forward")
	var t := Time.get_ticks_usec()
	for i in 200:
		await get_tree().process_frame
	print("no rio, andando: %.1f ms por quadro" % ((Time.get_ticks_usec() - t) / 200e3))
	Input.action_release("forward")
