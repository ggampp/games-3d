extends Node3D
## A postura de quem para, anda, corre e mira andando: quanto o tronco e a cabeça se inclinam, medido na articulação.
## Com janela, fotografa de lado em res://shots/postura_<quem>.png, sete momentos da passada em cada linha.
## godot --headless --fixed-fps 60 --path . res://tests/postura.tscn [-- lider russo ...]

const W := 230
const H := 330
const COLS := 7
const GUNS := {"batedora": "carabina_furtiva", "lider": "fuzil", "pesado": "metralhadora"}
var fails := 0


func _ready() -> void:
	seed(4)
	Relief.clear()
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
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(200, 200)
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 24
	vp.add_child(cam)
	var who := Array(OS.get_cmdline_user_args())
	for k: String in who if who else ["lider", "batedora", "pesado", "russo"]:
		var sheet := Image.create(W * COLS, H * 4, false, Image.FORMAT_RGB8)
		var body := Node3D.new()
		vp.add_child(body)
		var g := Rig.new()
		body.add_child(g)
		g.setup(k)
		g.set_weapon(GUNS.get(k, "ak47"), true)
		g.captured = true
		var pace := Passada.new(g)
		var line := {}
		for step: Array in [["parado", 0.0, false], ["andando", pace.body.walk, false], ["correndo", pace.body.run, false], ["mirando", pace.body.walk * 0.65, true]]:
			var v := Vector3(0, 0, -float(step[1]))
			var trunk := 0.0
			var head := 0.0
			var back := 0.0
			var most := -99.0
			var least := 99.0
			for i in 170:
				body.position += v / 60.0
				pace.m.position = body.position
				pace.m.velocity = v
				pace.m.aiming = step[2]
				pace.step(v)
				g.update(1.0 / 60.0, v, false, step[2], 0.0, false)
				if i < 90:
					continue
				var a := _lean(g, "Hips", "Neck")
				trunk += a / 80.0
				most = maxf(most, a)
				least = minf(least, a)
				back += (_lean(g, "Spine2", "Neck") - _lean(g, "Hips", "Spine")) / 80.0
				head += rad_to_deg(asin(clampf(g.head_gear.global_basis.z.normalized().y, -1.0, 1.0))) / 80.0
				if DisplayServer.get_name() != "headless" and i % 6 == 0 and (i - 90) / 6 < COLS:
					cam.look_at_from_position(body.position + Vector3(4.8, 1.0, 0), body.position + Vector3(0, 0.92, 0))
					for f in 2:
						await get_tree().process_frame
					await RenderingServer.frame_post_draw
					var im := vp.get_texture().get_image()
					im.convert(Image.FORMAT_RGB8)
					sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i - 90) / 6 * W, line.size() * H))
			line[step[0]] = trunk
			print("%-9s %-9s tronco %5.1f° (%.1f a %.1f)  costas curvas %5.1f°  cabeça %5.1f°" % [k, step[0], trunk, least, most, back, head])
		check(k + " corre inclinado", line.correndo > 11.0 and line.correndo < 24.0, line.correndo)
		# o andar do inimigo, a 4,2 m/s, já é um trote: a diferença nele é pequena
		check(k + " corre mais inclinado do que anda", line.correndo > line.andando + 2.0, line)
		if DisplayServer.get_name() != "headless":
			sheet.save_png("res://shots/postura_%s.png" % k)
		body.free()
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


## Inclinação para a frente, em graus, da linha entre duas juntas.
func _lean(g: Rig, from: String, to: String) -> float:
	var s := g.sk
	var a := s.global_transform * s.get_bone_global_pose(g._rest[from][0]).origin
	var b := s.global_transform * s.get_bone_global_pose(g._rest[to][0]).origin
	return rad_to_deg(atan2(-(b.z - a.z), b.y - a.y))


func check(what: String, ok: bool, more: Variant = "") -> void:
	print("%s  %s%s" % ["ok   " if ok else "FALHA", what, "" if ok else "  " + str(more)])
	fails += 0 if ok else 1
