class_name Base
extends World
## A base: uma clareira cercada na mata, onde a equipe escolhe a missão. O nome, o lugar no mapa, a hora e quem
## manda nela vêm do tema; a planta (forma, tamanho, cerca e onde fica cada coisa) vem de temas/<tema>/plantas.gd,
## e de temas/comum/planta.gd quando a base não tem a sua.
## Os postos (mapa, armas, campo de tiro, helicóptero) são interações que nunca se gastam.

const PAD_R := 6.6
## Lugares da planta em uso. `*_XF` é o espaço de cada posto: a origem e o giro dele.
static var R := 33.0 ## metade do lado menor da área cercada
static var TABLE := Vector3.ZERO
static var TABLE_XF := Transform3D.IDENTITY
static var ARMORY := Vector3.ZERO
static var ARMORY_XF := Transform3D.IDENTITY
static var PAD := Vector3.ZERO
static var PAD_YAW := 0.0 ## a porta fica virada para o pátio
static var MESS := Vector3.ZERO ## refeitório
static var MESS_YAW := 0.0
static var FIRE_XF := Transform3D.IDENTITY
static var PLANKS := [] ## passarelas

static var leaving := false ## a equipe veio de outra base só para partir: o helicóptero já liga
static var returning := false ## voltando de uma missão: a equipe começa ao lado do helicóptero

var main: Node ## quem abre as telas
var here: Dictionary ## a base em que se está: uma de tema.gd
var layout: Dictionary ## a planta: ver temas/comum/planta.gd
var prints := [] ## o que ocupa o chão, para os testes: [nome, centro, metade do tamanho, giro]
var _seated := [] ## [aparência, lugar, rumo, altura do assento]


func build() -> void:
	here = Themes.post
	layout = Themes.layout(here.id)
	_settle_plan()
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
	_things()
	_walkways()
	_bake_navigation()


## Um lugar da planta, [x, z] ou [x, z, giro], como espaço.
static func _frame(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, a[2] if a.size() > 2 else 0.0), Vector3(a[0], 0, a[1]))


func _settle_plan() -> void:
	R = minf(layout.half[0], layout.half[1])
	start = _frame(layout.start).origin
	TABLE_XF = _frame(layout.table)
	TABLE = TABLE_XF.origin
	ARMORY_XF = _frame(layout.armory)
	ARMORY = ARMORY_XF.origin
	PAD = _frame(layout.pad).origin
	PAD_YAW = layout.pad[2]
	MESS = _frame(layout.mess).origin
	MESS_YAW = layout.mess[2]
	FIRE_XF = _frame(layout.fire)
	PLANKS = layout.planks


func _mark(id: String, at: Vector3, size: Vector2, yaw: float) -> void:
	prints.append([id, Vector2(at.x, at.z), size * 0.5, yaw])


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
	var worn := 1.0 - smoothstep(-5.0, 1.5, path_dist(p) + 3.0 * _hill.get_noise_2d(p.x * 3.0, p.y * 3.0))
	return worn * (0.72 + 0.28 * _hill.get_noise_2d(p.x * 6.0 + 40.0, p.y * 6.0))


func _camp_trees() -> Array[Vector2]:
	return []


## Distância até a beira da área aberta: um retângulo de cantos redondos (ou um círculo) e as saídas dela.
func path_dist(p: Vector2) -> float:
	var c := float(layout.corner)
	var q := p.abs() - Vector2(layout.half[0] - c, layout.half[1] - c)
	var d := q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - c
	for r: Array in layout.roads:
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, Vector2(r[0], r[1]), Vector2(r[2], r[3])).distance_to(p) - 2.4)
	return d


func _is_clear(x: float, z: float, path_gap: float, _extra := 0.0) -> bool:
	return path_dist(Vector2(x, z)) > maxf(0.6, path_gap)


