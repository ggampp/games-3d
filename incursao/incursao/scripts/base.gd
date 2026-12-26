class_name Base
extends World
## Base Harpia: uma clareira na mata, ao norte de Manaus, onde a equipe escolhe a missão.
## Os postos (mapa, armas, campo de tiro, helicóptero) são interações que nunca se gastam.

const R := 25.0 ## raio da área cercada
const TABLE := Vector3(0, 0, -7.5)
const ARMORY := Vector3(-13, 0, -3)
const PAD := Vector3(14.5, 0, -5)
const GATE := Vector3(-15.5, 0, 12.5)
const PAD_R := 6.6
const PAD_YAW := 0.42 ## a porta fica virada para o pátio

static var returning := false ## voltando de uma missão: a equipe começa ao lado do helicóptero

var main: Node ## quem abre as telas
var _flag: MeshInstance3D


func build() -> void:
	start = Vector3(1.5, 0, 11)
	clima = "tarde"
	_begin()
	_light()
	_ground()
	_trees()
	_undergrowth()
	_backdrop()
	_fence()
	_command()
	_armory()
	_helipad()
	_range_gate()
	_quarters()
	_bake_navigation()


# --- terreno --------------------------------------------------------------------------

func _lay(gm: Material) -> void:
	_mesh(_box_mesh(Vector3(180, 4, 260)), gm, Vector3(0, -2, 0))
	var s := BoxShape3D.new()
	s.size = Vector3(HALF_X * 2, 4, 260)
	_collider(s, Vector3(0, -2, 0))


func _mask_at(p: Vector2) -> float:
	var worn := 1.0 - smoothstep(R - 5.0, R + 1.5, p.length() + 3.0 * _hill.get_noise_2d(p.x * 3.0, p.y * 3.0))
	return worn * (0.72 + 0.28 * _hill.get_noise_2d(p.x * 6.0 + 40.0, p.y * 6.0))


func _camp_trees() -> Array[Vector2]:
	return []


func path_dist(p: Vector2) -> float:
	return p.length() - R


func _is_clear(x: float, z: float, path_gap: float, _extra := 0.0) -> bool:
	return path_dist(Vector2(x, z)) > maxf(0.6, path_gap)


## Capitão na mesa do mapa, rondas e quem cuida das armas e do helicóptero.
func spawn_garrison() -> void:
	for g: Array in [
			["capitao", "mk18", "Capitão Moura", 2.5, [Vector3(-2.3, 0, -6.6)]],
			["guarnicao", "m4", "", 0.0, [Vector3(-3, 0, 19), Vector3(-17, 0, 7.5), Vector3(-10, 0, 14.5)]],
			["guarnicao", "m16", "", 0.0, [Vector3(5, 0, 18.5), Vector3(20, 0, 4), Vector3(8, 0, 4.5)]],
			["guarnicao", "", "", -1.5, [Vector3(-15.2, 0, -4.4)]],
			["guarnicao", "m4", "", 2.6, [Vector3(10.0, 0, 1.8)]]]:
		var n := Guard.new()
		n.look = g[0]
		n.gun = g[1]
		n.title = g[2]
		n.facing = g[3]
		n.route.assign(g[4])
		n.position = g[4][0] + Vector3.UP * 0.05
		add_child(n)


# --- postos ---------------------------------------------------------------------------

func _post(pos: Vector3, radius: float, label: String, title: String, action: Callable) -> void:
	Game.interactables.append({"pos": pos, "radius": radius, "time": 0.15, "only": "", "label": label, "title": title, "keep": true, "action": action})


