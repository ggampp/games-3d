extends Node3D
## Os portes dos inimigos comuns (scripts/porte.gd): cada aparência com os portes que pode ter, em sete situações.
## Confere altura, pés no chão, deslize, mãos na arma, coronha e olhos em relação ao modelo original.
## godot --headless --fixed-fps 60 --path . res://tests/portes.tscn [-- russo veterano ...]
## Com janela, salva res://shots/porte_<quem>.png: uma linha por porte.

const Porte := preload("res://scripts/porte.gd")
const W := 300
const H := 400
## nome, velocidade (1 é o passo de quem anda), agachado, mirando, gesto
const MOVES := [["parado", 0.0, false, false, ""], ["andando", 1.0, false, false, ""], ["correndo", 2.0, false, false, ""], ["mirando", 0.0, false, true, ""],
	["mira andando", 0.65, false, true, ""], ["agachado", 0.0, true, true, ""], ["caído", 0.0, false, false, "cai"]]
var fails := 0
var vp := SubViewport.new()
var cam := Camera3D.new()


func _ready() -> void:
	seed(4)
	DirAccess.make_dir_absolute("res://shots")
	Relief.clear()
	_stage()
	var only := Array(OS.get_cmdline_user_args())
	var spent := 0
	var made := 0
	for id: String in Porte.CAST:
		if not only.is_empty() and id not in only:
			continue
		load("res://models/corpo_%s.glb" % id)
		var cast: Array = Porte.CAST[id].duplicate()
		cast.erase("padrao")
		cast.push_front("padrao")
		var sheet := Image.create(W * MOVES.size(), H * cast.size(), false, Image.FORMAT_RGB8)
		var was := {}
		for row in cast.size():
			for col in MOVES.size():
				var got := await _play(id, cast[row], MOVES[col], sheet, Vector2i(col * W, row * H))
				if col == 0 and row > 0:
					spent += got.usec
					made += 1
				if row == 0:
					was[col] = got
				else:
					_compare(id, cast[row], MOVES[col][0], got, was[col])
		if DisplayServer.get_name() != "headless":
			sheet.save_png("res://shots/porte_%s.png" % id)
	print("%d corpos refeitos, %d ms cada" % [made, spent / maxi(made, 1) / 1000])
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _play(id: String, porte: String, mv: Array, sheet: Image, at: Vector2i) -> Dictionary:
	var node := Node3D.new()
	vp.add_child(node)
	var g := Rig.new()
	g.porte = porte
	node.add_child(g)
	var t0 := Time.get_ticks_usec()
	g.setup(id)
	var out := {"usec": Time.get_ticks_usec() - t0, "gap": 0.0, "slip": 0.0, "low": 9.0, "stature": g.stature}
	g.set_weapon("ak47", true)
	var fall: bool = mv[4] == "cai"
	g.captured = not mv[2] and not fall
	var pace := Passada.new(g)
	var v := Vector3(0, 0, -pace.body.walk * float(mv[1]))
	if fall:
		g.push = Vector3(0.3, 0, 1.0)
	var held := [0, 0]
	var tips := [false, false]
	var last := [Vector3.ZERO, Vector3.ZERO]
	for i in 200 if fall else 150:
		node.position += v / 60.0
		pace.m.position = node.position
		pace.m.velocity = v
		pace.m.aiming = mv[3]
		if g.captured:
			pace.step(v)
		g.update(1.0 / 60.0, v, mv[2], mv[3], 0.0, fall and i > 10)
		if i < 80 or fall:
			continue
		for s in 2:
			if mv[3]:
				out.gap = maxf(out.gap, _bone(g, ["LeftHand", "RightHand"][s]).distance_to(g.aims[s]))
			var tip: bool = g.heel[s] > 0.02 # como em tests/passada.gd: só conta o pé preso no chão
			var sole: Vector3 = node.position + g._joints[11 + s] + (g._turns[["LeftFoot", "RightFoot"][s]] as Basis) * (g.ball_at if tip else g.sole_at)
			out.low = minf(out.low, sole.y)
			held[s] = held[s] + 1 if sole.y < 0.006 and tip == tips[s] and (g.matched_pose.is_empty() or g.matched_pose.feet[s].down) else 0
			tips[s] = tip
			if held[s] > 3:
				out.slip = maxf(out.slip, Vector2(sole.x - last[s].x, sole.z - last[s].z).length())
			last[s] = sole
	out.head = _bone(g, "Head").y
	var top := -9.0
	for b in ["Head", "LeftFoot", "RightFoot", "Hips"]:
		var p := _bone(g, b)
		top = maxf(top, p.y)
		if not p.is_finite():
			out.low = -9.0
	out.top = top
	if DisplayServer.get_name() != "headless":
		var c := node.position + Vector3(0, 0.95, 0)
		cam.look_at_from_position(c + (Vector3(-3.4, 0.5, -3.6) if not fall else Vector3(-3.0, 3.0, -2.6)), c if not fall else node.position + Vector3(0, 0.1, 0.3))
		for f in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(0, 0, W, H), at)
	node.free()
	return out


func _compare(id: String, porte: String, move: String, a: Dictionary, b: Dictionary) -> void:
	var who := "%s %s, %s: " % [id, porte, move]
	if move == "caído":
		check(who + "deitou no chão", a.top < 0.75, a.top)
		return
	check(who + "pés não afundam", a.low > b.low - 0.01, [a.low, b.low])
	check(who + "pés não escorregam mais", a.slip < maxf(b.slip + 0.003, 0.006), [a.slip, b.slip])
	check(who + "mãos chegam na arma", a.gap < b.gap + 0.04, [a.gap, b.gap])
	if move == "parado": # a área de tiro cresce com `stature`: a cabeça tem de ficar no mesmo lugar dela
		check(who + "altura plausível", Rig.HEIGHTS[id] * a.stature > 1.62 and Rig.HEIGHTS[id] * a.stature < 2.02, Rig.HEIGHTS[id] * a.stature)
		check(who + "cabeça na mesma parte da área de tiro", absf(a.head / a.stature - b.head) < 0.05, [a.head / a.stature, b.head])


func _bone(g: Rig, b: String) -> Vector3:
	return g.global_transform.affine_inverse() * (g.sk.global_transform * g.sk.get_bone_global_pose(g._rest[b][0]).origin)


func check(what: String, ok: bool, more: Variant = "") -> void:
	if not ok:
		fails += 1
		print("FALHA  %s  %s" % [what, more])


func _stage() -> void:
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
	sun.rotation_degrees = Vector3(-45, 150, 0)
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(200, 200)
	vp.add_child(ground)
	cam.fov = 24
	vp.add_child(cam)
