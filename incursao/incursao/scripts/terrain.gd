class_name Terrain
extends Node3D
## Primeira camada do mundo: traçado, clima, luz, chão, rio e as ferramentas de montagem.
## Quem herda: Flora (árvores e mato) e World (acampamento, objetivos, helicóptero, inimigos).
## O jogo segue de sul (z positivo) para norte (z negativo).

static var HALF_X := 70.0 ## onde se anda: de -HALF_X a HALF_X, e de NORTH a SOUTH; vem do traçado (chave "area")
static var NORTH := -110.0
static var SOUTH := 110.0
const EDGE := 20.0 ## faixa de mata além do limite, até onde existe chão
const AREA := Rect2(-70, -110, 140, 220) ## o mapa de um traçado que não diz o tamanho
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

static var mission := {} ## ficha em missions.gd; vazia na base e no campo de tiro
static var lay := {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0}
static var PATHS := []
static var ROADS := [] ## estradas de terra, por onde os veículos passam; só nos traçados que as têm
const ROAD_HALF := 1.3 ## o quanto a estrada é mais larga que um rastro, para cada lado
const SWELL_FROM := 140.0 ## ao sul deste z o mapa comprido tem morros de verdade
const REACH := 16.0 ## até que distância path_dist responde com exatidão
static var _near := {} ## bloco de 16 m -> trechos de rastro e de estrada que passam perto: [de, até, folga]
static var CLIMAS := {} ## luz e tempo: temas/comum/climas.gd, com o que o tema muda
static var TREES := {} ## espécies: temas/comum/arvores.gd, com a parte de cada uma no tema
static var plot := {} ## traçado do mapa: temas/comum/tracados/
static var _variant := "" ## parte dos shaders que o clima desta fase liga: "NEVE", "CHUVA" ou nenhuma
static var _shades := {} ## "variante/nome" -> shader compilado com ela
static var _dry := {} ## material -> [cor, aspereza] de antes da chuva
static var mata := {} ## tipo de mata: temas/comum/matas.gd, completado pela terra firme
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
var vento: Vento ## vento nas folhas e o mato que se afasta de quem passa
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
static var TREADS: Array[Vector2] = [] ## por onde a escavadeira passou, um ponto a cada 2 m; no fim está ela
static var _treads_box := Rect2()
static var PARKED := [] ## [modelo, lugar, rumo] de cada veículo da missão


## Prepara o mapa de uma missão; chamar antes de criar o mundo.
static func plan(m: Dictionary) -> void:
	mission = m
	var kinds: Dictionary = Themes.sheet(Themes.COMMON + "matas.gd", "MATAS")
	mata = Themes.join(kinds.terra_firme, kinds[m.get("mata", (Themes.post if m.is_empty() else {}).get("mata", Themes.now.mata))])
	lay = m.get("lay", {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0})
	plot = Themes.part("tracados", m.get("tracado", "ribeira"), "TRACADO")
	if plot.has("base"): # traçado feito sobre outro: só diz o que muda
		plot = Themes.join(Themes.part("tracados", plot.base, "TRACADO"), plot)
	if m.get("escape", false) and plot.has("far"): # a extração fica longe: é preciso fugir até ela
		plot = plot.duplicate()
		plot.trails = plot.trails.slice(0, 2) + [plot.far.trail] + plot.trails.slice(2)
		plot.extraction = plot.far.extraction
	site = Themes.part("acampamentos", m.get("acampamento", plot.camp_id), "ACAMPAMENTO")
	var area: Rect2 = plot.get("area", AREA)
	HALF_X = area.end.x
	NORTH = area.position.y
	SOUTH = area.end.y
	Relief.frame(land())
	Rio.clear()
	Relief.flood = float(m.get("flood", 0.0))
	Relief.WATER = -0.22 if Relief.flood > 0.0 else Relief.LOW # na cheia o rio chega à beira do rastro
	START = to_map(plot.start)
	if plot.has("rio"):
		Rio.plan(plot.rio, lay.flip, lay.start, m.get("seed", 0), m.get("barco", "") == "ida", _barrage(m))
		if m.get("barco", "") in ["ida", "ida_volta"]: # a equipe já começa na água, encostada no porto do sul
			var head: Vector2 = Rio.ports.sul.head
			START = Vector3(head.x, 0, head.y)
	CAMP = to_map(plot.camp)
	DATA_POS = in_camp(site.data)
	EXTRACTION = to_map(plot.extraction)
	BRIDGE_X = warp(plot.bridge, 10).x
	ROPE_X = warp(plot.rope, 10).x
	var f: float = lay.flip
	PARKED = [] # os da equipe, na clareira da chegada, e os do inimigo, na saída do acampamento; perto não há nenhum
	var spots := [[Vector3(-6.9, 0, -6.0), -0.30 * f], [Vector3(-4.7, 0, -7.6), -0.30 * f]]
	for k: String in m.get("rides", plot.get("rides", [])):
		if Vehicle.SPEC[k].has("car"): # leva a equipe inteira
			PARKED.append([k, START + Vector3(5.4, 0, -5.4), 0.22])
		elif spots:
			var s: Array = spots.pop_front()
			PARKED.append([k, START + s[0], s[1]])
	for v: Array in plot.parked:
		PARKED.append([v[0], warp(v[1], v[2]), v[3] * f])
	CARGOES = plot.cargoes.map(to_map) if "cargas" in Missions.goals(m) else []
	_plan_treads(m.get("treads", []) if "escavadeira" in Missions.goals(m) else [])
	PATHS = []
	ROADS = []
	_near = {}
	_fine = {}
	Road.clear()
	for set_: Array in [[plot.trails, PATHS, 0.0], [plot.get("roads", []), ROADS, ROAD_HALF]]:
		for line: Array in set_[0]:
			var out := []
			for p: Vector2 in line:
				var q := warp(p.x, p.y)
				out.append(Vector2(q.x, q.z))
			if set_[2] > 0.0:
				out = Road.wind(out, m.get("seed", 0))
				Road.lay(out, m.get("seed", 0))
			set_[1].append(out)
			if set_[2] > 0.0: # a trilha tem centenas de trechos: exata só de perto; de longe, basta um a cada três
				_close_up(out)
				out = range(0, out.size() - 1, 3).map(func(i: int) -> Vector2: return out[i]) + [out[-1]]
			for i in out.size() - 1:
				var box := Rect2(out[i], Vector2.ZERO).expand(out[i + 1]).grow(REACH)
				for cz in range(floori(box.position.y / REACH), floori(box.end.y / REACH) + 1):
					for cx in range(floori(box.position.x / REACH), floori(box.end.x / REACH) + 1):
						if not _near.has(Vector2i(cx, cz)):
							_near[Vector2i(cx, cz)] = []
						_near[Vector2i(cx, cz)].append([out[i], out[i + 1], set_[2]])


