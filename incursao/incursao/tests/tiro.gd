extends Node3D
## Correr, frear, erguer a arma, dar uma rajada e ficar em guarda, quadro a quadro, de lado e de frente.
## godot --path . res://tests/tiro.tscn [-- lider russo ...]   Salva res://shots/tiro_<quem>.png.

const W := 250
const H := 300
const COLS := 12
const GUNS := {"batedora": "carabina_furtiva", "lider": "fuzil", "pesado": "metralhadora"}


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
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
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(60, 60)
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 26
	vp.add_child(cam)
	var who := Array(OS.get_cmdline_user_args())
	for k: String in who if who else ["lider"]:
		var sheet := Image.create(W * COLS, H * 4, false, Image.FORMAT_RGB8)
		for view in 2:
			var body := Node3D.new()
			vp.add_child(body)
			var g := Rig.new()
			body.add_child(g)
			g.setup(k)
			g.set_weapon(GUNS.get(k, "ak47"), true)
			var v := Vector3(0, 0, -6.0)
			for i in 90:
				g.update(1.0 / 60.0, v, false, false, 0.0, false)
			var t := 0.0
			var shot := 0
			var fire := 0.0
			while shot < COLS * 2:
				var want := 6.0 if t < 0.35 else 0.0
				v = v.lerp(Vector3(0, 0, -want), 1.0 - exp(-(7.5 if want > 0.0 else 9.0) / 60.0))
				body.position += v / 60.0
				if t > 1.05 and t < 1.75: # rajada
					fire -= 1.0 / 60.0
					if fire <= 0.0:
						fire = 0.1
						g.shot(1.0)
				g.on_guard = t > 1.95
				g.update(1.0 / 60.0, v, false, t > 0.45 and t < 1.95, 0.0, false)
				t += 1.0 / 60.0
				if t >= shot * 0.1:
					var at := body.position + Vector3(0, 0.9, 0)
					cam.look_at_from_position(at + (Vector3(5.0, 0.5, -0.4) if view == 0 else Vector3(-1.6, 0.4, -4.8)), at)
					for f in 2:
						await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var im := vp.get_texture().get_image()
					im.convert(Image.FORMAT_RGB8)
					sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(shot % COLS * W, (view * 2 + shot / COLS) * H))
					shot += 1
			body.free()
		sheet.save_png("res://shots/tiro_%s.png" % k)
	get_tree().quit()
