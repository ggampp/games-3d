class_name World
extends Node3D
## Monta a floresta por código: chão, rio, trilhas, vegetação, acampamento e navegação.
## O jogo segue de sul (z positivo) para norte (z negativo).

const HALF_X := 70.0
const HALF_Z := 110.0
const START := Vector3(0, 0, 98)
const CAMP := Vector3(0, 0, -45)
const CAMP_R := 23.0
const DATA_POS := Vector3(-3, 0, -54)
const EXTRACTION := Vector3(48, 0, -92)
const EXTRACTION_R := 9.0
const BANK_S := 15.0
const BANK_N := 5.0
const BRIDGE_X := 14.0
const ROPE_X := -48.0
const MASK_SIZE := Vector2(180, 260)

## Trilhas de lama; também mantêm o caminho livre de árvores.
const PATHS := [
	[Vector2(0, 108), Vector2(0, 90), Vector2(8, 72), Vector2(-4, 54), Vector2(6, 36), Vector2(14, 20), Vector2(14, 0), Vector2(8, -14), Vector2(0, -26), Vector2(0, -45)],
	[Vector2(-4, 54), Vector2(-26, 42), Vector2(-44, 28), Vector2(-48, 14), Vector2(-48, 4), Vector2(-42, -14), Vector2(-30, -34), Vector2(-18, -45)],
	[Vector2(12, -50), Vector2(28, -62), Vector2(40, -78), Vector2(48, -92)],
]

var rng := RandomNumberGenerator.new()
var noise_tex: NoiseTexture2D
var nav: NavigationRegion3D
var rope_barriers: Array[Node] = []
var rope_link: NavigationLink3D
var rope_deployed := false
var _guns: Array = [] ## monte de armas dos inimigos
var grass: Grass
var tree_nodes: Array[Node] = [] ## para medir o custo em tests/custo.gd
var rope_posts: Array[Node] = []
var _mats := {}
var _last_prop: Node3D


func build() -> void:
	rng.seed = 20
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 4
	noise_tex = NoiseTexture2D.new()
	noise_tex.width = 256
	noise_tex.height = 256
	noise_tex.seamless = true
	noise_tex.generate_mipmaps = true
	noise_tex.noise = noise
	nav = NavigationRegion3D.new()
	add_child(nav)
	_light()
	_ground()
	_river()
	_camp()
	_trees()
	_landmarks()
	_undergrowth()
	_backdrop()
	_hiding_spots()
	_sun_shafts()
	_extraction()
	_bake_navigation()


# --- utilidades ---------------------------------------------------------------

func mat(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var key := "%s%s%s" % [c.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


func _mesh(mesh: Mesh, material: Material, pos: Vector3, rot := Vector3.ZERO, parent: Node = self) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n


func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(top: float, bottom: float, h: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


func _collider(shape: Shape3D, pos: Vector3, yaw := 0.0, layer := Game.L_WORLD) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = pos
	b.rotation.y = yaw
	(self if layer == Game.L_BARRIER else nav).add_child(b)
	return b


## Caixa visível e sólida; `cover` a registra como cobertura para a IA.
func _solid(size: Vector3, pos: Vector3, material: Material, yaw := 0.0, cover := true) -> void:
	_mesh(_box_mesh(size), material, pos, Vector3(0, yaw, 0))
	var s := BoxShape3D.new()
	s.size = size
	_collider(s, pos, yaw)
	if cover:
		Game.covers.append(Vector3(pos.x, maxf(size.x, size.z) * 0.5, pos.z))


func _barrier(size: Vector3, pos: Vector3) -> StaticBody3D:
	var s := BoxShape3D.new()
	s.size = size
	return _collider(s, pos, 0.0, Game.L_BARRIER)


func path_dist(p: Vector2) -> float:
	var best := 999.0
	for line: Array in PATHS:
		for i in line.size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p))
	return best


func _is_clear(x: float, z: float, path_gap: float, extra := 0.0) -> bool:
	if z > BANK_N - 2.5 - extra and z < BANK_S + 2.5 + extra:
		return false
	var p := Vector3(x, 0, z)
	if Game.flat_dist(p, CAMP) < CAMP_R + extra or Game.flat_dist(p, START) < 5.0:
		return false
	if Game.flat_dist(p, EXTRACTION) < EXTRACTION_R + 2.0 + extra:
		return false
	return path_dist(Vector2(x, z)) > path_gap


# --- ambiente -----------------------------------------------------------------

func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 152, 0)
	sun.light_color = Color(1.0, 0.83, 0.56)
	sun.light_energy = 2.1
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_blur = 1.5
	sun.shadow_normal_bias = 2.5
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.47, 0.42)
	sky_mat.sky_horizon_color = Color(0.9, 0.78, 0.5)
	sky_mat.ground_horizon_color = Color(0.9, 0.78, 0.5)
	sky_mat.ground_bottom_color = Color(0.5, 0.48, 0.3)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.7, 0.5)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.45, 0.50, 0.33)
	env.fog_light_energy = 0.8
	env.fog_sun_scatter = 0.18
	env.fog_density = 0.012
	env.fog_sky_affect = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _ground() -> void:
	var img := Image.create(180, 260, false, Image.FORMAT_R8)
	for y in 260:
		for x in 180:
			var p := Vector2(x + 0.5 - 90.0, y + 0.5 - 130.0)
			var v := 1.0 - smoothstep(1.2, 4.0, path_dist(p))
			v = maxf(v, 0.8 * (1.0 - smoothstep(12.0, CAMP_R, p.distance_to(Vector2(CAMP.x, CAMP.z)))))
			v = maxf(v, 0.7 * (1.0 - smoothstep(4.0, 10.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))))
			v = maxf(v, 1.0 - smoothstep(0.5, 3.0, absf(p.y - 10.0) - 5.0))
			img.set_pixel(x, y, Color(v, 0, 0))
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/ground.gdshader")
	var mask := ImageTexture.create_from_image(img)
	gm.set_shader_parameter("path_mask", mask)
	gm.set_shader_parameter("noise_tex", noise_tex)
	gm.set_shader_parameter("map_size", MASK_SIZE)
	for r: Vector2 in [Vector2(BANK_S, 130.0), Vector2(-130.0, BANK_N)]:
		var size := Vector3(180, 4, r.y - r.x)
		var pos := Vector3(0, -2, (r.x + r.y) * 0.5)
		_mesh(_box_mesh(size), gm, pos)
		var s := BoxShape3D.new()
		s.size = Vector3(HALF_X * 2, 4, size.z)
		_collider(s, pos)
	grass = Grass.new()
	add_child(grass)
	grass.setup(mask, noise_tex, MASK_SIZE)
	# limites do mapa
	for sx: float in [-1.0, 1.0]:
		_barrier(Vector3(2, 12, 260), Vector3(sx * (HALF_X - 1), 5, 0))
		_barrier(Vector3(180, 12, 2), Vector3(0, 5, sx * (HALF_Z - 1)))


