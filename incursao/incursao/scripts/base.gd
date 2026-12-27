class_name Base
extends World
## A base: uma clareira na mata, onde a equipe escolhe a missão. O nome, o lugar no mapa, a hora e quem
## manda nela vêm do tema.
## Os postos (mapa, armas, campo de tiro, helicóptero) são interações que nunca se gastam.

const R := 33.0 ## raio da área cercada
const TABLE := Vector3(0, 0, -7.5)
const ARMORY := Vector3(-13, 0, -3)
const PAD := Vector3(14.5, 0, -5)
const GATE := Vector3(-19.5, 0, 21.5)
const PAD_R := 6.6
const PAD_YAW := 0.42 ## a porta fica virada para o pátio
const MESS := Vector3(-24.5, 0, 6.5) ## refeitório
const MESS_YAW := 1.75
const PLANKS := [[Vector2(1.5, 13), Vector2(1.2, 2), Vector2(0, -4.4)], [Vector2(1.2, 2), Vector2(8.6, -3.6)], [Vector2(0.4, -2.4), Vector2(-10.2, -2.6)], [Vector2(-1.4, -10.2), Vector2(-0.4, -14.6)],
	[Vector2(-3.4, -8.8), Vector2(-10.5, -10.0), Vector2(-17.6, -10.6)], [Vector2(-9.2, -10.0), Vector2(-8.4, -17.6)], [Vector2(-10.6, -1.0), Vector2(-14.8, 5.0), Vector2(-20.0, 5.6)]] ## passarelas

static var leaving := false ## a equipe veio de outra base só para partir: o helicóptero já liga
static var returning := false ## voltando de uma missão: a equipe começa ao lado do helicóptero

var main: Node ## quem abre as telas
var here: Dictionary ## a base em que se está: uma de tema.gd
var _flag: MeshInstance3D
var _seated := [] ## [aparência, lugar, rumo, altura do assento]


func build() -> void:
	start = Vector3(1.5, 0, 11)
	here = Themes.post
	clima = here.clima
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
	_mess()
	_garage()
	_walkways()
	_bake_navigation()


# --- terreno --------------------------------------------------------------------------

## Cada base tem a sua mata em volta.
func _seed() -> int:
	return Themes.post.get("seed", 0)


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
	var staff := {"guarnicao": Themes.now.staff.soldier, "capitao": Themes.now.staff.officer}
	for g: Array in [
			["capitao", "mk18", here.captain, 2.5, [Vector3(-2.3, 0, -6.6)]],
			["guarnicao", "m4", "", 0.0, [Vector3(-3, 0, 26), Vector3(-16, 0, 13), Vector3(-10, 0, 15.5)]],
			["guarnicao", "m16", "", 0.0, [Vector3(5, 0, 25), Vector3(24, 0, 3), Vector3(8, 0, 6)]],
			["guarnicao", "m4", "", 0.0, [Vector3(-16.5, 0, -14), Vector3(-7, 0, -13), Vector3(8, 0, -14), Vector3(-6, 0, -1)]],
			["guarnicao", "", "", -1.5, [Vector3(-15.2, 0, -4.4)]],
			["guarnicao", "", "", 0.5, [Vector3(13.6, 0, 17.6)]], # mecânico
			["capitao", "", here.medic, 2.9, [Vector3(-8.4, 0, -17.9)]], # enfermaria
			["guarnicao", "m4", "", 2.6, [Vector3(10.0, 0, 1.8)]]]:
		var n := Guard.new()
		n.look = staff[g[0]]
		n.gun = g[1]
		n.title = g[2]
		n.facing = g[3]
		n.route.assign(g[4])
		n.position = g[4][0] + Vector3.UP * 0.05
		add_child(n)
	for g: Array in _seated: # no refeitório e em volta da fogueira
		var n := Guard.new()
		n.look = staff[g[0]]
		n.gun = ""
		n.facing = g[2]
		n.bench = g[3]
		n.route.assign([g[1]])
		n.position = g[1]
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
	_tent("tenda_camuflada", Vector3(0, 0, -18.0), 0.0, 1.8)
	_lamp(Vector3(0, 2.4, -17.6), 6.5)
	_awning(TABLE, Vector2(5.4, 4.2), 2.65, Color(0.58, 0.68, 0.46))
	var wood := mat(Color(0.30, 0.21, 0.13))
	_mesh(_box_mesh(Vector3(2.9, 0.07, 1.75)), wood, TABLE + Vector3.UP * 0.86)
	for sx: float in [-1.3, 1.3]:
		for sz: float in [-0.75, 0.75]:
			_mesh(_box_mesh(Vector3(0.09, 0.84, 0.09)), wood, TABLE + Vector3(sx, 0.42, sz))
	var sheet := StandardMaterial3D.new()
	sheet.albedo_texture = Chart.picture(self)
	sheet.albedo_color = Color(3.2, 3.1, 2.7) # papel: mais claro que a tela
	sheet.roughness = 0.9
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.7, 1.52)
	_mesh(plane, sheet, TABLE + Vector3.UP * 0.90)
	var pin := mat(Color(0.72, 0.13, 0.08), 0.4)
	for m: Dictionary in Missions.LIST: # um alfinete por missão, no lugar certo
		var p := Chart.to_px(m.at) / Chart.SIZE - Vector2(0.5, 0.5)
		_mesh(_cyl(0.028, 0.004, 0.13, 8), pin, TABLE + Vector3(p.x * 2.7, 0.965, p.y * 1.52))
	_lamp(TABLE + Vector3(0, 2.35, 0), 5.0).light_energy = 1.5
	var s := BoxShape3D.new()
	s.size = Vector3(2.9, 0.95, 1.75)
	_collider(s, TABLE + Vector3.UP * 0.47)
	_post(TABLE, 2.9, "Escolher a missão no mapa", "Mapa das missões", func() -> void: main.open_map())
	_flagpole(Vector3(5.6, 0, -10.5))


