class_name World
extends Node3D
## Monta a floresta por código: chão, rio, trilhas, vegetação, acampamento e navegação.
## O jogo segue de sul (z positivo) para norte (z negativo).

const HALF_X := 70.0
const HALF_Z := 110.0
static var START := Vector3(0, 0, 98)
static var CAMP := Vector3(0, 0, -45)
const CAMP_R := 23.0
const THICKET_R := 26.5 ## raio do cinturão de mato alto que esconde o acampamento
static var DATA_POS := Vector3(-3, 0, -54)
static var EXTRACTION := Vector3(48, 0, -92)
const EXTRACTION_R := 9.0
const BANK_S := 15.0
const BANK_N := 5.0
static var BRIDGE_X := 14.0
static var ROPE_X := -48.0
const LOD_AT := 18.0 ## distância em que a mata troca para a malha simples
const MASK_SIZE := Vector2(180, 260)

static var mission := {} ## ficha em missions.gd; vazia na base e no campo de tiro
static var lay := {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0}
static var PATHS := []

## Rastros quase apagados no mato. Não há árvore neles: é por onde a equipe e os inimigos passam.
const TRAILS := [
	[Vector2(0, 108), Vector2(0, 90), Vector2(8, 72), Vector2(-4, 54), Vector2(6, 36), Vector2(14, 20), Vector2(14, 0), Vector2(8, -14), Vector2(0, -26), Vector2(0, -45)],
	[Vector2(-4, 54), Vector2(-26, 42), Vector2(-44, 28), Vector2(-48, 14), Vector2(-48, 4), Vector2(-42, -14), Vector2(-30, -34), Vector2(-18, -45)],
	[Vector2(12, -50), Vector2(28, -62), Vector2(40, -78), Vector2(48, -92)],
]

## Luz e tempo. `tom` é a cor da claridade que entra na mata (shaders/ambiente.gdshaderinc);
## `sight` e `hearing`, o quanto os inimigos enxergam e ouvem.
const CLIMAS := {
	"neblina": {"sun": Vector3(-38, 152, 0), "color": Color(1.0, 0.90, 0.74), "energy": 3.4, "top": Color(0.40, 0.54, 0.66), "horizon": Color(0.88, 0.87, 0.80),
		"ambient": 1.5, "exposure": 1.15, "fog": Color(0.65, 0.67, 0.58), "fog_energy": 0.75, "density": 0.013, "tom": Vector3(1, 1, 1), "shafts": 1.0, "wet": 1.0, "sight": 1.0, "hearing": 1.0},
	"sol": {"sun": Vector3(-64, 118, 0), "color": Color(1.0, 0.96, 0.86), "energy": 4.3, "top": Color(0.22, 0.46, 0.78), "horizon": Color(0.78, 0.86, 0.90),
		"ambient": 1.5, "exposure": 1.08, "fog": Color(0.70, 0.78, 0.76), "fog_energy": 0.8, "density": 0.006, "tom": Vector3(1.10, 1.10, 1.04), "shafts": 0.5, "wet": 0.15, "sight": 1.1, "hearing": 1.0},
	"noite": {"sun": Vector3(-46, 205, 0), "color": Color(0.56, 0.70, 1.0), "energy": 0.95, "top": Color(0.015, 0.025, 0.055), "horizon": Color(0.07, 0.10, 0.15),
		"ambient": 1.1, "exposure": 1.7, "fog": Color(0.09, 0.13, 0.19), "fog_energy": 0.5, "density": 0.010, "tom": Vector3(0.23, 0.30, 0.42), "shafts": 0.0, "wet": 0.8, "sight": 0.62, "hearing": 1.1},
	"chuva": {"sun": Vector3(-58, 160, 0), "color": Color(0.80, 0.86, 0.90), "energy": 0.9, "top": Color(0.30, 0.34, 0.37), "horizon": Color(0.50, 0.54, 0.55),
		"ambient": 1.2, "exposure": 1.15, "fog": Color(0.46, 0.52, 0.52), "fog_energy": 0.7, "density": 0.019, "tom": Vector3(0.66, 0.73, 0.76), "shafts": 0.0, "wet": 2.2, "sight": 0.82, "hearing": 0.6},
	"tempestade": {"sun": Vector3(-46, 205, 0), "color": Color(0.52, 0.64, 0.92), "energy": 0.7, "top": Color(0.012, 0.02, 0.04), "horizon": Color(0.06, 0.08, 0.12),
		"ambient": 1.1, "exposure": 1.75, "fog": Color(0.08, 0.11, 0.16), "fog_energy": 0.5, "density": 0.015, "tom": Vector3(0.24, 0.30, 0.41), "shafts": 0.0, "wet": 2.2, "sight": 0.55, "hearing": 0.6},
	"tarde": {"sun": Vector3(-24, 122, 0), "color": Color(1.0, 0.80, 0.55), "energy": 3.8, "top": Color(0.34, 0.48, 0.66), "horizon": Color(0.95, 0.82, 0.64),
		"ambient": 1.4, "exposure": 1.12, "fog": Color(0.78, 0.70, 0.55), "fog_energy": 0.7, "density": 0.007, "tom": Vector3(1.04, 0.98, 0.88), "shafts": 0.6, "wet": 0.3, "sight": 1.0, "hearing": 1.0},
}


## Prepara o mapa de uma missão; chamar antes de criar o mundo.
static func plan(m: Dictionary) -> void:
	mission = m
	lay = m.get("lay", {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0})
	START = warp(0, 98)
	CAMP = warp(0, -45)
	DATA_POS = warp(-3, -54)
	EXTRACTION = warp(48, -92)
	BRIDGE_X = warp(14, 10).x
	ROPE_X = warp(-48, 10).x
	var f: float = lay.flip
	PARKED = [ # os do esquadrão, na clareira da chegada, e os do inimigo, na saída do acampamento
		[m.get("rides", ["quadri"])[0], START + Vector3(-6.9, 0, -6.0), -0.30 * f], ["moto", START + Vector3(-4.7, 0, -7.6), -0.30 * f],
		["moto_velha", warp(24.0, -55.6), -0.93 * f], ["moto_carga", warp(26.6, -57.6), -0.93 * f]]
	CARGOES = [warp(-27.5, 47.5), warp(-40.5, -8.5), warp(9.5, -60.5)] if "cargas" in Missions.goals(m) else []
	PATHS = []
	for line: Array in TRAILS:
		var out := []
		for p: Vector2 in line:
			var q := warp(p.x, p.y)
			out.append(Vector2(q.x, q.z))
		PATHS.append(out)


## Leva um ponto do traçado original para o da missão: espelha e desloca, sem deformar o
## acampamento nem as pontes, porque o deslocamento só varia no trecho entre eles.
static func warp(x: float, z: float, y := 0.0) -> Vector3:
	var s: float = lay.river
	if z > 22.0:
		s = lerpf(lay.river, lay.start, clampf((z - 22.0) / 40.0, 0.0, 1.0))
	elif z < -3.0:
		s = lerpf(lay.river, lay.camp, clampf((-3.0 - z) / 18.0, 0.0, 1.0))
	return Vector3(clampf(lay.flip * x + s, -64.0, 64.0), y, z)


var start := START ## onde a equipe começa
var clima := "neblina"
var sight := 1.0
var hearing := 1.0
var hostage: Hostage
var _rain: GPUParticles3D
var rng := RandomNumberGenerator.new()
var noise_tex: NoiseTexture2D
var nav: NavigationRegion3D
var river: NavigationRegion3D ## leito, por onde se passa a pé
var rope_link: NavigationLink3D
var rope_deployed := false
var _guns: Array = [] ## monte de armas dos inimigos
var _looks: Array = [] ## monte de aparências dos inimigos
var grass: Grass
var forest: Forest
var fauna: Fauna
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
var _hill := FastNoiseLite.new()
var _stones: Array[Vector3] = [] ## pedras no rio: x, raio, z


func _seed() -> int:
	return mission.get("seed", 0)