## Cobertura de lona sobre quatro mastros.
func _awning(at: Vector3, size: Vector2, high: float, tone: Color) -> void:
	var wood := mat(Color(0.27, 0.19, 0.12))
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			_mesh(_cyl(0.05, 0.06, high, 8), wood, at + Vector3(sx * size.x, high * 0.5, sz * size.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	var spot := func(i: int, j: int) -> Vector3:
		var u := float(i) / n
		var v := float(j) / n
		var sag := 0.42 * (1.0 - pow(absf(u * 2.0 - 1.0), 1.6)) # cumeeira no meio, abas caídas
		return Vector3((u - 0.5) * size.x * 1.12, high + sag - 0.10 * sin(v * PI), (v - 0.5) * size.y * 1.12)
	for i in n:
		for j in n:
			for k: Array in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				st.set_uv(Vector2(i + k[0], j + k[1]) * 0.5)
				st.add_vertex(spot.call(i + k[0], j + k[1]))
	st.generate_normals()
	var m := Rig._textured("lona").duplicate() as StandardMaterial3D
	m.albedo_color = tone
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(st.commit(), m, at)


## Tenda de comando e, na frente dela, a mesa com o mapa da região.
func _command() -> void:
	_shelter("tenda", Vector3(0, 0, -16.5), 0.0, [
		[Vector3(6.8, 2, 0.3), Vector3(0, 1, -3.3)], [Vector3(0.3, 2, 6.8), Vector3(-3.35, 1, 0)], [Vector3(0.3, 2, 6.8), Vector3(3.35, 1, 0)],
		[Vector3(2.6, 2, 0.3), Vector3(-2.1, 1, 3.3)], [Vector3(2.6, 2, 0.3), Vector3(2.1, 1, 3.3)]])
	_prop("mesa_radio", Vector3(0, 0, -18.3))
	_lamp(Vector3(0, 2.3, -16.5), 7.0)
	_awning(TABLE, Vector2(5.4, 4.2), 2.65, Color(0.58, 0.68, 0.46))
	var wood := mat(Color(0.30, 0.21, 0.13))
	_mesh(_box_mesh(Vector3(2.9, 0.07, 1.75)), wood, TABLE + Vector3.UP * 0.86)
	for sx: float in [-1.3, 1.3]:
		for sz: float in [-0.75, 0.75]:
			_mesh(_box_mesh(Vector3(0.09, 0.84, 0.09)), wood, TABLE + Vector3(sx, 0.42, sz))
	var sheet := StandardMaterial3D.new()
	sheet.albedo_texture = Amazonia.picture(self)
	sheet.albedo_color = Color(3.2, 3.1, 2.7) # papel: mais claro que a tela
	sheet.roughness = 0.9
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.7, 1.52)
	_mesh(plane, sheet, TABLE + Vector3.UP * 0.90)
	var pin := mat(Color(0.72, 0.13, 0.08), 0.4)
	for m: Dictionary in Missions.LIST: # um alfinete por missão, no lugar certo
		var p := Amazonia.to_px(m.at) / Amazonia.SIZE - Vector2(0.5, 0.5)
		_mesh(_cyl(0.028, 0.004, 0.13, 8), pin, TABLE + Vector3(p.x * 2.7, 0.965, p.y * 1.52))
	_lamp(TABLE + Vector3(0, 2.35, 0), 5.0).light_energy = 1.5
	var s := BoxShape3D.new()
	s.size = Vector3(2.9, 0.95, 1.75)
	_collider(s, TABLE + Vector3.UP * 0.47)
	_post(TABLE, 2.9, "Escolher a missão no mapa", "Mapa das missões", func() -> void: main.open_map())
	# bandeira
	var pole := Vector3(5.6, 0, -10.5)
	_mesh(_cyl(0.035, 0.05, 7.4, 10), mat(Color(0.62, 0.62, 0.60), 0.45, 0.4), pole + Vector3.UP * 3.7)
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(1.7, 1.19)
	cloth.subdivide_width = 14
	cloth.subdivide_depth = 2
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.center_offset = Vector3(0.88, 0, 0)
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/bandeira.gdshader")
	_flag = _mesh(cloth, skin, pole + Vector3.UP * 6.65)
	var pc := CylinderShape3D.new()
	pc.radius = 0.12
	pc.height = 4.0
	_collider(pc, pole + Vector3.UP * 2.0)


## Bancada com as armas da equipe à mostra.
func _armory() -> void:
	_awning(ARMORY, Vector2(4.2, 5.4), 2.6, Color(0.52, 0.62, 0.42))
	var guns := ["ak47", "m4", "spas12", "mk18", "mossberg", "m16", "remington", "fal"]
	for i in 2:
		var at := ARMORY + Vector3(-0.6, 0, -1.15 + i * 2.3)
		_prop("bancada", at, PI / 2)
		var s := BoxShape3D.new()
		s.size = Vector3(0.8, 0.8, 1.55)
		_collider(s, at + Vector3.UP * 0.4)
		for k in 4: # deitadas de lado sobre o tampo
			var n := MeshInstance3D.new()
			n.mesh = Rig._merged(guns[i * 4 + k], [[guns[i * 4 + k], Vector3.ZERO, Vector3.ZERO]])
			n.transform = Transform3D(Basis(Vector3.UP, 0.10 * (k - 1.5) + PI / 2) * Basis(Vector3.BACK, PI / 2), at + Vector3(-0.12, 0.835, -0.54 + k * 0.36))
			add_child(n)
	for c: Array in [[-2.1, -2.2, 0.2], [-2.2, 1.9, 0.8]]:
		_block("caixa", Vector3(1.08, 1.1, 1.08), ARMORY + Vector3(c[0], 0, c[1]), c[2])
	_prop("caixa_municao", ARMORY + Vector3(-1.9, 0, 0.2), 0.4)
	_prop("caixa_municao", ARMORY + Vector3(-1.95, 0, -0.75), 1.5)
	_lamp(ARMORY + Vector3(0, 2.3, 0), 5.0).light_energy = 1.3
	_post(ARMORY + Vector3(0.6, 0, 0), 2.7, "Escolher as armas", "Arsenal", func() -> void: main.open_arsenal())


func _helipad() -> void:
	_mesh(_cyl(PAD_R, PAD_R + 0.25, 0.07, 48), mat(Color(0.20, 0.20, 0.19), 0.95), PAD + Vector3.UP * 0.035)
	var paint := mat(Color(0.80, 0.77, 0.66), 0.8)
	var ring := TorusMesh.new()
	ring.inner_radius = PAD_R - 0.75
	ring.outer_radius = PAD_R - 0.45
	ring.rings = 48
	ring.ring_segments = 4
	_mesh(ring, paint, PAD + Vector3.UP * 0.07).scale.y = 0.12
	for b: Array in [[-1.1, 0.0, 0.42, 3.4], [1.1, 0.0, 0.42, 3.4], [0.0, 0.0, 2.2, 0.42]]:
		_mesh(_box_mesh(Vector3(b[2], 0.012, b[3])), paint, PAD + Vector3(b[0], 0.078, b[1]))
	_heli()
	heli.position = PAD + Vector3.UP * 0.07
	heli.rotation.y = PAD_YAW
	heli.solid(true)
	var hull := BoxShape3D.new() # o piso é alto: sem isto, a guarnição passaria por baixo
	hull.size = Vector3(3.2, 3.0, 7.8)
	_collider(hull, PAD + Vector3(0, 1.5, -3.2).rotated(Vector3.UP, PAD_YAW), PAD_YAW, Game.L_NAV)
	if returning:
		heli.spin = 1.0
		heli.stop_engine.call_deferred()
		heli.power = 0.01
	for i in 8:
		var a := TAU * i / 8.0
		_mesh(_cyl(0.07, 0.09, 0.10, 8), mat(Color(0.95, 0.62, 0.12), 0.3), PAD + Vector3(cos(a), 0, sin(a)) * (PAD_R + 0.5) + Vector3.UP * 0.05)
	for o: Array in [[8.2, 3.2, 0.2], [8.0, 4.0, 1.4], [8.9, 3.8, 2.4]]:
		_block("barril", Vector3(0.6, 0.9, 0.6), PAD + Vector3(-o[0] + 1.0, 0, o[1] + 3.2), o[2], false)
	_post(PAD + Heli.DOOR.rotated(Vector3.UP, PAD_YAW), 3.2, "Embarcar: escolher a missão", "Helicóptero", func() -> void: main.open_map())


func _range_gate() -> void:
	var wood := mat(Color(0.30, 0.21, 0.13))
	for sx: float in [-1.5, 1.5]:
		_mesh(_box_mesh(Vector3(0.16, 2.9, 0.16)), wood, GATE + Vector3(sx, 1.45, 0).rotated(Vector3.UP, 0.9))
	_mesh(_box_mesh(Vector3(3.5, 0.62, 0.08)), wood, GATE + Vector3.UP * 2.65, Vector3(0, 0.9, 0))
	_sign("CAMPO DE TIRO", GATE + Vector3(0, 2.65, 0.05).rotated(Vector3.UP, 0.9), 0.9, 96)
	_prop("manequim", GATE + Vector3(-2.6, 0, 0.4), 2.2)
	_prop("pneus", GATE + Vector3(1.9, 0, 2.0), 0.3)
	_post(GATE, 2.6, "Ir para o campo de tiro", "Campo de tiro", func() -> void: main.go("campo"))


func _sign(text: String, at: Vector3, yaw: float, px: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = px
	l.pixel_size = 0.0040
	l.modulate = Color(0.90, 0.84, 0.66)
	l.outline_size = 0
	l.position = at
	l.rotation.y = yaw
	add_child(l)


# --- arredores ------------------------------------------------------------------------

## Cerca de estacas, sacos de areia no portão e duas torres de vigia.
func _fence() -> void:
	var wood := mat(Color(0.24, 0.17, 0.11))
	var stakes: Array[Transform3D] = []
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var n := 210
	for i in n:
		var a := TAU * i / n
		if absf(angle_difference(a, PI / 2)) < 0.13: # portão ao sul
			continue
		var h := dice.randf_range(1.9, 2.35)
		stakes.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, dice.randf_range(-0.04, 0.04)) * Basis.from_scale(Vector3(1, h, 1)), Vector3(cos(a), 0, sin(a)) * (R - 0.6) + Vector3.UP * h * 0.5))
	_scatter(_cyl(0.035, 0.085, 1.0, 6), wood, stakes, 90.0, true)
	for i in 40: # a cerca e o portão seguram todo mundo dentro
		var a := TAU * i / 40.0
		var s := BoxShape3D.new()
		s.size = Vector3(4.1, 6, 0.3)
		_collider(s, Vector3(cos(a), 0, sin(a)) * (R - 0.7) + Vector3.UP * 2.0, PI / 2 - a, Game.L_BARRIER)
	for b: Array in [[-4.6, R - 2.4, 0.25], [4.6, R - 2.4, -0.25]]:
		_block("sacos", Vector3(3.9, 1.0, 0.8), Vector3(b[0], 0, b[1]), b[2])
	_mesh(_box_mesh(Vector3(6.2, 0.12, 0.12)), mat(Color(0.75, 0.70, 0.60)), Vector3(0, 1.05, R - 0.9))
	for t: Vector3 in [Vector3(-17.5, 0, -13.5), Vector3(17.0, 0, 13.0)]:
		_tower(t)


