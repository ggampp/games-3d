extends Node3D
## Todos os personagens lado a lado: parado, mirando, correndo e agachado. Salva res://shots/elenco_<quem>.png.
## godot --path . res://tests/elenco.tscn [-- lider russo ...]

const W := 460
const H := 640


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	get_window().size = Vector2i(W, H)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.60, 0.56)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.87, 0.85)
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_energy = 1.4
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26
	add_child(cam)
	var only := Array(OS.get_cmdline_user_args())
	for k: String in ["batedora", "lider", "pesado"] + Rig.FOES:
		if not only.is_empty() and k not in only:
			continue
		var sheet := Image.create(W * 5, H, false, Image.FORMAT_RGB8)
		for i in 5:
			var g := Rig.new()
			add_child(g)
			g.setup(k)
			g.set_weapon({"batedora": "carabina_furtiva", "lider": "fuzil", "pesado": "metralhadora"}.get(k, "ak47"), true)
			for n in 71:
				g.update(0.016, Vector3(0, 0, -6.0) if i == 3 else Vector3.ZERO, i == 4, i in [1, 2, 4], 0.0, false)
			var at := Vector3(0, 0.98, 0) if i < 4 else Vector3(0, 0.7, 0)
			cam.look_at_from_position(at + [Vector3(-1.2, 0.3, -4.8), Vector3(-3.6, 0.3, -3.2), Vector3(3.6, 0.5, 3.2), Vector3(4.6, 0.2, -1.2), Vector3(3.6, 0.3, -3.2)][i], at)
			for f in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(W, H)
			sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(i * W, 0))
			g.free()
		sheet.save_png("res://shots/elenco_%s.png" % k)
	get_tree().quit()
