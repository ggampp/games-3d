extends Node
## Gera os desenhos das armas para a tela, a partir dos modelos 3D. Salva em art/armas/
## e, coloridas, em art/arsenal/.
## Rode de novo sempre que mudar uma arma: godot --path . res://tests/icones.tscn [-- ak47 galil ...]

func _ready() -> void:
	var only := OS.get_cmdline_user_args()
	for id: String in Rig.WEAPONS:
		if not only.is_empty() and id not in only:
			continue
		var vp := SubViewport.new()
		vp.size = Vector2i(1024, 384)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_8X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var m := MeshInstance3D.new()
		m.mesh = Rig._merged(id, [[id, Vector3.ZERO, Vector3.ZERO]])
		vp.add_child(m)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.9
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, -70, 0)
		sun.light_energy = 2.2
		vp.add_child(sun)
		# lado esquerdo da arma, com o cano para a esquerda da tela
		var box := m.mesh.get_aabb()
		var c := box.get_center()
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(box.size.y, box.size.z * 384.0 / 1024.0) * 1.05
		vp.add_child(cam)
		cam.look_at_from_position(c + Vector3(-2, 0, 0), c)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		if Arsenal.GUNS.has(id) or id in ["fuzil", "carabina_furtiva", "metralhadora", "revolver", "pistola_silenciada", "escopeta"]: # colorida, para a tela do arsenal
			DirAccess.make_dir_recursive_absolute("res://art/arsenal")
			img.get_region(img.get_used_rect()).save_png("res://art/arsenal/%s.png" % id)
		_ink(img)
		img = img.get_region(img.get_used_rect())
		img.save_png("res://art/armas/%s.png" % id)
		print(id, " ", img.get_size())
		vp.queue_free()
	get_tree().quit()


## Vira um desenho claro: quanto mais iluminada a peça, mais claro o traço.
func _ink(img: Image) -> void:
	var lo := 1.0
	var hi := 0.0
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var p := img.get_pixel(x, y)
			if p.a > 0.9:
				lo = minf(lo, p.get_luminance())
				hi = maxf(hi, p.get_luminance())
	for y in img.get_height():
		for x in img.get_width():
			var p := img.get_pixel(x, y)
			if p.a > 0.02:
				var k := pow(clampf((p.get_luminance() - lo) / maxf(hi - lo, 0.01), 0.0, 1.0), 0.5)
				var v := lerpf(0.34, 1.0, k)
				img.set_pixel(x, y, Color(v, v, v, p.a))