## Capitão na mesa do mapa, rondas e quem cuida das armas e do helicóptero.
func spawn_garrison() -> void:
	var staff := {"guarnicao": Themes.now.staff.soldier, "capitao": Themes.now.staff.officer}
	var turn := PAD_YAW - 0.42
	var ward := _frame(layout.ward)
	var team := [
		["capitao", "mk18", here.captain, TABLE_XF.basis.get_euler().y + 2.5, [TABLE_XF * Vector3(-2.3, 0, 0.9)]],
		["guarnicao", "", "", ARMORY_XF.basis.get_euler().y - 1.5, [ARMORY_XF * Vector3(-2.2, 0, -1.4)]],
		["guarnicao", "", "", float(layout.mechanic[2]), [_frame(layout.mechanic).origin]],
		["capitao", "", here.medic, float(layout.ward[2]) + 2.47, [ward * Vector3(-0.26, 0, 4.39)]],
		["guarnicao", "m4", "", turn + 2.6, [PAD + Vector3(-4.5, 0, 6.8).rotated(Vector3.UP, turn)]]]
	for p: Array in layout.patrols:
		team.append(["guarnicao", p[0], "", 0.0, p.slice(1).map(func(a: Array) -> Vector3: return Vector3(a[0], 0, a[1]))])
	for g: Array in team:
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
func _awning(at: Vector3, size: Vector2, high: float, tone: Color, yaw := 0.0) -> void:
	var wood := mat(Color(0.27, 0.19, 0.12))
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			_mesh(_cyl(0.05, 0.06, high, 8), wood, at + Vector3(sx * size.x, high * 0.5, sz * size.y).rotated(Vector3.UP, yaw))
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
	_mesh(st.commit(), m, at, Vector3(0, yaw, 0))


## Tenda de comando e, na frente dela, a mesa com o mapa da região e a placa com o nome da base.
func _command() -> void:
	var xf := TABLE_XF
	var yaw := xf.basis.get_euler().y
	var back: float = layout.command[1] ## da mesa à tenda
	_tent(layout.command[0], xf * Vector3(0, 0, -back), yaw)
	_lamp(xf * Vector3(0, 2.4, 0.4 - back), 6.5)
	_awning(TABLE, Vector2(5.4, 4.2), 2.65, Color(0.58, 0.68, 0.46), yaw)
	_mark("mesa", TABLE, Vector2(5.4, 4.2), yaw)
	var wood := mat(Color(0.30, 0.21, 0.13))
	var face := Vector3(0, yaw, 0)
	_mesh(_box_mesh(Vector3(2.9, 0.07, 1.75)), wood, TABLE + Vector3.UP * 0.86, face)
	for sx: float in [-1.3, 1.3]:
		for sz: float in [-0.75, 0.75]:
			_mesh(_box_mesh(Vector3(0.09, 0.84, 0.09)), wood, xf * Vector3(sx, 0.42, sz), face)
	var sheet := StandardMaterial3D.new()
	sheet.albedo_texture = Chart.picture(self)
	sheet.albedo_color = Color(3.2, 3.1, 2.7) # papel: mais claro que a tela
	sheet.roughness = 0.9
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.7, 1.52)
	_mesh(plane, sheet, TABLE + Vector3.UP * 0.90, face)
	var pin := mat(Color(0.72, 0.13, 0.08), 0.4)
	for m: Dictionary in Missions.LIST: # um alfinete por missão, no lugar certo
		var p := Chart.to_px(m.at) / Chart.SIZE - Vector2(0.5, 0.5)
		_mesh(_cyl(0.028, 0.004, 0.13, 8), pin, xf * Vector3(p.x * 2.7, 0.965, p.y * 1.52))
	_lamp(TABLE + Vector3(0, 2.35, 0), 5.0).light_energy = 1.5
	var s := BoxShape3D.new()
	s.size = Vector3(2.9, 0.95, 1.75)
	_collider(s, TABLE + Vector3.UP * 0.47, yaw)
	_post(TABLE, 2.9, "Escolher a missão no mapa", "Mapa das missões", func() -> void: main.open_map())
	var sign_ := -float(layout.command[2])
	var post := mat(Color(0.27, 0.19, 0.12))
	for sx: float in [-1.85, 1.85]:
		_mesh(_box_mesh(Vector3(0.14, 3.2, 0.14)), post, xf * Vector3(sx, 1.6, sign_), face)
	_mesh(_box_mesh(Vector3(4.1, 0.72, 0.08)), post, xf * Vector3(0, 2.85, sign_), face)
	_sign(Themes.home().to_upper(), xf * Vector3(0, 2.85, sign_ + 0.05), yaw, 120)
	var flag := _frame(layout.flag).origin
	_mark("mastro", flag, Vector2(1.7, 1.7), 0.0)
	var own := "res://art/texturas/bandeiras/%s.webp" % String(here.state).to_lower()
	_flagpole(flag, 12.0, Vector2(4.5, 3.15), own if ResourceLoader.exists(own) else "")