## Ruído, navegação e o sistema de quebra, comuns a todas as fases.
func _begin() -> void:
	clima = mission.get("clima", clima)
	Sfx.rain(false)
	sight = CLIMAS[clima].sight * (float(Missions.level().sight) if mission else 1.0)
	hearing = CLIMAS[clima].hearing
	wet = CLIMAS[clima].wet
	rng.seed = 20 + _seed()
	Relief.clear()
	_hill.seed = 7 + _seed()
	_hill.frequency = 0.022
	_hill.fractal_octaves = 3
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
	start = START
	_begin()
	_light()
	_ground()
	_river()
	_camp()
	_trees()
	_landmarks()
	_undergrowth()
	_riverside()
	_backdrop()
	_hiding_spots()
	_sun_shafts()
	_extraction()
	_vehicles()
	_bake_navigation()
	fauna = Fauna.new()
	add_child(fauna)
	fauna.setup(forest)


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
	if Game.flat_dist(p, CAMP) < CAMP_R + extra or Game.flat_dist(p, START) < START_R + extra:
		return false
	for v: Array in PARKED:
		if Game.flat_dist(p, v[1]) < 2.6 + extra:
			return false
	for c: Vector3 in CARGOES:
		if Game.flat_dist(p, c) < 3.2 + extra:
			return false
	if Game.flat_dist(p, EXTRACTION) < EXTRACTION_R + 2.0 + extra:
		return false
	return path_dist(Vector2(x, z)) > path_gap


# --- ambiente -----------------------------------------------------------------

func _light() -> void:
	var sun := DirectionalLight3D.new()
	var c: Dictionary = CLIMAS[clima]
	sun.rotation_degrees = c.sun
	sun.light_color = c.color
	sun.light_energy = c.energy
	RenderingServer.global_shader_parameter_set("mata_tom", c.tom)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL # um mapa só: dois custam 1 ms a mais
	sun.directional_shadow_max_distance = 44.0
	sun.shadow_blur = 1.5
	sun.shadow_normal_bias = 2.5
	add_child(sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = c.top
	sky_mat.sky_horizon_color = c.horizon
	sky_mat.ground_horizon_color = c.horizon
	sky_mat.ground_bottom_color = Color(0.36, 0.33, 0.24) * (c.horizon as Color).get_luminance() * 1.15
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY # a mata não usa: ver shaders/ambiente.gdshaderinc
	env.ambient_light_energy = c.ambient
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = c.exposure
	env.fog_enabled = true
	env.fog_light_color = c.fog
	env.fog_light_energy = c.fog_energy
	env.fog_sun_scatter = 0.25
	env.fog_density = c.density
	env.fog_sky_affect = 0.75
	env.adjustment_enabled = true # o AgX tira cor; isto devolve um pouco
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if clima in ["chuva", "tempestade"]:
		_rainfall()


## Quanto o chão é de terra batida em um ponto: 0 mata, 1 pisado.
func _mask_at(p: Vector2) -> float:
	# rastro estreito, que some e volta
	var v := 0.62 * (1.0 - smoothstep(0.3, 1.4, path_dist(p))) * smoothstep(-0.30, 0.12, _hill.get_noise_2d(p.x * 5.0 + 90.0, p.y * 5.0))
	v = maxf(v, 0.8 * (1.0 - smoothstep(9.0, 19.0, p.distance_to(Vector2(CAMP.x, CAMP.z)))))
	v = maxf(v, 0.7 * (1.0 - smoothstep(4.0, 10.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))))
	v = maxf(v, 0.55 * (1.0 - smoothstep(4.0, 10.0, p.distance_to(Vector2(START.x, START.z)))))
	return maxf(v, 1.0 - smoothstep(-0.9, 1.1, absf(p.y - 10.0) - 5.0 + _hill.get_noise_2d(p.x * 5.0, p.y * 5.0)))


## Altura do terreno. Trilhas, acampamento, clareira e cabeceiras das pontes ficam em zero;
## a mata sobe em volta, ora em rampa, ora em barranco, e o rio corre em um leito cavado.
func _rise(p: Vector2) -> float:
	var off := absf(p.y - 10.0)
	var h := 0.0
	if off > 5.5:
		var d := path_dist(p)
		if d > 2.2:
			var bank := smoothstep(-0.35, 0.35, _hill.get_noise_2d(p.x + 300.0, p.y)) # 0 barranco, 1 rampa
			var k := smoothstep(2.2, lerpf(5.0, 10.0, bank), d) * smoothstep(5.5, 13.0, off)
			k *= smoothstep(CAMP_R - 1.0, CAMP_R + 9.0, p.distance_to(Vector2(CAMP.x, CAMP.z)))
			for v: Array in PARKED: # chão plano debaixo dos veículos e das cargas
				k *= smoothstep(1.6, 4.5, p.distance_to(Vector2(v[1].x, v[1].z)))
			for c: Vector3 in CARGOES:
				k *= smoothstep(2.0, 5.5, p.distance_to(Vector2(c.x, c.z)))
			k *= smoothstep(START_R, START_R + 9.0, p.distance_to(Vector2(START.x, START.z)))
			k *= smoothstep(EXTRACTION_R + 1.0, EXTRACTION_R + 10.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))
			if k > 0.0:
				h = 0.50 + 3.0 * maxf(0.0, _hill.get_noise_2d(p.x, p.y) + 0.10) + 0.30 * _hill.get_noise_2d(p.x * 5.0, p.y * 5.0)
				h += 2.4 * smoothstep(54.0, 84.0, absf(p.x)) + 2.4 * smoothstep(94.0, 124.0, absf(p.y)) # fecha o horizonte
				h *= k
	return h - _bed(p.x, p.y - 10.0)


## Quanto o leito do rio desce, a `dz` metros do meio dele. A beira serpenteia, menos nas pontes.
func _bed(x: float, dz: float) -> float:
	var off := absf(dz)
	var side := signf(dz)
	if off > 6.0:
		return 0.0
	var free := smoothstep(2.4, 5.0, minf(absf(x - BRIDGE_X), absf(x - ROPE_X)))
	var edge := lerpf(-0.3, clampf(3.2 * _hill.get_noise_2d(x * 2.6, 700.0 if side > 0.0 else 900.0) - 0.2, -1.5, 0.65), free)
	return 1.95 * smoothstep(-0.3, 3.5, 5.0 - off + edge) # rampa que se sobe andando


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
	_lay(gm)
	grass = Grass.new()
	add_child(grass)
	grass.setup(mask, noise_tex, MASK_SIZE)
	# limites do mapa
	for sx: float in [-1.0, 1.0]:
		_barrier(Vector3(2, 12, 260), Vector3(sx * (HALF_X - 1), 5, 0))
		_barrier(Vector3(180, 12, 2), Vector3(0, 5, sx * (HALF_Z - 1)))


## Põe o chão no lugar: malha em blocos e uma colisão só.
func _lay(gm: Material) -> void:
	Relief.fill(_rise)
	for x in range(-90, 90, 30):
		for z in range(-130, 130, 20):
			var n := _mesh(Relief.tile(x, x + 30, z, z + 20, _rise), gm, Vector3.ZERO)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # as rampas são suaves: quase não haveria sombra
	_collider(Relief.shape(), Vector3(Relief.X0 + (Relief.NX - 1) * 0.5, 0, Relief.Z0 + (Relief.NZ - 1) * 0.5))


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
	var ripple := FastNoiseLite.new()
	ripple.frequency = 0.022
	ripple.fractal_octaves = 3
	var waves := NoiseTexture2D.new()
	waves.width = 256
	waves.height = 256
	waves.seamless = true
	waves.generate_mipmaps = true
	waves.as_normal_map = true
	waves.bump_strength = 6.0
	waves.noise = ripple
	wm.set_shader_parameter("ondas", waves)
	_river_stones()
	wm.set_shader_parameter("leito", _bed_map())
	var plane := PlaneMesh.new()
	plane.size = Vector2(180, 11.6)
	_mesh(plane, wm, Vector3(0, Relief.WATER, 10)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# o rio se atravessa a pé (ver Soldier.wade); por baixo da ponte, não: falta altura
	for sx: float in [-2.1, 2.1]:
		var pile := BoxShape3D.new()
		pile.size = Vector3(0.4, 4.4, 10.4) # passa do piso: senão a malha sobe do barranco para a ponte pelo lado
		_collider(pile, Vector3(BRIDGE_X + sx, -0.8, 10), 0.0, Game.L_NAV)
	# guias curtas nas cabeceiras: quem chega torto vai para a ponte, em vez de descer o barranco
	for at: Array in [[BRIDGE_X, 2.15], [ROPE_X, 1.3]]:
		for sx: float in [-1.0, 1.0]:
			for z: float in [BANK_S + 0.3, BANK_N - 0.3]:
				var p := Vector3(at[0] + sx * (at[1] + 1.4), 0.5, z)
				_barrier(Vector3(2.8, 7, 0.4), p)
				var guide := BoxShape3D.new()
				guide.size = Vector3(2.8, 7, 0.4)
				_collider(guide, p, 0.0, Game.L_NAV)
	# ponte de madeira
	var wood := mat(Color(0.25, 0.17, 0.10))
	_prop("ponte", Vector3(BRIDGE_X, 0, 10))
	var deck := BoxShape3D.new()
	deck.size = Vector3(3.6, 0.3, 11.6)
	breaks.add("ponte", _collider(deck, Vector3(BRIDGE_X, -0.13, 10)), Vector3(BRIDGE_X, 0, 10), 5.0)
	# a barreira fica 0,2 m além do corrimão: mais justa que isso, quem entra pela quina fica preso
	for sx: float in [-2.1, 2.1]:
		_barrier(Vector3(0.2, 7, 10.4), Vector3(BRIDGE_X + sx, 0.5, 10))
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
		"label": "Lançar ponte de corda", "denied": "Só o Pesado tem corda para a ponte. Pela água também dá para passar.",
		"action": deploy_rope,
	})