## Barreira dos bandidos no rio (chave "barreira": quanto do curso): a balsa de um lado, a linha de tambores até o meio e a
## passagem do outro.
static func _barrage(m: Dictionary) -> Array:
	if not m.has("barreira"):
		return []
	var at: float = m.barreira
	return [["barreira", at, -0.42, 0.0], ["boias", at, 0.02, 0.0], ["boias", at, -0.86, 0.0]]


const FINE := 4.0
const FINE_REACH := 5.0
static var _fine := {} ## quadrado de 4 m -> trechos de trilha de veículo a menos de FINE_REACH


static func _close_up(way: Array) -> void:
	for i in way.size() - 1:
		var box := Rect2(way[i], Vector2.ZERO).expand(way[i + 1]).grow(FINE_REACH)
		for cz in range(floori(box.position.y / FINE), floori(box.end.y / FINE) + 1):
			for cx in range(floori(box.position.x / FINE), floori(box.end.x / FINE) + 1):
				if not _fine.has(Vector2i(cx, cz)):
					_fine[Vector2i(cx, cz)] = []
				_fine[Vector2i(cx, cz)].append([way[i], way[i + 1]])


## Amacia as curvas do rastro da escavadeira: máquina de esteira não vira de quina.
static func _plan_treads(marks: Array) -> void:
	TREADS = []
	var pts: Array = marks.map(func(p: Vector2) -> Vector2:
		var q := to_map(p)
		return Vector2(q.x, q.z))
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var before: Vector2 = pts[maxi(0, i - 1)]
		var after: Vector2 = pts[mini(pts.size() - 1, i + 2)]
		var n := maxi(1, roundi(a.distance_to(b) / 2.0))
		for k in n:
			TREADS.append(a.cubic_interpolate(b, before, after, float(k) / n))
	if pts:
		TREADS.append(pts[-1])
		_treads_box = Rect2(TREADS[0], Vector2.ZERO)
		for p in TREADS:
			_treads_box = _treads_box.expand(p)
		_treads_box = _treads_box.grow(5.0)


## Distância até o meio da marca da esteira; longe dela, 99.
static func tread_dist(p: Vector2) -> float:
	if TREADS.is_empty() or not _treads_box.has_point(p):
		return 99.0
	var best := 99.0
	for i in TREADS.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, TREADS[i], TREADS[i + 1]).distance_to(p))
	return best


## Tudo que tem chão: a área em que se anda e a faixa de mata em volta.
static func land() -> Rect2:
	return Rect2(-HALF_X - EDGE, NORTH - EDGE, (HALF_X + EDGE) * 2.0, SOUTH - NORTH + EDGE * 2.0)


## Quantas vezes este mapa é maior que o original, em área e em contorno. Multiplica as quantidades
## do que se espalha por ele.
static func wide() -> float:
	return HALF_X * 2.0 * (SOUTH - NORTH) / AREA.get_area()


static func around() -> float:
	return (HALF_X * 2.0 + SOUTH - NORTH) / (AREA.size.x + AREA.size.y)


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
	return Vector3(clampf(lay.flip * x + s, 6.0 - HALF_X, HALF_X - 6.0), y, z)


func _seed() -> int:
	return mission.get("seed", 0)


## Ruído, navegação e o sistema de quebra, comuns a todas as fases.
func _begin() -> void:
	if Themes.id == "": # quem monta um mundo sem passar por main.gd
		Themes.use(Themes.FIRST)
	if mata.is_empty():
		plan({})
	clima = mission.get("clima", clima)
	Sfx.rain(false)
	sight = CLIMAS[clima].sight * float(mata.sight) * (float(Missions.level().sight) if mission else 1.0)
	hearing = CLIMAS[clima].hearing
	Sfx.calm = float(CLIMAS[clima].get("calm", 0.0))
	wet = CLIMAS[clima].wet + float(mata.wet)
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
	vento = Vento.new()
	add_child(vento)
	vento.setup(noise_tex, float(CLIMAS[clima].get("wind", 0.001)))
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


## `off_nav`: a malha de navegação não desvia dele.
func _collider(shape: Shape3D, pos: Vector3, yaw := 0.0, layer := Game.L_WORLD, off_nav := false) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = pos
	b.rotation.y = yaw
	(self if layer == Game.L_BARRIER or off_nav else nav).add_child(b)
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


## Distância até o rastro ou a beira da estrada mais próxima. Exata até REACH metros; além disso, só "longe".
func path_dist(p: Vector2) -> float:
	var best := 999.0
	for s: Array in _near.get(Vector2i(floori(p.x / REACH), floori(p.y / REACH)), []):
		if s[2] == 0.0:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p))
	return minf(best, road_at(p).z - ROAD_HALF) if ROADS else best