## Tendas em que se entra, com a porta em +Z: largura e fundo, a largura da porta e a que distância do meio
## ficam as camas.
const OPEN := {"tenda_camuflada": [Vector2(6.4, 4.1), 1.8, 0.0], "alojamento": [Vector2(6.6, 6.4), 2.1, 2.35], "tenda_lona": [Vector2(5.0, 6.0), 1.9, 1.75], "pavilhao": [Vector2(8.0, 5.8), 7.9, 0.0],
	"barraca_campanha": [Vector2(4.5, 5.7), 1.5, 1.28], "barraca_arco": [Vector2(4.2, 9.7), 1.5, 1.35], "barraca_aberta": [Vector2(6.0, 5.7), 2.0, 2.3]}


func _tent(id: String, at: Vector3, yaw: float) -> void:
	var z: Vector2 = OPEN[id][0]
	var walls := [[Vector3(z.x, 2, 0.3), Vector3(0, 1, -z.y * 0.5)], [Vector3(0.3, 2, z.y), Vector3(-z.x * 0.5, 1, 0)], [Vector3(0.3, 2, z.y), Vector3(z.x * 0.5, 1, 0)]]
	var side := (z.x - float(OPEN[id][1])) * 0.5
	if side > 0.3:
		for s: float in [-1.0, 1.0]:
			walls.append([Vector3(side, 2, 0.3), Vector3(s * (float(OPEN[id][1]) + side) * 0.5, 1, z.y * 0.5)])
	_shelter(id, at, yaw, walls, {"half": Vector3(z.x * 0.5 + 0.35, 9, z.y * 0.5 + 0.35)})
	_mark(id, at, z + Vector2(0.4, 0.4), yaw)