## Pedras meio afundadas no rio, longe das pontes.
func _river_stones() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 4 + _seed()
	for i in 22:
		var x := -66.0 + i * 6.1 + dice.randf_range(-2.0, 2.0)
		if minf(absf(x - BRIDGE_X), absf(x - ROPE_X)) < 4.5:
			continue
		var side := -1.0 if dice.randf() < 0.5 else 1.0
		var z := 10.0 + side * dice.randf_range(1.0, 4.1)
		var size := dice.randf_range(0.55, 1.15)
		var pos := Vector3(x, Relief.WATER - 0.48 * size, z)
		_block("pedra", Vector3(1.8, 0.95, 1.65) * size, pos, dice.randf() * TAU, false)
		_last_prop.scale = Vector3.ONE * size
		_stones.append(Vector3(x, 0.85 * size, z))


## Mapa do leito para a água: profundidade e o que agita a superfície, a 4 pontos por metro.
func _bed_map() -> ImageTexture:
	var img := Image.create(720, 56, false, Image.FORMAT_RG8)
	for j in 56:
		var z := 3.0 + (j + 0.5) * 0.25
		for i in 720:
			var x := -90.0 + (i + 0.5) * 0.25
			img.set_pixel(i, j, Color(clampf((_bed(x, z - 10.0) + Relief.WATER) * 0.5, 0.0, 1.0), 0, 0))
	for s in _stones: # a água abraça a pedra e deixa uma esteira rio abaixo
		for j in range(maxi(0, int((s.z - 5.0) * 4)), mini(56, int((s.z - 1.0) * 4))):
			for i in range(maxi(0, int((s.x + 87.0) * 4)), mini(720, int((s.x + 95.0) * 4))):
				var d := Vector2(-90.0 + (i + 0.5) * 0.25 - s.x, 3.0 + (j + 0.5) * 0.25 - s.z)
				var near := 1.0 - smoothstep(s.y * 0.8, s.y * 0.8 + 0.45, d.length())
				if d.x > 0.0:
					near = maxf(near, 0.75 * (1.0 - smoothstep(0.3, 1.0, absf(d.y) / (s.y * 0.9))) * (1.0 - smoothstep(0.0, 3.2, d.x)))
				var c := img.get_pixel(i, j)
				c.g = maxf(c.g, near)
				img.set_pixel(i, j, c)
	return ImageTexture.create_from_image(img)


## Mato que desce até a água, nas duas margens.
func _riverside() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 6 + _seed()
	var fern: Array[Transform3D] = []
	var reed: Array[Transform3D] = []
	for i in 620:
		var x := dice.randf_range(-86, 86)
		var side := -1.0 if i % 2 else 1.0
		var off := dice.randf_range(3.9, 7.4)
		if minf(absf(x - BRIDGE_X), absf(x - ROPE_X)) < 3.2:
			continue
		var p := Relief.on(Vector3(x, 0, 10.0 + side * off), -0.03)
		if p.y < Relief.WATER + 0.05:
			continue
		var k := dice.randf_range(0.45, 0.95)
		var xf := Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(k, k, k)), p)
		if dice.randf() < 0.55:
			fern.append(xf)
		else:
			reed.append(xf)
	_scatter(_plant(9, 0.95, 0.36, 0.80, 0.75, 3), _photo_leaf("samambaia", Color(0.46, 0.58, 0.54), Color(0.13, 0.25, 0.07), 0.08), fern, 60.0, false, _plant(6, 0.95, 0.46, 0.80, 0.75, 1))
	_scatter(_plant(9, 0.9, 0.10, 1.35, 0.55, 3), _leaf_mat(Color(0.17, 0.24, 0.07), Color(0.35, 0.42, 0.12), 0.12), reed, 60.0, false, _plant(7, 0.9, 0.13, 1.35, 0.55, 1))


func deploy_rope() -> void:
	rope_deployed = true
	for n in rope_posts:
		n.queue_free()
	rope_posts.clear()
	_prop("ponte_corda", Vector3(ROPE_X, 0, 10))
	for sx: float in [-0.95, 0.95]:
		_barrier(Vector3(0.2, 7, 10.4), Vector3(ROPE_X + sx * 1.15, 0.5, 10))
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
	if pos.y == 0.0:
		pos = Relief.on(pos)
	var extra := {"node": _prop(id, pos, yaw), "model": id}
	var s := BoxShape3D.new()
	s.size = size
	if cover:
		extra.cover = Vector3(pos.x, maxf(size.x, size.z) * 0.5, pos.z)
		Game.covers.append(extra.cover)
	breaks.add(id, _collider(s, pos + Vector3.UP * size.y * 0.5, yaw), pos, maxf(size.x, size.z) * 0.5, extra)


const BARRACA := [[Vector3(4.85, 2, 5.45), Vector3(0, 1, 0)]] ## cobre também a barra da lona, em que se tropeçava
## O quanto cada barraca ocupa, para a IA dar a volta.
const TENTS := {"barraca": Vector3(4.85, 2, 5.45), "barraca_domo": Vector3(4.5, 2, 5.1), "barraca_pau": Vector3(3.4, 2, 3.7), "barraca_remendada": Vector3(3.2, 2, 3.0),
	"tenda_lona": Vector3(5.3, 2, 6.3), "alojamento": Vector3(6.9, 2, 6.7), "toldo": Vector3(4.6, 2, 3.3)}
## Tamanho dos objetos sólidos; os que não estão aqui são só enfeite.
const GEAR := {
	"suprimentos": Vector3(3.2, 1.6, 0.95), "estante": Vector3(1.35, 1.8, 0.62), "estante_lab": Vector3(1.5, 1.9, 0.6),
	"bau_municao": Vector3(1.45, 0.95, 0.80), "caixa_reforcada": Vector3(1.2, 0.85, 0.98), "caixa_metal": Vector3(0.92, 0.62, 0.94),
	"carga": Vector3(2.0, 1.5, 1.5), "beliche": Vector3(2.05, 1.6, 0.98), "beliche_velho": Vector3(2.05, 1.6, 1.1),
	"cama_ferro": Vector3(2.1, 0.62, 0.88), "cama_rustica": Vector3(0.98, 0.45, 1.9), "cama_velha": Vector3(1.8, 0.45, 0.8), "cama_rede": Vector3(1.0, 0.8, 1.2),
}


func _gear(id: String, at: Vector3, yaw: float) -> void:
	if id == "toldo": # só os quatro mastros barram quem passa
		_prop(id, at, yaw)
		for sx: float in [-2.1, 2.1]:
			for sz: float in [-1.45, 1.45]:
				var pole := CylinderShape3D.new()
				pole.radius = 0.06
				pole.height = 2.4
				_collider(pole, at + Vector3(sx, 1.2, sz).rotated(Vector3.UP, yaw))
		return
	if not GEAR.has(id):
		_prop(id, at, yaw)
		return
	var size: Vector3 = GEAR[id]
	var node := _prop(id, at, yaw)
	var s := BoxShape3D.new()
	s.size = size
	var cover := Vector3(at.x, maxf(size.x, size.z) * 0.5, at.z)
	var extra := {"node": node, "model": id}
	if size.y > 0.75:
		extra.cover = cover
		Game.covers.append(cover)
	breaks.add("material", _collider(s, at + Vector3.UP * size.y * 0.5, yaw), at, maxf(size.x, size.z) * 0.5, extra)


