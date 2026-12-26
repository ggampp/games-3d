extends Node3D
## Todos os animais: parado, andando, correndo ou batendo asas e saltando. Salva res://shots/bichos.png.
## godot --path . res://tests/bichos.tscn [-- paca harpia ...]

const W := 300


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	get_window().size = Vector2i(W, W)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.60, 0.62, 0.58)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.01
	add_child(cam)
	var only := Array(OS.get_cmdline_user_args())
	var list := Bicho.SPECIES.keys().filter(func(k: String) -> bool: return only.is_empty() or k in only)
	var sheet := Image.create(W * 7, W * list.size(), false, Image.FORMAT_RGB8)
	for n in list.size():
		var k: String = list[n]
		var bird: bool = Bicho.info(k).tipo == "ave"
		for i in 7:
			var id: String = k + "_voo" if bird and i > 2 else k
			var d := Bicho.info(id)
			var b := MeshInstance3D.new()
			var m := Bicho.material_of(id)
			b.mesh = Bicho.mesh_of(id)
			b.material_override = m
			add_child(b)
			var pose := {}
			if bird:
				pose = [{}, {"head": Vector2(0.2, 0.9)}, {"head": Vector2(0.5, -0.6)}, {"flap": 0.75, "phase": 0.3}, {"flap": 0.75, "phase": 1.8}, {"flap": 0.75, "phase": 3.4}, {"flap": 0.75, "phase": 4.9}][i]
			else:
				pose = [{}, {"stride": 0.42, "phase": 0.4}, {"stride": 0.42, "phase": 2.4}, {"stride": 0.75, "bound": 1.0, "phase": 1.2}, {"stride": 0.75, "bound": 1.0, "phase": 4.2}, {"leap": 1.0}, {"paw": 1.0, "head": Vector2(0.55, 0), "tail": Vector2(0.4, 1.0)}][i]
			for p: String in pose:
				m.set_shader_parameter(p, pose[p])
			var c := b.get_aabb().get_center()
			cam.size = b.get_aabb().size.length() * 1.0
			var side := Vector3(2, 0.25, 0) if i != 0 else Vector3(1.2, 0.6, -1.6)
			if bird and i > 2:
				side = Vector3(0.5, 0.35, -2)
			cam.look_at_from_position(c + side * 2.0, c)
			for f in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(W, W)
			sheet.blit_rect(im, Rect2i(0, 0, W, W), Vector2i(i * W, n * W))
			b.free()
	sheet.save_png("res://shots/bichos.png")
	get_tree().quit()