## Barraca da planta: das que se entra, com o que há dentro ("camas", "carga", "radio"), ou fechada.
func _put_tent(id: String, at: Vector3, yaw: float, inside := "") -> void:
	if not OPEN.has(id):
		var solid: Vector3 = TENTS.get(id, Vector3(5.6, 2, 2.8))
		_shelter(id, at, yaw, [[solid, Vector3(0, 1, 0)]])
		_mark(id, at, Vector2(solid.x, solid.z), yaw)
		return
	_tent(id, at, yaw)
	var x: float = OPEN[id][2]
	var deep: float = (OPEN[id][0] as Vector2).y
	if id == "barraca_arco": # o modelo já vem com bancadas e caixas
		return
	match inside:
		"carga" when id == "barraca_campanha":
			for g: Array in [["bau_municao", -1.1, -1.9, 0.1], ["bau_municao", 1.0, -1.9, -0.1], ["caixa_reforcada", 1.3, 0.1, 0.3], ["caixa_metal", -1.35, 0.0, 0.5], ["caixa_metal", -1.3, 1.1, 0.1]]:
				_inside(g[0], at, yaw, Vector3(g[1], 0, g[2]), g[3])
		"camas":
			for i in 4:
				var s := -1.0 if i % 2 else 1.0
				# na lona inclinada só cabe cama baixa
				_inside("cama_ferro" if id == "barraca_campanha" or (i + int(absf(at.x))) % 3 else "beliche", at, yaw, Vector3(s * x, 0, -deep * 0.5 + 1.45 + (i / 2) * 2.35), -s * PI / 2)
		"carga":
			for g: Array in [["estante", -x + 0.1, -deep * 0.5 + 0.8, 0.0], ["bau_municao", x - 0.1, -deep * 0.5 + 0.9, 0.0], ["caixa_reforcada", x + 0.1, 0.2, 0.3], ["suprimentos", -x + 0.2, 0.9, PI / 2]]:
				_inside(g[0], at, yaw, Vector3(g[1], 0, g[2]), g[3])
		"radio":
			_inside("mesa_radio", at, yaw, Vector3(-0.6, 0, -deep * 0.5 + 1.0))
			_inside("caixa_metal", at, yaw, Vector3(x * 0.8, 0, -deep * 0.5 + 0.9), 0.3)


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
	var xf := ARMORY_XF
	var yaw := xf.basis.get_euler().y
	_awning(ARMORY, Vector2(4.2, 5.4), 2.6, Color(0.52, 0.62, 0.42), yaw)
	_mark("armas", ARMORY, Vector2(4.4, 5.6), yaw)
	var guns := ["ak47", "m4", "spas12", "mk18", "mossberg", "m16", "remington", "fal"]
	for i in 2:
		var at := Vector3(-0.6, 0, -1.15 + i * 2.3)
		_prop("bancada", xf * at, yaw + PI / 2)
		var s := BoxShape3D.new()
		s.size = Vector3(0.8, 0.8, 1.55)
		_collider(s, xf * (at + Vector3.UP * 0.4), yaw)
		for k in 4: # deitadas de lado sobre o tampo
			var n := MeshInstance3D.new()
			n.mesh = Rig._merged(guns[i * 4 + k], [[guns[i * 4 + k], Vector3.ZERO, Vector3.ZERO]])
			n.transform = xf * Transform3D(Basis(Vector3.UP, 0.10 * (k - 1.5) + PI / 2) * Basis(Vector3.BACK, PI / 2), at + Vector3(-0.12, 0.835, -0.54 + k * 0.36))
			add_child(n)
	for c: Array in [[-2.1, -2.2, 0.2], [-2.2, 1.9, 0.8]]:
		_block("caixa", Vector3(1.08, 1.1, 1.08), xf * Vector3(c[0], 0, c[1]), yaw + c[2])
	_prop("caixa_municao", xf * Vector3(-1.9, 0, 0.2), yaw + 0.4)
	_prop("caixa_municao", xf * Vector3(-1.95, 0, -0.75), yaw + 1.5)
	_prop("caixa_balas", xf * Vector3(-0.2, 0.80, 2.4), yaw + 0.2)
	if layout.depot: # depósito, atrás das bancadas
		for g: Array in [["suprimentos", -5.4, -3.2, 1.57], ["estante", -5.5, 0.8, 1.57], ["bau_municao", -5.0, 3.6, 1.75], ["caixa_reforcada", -5.8, -6.4, 0.2], ["caixa_metal", -4.3, -6.0, 0.6], ["caixa_reforcada", -4.8, 5.6, 0.9]]:
			_gear(g[0], xf * Vector3(g[1], 0, g[2]), yaw + g[3])
		for b: Array in [[-4.3, 0.62, -6.0, 0.3], [-5.8, 0.86, -6.5, 1.2], [-5.6, 0.86, -6.0, 0.4]]:
			_prop("caixa_balas", xf * Vector3(b[0], b[1], b[2]), yaw + b[3])
		_mark("depósito", xf * Vector3(-5.1, 0, -0.4), Vector2(2.6, 13.2), yaw)
	_lamp(ARMORY + Vector3(0, 2.3, 0), 5.0).light_energy = 1.3
	_post(xf * Vector3(0.6, 0, 0), 2.7, "Escolher as armas", "Arsenal", func() -> void: main.open_arsenal())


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
	for o: Array in [[-7.2, 6.4, 0.2], [-7.0, 7.2, 1.4], [-7.9, 7.0, 2.4]]:
		_block("barril", Vector3(0.6, 0.9, 0.6), PAD + Vector3(o[0], 0, o[1]).rotated(Vector3.UP, PAD_YAW - 0.42), o[2], false)
	_mark("helicóptero", PAD, Vector2(5.4, 17.4), PAD_YAW)
	_mark("rotor", PAD + Vector3(0, 0, -2.7).rotated(Vector3.UP, PAD_YAW), Vector2(10.4, 10.4), PAD_YAW)
	_post(PAD + Heli.DOOR.rotated(Vector3.UP, PAD_YAW), 3.2, "Embarcar: escolher a missão", "Helicóptero", func() -> void: main.open_map())


