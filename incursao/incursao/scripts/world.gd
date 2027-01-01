class_name World
extends Flora
## O mapa de uma fase: junta terreno e flora ao acampamento, aos objetivos, ao helicóptero, aos
## veículos e aos inimigos. Os lugares vêm do traçado e do acampamento (temas/comum/), e o que há
## neles, da fase e do tema.

const Porte := preload("res://scripts/porte.gd")
const BARRACA := [[Vector3(4.85, 2, 5.45), Vector3(0, 1, 0)]] ## cobre também a barra da lona, em que se tropeçava
## O quanto cada barraca ocupa, para a IA dar a volta.
const TENTS := {"barraca": Vector3(4.85, 2, 5.45), "barraca_domo": Vector3(4.5, 2, 5.1), "barraca_pau": Vector3(3.4, 2, 3.7), "barraca_remendada": Vector3(3.2, 2, 3.0),
	"tenda_lona": Vector3(5.3, 2, 6.3), "alojamento": Vector3(6.9, 2, 6.7), "toldo": Vector3(4.6, 2, 3.3), "barraca_medica": Vector3(5.7, 2, 2.9)}
## Tamanho dos objetos sólidos; os que não estão aqui são só enfeite.
const GEAR := {
	"suprimentos": Vector3(3.2, 1.6, 0.95), "estante": Vector3(1.35, 1.8, 0.62), "estante_lab": Vector3(1.5, 1.9, 0.6),
	"bau_municao": Vector3(1.45, 0.95, 0.80), "caixa_reforcada": Vector3(1.2, 0.85, 0.98), "caixa_metal": Vector3(0.92, 0.62, 0.94),
	"carga": Vector3(2.0, 1.5, 1.5), "beliche": Vector3(2.05, 1.6, 0.98), "beliche_velho": Vector3(2.05, 1.6, 1.1),
	"cama_ferro": Vector3(2.1, 0.62, 0.88), "cama_rustica": Vector3(0.98, 0.45, 1.9), "cama_velha": Vector3(1.8, 0.45, 0.8), "cama_rede": Vector3(1.0, 0.8, 1.2),
}
const FLAT_TOP := ["bau_municao", "caixa_reforcada", "caixa_metal"] ## firmes e de topo reto: dá para passar por cima; estante e beliche, não
const WALLS := [[-12.5, 15.5, 0.45], [12.5, 15.0, -0.45], [-20.5, 1.0, 1.45], [20.5, -3.5, 1.65], [-13.5, -15.5, -0.6], [13.5, -16.0, 0.6], [0.5, 21.0, 0.0], [2.0, -19.5, 0.0]] ## onde pode haver paliçada, em relação ao acampamento
const LANDING := [Vector3(-5.0, 0, -3.0), Vector3(-4.4, 0, -0.6), Vector3(-5.6, 0, 2.0)] ## para onde cada um corre ao descer
const FACING := [1.1, -0.2, 2.4] ## para que lado cada um faz a segurança
const HOVER := 8.0 ## a que altura ele paira para a equipe descer

var hostage: Hostage
const Espelho := preload("res://scripts/espelho.gd")
var espelho: Node ## a mata refletida nas poças da trilha de veículos; nulo onde não há poça
var panos: Panos ## a roupa dos varais e as redes camufladas que o vento mexe
var _guns: Array = [] ## monte de armas dos inimigos
var _brought: Array = [] ## armas longas que a guarnição trouxe
var _looks: Array = [] ## monte de aparências dos inimigos
var fauna: Fauna
var _fire_light: OmniLight3D
var heli: Heli
var _lent: Array[Vehicle] = [] ## os que já trouxeram alguém: longe e largados, voltam para `convoy`
var rio: RioMundo ## o rio navegável, nas fases de barco
var convoy: Array[Vehicle] = [] ## veículos em que os reforços virão, prontos e escondidos: montar na hora engasga


func build() -> void:
	Porte.clear()
	start = START
	_begin()
	_light()
	_ground()
	_river()
	_camp()
	_trees()
	_landmarks()
	_boulders()
	_undergrowth()
	_riverside()
	_backdrop()
	if Rio.on():
		rio = RioMundo.new()
		add_child(rio)
		rio.build(self)
	_hiding_spots()
	_sun_shafts()
	_extraction()
	_vehicles()
	_bake_navigation()
	if CLIMAS[clima].get("falls", "") == "chuva":
		_soak_props()
		_splashes()
	fauna = Fauna.new()
	add_child(fauna)
	fauna.setup(forest)
	_fill_cages()
	panos = Panos.pendura(self)
	espelho = Espelho.poe(self)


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
	var body := _collider(s, at + Vector3.UP * size.y * 0.5, yaw)
	if id not in FLAT_TOP:
		body.set_meta("frouxo", true)
	breaks.add("material", body, at, maxf(size.x, size.z) * 0.5, extra)


## Qualquer coisa de uma planta de acampamento, pelo nome do modelo.
func _place(id: String, at: Vector3, yaw: float) -> void:
	if Campo.has(id):
		_campo(id, at, yaw)
	elif TENTS.has(id):
		_shelter(id, at, yaw, [[TENTS[id], Vector3(0, 1, 0)]], {"cover": at + Vector3.UP * 2.6})
		Game.covers.append(at + Vector3.UP * 2.6)
	else:
		_gear(id, at, yaw)


## Objeto de campo.gd: as caixas de colisão são as da ficha dele, e o material diz como quebra.
func _campo(id: String, at: Vector3, yaw: float) -> Dictionary:
	var size := Campo.reach(id)
	var extra := {"node": _prop(id, at, yaw), "model": id, "tall": size.y, "rest": 0.2 if id == "torre_vigia" else 0.03}
	for part: Array in [["caminho", Game.L_NAV], ["tiro", Game.L_PROP]]:
		var other := Campo.body(id, part[0])
		if other.get_child_count() == 0:
			other.free()
			continue
		other.collision_layer = part[1]
		other.position = at
		other.rotation.y = yaw
		nav.add_child(other)
	var body := Campo.body(id, "solido")
	if body.get_child_count() == 0: # só enfeite
		body.free()
		return {}
	body.collision_layer = Game.L_WORLD
	body.position = at
	body.rotation.y = yaw
	nav.add_child(body)
	if id not in Campo.FIRM:
		body.set_meta("frouxo", true)
	var kind: String = Campo.KIND.get(id, "terra")
	if size.y > 0.75:
		extra.cover = Vector3(at.x, clampf(Campo.girth(id), 0.5, 3.2), at.z)
		Game.covers.append(extra.cover)
	for m in (extra.node as Node3D).find_children("miudo*", "MeshInstance3D", true, false): # some com o corpo quando ele quebra
		extra.get_or_add("extras", []).append(m)
	return breaks.add(kind, body, at, size.x if kind in ["lona", "palhoca"] else clampf(Campo.girth(id), 0.4, 2.5), extra)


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
	for o: Array in site.get("objetos", []):
		_place(o[0], in_camp(Vector2(o[1], o[2])), turned(o[3]))
	for c: Array in site.get("gaiolas", []): # os bichos entram depois, em _fill_cages
		_campo(c[0], in_camp(Vector2(c[1], c[2])), turned(c[3]))
	_clutter()
	for l: Array in site.get("lamps", []): # lampião ou lâmpada de gerador
		_lamp(in_camp(Vector2(l[0], l[1]), l[2]), l[3])
	for s: Array in site.get("smoke", []): # forno de carvão aceso
		var plume := _rising(9, 6.5, 1.5, Color(0.52, 0.50, 0.46, 0.30), 0.9, 0.9)
		plume.position = in_camp(Vector2(s[0], s[1]), 2.0)
		add_child(plume)
	if site.has("command"):
		_command()
	_goal()
	for b: Array in mission.get("barcos", []): # no rio ou na beira dele, no traçado original
		var spot_ := warp(b[1], b[2])
		_campo(b[0], Vector3(spot_.x, maxf(Relief.WATER, Relief.at(spot_.x, spot_.z)), spot_.z), b[3] * float(lay.flip))
	if site.has("mast"):
		_mast(metal)
	_tents_and_stores()


