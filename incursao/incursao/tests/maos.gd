extends Node3D
## Braços e mãos de perto: mirando, em guarda e recarregando, de quatro lados.
## godot --path . res://tests/maos.tscn [-- pesado lider perto]   Salva res://shots/maos_<quem>.png.
## Com `perto`, só as mãos.

const W := 300
const H := 300
const GUNS := {"batedora": ["carabina_furtiva", "pistola_silenciada"], "lider": ["fuzil", "revolver", "glock"], "pesado": ["metralhadora", "escopeta", "glock"], "inimigo": ["ak47", "beretta92"]}
const SIDES := [Vector3(-1, 0.25, -1.2), Vector3(0.05, 0.2, -1.6), Vector3(1.3, 0.25, -0.9), Vector3(0.3, 1.5, -0.7)]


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
	we.environment.ambient_light_energy = 0.8
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 165, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 26
	vp.add_child(cam)
	var args := Array(OS.get_cmdline_user_args())
	var close := "perto" in args
	args.erase("perto")
	for who: String in GUNS:
		if not args.is_empty() and who not in args:
			continue
		var sheet := Image.create(W * 12, H * GUNS[who].size(), false, Image.FORMAT_RGB8)
		for row: int in GUNS[who].size():
			for m in 3: # mirando, em guarda, recarregando
				var g := Rig.new()
				vp.add_child(g)
				g.setup(who)
				g.set_weapon(GUNS[who][row], true)
				g.on_guard = m > 0
				for i in 80:
					g.reload_u = 0.36 + i * 0.001 if m == 2 else -1.0
					g.update(1.0 / 60.0, Vector3.ZERO, false, m == 0, 0.0, false)
				var at := Vector3(0.02, 1.27 if m > 0 else 1.38, -0.18)
				for v in SIDES.size():
					if close:
						at = g.gun.transform * Vector3(0, -0.02, -0.05 if g.reach > 0.4 else -0.12)
					cam.look_at_from_position(at + (SIDES[v] as Vector3).normalized() * (0.95 if close else 2.5), at)
					for f in 2:
						await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var im := vp.get_texture().get_image()
					im.convert(Image.FORMAT_RGB8)
					sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((m * 4 + v) * W, row * H))
				g.free()
		sheet.save_png("res://shots/maos_%s%s.png" % [who, "_perto" if close else ""])
	get_tree().quit()
