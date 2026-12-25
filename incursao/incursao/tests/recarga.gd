extends Node3D
## Recarga quadro a quadro, uma linha por arma.
## godot --path . res://tests/recarga.tscn [-- fuzil glock ...]   Salva res://shots/recarga.png.
## Com `-- filme`, mostra a equipe e um inimigo recarregando ao vivo, para gravar com --write-movie.

const W := 260
const H := 300
const COLS := 8
const WHO := {"carabina_furtiva": "batedora", "pistola_silenciada": "batedora", "metralhadora": "pesado", "escopeta": "pesado", "fuzil_inimigo": "inimigo"}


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
	we.environment.ambient_light_energy = 0.9
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 160, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 24
	vp.add_child(cam)
	var list := Array(OS.get_cmdline_user_args())
	if "filme" in list:
		await _film(vp, cam)
		get_tree().quit()
		return
	if list.is_empty():
		list = ["fuzil", "carabina_furtiva", "metralhadora", "glock", "revolver", "escopeta", "sks", "fuzil_inimigo"]
	var sheet := Image.create(W * COLS, H * list.size(), false, Image.FORMAT_RGB8)
	for row in list.size():
		var g := Rig.new()
		vp.add_child(g)
		g.setup(WHO.get(list[row], "lider"))
		g.set_weapon(list[row], true)
		for i in 60:
			g.update(1.0 / 60.0, Vector3.ZERO, false, true, 0.0, false)
		g.reload_dry = true
		g.reload_missing = 6
		var u := 0.0
		for n in COLS:
			var goal: float = [0.05, 0.13, 0.22, 0.42, 0.57, 0.68, 0.86, 0.97][n]
			while u < goal:
				u += 1.0 / 60.0 / 2.4
				g.reload_u = u
				g.on_guard = true
				g.update(1.0 / 60.0, Vector3.ZERO, false, true, 0.0, false)
			var at := Vector3(0, 1.22, -0.2)
			cam.look_at_from_position(at + Vector3(-1.7, 0.35, -1.9), at)
			for f in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, row * H))
		g.free()
	sheet.save_png("res://shots/recarga.png")
	get_tree().quit()


func _film(vp: SubViewport, cam: Camera3D) -> void:
	vp.size = Vector2i(1152, 648)
	var show := TextureRect.new()
	show.texture = vp.get_texture()
	show.set_anchors_preset(Control.PRESET_FULL_RECT)
	show.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(show)
	cam.fov = 21
	cam.look_at_from_position(Vector3(-0.5, 1.55, -6.6), Vector3(0.0, 1.0, 0))
	for turn: Array in [["carabina_furtiva", "fuzil", "metralhadora", "fuzil_inimigo"], ["pistola_silenciada", "revolver", "escopeta", "ak47"]]:
		var rigs: Array[Rig] = []
		for i in 4:
			var g := Rig.new()
			vp.add_child(g)
			g.setup(["batedora", "lider", "pesado", "inimigo"][i])
			g.position = Vector3(1.65 - i * 1.1, 0, 0)
			g.rotation.y = 0.55
			g.set_weapon(turn[i], true)
			g.reload_missing = 6
			g.reload_dry = true
			rigs.append(g)
		var secs := 3.0
		for f in int((secs + 1.4) * 60):
			for g in rigs:
				var t := f / 60.0 - 0.6
				g.reload_u = t / secs if t >= 0.0 and t < secs else -1.0
				g.on_guard = g.reload_u >= 0.0
				g.update(1.0 / 60.0, Vector3.ZERO, false, true, 0.0, false)
			await get_tree().process_frame
		for g in rigs:
			g.free()
