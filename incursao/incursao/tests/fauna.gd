extends Node
## Os animais no mapa: fotografa um de cada espécie onde ele estiver e lista o que cada um faz.
## godot --path . res://tests/fauna.tscn [-- paca harpia ...]   Salva res://shots/fauna_<espécie>.png.

func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	seed(3)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	main.play()
	main.hud.visible = false
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var f := Game.world.fauna
	var spy := Camera3D.new()
	spy.fov = 40
	add_child(spy)
	var only := Array(OS.get_cmdline_user_args())
	Game.camera.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().create_timer(2.0).timeout
	for kind: String in Bicho.SPECIES:
		if not only.is_empty() and kind not in only:
			continue
		var b: Bicho = f.all.filter(func(x: Bicho) -> bool: return x.kind == kind)[0]
		var span := maxf(0.5, float(Bicho.info(kind).comp) * 3.2)
		Game.camera.cam.global_position = b.global_position + Vector3(0, 1.5, 6.0) # acorda quem está longe
		await get_tree().create_timer(1.2).timeout
		var best := Vector3(0.6, 0.35, -1.0)
		for a in 12: # um lado sem tronco na frente
			var d := Vector3(0, 0.35, -1).rotated(Vector3.UP, a * TAU / 12.0 + b.rotation.y + 0.6).normalized()
			if Game.can_see(b.global_position + d * 0.3 + Vector3.UP * 0.1, b.global_position + d * (span + 0.4), true) and (b.global_position + d * span).y > Relief.at(b.global_position.x + d.x * span, b.global_position.z + d.z * span) + 0.12:
				best = d
				break
		var at := b.global_position + Vector3.UP * float(Bicho.info(kind).alt) * 0.4
		spy.look_at_from_position(at + best.normalized() * span, at)
		spy.make_current()
		for i in 3:
			await get_tree().process_frame
		at = b.global_position + Vector3.UP * float(Bicho.info(kind).alt) * 0.4
		spy.look_at_from_position(at + best.normalized() * span, at)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/fauna_%s.png" % kind)
		print(kind, ": ", b.state, " em ", b.global_position.snappedf(0.1))
	get_tree().quit()
