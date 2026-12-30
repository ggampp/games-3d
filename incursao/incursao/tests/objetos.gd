extends Node3D
## Os objetos dos acampamentos inimigos (models/campo/), cada um na luz do dia e sobre terra: para comparar com as
## fichas visuais de models/fontes/campo_inimigo/fichas/. godot --path . res://tests/objetos.tscn -- nome [nome...]
## Salva res://shots/objetos_<primeiro nome>.jpg, com duas vistas de cada um; `caixas` no começo mostra as de colisão.

func _ready() -> void:
	var names := Array(OS.get_cmdline_user_args())
	var boxes: bool = names.size() > 0 and names[0] == "caixas"
	if boxes:
		names.pop_front()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.66, 0.68, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.78, 0.86, 0.95)
	env.environment.ambient_light_energy = 0.62
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(80, 80)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/mata/lama.png")
	m.albedo_color = Color(0.8, 0.74, 0.66)
	m.uv1_scale = Vector3.ONE * 26.0
	floor_.material_override = m
	add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 34
	add_child(cam)
	var sheet := Image.create(1920, 540 * names.size(), false, Image.FORMAT_RGB8)
	for i in names.size():
		var n := Campo.model(names[i])
		add_child(n)
		var d := Campo.info(names[i])
		if boxes:
			for c: Array in d.caixas:
				var b := MeshInstance3D.new()
				b.mesh = BoxMesh.new()
				b.mesh.size = Vector3(c[1][0], c[1][1], c[1][2])
				var red := StandardMaterial3D.new()
				red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				red.albedo_color = Color(0.1, 0.5, 1.0, 0.35) if c[0] == "caminho" else Color(1.0, 0.1, 0.1, 0.35)
				b.material_override = red
				var q: Array = c[3]
				b.transform = Transform3D(Basis(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]), Vector3(q[6], q[7], q[8])), Vector3(c[2][0], c[2][1], c[2][2]))
				n.add_child(b)
		var low := Vector3(d.de[0], maxf(0.0, d.de[1]), d.de[2])
		var top := Vector3(d.ate[0], d.ate[1], d.ate[2])
		var mid := (low + top) * 0.5
		var r := (top - low).length()
		for k in 2:
			cam.look_at_from_position(mid + (Vector3(0.62, 0.42, 1.0) if k == 0 else Vector3(-0.9, 0.30, 0.55)).normalized() * r * 1.42, mid)
			for f in 5:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(k * 960, i * 540))
		n.free()
	sheet.save_jpg("res://shots/objetos_%s.jpg" % names[0], 0.9)
	get_tree().quit()