func _range_gate() -> void:
	var xf := _frame(layout.range)
	var yaw := xf.basis.get_euler().y
	var wood := mat(Color(0.30, 0.21, 0.13))
	for sx: float in [-1.5, 1.5]:
		_mesh(_box_mesh(Vector3(0.16, 2.9, 0.16)), wood, xf * Vector3(sx, 1.45, 0))
	_mesh(_box_mesh(Vector3(3.5, 0.62, 0.08)), wood, xf * Vector3(0, 2.65, 0), Vector3(0, yaw, 0))
	_sign("CAMPO DE TIRO", xf * Vector3(0, 2.65, 0.05), yaw, 96)
	_prop("manequim", xf * Vector3(-2.19, 0, -1.32), yaw + 1.3)
	_prop("pneus", xf * Vector3(-0.39, 0, 2.73), yaw - 0.6)
	_mark("campo de tiro", xf.origin, Vector2(3.6, 0.6), yaw)
	_post(xf.origin, 2.6, "Ir para o campo de tiro", "Campo de tiro", func() -> void: main.go("campo"))


func _sign(text: String, at: Vector3, yaw: float, px: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = MenuSkin.FACE
	l.font_size = px
	l.pixel_size = 0.0040
	l.modulate = Color(0.90, 0.84, 0.66)
	l.outline_size = 0
	l.position = at
	l.rotation.y = yaw
	add_child(l)


# --- arredores ------------------------------------------------------------------------

## Pontos em volta da área, a `inset` metros da beira para dentro, um a cada `step` metros mais ou menos.
func _ring(inset: float, step: float) -> PackedVector2Array:
	var h := Vector2(layout.half[0] - inset, layout.half[1] - inset)
	var c := maxf(float(layout.corner) - inset, 0.6)
	var arc := maxi(2, roundi(c * PI * 0.5 / step))
	var out := PackedVector2Array()
	for k in 4:
		var mid := Vector2((h.x - c) * (1 if k in [0, 3] else -1), (h.y - c) * (1 if k < 2 else -1))
		for i in arc:
			out.append(mid + Vector2.from_angle((k + float(i) / arc) * PI * 0.5) * c)
		var a := mid + Vector2.from_angle((k + 1) * PI * 0.5) * c
		var side := (h.x - c) * 2.0 if k % 2 == 0 else (h.y - c) * 2.0
		var b := a + Vector2.from_angle((k + 2) * PI * 0.5) * side
		var n := roundi(side / step)
		for i in n:
			out.append(a.lerp(b, float(i) / n))
	return out


func _at_gate(p: Vector2, extra := 0.0) -> bool:
	return layout.gates.any(func(g: Array) -> bool: return p.distance_to(Vector2(g[0], g[1])) < float(g[3]) + extra)


## Transformação de uma peça comprida entre dois pontos do chão, com X ao longo dela.
static func _along(a: Vector2, b: Vector2, high: float) -> Transform3D:
	var d := b - a
	return Transform3D(Basis(Vector3.UP, atan2(-d.y, d.x)), Vector3((a.x + b.x) * 0.5, high, (a.y + b.y) * 0.5))


## A cerca, do jeito de cada base, e os portões: cancela e sacos de areia.
func _fence() -> void:
	var wood := mat(Color(0.24, 0.17, 0.11))
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	match layout.fence:
		"estacas": # paus finos, com folga
			var stakes: Array[Transform3D] = []
			for p in _ring(0.6, 0.7376):
				if _at_gate(p):
					continue
				var h := dice.randf_range(1.9, 2.35)
				stakes.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, dice.randf_range(-0.04, 0.04)) * Basis.from_scale(Vector3(1, h, 1)), Vector3(p.x, h * 0.5, p.y)))
			_scatter(_cyl(0.035, 0.085, 1.0, 6), wood, stakes, 90.0, true)
		"palicada": # toras lado a lado, de ponta feita
			var logs: Array[Transform3D] = []
			var tips: Array[Transform3D] = []
			for p in _ring(0.6, 0.27):
				if _at_gate(p, 0.2):
					continue
				var h := dice.randf_range(2.35, 2.75)
				var turn := Basis(Vector3.UP, dice.randf() * TAU)
				logs.append(Transform3D(turn * Basis.from_scale(Vector3(1, h, 1)), Vector3(p.x, h * 0.5, p.y)))
				tips.append(Transform3D(turn, Vector3(p.x, h + 0.13, p.y)))
			var bark := mat(Color(0.95, 0.80, 0.62), 1.0).duplicate() as StandardMaterial3D
			bark.albedo_texture = load("res://art/mata/casca_escura.png")
			bark.uv1_scale = Vector3(1, 0.7, 1)
			_scatter(_cyl(0.125, 0.14, 1.0, 7), bark, logs, 90.0, true)
			_scatter(_cyl(0.015, 0.125, 0.26, 7), mat(Color(0.33, 0.25, 0.17), 1.0), tips, 60.0, false)
		"arame": # postes, cinco fios e a concertina em cima
			var ring := _ring(0.6, 2.6)
			var posts: Array[Transform3D] = []
			var wires: Array[Transform3D] = []
			var coils: Array[Transform3D] = []
			for i in ring.size():
				var a := ring[i]
				var b := ring[(i + 1) % ring.size()]
				if _at_gate(a, 0.6):
					continue
				posts.append(Transform3D(Basis.IDENTITY, Vector3(a.x, 1.1, a.y)))
				if _at_gate(b, 0.6):
					continue
				var long := a.distance_to(b)
				for y: float in [0.35, 0.75, 1.15, 1.55, 1.95]:
					var x := _along(a, b, y)
					wires.append(Transform3D(x.basis * Basis.from_scale(Vector3(long, 1, 1)), x.origin))
				for k in 8:
					var q := a.lerp(b, (k + 0.5) / 8.0)
					var x := _along(a, b, 2.32)
					coils.append(Transform3D(x.basis * Basis(Vector3.BACK, PI * 0.5 + (0.45 if k % 2 else -0.45)), Vector3(q.x, 2.32, q.y)))
			var steel := mat(Color(0.34, 0.35, 0.33), 0.55, 0.5)
			var hoop := TorusMesh.new()
			hoop.inner_radius = 0.205
			hoop.outer_radius = 0.222
			hoop.rings = 12
			hoop.ring_segments = 3
			_scatter(_cyl(0.035, 0.04, 2.3, 6), steel, posts, 90.0, true)
			_scatter(_box_mesh(Vector3(1, 0.012, 0.012)), steel, wires, 42.0, false)
			_scatter(hoop, steel, coils, 42.0, false)
		"cestos": # cestos de tela e lona cheios de terra
			var ring := _ring(1.0, 1.22)
			var cloth := Rig._textured("lona").duplicate() as StandardMaterial3D
			cloth.albedo_color = Color(0.56, 0.54, 0.45)
			cloth.uv1_scale = Vector3(1.6, 1.6, 1.6)
			var cans: Array[Transform3D] = []
			var soil: Array[Transform3D] = []
			var wire: Array[Transform3D] = []
			for i in ring.size():
				var a := ring[i]
				var b := ring[(i + 1) % ring.size()]
				if _at_gate(a, 0.5) or _at_gate(b, 0.5):
					continue
				var x := _along(a, b, 0.72)
				x.basis = x.basis * Basis(Vector3.UP, dice.randf_range(-0.03, 0.03))
				cans.append(x)
				soil.append(Transform3D(x.basis, x.origin + Vector3.UP * 0.74))
				for y: float in [0.03, 0.50, 0.97, 1.41]:
					wire.append(Transform3D(x.basis, Vector3(x.origin.x, y, x.origin.z)))
			_scatter(_box_mesh(Vector3(1.20, 1.44, 1.06)), cloth, cans, 90.0, true)
			_scatter(_box_mesh(Vector3(1.06, 0.10, 0.92)), mat(Color(0.27, 0.18, 0.12), 1.0), soil, 60.0, false)
			_scatter(_box_mesh(Vector3(1.225, 0.022, 1.085)), mat(Color(0.30, 0.31, 0.29), 0.6, 0.4), wire, 45.0, false)
	var edge := _ring(0.7, 4.0)
	for i in edge.size(): # a cerca e os portões seguram todo mundo dentro
		var x := _along(edge[i], edge[(i + 1) % edge.size()], 2.0)
		var s := BoxShape3D.new()
		s.size = Vector3(edge[i].distance_to(edge[(i + 1) % edge.size()]) + 0.25, 6, 0.3)
		_collider(s, x.origin, x.basis.get_euler().y, Game.L_BARRIER)
	for g: Array in layout.gates: # lugar, giro (0 é o sul) e meia largura
		var xf := _frame(g)
		var yaw: float = g[2]
		for b: Array in [[-4.6, 0.25], [4.6, -0.25]]:
			_block("sacos", Vector3(3.9, 1.0, 0.8), xf * Vector3(b[0] * float(g[3]) / 3.24, 0, -1.8), yaw + b[1])
			_mark("sacos do portão", xf * Vector3(b[0] * float(g[3]) / 3.24, 0, -1.8), Vector2(3.7, 0.7), yaw + b[1])
		_mesh(_box_mesh(Vector3(float(g[3]) * 1.92, 0.12, 0.12)), mat(Color(0.75, 0.70, 0.60)), xf * Vector3(0, 1.05, -0.3), Vector3(0, yaw, 0))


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
	var bed: Array = layout.bunk
	var bunk := Vector3(bed[1], 0, bed[2])
	var by: float = bed[3]
	if bed[0] == "alojamento":
		_tent("alojamento", bunk, by)
		for b: Array in [["beliche", -2.35, -1.7], ["beliche", -2.35, 0.7], ["beliche", 2.35, -1.7], ["cama_ferro", 2.35, 0.7]]:
			_inside(b[0], bunk, by, Vector3(b[1], 0, b[2]), PI / 2 if b[1] < 0.0 else -PI / 2)
		_inside("caixa_metal", bunk, by, Vector3(0.0, 0, -2.5), 0.2)
		_lantern(bunk + Vector3(0.0, 0.62, -2.5).rotated(Vector3.UP, by))
	else:
		_put_tent(bed[0], bunk, by, "camas")
	_lamp(bunk + Vector3(0, 2.4, 0), 5.5).light_energy = 1.3
	var ward := Vector3(layout.ward[0], 0, layout.ward[1])
	var wy: float = layout.ward[2]
	_tent("tenda_lona", ward, wy)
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
	for n: Array in layout.tents:
		_put_tent(n[0], Vector3(n[1], 0, n[2]), n[3], n[4] if n.size() > 4 else "")
	var fy := FIRE_XF.basis.get_euler().y
	_prop("fogueira", FIRE_XF.origin)
	_campfire(FIRE_XF.origin + Vector3.UP * 0.1)
	var pit := CylinderShape3D.new()
	pit.radius = 0.8
	pit.height = 0.8
	_collider(pit, FIRE_XF.origin + Vector3.UP * 0.4)
	for l: Array in [[-0.4, 2.4, 0.1], [-2.6, -0.8, 1.35]]:
		_block("tronco", Vector3(2.4, 0.56, 0.8), FIRE_XF * Vector3(l[0], 0, l[1]), fy + l[2], false)
		_last_prop.scale = Vector3(1.25, 0.8, 0.8)
		_last_prop.position.y -= 0.17 # meio enterrado, na altura de um assento
	_mark("fogueira", FIRE_XF * Vector3(-0.7, 0, 0.6), Vector2(5.2, 5.0), fy)
	_seated.append(["guarnicao", FIRE_XF * Vector3(-2.42, 0, -0.3), fy - 1.75, 0.53])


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
	if layout.canopy: # só a lona, sem as paredes do pavilhão
		_awning(at, Vector2(8.6, 6.2), 2.7, Color(0.60, 0.66, 0.44), yaw)
		_mark("refeitório", at, Vector2(8.6, 6.2), yaw)
	else:
		_tent("pavilhao", at, yaw)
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


