extends Node3D
## Troca de armas quadro a quadro: sacar a secundária e voltar à principal, de lado e de frente.
## godot --path . res://tests/saque.tscn [-- lider pesado ...] [parado]
## Salva res://shots/saque_<quem>.png. Com `parado`, a troca é sem mirar. Com `posturas`, salva
## saque_posturas.png: os três com a outra arma no corpo, correndo, agachados e caídos.

const W := 230
const H := 330
const COLS := 9
const GUNS := {"batedora": ["carabina_furtiva", "pistola_silenciada"], "lider": ["fuzil", "glock"], "pesado": ["metralhadora", "escopeta"]}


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
	we.environment.ambient_light_energy = 1.2
	vp.add_child(we)
	for a: float in [150.0, 40.0]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, a, 0)
		sun.light_energy = 1.6
		vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 24
	vp.add_child(cam)
	var who := Array(OS.get_cmdline_user_args())
	var idle := "parado" in who
	who.erase("parado")
	if "posturas" in who:
		await _postures(vp, cam)
		get_tree().quit()
		return
	for k: String in who if who else ["lider"]:
		var sheet := Image.create(W * COLS, H * 4, false, Image.FORMAT_RGB8)
		var g := Rig.new()
		vp.add_child(g)
		g.setup(k)
		g.set_weapon(GUNS[k][0], true, GUNS[k][1])
		for i in 60:
			g.update(1.0 / 60.0, Vector3.ZERO, false, not idle, 0.0, false)
		for way in 2:
			var to := 1 - way
			g.set_weapon(GUNS[k][to], false, GUNS[k][1 - to], to == 1)
			var n := 0
			for f in 90:
				if n < COLS and g.duo.u >= 0.0 and g.duo.u >= [0.0, 0.12, 0.25, 0.36, 0.46, 0.55, 0.66, 0.80, 2.0][n] or f == 85:
					for view in 2:
						var at := Vector3(0, 1.0, -0.1)
						cam.look_at_from_position(at + (Vector3(4.2, 0.4, -1.0) if view == 0 else Vector3(-1.3, 0.3, -4.1)), at)
						for w in 2:
							await get_tree().process_frame
						await RenderingServer.frame_post_draw
						var im := vp.get_texture().get_image()
						im.convert(Image.FORMAT_RGB8)
						sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n * W, (way * 2 + view) * H))
					n += 1
				g.update(1.0 / 60.0, Vector3.ZERO, false, not idle, 0.0, false)
		sheet.save_png("res://shots/saque_%s.png" % k)
		g.free()
	get_tree().quit()


func _postures(vp: SubViewport, cam: Camera3D) -> void:
	vp.size = Vector2i(300, H)
	var sheet := Image.create(300 * 7, H * 3, false, Image.FORMAT_RGB8)
	for row in 3:
		var k: String = GUNS.keys()[row]
		for n in 7: # arma principal: parado e correndo, de costas; secundária: correndo, de lado e de frente, agachado, de joelho, caído
			var side := n > 1
			var g := Rig.new()
			vp.add_child(g)
			g.setup(k)
			g.set_weapon(GUNS[k][1 if side else 0], true, GUNS[k][0 if side else 1], side)
			var v := Vector3(0, 0, [0.0, -6.0, -6.0, -6.0, -1.6, 0.0, 0.0][n])
			for i in 70 + n * 3:
				g.update(1.0 / 60.0, v, n in [4, 5], n == 5, 0.0, false)
			if n == 6:
				g.push = Vector3(0.3, 0, 1.2)
				for i in 300:
					g.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, true)
			var at := Vector3(0, 0.95 if n < 6 else 0.3, 0.0 if n < 6 else 0.4)
			cam.look_at_from_position(at + [Vector3(1.6, 0.5, 4.6), Vector3(1.6, 0.5, 4.6), Vector3(4.8, 0.4, -0.6), Vector3(-1.4, 0.4, -4.7), Vector3(3.2, 0.4, -3.6), Vector3(3.2, 0.4, -3.6), Vector3(3.6, 3.0, -1.0)][n], at)
			for w in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, 300, H), Vector2i(n * 300, row * H))
			g.free()
	sheet.save_png("res://shots/saque_posturas.png")
