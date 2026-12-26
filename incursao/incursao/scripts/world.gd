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
const LOD_AT := 18.0 ## distância em que a mata troca para a malha simples
const MASK_SIZE := Vector2(180, 260)

## Trilhas de lama; também mantêm o caminho livre de árvores.
const PATHS := [
	[Vector2(0, 108), Vector2(0, 90), Vector2(8, 72), Vector2(-4, 54), Vector2(6, 36), Vector2(14, 20), Vector2(14, 0), Vector2(8, -14), Vector2(0, -26), Vector2(0, -45)],
	[Vector2(-4, 54), Vector2(-26, 42), Vector2(-44, 28), Vector2(-48, 14), Vector2(-48, 4), Vector2(-42, -14), Vector2(-30, -34), Vector2(-18, -45)],
	[Vector2(12, -50), Vector2(28, -62), Vector2(40, -78), Vector2(48, -92)],
]

var start := START ## onde a equipe começa
var rng := RandomNumberGenerator.new()
var noise_tex: NoiseTexture2D
var nav: NavigationRegion3D
var rope_barriers: Array[Node] = []
var rope_link: NavigationLink3D
var rope_deployed := false
var _guns: Array = [] ## monte de armas dos inimigos
var _looks: Array = [] ## monte de aparências dos inimigos
var grass: Grass
var tree_nodes: Array[Node] = [] ## para medir o custo em tests/custo.gd
var rope_posts: Array[Node] = []
var _mats := {}
var _lods := [] ## [MultiMesh, malha de perto, malha de longe, centro do bloco]
var _lod_i := 0
var _last_prop: Node3D
var breaks: Breakables
var env: Environment
var wet := 1.0 ## poças na trilha
var _mask_img: Image
var _mask_tex: ImageTexture


## Ruído, navegação e o sistema de quebra, comuns a todas as fases.
func _begin() -> void:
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
	breaks = Breakables.new()
	add_child(breaks)


func build() -> void:
	_begin()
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
	sun.light_color = Color(1.0, 0.90, 0.74)
	sun.light_energy = 3.4
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_blur = 1.5
	sun.shadow_normal_bias = 2.5
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.40, 0.54, 0.66)
	sky_mat.sky_horizon_color = Color(0.88, 0.87, 0.80)
	sky_mat.ground_horizon_color = Color(0.88, 0.87, 0.80)
	sky_mat.ground_bottom_color = Color(0.36, 0.33, 0.24)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY # a mata não usa: ver shaders/ambiente.gdshaderinc
	env.ambient_light_energy = 1.5
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.65, 0.67, 0.58)
	env.fog_light_energy = 0.75
	env.fog_sun_scatter = 0.25
	env.fog_density = 0.010
	env.fog_sky_affect = 0.75
	env.adjustment_enabled = true # o AgX tira cor; isto devolve um pouco
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## Quanto o chão é de terra batida em um ponto: 0 mata, 1 trilha.
func _mask_at(p: Vector2) -> float:
	var v := 1.0 - smoothstep(1.2, 4.0, path_dist(p))
	v = maxf(v, 0.8 * (1.0 - smoothstep(12.0, CAMP_R, p.distance_to(Vector2(CAMP.x, CAMP.z)))))
	v = maxf(v, 0.7 * (1.0 - smoothstep(4.0, 10.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))))
	return maxf(v, 1.0 - smoothstep(0.5, 3.0, absf(p.y - 10.0) - 5.0))


## Faixas de chão, de z a z; entre elas passa o rio.
func _slabs() -> Array:
	return [Vector2(BANK_S, 130.0), Vector2(-130.0, BANK_N)]


func _ground() -> void:
	var img := Image.create(180, 260, false, Image.FORMAT_R8)
	for y in 260:
		for x in 180:
			img.set_pixel(x, y, Color(_mask_at(Vector2(x + 0.5 - 90.0, y + 0.5 - 130.0)), 0, 0))
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/ground.gdshader")
	var mask := ImageTexture.create_from_image(img)
	_mask_img = img
	_mask_tex = mask
	gm.set_shader_parameter("path_mask", mask)
	gm.set_shader_parameter("noise_tex", noise_tex)
	gm.set_shader_parameter("map_size", MASK_SIZE)
	gm.set_shader_parameter("wet", wet)
	for id: String in ["folhico", "musgo", "lama"]:
		gm.set_shader_parameter(id, load("res://art/mata/%s.png" % id))
		gm.set_shader_parameter(id + "_n", load("res://art/mata/%s_n.png" % id))
	for r: Vector2 in _slabs():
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


