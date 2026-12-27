class_name Terrain
extends Node3D
## Primeira camada do mundo: traçado, clima, luz, chão, rio e as ferramentas de montagem.
## Quem herda: Flora (árvores e mato) e World (acampamento, objetivos, helicóptero, inimigos).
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
const MASK_SIZE := Vector2(180, 260)

static var mission := {} ## ficha em missions.gd; vazia na base e no campo de tiro
static var lay := {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0}
static var PATHS := []
static var CLIMAS := {} ## luz e tempo: temas/comum/climas.gd, com o que o tema muda
static var TREES := {} ## espécies: temas/comum/arvores.gd, com a parte de cada uma no tema
static var plot := {} ## traçado do mapa: temas/comum/tracados/
static var _variant := "" ## parte dos shaders que o clima desta fase liga: "NEVE", "CHUVA" ou nenhuma
static var _shades := {} ## "variante/nome" -> shader compilado com ela
static var _dry := {} ## material -> [cor, aspereza] de antes da chuva
static var site := {} ## acampamento: temas/comum/acampamentos/

var start := START ## onde a equipe começa
var clima := "neblina"
var sight := 1.0
var hearing := 1.0
var _rain: GPUParticles3D
var _drops: GPUParticles3D ## respingos no chão
var rng := RandomNumberGenerator.new()
var noise_tex: NoiseTexture2D
var nav: NavigationRegion3D
var river: NavigationRegion3D ## leito, por onde se passa a pé
var grass: Grass
var rope_link: NavigationLink3D ## travessia de corda
var rope_deployed := false
var rope_posts: Array[Node] = []
var _mats := {}
var _last_prop: Node3D
var breaks: Breakables
var env: Environment
var _to_sun := Vector3.UP
var wet := 1.0 ## poças na trilha
var _mask_img: Image
var _mask_tex: ImageTexture
var _hill := FastNoiseLite.new()
var _stones: Array[Vector3] = [] ## pedras no rio: x, raio, z

const START_R := 11.0 ## clareira em que o helicóptero deixa a equipe
static var CARGOES := [] ## cargas de contrabando
static var PARKED := [] ## [modelo, lugar, rumo] de cada veículo da missão


## Prepara o mapa de uma missão; chamar antes de criar o mundo.
static func plan(m: Dictionary) -> void:
	mission = m
	lay = m.get("lay", {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0})
	plot = Themes.part("tracados", m.get("tracado", "ribeira"), "TRACADO")
	site = Themes.part("acampamentos", m.get("acampamento", plot.camp_id), "ACAMPAMENTO")
	START = to_map(plot.start)
	CAMP = to_map(plot.camp)
	DATA_POS = in_camp(site.data)
	EXTRACTION = to_map(plot.extraction)
	BRIDGE_X = warp(plot.bridge, 10).x
	ROPE_X = warp(plot.rope, 10).x
	var f: float = lay.flip
	PARKED = [ # os do esquadrão, na clareira da chegada, e os do inimigo, na saída do acampamento
		[m.get("rides", ["quadri"])[0], START + Vector3(-6.9, 0, -6.0), -0.30 * f], ["moto", START + Vector3(-4.7, 0, -7.6), -0.30 * f]]
	for v: Array in plot.parked:
		PARKED.append([v[0], warp(v[1], v[2]), v[3] * f])
	PARKED.append(["jipe_militar", START + Vector3(5.4, 0, -5.4), 0.22]) # leva a equipe inteira
	CARGOES = plot.cargoes.map(to_map) if "cargas" in Missions.goals(m) else []
	PATHS = []
	for line: Array in plot.trails:
		var out := []
		for p: Vector2 in line:
			var q := warp(p.x, p.y)
			out.append(Vector2(q.x, q.z))
		PATHS.append(out)


static func to_map(p: Vector2) -> Vector3:
	return warp(p.x, p.y)


## Um ponto do acampamento, dado em relação ao centro dele; `y` é a altura.
static func in_camp(p: Vector2, y := 0.0) -> Vector3:
	if plot.turn != 0.0:
		p = p.rotated(-float(plot.turn)) # o mesmo sentido do giro em volta de Y
	return warp(plot.camp.x + p.x, plot.camp.y + p.y, y)