## Barraca ou tenda: a colisão segue a lona, com portas e janelas de verdade.
## `walls` são caixas [tamanho, posição] que só a navegação da IA enxerga.
func _shelter(id: String, pos: Vector3, yaw: float, walls: Array, extra := {}) -> void:
	var n := _prop(id, pos, yaw)
	var mesh: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var half: Vector3 = walls[0][0] * 0.5 + Vector3(0.0, 9, 0.0)
	if extra.has("half"):
		half = extra.half
	elif walls.size() > 1:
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
	var lamp := _lamp(warp(-3, -54.5, 2.2), 7.0)
	_shelter("tenda", warp(-3, -54.5), 0.0, [
		[Vector3(6.8, 2, 0.3), Vector3(0, 1, -3.3)], [Vector3(0.3, 2, 6.8), Vector3(-3.35, 1, 0)], [Vector3(0.3, 2, 6.8), Vector3(3.35, 1, 0)],
		[Vector3(2.6, 2, 0.3), Vector3(-2.1, 1, 3.3)], [Vector3(2.6, 2, 0.3), Vector3(2.1, 1, 3.3)]], {"extras": [lamp]})
	var radio := _prop("mesa_radio", warp(-3, -56))
	var table := BoxShape3D.new()
	table.size = Vector3(1.5, 1.2, 0.95)
	breaks.add("mesa", _collider(table, warp(-3, -56.3, 0.6)), warp(-3, -56), 0.7, {"node": radio, "model": "mesa_radio"})
	_goal()
	# antena de rádio
	var mast := BoxShape3D.new()
	mast.size = Vector3(0.5, 9, 0.5)
	var parts := [_mesh(_box_mesh(mast.size), metal, warp(3.5, -58, 4.5))]
	for i in 3:
		parts.append(_mesh(_box_mesh(Vector3(2.4 - i * 0.6, 0.06, 0.06)), metal, warp(3.5, -58, 6.5 + i)))
	var mast_cover := warp(3.5, -58, 0.25)
	Game.covers.append(mast_cover)
	breaks.add("mastro", _collider(mast, warp(3.5, -58, 4.5)), warp(3.5, -58), 0.25, {"nodes": parts, "cover": mast_cover})
	# barracas
	var kinds: Array = mission.get("tents", ["barraca", "barraca", "barraca", "barraca"])
	var n := 0
	for t: Array in [[-14, -50, 0.5], [-15, -40, 1.2], [13, -54, -0.6], [15, -44, -1.4]]:
		var spot := warp(t[0], t[1], 2.6)
		var kind: String = kinds[n]
		n += 1
		_shelter(kind, Vector3(spot.x, 0, spot.z), t[2] * float(lay.flip), [[TENTS[kind], Vector3(0, 1, 0)]], {"cover": spot})
		Game.covers.append(spot)
	for g: Array in mission.get("gear", []):
		_gear(g[0], warp(g[1], g[2]), g[3] * float(lay.flip))
	# caixas e sacos de areia
	for c: Array in [[6, -40, 0.2], [7.2, -41, 0.5], [-8, -43, 0.9], [9, -50, 0.1], [-10, -34, 0.3], [4, -34, 0.7], [-5, -48, 0.4]]:
		_block("caixa", Vector3(1.08, 1.1, 1.08), warp(c[0], c[1]), c[2] * float(lay.flip))
	_block("caixa", Vector3(1.08, 1.1, 1.08), warp(6.4, -40.4, 1.08), 0.8, false)
	for b: Array in [[-6, -27, 0.1], [6, -27, -0.1], [-19, -34, 0.9], [19, -36, -0.9], [18, -54, 0.5], [9.6, -1, 0.0], [18.4, -1, 0.0]]:
		_block("sacos", Vector3(3.9, 1.0, 0.8), warp(b[0], b[1]), b[2] * float(lay.flip))
	# fogueira
	var hearth := warp(0, -42)
	var pit_prop := _prop("fogueira", hearth)
	var pit := CylinderShape3D.new()
	pit.radius = 0.8
	pit.height = 0.8
	var pit_body := _collider(pit, hearth + Vector3.UP * 0.4)
	breaks.add("fogueira", pit_body, hearth, 0.8, {"node": pit_prop, "model": "fogueira", "extras": [_campfire(hearth + Vector3.UP * 0.1)]})
	# munição
	for a: Vector3 in [warp(9.5, -47), warp(-10.5, -46), warp(3.5, 88)]:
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


## O que a missão pede; com mais de um objetivo, tudo já está no lugar desde o começo.
func _goal() -> void:
	for g: String in Missions.goals(mission):
		match g:
			"dados":
				Game.interactables.append({
					"pos": DATA_POS, "radius": 2.2, "time": 3.0, "only": "", "label": "Copiar dados inimigos",
					"action": Game.take_data,
				})
			"combustivel":
				for d: Array in [[11, -34.5], [-10.5, -55], [9.5, -60.5]]:
					_depot(warp(d[0], d[1]))
			"refem":
				hostage = Hostage.new()
				hostage.position = DATA_POS + Vector3(0, 0.02, -0.2)
				hostage.rotation.y = PI
				add_child(hostage)
				Game.interactables.append({"pos": DATA_POS, "radius": 2.0, "time": 2.5, "only": "", "label": "Cortar as cordas do pesquisador", "action": hostage.release})
			"cargas":
				Game.phase = Game.Phase.DATA # já se sabe onde procurar
				for c: Vector3 in CARGOES:
					_gear("carga", Relief.on(c), c.x)
					_task(c, 2.4, "Prender o rastreador na carga", 2.5)
			"amostras":
				_task(DATA_POS, 2.0, "Pegar o lote de amostras", 2.5)
				for d: Array in [[11, -34.5, 0.5], [-10.5, -55.5, 1.9]]:
					var at := warp(d[0], d[1])
					_gear("estante_lab", at, d[2] * float(lay.flip))
					_task(at, 2.3, "Pegar o lote de amostras", 2.5)
				_prop("caixa_metal", DATA_POS + Vector3(1.4, 0, 0.2), 0.4)


func _task(at: Vector3, radius: float, label: String, secs: float) -> void:
	var t := {"pos": at, "done": false}
	Game.tasks.append(t)
	Game.interactables.append({"pos": at, "radius": radius, "time": secs, "only": "", "label": label, "action": Game.task_done.bind(t)})


## Tambores de combustível: explodem todos juntos, com a carga ou com tiro.
func _depot(pos: Vector3) -> void:
	var depot := {"pos": pos, "burnt": false, "armed": false, "recs": []}
	Game.depots.append(depot)
	for i in 5:
		var at := pos + Vector3(cos(i * 1.257), 0, sin(i * 1.257)) * (0.72 if i else 0.0)
		var s := BoxShape3D.new()
		s.size = Vector3(0.60, 0.90, 0.60)
		var rec := breaks.add("barril", _collider(s, at + Vector3.UP * 0.45), at, 0.3, {"node": _prop("barril", at, i * 1.1), "model": "barril"})
		rec.on_break = func() -> void: _blow.call_deferred(depot)
		depot.recs.append(rec)
	Game.covers.append(Vector3(pos.x, 1.1, pos.z))
	depot.offer = {"pos": pos, "radius": 2.6, "time": 2.0, "only": "", "label": "Armar carga explosiva", "action": func() -> void:
		depot.armed = true
		Game.say("Carga armada: 8 segundos. Afastem-se!", 4.0)
		for t in 8: # apita cada vez mais perto
			get_tree().create_timer(float(t), false).timeout.connect(func() -> void:
				if not depot.burnt:
					Sfx.play_at("click", pos, 2.0 + t))
		get_tree().create_timer(8.0, false).timeout.connect(_blow.bind(depot))}
	Game.interactables.append(depot.offer)


func _blow(depot: Dictionary) -> void:
	if depot.burnt:
		return
	depot.burnt = true
	Game.interactables.erase(depot.offer)
	Game.explode(depot.pos + Vector3.UP * 0.5, 7.0, 130.0)
	for rec: Dictionary in depot.recs:
		if not rec.get("broken", false):
			breaks.hurt(rec, 99999.0, Vector3.UP, rec.pos + Vector3.UP * 0.4)
	_campfire(depot.pos + Vector3.UP * 0.05).scale = Vector3.ONE * 2.2 # o combustível continua queimando
	Game.depot_burnt()


## Chuva em volta da câmera.
func _rainfall() -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(13, 1, 13)
	m.direction = Vector3(0.08, -1, 0.04)
	m.spread = 2.0
	m.initial_velocity_min = 15.0
	m.initial_velocity_max = 19.0
	m.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.009, 0.55)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color = Color(0.72, 0.80, 0.84, 0.20)
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	skin.disable_fog = true
	skin.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA # some perto da câmera
	skin.distance_fade_min_distance = 0.8
	skin.distance_fade_max_distance = 4.0
	q.material = skin
	_rain = GPUParticles3D.new()
	_rain.process_material = m
	_rain.draw_pass_1 = q
	_rain.amount = 1300
	_rain.lifetime = 0.85
	_rain.preprocess = 0.85
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-15, -18, -15), Vector3(30, 22, 30))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain)
	Sfx.rain(true)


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
	if _rain and Game.camera:
		_rain.global_position = Game.camera.eye() + Vector3.UP * 9.0 + Game.camera.look_dir() * 5.0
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