## Terra revirada pela explosão: o mapa da trilha ganha uma mancha, e a grama dali some.
func crater(pos: Vector3, r: float) -> void:
	var c := Vector2(pos.x, pos.z)
	for y in range(floori(c.y - r) - 1, ceili(c.y + r) + 1):
		for x in range(floori(c.x - r) - 1, ceili(c.x + r) + 1):
			var at := Vector2i(x + 90, y + 130)
			if Rect2i(0, 0, 180, 260).has_point(at):
				var v := 1.0 - smoothstep(r * 0.6, r * 1.3, Vector2(x + 0.5, y + 0.5).distance_to(c))
				_mask_img.set_pixelv(at, Color(maxf(v, _mask_img.get_pixelv(at).r), 0, 0))
	_mask_tex.update(_mask_img)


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
	breaks.add("ponte", _collider(deck, Vector3(BRIDGE_X, -0.13, 10)), Vector3(BRIDGE_X, 0, 10), 5.0)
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


## Modelo com colisão de caixa, usado como cobertura até alguém o quebrar.
func _block(id: String, size: Vector3, pos: Vector3, yaw: float, cover := true) -> void:
	var extra := {"node": _prop(id, pos, yaw), "model": id}
	var s := BoxShape3D.new()
	s.size = size
	if cover:
		extra.cover = Vector3(pos.x, maxf(size.x, size.z) * 0.5, pos.z)
		Game.covers.append(extra.cover)
	breaks.add(id, _collider(s, pos + Vector3.UP * size.y * 0.5, yaw), pos, maxf(size.x, size.z) * 0.5, extra)


## Barraca ou tenda: a colisão segue a lona, com portas e janelas de verdade.
## `walls` são caixas [tamanho, posição] que só a navegação da IA enxerga.
func _shelter(id: String, pos: Vector3, yaw: float, walls: Array, extra := {}) -> void:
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
	extra.node = n
	breaks.add("lona", body, pos, half.x - 0.5, extra)
	for w: Array in walls:
		var s := BoxShape3D.new()
		s.size = w[0]
		_collider(s, pos + (w[1] as Vector3).rotated(Vector3.UP, yaw), yaw, Game.L_NAV)