## O que se larga pelo chão de um acampamento: enfeite, sem colisão, fora de rondas, portas e objetivos. Cada fase
## sorteia o seu, então duas com a mesma planta não ficam iguais. Os bancos ficam em volta do fogo.
func _clutter() -> void:
	if not site.has("objetos"):
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 41 + _seed()
	var fire: Vector2 = site.fire
	var turn_ := dice.randf() * TAU
	for k in 3:
		var a := turn_ + k * TAU / 3.0 + dice.randf_range(-0.3, 0.3)
		_loose("banco", fire + Vector2(cos(a), sin(a)) * dice.randf_range(1.9, 2.3), PI / 2 - a, 60.0)
	var busy: Array[Vector3] = [Vector3(fire.x, 2.9, fire.y), Vector3(site.data.x, 1.5, site.data.y)]
	for o: Array in site.objetos + site.get("alvos", []) + site.get("gaiolas", []):
		if o[0] not in ["poca", "rede_camuflada"]:
			busy.append(Vector3(o[1], Campo.girth(o[0]) if Campo.has(o[0]) else 2.6 if TENTS.has(o[0]) else 1.0, o[2]))
	for p: Vector2 in site.depots + site.ammo + site.guards.map(func(g: Array) -> Vector2: return g[0]):
		busy.append(Vector3(p.x, 1.3, p.y))
	for s: Array in site.samples + site.get("crates", []):
		busy.append(Vector3(s[0], 0.9, s[1]))
	for s: Array in site.get("sandbags", []):
		busy.append(Vector3(s[0], 2.0, s[1]))
	var left := 26
	for i in 300:
		if left == 0:
			break
		var a := dice.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * 20.0 * sqrt(dice.randf_range(0.04, 1.0))
		if absf(p.x) < 1.5 and p.y > 0.0 or busy.any(func(b: Vector3) -> bool: return Vector2(b.x - p.x, b.z - p.y).length() < b.y + 0.75):
			continue
		_loose(["toco", "toco", "lixo", "lenha", "trouxas", "lixo", "toco"][left % 7], p, dice.randf() * TAU, 42.0)
		busy.append(Vector3(p.x, 1.6, p.y))
		left -= 1


func _loose(id: String, p: Vector2, yaw: float, far: float) -> void:
	for m: MeshInstance3D in _prop(id, in_camp(p), turned(yaw)).find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = minf(far, m.visibility_range_end) if m.visibility_range_end > 0.0 else far
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A tenda de comando, com a porta para o sul, e a mesa do rádio.
func _command() -> void:
	var lamp := _lamp(in_camp(site.command, 2.2), 7.0)
	_shelter("tenda", in_camp(site.command), turned(0.0), [
		[Vector3(6.8, 2, 0.3), Vector3(0, 1, -3.3)], [Vector3(0.3, 2, 6.8), Vector3(-3.35, 1, 0)], [Vector3(0.3, 2, 6.8), Vector3(3.35, 1, 0)],
		[Vector3(2.6, 2, 0.3), Vector3(-2.1, 1, 3.3)], [Vector3(2.6, 2, 0.3), Vector3(2.1, 1, 3.3)]], {"extras": [lamp]})
	var radio := _prop("mesa_radio", in_camp(site.radio), turned(0.0))
	var table := BoxShape3D.new()
	table.size = Vector3(1.5, 1.2, 0.95)
	breaks.add("mesa", _collider(table, in_camp(site.radio + Vector2(0, -0.3), 0.6), turned(0.0)), in_camp(site.radio), 0.7, {"node": radio, "model": "mesa_radio"})


## Antena de rádio.
func _mast(metal: Material) -> void:
	var mast := BoxShape3D.new()
	mast.size = Vector3(0.5, 9, 0.5)
	var parts := [_mesh(_box_mesh(mast.size), metal, in_camp(site.mast, 4.5))]
	for i in 3:
		parts.append(_mesh(_box_mesh(Vector3(2.4 - i * 0.6, 0.06, 0.06)), metal, in_camp(site.mast, 6.5 + i)))
	var mast_cover := in_camp(site.mast, 0.25)
	Game.covers.append(mast_cover)
	breaks.add("mastro", _collider(mast, in_camp(site.mast, 4.5)), in_camp(site.mast), 0.25, {"nodes": parts, "cover": mast_cover})


func _tents_and_stores() -> void:
	# barracas
	var kinds: Array = mission.get("tents", ["barraca", "barraca", "barraca", "barraca"])
	var n := 0
	for t: Array in site.get("tents", []):
		var spot := in_camp(Vector2(t[0], t[1]), 2.6)
		var kind: String = kinds[n % kinds.size()]
		n += 1
		_shelter(kind, Vector3(spot.x, 0, spot.z), turned(t[2]), [[TENTS[kind], Vector3(0, 1, 0)]], {"cover": spot})
		Game.covers.append(spot)
	for g: Array in mission.get("gear", []) if site.has("tents") else []: # as outras plantas já dizem tudo o que têm
		_gear(g[0], in_camp(Vector2(g[1], g[2])), turned(g[3]))
	# caixas e sacos de areia
	for c: Array in site.get("crates", []):
		_block("caixa", Vector3(1.08, 1.1, 1.08), in_camp(Vector2(c[0], c[1])), turned(c[2]))
	if site.has("stacked"):
		_block("caixa", Vector3(1.08, 1.1, 1.08), in_camp(Vector2(site.stacked[0], site.stacked[1]), 1.08), site.stacked[2], false)
	for b: Array in site.get("sandbags", []):
		_block("sacos", Vector3(3.9, 1.0, 0.8), in_camp(Vector2(b[0], b[1])), turned(b[2]))
	if "defesa" in Missions.goals(mission):
		for b: Array in site.more_bags:
			_block("sacos", Vector3(3.9, 1.0, 0.8), in_camp(Vector2(b[0], b[1])), turned(b[2]))
		_flagpole(in_camp(site.flag), 7.5, Vector2(2.4, 1.68))
	for b: Array in plot.sandbags:
		_block("sacos", Vector3(3.9, 1.0, 0.8), warp(b[0], b[1]), b[2] * float(lay.flip))
	_palisades()
	# fogueira
	var hearth := in_camp(site.fire)
	var pit_prop := _prop("fogueira", hearth)
	var pit := CylinderShape3D.new()
	pit.radius = 0.8
	pit.height = 0.8
	var pit_body := _collider(pit, hearth + Vector3.UP * 0.4)
	breaks.add("fogueira", pit_body, hearth, 0.8, {"node": pit_prop, "model": "fogueira", "extras": [_campfire(hearth + Vector3.UP * 0.1)]})
	# munição
	for a: Vector3 in site.ammo.map(in_camp) + plot.ammo.map(to_map):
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