## Rumo de algo do acampamento, com o giro e o espelho da fase.
static func turned(yaw: float) -> float:
	return (yaw + float(plot.turn)) * float(lay.flip)


## Leva um ponto do traçado original para o da missão: espelha e desloca, sem deformar o
## acampamento nem as pontes, porque o deslocamento só varia no trecho entre eles.
static func warp(x: float, z: float, y := 0.0) -> Vector3:
	var s: float = lay.river
	if z > 22.0:
		s = lerpf(lay.river, lay.start, clampf((z - 22.0) / 40.0, 0.0, 1.0))
	elif z < -3.0:
		s = lerpf(lay.river, lay.camp, clampf((-3.0 - z) / 18.0, 0.0, 1.0))
	return Vector3(clampf(lay.flip * x + s, -64.0, 64.0), y, z)


func _seed() -> int:
	return mission.get("seed", 0)


## Ruído, navegação e o sistema de quebra, comuns a todas as fases.
func _begin() -> void:
	if Themes.id == "": # quem monta um mundo sem passar por main.gd
		Themes.use(Themes.FIRST)
	clima = mission.get("clima", clima)
	Sfx.rain(false)
	sight = CLIMAS[clima].sight * (float(Missions.level().sight) if mission else 1.0)
	hearing = CLIMAS[clima].hearing
	wet = CLIMAS[clima].wet
	var falls: String = CLIMAS[clima].get("falls", "")
	_variant = "CHUVA" if falls == "chuva" else ("NEVE" if float(CLIMAS[clima].get("snow", 0.0)) > 0.0 else "")
	RenderingServer.global_shader_parameter_set("molhado", 1.0 if falls == "chuva" else 0.0)
	_dry_out()
	rng.seed = 20 + _seed()
	Relief.clear()
	Sfx.ambience(Themes.now.ambience)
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


## Shader de res://shaders/ para o clima desta fase. Com neve ou chuva, é uma variante compilada com
## NEVE ou CHUVA; nos outros climas, o arquivo como está, que não paga nada por elas.
static func shade(name_: String) -> Shader:
	var plain: Shader = load("res://shaders/%s.gdshader" % name_)
	if _variant == "":
		return plain
	var key := _variant + "/" + name_
	if not _shades.has(key):
		var s := Shader.new()
		s.code = plain.code.replace("shader_type spatial;", "shader_type spatial;\n#define " + _variant)
		_shades[key] = s
	return _shades[key]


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
	var dome := ShaderMaterial.new()
	dome.shader = load("res://shaders/ceu.gdshader")
	var to_sun := sun.basis.z
	for v: Array in [["alto", c.top], ["baixo", c.horizon], ["terra", Color(0.36, 0.33, 0.24) * (c.horizon as Color).get_luminance() * 1.15], ["clara", c.cloud], ["escura", c.belly],
			["cobre", c.clouds], ["veu", c.veil], ["estrelas", c.get("stars", 0.0)], ["sol", to_sun], ["sol_cor", _vec(c.color, c.energy)], ["nuvem", _cloud_tex()]]:
		dome.set_shader_parameter(v[0], v[1])
	var sky := Sky.new()
	sky.sky_material = dome
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY # a mata não usa: ver shaders/ambiente.gdshaderinc
	env.ambient_light_energy = c.ambient
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = c.exposure
	_to_sun = to_sun
	_haze(c)
	env.adjustment_enabled = true # o AgX tira cor; isto devolve um pouco e dá o tom de cada clima
	env.adjustment_saturation = c.saturation
	env.adjustment_contrast = c.contrast
	env.adjustment_color_correction = _grade(c.shadows, c.lights)
	env.glow_enabled = true
	env.glow_intensity = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	RenderingServer.global_shader_parameter_set("neve", float(c.get("snow", 0.0)))
	match c.get("falls", ""):
		"chuva": _rainfall()
		"neve": _snowfall()


static func _vec(c: Color, power := 1.0) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b) * power