## O mesmo que `road_at`, mas só enxerga a trilha a menos de FINE_REACH: bem mais barato longe dela.
static func road_by(p: Vector2) -> Vector3:
	var best := Vector3(p.x, p.y, 999.0)
	for s: Array in _fine.get(Vector2i(floori(p.x / FINE), floori(p.y / FINE)), []):
		var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d := q.distance_to(p)
		if d < best.z:
			best = Vector3(q.x, q.y, d)
	return best


## Ponto mais próximo no meio de uma estrada (x, z) e a distância até ele; longe de todas, distância 999.
static func road_at(p: Vector2) -> Vector3:
	var best := road_by(p)
	if best.z < FINE_REACH:
		return best
	for s: Array in _near.get(Vector2i(floori(p.x / REACH), floori(p.y / REACH)), []):
		if s[2] > 0.0:
			var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
			if q.distance_to(p) < best.z:
				best = Vector3(q.x, q.y, q.distance_to(p))
	return best


func _is_clear(x: float, z: float, path_gap: float, extra := 0.0) -> bool:
	extra = maxf(extra, 0.0) if mata.beach > 0.0 else extra
	if z > BANK_N - 2.5 - extra - mata.beach and z < BANK_S + 2.5 + extra + mata.beach:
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
	if z > Rio.north and (Rio.inside(Vector2(x, z)) > -1.4 or Rio.by_port(Vector2(x, z)) < 5.0 + extra): # nem na água, nem na boca do trapiche
		return false
	if TREADS: # a esteira abriu caminho, e em volta da máquina não cabe tronco
		var at := Vector2(x, z)
		if tread_dist(at) < 2.3 + 0.3 * extra or at.distance_to(TREADS[-1]) < 6.2 + 0.4 * extra:
			return false
	return path_dist(Vector2(x, z)) > path_gap


## Shader de res://shaders/ para o clima desta fase. Com neve ou chuva, é uma variante compilada com
## NEVE ou CHUVA; nos outros climas, o arquivo como está, que não paga nada por elas.
static func shade(name_: String) -> Shader:
	var plain: Shader = load("res://shaders/%s.gdshader" % name_)
	if _variant == "":
		return plain
	var key := _variant + "/" + name_
	var ready_ := "res://shaders/pronto/%s_%s.gdshader" % [_variant.to_lower(), name_] # no celular, já escrita e compilada na montagem (versao/para_celular.py)
	if not _shades.has(key) and ResourceLoader.exists(ready_):
		_shades[key] = load(ready_)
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
	sun.directional_shadow_max_distance = 44.0 * Options.reach()
	sun.add_to_group("sol")
	sun.shadow_blur = 1.5
	sun.shadow_normal_bias = 2.5
	add_child(sun)
	var dome := ShaderMaterial.new()
	dome.shader = load("res://shaders/ceu.gdshader")
	var to_sun := sun.basis.z
	for v: Array in [["alto", c.top], ["baixo", c.horizon], ["terra", Color(0.36, 0.33, 0.24) * (c.horizon as Color).get_luminance() * 1.15], ["clara", c.cloud], ["escura", c.belly],
			["cobre", c.clouds], ["veu", c.veil], ["estrelas", c.get("stars", 0.0)], ["sol", to_sun], ["sol_cor", _vec(c.color, c.energy)], ["nuvem", _cloud_tex()], ["serra", float(Themes.now.ridge)]]:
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
		"cinza": _ashfall()


## Touceira sem tronco próprio, como o bambu e o açaí.
static func clump(kind: String) -> bool:
	return TREES.get(kind, {}).has("clump")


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
	# Metade do que a conta pede: inteiro, o que passa na frente do sol (helicóptero, bandeira) sumia no branco.
	env.fog_sun_scatter = scatter * 0.4 if scatter < 1.2 else 0.15
	env.fog_density = 0.85 * (c.density + c.mist * exp(-1.6 / c.mist_high))
	if Rio.on(): # no rio se vê longe e rente à água: a média do banco entre ela e a câmera, senão tronco e pedra ao longe parecem soltos no ar
		env.fog_density = c.density + c.mist * c.mist_high / 3.4 * (1.0 - exp(-3.4 / c.mist_high))
	print_verbose("névoa: %s %s %s, objetos %s" % [c.density, c.mist, c.mist_high, env.fog_density])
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
	for s: Array in _near.get(Vector2i(floori(p.x / REACH), floori(p.y / REACH)), []):
		if s[2] == 0.0:
			var q := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
			var d := q.distance_to(p)
			if d < absf(best):
				best = d if (s[1] - s[0]).cross(p - q) >= 0.0 else -d
	return best