func _tower(at: Vector3) -> void:
	var wood := mat(Color(0.27, 0.19, 0.12))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_mesh(_cyl(0.09, 0.12, 6.4, 8), wood, at + Vector3(sx, 3.2, sz))
		for k in 2: # travas em X
			_mesh(_box_mesh(Vector3(0.07, 3.1, 0.07)), wood, at + Vector3(sx, 1.9, 0), Vector3(0.75 if k else -0.75, 0, 0))
	_mesh(_box_mesh(Vector3(2.7, 0.12, 2.7)), wood, at + Vector3.UP * 4.2)
	for k in 4:
		_mesh(_box_mesh(Vector3(2.7, 0.09, 0.07)), wood, at + Vector3(0, 5.15, 0) + Vector3(0, 0, 1.3).rotated(Vector3.UP, k * PI / 2), Vector3(0, k * PI / 2, 0))
	for k in 11:
		_mesh(_box_mesh(Vector3(0.62, 0.05, 0.05)), wood, at + Vector3(0, 0.35 + k * 0.36, 1.18))
	_awning(at + Vector3.UP * 4.2, Vector2(2.4, 2.4), 2.2, Color(0.55, 0.65, 0.44))
	var s := BoxShape3D.new()
	s.size = Vector3(2.4, 4, 2.4)
	_collider(s, at + Vector3.UP * 2.0)