## A névoa: a da mata vai nos shaders (mata_nevoa); a do Godot fica só para os objetos comuns,
## com a densidade que a da mata tem a pouco mais de um metro do chão, a altura deles.
func _haze(c: Dictionary) -> void:
	var glare := Vector3(_to_sun.x, _to_sun.y * 0.3, _to_sun.z).normalized() # o clarão desce para perto do horizonte
	for v: Array in [["nevoa", Vector3(c.density, c.mist, c.mist_high)], ["nevoa_cor", _vec(c.fog, c.fog_energy)], ["nevoa_sol", _vec(c.color, c.glare)], ["nevoa_rumo", glare]]:
		RenderingServer.global_shader_parameter_set(v[0], v[1])
	env.fog_enabled = true
	env.fog_light_color = c.fog
	env.fog_light_energy = c.fog_energy
	# O clarão do Godot segue o sol de verdade, mais alto: aumenta para dar o mesmo na altura do olhar.
	# Com sol a pino a conta estoura, e o helicóptero visto de baixo ficaria branco.
	var scatter := float(c.glare) / (float(c.energy) * PI * pow(Vector2(_to_sun.x, _to_sun.z).length(), 8.0))
	env.fog_sun_scatter = scatter if scatter < 1.2 else 0.15
	env.fog_density = 0.85 * (c.density + c.mist * exp(-1.6 / c.mist_high))
	env.fog_sky_affect = 0.0 # o céu já vem com ela


static var _clouds: NoiseTexture2D

## Desenho das nuvens, o mesmo em toda fase.
static func _cloud_tex() -> NoiseTexture2D:
	if _clouds == null:
		var n := FastNoiseLite.new()
		n.seed = 11
		n.frequency = 0.0075
		n.fractal_octaves = 5
		n.fractal_gain = 0.52
		n.domain_warp_enabled = true
		n.domain_warp_amplitude = 26.0
		n.domain_warp_frequency = 0.008
		_clouds = NoiseTexture2D.new()
		_clouds.width = 512
		_clouds.height = 512
		_clouds.seamless = true
		_clouds.generate_mipmaps = true
		_clouds.noise = n
	return _clouds


## Cor de filme: uma curva por canal, com um tom nas sombras e outro nas luzes.
func _grade(low: Color, high: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for i in 9:
		var x := i / 8.0
		var k := (1.0 - x) * (1.0 - x)
		g.add_point(x, Color(x * lerpf(1.0, high.r, x) + low.r * k, x * lerpf(1.0, high.g, x) + low.g * k, x * lerpf(1.0, high.b, x) + low.b * k))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


## Distância até o meio da trilha mais próxima, com sinal: negativa de um lado, positiva do outro. Vai só até 2 m.
func _trail_side(p: Vector2) -> float:
	var best := 2.0
	for line: Array in PATHS:
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			var d := q.distance_to(p)
			if d < absf(best):
				best = d if (line[i + 1] - line[i]).cross(p - q) >= 0.0 else -d
	return best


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
				h = 0.50 + 3.0 * float(Themes.now.hills) * maxf(0.0, _hill.get_noise_2d(p.x, p.y) + 0.10) + 0.30 * _hill.get_noise_2d(p.x * 5.0, p.y * 5.0)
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
	var img := Image.create(180, 260, false, Image.FORMAT_RG8)
	for y in 260:
		for x in 180:
			var at := Vector2(x + 0.5 - 90.0, y + 0.5 - 130.0)
			var worn := _mask_at(at)
			img.set_pixel(x, y, Color(worn, 0.5 + 0.25 * (_trail_side(at) if worn > 0.0 and mission else 2.0), 0))
	var gm := ShaderMaterial.new()
	gm.shader = Terrain.shade("ground")
	var mask := ImageTexture.create_from_image(img)
	_mask_img = img
	_mask_tex = mask
	gm.set_shader_parameter("path_mask", mask)
	gm.set_shader_parameter("noise_tex", noise_tex)
	gm.set_shader_parameter("map_size", MASK_SIZE)
	gm.set_shader_parameter("wet", wet)
	var soil: Dictionary = Themes.now.ground
	for id: Array in [["folhico", soil.leaf], ["musgo", soil.moss], ["lama", soil.mud]]:
		gm.set_shader_parameter(id[0], load("res://art/mata/%s.png" % id[1]))
		gm.set_shader_parameter(id[0] + "_n", load("res://art/mata/%s_n.png" % id[1]))
	gm.set_shader_parameter("tom", soil.tone)
	gm.set_shader_parameter("tom_musgo", soil.moss_tone)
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
				_mask_img.set_pixelv(at, Color(maxf(v, _mask_img.get_pixelv(at).r), _mask_img.get_pixelv(at).g, 0))
	_mask_tex.update(_mask_img)


func _river() -> void:
	var wm := ShaderMaterial.new()
	wm.shader = Terrain.shade("water")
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


## Neve fina em volta da câmera, que cai devagar e de lado.
func _snowfall() -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(15, 6, 15)
	m.direction = Vector3(0.45, -1, 0.15)
	m.spread = 14.0
	m.initial_velocity_min = 1.1
	m.initial_velocity_max = 2.0
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.7
	m.turbulence_noise_scale = 5.0
	m.scale_min = 0.5
	m.scale_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.026, 0.026)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color = dust(Color(0.92, 0.95, 1.0, 0.75))
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	skin.disable_fog = true
	q.material = skin
	_rain = GPUParticles3D.new()
	_rain.process_material = m
	_rain.draw_pass_1 = q
	_rain.amount = 1500
	_rain.lifetime = 7.0
	_rain.preprocess = 7.0
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-20, -16, -20), Vector3(40, 26, 40))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.name = "queda"
	_rain.add_to_group("ar")
	add_child(_rain)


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
	_rain.name = "queda"
	_rain.add_to_group("ar")
	add_child(_rain)
	Sfx.rain(true)