## Raízes que correm pelo chão em volta dos troncos grossos e seguem a rampa.
func _roots(rooted: Dictionary) -> void:
	if Relief.grid.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 7: # medidas em raios de tronco
		var a := TAU * (r + dice.randf_range(-0.3, 0.3)) / 7.0
		var far := dice.randf_range(5.0, 8.5)
		var thick := dice.randf_range(0.34, 0.58)
		var wave := dice.randf() * TAU
		var first := r * 7 * 5
		for i in 7:
			var t := i / 6.0
			var turn := a + 0.32 * sin(t * 4.0 + wave) * t
			var out := Vector3(cos(turn), 0, sin(turn))
			var w := thick * (1.0 - 0.82 * t)
			var c := out * lerpf(1.5, far, t) + Vector3.UP * (w * 0.35 * absf(cos(t * 5.0 + wave)) - 0.24 * t * t * t)
			var side := Vector3(-out.z, 0, out.x)
			for k in 5:
				var u := PI * k / 4.0
				var n := side * cos(u) + Vector3.UP * sin(u)
				st.set_normal(n)
				st.set_color(Color(0.85, 0.85, 0.85))
				st.set_uv(Vector2(k * 0.25, t * far * 0.25))
				st.add_vertex(c + side * cos(u) * w + Vector3.UP * (sin(u) * w * 0.95 - w * 0.25))
		for i in 6:
			for k in 4:
				var v := first + i * 5 + k
				for idx: int in [v, v + 1, v + 5, v + 1, v + 6, v + 5]:
					st.add_index(idx)
	var mesh := st.commit()
	for kind: String in rooted:
		var list: Array[Transform3D] = []
		for t: Array in rooted[kind]:
			var s: float = t[1]
			list.append(Transform3D(Relief.lean(t[0], 1.0) * Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(s, s, s)), t[0] + Vector3.UP * 0.04))
		_scatter(mesh, breaks.species[kind].bark, list, 38.0, false)


## Espécies da mata. `share` é a porcentagem e `h`, a altura. As com `model` vêm de
## models/fontes/arvores/ e tudo nelas é em fração da altura; `r` é o raio do tronco.
## As outras são montadas aqui: `r` e `crown` vão do menor ao maior.
## `profile` é [altura, raio] ao longo do tronco; `flute` são os gomos da raiz: [quantos, força].
const TREES := {
	"realista": {"model": true, "share": 15.0, "h": [9.0, 13.5], "r": 0.0185, "leaf": Color(0.16, 0.22, 0.07), "tone": Color(0.62, 0.72, 0.66),
		"profile": [[0.0, 0.029], [0.022, 0.022], [0.087, 0.0177], [0.283, 0.0155], [0.75, 0.01], [1.0, 0.003]]},
	"canforeira": {"model": true, "share": 13.0, "h": [10.0, 14.0], "r": 0.038, "leaf": Color(0.14, 0.23, 0.07), "tone": Color(0.62, 0.72, 0.68),
		"profile": [[0.0, 0.10], [0.022, 0.075], [0.045, 0.045], [0.18, 0.032], [0.29, 0.032], [0.75, 0.015], [1.0, 0.004]]},
	"frondosa": {"model": true, "share": 12.0, "h": [11.0, 15.0], "r": 0.052, "leaf": Color(0.15, 0.23, 0.08), "tone": Color(0.60, 0.72, 0.66),
		"profile": [[0.0, 0.08], [0.018, 0.069], [0.071, 0.050], [0.23, 0.044], [0.75, 0.02], [1.0, 0.004]]},
	"carvalho": {"model": true, "share": 12.0, "h": [10.0, 13.0], "r": 0.042, "leaf": Color(0.17, 0.23, 0.06), "tone": Color(0.58, 0.68, 0.66),
		"profile": [[0.0, 0.0785], [0.018, 0.0535], [0.071, 0.041], [0.23, 0.030], [0.75, 0.015], [1.0, 0.004]]},
	"sentinela": {"model": true, "share": 9.0, "h": [9.0, 12.5], "r": 0.036, "leaf": Color(0.20, 0.32, 0.06), "tone": Color(0.46, 0.55, 0.62),
		"profile": [[0.0, 0.065], [0.019, 0.052], [0.075, 0.034], [0.245, 0.028], [0.75, 0.014], [1.0, 0.004]]},
	"antigo": {"model": true, "share": 5.0, "h": [12.5, 15.0], "r": 0.085, "leaf": Color(0.14, 0.17, 0.08), "tone": Color(0.66, 0.80, 0.72),
		"profile": [[0.0, 0.153], [0.017, 0.127], [0.034, 0.10], [0.069, 0.08], [0.22, 0.065], [0.75, 0.02], [1.0, 0.004]]},
	"vermelha": {"model": true, "share": 2.0, "h": [9.0, 10.5], "r": 0.044, "leaf": Color(0.45, 0.05, 0.04), "tone": Color(0.50, 0.60, 0.60),
		"profile": [[0.0, 0.10], [0.017, 0.072], [0.067, 0.0415], [0.22, 0.034], [0.75, 0.015], [1.0, 0.004]]},
	"pinheiro": {"model": true, "share": 0.0, "h": [11.0, 15.0], "r": 0.023, "leaf": Color(0.10, 0.16, 0.08), "tone": Color(0.65, 0.75, 0.75),
		"profile": [[0.0, 0.052], [0.017, 0.030], [0.066, 0.0215], [0.215, 0.020], [0.75, 0.01], [1.0, 0.003]]}, # share 0: não nasce em mata tropical
	"palmeira": {"share": 15.0, "r": [0.13, 0.19], "h": [6.5, 13.0], "crown": [0.85, 1.2], "leaf": Color(0.15, 0.26, 0.08), "photo": "palma", "tone": Color(0.68, 0.80, 0.70), "skin": "casca_palmeira", "bark": Color(0.90, 0.88, 0.82), "sway": 0.2,
		"profile": [[0.0, 1.8], [0.03, 1.2], [0.5, 0.95], [0.9, 0.85], [0.93, 1.1], [1.0, 0.7]], "sides": 7, "flute": [5, 0.1]},
	"embauba": {"share": 9.0, "r": [0.12, 0.2], "h": [7.0, 11.0], "crown": [0.9, 1.25], "leaf": Color(0.21, 0.30, 0.13), "photo": "embauba", "tone": Color(0.60, 0.70, 0.70), "skin": "casca_clara", "bark": Color(0.60, 0.57, 0.50), "sway": 0.12,
		"profile": [[0.0, 1.5], [0.05, 1.0], [0.6, 0.85], [1.0, 0.65]], "sides": 7, "flute": [4, 0.1]},
	"bambu": {"share": 8.0, "r": [1.0, 1.0], "h": [1.0, 1.0], "crown": [0.85, 1.25], "leaf": Color(0.30, 0.35, 0.10), "photo": "bambu", "tone": Color(1.0, 1.0, 0.90), "sway": 0.3},
}


## Malhas e materiais de uma árvore convertida por models/fontes/arvores/ (altura 1, pé na origem).
func tree_parts(id: String, tone := Color.WHITE, tint := Color(0.13, 0.22, 0.06), sway := 0.012) -> Dictionary:
	var out := {}
	var scene: Node = (load("res://models/arvore_%s.glb" % id) as PackedScene).instantiate()
	for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		out[String(n.name)] = n.mesh
	scene.free()
	out.leaf = _photo_leaf("ramo_a", tone, tint, sway)
	out.leaf.set_shader_parameter("skin", load("res://art/arvores/%s_copa.png" % id))
	out.leaf.set_shader_parameter("edge", 1.0)
	var bark := ShaderMaterial.new()
	bark.shader = load("res://shaders/bark.gdshader")
	bark.set_shader_parameter("skin", load("res://art/arvores/%s_casca.png" % id))
	bark.set_shader_parameter("bump", load("res://art/arvores/%s_casca_n.png" % id))
	bark.set_shader_parameter("noise_tex", noise_tex)
	bark.set_shader_parameter("moss", 0.35)
	out.bark = bark
	return out