## Barracas, jipes e a fogueira em volta da qual a equipe espera.
func _quarters() -> void:
	for t: Array in [[-10.5, -14.5, 0.55], [10.2, -17.0, -0.45], [-19.0, 3.0, 1.45]]:
		_shelter("barraca", Vector3(t[0], 0, t[1]), t[2], BARRACA)
	_block("jipe", Vector3(1.75, 1.45, 3.9), Vector3(9.5, 0, 11.5), 0.7, false)
	_block("utilitario", Vector3(1.75, 1.8, 4.1), Vector3(13.2, 0, 8.4), 0.95, false)
	park("quadri_areia", Vector3(5.2, 0, 11.6), 0.35)
	park("moto", Vector3(3.4, 0, 13.4), 0.2)
	for c: Array in [[3.6, -5.6, 0.3], [4.3, -6.6, 0.9], [-4.6, -10.8, 0.1]]:
		_block("caixa", Vector3(1.08, 1.1, 1.08), Vector3(c[0], 0, c[1]), c[2], false)
	_prop("botijao", Vector3(-7.4, 0, 9.2), 0.3)
	var fire := Vector3(-6.0, 0, 6.6)
	_prop("fogueira", fire)
	_campfire(fire + Vector3.UP * 0.1)
	var pit := CylinderShape3D.new()
	pit.radius = 0.8
	pit.height = 0.8
	_collider(pit, fire + Vector3.UP * 0.4)
	for l: Array in [[-6.4, 9.0, 0.1], [-8.6, 5.8, 1.35]]:
		_block("tronco", Vector3(2.4, 0.7, 0.8), Vector3(l[0], 0, l[1]), l[2], false)
		_last_prop.scale = Vector3(1.25, 0.8, 0.8)
	_sign("BASE HARPIA", Vector3(0, 2.72, -13.05), 0.0, 120)


# --- partida --------------------------------------------------------------------------

## Missão escolhida: o motor liga e a equipe corre para o helicóptero.
func call_up() -> void:
	if Game.boarding:
		return
	Game.boarding = true
	heli.start_engine()
	Game.say("%s. Todos para o helicóptero!" % Missions.LIST[main.mission].name, 5.0)


func take_off() -> void:
	_leave(Vector3(-18, 36, -84), Vector3(4.6, 1.75, 0.6), func() -> void: main.go("missao"))


## Onde cada um da equipe fica enquanto se escolhe a missão.
func places() -> Array:
	if returning: # acabaram de descer
		var out := []
		for p: Vector3 in [Vector3(-4.6, 0.05, -3.6), Vector3(-4.0, 0.05, -1.6), Vector3(-4.9, 0.05, 0.4)]:
			out.append([PAD + p.rotated(Vector3.UP, PAD_YAW), PAD_YAW + 1.3])
		return out
	return [[Vector3(-4.0, 0.05, 6.2), 1.3], [start + Vector3.UP * 0.05, 0.0], [Vector3(-6.4, 0.05, 4.4), PI]]