## Tamanho do que é sólido e não quebra: caixa [tamanho, desvio do meio] em volta do modelo.
const HEAVY := {"caminhao": [[Vector3(6.9, 3.0, 2.6), Vector3.ZERO]], "casamata": [[Vector3(4.9, 2.4, 4.9), Vector3.ZERO]], "gerador": [[Vector3(3.3, 1.5, 1.5), Vector3.ZERO]],
	"torre_luz": [[Vector3(2.1, 1.5, 1.3), Vector3.ZERO]], "torre_radar": [[Vector3(2.9, 6.0, 2.9), Vector3.ZERO]], "lavatorio": [[Vector3(1.3, 1.9, 0.7), Vector3.ZERO]],
	"fogueira_panela": [[Vector3(1.3, 1.4, 1.3), Vector3.ZERO]], "torre_madeira": [[Vector3(2.7, 4.0, 2.6), Vector3(-1.40, 0, 0)], [Vector3(2.7, 1.4, 0.9), Vector3(1.35, 0, 0)]]}
const BLOCKS := {"caixa": Vector3(1.08, 1.1, 1.08), "barril": Vector3(0.6, 0.9, 0.6), "sacos": Vector3(3.9, 1.0, 0.8), "utilitario": Vector3(1.75, 1.8, 4.1)}