func _camp() -> void:
	var metal := mat(Color(0.16, 0.17, 0.16), 0.5, 0.5)
	# tenda de comando, com a porta para o sul
	var lamp := _lamp(Vector3(-3, 2.2, -54.5), 7.0)
	_shelter("tenda", Vector3(-3, 0, -54.5), 0.0, [
		[Vector3(6.8, 2, 0.3), Vector3(0, 1, -3.3)], [Vector3(0.3, 2, 6.8), Vector3(-3.35, 1, 0)], [Vector3(0.3, 2, 6.8), Vector3(3.35, 1, 0)],
		[Vector3(2.6, 2, 0.3), Vector3(-2.1, 1, 3.3)], [Vector3(2.6, 2, 0.3), Vector3(2.1, 1, 3.3)]], {"extras": [lamp]})
	var radio := _prop("mesa_radio", Vector3(-3, 0, -56))
	var table := BoxShape3D.new()
	table.size = Vector3(1.5, 1.2, 0.95)
	breaks.add("mesa", _collider(table, Vector3(-3, 0.6, -56.3)), Vector3(-3, 0, -56), 0.7, {"node": radio, "model": "mesa_radio"})
	Game.interactables.append({
		"pos": DATA_POS, "radius": 2.2, "time": 3.0, "only": "", "label": "Copiar dados inimigos",
		"action": Game.take_data,
	})
	# antena de rádio
	var mast := BoxShape3D.new()
	mast.size = Vector3(0.5, 9, 0.5)
	var parts := [_mesh(_box_mesh(mast.size), metal, Vector3(3.5, 4.5, -58))]
	for i in 3:
		parts.append(_mesh(_box_mesh(Vector3(2.4 - i * 0.6, 0.06, 0.06)), metal, Vector3(3.5, 6.5 + i, -58)))
	var mast_cover := Vector3(3.5, 0.25, -58)
	Game.covers.append(mast_cover)
	breaks.add("mastro", _collider(mast, Vector3(3.5, 4.5, -58)), Vector3(3.5, 0, -58), 0.25, {"nodes": parts, "cover": mast_cover})
	# barracas
	for t: Array in [[-14, -50, 0.5], [-15, -40, 1.2], [13, -54, -0.6], [15, -44, -1.4]]:
		_shelter("barraca", Vector3(t[0], 0, t[1]), t[2], [[Vector3(4.1, 2, 4.7), Vector3(0, 1, 0)]], {"cover": Vector3(t[0], 2.6, t[1])})
		Game.covers.append(Vector3(t[0], 2.6, t[1]))
	# caixas e sacos de areia
	for c: Array in [[6, -40, 0.2], [7.2, -41, 0.5], [-8, -43, 0.9], [9, -50, 0.1], [-10, -34, 0.3], [4, -34, 0.7], [-5, -48, 0.4]]:
		_block("caixa", Vector3(1.08, 1.1, 1.08), Vector3(c[0], 0, c[1]), c[2])
	_block("caixa", Vector3(1.08, 1.1, 1.08), Vector3(6.4, 1.08, -40.4), 0.8, false)
	for b: Array in [[-6, -27, 0.1], [6, -27, -0.1], [-19, -34, 0.9], [19, -36, -0.9], [18, -54, 0.5], [BRIDGE_X - 4.4, -1, 0.0], [BRIDGE_X + 4.4, -1, 0.0]]:
		_block("sacos", Vector3(3.9, 1.0, 0.8), Vector3(b[0], 0, b[1]), b[2])
	# fogueira
	var pit_prop := _prop("fogueira", Vector3(0, 0, -42))
	var pit := CylinderShape3D.new()
	pit.radius = 0.8
	pit.height = 0.8
	var pit_body := _collider(pit, Vector3(0, 0.4, -42))
	breaks.add("fogueira", pit_body, Vector3(0, 0, -42), 0.8, {"node": pit_prop, "model": "fogueira", "extras": [_campfire(Vector3(0, 0.1, -42))]})
	# munição
	for a: Vector3 in [Vector3(9.5, 0, -47), Vector3(-10.5, 0, -46), Vector3(3.5, 0, 88)]:
		var offer := {
			"pos": a, "radius": 1.8, "time": 0.8, "only": "", "label": "Pegar munição",
			"action": _resupply,
		}
		Game.interactables.append(offer)
		var ammo_box := BoxShape3D.new()
		ammo_box.size = Vector3(0.74, 0.55, 0.66)
		var ammo_body := _collider(ammo_box, a + Vector3.UP * 0.275, a.x * 0.4, Game.L_PROP) # só os tiros a enxergam
		breaks.add("municao", ammo_body, a, 0.4, {"node": _prop("caixa_municao", a, a.x * 0.4), "model": "caixa_municao",
			"on_break": func() -> void: # ainda dá para salvar um pouco da munição
				Game.interactables.erase(offer)
				drop_ammo(a)})


var _fire_light: OmniLight3D


## Chamas, brasas, fumaça e a luz que treme; some tudo junto se a fogueira for destruída.
func _campfire(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	for f: Array in [[Vector3(0, 0, 0), 1.25, 1.75, 0.0], [Vector3(0.22, 0, 0.12), 0.8, 1.15, 0.37], [Vector3(-0.2, 0, -0.14), 0.85, 1.3, 0.71]]:
		var q := QuadMesh.new()
		q.size = Vector2(f[1], f[2])
		q.center_offset = Vector3(0, f[2] * 0.5, 0)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/fire.gdshader")
		m.set_shader_parameter("noise_tex", noise_tex)
		m.set_shader_parameter("offset", f[3])
		_mesh(q, m, f[0], Vector3.ZERO, root).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_rising(18, 1.7, 0.028, Color(1.0, 0.55, 0.15), 1.3, 0.0))
	root.add_child(_rising(6, 3.0, 0.65, Color(0.32, 0.31, 0.28, 0.24), 0.9, 0.8))
	_fire_light = _lamp(Vector3(0, 1.1, 0), 11.0)
	_fire_light.reparent(root, false)
	return root