## O que forest.gd e breakables.gd precisam saber de cada espécie que existe no mapa.
## `trunk0` e `crown0` são a árvore no tamanho de referência, o das imagens de longe.
func tree_species(all := false) -> Dictionary:
	var out := {}
	for kind: String in TREES:
		var t: Dictionary = TREES[kind]
		if t.share == 0.0 and not all:
			continue
		var s := {"profile": t.get("profile", []), "sides": t.get("sides", 10), "flute": t.get("flute", [3, 0.05]), "trunk0": Transform3D.IDENTITY, "crown0": Transform3D.IDENTITY}
		if t.has("model"):
			s.merge(tree_parts(kind, t.tone, t.leaf))
			s.crown = s.folhas
			s.crown_leve = s.folhas_leve
			s.cut = load("res://shaders/bark_cut.gdshader")
		else:
			match kind:
				"palmeira": s.crown = _palm_crown()
				"embauba": s.crown = _umbrella_crown()
				"bambu": s.crown = _bamboo()
			s.crown_leve = s.crown
			s.leaf = _photo_leaf(t.photo, t.tone, t.leaf, t.sway)
			var size: float = (t.crown[0] + t.crown[1]) * 0.5
			s.crown0 = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
			if kind != "bambu":
				var r: float = (t.r[0] + t.r[1]) * 0.5
				var h: float = (t.h[0] + t.h[1]) * 0.5
				s.casca = _trunk(t.profile, t.sides, t.flute)
				s.casca_leve = s.casca
				s.trunk0 = Transform3D(Basis.from_scale(Vector3(r, h, r)), Vector3.ZERO)
				s.crown0.origin.y = h - 0.3
				s.bark = ShaderMaterial.new()
				s.bark.shader = load("res://shaders/bark.gdshader")
				s.bark.set_shader_parameter("skin", load("res://art/mata/%s.png" % t.skin))
				s.bark.set_shader_parameter("bump", load("res://art/mata/%s_n.png" % t.skin))
				s.bark.set_shader_parameter("noise_tex", noise_tex)
				s.bark.set_shader_parameter("tone", Vector3(t.bark.r, t.bark.g, t.bark.b))
				s.bark.set_shader_parameter("moss", 0.25 if t.skin == "casca_palmeira" else 0.6)
		out[kind] = s
	return out


## Árvores em volta e na beira do acampamento: vistas de fora, as copas o escondem.
func _camp_trees() -> Array[Vector2]:
	var dice := RandomNumberGenerator.new()
	dice.seed = 12 + _seed()
	var out: Array[Vector2] = []
	for i in 400:
		var a := dice.randf() * TAU
		var p := Vector2(CAMP.x, CAMP.z) + Vector2(cos(a), sin(a)) * dice.randf_range(17.5, 29.0)
		var free := path_dist(p) > 2.4 and out.all(func(q: Vector2) -> bool: return q.distance_to(p) > 5.2)
		for c in Game.covers:
			free = free and Vector2(c.x, c.z).distance_to(p) > c.y + 1.7
		for v: Array in PARKED:
			free = free and Vector2(v[1].x, v[1].z).distance_to(p) > 3.0
		for c: Vector3 in CARGOES:
			free = free and Vector2(c.x, c.z).distance_to(p) > 3.4
		if free:
			out.append(p)
	return out


func _trees() -> void:
	breaks.species = tree_species()
	forest = Forest.new()
	forest.species = breaks.species
	breaks.forest = forest
	add_child(forest)
	var dice := RandomNumberGenerator.new() # sorteio próprio das espécies
	dice.seed = 8 + _seed()
	var placed: Array[Vector2] = []
	placed.assign(_camp_trees())
	var ring := placed.size()
	var tries := 0
	while placed.size() < 450 and tries < 9000:
		tries += 1
		var p := Vector2(rng.randf_range(-HALF_X, HALF_X), rng.randf_range(-HALF_Z, HALF_Z))
		if not _is_clear(p.x, p.y, 2.3):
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
	var mix: Dictionary = mission.get("mix", {})
	var total := 0.0
	for k: String in breaks.species:
		total += TREES[k].share * float(mix.get(k, 1.0))
	var rooted := {} # espécie -> [lugar, raio] das que têm raiz à mostra
	for i in placed.size():
		var p := placed[i]
		var pick := dice.randf() * total
		var kind := ""
		for k: String in breaks.species:
			kind = k
			pick -= TREES[k].share * float(mix.get(k, 1.0))
			if pick < 0.0:
				break
		if kind == "antigo" and i < inside and path_dist(p) < 4.0: # tronco largo demais para a beira do rastro
			kind = "canforeira"
		if i < ring: # copas largas, que se fecham por cima das barracas
			kind = ["frondosa", "canforeira", "carvalho"][i % 3]
		var t: Dictionary = TREES[kind]
		var h: float = dice.randf_range(t.h[0], t.h[1])
		var spin := Basis(Vector3.UP, dice.randf() * TAU)
		var pos := Relief.on(Vector3(p.x, 0, p.y), -0.05)
		var r := 0.55 # o que barra quem passa
		var trunk: Transform3D
		var crown: Transform3D
		if t.has("model"):
			r = h * float(t.r)
			trunk = Transform3D(spin * Basis.from_scale(Vector3(h, h, h)), pos + Vector3.DOWN * h * 0.008)
			crown = trunk
			if kind in ["antigo", "canforeira", "frondosa"] and i < inside:
				if not rooted.has(kind):
					rooted[kind] = []
				rooted[kind].append([pos, r])
		else:
			var wide: float = dice.randf_range(t.r[0], t.r[1])
			var s: float = dice.randf_range(t.crown[0], t.crown[1])
			trunk = Transform3D(spin * Basis.from_scale(Vector3(wide, h, wide)), pos)
			crown = Transform3D(spin * Basis.from_scale(Vector3(s, s, s)), pos + Vector3.UP * (h - 0.3) if kind != "bambu" else pos)
			if kind != "bambu":
				r = wide * 1.05
		var id := forest.plant(kind, trunk, crown)
		if i < inside:
			var shape := CylinderShape3D.new()
			shape.radius = r
			shape.height = 6.0
			var spot := Vector3(p.x, r, p.y)
			breaks.add_tree(kind, _collider(shape, pos + Vector3.UP * 3.05), trunk, crown, id, r, spot)
			Game.covers.append(spot)
	_roots(rooted)
	breaks.warm_up()


## Deita o último bloco posto sobre a rampa em que ele está; `length` é o quanto ele se estende.
func _slant(length: float) -> void:
	var rec: Dictionary = breaks.recs[-1]
	var at: Vector3 = rec.pos
	var turn := Relief.lean(at, length * 0.5)
	var body: Node3D = rec.body
	var half := body.position.y - at.y
	# meio-termo entre o centro e as pontas, para não flutuar nem sumir na terra
	var along := _last_prop.basis.x.normalized() * length * 0.45
	at.y = lerpf(at.y, (Relief.at(at.x + along.x, at.z + along.z) + Relief.at(at.x - along.x, at.z - along.z)) * 0.5, 0.5) - 0.04
	rec.pos = at
	_last_prop.transform = Transform3D(turn * _last_prop.basis, at)
	body.transform = Transform3D(turn * body.basis, at + turn * Vector3.UP * half)


## Pedras, troncos caídos e samambaias grandes à beira das trilhas.
## Sorteio próprio, para não mudar o lugar das árvores.
func _landmarks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11 + _seed()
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
			p = Relief.on(p)
			match id:
				"pedra":
					_block(id, Vector3(1.8, 0.95, 1.65) * size, p, yaw)
					_slant(1.8 * size)
					_last_prop.scale = Vector3.ONE * size
				"tronco": # esticado: o modelo é um pedaço curto
					_block(id, Vector3(4.0, 0.9, 1.0), p, yaw)
					_slant(3.4)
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
		[fern, 3300, 0.55, "samambaia", 44.0, 0.6, 1.3],
		[broad, 1300, 1.25, "folha_larga", 60.0, 0.7, 1.35],
	]
	for s: Array in sets:
		var list: Array[Transform3D] = []
		for i: int in s[1]:
			var x := rng.randf_range(-78, 78)
			var z := rng.randf_range(-118, 118)
			if _is_clear(x, z, s[2], -1.0):
				var k := rng.randf_range(s[5], s[6])
				list.append(_yaw_xf(Relief.on(Vector3(x, 0, z), -0.03), Vector3(k, k, k)))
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
		list.append(_yaw_xf(Relief.on(Vector3(x, 0, z), -0.1), Vector3(k, k * 1.25, k)))
	_scatter(_plant(8, 1.5, 0.45, 1.9, 1.1, 4), _photo_leaf("folha_larga", Color(0.36, 0.46, 0.48), Color(0.10, 0.19, 0.06), 0.05), list, 110.0, false, _plant(6, 1.5, 0.55, 1.9, 1.1, 1))