## Mastro de 12 m com a bandeira de 4,5 por 3,15 m, na adriça, e a base de concreto caiado.
func _flagpole(pole: Vector3) -> void:
	const TOP := 12.0
	const SIZE := Vector2(4.5, 3.15)
	var steel := mat(Color(0.66, 0.66, 0.63), 0.42, 0.5)
	var lime := mat(Color(0.74, 0.72, 0.66), 0.95)
	_mesh(_cyl(0.045, 0.085, TOP, 14), steel, pole + Vector3.UP * TOP * 0.5)
	_mesh(_cyl(0.75, 0.82, 0.22, 24), lime, pole + Vector3.UP * 0.11)
	_mesh(_cyl(0.42, 0.46, 0.24, 24), lime, pole + Vector3.UP * 0.33)
	_mesh(_cyl(0.13, 0.16, 0.30, 14), steel, pole + Vector3.UP * 0.58)
	var ball := SphereMesh.new()
	ball.radius = 0.11
	ball.height = 0.22
	ball.radial_segments = 16
	ball.rings = 8
	_mesh(ball, mat(Color(0.72, 0.53, 0.18), 0.30, 0.8), pole + Vector3.UP * (TOP + 0.09))
	var cord := mat(Color(0.80, 0.78, 0.70), 0.9)
	_mesh(_cyl(0.008, 0.008, TOP - 1.4, 5), cord, pole + Vector3(0.115, (TOP + 1.3) * 0.5, 0)) # adriça
	_mesh(_box_mesh(Vector3(0.05, 0.20, 0.03)), steel, pole + Vector3(0.10, 1.35, 0))
	var pc := CylinderShape3D.new()
	pc.radius = 0.62
	pc.height = 4.0
	_collider(pc, pole + Vector3.UP * 2.0)
	if Themes.now.flag == "":
		return
	var cloth := PlaneMesh.new()
	cloth.size = SIZE
	cloth.subdivide_width = 63
	cloth.subdivide_depth = 31
	cloth.orientation = PlaneMesh.FACE_Z
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/bandeira.gdshader")
	skin.set_shader_parameter("pano", load(Themes.now.flag))
	skin.set_shader_parameter("tamanho", SIZE)
	_flag = _mesh(cloth, skin, pole + Vector3(0.13, TOP - 0.25, 0)) # o shader mede do canto de cima do mastro
	_flag.custom_aabb = AABB(Vector3(0, -SIZE.y - 0.8, -0.8), Vector3(SIZE.x, SIZE.y + 1.2, 1.6))