func _river() -> void:
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	wm.set_shader_parameter("noise_tex", noise_tex)
	var plane := PlaneMesh.new()
	plane.size = Vector2(180, 10.4)
	_mesh(plane, wm, Vector3(0, -1.1, 10))
	# margens: parede invisível com vãos na ponte e no ponto da corda
	for z: float in [BANK_S + 0.3, BANK_N - 0.3]:
		var edges := [-HALF_X, ROPE_X - 1.3, ROPE_X + 1.3, BRIDGE_X - 2.15, BRIDGE_X + 2.15, HALF_X]
		for i in range(0, 6, 2):
			_barrier(Vector3(edges[i + 1] - edges[i], 6, 0.4), Vector3((edges[i] + edges[i + 1]) * 0.5, 2, z))
		rope_barriers.append(_barrier(Vector3(2.6, 6, 0.4), Vector3(ROPE_X, 2, z)))
	# ponte de madeira
	var wood := mat(Color(0.25, 0.17, 0.10))
	_prop("ponte", Vector3(BRIDGE_X, 0, 10))
	var deck := BoxShape3D.new()
	deck.size = Vector3(3.6, 0.3, 11.6)
	_collider(deck, Vector3(BRIDGE_X, -0.13, 10))
	# a barreira fica 0,2 m além do corrimão: mais justa que isso, quem entra pela quina fica preso
	for sx: float in [-2.1, 2.1]:
		_barrier(Vector3(0.2, 4, 10.4), Vector3(BRIDGE_X + sx, 2, 10))
	# ponto da corda: tronco de amarração
	for z: float in [BANK_S + 1.2, BANK_N - 1.2]:
		for sx: float in [-1.0, 1.0]:
			rope_posts.append(_mesh(_cyl(0.13, 0.17, 1.5, 8), wood, Vector3(ROPE_X + sx * 1.1, 0.7, z)))
	rope_link = NavigationLink3D.new()
	rope_link.start_position = Vector3(ROPE_X, 0.1, BANK_S + 1.0)
	rope_link.end_position = Vector3(ROPE_X, 0.1, BANK_N - 1.0)
	rope_link.enabled = false
	add_child(rope_link)
	Game.interactables.append({
		"pos": Vector3(ROPE_X, 0, BANK_S + 1.4), "radius": 3.0, "time": 2.5, "only": "pesado",
		"label": "Lançar ponte de corda", "denied": "Só o Pesado tem corda para atravessar aqui",
		"action": deploy_rope,
	})


func deploy_rope() -> void:
	rope_deployed = true
	for b in rope_barriers:
		b.queue_free()
	rope_barriers.clear()
	for n in rope_posts:
		n.queue_free()
	rope_posts.clear()
	_prop("ponte_corda", Vector3(ROPE_X, 0, 10))
	for sx: float in [-0.95, 0.95]:
		_barrier(Vector3(0.2, 4, 10.4), Vector3(ROPE_X + sx * 1.15, 2, 10))
	# o piso acompanha a barriga da ponte (a mesma curva de models/fontes/cenario/pontes.py)
	var last := Vector3.ZERO
	for i in 13:
		var z := -6.0 + i
		var p := Vector3(ROPE_X, 0.02 - 0.45 * maxf(0.0, 1.0 - (z / 5.2) ** 2), 10.0 + z)
		if i > 0:
			var s := BoxShape3D.new()
			s.size = Vector3(2.0, 0.3, last.distance_to(p) + 0.05)
			var pitch := atan2(last.y - p.y, p.z - last.z)
			var up := Vector3.UP.rotated(Vector3.RIGHT, pitch)
			_collider(s, (last + p) * 0.5 - up * 0.15).rotation.x = pitch
		last = p
	rope_link.enabled = true
	Sfx.play_at("click", Vector3(ROPE_X, 1, 10), 6.0)
	Game.say("Ponte de corda pronta: rota lateral aberta.")


# --- acampamento ---------------------------------------------------------------