## Pingos que estouram no chão em volta de quem joga. Precisa do relevo pronto.
func _splashes() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/respingo.gdshader")
	m.set_shader_parameter("relevo", Relief.texture())
	m.set_shader_parameter("agua", Relief.WATER)
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/coroa.gdshader")
	skin.set_shader_parameter("cor", _vec(CLIMAS[clima].fog, 2.6))
	var q := QuadMesh.new()
	q.size = Vector2(0.13, 0.09)
	q.center_offset = Vector3(0, 0.045, 0)
	q.material = skin
	_drops = GPUParticles3D.new()
	_drops.name = "respingos"
	_drops.add_to_group("ar")
	_drops.process_material = m
	_drops.draw_pass_1 = q
	_drops.amount = 700
	_drops.lifetime = 0.30
	_drops.local_coords = false
	_drops.visibility_aabb = AABB(Vector3(-13, -30, -13), Vector3(26, 60, 26))
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drops)


## Barracas, caixas e veículos na chuva: mais escuros e lisos. Os materiais vêm dos arquivos e são
## os mesmos em toda fase: _dry_out os devolve como eram.
func _soak_props() -> void:
	for n: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count() if n.mesh else 0:
			var m := n.get_active_material(i) as StandardMaterial3D
			if m and not _dry.has(m) and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				_dry[m] = [m.albedo_color, m.roughness]
				m.albedo_color = Color(m.albedo_color.r * 0.80, m.albedo_color.g * 0.80, m.albedo_color.b * 0.80, m.albedo_color.a)
				m.roughness *= 0.55


static func _dry_out() -> void:
	for m: StandardMaterial3D in _dry:
		m.albedo_color = _dry[m][0]
		m.roughness = _dry[m][1]
	_dry.clear()


func _lamp(pos: Vector3, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.68, 0.33)
	l.light_energy = 2.2
	l.omni_range = r
	l.light_cull_mask &= ~Grass.LAYER # o capim é uma malha do tamanho do mapa: cada luz pesaria em todas as folhas
	add_child(l)
	return l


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


## Poeira na claridade do lugar: ela não recebe luz, e de noite brilharia.
func dust(c: Color) -> Color:
	var tom: Vector3 = CLIMAS[clima].tom
	return Color(c.r * tom.x, c.g * tom.y, c.b * tom.z, c.a)


## Abre a travessia de corda.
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