## Moitas altas onde agachar esconde a equipe de verdade.
func _hiding_spots() -> void:
	var tall := _plant(11, 0.8, 0.26, 1.75, 0.75, 4)
	var spots: Array[Vector2] = [
		Vector2(10, 32), Vector2(9, 21), Vector2(20, 21), Vector2(-11, -21), Vector2(10, -22),
		Vector2(-24, -38), Vector2(-22, -52), Vector2(24, -46), Vector2(8, -66), Vector2(-8, -64),
		Vector2(-39, -14), Vector2(3, 50), Vector2(-9, 60), Vector2(13, 78),
	]
	for i in spots.size():
		var at := warp(spots[i].x, spots[i].y)
		spots[i] = Vector2(at.x, at.z)
	var tries := 0
	var ring := spots.size()
	for i in 47: # cinturão em volta do acampamento, mais alto que uma pessoa
		var a := TAU * i / 47.0
		spots.append(Vector2(CAMP.x, CAMP.z) + Vector2(cos(a), sin(a)) * (THICKET_R + rng.randf_range(-1.2, 1.2)))
	while spots.size() < 135 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(-62, 62), rng.randf_range(-102, 92))
		if _is_clear(p.x, p.y, 1.6, 1.0):
			spots.append(p)
	var list: Array[Transform3D] = []
	var owner_of := []
	for n in spots.size():
		var p := spots[n]
		var belt := n >= ring and n < ring + 47
		var r := rng.randf_range(2.0, 2.9)
		Game.bushes.append(Vector3(p.x, r, p.y))
		var bush := {"spot": Vector3(p.x, r, p.y), "left": int(r * 9.0), "total": int(r * 9.0)}
		for i in int(r * 9.0):
			owner_of.append(bush)
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var k := rng.randf_range(0.8, 1.15) * (1.35 if belt else 1.0)
			var at := Vector2(p.x + cos(a) * d, p.y + sin(a) * d)
			if path_dist(at) < 0.6: # passagem
				k *= 0.55
			list.append(_yaw_xf(Relief.on(Vector3(at.x, 0, at.y), -0.03), Vector3(k, k, k)))
	var refs := _scatter(tall, _photo_leaf("folha_larga", Color(0.34, 0.42, 0.40), Color(0.30, 0.36, 0.09), 0.1), list, 75.0, false, _plant(7, 0.8, 0.36, 1.75, 0.75, 1))
	for i in list.size():
		breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, 1.6 * list[i].basis.y.length(), 0.4, owner_of[i])


func _sun_shafts() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shaft.gdshader")
	m.set_shader_parameter("power", CLIMAS[clima].shafts)
	if CLIMAS[clima].shafts <= 0.0:
		return
	for i in 26:
		var line: Array = PATHS[i % 3]
		var k := rng.randi() % (line.size() - 1)
		var p: Vector2 = (line[k] as Vector2).lerp(line[k + 1], rng.randf())
		var n := _mesh(_cyl(0.6, 1.5, 19.0, 20), m, Vector3(p.x + rng.randf_range(-4, 4), 6.0, p.y), Vector3(deg_to_rad(-52), deg_to_rad(CLIMAS[clima].sun.y), 0))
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


# --- helicóptero e veículos ----------------------------------------------------------

const START_R := 11.0 ## clareira em que o helicóptero deixa a equipe
const LANDING := [Vector3(-5.2, 0, -1.8), Vector3(-4.4, 0, 0.6), Vector3(-5.6, 0, 3.0)] ## para onde cada um corre ao descer
const FACING := [1.1, -0.2, 2.4] ## para que lado cada um faz a segurança
static var CARGOES := [] ## cargas de contrabando
static var PARKED := [] ## [modelo, lugar, rumo] de cada veículo da missão

var heli: Heli


## Traz o helicóptero até a clareira de extração, com a porta virada para o rastro.
func call_heli(secs: float) -> void:
	var to := (warp(40, -78) - EXTRACTION).normalized()
	_heli().arrive(Vector3(EXTRACTION.x, Vehicle.height(EXTRACTION), EXTRACTION.z), atan2(to.z, -to.x), Vector3(70.0 * float(lay.flip), 42, 72), secs)


func _heli() -> Heli:
	heli = Heli.new()
	Game.heli = heli
	add_child(heli)
	return heli


const HOVER := 8.0 ## a que altura ele paira para a equipe descer

## Chegada: vista de fora, o helicóptero vem por cima da mata e paira, porque não há onde pousar; a
## equipe desce pelas cordas, afasta-se e faz a segurança, e ele solta as cordas e vai embora.
func insertion() -> void:
	Game.flying = true
	var h := _heli()
	h.arrive(START, 0.0, Vector3(76, 24, -4), 11.0, HOVER) # por cima da mata, com a porta virada para a câmera
	for i in [2, 1, 0]: # o primeiro da equipe fica mais perto da porta
		h.take(Game.squad[i], true)
	h.roll(2)
	while h.mode == Heli.Mode.ARRIVE and not Game.skip:
		await get_tree().physics_frame
		if h.t > 0.50 and h.shot == 2:
			h.roll(0, _vantage())
	if not Game.skip:
		h.roll(3)
		h.drop_ropes()
		await _pause(1.1)
	for o: Array in [[0, 1, 1.3], [1, 0, 1.9], [2, 1, 0.0]]: # quem, por qual corda, e quanto espera o próximo
		if not Game.skip:
			h.rope_down(Game.squad[o[0]], o[1], START + LANDING[o[0]], FACING[o[0]])
			await _pause(o[2])
	while not Game.skip and Game.squad.any(func(o: Operative) -> bool: return o.mount != null):
		await get_tree().physics_frame
	await _pause(0.5)
	if Game.skip:
		h.t = 1.0
		h.mode = Heli.Mode.HOVER
		for i in 3:
			if Game.squad[i].mount or Game.flat_dist(Game.squad[i].global_position, START + LANDING[i]) > 9.0:
				h.put_down(Game.squad[i], START + LANDING[i], FACING[i])
	h.cut_ropes()
	Game.player._march = Vector3.INF
	h.cut()
	Game.camera.yaw = 0.0
	Game.camera.pitch = -0.08
	Game.camera.cam.make_current()
	Game.camera.snap()
	Game.flying = false
	Game.skip = false
	await _pause(1.6)
	if is_instance_valid(h):
		h.depart(Vector3(40.0 * float(lay.flip), 44, 90), 10.0)
	await _pause(1.4)
	for o in Game.squad: # a segurança acaba quando ele vai embora
		o._march = Vector3.INF
		o.hold_pos = Vector3.INF


## De onde filmar a descida: dentro da clareira, do lado da porta, onde as copas menos atrapalham.
func _vantage() -> Vector3:
	var best := START + Vector3(-8.5, 1.8, 2.0)
	var most := -1.0
	for i in 25:
		var a := deg_to_rad(-70.0 + i * 6.0) # do nariz à cauda, sempre pelo lado das cordas
		var p := START + Vector3(-cos(a), 0, sin(a)) * 8.8
		var room := 9.0
		for r: Dictionary in breaks.recs:
			if r.kind == "arvore" or r.kind == "bambu":
				room = minf(room, Game.flat_dist(r.pos, p))
		room -= absf(a - 0.35) * 0.8 # empate: um pouco para trás, de onde se veem as duas cordas
		if room > most:
			most = room
			best = p
	return best + Vector3.UP * 1.8


func _pause(secs: float) -> void:
	var left := secs
	while left > 0.0 and not Game.skip:
		await get_tree().physics_frame
		if not get_tree().paused:
			left -= 1.0 / 60.0


## Decolagem com todos a bordo: vista do chão, depois da porta (ou de fora, com `second` 2).
func take_off() -> void:
	_leave(Vector3(-55.0 * float(lay.flip), 36, 70), heli.global_transform * Vector3(-10.5, 1.7, 3.2), Game.extracted)


func _leave(to: Vector3, eye: Vector3, done: Callable, second := 1) -> void:
	var h := heli
	h.depart(to, 9.5)
	h.roll(0, eye)
	await _pause(4.0)
	if not Game.skip:
		h.roll(second)
	await _pause(3.4)
	Game.skip = false
	done.call()


## Poeira na claridade do lugar: ela não recebe luz, e de noite brilharia.
func dust(c: Color) -> Color:
	var tom: Vector3 = CLIMAS[clima].tom
	return Color(c.r * tom.x, c.g * tom.y, c.b * tom.z, c.a)


func _vehicles() -> void:
	for p: Array in PARKED:
		park(p[0], p[1], p[2])
		var s := BoxShape3D.new() # a IA dá a volta em quem está estacionado
		s.size = Vector3(0.9, 1.4, 2.1)
		_collider(s, Relief.on(p[1], 0.7), p[2], Game.L_NAV)