## Põe um modelo de models/ no mundo.
func _prop(id: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = (load("res://models/%s.glb" % id) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	_last_prop = n
	return n


## Modelo com colisão de caixa, usado como cobertura.
func _block(id: String, size: Vector3, pos: Vector3, yaw: float, cover := true) -> void:
	_prop(id, pos, yaw)
	var s := BoxShape3D.new()
	s.size = size
	_collider(s, pos + Vector3.UP * size.y * 0.5, yaw)
	if cover:
		Game.covers.append(Vector3(pos.x, maxf(size.x, size.z) * 0.5, pos.z))


## Barraca ou tenda: a colisão segue a lona, com portas e janelas de verdade.
## `walls` são caixas [tamanho, posição] que só a navegação da IA enxerga.
func _shelter(id: String, pos: Vector3, yaw: float, walls: Array) -> void:
	var n := _prop(id, pos, yaw)
	var mesh: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var half: Vector3 = walls[0][0] * 0.5 + Vector3(0.35, 9, 0.35)
	if walls.size() > 1:
		half = Vector3(3.7, 9, 3.7)
	var faces := PackedVector3Array()
	var all := mesh.mesh.get_faces()
	for i in range(0, all.size(), 3): # deixa de fora as cordas esticadas
		if absf(all[i].x) < half.x and absf(all[i].z) < half.z and absf(all[i + 1].x) < half.x and absf(all[i + 1].z) < half.z:
			faces.append_array([all[i], all[i + 1], all[i + 2]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.collision_layer = Game.L_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	body.rotation.y = yaw
	add_child(body)
	for w: Array in walls:
		var s := BoxShape3D.new()
		s.size = w[0]
		_collider(s, pos + (w[1] as Vector3).rotated(Vector3.UP, yaw), yaw, Game.L_NAV)


func _camp() -> void:
	var metal := mat(Color(0.16, 0.17, 0.16), 0.5, 0.5)
	# tenda de comando, com a porta para o sul
	_shelter("tenda", Vector3(-3, 0, -54.5), 0.0, [
		[Vector3(6.8, 2, 0.3), Vector3(0, 1, -3.3)], [Vector3(0.3, 2, 6.8), Vector3(-3.35, 1, 0)], [Vector3(0.3, 2, 6.8), Vector3(3.35, 1, 0)],
		[Vector3(2.6, 2, 0.3), Vector3(-2.1, 1, 3.3)], [Vector3(2.6, 2, 0.3), Vector3(2.1, 1, 3.3)]])
	_prop("mesa_radio", Vector3(-3, 0, -56))
	var table := BoxShape3D.new()
	table.size = Vector3(1.5, 1.2, 0.95)
	_collider(table, Vector3(-3, 0.6, -56.3))
	_lamp(Vector3(-3, 2.2, -54.5), 7.0)
	Game.interactables.append({
		"pos": DATA_POS, "radius": 2.2, "time": 3.0, "only": "", "label": "Copiar dados inimigos",
		"action": Game.take_data,
	})
	# antena de rádio
	_solid(Vector3(0.5, 9, 0.5), Vector3(3.5, 4.5, -58), metal)
	for i in 3:
		_mesh(_box_mesh(Vector3(2.4 - i * 0.6, 0.06, 0.06)), metal, Vector3(3.5, 6.5 + i, -58))
	# barracas
	for t: Array in [[-14, -50, 0.5], [-15, -40, 1.2], [13, -54, -0.6], [15, -44, -1.4]]:
		_shelter("barraca", Vector3(t[0], 0, t[1]), t[2], [[Vector3(4.1, 2, 4.7), Vector3(0, 1, 0)]])
		Game.covers.append(Vector3(t[0], 2.6, t[1]))
	# caixas e sacos de areia
	for c: Array in [[6, -40, 0.2], [7.2, -41, 0.5], [-8, -43, 0.9], [9, -50, 0.1], [-10, -34, 0.3], [4, -34, 0.7], [-5, -48, 0.4]]:
		_block("caixa", Vector3(1.08, 1.1, 1.08), Vector3(c[0], 0, c[1]), c[2])
	_block("caixa", Vector3(1.08, 1.1, 1.08), Vector3(6.4, 1.08, -40.4), 0.8, false)
	for b: Array in [[-6, -27, 0.1], [6, -27, -0.1], [-19, -34, 0.9], [19, -36, -0.9], [18, -54, 0.5], [BRIDGE_X - 4.4, -1, 0.0], [BRIDGE_X + 4.4, -1, 0.0]]:
		_block("sacos", Vector3(3.9, 1.0, 0.8), Vector3(b[0], 0, b[1]), b[2])
	# fogueira
	_prop("fogueira", Vector3(0, 0, -42))
	var pit := CylinderShape3D.new()
	pit.radius = 0.8
	pit.height = 0.8
	_collider(pit, Vector3(0, 0.4, -42))
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.55, 0.15)
	_mesh(_cyl(0.0, 0.28, 0.9, 7), fire, Vector3(0, 0.5, -42))
	_lamp(Vector3(0, 1.2, -42), 11.0)
	# munição
	for a: Vector3 in [Vector3(9.5, 0, -47), Vector3(-10.5, 0, -46), Vector3(3.5, 0, 88)]:
		_prop("caixa_municao", a, a.x * 0.4)
		Game.interactables.append({
			"pos": a, "radius": 1.8, "time": 0.8, "only": "", "label": "Pegar munição",
			"action": _resupply,
		})


func _resupply() -> void:
	for o in Game.squad:
		o.refill()
	Sfx.play("click")
	Game.say("Munição reposta para toda a equipe.", 2.5)


func _lamp(pos: Vector3, r: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.68, 0.33)
	l.light_energy = 2.2
	l.omni_range = r
	add_child(l)


# --- vegetação ------------------------------------------------------------------

func _leaf_mat(tint: Color, glow: Color, sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaf.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("sway", sway)
	return m


## Folha arqueada feita de geometria: sai da base, sobe e cai na ponta.
func _frond(st: SurfaceTool, yaw: float, length: float, width: float, rise: float, droop: float, segs: int, shade: float) -> void:
	var out := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-out.z, 0, out.x)
	var rows: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var c := out * length * t * (1.0 - 0.15 * t) + Vector3.UP * (rise * t - droop * t * t)
		var w := width * sin(PI * clampf(t * 0.92 + 0.08, 0.0, 1.0)) * 0.5
		rows.append([c - side * w - Vector3.UP * w * 0.25, c, c + side * w - Vector3.UP * w * 0.25, t])
	st.set_color(Color(shade, shade, shade * 0.95))
	for i in segs:
		for k in 2:
			var a: Vector3 = rows[i][k]
			var b: Vector3 = rows[i][k + 1]
			var c: Vector3 = rows[i + 1][k]
			var d: Vector3 = rows[i + 1][k + 1]
			var n := (b - a).cross(c - a)
			if n.length() < 0.00001:
				n = (d - b).cross(c - b)
			n = n.normalized()
			if n.y < 0.0:
				n = -n
			n = (n + Vector3.UP * 0.6).normalized()
			for v: Array in [[a, i], [c, i + 1], [b, i], [b, i], [c, i + 1], [d, i + 1]]:
				st.set_normal(n)
				st.set_uv(Vector2(0.5, float(v[1]) / segs))
				st.add_vertex(v[0])


func _plant(count: int, length: float, width: float, rise: float, droop: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var k := rng.randf_range(0.75, 1.15)
		_frond(st, TAU * i / count + rng.randf_range(-0.25, 0.25), length * k, width, rise * rng.randf_range(0.7, 1.3), droop * k, segs, rng.randf_range(0.7, 1.2))
	return st.commit()


## Copa: folhas grandes espalhadas em vários tufos achatados.
func _canopy(leaves: int, vines := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clumps: Array[Vector3] = [Vector3.ZERO]
	for i in 5:
		clumps.append(Vector3(cos(i * 1.26) * 2.3, rng.randf_range(-1.3, 0.5), sin(i * 1.26) * 2.3))
	for i in leaves:
		var c: Vector3 = clumps[i % clumps.size()]
		var d := Vector3(rng.randfn(), rng.randfn() * 0.55, rng.randfn()).normalized()
		var p := c + d * Vector3(1.9, 1.1, 1.9) * rng.randf_range(0.55, 1.0)
		var along := (d + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.8, 0.1), rng.randf_range(-0.6, 0.6))).normalized() * rng.randf_range(0.42, 0.72)
		var side := along.cross(Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3))).normalized() * rng.randf_range(0.13, 0.21)
		var n := (d + Vector3.UP * 0.5).normalized()
		var s := rng.randf_range(0.6, 1.15) * (0.8 + 0.2 * d.y)
		st.set_color(Color(s, s, s * 0.9))
		for v: Vector3 in [p - along * 0.5, p + side, p + along, p - along * 0.5, p + along, p - side]:
			st.set_normal(n)
			st.set_uv(Vector2(0.5, 0.6))
			st.add_vertex(v)
	if vines: # cipós pendurados na copa
		for i in 9:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 2.9)
			var w := Vector3(-sin(a), 0, cos(a)) * 0.016
			var low := p + Vector3(rng.randf_range(-0.3, 0.3), -rng.randf_range(2.5, 6.5), rng.randf_range(-0.3, 0.3))
			st.set_color(Color(1.1, 0.75, 0.8))
			st.set_normal(Vector3(cos(a), 0.3, sin(a)).normalized())
			for v: Array in [[p - w, 0.3], [low - w, 1.0], [p + w, 0.3], [p + w, 0.3], [low - w, 1.0], [low + w, 1.0]]:
				st.set_uv(Vector2(0.5, v[1]))
				st.add_vertex(v[0])
	return st.commit()