## Partículas que sobem: brasa (pequena e acesa) ou fumaça (`soft`, grande e macia).
func _rising(n: int, life: float, size: float, c: Color, speed: float, soft: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	p.position.y = 0.4 + soft
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0.25, 0.35, 0.1)
	p.initial_velocity_min = speed * 0.6
	p.initial_velocity_max = speed * 1.3
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m: StandardMaterial3D = Fx._dust(Color.WHITE)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	if soft == 0.0:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	p.mesh = q
	p.color = c
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	p.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.45 if soft > 0.0 else 1.0))
	grow.add_point(Vector2(1, 1.0 if soft > 0.0 else 0.3))
	p.scale_amount_curve = grow
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = 60.0
	return p


## Alguns blocos por quadro: perto a malha cheia, longe a simples.
func _swap_lods() -> void:
	if Game.camera == null:
		return
	var eye := Game.camera.eye()
	for i in mini(6, _lods.size()):
		_lod_i = (_lod_i + 1) % _lods.size()
		var l: Array = _lods[_lod_i]
		var d := maxf(absf(eye.x - l[3].x), absf(eye.z - l[3].z)) - 15.0
		var near: bool = d < (LOD_AT + 3.0 if l[0].mesh == l[1] else LOD_AT - 3.0)
		var want: Mesh = l[1] if near else l[2]
		if l[0].mesh != want:
			l[0].mesh = want


func _process(_delta: float) -> void:
	_swap_lods()
	if _fire_light and is_instance_valid(_fire_light):
		var t := Time.get_ticks_msec() * 0.001
		_fire_light.light_energy = 2.3 + 0.45 * sin(t * 11.0) * sin(t * 7.3) + 0.3 * sin(t * 23.0)


func _resupply() -> void:
	for o in Game.squad:
		o.refill()
	Sfx.play("click")
	Game.say("Munição reposta para toda a equipe.", 2.5)


func _lamp(pos: Vector3, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.68, 0.33)
	l.light_energy = 2.2
	l.omni_range = r
	add_child(l)
	return l


# --- vegetação ------------------------------------------------------------------

