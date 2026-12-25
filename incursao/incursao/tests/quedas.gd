extends Node3D
## Quedas quadro a quadro: tiro de frente, de lado, pelas costas correndo, na cabeça e explosão.
## godot --path . res://tests/quedas.tscn [-- lider]   Salva res://shots/quedas_<quem>.png.

const W := 300
const H := 260
const TIMES := [0.0, 0.12, 0.25, 0.4, 0.6, 0.9, 1.4, 3.0]
## empurrão, velocidade que tinha, quanto apaga na hora, arma, correndo
const CASES := [
	[Vector3(0, 0, 1.2), Vector3.ZERO, 0.2, "ak47"], [Vector3(1.3, 0, 0.2), Vector3.ZERO, 0.1, "fal"], [Vector3(0, 0, -1.4), Vector3(0, 0, -4.5), 0.3, "mp5"],
	[Vector3(0, 0, 1.0), Vector3.ZERO, 1.0, "glock"], [Vector3(-3.0, 2.4, 1.0), Vector3.ZERO, 0.5, "sks"], [Vector3(0, 0, 0.5), Vector3.ZERO, 0.1, "m14"],
]


func _ready() -> void:
	seed(4)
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
	we.environment.ambient_light_energy = 0.8
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 130, 0)
	sun.shadow_enabled = true
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	ground.mesh = plane
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.50, 0.47, 0.38)
	ground.material_override = m
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	var who := "inimigo"
	if OS.get_cmdline_user_args().size() > 0:
		who = OS.get_cmdline_user_args()[0]
	var sheet := Image.create(W * TIMES.size(), H * CASES.size(), false, Image.FORMAT_RGB8)
	for c in CASES.size():
		var g := Rig.new()
		vp.add_child(g)
		g.setup(who)
		g.set_weapon(CASES[c][3], true)
		for i in 60:
			g.update(1.0 / 60.0, CASES[c][1], false, c in [0, 3], 0.0, false)
		g.push = CASES[c][0]
		g.carry = CASES[c][1]
		g.limp = CASES[c][2]
		var t := 0.0
		for n in TIMES.size():
			while t < TIMES[n]:
				g.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, true)
				t += 1.0 / 60.0
			var at := Vector3(0, 0.55, 0) + (Vector3(0, 0, -minf(t, 0.9) * 1.6) if c == 2 else Vector3.ZERO)
			cam.look_at_from_position(at + Vector3(3.6, 1.7, -2.6), at)
			for f in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, c * H))
		print("caso %d: parou em %.1f s%s" % [c, g.rag.age, "" if g.rag.asleep else " (ainda mexendo)"])
		g.free()
	sheet.save_png("res://shots/quedas_%s.png" % who)
	get_tree().quit()