## Copa de palmeira: folhas arqueadas com folíolos dos dois lados.
func _palm_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var yaw := TAU * i / 13.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-out.z, 0, out.x)
		var length := rng.randf_range(2.6, 3.4)
		var rise := rng.randf_range(0.7, 2.6)
		var droop := rng.randf_range(2.2, 3.2)
		var shade := rng.randf_range(0.7, 1.15)
		st.set_color(Color(shade, shade, shade * 0.9))
		st.set_normal((Vector3.UP + out * 0.3).normalized())
		for k in 13:
			var t := (k + 0.6) / 13.0
			var t2 := t + 0.05
			var a := out * length * t + Vector3.UP * (rise * t - droop * t * t)
			var b := out * length * t2 + Vector3.UP * (rise * t2 - droop * t2 * t2)
			var reach := 0.85 * sin(PI * clampf(t * 0.8 + 0.2, 0.0, 1.0)) + 0.12
			for sx: float in [-1.0, 1.0]:
				var tip := a + (side * sx * 0.85 + out * 0.55 + Vector3.DOWN * 0.45) * reach
				for v: Array in [[a, t], [b, t2], [tip, t + 0.25]]:
					st.set_uv(Vector2(0.5, v[1]))
					st.add_vertex(v[0])
			var w := 0.035 * (1.2 - t)
			for v: Vector3 in [a - side * w, a + side * w, b]: # nervura
				st.set_uv(Vector2(0.5, t))
				st.add_vertex(v)
	return st.commit()


## Copa de embaúba: galhos em candelabro, cada um com uma roda de folhas largas.
func _umbrella_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var yaw := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw)) * (rng.randf_range(1.2, 2.3) if i < 7 else 0.0)
		var tip := out + Vector3.UP * rng.randf_range(0.7, 2.0)
		st.set_color(Color(0.8, 0.7, 1.2))
		st.set_uv(Vector2(0.5, 0.2))
		for k in 3: # galho
			var a := TAU * k / 3.0
			var b := TAU * (k + 1) / 3.0
			var ra := Vector3(cos(a), 0, sin(a)) * 0.05
			var rb := Vector3(cos(b), 0, sin(b)) * 0.05
			st.set_normal((ra + rb).normalized())
			var low := Vector3.DOWN * 0.6
			for v: Vector3 in [low + ra, tip + ra * 0.6, low + rb, low + rb, tip + ra * 0.6, tip + rb * 0.6]:
				st.add_vertex(v)
		for k in 9:
			var a := TAU * k / 9.0 + rng.randf_range(-0.15, 0.15)
			var d := Vector3(cos(a), 0, sin(a))
			var w := Vector3(-d.z, 0, d.x) * rng.randf_range(0.17, 0.26)
			var l := rng.randf_range(0.65, 1.0)
			var mid := tip + d * l * 0.62 + Vector3.DOWN * rng.randf_range(0.0, 0.18)
			var end := tip + d * l + Vector3.DOWN * rng.randf_range(0.3, 0.6)
			var s := rng.randf_range(0.7, 1.2)
			st.set_color(Color(s, s, s))
			st.set_normal((Vector3.UP + d * 0.4).normalized())
			for v: Array in [[tip, 0.3], [mid - w, 0.6], [mid + w, 0.6], [mid - w, 0.6], [end, 0.9], [mid + w, 0.6]]:
				st.set_uv(Vector2(0.5, v[1]))
				st.add_vertex(v[0])
	return st.commit()


