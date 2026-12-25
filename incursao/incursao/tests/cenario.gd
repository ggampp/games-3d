extends Node3D
## Mostra os objetos do cenário por dois ângulos e de cima. Salva res://shots/cenario_*.png.
## godot --path . res://tests/cenario.tscn [-- barril jipe ...]   (sem nomes: todos)

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.60, 0.56)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 40, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 35
	add_child(cam)
	for id: String in ["barraca", "tenda", "caixa", "caixa_municao", "sacos", "helicoptero", "fogueira", "mesa_radio", "ponte", "ponte_corda", "pedra", "tronco", "samambaia",
			"garrafa", "lata", "melancia", "vaso", "manequim", "barril", "botijao", "geladeira", "pneus", "tijolos", "bancada", "jipe"]:
		if OS.get_cmdline_user_args().size() > 0 and id not in OS.get_cmdline_user_args():
			continue
		var n: Node3D = (load("res://models/%s.glb" % id) as PackedScene).instantiate()
		add_child(n)
		var box := AABB()
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(m.transform * m.get_aabb())
		var r := box.size.length()
		var i := 0
		for v: Vector3 in [Vector3(0.5, 0.35, 1), Vector3(-0.6, 0.35, -1), Vector3(0.01, 1.2, 0.3)]:
			cam.look_at_from_position(box.get_center() + v.normalized() * r * 1.5, box.get_center())
			for f in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/cenario_%s_%d.png" % [id, i])
			i += 1
		n.queue_free()
	get_tree().quit()