## Quanto o chão é de terra batida em um ponto: 0 mata, 1 pisado.
func _mask_at(p: Vector2) -> float:
	# rastro estreito, que some e volta
	var v := 0.62 * (1.0 - smoothstep(0.3, 1.4, path_dist(p))) * smoothstep(-0.30, 0.12, _hill.get_noise_2d(p.x * 5.0 + 90.0, p.y * 5.0))
	var more: float = mata.bare
	v = maxf(v, 0.8 * (1.0 - smoothstep(9.0 + more, 19.0 + more, p.distance_to(Vector2(CAMP.x, CAMP.z)) + more * 0.7 * _hill.get_noise_2d(p.x * 3.0, p.y * 3.0))))
	v = maxf(v, 0.7 * (1.0 - smoothstep(4.0, 10.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))))
	v = maxf(v, 0.55 * (1.0 - smoothstep(4.0, 10.0, p.distance_to(Vector2(START.x, START.z)))))
	if TREADS:
		v = maxf(v, 0.66 * (1.0 - smoothstep(0.30, 0.85, absf(tread_dist(p) - 1.15))))
	if p.y > Rio.north:
		v = maxf(v, smoothstep(-3.4, -0.6, Rio.inside(p) + 1.6 * _hill.get_noise_2d(p.x * 5.0, p.y * 5.0)))
		v = maxf(v, 0.7 * (1.0 - smoothstep(2.0, 6.0, Rio.by_port(p))))
	var road := road_by(p).z
	if road < 3.0: # beira da trilha dos veículos; o meio dela tem malha e máscara próprias (Road)
		v = maxf(v, 0.20 * (1.0 - smoothstep(1.6, 2.8, road)))
	return maxf(v, 1.0 - smoothstep(-0.9, 1.1, absf(p.y - 10.0) - 5.0 - mata.beach + _hill.get_noise_2d(p.x * 5.0, p.y * 5.0) * (1.0 + mata.beach * 0.5)))


## A água desta mata.
func _water() -> Dictionary:
	return Themes.sheet(Themes.COMMON + "matas.gd", "AGUAS")[mission.get("water", mata.water)]


## Morros largos dos mapas compridos (chave "swell" do traçado, em metros): a estrada sobe e desce
## com eles. Valem do fim do traçado original para o sul, e somem na clareira da chegada.
func _swell(p: Vector2) -> float:
	var high: float = plot.get("swell", 0.0)
	if high == 0.0 or p.y < SWELL_FROM:
		return 0.0
	var road := road_at(p)
	if road.z < 14.0: # o leito da estrada é cortado no morro: não inclina para o lado
		p = p.lerp(Vector2(road.x, road.y), 1.0 - smoothstep(3.2, 14.0, road.z))
	var gap := p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)) # a clareira da extração, quando fica na beira da estrada, é plana
	if gap < EXTRACTION_R + 16.0:
		p = p.lerp(Vector2(EXTRACTION.x, EXTRACTION.z), 1.0 - smoothstep(EXTRACTION_R + 1.0, EXTRACTION_R + 16.0, gap))
	var lift := maxf(0.0, 0.45 + 0.9 * _hill.get_noise_2d(p.x * 0.22 + 40.0, p.y * 0.22))
	return high * lift * smoothstep(SWELL_FROM, SWELL_FROM + 110.0, p.y) * smoothstep(START_R + 6.0, START_R + 80.0, p.distance_to(Vector2(START.x, START.z)))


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
			if TREADS: # chão plano debaixo da escavadeira
				k *= smoothstep(4.5, 10.0, p.distance_to(TREADS[-1]))
			k *= smoothstep(START_R, START_R + 9.0, p.distance_to(Vector2(START.x, START.z)))
			k *= smoothstep(EXTRACTION_R + 1.0, EXTRACTION_R + 10.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))
			if k > 0.0:
				h = 0.50 + 3.0 * float(Themes.now.hills) * maxf(0.0, _hill.get_noise_2d(p.x, p.y) + 0.10) + 0.30 * _hill.get_noise_2d(p.x * 5.0, p.y * 5.0)
				h += 2.4 * smoothstep(HALF_X - 16.0, HALF_X + 14.0, absf(p.x)) + 2.4 * smoothstep(0.0, 30.0, maxf(p.y - SOUTH, NORTH - p.y) + 16.0) # fecha o horizonte
				h *= k * lerpf(1.0, float(plot.get("rough", 1.0)), smoothstep(SWELL_FROM, SWELL_FROM + 110.0, p.y))
				if Relief.flood > 0.0:
					h = lerpf(h, Relief.WATER - Relief.flood * (0.75 + 0.6 * _hill.get_noise_2d(p.x * 3.0 + 200.0, p.y * 3.0)), k * _drowned(p))
	h += _swell(p) + _heave(p) - _bed(p.x, p.y - 10.0)
	if p.y > Rio.north: # o rio navegável cava o leito dele; a beira é torta, menos nos portos
		var dry := h
		var far := smoothstep(7.0, 16.0, Rio.by_port(p))
		var steep := smoothstep(-0.10, 0.10, _hill.get_noise_2d(p.x * 0.9 + 420.0, p.y * 0.9)) * far * (0.0 if mata.beach > 5.0 else 1.0)
		h = Rio.bed(p, h, 2.4 * _hill.get_noise_2d(p.x * 2.4 + 60.0, p.y * 2.4) * far, steep)
		h = lerpf(dry, h, smoothstep(EXTRACTION_R + 0.5, EXTRACTION_R + 7.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))) # a clareira do porto é plana
	return h


## Na cheia, quanto deste ponto da mata fica debaixo d'água: 1 alagado, 0 restinga, a parte mais alta que vira ilha.
## O contorno do mapa continua seco e alto, para fechar o horizonte.
func _drowned(p: Vector2) -> float:
	var isle := smoothstep(0.08, 0.26, _hill.get_noise_2d(p.x * 0.7 + 500.0, p.y * 0.7))
	var rim := smoothstep(HALF_X - 9.0, HALF_X - 17.0, absf(p.x)) * smoothstep(-5.0, -13.0, maxf(p.y - SOUTH, NORTH - p.y))
	return (1.0 - isle) * rim