## Touceira de bambu: colmos que se abrem para fora, com tufos de folhas finas no alto.
func _bamboo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var yaw := TAU * i / 13.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var root := out * rng.randf_range(0.05, 0.5)
		var h := rng.randf_range(5.0, 8.0)
		var bend := rng.randf_range(0.6, 2.2)
		var at := func(t: float) -> Vector3: return root + out * bend * t * t + Vector3.UP * h * (t - 0.12 * t * t * t)
		var shade := rng.randf_range(0.8, 1.2)
		st.set_color(Color(shade * 1.1, shade, shade * 0.8))
		for k in 5:
			var t := k / 5.0
			var t2 := (k + 1) / 5.0
			var p: Vector3 = at.call(t)
			var q: Vector3 = at.call(t2)
			for m in 4:
				var a := Vector3(cos(TAU * m / 4.0), 0, sin(TAU * m / 4.0))
				var b := Vector3(cos(TAU * (m + 1) / 4.0), 0, sin(TAU * (m + 1) / 4.0))
				var r1 := 0.045 * (1.0 - 0.7 * t)
				var r2 := 0.045 * (1.0 - 0.7 * t2)
				st.set_normal((a + b).normalized())
				for v: Array in [[p + a * r1, t], [q + a * r2, t2], [p + b * r1, t], [p + b * r1, t], [q + a * r2, t2], [q + b * r2, t2]]:
					st.set_uv(Vector2(0.5, v[1] * v[1]))
					st.add_vertex(v[0])
		for k in 16:
			var t := rng.randf_range(0.4, 1.0)
			var p: Vector3 = at.call(t)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), rng.randf_range(-0.5, 0.2), sin(a)).normalized()
			var w := d.cross(Vector3.UP).normalized() * 0.05
			var s := rng.randf_range(0.6, 1.1)
			st.set_color(Color(s * 0.75, s, s * 0.7))
			st.set_normal((d + Vector3.UP).normalized())
			for f in 3: # leque de folhas compridas
				var e := p + d.rotated(Vector3.UP, (f - 1) * 0.55) * rng.randf_range(0.55, 0.95) + Vector3.DOWN * 0.15
				for v: Vector3 in [p - w, e, p + w]:
					st.set_uv(Vector2(0.5, t * t))
					st.add_vertex(v)
	return st.commit()


## Tronco unitário (altura 1, raio 1) com gomos na raiz.
func _trunk(prof: Array, sides: int, flute: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in prof.size():
		var force: float = flute[1] * maxf(0.0, 1.0 - prof[r][0] / 0.14)
		for i in sides + 1:
			var a := TAU * i / sides
			var rad: float = prof[r][1] * (1.0 + force * sin(a * flute[0]) + 0.05 * sin(a * 3.0))
			var s := 0.8 + 0.3 * absf(sin(a * 2.5))
			st.set_color(Color(s, s, s))
			st.set_uv(Vector2(float(i) / sides * 2.0, prof[r][0] * 6.0))
			st.set_normal(Vector3(cos(a), 0.1, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a) * rad, prof[r][0], sin(a) * rad))
	for r in prof.size() - 1:
		for i in sides:
			var a := r * (sides + 1) + i
			var b := a + sides + 1
			for idx: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(idx)
	return st.commit()


## Desenha muitas cópias divididas em blocos, para descartar o que está fora da tela.
func _scatter(mesh: Mesh, material: Material, xforms: Array[Transform3D], far: float, shadows: bool) -> void:
	var chunks := {}
	for x in xforms:
		var key := Vector2i(floori(x.origin.x / 30.0), floori(x.origin.z / 30.0))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(x)
	for key: Vector2i in chunks:
		var list: Array = chunks[key]
		var origin := Vector3(key.x * 30.0 + 15.0, 0, key.y * 30.0 + 15.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var t: Transform3D = list[i]
			t.origin -= origin
			mm.set_instance_transform(i, t)
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = material
		n.position = origin
		n.visibility_range_end = far
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)


func _yaw_xf(pos: Vector3, scale3: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(scale3), pos)