## Até quatro paliçadas em volta do acampamento, onde não atrapalham barraca, ronda, objetivo nem estrada.
func _palisades() -> void:
	var busy: Array[Vector3] = [] # x, raio, z
	busy.append_array(Game.covers)
	for g: Array in site.guards:
		for q: Vector2 in g:
			var at := in_camp(q)
			busy.append(Vector3(at.x, 0.6, at.z))
	for list: Array in [site.depots, site.ammo, ["data", "fire", "flag", "mast"].filter(func(k: String) -> bool: return site.has(k)).map(func(k: String) -> Vector2: return site[k])]:
		for q: Vector2 in list:
			var at := in_camp(q)
			busy.append(Vector3(at.x, 1.6, at.z))
	for list: Array in [site.samples, site.get("posts", []), site.get("more_bags", [])]:
		for q: Array in list:
			var at := in_camp(Vector2(q[0], q[1]))
			busy.append(Vector3(at.x, 1.4, at.z))
	var left := 4
	for w: Array in WALLS if site.get("palisades", true) else []:
		var at := in_camp(Vector2(w[0], w[1]))
		var yaw := turned(w[2])
		var along := Vector3(cos(yaw), 0, -sin(yaw)) * 1.3
		var free := left > 0 and path_dist(Vector2(at.x, at.z)) > 3.2
		for c in busy:
			for k: float in [-1.0, 0.0, 1.0]:
				free = free and Vector2(c.x - at.x - along.x * k, c.z - at.z - along.z * k).length() > c.y + 1.5
		if free:
			left -= 1
			_block("palicada", PALISADE, at, yaw)
			_slant(PALISADE.x)


var _now := "" ## objetivo que _goal está montando

## O que a missão pede; com mais de um objetivo, tudo já está no lugar desde o começo.
func _goal() -> void:
	for g: String in Missions.goals(mission):
		_now = g
		match g:
			"dados":
				Game.interactables.append({
					"pos": DATA_POS, "radius": 2.2, "time": 3.0, "only": "", "label": Missions.say(g, "label"),
					"action": Game.take_data,
				})
			"combustivel":
				for d: Vector2 in site.depots:
					_depot(in_camp(d))
			"maquinas", "laboratorio":
				for d: Array in site.alvos:
					_target(g, d[0], in_camp(Vector2(d[1], d[2])), turned(d[3]))
			"animais":
				for i in site.gaiolas.size():
					_task(in_camp(Vector2(site.gaiolas[i][1], site.gaiolas[i][2])), 3.2, Missions.say(g, "label"), 1.8)
					Game.tasks[-1].cage = i
			"refem":
				hostage = Hostage.new()
				hostage.position = DATA_POS + Vector3(0, 0.02, -0.2)
				hostage.rotation.y = PI + turned(0.0)
				add_child(hostage)
				Game.interactables.append({"pos": DATA_POS, "radius": 2.0, "time": 2.5, "only": "", "label": Missions.say(g, "label"), "action": hostage.release})
			"escavadeira":
				if g == Missions.goals(mission)[0]:
					Game.phase = Game.Phase.DATA # a marca já diz para onde ir
				_treads()
			"cargas":
				Game.phase = Game.Phase.DATA # já se sabe onde procurar
				for c: Vector3 in CARGOES:
					_gear("carga", Relief.on(c), c.x)
					_task(c, 2.4, Missions.say(g, "label"), 2.5)
			"amostras":
				_task(DATA_POS, 2.0, Missions.say(g, "label"), 2.5)
				for d: Array in site.samples:
					var at := in_camp(Vector2(d[0], d[1]))
					_gear("estante_lab", at, turned(d[2]))
					_task(at, 2.3, Missions.say(g, "label"), 2.5)
				_prop("caixa_metal", DATA_POS + Vector3(1.4, 0, 0.2), 0.4)


# --- gaiolas do tráfico de animais ---------------------------------------------------------

var _cages: Array[Dictionary] = [] ## {who, door, model, at, yaw, task}


## Põe cada bicho no lugar. Quem não veio pela missão também pode abrir: soltar bicho nunca é demais.
func _fill_cages() -> void:
	for i in site.get("gaiolas", []).size():
		var c: Array = site.gaiolas[i]
		var at := in_camp(Vector2(c[1], c[2]))
		var yaw := turned(c[3])
		var how: Dictionary = Campo.CAGES[c[0]]
		var xf := Transform3D(Basis(Vector3.UP, yaw), at)
		var cage := {"who": [] as Array[Bicho], "model": c[0], "at": at, "yaw": yaw, "open": false}
		var wings: bool = Bicho.SPECIES[c[4]].brain == "ave"
		var spots: Array = how.spots if wings else how.floor
		for k in mini(c[5], spots.size()):
			var b := Bicho.new()
			fauna.add_child(b)
			b.setup(c[4], fauna, 300 + i * 10 + k)
			b.lock(xf * (spots[k] as Vector3), yaw + k * 1.9 + 0.6)
			cage.who.append(b)
			fauna.all.append(b)
		for b: Bicho in cage.who:
			b.group = cage.who
		if how.has("door"):
			cage.door = _prop(how.door, xf * (how.hinge as Vector3), yaw)
		_cages.append(cage)
		if "animais" in Missions.goals(mission):
			for t in Game.tasks:
				if t.get("cage", -1) == i:
					t.on_done = open_cage.bind(i)
		else:
			cage.offer = {"pos": at, "radius": 3.2, "time": 1.8, "only": "", "label": Missions.say("animais", "label"), "action": open_cage.bind(i)}
			Game.interactables.append(cage.offer)
	for rec: Dictionary in breaks.recs: # gaiola destruída também solta
		for i in _cages.size():
			if rec.get("model", "") == _cages[i].model and Game.flat_dist(rec.pos, _cages[i].at) < 0.1:
				rec.on_break = _cage_broken.bind(i)


func _cage_broken(i: int) -> void:
	if _cages[i].has("door") and is_instance_valid(_cages[i].door):
		_cages[i].door.visible = false
	if _cages[i].open:
		return
	for t in Game.tasks:
		if t.get("cage", -1) == i:
			Game.task_done.call_deferred(t)
			return
	open_cage(i)