## Tudo o que a planta espalha: equipamento, torres, caixas, toldos e veículos.
func _things() -> void:
	for g: Array in layout.things:
		var id: String = g[0]
		var at := Vector3(g[1], 0, g[2])
		var yaw: float = g[3] if g.size() > 3 else 0.0
		if id == "torre":
			_tower(at)
			_mark(id, at, Vector2(2.7, 2.7), 0.0)
		elif id == "caixa_dagua":
			_tank(at)
			_mark(id, at, Vector2(2.3, 2.3), 0.0)
		elif HEAVY.has(id):
			_prop(id, at, yaw)
			for h: Array in HEAVY[id]:
				var s := BoxShape3D.new()
				s.size = h[0]
				var off := (h[1] as Vector3).rotated(Vector3.UP, yaw)
				_collider(s, at + off + Vector3.UP * s.size.y * 0.5, yaw)
				_mark(id, at + off, Vector2(s.size.x, s.size.z), yaw)
		elif BLOCKS.has(id):
			_block(id, BLOCKS[id], at, yaw, false)
			_mark(id, at, Vector2(BLOCKS[id].x, BLOCKS[id].z), yaw)
		else:
			_gear(id, at, yaw)
			if GEAR.has(id):
				_mark(id, at, Vector2(GEAR[id].x, GEAR[id].z), yaw)
	for v: Array in layout.rides:
		park(v[0], Vector3(v[1], 0, v[2]), v[3])
		_mark(v[0], Vector3(v[1], 0, v[2]), Vector2(1.9, 3.8) if Vehicle.SPEC[v[0]].has("car") else Vector2(1.0, 2.1), v[3])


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
	for l: Array in layout.lights:
		var p := Vector3(l[0], 0, l[1])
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
	Falas.radio("pronto", 0.6)


func take_off() -> void:
	_leave(Vector3(-18, 36, -84), PAD + Vector3(-10.7, 1.75, 2.8).rotated(Vector3.UP, PAD_YAW - 0.42), func() -> void: main.fly_map(), 2)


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
	Falas.radio("base", 0.8)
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
		var fy := FIRE_XF.basis.get_euler().y
		return [{"way": [FIRE_XF * Vector3(1.7, 0.05, 1.3), FIRE_XF * Vector3(-0.65, 0.05, 1.38)], "at": FIRE_XF * Vector3(-0.65, 0.0, 2.23), "yaw": fy - 0.25, "seat": 0.53},
			{"way": [FIRE_XF * Vector3(1.7, 0.05, 1.3), FIRE_XF * Vector3(0.35, 0.05, 1.38)], "at": FIRE_XF * Vector3(0.35, 0.0, 2.18), "yaw": fy + 0.05, "seat": 0.53}]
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
	var fy := FIRE_XF.basis.get_euler().y
	return [[FIRE_XF * Vector3(2.0, 0.05, -0.4), fy + 1.3], [start + Vector3.UP * 0.05, float(layout.start[2])], [FIRE_XF * Vector3(-0.4, 0.05, -2.2), fy + PI]]