const OPEN := {"tenda_camuflada": Vector2(6.4, 4.1), "alojamento": Vector2(6.6, 6.4), "tenda_lona": Vector2(5.0, 6.0), "pavilhao": Vector2(8.0, 5.8)}


## Tenda em que se entra, com a porta em +Z; `door` é a largura dela.
func _tent(id: String, at: Vector3, yaw: float, door: float) -> void:
	var z: Vector2 = OPEN[id]
	var walls := [[Vector3(z.x, 2, 0.3), Vector3(0, 1, -z.y * 0.5)], [Vector3(0.3, 2, z.y), Vector3(-z.x * 0.5, 1, 0)], [Vector3(0.3, 2, z.y), Vector3(z.x * 0.5, 1, 0)]]
	var side := (z.x - door) * 0.5
	if side > 0.3:
		for s: float in [-1.0, 1.0]:
			walls.append([Vector3(side, 2, 0.3), Vector3(s * (door + side) * 0.5, 1, z.y * 0.5)])
	_shelter(id, at, yaw, walls, {"half": Vector3(z.x * 0.5 + 0.35, 9, z.y * 0.5 + 0.35)})


## Põe um objeto no espaço de uma tenda ou mesa: `off` é relativo a `at`, girado por `yaw`.
func _inside(id: String, at: Vector3, yaw: float, off: Vector3, turn := 0.0) -> Node3D:
	var p := at + off.rotated(Vector3.UP, yaw)
	if GEAR.has(id) and off.y == 0.0:
		_gear(id, p, yaw + turn)
	else:
		_prop(id, p, yaw + turn)
	return _last_prop


## Lampião aceso; a luz de verdade fica só nas tendas, que é o que pesa.
func _lantern(at: Vector3) -> void:
	_prop("lampiao", at, at.x * 2.0)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(2.6, 1.7, 0.75)
	var flame := SphereMesh.new()
	flame.radius = 0.035
	flame.height = 0.10
	flame.radial_segments = 8
	flame.rings = 4
	_mesh(flame, glow, at + Vector3.UP * 0.19).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	# depósito, atrás das bancadas
	for g: Array in [["suprimentos", -18.4, -6.2, 1.57], ["estante", -18.5, -2.2, 1.57], ["bau_municao", -18.0, 0.6, 1.75], ["caixa_reforcada", -18.8, -9.4, 0.2], ["caixa_metal", -17.3, -9.0, 0.6], ["caixa_reforcada", -17.8, 2.6, 0.9]]:
		_gear(g[0], Vector3(g[1], 0, g[2]), g[3])
	for b: Array in [[-17.3, 0.62, -9.0, 0.3], [-18.8, 0.86, -9.5, 1.2], [-18.6, 0.86, -9.0, 0.4], [-13.2, 0.80, -0.6, 0.2]]:
		_prop("caixa_balas", Vector3(b[0], b[1], b[2]), b[3])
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
	_prop("manequim", GATE + Vector3(-2.4, 0, 0.9), 2.2)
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
	var n := 276
	for i in n:
		var a := TAU * i / n
		if absf(angle_difference(a, PI / 2)) < 0.10: # portão ao sul
			continue
		var h := dice.randf_range(1.9, 2.35)
		stakes.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, dice.randf_range(-0.04, 0.04)) * Basis.from_scale(Vector3(1, h, 1)), Vector3(cos(a), 0, sin(a)) * (R - 0.6) + Vector3.UP * h * 0.5))
	_scatter(_cyl(0.035, 0.085, 1.0, 6), wood, stakes, 90.0, true)
	for i in 52: # a cerca e o portão seguram todo mundo dentro
		var a := TAU * i / 52.0
		var s := BoxShape3D.new()
		s.size = Vector3(4.1, 6, 0.3)
		_collider(s, Vector3(cos(a), 0, sin(a)) * (R - 0.7) + Vector3.UP * 2.0, PI / 2 - a, Game.L_BARRIER)
	for b: Array in [[-4.6, R - 2.4, 0.25], [4.6, R - 2.4, -0.25]]:
		_block("sacos", Vector3(3.9, 1.0, 0.8), Vector3(b[0], 0, b[1]), b[2])
	_mesh(_box_mesh(Vector3(6.2, 0.12, 0.12)), mat(Color(0.75, 0.70, 0.60)), Vector3(0, 1.05, R - 0.9))
	for t: Vector3 in [Vector3(-19.5, 0, -23.5), Vector3(25.5, 0, 16.5)]:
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