func _leaf_mat(tint: Color, glow: Color, sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/leaf.gdshader")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("sway", sway)
	return m


## Folhagem com foto de art/mata/. `tone` clareia ou escurece a foto; `tint` é a cor das folhas soltas.
func _photo_leaf(photo: String, tone: Color, tint: Color, sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("skin", load("res://art/mata/%s.png" % photo))
	m.set_shader_parameter("tone", Vector3(tone.r, tone.g, tone.b))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("sway", sway)
	return m


## Cartão com a foto de um galho: sai de `root` na direção `along` e verga na ponta.
## A luz vem de `n`, a direção da copa naquele ponto, e não da face plana do cartão.
func _card(st: SurfaceTool, root: Vector3, along: Vector3, side: Vector3, n: Vector3, droop: float, sway := Vector2(0.4, 0.8)) -> void:
	var mid := root + along * 0.55
	var tip := root + along + Vector3.DOWN * droop
	var rows := [[root, 1.0, sway.x], [mid, 0.45, (sway.x + sway.y) * 0.5], [tip, 0.0, sway.y]]
	st.set_normal(n)
	for i in 2:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for v: Array in [[a, -1.0], [b, -1.0], [a, 1.0], [a, 1.0], [b, -1.0], [b, 1.0]]:
			st.set_uv(Vector2(0.5, v[0][2]))
			st.set_uv2(Vector2(0.5 + 0.5 * v[1], v[0][1]))
			st.add_vertex(v[0][0] + side * v[1])


## Folha arqueada com foto: sai da base, sobe e cai na ponta, dobrada em V na nervura.
func _frond(st: SurfaceTool, yaw: float, length: float, width: float, rise: float, droop: float, segs: int, shade: float) -> void:
	var out := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-out.z, 0, out.x) * width * 0.5
	var fold := Vector3.DOWN * width * 0.14
	var n := (Vector3.UP + out * 0.45).normalized()
	for i in segs:
		var row := []
		for t: float in [float(i) / segs, float(i + 1) / segs]:
			row.append([out * length * t * (1.0 - 0.15 * t) + Vector3.UP * (rise * t - droop * t * t), t])
		var s := shade * lerpf(0.45, 1.0, (i + 0.5) / segs) # o miolo da touceira fica na sombra
		st.set_color(Color(s, s, s))
		st.set_normal(n)
		for sx: float in [-1.0, 1.0]:
			for v: Array in [[0, 0.0], [1, 0.0], [0, sx], [0, sx], [1, 0.0], [1, sx]]:
				var r: Array = row[v[0]]
				st.set_uv(Vector2(0.5, r[1]))
				st.set_uv2(Vector2(0.5 + 0.5 * v[1], 1.0 - r[1]))
				st.add_vertex(r[0] + side * v[1] + (fold if v[1] != 0.0 else Vector3.ZERO))


func _plant(count: int, length: float, width: float, rise: float, droop: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var k := rng.randf_range(0.75, 1.15)
		_frond(st, TAU * i / count + rng.randf_range(-0.25, 0.25), length * k, width, rise * rng.randf_range(0.7, 1.3), droop * k, segs, rng.randf_range(0.7, 1.2))
	return st.commit()


## Copa de galhos fotografados: cartões que saem de cada tufo para fora.
func _canopy(cards: int, vines := false, big := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	var clumps: Array[Vector3] = [Vector3(0, 1.1, 0), Vector3(0.3, 0.1, -0.2)]
	for i in 5:
		clumps.append(Vector3(cos(i * 1.26) * 1.6, rng.randf_range(-1.2, 0.7), sin(i * 1.26) * 1.6))
	for i in cards:
		var c: Vector3 = clumps[i % clumps.size()]
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), rng.randf_range(-0.5, 1.3), sin(a)).normalized()
		var along := d * rng.randf_range(1.5, 2.2) * big
		var side := along.cross(Vector3(rng.randf_range(-1.2, 1.2), 1, rng.randf_range(-1.2, 1.2))).normalized() * along.length() * 0.62
		var n := (c * 0.35 + d + Vector3.UP * 0.6).normalized()
		var s := rng.randf_range(0.75, 1.1) * (0.72 + 0.30 * d.y + 0.10 * c.y)
		st.set_color(Color(s, s, s))
		_card(st, c - d * 0.15, along, side, n, rng.randf_range(0.2, 0.7))
	if vines: # cipós pendurados na copa
		for i in 9:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, 2.9)
			var w := Vector3(-sin(a), 0, cos(a)) * 0.016
			var low := p + Vector3(rng.randf_range(-0.3, 0.3), -rng.randf_range(2.5, 6.5), rng.randf_range(-0.3, 0.3))
			st.set_color(Color(0.10, 0.08, 0.045, 0.0))
			st.set_normal(Vector3(cos(a), 0.3, sin(a)).normalized())
			for v: Array in [[p - w, 0.3], [low - w, 1.0], [p + w, 0.3], [p + w, 0.3], [low - w, 1.0], [low + w, 1.0]]:
				st.set_uv(Vector2(0.5, v[1]))
				st.add_vertex(v[0])
	return st.commit()


## Copa de palmeira: folhas inteiras arqueadas, em duas rodas.
func _palm_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 17:
		var high := i % 2 == 0
		_frond(st, TAU * i / 17.0 + rng.randf_range(-0.2, 0.2), rng.randf_range(2.9, 3.7), 1.5,
			rng.randf_range(2.0, 3.0) if high else rng.randf_range(0.5, 1.4), rng.randf_range(2.4, 3.4), 5, rng.randf_range(0.85, 1.15))
	return st.commit()