func park(kind: String, at: Vector3, yaw: float) -> Vehicle:
	var v := Vehicle.new()
	v.setup(kind, Vector3(at.x, Vehicle.height(at), at.z), yaw)
	add_child(v)
	Game.vehicles.append(v)
	return v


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
	var flat := Relief.grid.is_empty()
	nm.filter_baking_aabb = AABB(Vector3(-HALF_X + 2, -1.0 if flat else -2.6, -HALF_Z + 2), Vector3(HALF_X * 2 - 4, 3.0 if flat else 9.6, HALF_Z * 2 - 4))
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)
	if not flat:
		_split_river(nm)


## Passa o que fica debaixo d'água para outra região, mais cara: a IA atravessa o rio, mas
## prefere a ponte quando ela está perto. As duas usam os mesmos vértices, então emendam.
func _split_river(whole: NavigationMesh) -> void:
	var dry := whole.duplicate() as NavigationMesh
	var deep := whole.duplicate() as NavigationMesh
	dry.clear_polygons()
	deep.clear_polygons()
	var vs := whole.get_vertices()
	for i in whole.get_polygon_count():
		var poly := whole.get_polygon(i)
		var mid := Vector3.ZERO
		for k in poly:
			mid += vs[k] / poly.size()
		(deep if mid.y < -0.6 and Relief.at(mid.x, mid.z) < Relief.WATER - 0.15 else dry).add_polygon(poly)
	nav.navigation_mesh = dry
	river = NavigationRegion3D.new()
	river.travel_cost = 3.0
	river.navigation_mesh = deep
	add_child(river)


func spawn_enemy(pos: Vector3, route: Array[Vector3], gun := "", look := "") -> Enemy:
	var e := Enemy.new()
	e.gun = gun
	if _looks.is_empty(): # ninguém se repete até acabarem todas
		_looks = Rig.FOES.duplicate()
		_looks.shuffle()
	e.look = look if look else String(_looks.pop_back())
	e.route = route
	e.position = Vector3(pos.x, maxf(pos.y, Relief.at(pos.x, pos.z) + 0.02), pos.z)
	add_child(e)
	Game.enemies.append(e)
	return e


## Munição deixada por um inimigo abatido, com brilho para ser achada no mato.
func drop_ammo(pos: Vector3) -> void:
	var d := Node3D.new()
	d.position = pos + Basis(Vector3.UP, rng.randf() * TAU) * Vector3(0.7, 0, 0)
	d.position.y = Ragdoll.ground(d.position)
	d.basis = Relief.lean(d.position) * Basis(Vector3.UP, rng.randf() * TAU)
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


## Rondas de sempre, na ordem em que entram; as de EXTRA completam o número que a missão e a
## dificuldade pedem. Na missão fácil, saem as de THIN.
const ROUTES := [
	[Vector2(5, 68), Vector2(-4, 52)],
	[Vector2(-20, 45), Vector2(-42, 30), Vector2(-30, 55)],
	[Vector2(6, 38), Vector2(12, 26), Vector2(26, 36)],
	[Vector2(12.5, -3)],
	[Vector2(15.5, -3), Vector2(14, 12)],
	[Vector2(-40, -18), Vector2(-26, -30)],
	[Vector2(-3, -29), Vector2(6, -31), Vector2(-9, -36)],
	[Vector2(2.5, -41)],
	[Vector2(-2, -40)],
	[Vector2(-4.6, -50.2)],
	[Vector2(10, -45), Vector2(16, -36), Vector2(10, -57)],
	[Vector2(-11, -46), Vector2(-18, -38), Vector2(-10, -58)],
	[Vector2(5, -61), Vector2(-7, -61)],
]
const EXTRA := [
	[Vector2(20, -56), Vector2(30, -63)], [Vector2(-28, 43), Vector2(-14, 50)], [Vector2(-16, -29), Vector2(-5, -25)], [Vector2(4, 46), Vector2(-3, 55)],
	[Vector2(38, -75), Vector2(45, -88)], [Vector2(17, -30), Vector2(8, -25)], [Vector2(-20, -52), Vector2(-16, -59)], [Vector2(-45, -4), Vector2(-41, -17)],
	[Vector2(3, -51), Vector2(7, -56)], [Vector2(-46, 24), Vector2(-38, 33)], [Vector2(15, -62), Vector2(7, -66)], [Vector2(9, 32), Vector2(14, 21)],
	[Vector2(-6, -44), Vector2(-11, -36)], [Vector2(31, -65), Vector2(41, -79)], [Vector2(14, -8), Vector2(8, -17)], [Vector2(-32, -27), Vector2(-24, -39)],
	[Vector2(0, -37), Vector2(5, -44)], [Vector2(22, -44), Vector2(21, -51)], [Vector2(-9, -63), Vector2(1, -65)], [Vector2(-23, -45), Vector2(-22, -35)],
	[Vector2(2, 60), Vector2(6, 70)],
]
const THIN := [12, 5, 11, 3, 1]


func spawn_garrison() -> void:
	var goals := Missions.goals(mission)
	var want := Missions.foes(mission)
	var picks: Array = range(ROUTES.size())
	var more: Array = mission.get("posts", []) + EXTRA
	if "defesa" in goals: # o posto está vazio: só há gente na mata
		picks = [0, 1, 2, 3, 4, 5]
		more = [EXTRA[1], EXTRA[3], EXTRA[7], EXTRA[9], EXTRA[11], EXTRA[14], EXTRA[20], EXTRA[13]]
	for t: int in THIN:
		if picks.size() > want:
			picks.erase(t)
	# cada partida sorteia quem usa o quê, sem repetir arma longa; parte da guarda
	# do acampamento leva só pistola
	var sidearms := Arsenal.PISTOLS.duplicate()
	sidearms.shuffle()
	for i: int in picks + range(ROUTES.size(), ROUTES.size() + clampi(want - picks.size(), 0, more.size())):
		var list: Array[Vector3] = []
		for p: Vector2 in (ROUTES[i] if i < ROUTES.size() else more[i - ROUTES.size()]):
			list.append(warp(p.x, p.y))
		if "chefe" in goals and i == 9:
			var boss := spawn_enemy(list[0], [list[0], warp(1.0, -47.5), warp(-7.0, -46.0)] as Array[Vector3], "fal", "colono")
			boss.crown()
			Game.boss = boss
			continue
		var elite: String = {6: "escolta", 9: "digital", 10: "digital", 11: "escolta", 16: "digital", 19: "escolta", 21: "digital"}.get(i, "") if mission.get("level", 1) >= 3 else ""
		if elite: # nas missões difíceis, mercenários guardam o acampamento
			_looks.erase(elite)
			var e := spawn_enemy(list[0], list, ["mk18", "m16", "spas12", "m4"][i % 4], elite)
			e.hp = 105.0
			e.max_hp = 105.0
			continue
		spawn_enemy(list[0], list, sidearms.pop_back() if i in [7, 8, 9, 12] else _draw_gun())


func spawn_reinforcements() -> void:
	var far: Array[Vector3] = [warp(-58, -92), warp(-50, -60), warp(56, -40), warp(20, -98)]
	far.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return Game.flat_dist(a, Game.player.global_position) > Game.flat_dist(b, Game.player.global_position))
	for i: int in Missions.level().backup:
		var p := far[i % 2] + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
		p = Game.on_nav(p)
		var e := spawn_enemy(p, [World.CAMP] as Array[Vector3], _draw_gun())
		e.hunter = true
		e.alert(Game.player.global_position)


## Uma onda contra o posto, de dois lados que mudam a cada vez.
func send_wave(count: int, wave: int) -> Array[Enemy]:
	var gates := [warp(-46, -60), warp(50, -44), warp(16, -98), warp(-46, -14), warp(12, -8)]
	var out: Array[Enemy] = []
	for i in count:
		var from: Vector3 = gates[(wave * 2 + i % (2 if wave < 3 else 3)) % gates.size()]
		var p := Game.on_nav(from + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)))
		var e := spawn_enemy(p, [World.CAMP] as Array[Vector3], _draw_gun(), "escolta" if wave == 3 and i % 4 == 0 else "")
		e.hunter = true
		e.alert(Game.player.global_position)
		out.append(e)
	return out


## Repõe a munição do posto entre uma onda e outra.
func restock() -> void:
	for a: Vector3 in [warp(9.5, -47), warp(-10.5, -46)]:
		var known := Game.interactables.any(func(i: Dictionary) -> bool: return i.label == "Pegar munição" and Game.flat_dist(i.pos, a) < 0.5)
		if not known:
			Game.interactables.append({"pos": a, "radius": 1.8, "time": 0.8, "only": "", "label": "Pegar munição", "action": _resupply})
