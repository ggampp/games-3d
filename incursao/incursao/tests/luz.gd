extends Node
## Personagens na sombra da mata e ao sol, para ver se combinam com o ambiente.
## godot --path . res://tests/luz.tscn   Salva res://shots/luz.png: uma linha por variante de tom.

const VARIANTS := [[0.74, 0.16], [0.62, 0.20], [0.52, 0.24]] ## [tone, wash] de shaders/corpo.gdshader
const W := 460
const H := 380


func _ready() -> void:
	seed(3)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var only := Array(OS.get_cmdline_user_args())
	var rows: Array = VARIANTS if "variantes" in only else [[]]
	var sheet := Image.create(W * 4, H * rows.size(), false, Image.FORMAT_RGB8)
	var spots := [[Vector3(-8, 0, 58), 0.6], [World.START, 0.0], [Vector3(5, 0, -10), 0.12], [Vector3(1, 0, -27), 0.9]]
	for n in spots.size():
		for i in 3:
			var o := Game.squad[i]
			o.global_position = Relief.on(spots[n][0] + Basis(Vector3.UP, spots[n][1]) * Vector3([-1.1, 0.0, 1.0][i], 0, [-1.4, 0.0, -1.8][i])) + Vector3.UP * 0.1
			o.rotation.y = float(spots[n][1]) + [0.5, 0.0, 2.6][i]
			o.hold_pos = o.global_position
		Game.camera.yaw = spots[n][1]
		Game.camera.pitch = -0.08
		await get_tree().create_timer(1.6).timeout
		get_tree().paused = true
		for r in rows.size():
			for o in Game.squad:
				var m := (o.rig.body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
				if m and rows[r]:
					m.set_shader_parameter("tone", rows[r][0])
					m.set_shader_parameter("wash", rows[r][1])
			for f in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			var s := im.get_size()
			im = im.get_region(Rect2i(int(s.x * 0.25), int(s.y * 0.36), int(s.y * 0.62 * W / H), int(s.y * 0.62)))
			im.resize(W, H, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, r * H))
		get_tree().paused = false
	sheet.save_png("res://shots/luz.png")
	get_tree().quit()