## Copa de embaúba: galhos em candelabro, cada um com um guarda-sol de folhas recortadas.
func _umbrella_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	for i in 8:
		var yaw := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw)) * (rng.randf_range(1.2, 2.3) if i < 7 else 0.0)
		var tip := out + Vector3.UP * rng.randf_range(0.7, 2.0)
		st.set_color(Color(0.20, 0.18, 0.13, 0.0))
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
		for k in 7: # cada folha é um guarda-sol raso, inclinado para fora
			var a := TAU * k / 6.0 + rng.randf_range(-0.2, 0.2)
			var d := Vector3(cos(a), 0, sin(a)) * (1.0 if k < 6 else 0.0)
			var up := (Vector3.UP + d * rng.randf_range(0.35, 0.8)).normalized()
			var x := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			var z := x.cross(up)
			var r := rng.randf_range(0.48, 0.70)
			var mid := tip + d * 0.62 + Vector3.UP * rng.randf_range(0.0, 0.25)
			var s := rng.randf_range(0.8, 1.15)
			st.set_color(Color(s, s, s))
			st.set_normal((Vector3.UP + d * 0.5).normalized())
			for q in 4:
				for v: Array in [[0.0, 0.0], [cos(TAU * (q + 0.5) / 4.0), sin(TAU * (q + 0.5) / 4.0)], [cos(TAU * (q + 1.5) / 4.0), sin(TAU * (q + 1.5) / 4.0)]]:
					var e := Vector2(v[0], v[1]) * sqrt(2.0)
					st.set_uv(Vector2(0.5, 0.7))
					st.set_uv2(Vector2(0.5, 0.5) + e * 0.5)
					st.add_vertex(mid + (x * e.x + z * e.y) * r - up * 0.22 * r * e.length())
	return st.commit()