## O leito da trilha dos veículos ondula: lombadas e baixadas a cada dez ou vinte metros, e um lado mais alto
## que o outro. O que é menor que isso está em Road.dent.
func _heave(p: Vector2) -> float:
	if ROADS.is_empty() or p.y < SWELL_FROM - 20.0:
		return 0.0
	var road := road_at(p).z
	if road > 9.0:
		return 0.0
	var k := (1.0 - smoothstep(3.0, 9.0, road)) * smoothstep(SWELL_FROM - 20.0, SWELL_FROM + 10.0, p.y)
	k *= smoothstep(START_R, START_R + 9.0, p.distance_to(Vector2(START.x, START.z))) * smoothstep(EXTRACTION_R + 1.0, EXTRACTION_R + 8.0, p.distance_to(Vector2(EXTRACTION.x, EXTRACTION.z)))
	return k * (0.95 * _hill.get_noise_2d(p.x * 2.4 + 800.0, p.y * 2.4) + 0.32 * _hill.get_noise_2d(p.x * 5.0, p.y * 5.0 + 600.0))


## Quanto o leito do rio desce, a `dz` metros do meio dele. A beira serpenteia, menos nas pontes.
func _bed(x: float, dz: float) -> float:
	var off := absf(dz)
	var side := signf(dz)
	if off > 6.0:
		return 0.0
	var free := smoothstep(2.4, 5.0, minf(absf(x - BRIDGE_X), absf(x - ROPE_X)))
	var edge := lerpf(-0.3, clampf(3.2 * _hill.get_noise_2d(x * 2.6, 700.0 if side > 0.0 else 900.0) - 0.2, -1.5, 0.65), free)
	return (Relief.WATER + 1.1 - 2.0 * Relief.WATER) * smoothstep(-0.3, 3.5, 5.0 - off + edge) # rampa que se sobe andando; no meio, 1,10 m de água


