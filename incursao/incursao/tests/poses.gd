extends Node3D
## Poses de cada personagem parado, andando e correndo, com a arma baixa e mirando.
## godot --path . res://tests/poses.tscn [-- lider inimigo ...] [-- armas [fal uzi ...]]   Salva res://shots/pose_<quem>.png:
## uma linha por ação (de lado, de frente, de costas em três quartos), pose_<quem>_perto.png (mira de perto)
## e pose_<quem>_ciclo.png (oito instantes de cada passada).

const GUNS := {"batedora": "carabina_furtiva", "lider": "fuzil", "pesado": "metralhadora", "inimigo": "fuzil_inimigo"}
## nome, velocidade local, agachado, mirando, segundos simulados
const ACTIONS := [
	["parado", Vector3.ZERO, false, false, 1.0], ["mirando", Vector3.ZERO, false, true, 1.0],
	["andando", Vector3(0, 0, -3.4), false, false, 1.13], ["andando_mirando", Vector3(0, 0, -2.2), false, true, 1.13],
	["lado_mirando", Vector3(2.2, 0, 0), false, true, 1.2], ["recuando_mirando", Vector3(0, 0, 2.2), false, true, 1.13],
	["correndo", Vector3(0, 0, -6.1), false, false, 1.05], ["agachado_mirando", Vector3(0, 0, 0), true, true, 1.0],
	["agachado", Vector3.ZERO, true, false, 1.0], ["recarregando", Vector3.ZERO, false, false, 1.0],
]
const SECOND := {"batedora": "pistola_silenciada", "lider": "revolver", "pesado": "escopeta", "inimigo": "fuzil_inimigo"}
const CYCLES := [[Vector3(0, 0, -2.2), false, true, Vector3(1, 0.1, 0)], [Vector3(0, 0, -3.4), false, false, Vector3(1, 0.1, 0)],
	[Vector3(2.2, 0, 0), false, true, Vector3(0.1, 0.1, -1)], [Vector3(0, 0, 2.2), false, true, Vector3(1, 0.1, 0)], [Vector3(0, 0, -6.1), false, false, Vector3(1, 0.1, 0)]]
const VIEWS := [Vector3(1, 0.12, 0.02), Vector3(0.12, 0.12, -1), Vector3(0.55, 0.3, 0.85)]
const W := 330
const H := 400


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
	sun.rotation_degrees = Vector3(-45, 130, 0)
	vp.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(6, 6)
	vp.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 26
	vp.add_child(cam)
	var who := OS.get_cmdline_user_args()
	if "armas" in who: # as armas do arsenal nas mãos de cada um, mirando e em repouso; aceita nomes
		var list := Arsenal.GUNS.keys().filter(func(w: String) -> bool: return w in who or Array(who).all(func(x: String) -> bool: return not Arsenal.GUNS.has(x)))
		for k: String in ["batedora", "lider", "pesado", "inimigo"]:
			var rifles := Image.create(W * list.size(), H * 2, false, Image.FORMAT_RGB8)
			var n := 0
			for up: bool in [true, false]:
				for w: String in list:
					var g := Rig.new()
					vp.add_child(g)
					g.setup(k)
					g.set_weapon(w, true)
					for i in 70:
						g.update(1.0 / 60.0, Vector3.ZERO, false, up, 0.0, false)
					var c := Vector3(0.05, 1.35, -0.32) if up else Vector3(0.1, 0.92, -0.1)
					cam.look_at_from_position(c + Vector3(1, 0.12, -0.35 if up else -0.9).normalized() * (3.0 if up else 4.4), c)
					await _snap(vp, rifles, n)
					n += 1
					g.free()
			rifles.save_png("res://shots/armas_nas_maos_%s.png" % k)
		get_tree().quit()
		return
	for k: String in GUNS:
		if not who.is_empty() and k not in who:
			continue
		var sheet := Image.create(W * VIEWS.size() * 3, H * 4, false, Image.FORMAT_RGB8)
		var at := 0
		for a: Array in ACTIONS:
			var g := Rig.new()
			vp.add_child(g)
			g.setup(k)
			g.set_weapon(GUNS[k], true)
			g.on_guard = a[0] == "recarregando"
			for i in int(a[4] * 60):
				g.update(1.0 / 60.0, a[1], a[2], a[3], 0.0, false)
			for v in VIEWS.size():
				var c := Vector3(0, 0.95, -0.1)
				cam.look_at_from_position(c + (VIEWS[v] as Vector3).normalized() * 5.0, c)
				for f in 2:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((at % 3) * W * VIEWS.size() + v * W, at / 3 * H))
			at += 1
			g.free()
		sheet.save_png("res://shots/pose_%s.png" % k)
		# mira de perto, com cada arma, em pé e agachado
		var near := Image.create(W * 6, H * 2, false, Image.FORMAT_RGB8)
		at = 0
		for w: String in [GUNS[k], SECOND[k]]:
			for low: bool in [false, true]:
				var g := Rig.new()
				vp.add_child(g)
				g.setup(k)
				g.set_weapon(w, true)
				for i in 70:
					g.update(1.0 / 60.0, Vector3.ZERO, low, true, 0.0, false)
				var c := g.eye + Vector3(-0.02, -0.12, -0.2)
				for v: Vector3 in [Vector3(1, 0.05, -0.1), Vector3(-0.35, 0.1, -1), Vector3(0.45, 0.35, 1)]:
					cam.look_at_from_position(c + v.normalized() * 2.4, c)
					await _snap(vp, near, at)
					at += 1
				g.free()
		near.save_png("res://shots/pose_%s_perto.png" % k)
		var cycle := Image.create(W * 8, H * CYCLES.size(), false, Image.FORMAT_RGB8)
		at = 0
		for a: Array in CYCLES:
			var g := Rig.new()
			vp.add_child(g)
			g.setup(k)
			g.set_weapon(GUNS[k], true)
			for i in 60:
				g.update(1.0 / 60.0, a[0], a[1], a[2], 0.0, false)
			for n in 8:
				var goal := n / 8.0
				for i in 80:
					g.update(1.0 / 120.0, a[0], a[1], a[2], 0.0, false)
					if absf(wrapf(g.phase - goal, -0.5, 0.5)) < 0.02:
						break
				var c := Vector3(0, 0.95, -0.1)
				cam.look_at_from_position(c + (a[3] as Vector3).normalized() * 5.0, c)
				await _snap(vp, cycle, at)
				at += 1
			g.free()
		cycle.save_png("res://shots/pose_%s_ciclo.png" % k)
	get_tree().quit()


func _snap(vp: SubViewport, sheet: Image, at: int) -> void:
	for f in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var cols := sheet.get_width() / W
	sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(at % cols * W, at / cols * H))