## Touceira de bambu: colmos que se abrem para fora, com tufos de folhas finas no alto.
func _bamboo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	for i in 13:
		var yaw := TAU * i / 13.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var root := out * rng.randf_range(0.05, 0.5)
		var h := rng.randf_range(5.0, 8.0)
		var bend := rng.randf_range(0.6, 2.2)
		var at := func(t: float) -> Vector3: return root + out * bend * t * t + Vector3.UP * h * (t - 0.12 * t * t * t)
		var shade := rng.randf_range(0.8, 1.2)
		st.set_color(Color(0.21 * shade, 0.25 * shade, 0.07 * shade, 0.0))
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
		for k in 7: # ramos de folhas
			var t := rng.randf_range(0.35, 1.0)
			var p: Vector3 = at.call(t)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), rng.randf_range(-0.2, 0.5), sin(a)).normalized()
			var l := rng.randf_range(0.9, 1.4)
			var s := rng.randf_range(0.8, 1.15)
			st.set_color(Color(s, s, s))
			_card(st, p, d * l, d.cross(Vector3.UP).normalized().rotated(d, rng.randf_range(-0.9, 0.9)) * l * 0.5,
				(d + Vector3.UP).normalized(), 0.35, Vector2(t * t, t * t))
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
## Devolve onde ficou cada uma, [MultiMesh, índice], para poder tirá-la depois.
## Com `lite`, os blocos distantes trocam para essa malha mais simples.
func _scatter(mesh: Mesh, material: Material, xforms: Array[Transform3D], far: float, shadows: bool, lite: Mesh = null) -> Array:
	var chunks := {}
	var refs := []
	refs.resize(xforms.size())
	for n in xforms.size():
		var x := xforms[n]
		var key := Vector2i(floori(x.origin.x / 30.0), floori(x.origin.z / 30.0))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(n)
	for key: Vector2i in chunks:
		var list: Array = chunks[key]
		var origin := Vector3(key.x * 30.0 + 15.0, 0, key.y * 30.0 + 15.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var t := xforms[list[i]]
			t.origin -= origin
			mm.set_instance_transform(i, t)
			refs[list[i]] = [mm, i]
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = material
		n.position = origin
		n.visibility_range_end = far
		if lite:
			_lods.append([mm, mesh, lite, origin])
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	return refs


func _yaw_xf(pos: Vector3, scale3: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(scale3), pos)


## Espécies da mata. `share` é a porcentagem; `profile` é [altura, raio] ao longo do tronco,
## de 0 a 1; `flute` são os gomos da raiz: [quantos, força].
const TREES := {
	"comum": {"share": 26.0, "r": [0.22, 0.42], "h": [8.5, 13.5], "crown": [0.8, 1.35], "leaf": Color(0.13, 0.22, 0.06), "photo": "ramo_a", "tone": Color(1.35, 1.35, 1.20), "skin": "casca_escura", "bark": Color(1.0, 0.95, 0.88), "sway": 0.16,
		"profile": [[0.0, 1.9], [0.04, 1.3], [0.12, 1.0], [0.55, 0.78], [1.0, 0.5]], "sides": 9, "flute": [4, 0.3]},
	"clara": {"share": 22.0, "r": [0.2, 0.34], "h": [7.5, 11.5], "crown": [0.7, 1.15], "leaf": Color(0.20, 0.27, 0.06), "photo": "ramo_b", "tone": Color(0.42, 0.62, 0.55), "skin": "casca_clara", "bark": Color(0.40, 0.37, 0.31), "sway": 0.16,
		"profile": [[0.0, 1.5], [0.05, 1.1], [0.5, 0.85], [1.0, 0.5]], "sides": 8, "flute": [3, 0.15]},
	"palmeira": {"share": 20.0, "r": [0.13, 0.19], "h": [6.5, 13.0], "crown": [0.85, 1.2], "leaf": Color(0.15, 0.26, 0.08), "photo": "palma", "tone": Color(0.68, 0.80, 0.70), "skin": "casca_palmeira", "bark": Color(0.90, 0.88, 0.82), "sway": 0.2,
		"profile": [[0.0, 1.8], [0.03, 1.2], [0.5, 0.95], [0.9, 0.85], [0.93, 1.1], [1.0, 0.7]], "sides": 7, "flute": [5, 0.1]},
	"embauba": {"share": 15.0, "r": [0.12, 0.2], "h": [7.0, 11.0], "crown": [0.9, 1.25], "leaf": Color(0.21, 0.30, 0.13), "photo": "embauba", "tone": Color(0.60, 0.70, 0.70), "skin": "casca_clara", "bark": Color(0.60, 0.57, 0.50), "sway": 0.12,
		"profile": [[0.0, 1.5], [0.05, 1.0], [0.6, 0.85], [1.0, 0.65]], "sides": 7, "flute": [4, 0.1]},
	"gigante": {"share": 7.0, "r": [0.6, 0.85], "h": [15.0, 19.0], "crown": [1.7, 2.1], "leaf": Color(0.10, 0.19, 0.07), "photo": "ramo_a", "tone": Color(1.10, 1.20, 1.10), "skin": "casca_escura", "bark": Color(0.90, 0.88, 0.84), "sway": 0.1,
		"profile": [[0.0, 2.3], [0.03, 1.7], [0.08, 1.25], [0.16, 0.95], [0.6, 0.75], [1.0, 0.5]], "sides": 20, "flute": [5, 0.42]},
	"bambu": {"share": 10.0, "r": [1.0, 1.0], "h": [1.0, 1.0], "crown": [0.85, 1.25], "leaf": Color(0.30, 0.35, 0.10), "photo": "bambu", "tone": Color(1.0, 1.0, 0.90), "sway": 0.3},
}


func _trees() -> void:
	var trunks := {}
	var crowns := {}
	var solid := [] # [espécie, número, corpo, cobertura] das que ficam na área de jogo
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
			var spot := Vector3(p.x, wide, p.y)
			solid.append([kind, trunks[kind].size() - 1, _collider(shape, Vector3(p.x, 3.0, p.y)), spot])
			Game.covers.append(spot)
	var first := get_child_count()
	for kind: String in TREES:
		var t: Dictionary = TREES[kind]
		var crown: ArrayMesh
		var lite: ArrayMesh
		match kind:
			"palmeira": crown = _palm_crown()
			"embauba": crown = _umbrella_crown()
			"bambu": crown = _bamboo()
			"gigante":
				crown = _canopy(70, true)
				lite = _canopy(26, false, 1.45)
			_:
				crown = _canopy(48)
				lite = _canopy(18, false, 1.45)
		var species := {"crown": crown}
		var trunk_refs := []
		if kind != "bambu":
			var bark := ShaderMaterial.new()
			bark.shader = load("res://shaders/bark.gdshader")
			bark.set_shader_parameter("skin", load("res://art/mata/%s.png" % t.skin))
			bark.set_shader_parameter("bump", load("res://art/mata/%s_n.png" % t.skin))
			bark.set_shader_parameter("noise_tex", noise_tex)
			bark.set_shader_parameter("tone", Vector3(t.bark.r, t.bark.g, t.bark.b))
			bark.set_shader_parameter("moss", 0.25 if t.skin == "casca_palmeira" else 0.6)
			species.merge({"profile": t.profile, "sides": t.sides, "flute": t.flute, "bark": bark})
			trunk_refs = _scatter(_trunk(t.profile, t.sides, t.flute), bark, trunks[kind], 130.0, true)
		species.leaf = _photo_leaf(t.photo, t.tone, t.leaf, t.sway)
		breaks.species[kind] = species
		var crown_refs := _scatter(crown, species.leaf, crowns[kind], 130.0, true, lite)
		for s: Array in solid:
			if s[0] == kind:
				breaks.add_tree(kind, s[2], trunks[kind][s[1]], crowns[kind][s[1]], trunk_refs[s[1]] if trunk_refs else [], crown_refs[s[1]], s[3])
	tree_nodes = get_children().slice(first)


## Pedras, troncos caídos e samambaias grandes à beira das trilhas.
## Sorteio próprio, para não mudar o lugar das árvores.
func _landmarks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var taken: Array[Vector3] = Game.covers.duplicate()
	var leaves := _leaf_mat(Color(0.72, 0.76, 0.72), Color(0.45, 0.5, 0.2), 0.05) # a cor vem dos vértices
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
					breaks.add_plant(null, 0, p, 1.1 * size, 0.9 * size, {}, _last_prop)


func _undergrowth() -> void:
	var fern := _plant(9, 0.95, 0.36, 0.80, 0.75, 3)
	var fern_lite := _plant(6, 0.95, 0.46, 0.80, 0.75, 1)
	var broad_lite := _plant(5, 1.5, 0.46, 1.7, 1.25, 2)
	var broad := _plant(7, 1.5, 0.36, 1.7, 1.25, 4)
	var sets := [
		[fern, 2300, 1.7, "samambaia", 60.0, 0.6, 1.3],
		[broad, 750, 2.4, "folha_larga", 80.0, 0.7, 1.35],
	]
	for s: Array in sets:
		var list: Array[Transform3D] = []
		for i: int in s[1]:
			var x := rng.randf_range(-78, 78)
			var z := rng.randf_range(-118, 118)
			if _is_clear(x, z, s[2], -1.0):
				var k := rng.randf_range(s[5], s[6])
				list.append(_yaw_xf(Vector3(x, 0, z), Vector3(k, k, k)))
		var refs := _scatter(s[0], _photo_leaf(s[3], Color(0.46, 0.58, 0.54), Color(0.13, 0.25, 0.07), 0.08), list, s[4], false, fern_lite if s[0] == fern else broad_lite)
		for i in list.size():
			var k := list[i].basis.y.length()
			breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, k * (0.65 if s[0] == fern else 1.3), k * (0.45 if s[0] == fern else 0.7))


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
	_scatter(_plant(8, 1.5, 0.45, 1.9, 1.1, 4), _photo_leaf("folha_larga", Color(0.36, 0.46, 0.48), Color(0.10, 0.19, 0.06), 0.05), list, 140.0, false)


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
	var owner_of := []
	for p in spots:
		var r := rng.randf_range(2.0, 2.9)
		Game.bushes.append(Vector3(p.x, r, p.y))
		var bush := {"spot": Vector3(p.x, r, p.y), "left": int(r * 9.0), "total": int(r * 9.0)}
		for i in int(r * 9.0):
			owner_of.append(bush)
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var k := rng.randf_range(0.8, 1.15)
			list.append(_yaw_xf(Vector3(p.x + cos(a) * d, 0, p.y + sin(a) * d), Vector3(k, k, k)))
	var refs := _scatter(tall, _photo_leaf("folha_larga", Color(0.34, 0.42, 0.40), Color(0.30, 0.36, 0.09), 0.1), list, 90.0, false, _plant(7, 0.8, 0.36, 1.75, 0.75, 2))
	for i in list.size():
		breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, 1.6 * list[i].basis.y.length(), 0.4, owner_of[i])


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
	if _looks.is_empty(): # ninguém se repete até acabarem todas
		_looks = Rig.FOES.duplicate()
		_looks.shuffle()
	e.look = _looks.pop_back()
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
