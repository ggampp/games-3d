extends SceneTree
## Põe uma captura de vídeo no corpo de um personagem, com as medidas dele, e fotografa.
## godot --audio-driver Dummy --path . --script video/mostrar.gd -- video/saida/exercicio.json [lider] [graus da câmera] [quantas fotos]
## Salva video/saida/<nome>_corpo.jpg. É só para ver: o movimento ainda precisa de contatos, laço e testes.
enum { SH_L, SH_R, HIP_L, HIP_R, HEAD, EL_L, EL_R, HA_L, HA_R, KN_L, KN_R, AN_L, AN_R, TOE_L, TOE_R }
var rows: Array
var rig: Rig
var flat := [0.0, 0.0] ## inclinação do pé pousado, para descontar


func _initialize() -> void:
	run.call_deferred()


func _at(row: Array, j: int) -> Vector3:
	return Vector3(row[j * 3], row[j * 3 + 1], row[j * 3 + 2])


func _median(list: Array) -> float:
	list.sort()
	return list[list.size() / 2]


func _tilt(row: Array, i: int) -> float:
	var d := _at(row, TOE_L + i) - _at(row, AN_L + i)
	return atan2(d.y, Vector2(d.x, d.z).length())


## Os 13 pontos nas medidas do personagem: direções da captura, comprimentos dele, chão no lugar.
func points(row: Array) -> PackedVector3Array:
	var q := PackedVector3Array()
	q.resize(13)
	var legs := 0.0
	var arms := 0.0
	for i in 2:
		legs += (_at(row, KN_L + i) - _at(row, HIP_L + i)).length() + (_at(row, AN_L + i) - _at(row, KN_L + i)).length()
		arms += (_at(row, EL_L + i) - _at(row, SH_L + i)).length() + (_at(row, HA_L + i) - _at(row, EL_L + i)).length()
	var size: float = (rig.len_leg[0] + rig.len_leg[1]) * 2.0 / legs
	var grow: float = (rig.len_arm[0] + rig.len_arm[1]) * 2.0 / arms
	var belly := (_at(row, HIP_L) + _at(row, HIP_R)) * 0.5
	var chest := (_at(row, SH_L) + _at(row, SH_R)) * 0.5
	var up := (chest - belly).normalized()
	var nod := (_at(row, HEAD) - chest).normalized().lerp(up, 0.35).normalized() # as orelhas ficam à frente do alto da cabeça
	var base := Vector3(belly.x * size, belly.y * size + rig.ankle_h, belly.z * size)
	var wide := (rig.hips[1] - rig.hips[0]).length() * 0.5
	var across := (_at(row, HIP_R) - _at(row, HIP_L)).normalized()
	q[HIP_L] = base - across * wide
	q[HIP_R] = base + across * wide
	var top := base + up * ((rig.shoulders[0] + rig.shoulders[1]) * 0.5 - (rig.hips[0] + rig.hips[1]) * 0.5).length()
	wide = (rig.shoulders[1] - rig.shoulders[0]).length() * 0.5
	across = (_at(row, SH_R) - _at(row, SH_L)).normalized()
	q[SH_L] = top - across * wide
	q[SH_R] = top + across * wide
	q[HEAD] = top + nod * (rig._crown() - (rig.shoulders[0] + rig.shoulders[1]) * 0.5).length()
	for i in 2:
		var foot: Vector3 = _at(row, AN_L + i) * size + Vector3(0, rig.ankle_h, 0)
		q[KN_L + i] = Rig._joint(q[HIP_L + i], foot, rig.len_leg[0], rig.len_leg[1], _at(row, KN_L + i) - (_at(row, HIP_L + i) + _at(row, AN_L + i)) * 0.5)
		q[AN_L + i] = q[KN_L + i] + (foot - q[KN_L + i]).limit_length(rig.len_leg[1])
		var hand: Vector3 = q[SH_L + i] + (_at(row, HA_L + i) - _at(row, SH_L + i)) * grow
		hand.y = maxf(hand.y, 0.06)
		q[EL_L + i] = Rig._joint(q[SH_L + i], hand, rig.len_arm[0], rig.len_arm[1], _at(row, EL_L + i) - (_at(row, SH_L + i) + _at(row, HA_L + i)) * 0.5)
		q[HA_L + i] = q[EL_L + i] + (hand - q[EL_L + i]).limit_length(rig.len_arm[1])
	return q


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://" + args[0]))
	rows = data.samples
	var turn := deg_to_rad(float(args[2]) if args.size() > 2 else 90.0)
	var shots := int(args[3]) if args.size() > 3 else 10
	for i in 2:
		var high := 0.0 # pé chapado: o ângulo de quando ele está mais em pé
		for r: Array in rows: high = maxf(high, _at(r, HIP_L + i).y)
		var all := []
		for r: Array in rows:
			if _at(r, HIP_L + i).y > high * 0.9: all.append(_tilt(r, i))
		flat[i] = _median(all)
	var world := Node3D.new()
	root.add_child(world)
	rig = Rig.new()
	world.add_child(rig)
	rig.setup(args[1] if args.size() > 1 else "lider")
	rig.unarm()
	rig.captured = true
	for i in 3: rig.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, false) # uma pose comum antes: _note_limbs parte dela
	rig._note_limbs()
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	world.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.62, 0.66, 0.70)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.7
	world.add_child(we)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(8, 8)
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 32.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(sin(turn) * 4.6, 1.2, cos(turn) * 4.6), Vector3(0, 0.75, 0))
	cam.make_current()
	var sheet: Image
	var cols := 5
	for n in shots:
		var row: Array = rows[roundi((n + 0.5) * rows.size() / shots) % rows.size()]
		var feet := []
		for i in 2:
			var d := _at(row, TOE_L + i) - _at(row, AN_L + i)
			feet.append(Basis(Vector3.UP, atan2(-d.x, -d.z)) * Basis(Vector3.RIGHT, clampf(_tilt(row, i) - flat[i], -1.2, 0.6)))
		rig._pose_points(points(row), feet, true)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(480, 270, Image.INTERPOLATE_LANCZOS)
		if sheet == null: sheet = Image.create_empty(480 * cols, 270 * ceili(shots / float(cols)), false, Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(n % cols * 480, n / cols * 270))
	var out := "res://" + args[0].get_basename() + "_corpo.jpg"
	sheet.save_jpg(out, 0.88)
	print("salvo ", out, " ", rows.size(), " passos")
	quit()