## Espécies da mata. `share` é a porcentagem; `profile` é [altura, raio] ao longo do tronco,
## de 0 a 1; `flute` são os gomos da raiz: [quantos, força].
const TREES := {
	"comum": {"share": 26.0, "r": [0.22, 0.42], "h": [8.5, 13.5], "crown": [0.8, 1.35], "leaf": Color(0.13, 0.22, 0.06), "bark": Color(0.29, 0.23, 0.16), "sway": 0.16,
		"profile": [[0.0, 1.9], [0.04, 1.3], [0.12, 1.0], [0.55, 0.78], [1.0, 0.5]], "sides": 9, "flute": [4, 0.3]},
	"clara": {"share": 22.0, "r": [0.2, 0.34], "h": [7.5, 11.5], "crown": [0.7, 1.15], "leaf": Color(0.20, 0.27, 0.06), "bark": Color(0.40, 0.35, 0.26), "sway": 0.16,
		"profile": [[0.0, 1.5], [0.05, 1.1], [0.5, 0.85], [1.0, 0.5]], "sides": 8, "flute": [3, 0.15]},
	"palmeira": {"share": 20.0, "r": [0.13, 0.19], "h": [6.5, 13.0], "crown": [0.85, 1.2], "leaf": Color(0.15, 0.26, 0.08), "bark": Color(0.44, 0.40, 0.33), "sway": 0.2,
		"profile": [[0.0, 1.8], [0.03, 1.2], [0.5, 0.95], [0.9, 0.85], [0.93, 1.1], [1.0, 0.7]], "sides": 7, "flute": [5, 0.1]},
	"embauba": {"share": 15.0, "r": [0.12, 0.2], "h": [7.0, 11.0], "crown": [0.9, 1.25], "leaf": Color(0.21, 0.30, 0.13), "bark": Color(0.62, 0.59, 0.50), "sway": 0.12,
		"profile": [[0.0, 1.5], [0.05, 1.0], [0.6, 0.85], [1.0, 0.65]], "sides": 7, "flute": [4, 0.1]},
	"gigante": {"share": 7.0, "r": [0.6, 0.85], "h": [15.0, 19.0], "crown": [1.7, 2.1], "leaf": Color(0.10, 0.19, 0.07), "bark": Color(0.36, 0.31, 0.24), "sway": 0.1,
		"profile": [[0.0, 2.3], [0.03, 1.7], [0.08, 1.25], [0.16, 0.95], [0.6, 0.75], [1.0, 0.5]], "sides": 20, "flute": [5, 0.42]},
	"bambu": {"share": 10.0, "r": [1.0, 1.0], "h": [1.0, 1.0], "crown": [0.85, 1.25], "leaf": Color(0.30, 0.35, 0.10), "sway": 0.3},
}


func _trees() -> void:
	var trunks := {}
	var crowns := {}
	for kind: String in TREES:
		trunks[kind] = [] as Array[Transform3D]
		crowns[kind] = [] as Array[Transform3D]
	var dice := RandomNumberGenerator.new() # sorteio próprio das espécies
	dice.seed = 8
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < 430 and tries < 9000:
		tries += 1
		var p := Vector2(rng.randf_range(-HALF_X, HALF_X), rng.randf_range(-HALF_Z, HALF_Z))
		if not _is_clear(p.x, p.y, 2.8):
			continue
		var ok := true
		for q in placed:
			if q.distance_squared_to(p) < 17.0:
				ok = false
				break
		if ok:
			placed.append(p)
	var inside := placed.size()
	# moldura densa fora da área jogável
	for i in 420:
		var a := rng.randi() % 4
		var p := Vector2(rng.randf_range(-88, 88), rng.randf_range(-128, 128))
		if a < 2:
			p.x = (HALF_X + rng.randf_range(0, 18)) * (1 if a == 0 else -1)
		else:
			p.y = (HALF_Z + rng.randf_range(0, 18)) * (1 if a == 2 else -1)
		if p.y < 3.0 or p.y > 17.0:
			placed.append(p)
	for i in placed.size():
		var p := placed[i]
		var pick := dice.randf() * 100.0
		var kind := ""
		for k: String in TREES:
			kind = k
			pick -= TREES[k].share
			if pick < 0.0:
				break
		var t: Dictionary = TREES[kind]
		var r: float = dice.randf_range(t.r[0], t.r[1])
		var h: float = dice.randf_range(t.h[0], t.h[1])
		var pos := Vector3(p.x, -0.05, p.y)
		trunks[kind].append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(r, h, r)), pos))
		var s: float = dice.randf_range(t.crown[0], t.crown[1])
		var top := pos + Vector3.UP * (h - 0.3) if kind != "bambu" else pos
		crowns[kind].append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(s, s, s)), top))
		if i < inside:
			var wide: float = r * 1.05 if kind != "bambu" else 0.55
			var shape := CylinderShape3D.new()
			shape.radius = wide
			shape.height = 6.0
			_collider(shape, Vector3(p.x, 3.0, p.y))
			Game.covers.append(Vector3(p.x, wide, p.y))
	var first := get_child_count()
	for kind: String in TREES:
		var t: Dictionary = TREES[kind]
		var crown: ArrayMesh
		match kind:
			"palmeira": crown = _palm_crown()
			"embauba": crown = _umbrella_crown()
			"bambu": crown = _bamboo()
			"gigante": crown = _canopy(620, true)
			_: crown = _canopy(430)
		if kind != "bambu":
			var bark := StandardMaterial3D.new()
			bark.albedo_color = t.bark
			bark.vertex_color_use_as_albedo = true
			bark.roughness = 0.95
			bark.albedo_texture = noise_tex
			bark.uv1_scale = Vector3(1, 0.5, 1)
			_scatter(_trunk(t.profile, t.sides, t.flute), bark, trunks[kind], 130.0, true)
		_scatter(crown, _leaf_mat(t.leaf, Color(0.5, 0.5, 0.1), t.sway), crowns[kind], 130.0, true)
	tree_nodes = get_children().slice(first)