func _ground() -> void:
	var all := land()
	var gm := ShaderMaterial.new()
	gm.shader = Terrain.shade("ground")
	gm.set_shader_parameter("noise_tex", noise_tex)
	gm.set_shader_parameter("map_min", all.position)
	gm.set_shader_parameter("map_size", all.size)
	gm.set_shader_parameter("wet", wet)
	var soil: Dictionary = Themes.now.ground
	var crag: String = mata.get("rock", soil.get("rock", "rocha"))
	gm.set_shader_parameter("argila", 1.0 if crag == "barranco" else 0.0)
	for id: Array in [["folhico", soil.leaf], ["musgo", soil.moss], ["lama", soil.mud], ["rocha", crag], ["cascalho", soil.get("gravel", "cascalho")]]:
		gm.set_shader_parameter(id[0], load("res://art/mata/%s.png" % id[1]))
		gm.set_shader_parameter(id[0] + "_n", load("res://art/mata/%s_n.png" % id[1]))
	gm.set_shader_parameter("tom", soil.tone)
	gm.set_shader_parameter("folhas", mata.leaves)
	gm.set_shader_parameter("barro", mata.soil)
	gm.set_shader_parameter("leito", _water().bed)
	gm.set_shader_parameter("tom_musgo", soil.moss_tone)
	_lay(gm)
	# a máscara vem depois do relevo, porque guarda também onde ele é íngreme; uma linha por tarefa
	var wide_ := int(all.size.x)
	var rows := []
	rows.resize(int(all.size.y))
	var task := WorkerThreadPool.add_group_task(func(y: int) -> void:
		var row := PackedByteArray()
		row.resize(wide_ * 4)
		for x in wide_:
			var at := Vector2(x + 0.5, y + 0.5) + all.position
			var worn := _mask_at(at)
			var slope := Relief.normal(at.x, at.y, 1.0).y
			row[x * 4] = int(clampf(worn, 0.0, 1.0) * 255.0)
			row[x * 4 + 1] = int(clampf(0.5 + 0.25 * (_trail_side(at) if worn > 0.0 and mission else 2.0), 0.0, 1.0) * 255.0)
			row[x * 4 + 2] = 0
			row[x * 4 + 3] = int(smoothstep(0.925, 0.872, slope) * 255.0) # o mesmo que o shader chama de rocha
		rows[y] = row, rows.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	var bytes := PackedByteArray()
	for row: PackedByteArray in rows:
		bytes.append_array(row)
	var img := Image.create_from_data(wide_, rows.size(), false, Image.FORMAT_RGBA8, bytes)
	var mask := ImageTexture.create_from_image(img)
	_mask_img = img
	_mask_tex = mask
	gm.set_shader_parameter("path_mask", mask)
	grass = Grass.new()
	add_child(grass)
	grass.setup(mask, noise_tex, all, Road.mask(all) if ROADS else null)
	if ROADS:
		Road.flood(wet, _seed())
		var way: ShaderMaterial = gm.duplicate()
		way.shader = Terrain.shade("trilha")
		_pools = way
		for m: ArrayMesh in Road.meshes():
			var n := _mesh(m, way, Vector3.ZERO)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_end = 150.0
			n.set_meta("trilha", true)
		var bark := StandardMaterial3D.new()
		bark.albedo_texture = load("res://art/mata/casca_escura.png")
		bark.albedo_color = Color(0.92, 0.80, 0.66)
		bark.normal_enabled = true
		bark.normal_texture = load("res://art/mata/casca_escura_n.png")
		bark.roughness = 0.95
		bark.cull_mode = BaseMaterial3D.CULL_DISABLED
		for m: ArrayMesh in Road.root_meshes():
			var n := _mesh(m, bark, Vector3.ZERO)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_end = 70.0
	# limites do mapa
	for sx: float in [-1.0, 1.0]:
		_barrier(Vector3(2, 12, all.size.y), Vector3(sx * (HALF_X - 1), 5, all.get_center().y))
		_barrier(Vector3(all.size.x, 12, 2), Vector3(0, 5, SOUTH - 1 if sx > 0.0 else NORTH + 1))


## Põe o chão no lugar: malha em blocos e uma colisão só.
func _lay(gm: Material) -> void:
	Relief.fill(_rise)
	for x in range(Relief.X0, Relief.X0 + Relief.NX - 1, 30):
		for z in range(Relief.Z0, Relief.Z0 + Relief.NZ - 1, 20):
			var n := _mesh(Relief.tile(x, x + 30, z, z + 20, _rise), gm, Vector3.ZERO)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # as rampas são suaves: quase não haveria sombra
	_collider(Relief.shape(), Vector3(Relief.X0 + (Relief.NX - 1) * 0.5, 0, Relief.Z0 + (Relief.NZ - 1) * 0.5))


const STIRS := 24 ## o mesmo que MEXIDAS em trilha.gdshader
var _pools: ShaderMaterial ## chão da trilha, onde ficam as poças
var _stirs: Array[Vector4] = [] ## x, z, idade e força de cada passagem que ainda balança a água


## Uma roda ou uma bota mexeu na poça: abre a água, faz onda e levanta o barro do fundo.
func stir(at: Vector3, power: float) -> void:
	if _pools == null:
		return
	if _stirs.size() >= STIRS:
		_stirs.pop_front()
	_stirs.append(Vector4(at.x, at.z, 0.0, clampf(power, 0.05, 1.2)))


func _process(delta: float) -> void:
	if _stirs.is_empty():
		return
	for i in range(_stirs.size() - 1, -1, -1):
		_stirs[i].z += delta
		if _stirs[i].z > 4.5:
			_stirs.remove_at(i)
	var all := PackedVector4Array(_stirs)
	all.resize(STIRS)
	_pools.set_shader_parameter("ondas", all)
	_pools.set_shader_parameter("quantas", _stirs.size())


## Terra revirada pela explosão: o mapa da trilha ganha uma mancha, e a grama dali some.
func crater(pos: Vector3, r: float) -> void:
	var c := Vector2(pos.x, pos.z)
	for y in range(floori(c.y - r) - 1, ceili(c.y + r) + 1):
		for x in range(floori(c.x - r) - 1, ceili(c.x + r) + 1):
			var at := Vector2i(x - Relief.X0, y - Relief.Z0)
			if Rect2i(0, 0, Relief.NX - 1, Relief.NZ - 1).has_point(at):
				var v := 1.0 - smoothstep(r * 0.6, r * 1.3, Vector2(x + 0.5, y + 0.5).distance_to(c))
				var was := _mask_img.get_pixelv(at)
				_mask_img.set_pixelv(at, Color(maxf(v, was.r), was.g, was.b, was.a))
	_mask_tex.update(_mask_img)


func _river() -> void:
	var wm := ShaderMaterial.new()
	wm.shader = Terrain.shade("water")
	wm.set_shader_parameter("noise_tex", noise_tex)
	var water := _water()
	wm.set_shader_parameter("raso", water.shallow)
	wm.set_shader_parameter("fundo", water.deep)
	wm.set_shader_parameter("turva", water.murk)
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
	plane.size = Vector2(Relief.NX - 1, 11.6)
	wm.set_shader_parameter("area", Vector4(Relief.X0, 3.0, Relief.NX - 1, 14.0))
	_mesh(plane, wm, Vector3(0, Relief.WATER, 10)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if Relief.flood > 0.0 or Rio.on():
		_flood(wm)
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


var wide_water: ShaderMaterial ## a do rio navegável, que abre espaço para os cascos (World._process)


## A água que entrou na mata, ou a do rio navegável: um pedaço de 20 m só onde o chão está mesmo debaixo dela, com a profundidade tirada do relevo.
func _flood(river_skin: ShaderMaterial) -> void:
	var img := Image.create_empty(Relief.NX, Relief.NZ, false, Image.FORMAT_RG8)
	for j in Relief.NZ:
		for i in Relief.NX:
			var deep := Relief.WATER - Relief.grid[j * Relief.NX + i]
			if deep > 0.0:
				img.set_pixel(i, j, Color(minf(deep * 0.5, 1.0), 0, 0))
	var skin: ShaderMaterial = river_skin.duplicate()
	var water := _water() # sem sol nem correnteza, a mesma água fica escura
	if Relief.flood > 0.0:
		skin.set_shader_parameter("espelho", 1.0)
		skin.set_shader_parameter("raso", (water.shallow as Vector3) * 0.40)
		skin.set_shader_parameter("fundo", (water.deep as Vector3) * 0.45)
		skin.set_shader_parameter("turva", minf(float(water.murk), 4.0))
	else: # o rio navegável, a céu aberto
		skin.set_shader_parameter("largo", 1.0)
		var bright := clampf(0.066 / maxf(0.01, (water.shallow as Vector3).y), 0.45, 1.0) # a água barrenta, em um espelho tão grande ao sol, viraria areia
		skin.set_shader_parameter("raso", (water.shallow as Vector3) * bright)
		skin.set_shader_parameter("fundo", (water.deep as Vector3) * bright)
		wide_water = skin
	skin.set_shader_parameter("leito", ImageTexture.create_from_image(img))
	skin.set_shader_parameter("area", Vector4(Relief.X0 - 0.5, Relief.Z0 - 0.5, Relief.NX, Relief.NZ))
	var rows: Array[float] = [] # o rio, de 4,2 a 15,8, tem malha própria
	var z := float(Relief.Z0)
	while z < 4.2:
		rows.append(z)
		z += 20.0
	var south := 15.8
	while south < Relief.Z0 + Relief.NZ - 1:
		rows.append(south)
		south += 20.0
	for z0: float in rows:
		var z1 := minf(z0 + 20.0, 4.2 if z0 < 4.2 else float(Relief.Z0 + Relief.NZ - 1))
		for x0 in range(Relief.X0, Relief.X0 + Relief.NX - 1, 20):
			var size := Vector2(minf(20.0, Relief.X0 + Relief.NX - 1 - x0), z1 - z0)
			var part := img.get_region(Rect2i(x0 - Relief.X0, int(z0 - Relief.Z0), int(size.x) + 1, mini(int(size.y) + 1, Relief.NZ - int(z0 - Relief.Z0))))
			if part.is_invisible() or part.get_used_rect().size == Vector2i.ZERO or not _any_water(part):
				continue
			var plane := PlaneMesh.new()
			plane.size = size
			var n := _mesh(plane, skin, Vector3(x0 + size.x * 0.5, Relief.WATER, z0 + size.y * 0.5))
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.visibility_range_end = 75.0 if Relief.flood > 0.0 else 260.0
			n.add_to_group("cheia")


static func _any_water(part: Image) -> bool:
	for j in range(0, part.get_height()):
		for i in range(0, part.get_width()):
			if part.get_pixel(i, j).r > 0.012:
				return true
	return false


## Pedras meio afundadas no rio, longe das pontes.
func _river_stones() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 4 + _seed()
	for i in int(22.0 * HALF_X / 70.0):
		var x := 4.0 - HALF_X + i * 6.1 + dice.randf_range(-2.0, 2.0)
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
	var west := float(Relief.X0)
	var across := (Relief.NX - 1) * 4
	var img := Image.create(across, 56, false, Image.FORMAT_RG8)
	for j in 56:
		var z := 3.0 + (j + 0.5) * 0.25
		for i in across:
			var x := west + (i + 0.5) * 0.25
			img.set_pixel(i, j, Color(clampf((_bed(x, z - 10.0) + Relief.WATER) * 0.5, 0.0, 1.0), 0, 0))
	for s in _stones: # a água abraça a pedra e deixa uma esteira rio abaixo
		for j in range(maxi(0, int((s.z - 5.0) * 4)), mini(56, int((s.z - 1.0) * 4))):
			for i in range(maxi(0, int((s.x - west - 3.0) * 4)), mini(across, int((s.x - west + 5.0) * 4))):
				var d := Vector2(west + (i + 0.5) * 0.25 - s.x, 3.0 + (j + 0.5) * 0.25 - s.z)
				var near := 1.0 - smoothstep(s.y * 0.8, s.y * 0.8 + 0.45, d.length())
				if d.x > 0.0:
					near = maxf(near, 0.75 * (1.0 - smoothstep(0.3, 1.0, absf(d.y) / (s.y * 0.9))) * (1.0 - smoothstep(0.0, 3.2, d.x)))
				var c := img.get_pixel(i, j)
				c.g = maxf(c.g, near)
				img.set_pixel(i, j, c)
	return ImageTexture.create_from_image(img)


## Põe um modelo de models/ no mundo.
func _prop(id: String, pos: Vector3, yaw := 0.0) -> Node3D:
	var n: Node3D = Campo.model(id) if Campo.has(id) else _palisade() if id == "palicada" else _tote() if id == "conteiner" else (load("res://models/%s.glb" % id) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	_last_prop = n
	return n


const TOTE := Vector3(1.2, 1.16, 1.0)
static var _tote_mesh: ArrayMesh


## Contêiner de mil litros: bombona branca, com o diesel aparecendo por dentro, em uma gaiola de tubo sobre um estrado.
func _tote() -> MeshInstance3D:
	if _tote_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var box := func(size: Vector3, at: Vector3, c: Color) -> void:
			var m := BoxMesh.new()
			m.size = size
			var a := m.get_mesh_arrays()
			for i: int in a[Mesh.ARRAY_INDEX]:
				st.set_color(c)
				st.set_normal(a[Mesh.ARRAY_NORMAL][i])
				st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
				st.add_vertex(a[Mesh.ARRAY_VERTEX][i] + at)
		var wood := Color(0.34, 0.25, 0.16)
		var pipe := Color(0.40, 0.42, 0.42)
		var half := Vector3(TOTE.x * 0.5, 0, TOTE.z * 0.5)
		for i in 5: # estrado
			box.call(Vector3(TOTE.x, 0.022, 0.13), Vector3(0, 0.129, -half.z + 0.065 + i * 0.2175), wood)
		for x: float in [-0.53, 0.0, 0.53]:
			box.call(Vector3(0.10, 0.118, TOTE.z), Vector3(x, 0.059, 0), wood * 0.85)
		var fill := 0.58 # até onde vai o diesel: ali o plástico escurece
		box.call(Vector3(1.10, fill, 0.90), Vector3(0, 0.14 + fill * 0.5, 0), Color(0.62, 0.47, 0.25))
		box.call(Vector3(1.10, 0.95 - fill, 0.90), Vector3(0, 0.14 + fill + (0.95 - fill) * 0.5, 0), Color(0.78, 0.77, 0.69))
		box.call(Vector3(0.20, 0.05, 0.20), Vector3(0, 1.115, 0), Color(0.12, 0.12, 0.12)) # tampa
		box.call(Vector3(0.10, 0.10, 0.10), Vector3(0, 0.20, half.z - 0.01), Color(0.55, 0.10, 0.07)) # torneira
		box.call(Vector3(0.34, 0.24, 0.012), Vector3(-0.22, 0.72, half.z - 0.004), Color(0.70, 0.71, 0.70)) # placa
		for y: float in [0.18, 0.40, 0.62, 0.84, 1.08]: # gaiola
			for s: float in [-1.0, 1.0]:
				box.call(Vector3(TOTE.x, 0.022, 0.022), Vector3(0, y, s * (half.z - 0.011)), pipe)
				box.call(Vector3(0.022, 0.022, TOTE.z), Vector3(s * (half.x - 0.011), y, 0), pipe)
		for i in 8:
			for s: float in [-1.0, 1.0]:
				box.call(Vector3(0.020, 0.94, 0.020), Vector3(-half.x + 0.012 + i * (TOTE.x - 0.024) / 7.0, 0.62, s * (half.z - 0.013)), pipe)
				if i < 7:
					box.call(Vector3(0.020, 0.94, 0.020), Vector3(s * (half.x - 0.013), 0.62, -half.z + 0.012 + i * (TOTE.z - 0.024) / 6.0), pipe)
		st.index()
		st.generate_tangents()
		_tote_mesh = st.commit()
		var skin := StandardMaterial3D.new()
		skin.vertex_color_use_as_albedo = true
		skin.vertex_color_is_srgb = true
		skin.roughness = 0.55
		_tote_mesh.surface_set_material(0, skin)
	var n := MeshInstance3D.new()
	n.mesh = _tote_mesh
	return n


const PALISADE := Vector3(3.3, 1.75, 0.28) ## da altura de quem escala: ver travessia.gd
static var _stakes: ArrayMesh
static var _stake_skin: StandardMaterial3D


## Paliçada: troncos fincados lado a lado, serrados na mesma altura, com duas travessas amarradas atrás.
func _palisade() -> MeshInstance3D:
	if _stakes == null:
		var dice := RandomNumberGenerator.new()
		dice.seed = 5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 15
		var step := PALISADE.x / n
		for i in n:
			var x := (i + 0.5) * step - PALISADE.x * 0.5
			var r := step * dice.randf_range(0.50, 0.58)
			_pole(st, Vector3(x, -0.35, 0.02), Vector3(x + dice.randf_range(-0.02, 0.02), PALISADE.y - dice.randf_range(0.0, 0.035), 0.02), r, dice)
		for y: float in [0.45, 1.35]:
			_pole(st, Vector3(-PALISADE.x * 0.5 + 0.05, y, -0.10), Vector3(PALISADE.x * 0.5 - 0.05, y + dice.randf_range(-0.05, 0.05), -0.10), 0.05, dice)
		st.index()
		st.generate_tangents()
		_stakes = st.commit()
		_stake_skin = StandardMaterial3D.new()
		_stake_skin.albedo_texture = load("res://art/mata/casca_escura.png")
		_stake_skin.albedo_color = Color(1.0, 0.88, 0.72)
		_stake_skin.normal_enabled = true
		_stake_skin.normal_texture = load("res://art/mata/casca_escura_n.png")
		_stake_skin.vertex_color_use_as_albedo = true
		_stake_skin.roughness = 0.95
		_stakes.surface_set_material(0, _stake_skin)
	var m := MeshInstance3D.new()
	m.mesh = _stakes
	return m


## Um tronco de `a` a `b`, com o topo serrado claro.
func _pole(st: SurfaceTool, a: Vector3, b: Vector3, r: float, dice: RandomNumberGenerator) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.BACK if absf(up.y) > 0.5 else Vector3.UP).normalized()
	var out := side.cross(up)
	var tone := dice.randf_range(0.72, 1.0)
	var turn := dice.randf() * TAU
	var long := a.distance_to(b)
	var ring := func(i: int) -> Vector3:
		var ang := turn + TAU * i / 8.0
		return side * cos(ang) + out * sin(ang)
	for i in 8:
		for v: Array in [[i, 0], [i + 1, 0], [i, 1], [i + 1, 0], [i + 1, 1], [i, 1]]:
			var d: Vector3 = ring.call(v[0])
			st.set_color(Color(tone, tone, tone))
			st.set_uv(Vector2(v[0] / 8.0, v[1] * long * 0.8 + tone * 7.0))
			st.set_normal(d)
			st.add_vertex((a if v[1] == 0 else b) + d * r * (1.0 if v[1] == 0 else 0.93))
	for end in 2: # o miolo claro nas pontas
		for i in 8:
			for v: Vector3 in ([Vector3.ZERO, ring.call(i + 1), ring.call(i)] if end == 0 else [Vector3.ZERO, ring.call(i), ring.call(i + 1)]):
				st.set_color(Color(1.7, 1.55, 1.25))
				st.set_uv(Vector2(0.5 + v.x * 0.03, 0.5 + v.z * 0.03))
				st.set_normal(-up if end == 0 else up)
				st.add_vertex((a if end == 0 else b) + v * r * (1.0 if end == 0 else 0.93))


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


## Cinza de queimada: flocos que descem devagar e balançam. São poucos, e não custam quase nada.
func _ashfall() -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(13, 4, 13)
	m.direction = Vector3(0.35, -1, 0.15)
	m.spread = 25.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.1
	m.gravity = Vector3.ZERO
	m.angle_min = 0.0
	m.angle_max = 360.0
	m.scale_min = 0.5
	m.scale_max = 1.4
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(0.030, 0.018)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color = Color(0.20, 0.19, 0.18, 0.75)
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = skin
	_rain = GPUParticles3D.new() # acompanha a câmera, como a chuva
	_rain.process_material = m
	_rain.draw_pass_1 = q
	_rain.amount = 170
	_rain.lifetime = 11.0
	_rain.preprocess = 11.0
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-18, -18, -18), Vector3(36, 26, 36))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.name = "cinza"
	_rain.add_to_group("ar")
	add_child(_rain)


## Pingos que estouram no chão em volta de quem joga. Precisa do relevo pronto.
func _splashes() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/respingo.gdshader")
	m.set_shader_parameter("relevo", Relief.texture())
	m.set_shader_parameter("map_min", land().position)
	m.set_shader_parameter("map_size", land().size)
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