## Alojamento com beliches, enfermaria, barracas e a fogueira em volta da qual a equipe espera.
func _quarters() -> void:
	var bunk := Vector3(-22.0, 0, -13.0)
	var by := 1.04
	_tent("alojamento", bunk, by, 2.1)
	for b: Array in [["beliche", -2.35, -1.7], ["beliche", -2.35, 0.7], ["beliche", 2.35, -1.7], ["cama_ferro", 2.35, 0.7]]:
		_inside(b[0], bunk, by, Vector3(b[1], 0, b[2]), PI / 2 if b[1] < 0.0 else -PI / 2)
	_inside("caixa_metal", bunk, by, Vector3(0.0, 0, -2.5), 0.2)
	_lantern(bunk + Vector3(0.0, 0.62, -2.5).rotated(Vector3.UP, by))
	_lamp(bunk + Vector3(0, 2.4, 0), 5.5).light_energy = 1.3
	var ward := Vector3(-10.0, 0, -22.0)
	var wy := 0.43
	_tent("tenda_lona", ward, wy, 1.9)
	_inside("estante_lab", ward, wy, Vector3(-1.1, 0, -2.4))
	_inside("cama_ferro", ward, wy, Vector3(1.75, 0, -1.4), -PI / 2)
	_inside("cama_ferro", ward, wy, Vector3(1.75, 0, 0.9), -PI / 2)
	_lamp(ward + Vector3(0, 2.3, 0), 5.0).light_energy = 1.4
	var red := mat(Color(0.62, 0.07, 0.05), 0.8)
	var cross := ward + Vector3(2.9, 0, 3.7).rotated(Vector3.UP, wy)
	_mesh(_cyl(0.04, 0.05, 2.0, 8), mat(Color(0.27, 0.19, 0.12)), cross + Vector3.UP)
	_mesh(_box_mesh(Vector3(0.72, 0.72, 0.05)), mat(Color(0.78, 0.76, 0.68)), cross + Vector3.UP * 1.9, Vector3(0, wy, 0))
	for k: Vector3 in [Vector3(0.48, 0.15, 0.07), Vector3(0.15, 0.48, 0.07)]:
		_mesh(_box_mesh(k), red, cross + Vector3.UP * 1.9, Vector3(0, wy, 0))
	for t: Array in [["barraca", 11.0, -22.0, -0.45], ["barraca_domo", 19.5, -20.0, -0.75], ["barraca_pau", -12.0, 23.5, 2.7], ["barraca_remendada", -7.0, 26.0, 2.9]]:
		_shelter(t[0], Vector3(t[1], 0, t[2]), t[3], [[TENTS[t[0]], Vector3(0, 1, 0)]])
	for c: Array in [["caixa", 3.6, -5.6, 0.3], ["caixa", 4.3, -6.6, 0.9], ["caixa", -4.6, -10.8, 0.1]]:
		_block(c[0], Vector3(1.08, 1.1, 1.08), Vector3(c[1], 0, c[2]), c[3], false)
	_prop("kit_expedicao", Vector3(14.6, 0, -19.4), 0.8)
	_prop("kit_trilha", Vector3(-9.6, 0, 22.3), 0.4)
	_prop("corda_rolo", Vector3(7.8, 0, -4.2), 0.4)
	_prop("corda_rolo", Vector3(-15.4, 0, 0.9), 1.4)
	_prop("botijao", Vector3(-8.5, 0, 9.5), 0.3)
	var fire := Vector3(-6.0, 0, 6.6)
	_prop("fogueira", fire)
	_campfire(fire + Vector3.UP * 0.1)
	var pit := CylinderShape3D.new()
	pit.radius = 0.8
	pit.height = 0.8
	_collider(pit, fire + Vector3.UP * 0.4)
	for l: Array in [[-6.4, 9.0, 0.1], [-8.6, 5.8, 1.35]]:
		_block("tronco", Vector3(2.4, 0.56, 0.8), Vector3(l[0], 0, l[1]), l[2], false)
		_last_prop.scale = Vector3(1.25, 0.8, 0.8)
		_last_prop.position.y -= 0.17 # meio enterrado, na altura de um assento
	_seated.append(["guarnicao", Vector3(-8.42, 0, 6.3), -1.75, 0.53])
	var post := mat(Color(0.27, 0.19, 0.12))
	for sx: float in [-1.85, 1.85]:
		_mesh(_box_mesh(Vector3(0.14, 3.2, 0.14)), post, Vector3(sx, 1.6, -13.4))
	_mesh(_box_mesh(Vector3(4.1, 0.72, 0.08)), post, Vector3(0, 2.85, -13.4))
	_sign(Themes.home().to_upper(), Vector3(0, 2.85, -13.35), 0.0, 120)
	_tank(Vector3(25.0, 0, -13.0))


