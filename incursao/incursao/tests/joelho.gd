extends Node3D
## De joelho no chão atirando: pistola e arma longa, de lado, de frente e de costas.
## godot --path . res://tests/joelho.tscn [-- lider russo ...]   Salva res://shots/joelho.png, uma linha por pessoa.
## Com `maos`, só as mãos, de perto.

const W := 300
const H := 330
const GUNS := {"batedora": ["pistola_silenciada", "carabina_furtiva"], "lider": ["glock", "fuzil"], "pesado": ["escopeta", "metralhadora"]}
const VIEWS := [Vector3(1, 0.08, -0.15), Vector3(-0.35, 0.1, -1), Vector3(-1, 0.1, 0.1), Vector3(0.45, 0.25, 1)]


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.62, 0.60, 0.56)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	vp.add_child(we)
	for a: float in [150.0, 30.0]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, a, 0)
		sun.light_energy = 1.7
		vp.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(9, 9)
	ground.material_override = StandardMaterial3D.new()
	ground.material_override.albedo_color = Color(0.45, 0.42, 0.36)
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 22
	vp.add_child(cam)
	var who := Array(OS.get_cmdline_user_args())
	if "maos" in who: # as mãos na pistola, de perto
		who.erase("maos")
		cam.fov = 7
	if who.is_empty():
		who = ["lider", "batedora", "russo", "pistoleiro"]
	var sheet := Image.create(W * 7, H * who.size(), false, Image.FORMAT_RGB8)
	for row in who.size():
		var pair: Array = GUNS.get(who[row], ["m1911", "ak47"])
		for n in 7: # pistola nas quatro vistas; de lado, um inimigo mais alto e outro mais baixo que ele; arma longa
			var g := Rig.new()
			vp.add_child(g)
			g.setup(who[row])
			g.set_weapon(pair[1 if n == 6 else 0], true)
			for i in 90:
				g.update(1.0 / 60.0, Vector3.ZERO, true, true, [0.0, 0.0, 0.0, 0.0, 0.3, -0.25, 0.0][n], false)
			if n == 0:
				var j := g._joints
				print("%s: braço %.2f, ombro-pulso %.2f e %.2f, ombros %s %s, olho %s, arma %s" % [who[row], g.len_arm[0] + g.len_arm[1], j[0].distance_to(j[7]), j[1].distance_to(j[8]), j[0].snappedf(0.01), j[1].snappedf(0.01), g.eye.snappedf(0.01), g.gun.position.snappedf(0.01)])
			var at := Vector3(0, 0.72, -0.2) if cam.fov > 10.0 else g.gun.transform * Vector3(0, -0.02, 0.02)
			cam.look_at_from_position(at + (VIEWS[n % 4 if n < 4 else 0] as Vector3).normalized() * 4.6, at)
			for f in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, row * H))
			g.free()
	sheet.save_png("res://shots/joelho.png")
	get_tree().quit()