## Pedras, troncos caídos e samambaias grandes à beira das trilhas.
## Sorteio próprio, para não mudar o lugar das árvores.
func _landmarks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var taken: Array[Vector3] = Game.covers.duplicate()
	var leaves := _leaf_mat(Color.WHITE, Color(0.45, 0.5, 0.12), 0.05) # a cor vem dos vértices
	# modelo, quantos, distância mínima e máxima da trilha, raio ocupado
	for k: Array in [["pedra", 18, 3.6, 9.0, 1.6], ["tronco", 10, 4.4, 10.0, 2.3], ["samambaia", 30, 2.6, 7.0, 1.0]]:
		var id: String = k[0]
		var left: int = k[1]
		for t in 4000:
			if left == 0:
				break
			var p := Vector3(dice.randf_range(-62, 62), 0, dice.randf_range(-102, 100))
			var gap := path_dist(Vector2(p.x, p.z))
			if gap > k[3] or not _is_clear(p.x, p.z, k[2], 1.0):
				continue
			var free := true
			for c in taken:
				if Vector2(c.x - p.x, c.z - p.z).length() < c.y + k[4] + 0.6:
					free = false
					break
			if not free:
				continue
			left -= 1
			taken.append(Vector3(p.x, k[4], p.z))
			var yaw := dice.randf() * TAU
			var size := dice.randf_range(0.9, 1.35)
			match id:
				"pedra":
					_block(id, Vector3(1.8, 0.95, 1.65) * size, p, yaw)
					_last_prop.scale = Vector3.ONE * size
				"tronco": # esticado: o modelo é um pedaço curto
					_block(id, Vector3(4.0, 0.9, 1.0), p, yaw)
					_last_prop.scale = Vector3(2.15, 1.0, 0.95)
				_:
					_prop(id, p, yaw).scale = Vector3.ONE * size
					for m: MeshInstance3D in _last_prop.find_children("*", "MeshInstance3D", true, false):
						m.material_override = leaves
						m.visibility_range_end = 70.0
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _undergrowth() -> void:
	var fern := _plant(9, 0.85, 0.24, 0.75, 0.75, 3)
	var broad := _plant(7, 1.5, 0.5, 1.7, 1.25, 4)
	var sets := [
		[fern, 2300, 1.7, Color(0.16, 0.27, 0.07), 60.0, 0.6, 1.3],
		[broad, 750, 2.4, Color(0.11, 0.24, 0.07), 80.0, 0.7, 1.35],
	]
	for s: Array in sets:
		var list: Array[Transform3D] = []
		for i: int in s[1]:
			var x := rng.randf_range(-78, 78)
			var z := rng.randf_range(-118, 118)
			if _is_clear(x, z, s[2], -1.0):
				var k := rng.randf_range(s[5], s[6])
				list.append(_yaw_xf(Vector3(x, 0, z), Vector3(k, k, k)))
		_scatter(s[0], _leaf_mat(s[3], Color(0.45, 0.5, 0.12), 0.08), list, s[4], false)


## Parede de mata além dos limites, para esconder o fim do mapa.
func _backdrop() -> void:
	var list: Array[Transform3D] = []
	for i in 900:
		var side := i % 4
		var x := rng.randf_range(-88, 88)
		var z := rng.randf_range(-128, 128)
		if side < 2:
			x = (HALF_X + 1.0 + rng.randf() * 17.0) * (1 if side == 0 else -1)
		else:
			z = (HALF_Z + 1.0 + rng.randf() * 17.0) * (1 if side == 2 else -1)
		if z > 2.0 and z < 18.0:
			continue
		var k := rng.randf_range(2.2, 4.2)
		list.append(_yaw_xf(Vector3(x, 0, z), Vector3(k, k * 1.25, k)))
	_scatter(_plant(8, 1.5, 0.45, 1.9, 1.1, 4), _leaf_mat(Color(0.10, 0.19, 0.06), Color(0.4, 0.42, 0.1), 0.05), list, 140.0, false)


## Moitas altas onde agachar esconde a equipe de verdade.
func _hiding_spots() -> void:
	var tall := _plant(11, 0.8, 0.26, 1.75, 0.75, 4)
	var spots: Array[Vector2] = [
		Vector2(10, 32), Vector2(9, 21), Vector2(20, 21), Vector2(-11, -21), Vector2(10, -22),
		Vector2(-24, -38), Vector2(-22, -52), Vector2(24, -46), Vector2(8, -66), Vector2(-8, -64),
		Vector2(-39, -14), Vector2(3, 50), Vector2(-9, 60), Vector2(13, 78),
	]
	var tries := 0
	while spots.size() < 75 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(-62, 62), rng.randf_range(-102, 92))
		if _is_clear(p.x, p.y, 2.6, 1.0):
			spots.append(p)
	var list: Array[Transform3D] = []
	for p in spots:
		var r := rng.randf_range(2.0, 2.9)
		Game.bushes.append(Vector3(p.x, r, p.y))
		for i in int(r * 9.0):
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var k := rng.randf_range(0.8, 1.15)
			list.append(_yaw_xf(Vector3(p.x + cos(a) * d, 0, p.y + sin(a) * d), Vector3(k, k, k)))
	_scatter(tall, _leaf_mat(Color(0.30, 0.36, 0.09), Color(0.55, 0.55, 0.12), 0.1), list, 90.0, false)


func _sun_shafts() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shaft.gdshader")
	for i in 26:
		var line: Array = PATHS[i % 3]
		var k := rng.randi() % (line.size() - 1)
		var p: Vector2 = (line[k] as Vector2).lerp(line[k + 1], rng.randf())
		var n := _mesh(_cyl(0.6, 1.5, 19.0, 20), m, Vector3(p.x + rng.randf_range(-4, 4), 6.0, p.y), Vector3(deg_to_rad(-52), deg_to_rad(152), 0))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 75.0


func _extraction() -> void:
	var t := TorusMesh.new()
	t.inner_radius = EXTRACTION_R - 0.25
	t.outer_radius = EXTRACTION_R
	t.rings = 48
	t.ring_segments = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.9, 0.62, 0.12)
	_mesh(t, m, EXTRACTION)
	for i in 4:
		var a := i * TAU / 4 + 0.4
		_mesh(_cyl(0.05, 0.05, 0.4, 6), m, EXTRACTION + Vector3(cos(a), 0, sin(a)) * EXTRACTION_R + Vector3.UP * 0.2)


# --- helicóptero ------------------------------------------------------------------

const ROTOR := Vector3(0.014, 4.274, -1.23) ## eixo do rotor no modelo
const HOVER := Vector3(0, 3.0, 0)

var heli: Node3D
var _rotor: Node3D
var _heli_audio: AudioStreamPlayer3D