## Caixa-d'água sobre uma torre baixa.
func _tank(at: Vector3) -> void:
	var wood := mat(Color(0.27, 0.19, 0.12))
	for sx: float in [-0.9, 0.9]:
		for sz: float in [-0.9, 0.9]:
			_mesh(_cyl(0.08, 0.10, 3.6, 8), wood, at + Vector3(sx, 1.8, sz))
		_mesh(_box_mesh(Vector3(0.06, 2.6, 0.06)), wood, at + Vector3(sx, 1.5, 0), Vector3(0.75, 0, 0))
	_mesh(_box_mesh(Vector3(2.3, 0.12, 2.3)), wood, at + Vector3.UP * 3.6)
	var tin := mat(Color(0.36, 0.40, 0.34), 0.55, 0.3)
	_mesh(_cyl(1.0, 1.0, 1.5, 24), tin, at + Vector3.UP * 4.4)
	_mesh(_cyl(0.12, 1.05, 0.35, 24), tin, at + Vector3.UP * 5.3)
	for y: float in [3.9, 4.4, 4.9]:
		_mesh(_cyl(1.025, 1.025, 0.05, 24), mat(Color(0.22, 0.22, 0.20), 0.5, 0.4), at + Vector3.UP * y)
	var s := BoxShape3D.new()
	s.size = Vector3(2.0, 3.6, 2.0)
	_collider(s, at + Vector3.UP * 1.8)


## Refeitório: mesas compridas debaixo do pavilhão, com gente comendo.
func _mess() -> void:
	var at := MESS
	var yaw := MESS_YAW
	_tent("pavilhao", at, yaw, 7.9)
	_lamp(at + Vector3(0, 2.5, 0), 6.5).light_energy = 1.5
	var wood := mat(Color(0.19, 0.145, 0.10), 0.95)
	for z: float in [-1.55, 1.15]:
		for sx: float in [-1.0, 1.0]:
			var c := at + Vector3(sx * 1.95, 0, z).rotated(Vector3.UP, yaw)
			_mesh(_box_mesh(Vector3(2.3, 0.06, 0.78)), wood, c + Vector3.UP * 0.76, Vector3(0, yaw, 0))
			for k: Array in [[-0.95, 0.0, 0.10, 0.74, 0.60, 0.37], [0.95, 0.0, 0.10, 0.74, 0.60, 0.37]]:
				_mesh(_box_mesh(Vector3(k[2], k[3], k[4])), wood, c + Vector3(k[0], k[5], k[1]).rotated(Vector3.UP, yaw), Vector3(0, yaw, 0))
			for b: float in [-0.68, 0.68]:
				_mesh(_box_mesh(Vector3(2.3, 0.05, 0.28)), wood, c + Vector3(0, 0.45, b).rotated(Vector3.UP, yaw), Vector3(0, yaw, 0))
				for e: float in [-0.95, 0.95]:
					_mesh(_box_mesh(Vector3(0.08, 0.44, 0.24)), wood, c + Vector3(e, 0.22, b).rotated(Vector3.UP, yaw), Vector3(0, yaw, 0))
			var s := BoxShape3D.new()
			s.size = Vector3(2.3, 0.8, 1.6)
			_collider(s, c + Vector3.UP * 0.4, yaw)
			for m: float in [-0.6, 0.1, 0.75]: # canecas e pratos
				_mesh(_cyl(0.10, 0.07, 0.03, 12), mat(Color(0.42, 0.44, 0.40), 0.4, 0.5), c + Vector3(m, 0.81, 0.22 * signf(m)).rotated(Vector3.UP, yaw))
				_mesh(_cyl(0.035, 0.035, 0.08, 10), mat(Color(0.24, 0.30, 0.22), 0.5, 0.3), c + Vector3(m + 0.17, 0.83, 0.18 * signf(m)).rotated(Vector3.UP, yaw))
		_lantern(at + Vector3(2.0 if z > 0.0 else -1.4, 0.79, z).rotated(Vector3.UP, yaw))
	for g: Array in [["guarnicao", -2.4, 0.47, 0.0], ["guarnicao", -2.35, 1.83, 1.0], ["guarnicao", 1.7, 0.47, 0.0], ["guarnicao", 2.3, -0.87, 1.0]]: # quem come, de frente para a mesa
		_seated.append([g[0], at + Vector3(g[1], 0, g[2]).rotated(Vector3.UP, yaw), yaw + (PI if g[3] == 0.0 else 0.0), 0.475])


