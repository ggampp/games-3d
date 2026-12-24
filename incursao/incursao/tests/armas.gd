extends Node3D
## Mostra os três operadores com suas armas, em repouso e mirando. Salva em res://shots/.

func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.60, 0.56)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.82, 0.8)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 140, 0)
	sun.light_energy = 1.5
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 24
	add_child(cam)
	var x := 0
	for k: String in ["batedora", "lider", "pesado", "inimigo"]:
		for pose in 2:
			var g := Rig.new()
			add_child(g)
			g.setup(k)
			g.set_weapon({"batedora": "carabina_furtiva", "lider": "fuzil", "pesado": "metralhadora", "inimigo": "fuzil_inimigo"}[k], true)
			g.position = Vector3(x * 60.0, 0, 0)
			for n in 60:
				g.update(0.016, Vector3.ZERO, false, pose == 1, 0.0, false)
			# repouso: frente e costas; mirando: os dois lados
			var views := [Vector3(-1.2, 0.3, -5.2), Vector3(1.6, 0.5, 5.2)] if pose == 0 else [Vector3(5.0, 0.3, -1.8), Vector3(-4.9, 0.4, -2.0)]
			for v: Vector3 in views:
				var at := g.position + Vector3(0, 1.12, 0)
				cam.position = at + v
				cam.look_at(at)
				for f in 4:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://shots/armas_%s_%d%d.png" % [k, pose, views.find(v)])
			x += 1
	# poses: correndo, agachado mirando, caído e as mãos de perto
	for k: String in ["batedora", "lider", "pesado", "inimigo"]:
		for pose in 4:
			var g := Rig.new()
			add_child(g)
			g.setup(k)
			g.set_weapon({"batedora": "carabina_furtiva", "lider": "fuzil", "pesado": "metralhadora", "inimigo": "fuzil_inimigo"}[k], true)
			g.position = Vector3(x * 60.0, 0, 0)
			for n in 71:
				g.update(0.016, Vector3(0, 0, -6.0) if pose == 0 else Vector3.ZERO, pose == 1, pose in [1, 3], 0.0, pose == 2)
			var at := g.position + ([Vector3(0, 0.95, 0), Vector3(0, 0.75, 0), Vector3(0, 0.3, 0.9), Vector3(0.1, 1.38, -0.42)][pose] as Vector3)
			cam.position = at + ([Vector3(4.8, 0.4, -2.4), Vector3(4.2, 0.4, -3.2), Vector3(3.5, 3.4, -1.0), Vector3(-1.25, 0.25, -1.1)][pose] as Vector3)
			cam.look_at(at)
			for f in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/poses_%s_%d.png" % [k, pose])
			x += 1
	# armas secundárias, mirando, de perto
	for pair: Array in [["batedora", "pistola_silenciada"], ["lider", "revolver"], ["pesado", "escopeta"]]:
		var g := Rig.new()
		add_child(g)
		g.setup(pair[0])
		g.set_weapon(pair[1], true)
		g.position = Vector3(x * 60.0, 0, 0)
		for n in 71:
			g.update(0.016, Vector3.ZERO, false, true, 0.0, false)
		var at := g.position + Vector3(0.05, 1.35, -0.4)
		cam.position = at + Vector3(-2.0, 0.3, -1.5)
		cam.look_at(at)
		for f in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/poses_%s_4.png" % pair[0])
		x += 1
	get_tree().quit()