## Aproxima o helicóptero conforme o tempo que falta para a extração.
func fly_helicopter(left: float, delta: float) -> void:
	if heli == null:
		heli = _prop("helicoptero", EXTRACTION + Vector3(90, 45, 60))
		_rotor = Node3D.new()
		_rotor.position = ROTOR
		heli.add_child(_rotor)
		var blades: Node3D = heli.get_node("rotor")
		blades.reparent(_rotor, false)
		blades.position = -ROTOR
		_heli_audio = AudioStreamPlayer3D.new()
		_heli_audio.stream = load("res://sons/helicoptero_1.ogg")
		_heli_audio.stream.loop = true
		_heli_audio.unit_size = 28.0
		_heli_audio.max_distance = 260.0
		_heli_audio.volume_db = -2.0
		heli.add_child(_heli_audio)
		_heli_audio.play()
	_rotor.rotate_y(delta * 26.0)
	# chega de longe, freia e paira sobre a clareira nos segundos finais
	var t := clampf((Game.EXTRACT_TIME - left) / (Game.EXTRACT_TIME - 4.0), 0.0, 1.0)
	var k := 1.0 - pow(1.0 - t, 2.2)
	var from := EXTRACTION + Vector3(90, 45, 60)
	var goal := from.lerp(EXTRACTION + HOVER, k)
	goal.y = lerpf(from.y, HOVER.y, smoothstep(0.25, 1.0, t))
	goal.y += sin(Time.get_ticks_msec() * 0.0011) * 0.12
	heli.position = heli.position.lerp(goal, minf(1.0, delta * 3.0))
	var brake := smoothstep(0.35, 0.8, t) * (1.0 - smoothstep(0.85, 1.0, t))
	heli.rotation = Vector3(brake * 0.16 - 0.07 * (1.0 - t), atan2(from.x - EXTRACTION.x, from.z - EXTRACTION.z), sin(Time.get_ticks_msec() * 0.0008) * 0.02)


# --- navegação e reforços --------------------------------------------------------

func _bake_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Game.L_WORLD | Game.L_NAV
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.filter_baking_aabb = AABB(Vector3(-HALF_X + 2, -1, -HALF_Z + 2), Vector3(HALF_X * 2 - 4, 3, HALF_Z * 2 - 4))
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)


func spawn_enemy(pos: Vector3, route: Array[Vector3], gun := "") -> Enemy:
	var e := Enemy.new()
	e.gun = gun
	e.route = route
	e.position = pos
	add_child(e)
	Game.enemies.append(e)
	return e


## Munição deixada por um inimigo abatido, com brilho para ser achada no mato.
func drop_ammo(pos: Vector3) -> void:
	var d := Node3D.new()
	d.position = Vector3(pos.x, 0.0, pos.z) + Basis(Vector3.UP, rng.randf() * TAU) * Vector3(0.7, 0, 0)
	d.rotation.y = rng.randf() * TAU
	add_child(d)
	for i in 2:
		_mesh(_box_mesh(Vector3(0.07, 0.05, 0.2)), mat(Color(0.30, 0.25, 0.19)), Vector3(i * 0.09 - 0.045, 0.03, i * 0.04), Vector3(0, i * 0.35, 0), d)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.95, 0.67, 0.13)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.26
	ring.outer_radius = 0.29
	ring.rings = 24
	ring.ring_segments = 4
	_mesh(ring, glow, Vector3(0, 0.03, 0), Vector3.ZERO, d).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.ammo_drops.append(d)


## Próxima arma longa do monte embaralhado; a padrão dos inimigos ("") vai no meio.
func _draw_gun() -> String:
	if _guns.is_empty():
		_guns = Arsenal.long_guns() + [""]
		_guns.shuffle()
	return _guns.pop_back()


func spawn_garrison() -> void:
	var routes: Array[Array] = [
		[Vector3(5, 0, 68), Vector3(-4, 0, 52)],
		[Vector3(-20, 0, 45), Vector3(-42, 0, 30), Vector3(-30, 0, 55)],
		[Vector3(6, 0, 38), Vector3(12, 0, 26), Vector3(26, 0, 36)],
		[Vector3(12.5, 0, -3)],
		[Vector3(15.5, 0, -3), Vector3(14, 0, 12)],
		[Vector3(-40, 0, -18), Vector3(-26, 0, -30)],
		[Vector3(-3, 0, -29), Vector3(6, 0, -31), Vector3(-9, 0, -36)],
		[Vector3(2.5, 0, -41)],
		[Vector3(-2, 0, -40)],
		[Vector3(-4.6, 0, -50.2)],
		[Vector3(10, 0, -45), Vector3(16, 0, -36), Vector3(10, 0, -57)],
		[Vector3(-11, 0, -46), Vector3(-18, 0, -38), Vector3(-10, 0, -58)],
		[Vector3(5, 0, -61), Vector3(-7, 0, -61)],
	]
	# cada partida sorteia quem usa o quê, sem repetir arma longa; parte da guarda
	# do acampamento leva só pistola
	var sidearms := Arsenal.PISTOLS.duplicate()
	sidearms.shuffle()
	for i in routes.size():
		var list: Array[Vector3] = []
		list.assign(routes[i])
		spawn_enemy(list[0], list, sidearms.pop_back() if i in [7, 8, 9, 12] else _draw_gun())


func spawn_reinforcements() -> void:
	var far: Array[Vector3] = [Vector3(-58, 0, -92), Vector3(-50, 0, -60), Vector3(56, 0, -40), Vector3(20, 0, -98)]
	far.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return Game.flat_dist(a, Game.player.global_position) > Game.flat_dist(b, Game.player.global_position))
	for i in 5:
		var p := far[i % 2] + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
		p = Game.on_nav(p)
		var e := spawn_enemy(p, [World.CAMP] as Array[Vector3], _draw_gun())
		e.hunter = true
		e.alert(Game.player.global_position)