## Oficina: dois toldos com os veículos.
func _garage() -> void:
	_gear("toldo", Vector3(10.5, 0, 20.0), 0.45)
	_gear("toldo", Vector3(17.0, 0, 16.0), 0.75)
	_block("utilitario", Vector3(1.75, 1.8, 4.1), Vector3(17.0, 0, 16.0), 0.75 + PI / 2, false)
	park("quadri_areia", Vector3(9.69, 0, 20.4), 0.45)
	park("moto", Vector3(11.22, 0, 19.65), 0.45)
	park("jipe_militar", Vector3(21.6, 0, 9.0), 0.95)
	_prop("pneus", Vector3(13.2, 0, 20.4), 0.3)
	_gear("bau_municao", Vector3(14.6, 0, 19.6), 2.4)
	_block("barril", Vector3(0.6, 0.9, 0.6), Vector3(19.9, 0, 13.0), 0.4, false)
	_block("barril", Vector3(0.6, 0.9, 0.6), Vector3(20.6, 0, 13.5), 1.4, false)


## Passarelas de tábua entre os postos e lampiões nos postes.
func _walkways() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var planks: Array[Transform3D] = []
	for line: Array in PLANKS:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var yaw := atan2(b.x - a.x, b.y - a.y)
			for k in int(a.distance_to(b) / 0.31):
				var p := a.move_toward(b, k * 0.31)
				planks.append(Transform3D(Basis(Vector3.UP, yaw + dice.randf_range(-0.05, 0.05)) * Basis.from_scale(Vector3(dice.randf_range(0.92, 1.08), 1, 1)), Vector3(p.x, 0.022, p.y)))
	_scatter(_box_mesh(Vector3(1.35, 0.045, 0.265)), mat(Color(0.17, 0.135, 0.10), 1.0), planks, 60.0, false)
	var wood := mat(Color(0.27, 0.19, 0.12))
	for p: Vector3 in [Vector3(2.6, 0, 7.0), Vector3(5.2, 0, 0.4), Vector3(-5.0, 0, -1.4), Vector3(-7.2, 0, -8.4), Vector3(-15.0, 0, -9.4), Vector3(-13.6, 0, 5.6), Vector3(3.0, 0, -13.6)]:
		_mesh(_cyl(0.045, 0.06, 2.1, 8), wood, p + Vector3.UP * 1.05)
		_mesh(_box_mesh(Vector3(0.42, 0.05, 0.05)), wood, p + Vector3(0.18, 2.02, 0))
		_lantern(p + Vector3(0.32, 1.46, 0))


# --- partida --------------------------------------------------------------------------

## Missão escolhida: o motor liga e a equipe corre para o helicóptero.
func call_up() -> void:
	if Game.boarding:
		return
	Game.boarding = true
	heli.start_engine()
	Game.say("%s. Todos para o helicóptero!" % Missions.LIST[main.mission].name, 5.0)


