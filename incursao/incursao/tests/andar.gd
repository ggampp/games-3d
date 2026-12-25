extends Node3D
## Movimentação quadro a quadro, com o corpo andando de verdade pelo chão:
## arrancar, frear, virar no lugar, curva correndo e levantar depois de caído.
## godot --path . res://tests/andar.tscn [-- lider]   Salva res://shots/andar_<quem>.png.

const W := 250
const H := 300
const COLS := 10


func _ready() -> void:
	seed(4)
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
	var tiles := StandardMaterial3D.new() # quadriculado de meio metro, para ver se o pé desliza
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.fill(Color(0.50, 0.47, 0.38))
	img.set_pixel(0, 0, Color(0.42, 0.40, 0.33))
	img.set_pixel(1, 1, Color(0.42, 0.40, 0.33))
	tiles.albedo_texture = ImageTexture.create_from_image(img)
	tiles.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	tiles.uv1_scale = Vector3(40, 40, 1)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	ground.mesh = plane
	ground.material_override = tiles
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 26
	vp.add_child(cam)
	var who := "lider"
	if OS.get_cmdline_user_args().size() > 0:
		who = OS.get_cmdline_user_args()[0]
	var sheet := Image.create(W * COLS, H * 5, false, Image.FORMAT_RGB8)
	for row in 5:
		var body := Node3D.new()
		vp.add_child(body)
		var g := Rig.new()
		body.add_child(g)
		g.setup(who)
		g.set_weapon("fuzil", true)
		var v := Vector3.ZERO
		var yaw := 0.0
		if row == 4: # começa caído
			g.push = Vector3(0.3, 0, 1.0)
			for i in 200:
				g.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, i > 20)
		var step := [0.09, 0.09, 0.13, 0.12, 0.16][row] as float
		var t := -1.0 if row != 4 else 0.0
		var shot := 0
		while shot < COLS:
			var want := 0.0
			match row:
				0: want = 3.4 if t > 0.0 else 0.0
				1: want = 3.4 if t < 0.0 else 0.0
				2: yaw = clampf(t / 0.9, 0.0, 1.0) * 2.4
				3:
					want = 6.0
					yaw = clampf(t / 0.8, 0.0, 1.0) * 1.9
			var dir := Vector3.FORWARD.rotated(Vector3.UP, yaw)
			v = v.lerp(dir * want, 1.0 - exp(-7.5 / 60.0))
			body.rotation.y = yaw
			body.position += v / 60.0
			g.gaze = Vector2(0.7 if row == 2 and t < 0.5 and t > -0.2 else 0.0, 0)
			g.update(1.0 / 60.0, body.basis.inverse() * v, false, false, 0.0, false)
			t += 1.0 / 60.0
			if t >= shot * step:
				var at := body.position + Vector3(0, 0.9, 0)
				cam.look_at_from_position(at + Vector3(4.8, 1.3, -1.6), at)
				for f in 2:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(shot * W, row * H))
				shot += 1
		body.free()
	sheet.save_png("res://shots/andar_%s.png" % who)
	get_tree().quit()