func open_cage(i: int) -> void:
	var cage := _cages[i]
	if cage.open:
		return
	cage.open = true
	if cage.has("offer"):
		Game.interactables.erase(cage.offer)
	var how: Dictionary = Campo.CAGES[cage.model]
	Sfx.play_at("metal" if cage.model == "jaula" else "madeira", cage.at + Vector3.UP, -2.0)
	if cage.has("door"):
		var tw := create_tween()
		if how.has("lift"):
			tw.tween_property(cage.door, "position:y", cage.door.position.y + float(how.lift), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(cage.door, "rotation:y", cage.yaw + float(how.swing), 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for k: int in cage.who.size():
		var b: Bicho = cage.who[k]
		get_tree().create_timer(0.7 + 0.45 * k, false).timeout.connect(func() -> void:
			if is_instance_valid(b):
				b.release(cage.at))


## A marca da esteira no chão, os galhos que a máquina deitou e ela mesma, escondida no fim.
func _treads() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := PackedVector2Array(TREADS)
	for side: float in [-1.15, 1.15]:
		var run := 0.0
		var last: Array = []
		for i in way.size() - 2: # acaba debaixo dela
			var ahead := (way[mini(i + 1, way.size() - 1)] - way[maxi(0, i - 1)]).normalized()
			for k in 3:
				var mid := way[i].lerp(way[i + 1], k / 3.0) + Vector2(-ahead.y, ahead.x) * side
				var row: Array = [run]
				for e: float in [-0.30, 0.30]:
					var q := mid + Vector2(-ahead.y, ahead.x) * e
					row.append(Relief.on(Vector3(q.x, 0, q.y), 0.035))
				if last:
					for v: Array in [[last, 1], [row, 1], [last, 2], [last, 2], [row, 1], [row, 2]]:
						st.set_normal(Vector3.UP)
						st.set_uv(Vector2(float(v[1]) - 1.0, v[0][0]))
						st.add_vertex(v[0][v[1]])
				last = row
				run += way[i].distance_to(way[i + 1]) / 3.0
	var m := ShaderMaterial.new()
	m.shader = Terrain.shade("esteira")
	m.set_shader_parameter("noise_tex", noise_tex)
	_mesh(st.commit(), m, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# mudas deitadas para o lado em que ela foi
	var dice := RandomNumberGenerator.new()
	dice.seed = 22 + _seed()
	var list: Array[Transform3D] = []
	for i in range(1, way.size() - 3):
		if dice.randf() < 0.55:
			var ahead := way[i + 1] - way[i]
			var q := way[i] + Vector2(-ahead.y, ahead.x).normalized() * dice.randf_range(1.7, 2.6) * (1.0 if dice.randf() < 0.5 else -1.0)
			var s := dice.randf_range(0.45, 0.8)
			var b := Basis(Vector3.UP, atan2(-ahead.y, ahead.x) + dice.randf_range(-0.7, 0.7)) * Basis(Vector3.BACK, -1.40)
			list.append(Transform3D(b * Basis.from_scale(Vector3(s, s, s)), Relief.on(Vector3(q.x, 0, q.y), 0.12)))
	_scatter(_sapling(9), _photo_leaf("ramo_a", Color(1.05, 0.98, 0.62), Color(0.20, 0.19, 0.07), 0.01), list, 50.0, false)
	var last_way := way[-1] - way[-4]
	Game.machine = Machine.new()
	Game.machine.transform = Transform3D(Basis(Vector3.UP, atan2(-last_way.x, -last_way.y)), Relief.on(Vector3(way[-1].x, 0, way[-1].y)))
	add_child(Game.machine)


func _task(at: Vector3, radius: float, label: String, secs: float) -> void:
	var t := {"pos": at, "done": false, "goal": _now}
	Game.tasks.append(t)
	Game.interactables.append({"pos": at, "radius": radius, "time": secs, "only": "", "label": label, "action": Game.task_done.bind(t)})


## Tambores ou contêineres (chave `tanks`) de combustível: explodem todos juntos, com a carga ou com tiro.
func _depot(pos: Vector3) -> void:
	var depot := _bomb("combustivel", pos)
	var totes: bool = mission.get("tanks", "") == "conteiner" # contêineres de mil litros, como na beira dos garimpos grandes
	for i in 2 if totes else 5:
		var at := pos + (Vector3(-0.68 + i * 1.36, 0, 0.06 * i) if totes else Vector3(cos(i * 1.257), 0, sin(i * 1.257)) * (0.72 if i else 0.0))
		var kind := "conteiner" if totes else "barril"
		var s := BoxShape3D.new()
		s.size = TOTE if totes else Vector3(0.60, 0.90, 0.60)
		var rec := breaks.add(kind, _collider(s, at + Vector3.UP * s.size.y * 0.5), at, s.size.x * 0.5, {"node": _prop(kind, at, 0.0 if totes else i * 1.1), "model": kind})
		rec.on_break = func() -> void: _blow.call_deferred(depot)
		depot.recs.append(rec)
	Game.covers.append(Vector3(pos.x, 1.1, pos.z))


## Máquina do garimpo ou fornalha do laboratório: queima com a carga ou com tiro.
func _target(goal: String, id: String, pos: Vector3, yaw: float) -> void:
	var depot := _bomb(goal, pos)
	var rec := _campo(id, pos, yaw)
	rec.on_break = func() -> void: _blow.call_deferred(depot)
	depot.recs.append(rec)
	if id == "motobomba": # ouve-se de longe, e para quando ela queima
		rec.get_or_add("extras", []).append(_engine(pos))
	depot.offer.radius = maxf(2.6, Campo.girth(id) + 1.3)


## Motor a diesel trabalhando parado.
func _engine(pos: Vector3) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://sons/jipe_lenta_1.ogg").duplicate()
	p.stream.loop = true
	p.pitch_scale = 0.82 + fposmod(pos.x * 0.37, 0.14) # cada uma no seu giro
	p.unit_size = 9.0
	p.max_distance = 75.0
	p.volume_db = -3.0
	p.position = pos + Vector3.UP * 0.8
	p.autoplay = true
	add_child(p)
	return p


## Algo em que se arma uma carga de oito segundos.
func _bomb(goal: String, pos: Vector3) -> Dictionary:
	var depot := {"pos": pos, "burnt": false, "armed": false, "recs": [], "goal": goal}
	Game.depots.append(depot)
	depot.offer = {"pos": pos, "radius": 2.6, "time": 2.0, "only": "", "label": Missions.say(goal, "label"), "action": func() -> void:
		depot.armed = true
		Game.say("Carga armada: 8 segundos. Afastem-se!", 4.0)
		for t in 8: # apita cada vez mais perto
			get_tree().create_timer(float(t), false).timeout.connect(func() -> void:
				if not depot.burnt:
					Sfx.play_at("click", pos, 2.0 + t))
		get_tree().create_timer(8.0, false).timeout.connect(_blow.bind(depot))}
	Game.interactables.append(depot.offer)
	return depot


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
	Game.depot_burnt(depot.goal)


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


func _process(delta: float) -> void:
	super(delta)
	_swap_lods()
	RenderingServer.global_shader_parameter_set("ceu_anda", fmod(Time.get_ticks_msec() * 0.001 * float(CLIMAS[clima].wind), 1000.0))
	if _rain and Game.camera:
		_rain.global_position = Game.camera.eye() + Vector3.UP * 9.0 + Game.camera.look_dir() * 5.0
	if _drops and Game.camera:
		_drops.global_position = Game.camera.eye() + Game.camera.look_dir() * 6.0
	if _fire_light and is_instance_valid(_fire_light):
		var t := Time.get_ticks_msec() * 0.001
		_fire_light.light_energy = 2.3 + 0.45 * sin(t * 11.0) * sin(t * 7.3) + 0.3 * sin(t * 23.0)


func _resupply() -> void:
	for o in Game.squad:
		o.refill()
	Sfx.play("click")
	Game.say("Munição reposta para toda a equipe.", 2.5)


func _extraction() -> void:
	EXTRACTION = Relief.on(EXTRACTION) # na beira da estrada, a clareira acompanha o morro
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


## Traz o helicóptero até a clareira de extração, com a porta virada para o rastro.
func call_heli(secs: float) -> void:
	var last: Vector2 = PATHS[2][-2] # penúltimo ponto do rastro que leva à clareira
	var to := (Vector3(last.x, 0, last.y) - EXTRACTION).normalized()
	_heli().arrive(Vector3(EXTRACTION.x, Vehicle.height(EXTRACTION), EXTRACTION.z), atan2(to.z, -to.x), Vector3(70.0 * float(lay.flip), 42, 72), secs)


func _heli() -> Heli:
	heli = Heli.new()
	Game.heli = heli
	add_child(heli)
	return heli


## Chegada: vista de fora, o helicóptero vem por cima da mata e paira, porque não há onde pousar; a
## equipe desce pelas cordas, afasta-se e faz a segurança, e ele solta as cordas e vai embora.
func insertion() -> void:
	if mission.get("barco", "") in ["ida", "ida_volta"]:
		await _cast_off()
		return
	Game.flying = true
	var h := _heli()
	h.arrive(START, 0.0, Vector3(minf(76.0, 88.0 - START.x), 24, -4), 11.0, HOVER) # por cima da mata, com a porta virada para a câmera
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
		await _pause(0.4) # o primeiro ainda leva dois segundos até a porta
	for o: Array in [[0, 1, 1.2], [1, 0, 1.6], [2, 1, 0.0]]: # quem, por qual corda, e quanto espera o próximo
		if not Game.skip:
			h.rope_down(Game.squad[o[0]], o[1], START + LANDING[o[0]], FACING[o[0]])
			await _pause(o[2])
	while not Game.skip and Game.squad.any(func(o: Operative) -> bool: return o.mount != null):
		await get_tree().physics_frame
	await _pause(0.2)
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
	Falas.radio("posto" if Missions.goals(mission)[0] == "defesa" else "terra")
	await _pause(1.4)
	for o in Game.squad: # a segurança acaba quando ele vai embora
		o._march = Vector3.INF
		o.hold_pos = Vector3.INF


## Chegada pelo rio: o helicóptero já deixou a equipe no porto de apoio e vai embora; ela está a bordo, encostada.
func _cast_off() -> void:
	Game.flying = true
	var boat := rio.ours
	var h := _heli()
	var side := boat.global_basis.x * (1.0 if boat.global_basis.x.dot(Vector3(Rio.ports.sul.dir.x, 0, Rio.ports.sul.dir.y)) < 0.0 else -1.0)
	var over := boat.global_position + side * 16.0
	h.arrive(over, 0.0, Vector3.ZERO, 1.0, 11.0) # já no ar, pairando: sai em seguida
	h.global_position = over + Vector3.UP * 11.0
	h.depart(Vector3(-60.0 * float(lay.flip), 44, 60), 9.5)
	Falas.radio("terra")
	# de dentro do rio, rente à água: a lancha encostada, e o helicóptero passando por cima da mata
	var film := Camera3D.new()
	film.fov = 58.0
	film.far = 260.0
	add_child(film)
	var from := boat.global_position - side * 11.0 + boat.forward() * 8.5 + Vector3.UP * 1.7
	film.look_at_from_position(from, boat.global_position + Vector3.UP * 5.2)
	film.make_current()
	var t := 0.0
	while t < 5.0 and not Game.skip:
		await get_tree().physics_frame
		if not get_tree().paused:
			t += 1.0 / 60.0
			film.look_at_from_position(from + boat.forward() * t * 0.45 + Vector3.UP * t * 0.12, boat.global_position + Vector3.UP * (5.2 - t * 0.75))
	film.queue_free()
	boat.start_engine()
	Game.camera.yaw = boat._yaw
	Game.camera.pitch = -0.14
	Game.camera.cam.make_current()
	Game.camera.snap()
	Game.flying = false
	Game.skip = false
	Boat.teach("piloto")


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


var _marks_: TireMarks


## As marcas de pneu do lugar, criadas quando o primeiro veículo anda.
func marks() -> TireMarks:
	if _marks_ == null:
		_marks_ = TireMarks.new()
		add_child(_marks_)
	return _marks_


## Em que se pisa ali, para o som do passo: terra batida, folha seca, tábua ou piso duro.
func floor_of(p: Vector3) -> String:
	if Relief.grid and p.y > Relief.at(p.x, p.z) + 0.25: # ponte
		return "tabua"
	if ROADS and road_at(Vector2(p.x, p.z)).z < 2.4:
		return "terra"
	var open := path_dist(Vector2(p.x, p.z)) < 0.3 or Game.flat_dist(p, CAMP) < CAMP_R or Game.flat_dist(p, EXTRACTION) < EXTRACTION_R
	return "terra" if open else "folha"


func _pause(secs: float) -> void:
	var left := secs
	while left > 0.0 and not Game.skip:
		await get_tree().physics_frame
		if not get_tree().paused:
			left -= 1.0 / 60.0


## Decolagem com todos a bordo: vista do chão, depois da porta (ou de fora, com `second` 2).
func take_off() -> void:
	Falas.radio("decola", 1.0)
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


func _vehicles() -> void:
	for p: Array in PARKED:
		park(p[0], p[1], p[2])
		var s := BoxShape3D.new() # a IA dá a volta em quem está estacionado
		s.size = Vector3(1.9, 1.6, 3.8) if Vehicle.SPEC[p[0]].has("car") else Vector3(0.9, 1.4, 2.1)
		_collider(s, Relief.on(p[1], 0.7), p[2], Game.L_NAV)


	for k: String in mission.get("convoy", Themes.now.convoy):
		var v := Vehicle.new()
		v.setup(k, START, 0.0)
		add_child(v)
		v.visible = false
		v.process_mode = Node.PROCESS_MODE_DISABLED
		convoy.append(v)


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
	var high := Relief.top() + 3.0 if plot.has("swell") else 7.0 # os morros do mapa comprido passam dos 7 m do original
	nm.filter_baking_aabb = AABB(Vector3(-HALF_X + 2, -1.0 if flat else -2.6, NORTH + 2), Vector3(HALF_X * 2 - 4, 3.0 if flat else high + 2.6, SOUTH - NORTH - 4))
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)
	_drop_islands(nm)
	if not flat:
		_split_river(nm)


## Tira os pedaços de chão sem saída, como o de dentro de uma barraca fechada. Quem encostava na lona estava mais
## perto do lado de dentro, e o caminho dele acabava ali: companheiros e inimigos ficavam presos.
const ISLAND := 45.0 ## m²: menor que isto e sem ligação com o resto, sai

static func _drop_islands(nm: NavigationMesh) -> void:
	var vs := nm.get_vertices()
	var root: Array[int] = []
	var at := {} ## ponto -> um polígono que o usa
	var find := func(i: int) -> int:
		while root[i] != i:
			root[i] = root[root[i]]
			i = root[i]
		return i
	for i in nm.get_polygon_count():
		root.append(i)
		for k in nm.get_polygon(i):
			var key := Vector3i((vs[k] * 20.0).round())
			if at.has(key):
				root[find.call(i)] = find.call(at[key])
			else:
				at[key] = i
	var area := {}
	for i in root.size():
		var poly := nm.get_polygon(i)
		var sum := 0.0
		for k in range(2, poly.size()):
			sum += (vs[poly[k - 1]] - vs[poly[0]]).cross(vs[poly[k]] - vs[poly[0]]).length() * 0.5
		var r: int = find.call(i)
		area[r] = area.get(r, 0.0) + sum
	var keep: Array[PackedInt32Array] = []
	for i in root.size():
		if area[find.call(i)] >= ISLAND:
			keep.append(nm.get_polygon(i))
	if keep.is_empty() or keep.size() == root.size():
		return
	nm.clear_polygons()
	for poly in keep:
		nm.add_polygon(poly)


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
		if mid.z > Rio.north and Rio.depth(mid) > Rio.WADE - 0.1 and Rio.deck(mid) == -INF: # no rio navegável, só o raso
			continue
		(deep if mid.y < Relief.WATER + 0.25 and Relief.at(mid.x, mid.z) < Relief.WATER - 0.15 else dry).add_polygon(poly)
	nav.navigation_mesh = dry
	river = NavigationRegion3D.new()
	river.travel_cost = 3.0
	river.navigation_mesh = deep
	add_child(river)


func spawn_enemy(pos: Vector3, route: Array[Vector3], gun := "", look := "") -> Enemy:
	var e := Enemy.new()
	e.gun = gun
	if _looks.is_empty(): # ninguém se repete até acabarem todas
		_looks = (_known if _known else Themes.now.foes).duplicate()
		_looks.shuffle()
	e.look = look if look else String(_looks.pop_back())
	if look == "":
		e.porte = _porte(e.look)
	e.route = route
	e.position = Vector3(pos.x, maxf(pos.y, Relief.at(pos.x, pos.z) + 0.02), pos.z)
	add_child(e)
	Game.enemies.append(e)
	return e


## O porte do próximo inimigo com esta aparência: vão se revezando. Depois da guarnição, só os que já estão prontos.
func _porte(id: String) -> String:
	var cast: Array = Porte.CAST.get(id, ["padrao"])
	var n: int = _turn.get(id, absi(hash([mission.get("seed", 0), id])))
	for k in cast.size():
		var p: String = cast[(n + k) % cast.size()]
		if _known.is_empty() or Porte.ready(id, p):
			_turn[id] = n + k + 1
			return p
	return "padrao"


## Munição deixada por um inimigo abatido: um anel no chão e um facho de luz que passa do mato, para ser vista de longe.
## O ícone na tela é de `Hud._ammo`, e as marcas no mapa, de `FieldMap._marks`.
func drop_ammo(pos: Vector3) -> void:
	var d := Node3D.new()
	d.position = pos + Basis(Vector3.UP, rng.randf() * TAU) * Vector3(0.7, 0, 0)
	d.position.y = maxf(Ragdoll.ground(d.position), Relief.WATER - 0.05 if Relief.grid and Relief.at(d.position.x, d.position.z) < Relief.WATER else -INF) # na água, o anel boia
	d.basis = Relief.lean(d.position) * Basis(Vector3.UP, rng.randf() * TAU)
	add_child(d)
	for i in 2:
		_mesh(_box_mesh(Vector3(0.07, 0.05, 0.2)), mat(Color(0.30, 0.25, 0.19)), Vector3(i * 0.09 - 0.045, 0.03, i * 0.04), Vector3(0, i * 0.35, 0), d)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.95, 0.67, 0.13)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.42
	ring.rings = 24
	ring.ring_segments = 4
	_mesh(ring, glow, Vector3(0, 0.03, 0), Vector3.ZERO, d).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam := MeshInstance3D.new()
	beam.mesh = beam_mesh(Color(1.0, 0.66, 0.16, 0.6))
	beam.position.y = beam.mesh.size.y * 0.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.add_child(beam)
	beam.global_basis = Basis.IDENTITY # em pé, mesmo na ladeira
	Game.ammo_drops.append(d)


static var _beams := {}


## O facho é o mesmo para todas: claro embaixo e no meio, some para cima e para os lados.
static func beam_mesh(c: Color, size := Vector2(0.55, 2.6)) -> QuadMesh:
	if _beams.has(c):
		return _beams[c]
	var im := Image.create_empty(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 32:
			var side := 1.0 - absf(x - 15.5) / 15.5
			im.set_pixel(x, y, Color(1, 1, 1, pow(side, 1.8) * pow(y / 63.0, 1.3)))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.disable_fog = true
	m.texture_repeat = false # senão a base clara vaza para o topo
	m.albedo_color = c
	m.albedo_texture = ImageTexture.create_from_image(im)
	var q := QuadMesh.new()
	q.size = size
	q.material = m
	_beams[c] = q
	return q


## Próxima arma longa do monte embaralhado; a padrão dos inimigos ("") vai no meio. Quem chega depois da
## guarnição usa só o que ela já trouxe: abrir um modelo de arma no meio da luta engasga.
func _draw_gun() -> String:
	if _guns.is_empty():
		_guns = _brought.duplicate() if _brought.size() > 3 else Arsenal.long_guns() + [""]
		_guns.shuffle()
	return _guns.pop_back()


## Rondas do traçado, guardas do acampamento e, para completar o número que a fase e a dificuldade
## pedem, as rondas da fase (`posts`) e as de `extra`. Com menos gente, saem primeiro as de `thin`.
func spawn_garrison() -> void:
	var goals := Missions.goals(mission)
	var want := Missions.foes(mission)
	var out: int = plot.routes.size()
	var routes: Array = plot.routes.map(func(l: Array) -> Array: return l.map(to_map)) + site.guards.map(func(l: Array) -> Array: return l.map(in_camp))
	var more: Array = mission.get("posts", []) + plot.extra
	var picks: Array = range(routes.size())
	if "defesa" in goals: # o posto é amigo: inimigos, só na mata em volta
		_friends()
		picks = range(out)
		more = plot.defense.map(func(k: int) -> Array: return plot.extra[k])
	for t: int in plot.thin:
		if picks.size() > want:
			picks.erase(t)
	routes.append_array(more.map(func(l: Array) -> Array: return l.map(to_map)))
	var elite := {}
	if mission.get("level", 1) >= 3: # nas fases difíceis, mercenários guardam o acampamento
		for k: int in site.elite:
			elite[out + k] = Themes.now.elite[site.elite[k]]
		for k: int in plot.elite:
			elite[out + site.guards.size() + k] = Themes.now.elite[plot.elite[k]]
	# cada partida sorteia quem usa o quê, sem repetir arma longa; parte da guarda
	# do acampamento leva só pistola
	var sidearms := Arsenal.PISTOLS.duplicate()
	sidearms.shuffle()
	var first := out + site.guards.size() as int
	for i: int in picks + range(first, first + clampi(want - picks.size(), 0, more.size())):
		var list: Array[Vector3] = []
		list.assign(routes[i])
		if "chefe" in goals and i == out + site.boss:
			var who: Dictionary = Themes.join(Themes.now.boss, mission.get("boss", {}))
			var walk: Array[Vector3] = [list[0]]
			for p: Vector2 in site.boss_walk:
				walk.append(in_camp(p))
			var boss := spawn_enemy(list[0], walk, who.gun, who.look)
			boss.crown()
			Game.boss = boss
			continue
		if elite.has(i):
			_looks.erase(elite[i])
			var e := spawn_enemy(list[0], list, ["mk18", "m16", "spas12", "m4"][i % 4], elite[i])
			e.hp = 105.0
			e.max_hp = 105.0
			continue
		spawn_enemy(list[0], list, sidearms.pop_back() if i - out in site.sidearms else _draw_gun())
	for e in Game.enemies:
		if e.gun not in _brought and (e.gun == "" or e.gun in Arsenal.long_guns()):
			_brought.append(e.gun)
	if rio:
		rio.garrison()
	_guns = []
	_warm()


## Caminho de um comboio até perto do acampamento, um ponto por metro; vazio se a equipe o veria surgir.
## Onde há estrada, vem por ela; nos mapas curtos, pelo rastro do sul ou pelo da clareira de extração.
func _way_in() -> PackedVector3Array:
	var ways := []
	if ROADS:
		ways.append(ROADS[0].slice(-4) + PATHS[0].slice(1))
	else:
		var back: Array = PATHS[-1].duplicate() # o último rastro sai sempre do acampamento para o nordeste
		back.reverse()
		ways = [PATHS[0], back]
	ways.shuffle()
	for line: Array in ways:
		var out := PackedVector3Array()
		for i in line.size() - 1:
			var n := maxi(1, roundi(line[i].distance_to(line[i + 1])))
			for k in n:
				var p: Vector2 = line[i].lerp(line[i + 1], float(k) / n)
				out.append(Vector3(p.x, 0, p.y))
		var last := out.size()
		for i in out.size():
			var gap := Game.flat_dist(out[i], CAMP)
			if gap < CAMP_R - 2.0:
				last = i
				break
			if gap < CAMP_R + 8.0 and Game.covers.any(func(c: Vector3) -> bool: return Vector2(c.x - out[i].x, c.z - out[i].z).length() < c.y + 1.2):
				last = maxi(0, i - 4) # barricada na beira: a folga é a da freada
				break
		out = out.slice(0, last)
		for v in Game.vehicles: # algum parado no caminho: começa depois dele ou acaba antes
			for i in range(out.size() - 1, -1, -1):
				if Game.flat_dist(out[i], v.global_position) < 3.2:
					out = out.slice(i + 6) if i < out.size() / 2 else out.slice(0, maxi(0, i - 8))
					break
		if out.size() < 30:
			continue
		var from := Relief.on(out[0], 1.2)
		if Game.squad.all(func(o: Operative) -> bool: return Game.flat_dist(o.global_position, from) > 42.0) and not Game.can_see(Game.player.head(), from):
			return out
	return PackedVector3Array()


## Até `n` inimigos chegam em até `most` veículos do comboio, em fila. Devolve quem veio.
func ride_in(n: int, most := 9, way := PackedVector3Array()) -> Array[Enemy]:
	var out: Array[Enemy] = []
	if convoy.is_empty() or n <= 0:
		return out
	if way.is_empty():
		way = _way_in()
	if way.is_empty():
		return out
	var line: Array[Vehicle] = []
	var room := 0
	while convoy and line.size() < most and room < n:
		line.append(convoy.pop_front())
		room += line[-1].seats.size()
	for k in line.size():
		var v := line[k]
		v.visible = true
		v.process_mode = Node.PROCESS_MODE_INHERIT
		v.ride_in(way, (line.size() - 1 - k) * 7, line[k - 1] if k else null)
		Game.vehicles.append(v)
		_lent.append(v)
		for i in v.seats.size():
			if out.size() == n:
				break
			var e := spawn_enemy(v.global_position, [World.CAMP] as Array[Vector3], _draw_gun())
			e.hunter = true
			e.alert(Game.player.global_position)
			v.mount(e, i, true)
			out.append(e)
	return out


## Devolve se alguém veio dirigindo; quem não coube nos veículos vem a pé.
func spawn_reinforcements() -> bool:
	var riding := ride_in(Missions.level().backup).size()
	var far: Array[Vector3] = []
	far.assign(plot.backup.map(to_map))
	far.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return Game.flat_dist(a, Game.player.global_position) > Game.flat_dist(b, Game.player.global_position))
	for i: int in int(Missions.level().backup) - riding:
		var p := far[i % 2] + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
		p = Game.on_nav(p)
		var e := spawn_enemy(p, [World.CAMP] as Array[Vector3], _draw_gun())
		e.hunter = true
		e.alert(Game.player.global_position)
	return riding > 0


# --- a caçada: quem não para de chegar até a equipe alcançar a clareira ------------------------

## Um inimigo a mais, já sabendo para que lado a equipe foi.
func hunter(at: Vector3) -> Enemy:
	var tough: bool = mission.get("level", 1) >= 4 and rng.randf() < 0.3
	var e := spawn_enemy(at, [World.CAMP] as Array[Vector3], _draw_gun(), Themes.now.elite[rng.randi() % Themes.now.elite.size()] if tough else "")
	if tough:
		e.hp = 105.0
		e.max_hp = 105.0
	e.hunter = true
	e.apart = true
	e.alert(Game.player.global_position)
	return e


## De onde sai a próxima onda: em grupos de até três, cada um de um lado, para não virem todos juntos.
func hunt_spots(n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var firsts: Array[Vector3] = []
	while out.size() < n:
		var more := _hunt_group(mini(3, n - out.size()), firsts)
		if more.is_empty(): # sem outro canto escondido: o resto vem depois
			break
		firsts.append(more[0])
		out.append_array(more)
	return out


## Um grupo a uns 50 m, por trás de quem foge ou de lado, nunca à vista e longe dos outros grupos (`far_from`).
func _hunt_group(n: int, far_from: Array[Vector3]) -> Array[Vector3]:
	var me := Game.player.global_position
	var out: Array[Vector3] = []
	var to := (EXTRACTION if Game.phase == Game.Phase.EXTRACT else CAMP) - me
	var ahead := atan2(to.x, to.z)
	for k in 24:
		var turn := rng.randf_range(1.3, PI) if Game.phase == Game.Phase.EXTRACT else rng.randf_range(0.6, PI)
		var a := ahead + turn * (1.0 if rng.randf() < 0.5 else -1.0)
		var p := me + Vector3(sin(a), 0, cos(a)) * rng.randf_range(44.0, 60.0)
		if absf(p.x) > HALF_X - 8.0 or p.z < NORTH + 8.0 or p.z > SOUTH - 8.0 or absf(p.z - 10.0) < 8.0 or p.z > Rio.north and Rio.inside(Vector2(p.x, p.z)) > -3.0 or Game.flat_dist(p, EXTRACTION) < EXTRACTION_R + 6.0:
			continue
		p = Game.on_nav(p)
		if not unseen(p, 38.0) or far_from.any(func(o: Vector3) -> bool: return Game.flat_dist(o, p) < (18.0 if k < 16 else 10.0)):
			continue
		var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, p, Game.on_nav(me), true)
		if path.is_empty() or Game.flat_dist(path[-1], me) > 4.0: # uma ilha no meio das pedras
			continue
		var turn_ := rng.randf() * TAU
		for i in n: # em volta do ponto, a uns 5 m um do outro
			var q := Game.on_nav(p + Vector3(cos(turn_ + i * TAU / 3.0), 0, sin(turn_ + i * TAU / 3.0)) * rng.randf_range(2.6, 3.6))
			out.append(q if Game.flat_dist(q, p) < 6.0 and unseen(q, 38.0) else p)
		return out
	return out


## Pode surgir ali sem ninguém ver? Longe de todos e fora do quadro, ou com algo na frente.
func unseen(p: Vector3, far: float) -> bool:
	if Game.squad.any(func(o: Operative) -> bool: return o.active() and Game.flat_dist(o.global_position, p) < far):
		return false
	var eye := Game.camera.eye()
	var d := p + Vector3.UP * 1.2 - eye
	return d.length() > 95.0 or d.normalized().dot(Game.camera.look_dir()) < 0.35 or not Game.can_see(eye, p + Vector3.UP * 1.2) and not Game.can_see(eye, p + Vector3.UP * 1.9)


## Na estrada, a perseguição vem de motor: por trás e, uma vez em cada três, também pela frente. Devolve quantos.
func chase(n: int, turn: int) -> int:
	if rio and Game.player.mount is Boat:
		return rio.chase(n, turn)
	if ROADS.is_empty() or convoy.is_empty():
		return 0
	var line := Road.line
	var at := 0
	var gap := INF
	var me := Vector2(Game.player.global_position.x, Game.player.global_position.z)
	for i in range(0, line.size(), 4):
		if line[i].distance_to(me) < gap:
			gap = line[i].distance_to(me)
			at = i
	if gap > 16.0:
		return 0
	# a trilha vai da chegada, ao sul, até o rastro: quem foge para o sul os tem no fim da linha
	var step := -1 if turn % 3 != 2 else 1
	if Game.phase != Game.Phase.EXTRACT or EXTRACTION.z < me.y:
		step = 1
	var from := -1
	for back in range(75, 150, 6): # o primeiro ponto, dali para trás, que uma curva ou um morro esconde
		var here := at - step * int(back / Road.STEP)
		if here < 0 or here >= line.size():
			break
		var hidden := true
		for more: int in [0, 9]: # o segundo veículo sai na frente do primeiro
			var p := line[here + step * int(more / Road.STEP)]
			hidden = hidden and unseen(Vector3(p.x, Relief.at(p.x, p.y), p.y), 55.0)
		if hidden:
			from = here
			break
	if from < 0:
		return 0
	var way := PackedVector3Array()
	var each := step * int(1.0 / Road.STEP)
	var i := from
	while i >= 0 and i < line.size() and way.size() < 700:
		way.append(Vector3(line[i].x, 0, line[i].y))
		i += each
	var came := ride_in(n, 2, way)
	for e in came:
		e.apart = true
	return came.size()


## Some com o que ficou para trás: perseguidor que se perdeu, corpo velho e veículo largado, longe e fora da vista.
func tidy() -> void:
	if rio:
		rio.tidy()
	var gone := func(p: Vector3, far: float) -> bool: return unseen(p, far)
	for v in _lent.duplicate():
		if v.seats.count(null) == v.seats.size() and v.collision_layer != 0 and gone.call(v.global_position, 90.0):
			_lent.erase(v)
			Game.vehicles.erase(v)
			v.visible = false
			v.process_mode = Node.PROCESS_MODE_DISABLED
			convoy.append(v)
	var bodies := Game.enemies.filter(func(e: Enemy) -> bool: return e.dead)
	var spare := bodies.size() - 14
	for e: Enemy in bodies:
		if spare > 0 and gone.call(e.global_position, 32.0):
			spare -= 1
			Game.enemies.erase(e)
			e.queue_free()
	for e: Enemy in Game.enemies.duplicate():
		if e.hunter and not e.dead and e.mount == null and e.target == null and gone.call(e.global_position, 95.0):
			Game.enemies.erase(e)
			e.queue_free()
	while Game.ammo_drops.size() > 24:
		(Game.ammo_drops.pop_front() as Node3D).queue_free()


## Mastro com a bandeira, de 12 m e 4,5 por 3,15 m na base e menor no posto, na adriça, e a base de concreto caiado.
## Mastro com a bandeira do tema e, se houver, outra um pouco menor logo abaixo (`below`): a do estado.
func _flagpole(pole: Vector3, TOP := 12.0, SIZE := Vector2(4.5, 3.15), below := "") -> void:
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
	_flag = _cloth(Themes.now.flag, SIZE, pole + Vector3(0.13, TOP - 0.25, 0))
	if below:
		var pic: Texture2D = load(below)
		var wide := SIZE.x * 0.84
		_cloth(below, Vector2(wide, wide * pic.get_height() / pic.get_width()), pole + Vector3(0.13, TOP - 0.25 - SIZE.y - 0.62, 0), 4.7)


## Um pano ao vento, preso pelo canto de cima em `at`. `late` atrasa as ondas, para dois não baterem juntos.
func _cloth(picture: String, size: Vector2, at: Vector3, late := 0.0) -> MeshInstance3D:
	var cloth := PlaneMesh.new()
	cloth.size = size
	cloth.subdivide_width = 63
	cloth.subdivide_depth = 31
	cloth.orientation = PlaneMesh.FACE_Z
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/bandeira.gdshader")
	skin.set_shader_parameter("pano", load(picture))
	skin.set_shader_parameter("tamanho", size)
	skin.set_shader_parameter("atraso", late)
	var n := _mesh(cloth, skin, at) # o shader mede do canto de cima do mastro
	n.custom_aabb = AABB(Vector3(0, -size.y - 0.8, -0.8), Vector3(size.x, size.y + 1.2, 1.6))
	return n


# --- o posto amigo ------------------------------------------------------------------

var _flag: MeshInstance3D
var posts := [] ## [lugar atrás da barricada, rumo para fora] de cada defensor


## Barricadas nos lados que faltam, a bandeira e os soldados que seguram o posto até a equipe chegar.
func _friends() -> void:
	posts = []
	for p: Array in site.posts:
		var at := in_camp(Vector2(p[0], p[1]))
		var out := at - CAMP
		posts.append([at, atan2(-out.x, -out.z)])
	var team: Array = mission.get("friends", ["Sargento", "Socorrista", "Soldado", "Soldado", "Soldado", "Soldado"])
	for i in team.size():
		var a := Ally.new()
		a.title = team[i]
		a.medic = team[i].begins_with("Socorrista")
		a.look = Themes.now.staff.officer if i == 0 else Themes.now.staff.soldier
		a.gun = ["mk18", "m4", "m16", "m4", "fal", "m16"][i % 6]
		a.post = [0, 4, 1, 2, 3, 5, 6, 7][i % 8]
		a.position = (posts[a.post][0] as Vector3) + Vector3.UP * 0.05
		Game.allies.append(a)
		add_child(a)


## Uma onda contra o posto, de dois lados que mudam a cada vez.
func send_wave(count: int, wave: int) -> Array[Enemy]:
	var gates: Array = plot.gates.map(to_map)
	var out: Array[Enemy] = []
	if wave > 1: # da segunda em diante, parte deles chega dirigindo
		out = ride_in(count / 2, 2 if wave == 2 else 9)
	for i in count - out.size():
		var from: Vector3 = gates[(wave * 2 + i % (2 if wave < 3 else 3)) % gates.size()]
		var p := Game.on_nav(from + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)))
		Game.rush.append([p, Themes.now.elite[0] if wave == 3 and i % 4 == 0 else ""])
	return out