func take_off() -> void:
	_leave(Vector3(-18, 36, -84), Vector3(3.8, 1.75, -2.2), func() -> void: main.fly_map(), 2)


## De volta da missão: o motor para e a equipe desce pela porta, um de cada vez. Os dois primeiros vão
## andando descansar; o líder sai por último, e o comando volta para ele assim que pisa no chão.
func come_home() -> void:
	var to := places() # antes de qualquer espera: `returning` só vale durante a montagem
	var lead := Game.squad[1]
	Game.player = lead
	Game.flying = true
	heli.spin = 1.0
	heli.solid(false)
	for i in [1, 2, 0]: # o primeiro a sair fica mais perto da porta
		heli.take(Game.squad[i], true)
	heli.roll(0, heli.global_transform * Vector3(-9.0, 1.85, 1.6))
	await _pause(0.6)
	var spots := [0, 1] # um vai para a fogueira e o outro para a mesa do refeitório
	spots.shuffle()
	for i in [0, 2, 1]:
		if Game.skip:
			break
		if i != 1:
			settle(Game.squad[i], spots[i / 2], i / 2)
		heli.unload(Game.squad[i], to[i][0], to[i][1])
		await _pause(1.25)
	while not Game.skip and Game.squad.any(func(o: Operative) -> bool: return o.mount != null):
		await get_tree().physics_frame
	await _pause(0.8)
	for i in 3:
		var o := Game.squad[i]
		if o.mount:
			heli.put_down(o, to[i][0], to[i][1])
		o._march = Vector3.INF
		o.crouching = false
		if Game.skip and i != 1:
			settle(o, spots[i / 2], i / 2, true)
	heli.cut()
	heli.solid(true)
	Game.camera.yaw = lead.rotation.y
	Game.camera.cam.make_current()
	Game.camera.snap()
	Game.flying = false
	Game.skip = false


## Lugares de descanso livres: dois no tronco da fogueira e um na mesa do refeitório.
func _rests(where: int) -> Array:
	if where == 0:
		return [{"way": [Vector3(-4.3, 0.05, 7.9), Vector3(-6.65, 0.05, 7.98)], "at": Vector3(-6.65, 0.0, 8.83), "yaw": -0.25, "seat": 0.53},
			{"way": [Vector3(-4.3, 0.05, 7.9), Vector3(-5.65, 0.05, 7.98)], "at": Vector3(-5.65, 0.0, 8.78), "yaw": 0.05, "seat": 0.53}]
	# entre as colunas da lona, que ficam em x 0, 1,55 e 3,1; só um dos dois vem para cá
	var spot := func(z: float, y: float) -> Vector3: return MESS + Vector3(2.35, y, z).rotated(Vector3.UP, MESS_YAW)
	var seat := {"way": [spot.call(3.6, 0.05), spot.call(2.42, 0.05)], "at": spot.call(1.83, 0.0), "yaw": MESS_YAW, "seat": 0.475}
	return [seat, seat]


## Manda descansar na fogueira (0) ou na mesa do refeitório (1), no lugar `i`; `quick` já o põe sentado.
func settle(who: Operative, where: int, i: int, quick := false) -> void:
	who.rest = _rests(where)[i]
	who._rest_i = 0
	if quick:
		who.sit_down(true)


## Tábua nas passarelas, piso duro no pouso do helicóptero e terra batida no resto.
func floor_of(p: Vector3) -> String:
	if Game.flat_dist(p, PAD) < PAD_R:
		return "piso"
	for l: Array in PLANKS:
		for i in l.size() - 1:
			if Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), l[i], l[i + 1]).distance_to(Vector2(p.x, p.z)) < 0.68:
				return "tabua"
	return "terra"


## Onde cada um começa. Quem volta de uma missão passa por ali ao sair de debaixo do rotor.
func places() -> Array:
	if returning:
		var out := []
		for x: float in [-5.2, -4.6, -5.2]:
			out.append([PAD + Vector3(x, 0.05, HeliSteps.LANE).rotated(Vector3.UP, PAD_YAW), PAD_YAW + PI / 2])
		return out
	return [[Vector3(-4.0, 0.05, 6.2), 1.3], [start + Vector3.UP * 0.05, 0.0], [Vector3(-6.4, 0.05, 4.4), PI]]