func attacker(at: Vector3, look: String) -> Enemy:
	var e := spawn_enemy(at, [World.CAMP] as Array[Vector3], _draw_gun(), look)
	e.hunter = true
	e.alert(e._quarry())
	return e


## Quem chega depois da guarnição só usa corpos que já estão abertos: abrir um no meio da luta para o jogo por
## uns 200 ms. Se a guarnição é pequena, abre mais alguns agora, para não virem todos iguais.
func _warm() -> void:
	for e in Game.enemies:
		if e.look not in _known:
			_known.append(e.look)
	var more: Array = [Themes.now.elite[0]] if mission.has("waves") else []
	var rest: Array = Themes.now.foes.duplicate()
	rest.shuffle()
	for id: String in more + rest:
		if id not in _known and (_known.size() < 10 or id in more):
			_known.append(id)
			var r := Rig.new()
			r.porte = Porte.CAST.get(id, ["padrao"])[0]
			add_child(r)
			r.setup(id)
			r.queue_free()
	_kept = _known.map(func(id: String) -> Resource: return load("res://models/corpo_%s.glb" % id))
	_looks = []


var _turn := {} ## de cada aparência, a vez do próximo porte
var _known: Array = [] ## corpos de inimigo já abertos
var _kept: Array = [] ## e os arquivos deles, que sem isto seriam soltos quando o último morresse


## Repõe a munição do posto entre uma onda e outra.
func restock() -> void:
	for a: Vector3 in site.ammo.map(in_camp):
		var known := Game.interactables.any(func(i: Dictionary) -> bool: return i.label == "Pegar munição" and Game.flat_dist(i.pos, a) < 0.5)
		if not known:
			Game.interactables.append({"pos": a, "radius": 1.8, "time": 0.8, "only": "", "label": "Pegar munição", "action": _resupply})
