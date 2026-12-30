class_name Bicho
extends Node3D
## Um animal da mata: corpo, movimento e comportamento. Quem os cria e avisa do perigo é Fauna.
## Eles não barram ninguém nem levam tiro: reagem a gente por perto, a tiros e a explosões.

## `fear`: a quantos metros se assusta com uma pessoa andando (correndo é mais, agachada é menos).
## `call`: de quantos em quantos segundos chama; `db` e `unit`: volume e alcance da voz.
const SPECIES := {
	"sapo": {"brain": "sapo", "fear": 2.6, "run": 1.6, "call": [5.0, 16.0], "db": -14.0, "unit": 5.0, "far": 22.0},
	"esquilo": {"brain": "esquilo", "fear": 7.0, "walk": 1.4, "run": 5.0, "call": [14.0, 40.0], "db": -11.0, "unit": 8.0, "far": 38.0},
	"saira": {"brain": "ave", "fear": 9.0, "run": 8.5, "beat": 46.0, "call": [6.0, 20.0], "db": -10.0, "unit": 9.0, "far": 45.0},
	"sagui": {"brain": "macaco", "fear": 8.0, "run": 4.6, "call": [12.0, 34.0], "db": -8.0, "unit": 11.0, "far": 50.0},
	"jaguatirica": {"brain": "cacador", "fear": 12.0, "walk": 0.75, "run": 7.5, "call": [60.0, 140.0], "db": -10.0, "unit": 10.0, "far": 60.0},
	"quati": {"brain": "bando", "fear": 9.0, "walk": 0.7, "run": 4.8, "call": [9.0, 26.0], "db": -9.0, "unit": 8.0, "far": 55.0},
	"tatu": {"brain": "tatu", "fear": 6.5, "walk": 0.5, "run": 4.2, "call": [30.0, 70.0], "db": -13.0, "unit": 6.0, "far": 45.0},
	"paca": {"brain": "paca", "fear": 10.0, "walk": 0.6, "run": 6.5, "call": [40.0, 100.0], "db": -9.0, "unit": 8.0, "far": 50.0},
	"arara": {"brain": "ave", "fear": 13.0, "run": 9.5, "beat": 19.0, "call": [14.0, 40.0], "db": -3.0, "unit": 24.0, "far": 130.0},
	"tucano": {"brain": "ave", "fear": 10.0, "run": 8.0, "beat": 26.0, "call": [16.0, 45.0], "db": -5.0, "unit": 18.0, "far": 80.0},
	"galo": {"brain": "galo", "fear": 8.0, "run": 8.0, "beat": 32.0, "call": [7.0, 18.0], "db": -6.0, "unit": 13.0, "far": 60.0},
	"harpia": {"brain": "harpia", "fear": 0.0, "run": 8.0, "beat": 9.0, "call": [30.0, 80.0], "db": -4.0, "unit": 30.0, "far": 160.0},
	"mico": {"brain": "macaco", "fear": 9.0, "run": 4.6, "call": [12.0, 36.0], "db": -8.0, "unit": 11.0, "far": 50.0},
	"prego": {"brain": "macaco", "fear": 9.0, "run": 4.4, "call": [14.0, 40.0], "db": -7.0, "unit": 12.0, "far": 60.0},
	"cheiro": {"brain": "macaco", "fear": 10.0, "run": 6.4, "call": [7.0, 20.0], "db": -9.0, "unit": 12.0, "far": 55.0},
	"bugio": {"brain": "macaco", "fear": 6.0, "run": 3.4, "call": [45.0, 110.0], "db": 3.0, "unit": 45.0, "far": 75.0},
	# `voice`: a gravação de outro bicho, em outro tom
	"queixada": {"brain": "bando", "fear": 13.0, "walk": 0.8, "run": 6.2, "call": [6.0, 17.0], "db": -4.0, "unit": 15.0, "far": 65.0},
	"aranha": {"brain": "macaco", "fear": 13.0, "run": 5.2, "call": [10.0, 28.0], "db": -2.0, "unit": 22.0, "far": 80.0},
	"veado": {"brain": "paca", "fear": 15.0, "walk": 0.8, "run": 9.0, "call": [70.0, 160.0], "db": -10.0, "unit": 9.0, "far": 70.0},
	"onca": {"brain": "cacador", "fear": 14.0, "walk": 0.85, "run": 8.5, "call": [50.0, 120.0], "db": 1.0, "unit": 34.0, "far": 85.0},
}

static var _info := {}
static var _meshes := {}

var kind := ""
var me: Dictionary
var fauna: Fauna
var dice := RandomNumberGenerator.new()
var state := ""
var wait := 0.0
var home := Vector3.ZERO
var goal := Vector3.INF
var group: Array[Bicho] = [] ## os que andam com ele; o primeiro puxa
var tree := -1 ## em que árvore está (Forest)
var alarm := 0.0 ## segundos de susto que ainda faltam
var danger := Vector3.ZERO ## de onde veio o susto
var speed := 0.0
var _info_me: Dictionary
var _body: MeshInstance3D
var _wings: MeshInstance3D
var _mat: ShaderMaterial
var _wing_mat: ShaderMaterial
var _phase := 0.0
var _stride := 0.0
var _yaw := 0.0
var _head := Vector2.ZERO
var _head_to := Vector2.ZERO
var _look_t := 0.0
var _call_t := 0.0
var _path := PackedVector3Array() ## curva do salto ou do voo
var _t := 0.0
var _dur := 1.0
var _arc := 0.0
var _side := 0.0 ## em que lado do tronco está
var _high := 0.0
var _fruit: MeshInstance3D
var _skip := 0.0
var _step := 0
var _sense := 0.0
var _way: Array[Vector3] = [] ## de quem acabou de ser solto da gaiola até a mata


static func info(id: String) -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string("res://models/bichos.json"))
	return _info[id]


static func mesh_of(id: String) -> Mesh:
	if not _meshes.has(id):
		var root: Node = (load("res://models/bicho_%s.glb" % id) as PackedScene).instantiate()
		_meshes[id] = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		root.free()
	return _meshes[id]


static func material_of(id: String) -> ShaderMaterial:
	var d := info(id)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bicho.gdshader")
	m.set_shader_parameter("skin", load("res://art/fauna/%s.png" % id))
	m.set_shader_parameter("kind", {"quatro": 0, "ave": 1, "voo": 2, "sapo": 3}[d.tipo])
	m.set_shader_parameter("wet", 1.0 if id == "sapo" else 0.0)
	if d.has("quadril"):
		m.set_shader_parameter("hip", Vector3(d.quadril[0], d.quadril[1], d.quadril[2]))
		m.set_shader_parameter("rump", Vector2(d.rabo[0], d.rabo[1]))
	if d.has("pescoco"):
		m.set_shader_parameter("neck", Vector2(d.pescoco[0], d.pescoco[1]))
	if d.has("ombro"):
		m.set_shader_parameter("wing", Vector2(d.ombro[0], d.ombro[1]))
	return m


func setup(id: String, owner_: Fauna, seed_: int) -> void:
	kind = id
	me = SPECIES[id]
	fauna = owner_
	dice.seed = seed_
	_info_me = info(id)
	_mat = material_of(id)
	_body = _show(mesh_of(id), _mat)
	if _info.has(id + "_voo"):
		_wing_mat = material_of(id + "_voo")
		_wings = _show(mesh_of(id + "_voo"), _wing_mat)
		_wings.visible = false
	_call_t = dice.randf_range(2.0, me.call[1])
	_yaw = dice.randf() * TAU
	if id == "prego":
		var ball := SphereMesh.new()
		ball.radius = 0.035
		ball.height = 0.07
		ball.radial_segments = 8
		ball.rings = 4
		_fruit = MeshInstance3D.new()
		_fruit.mesh = ball
		_fruit.material_override = Game.world.mat(Color(0.75, 0.58, 0.08), 0.6)
		_fruit.position = Vector3(0, 0.26, -0.30)
		_fruit.visible = false
		add_child(_fruit)


func _show(mesh: Mesh, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.extra_cull_margin = 0.6
	n.visibility_range_end = me.far
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if float(info(kind).comp) > 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## Preso em uma gaiola: só olha em volta e chama.
func lock(at: Vector3, yaw: float) -> void:
	state = "preso"
	position = at
	home = at
	_yaw = yaw
	basis = Basis(Vector3.UP, yaw)


## A gaiola abriu. Ave levanta voo dali mesmo; os outros correm até a mata, dando a volta nas coisas, e só
## então voltam a viver como os soltos.
func release(from: Vector3) -> void:
	if state != "preso":
		return
	home = position
	if me.brain == "ave":
		state = "galho"
		tree = -2
		scare(from, 9.0)
		wait = 0.0
		return
	state = "solto"
	var out := (position - World.CAMP) * Vector3(1, 0, 1)
	var best := INF
	for k in 8: # o lado da mata a que se chega andando menos
		var goal_ := Relief.on(World.CAMP + out.normalized().rotated(Vector3.UP, k * TAU / 8.0) * 33.0)
		var path := NavigationServer3D.map_get_path(get_world_3d().navigation_map, Game.on_nav(from), goal_, true)
		var total := 0.0
		for i in path.size() - 1:
			total += path[i].distance_to(path[i + 1])
		if path.size() > 1 and total < best and Game.flat_dist(path[-1], World.CAMP) > 27.0:
			best = total
			_way.assign(path)
	alarm = 6.0


func _bolt(delta: float) -> void:
	while _way and Game.flat_dist(_way[0], position) < 0.5:
		_way.pop_front()
	if _way.is_empty():
		home = position
		goal = Vector3.INF
		danger = World.CAMP
		alarm = 5.0
		state = {"macaco": "galho", "cacador": "some", "bando": "corre"}.get(me.brain, "")
		if me.brain == "macaco":
			_climb_back()
		return
	var d := _way[0] - position
	speed = me.run
	var left := speed * delta # longe da câmera cada passo é comprido: pode passar por vários pontos
	while _way and left > 0.0:
		var to := Vector3(_way[0].x, position.y, _way[0].z)
		var gap := position.distance_to(to)
		position = position.move_toward(to, left)
		left -= gap
		if left > 0.0:
			_way.pop_front()
	_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), 1.0 - exp(-delta * 9.0))
	_ground(delta)


## Um tiro, uma explosão ou alguém perto demais.
func scare(from: Vector3, secs: float) -> void:
	if kind == "harpia":
		return
	danger = from
	if alarm <= 0.0:
		wait = minf(wait, dice.randf_range(0.0, 0.35)) # nem todos reagem no mesmo instante
	alarm = maxf(alarm, secs)


func _physics_process(delta: float) -> void:
	# longe da câmera, pensa e anda aos saltos: ninguém está vendo
	_skip += delta
	_step += 1
	var gap := fauna.eye.distance_to(global_position)
	var every := 1 if gap < 30.0 else (2 if gap < float(me.far) else 12)
	if (_step + get_index()) % every:
		return
	delta = _skip
	_skip = 0.0
	alarm = maxf(0.0, alarm - delta)
	wait -= delta
	_sense -= delta
	if state in ["preso", "solto"]:
		speed = 0.0
		if state == "solto":
			_bolt(delta)
		else:
			_voice(delta)
		_pose(delta)
		return
	if me.fear > 0.0 and _sense <= 0.0:
		_sense = 0.12
		var who := fauna.nearest_human(global_position, me.fear)
		if who != Vector3.INF:
			scare(who, dice.randf_range(4.0, 7.0))
	speed = 0.0
	call("_" + str(me.brain), delta)
	_voice(delta)
	_pose(delta)


# --- voz ------------------------------------------------------------------------------

func _voice(delta: float) -> void:
	_call_t -= delta
	if _call_t > 0.0:
		return
	_call_t = dice.randf_range(me.call[0], me.call[1]) * (1.0 + 2.5 * Sfx.calm)
	if fauna.hush > 0.0 or alarm > 0.0:
		return
	cry()
	for b in group: # os outros respondem
		if b != self and dice.randf() < 0.35:
			b._call_t = minf(b._call_t, dice.randf_range(0.6, 2.5))


func cry(pitch := 1.0) -> void:
	var own: Array = me.get("voice", [kind, 1.0])
	Sfx.voice(own[0], global_position + Vector3.UP * 0.2, me.db, me.unit, pitch * float(own[1]) * dice.randf_range(0.93, 1.07))


# --- corpo ----------------------------------------------------------------------------

func _pose(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0: # olha para os lados aos trancos, como bicho atento
		_look_t = dice.randf_range(0.5, 2.8)
		_head_to = Vector2(dice.randf_range(-0.15, 0.2), dice.randf_range(-0.8, 0.8))
	var flying := _wings != null and _wings.visible
	if flying:
		return
	var nose := _head_to
	if speed > 0.3 or state in ["cava", "come", "fareja"]:
		nose = Vector2(0.0, _head_to.y * 0.2)
	if state in ["cava", "fareja"]:
		nose.x = 0.55 + 0.12 * sin(Time.get_ticks_msec() * 0.009)
	elif state == "come":
		nose.x = 0.35
	elif state == "uiva":
		nose = Vector2(-0.75, 0.0)
	_head = _head.lerp(nose, 1.0 - exp(-delta * 9.0))
	_mat.set_shader_parameter("head", _head)
	var long: float = _info_me.comp
	var run := smoothstep(1.2, 3.0, speed)
	_phase = fmod(_phase + speed * delta / (long * lerpf(0.62, 1.15, run)) * TAU, TAU * 64.0)
	_stride = lerpf(_stride, clampf(speed / (long * 1.4), 0.0, 1.0) * lerpf(0.42, 0.75, run), 1.0 - exp(-delta * 10.0))
	if state == "cava":
		_phase += delta * 9.0
	elif state == "come":
		_phase += delta * 2.0
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("stride", _stride)
	_mat.set_shader_parameter("bound", run)
	var jump := sin(clampf(_t, 0.0, 1.0) * PI) if _path.size() > 0 else 0.0
	_mat.set_shader_parameter("leap", smoothstep(0.0, 0.55, jump))
	_mat.set_shader_parameter("paw", 1.0 if state in ["cava", "come"] else 0.0)
	_mat.set_shader_parameter("tail", Vector2(0.25 * run + 0.12 * sin(Time.get_ticks_msec() * 0.0013 + get_index()), Time.get_ticks_msec() * (0.011 if alarm > 0.0 else 0.0022) + get_index()))
	if _fruit:
		_fruit.visible = state == "come"


## Anda pelo chão desviando de troncos; devolve falso se não há por onde ir.
func _walk(to: Vector3, pace: float, delta: float) -> bool:
	var d := Vector2(to.x - position.x, to.z - position.z)
	if d.length() < 0.2:
		return false
	var dir := fauna.steer(position, d.normalized(), 0.35 + pace * 0.12)
	if dir == Vector2.ZERO:
		return false
	_yaw = lerp_angle(_yaw, atan2(-dir.x, -dir.y), 1.0 - exp(-delta * (4.0 + pace)))
	speed = pace
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	position += f * pace * delta
	_ground(delta)
	return true


func _ground(delta: float) -> void:
	position.y = Relief.at(position.x, position.z) + absf(sin(_phase * 0.5)) * 0.03 * smoothstep(2.5, 6.0, speed)
	var want := Relief.lean(position, 0.3) * Basis(Vector3.UP, _yaw)
	basis = Basis(Quaternion(basis.orthonormalized()).slerp(Quaternion(want), 1.0 - exp(-delta * 12.0)))


func _away(pace: float, delta: float) -> bool:
	var d := (position - danger) * Vector3(1, 0, 1)
	if d.length() < 0.1:
		d = Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU)
	d = d.normalized().rotated(Vector3.UP, sin(Time.get_ticks_msec() * 0.002 + get_index() * 2.0) * 0.5) # foge em zigue-zague
	return _walk(position + d * 5.0, pace, delta)


func _roam(radius: float) -> void:
	var a := dice.randf() * TAU
	goal = home + Vector3(cos(a), 0, sin(a)) * dice.randf_range(0.2, 1.0) * radius


## Salto em arco até um ponto. `_hop` devolve verdadeiro enquanto está no ar.
func _leap_to(to: Vector3, pace: float, rise: float) -> void:
	_path = PackedVector3Array([position, to])
	var d := position.distance_to(to)
	_dur = maxf(0.18, d / pace)
	_arc = rise
	_t = 0.0
	var flat := Vector2(to.x - position.x, to.z - position.z)
	if flat.length() > 0.02:
		_yaw = atan2(-flat.x, -flat.y)


func _hop(delta: float) -> bool:
	if _path.size() < 2:
		return false
	_t += delta / _dur
	if _t >= 1.0:
		position = _path[1]
		_path.clear()
		basis = Basis(Vector3.UP, _yaw)
		return false
	var a := _path[0]
	var b := _path[1]
	position = a.lerp(b, _t) + Vector3.UP * _arc * 4.0 * _t * (1.0 - _t)
	var climb := atan2(b.y - a.y + _arc * 4.0 * (1.0 - 2.0 * _t), maxf(0.05, Vector2(b.x - a.x, b.z - a.z).length()))
	basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, clampf(climb, -1.1, 1.1) * 0.8)
	return true


## Agarrado ao tronco: `_side` é o lado e `_high`, a altura; `down` = de cabeça para baixo.
func _cling(down := false) -> void:
	var out := Vector3(cos(_side), 0, sin(_side))
	position = fauna.trunk_point(tree, _side, _high) + out * 0.01
	var ahead := Vector3.DOWN if down else Vector3.UP
	basis = Basis(ahead.cross(out).normalized() * -1.0, out, -ahead).orthonormalized()
	if basis.determinant() < 0.0:
		basis = Basis(-basis.x, basis.y, basis.z)


# --- comportamentos ---------------------------------------------------------------------

## Sapo: pequenos saltos no barro da margem; com gente perto, pula para a água.
func _sapo(delta: float) -> void:
	if _hop(delta):
		return
	if state == "agua":
		if wait > 0.0:
			return
		visible = true # volta à margem em outro ponto
		position = fauna.bank_point(home, dice)
		state = ""
		wait = dice.randf_range(1.0, 4.0)
	if position.y < Relief.WATER + 0.02 and alarm > 0.0:
		state = "agua"
		visible = false
		wait = dice.randf_range(8.0, 16.0)
		return
	if wait > 0.0:
		return
	if alarm > 0.0:
		var water := Vector3(position.x + dice.randf_range(-0.2, 0.2), 0, 10.0)
		var to := position + (water - position).normalized() * 0.55
		to.y = maxf(Relief.at(to.x, to.z), Relief.WATER - 0.05)
		_leap_to(to, me.run, 0.14)
		wait = 0.12
		return
	var next := fauna.bank_point(position, dice, 0.4)
	_leap_to(next, 1.1, 0.10)
	wait = dice.randf_range(1.2, 5.0)


## Esquilo: corridinhas no chão; assustado, corre para o tronco e some pelo outro lado.
func _esquilo(delta: float) -> void:
	match state:
		"":
			tree = fauna.near_tree(home, dice, 12.0)
			if tree < 0:
				return
			home = fauna.foot(tree)
			position = home + Vector3(1.2, 0, 0).rotated(Vector3.UP, dice.randf() * TAU)
			_ground(1.0)
			state = "chao"
		"chao":
			if alarm > 0.0 or fauna.gone(tree):
				state = "foge"
			elif goal != Vector3.INF:
				if not _walk(goal, me.run * 0.6, delta) or Game.flat_dist(goal, position) < 0.25:
					goal = Vector3.INF
					wait = dice.randf_range(0.5, 3.0)
			elif wait <= 0.0:
				if dice.randf() < 0.12:
					goal = home
					state = "foge"
				else:
					_roam(4.5)
			else:
				_ground(delta)
		"foge":
			if fauna.gone(tree):
				_away(me.run, delta)
				if alarm <= 0.0:
					home = position
					state = ""
			elif Game.flat_dist(home, position) > fauna.trunk_radius(tree, 0.3) + 0.4:
				if not _walk(home, me.run, delta):
					position = position.move_toward(home, me.run * delta)
			else:
				_side = atan2(position.z - home.z, position.x - home.x)
				_high = 0.15
				state = "sobe"
				goal.y = dice.randf_range(3.0, 5.5)
		"sobe": # em espiral, para o lado oposto ao do perigo
			var hide := atan2(home.z - danger.z, home.x - danger.x)
			_side = rotate_toward(_side, hide, delta * 1.6)
			_high = move_toward(_high, goal.y, 2.8 * delta)
			speed = 2.0 if _high < goal.y else 0.0
			_cling()
			if fauna.gone(tree):
				position = Relief.on(position)
				state = "foge"
			elif _high >= goal.y and alarm <= 0.0:
				wait = maxf(wait, 0.0)
				if dice.randf() < delta * 0.12:
					state = "desce"
		"desce":
			_high -= 1.4 * delta
			speed = 1.2
			_cling(true)
			if alarm > 0.0:
				state = "sobe"
			elif _high < 0.15 or fauna.gone(tree):
				position = Relief.on(position + Vector3(cos(_side), 0, sin(_side)) * 0.3)
				goal = Vector3.INF
				state = "chao"
				_ground(1.0)


## Aves de galho: pousam, chamam, trocam de árvore; com gente ou tiro por perto, o bando levanta voo.
func _ave(delta: float) -> void:
	if _fly(delta):
		return
	if state == "": # nasce já pousada
		var spot := fauna.perch(home, dice, 30.0, kind)
		if spot.is_empty():
			return
		position = spot.pos
		tree = spot.tree
		state = "galho"
		wait = dice.randf_range(4.0, 25.0)
		_yaw = dice.randf() * TAU
		basis = Basis(Vector3.UP, _yaw)
	if (alarm > 0.0 and wait <= 0.0) or fauna.gone(tree):
		_take_off(true)
		for b in group: # um leva os outros
			if b.state == "galho":
				b.scare(danger, 5.0)
	elif wait <= 0.0:
		wait = dice.randf_range(10.0, 22.0) if kind == "arara" else dice.randf_range(12.0, 40.0)
		if group.is_empty() or group[0] == self:
			_take_off(false)
			for b in group:
				if b != self and b.state == "galho":
					b.home = home
					b.wait = dice.randf_range(0.2, 1.2)
					b.alarm = maxf(b.alarm, 0.0)
					b.goal = goal
	elif dice.randf() < delta * 0.35: # pulinho no galho, vira para o outro lado
		_yaw += dice.randf_range(-1.6, 1.6)
		basis = Basis(Vector3.UP, _yaw)


func _take_off(scared: bool) -> void:
	var from := position
	var far := dice.randf_range(40.0, 75.0) if kind == "arara" else dice.randf_range(18.0, 40.0)
	var a := atan2(from.z - danger.z, from.x - danger.x) + dice.randf_range(-0.7, 0.7) if scared else dice.randf() * TAU
	var lead := group[0] if not group.is_empty() else self
	var centre := from + Vector3(cos(a), 0, sin(a)) * far
	if lead != self and lead.state == "voa":
		centre = lead._path[3] # segue o primeiro
	centre.x = clampf(centre.x, -60.0, 60.0)
	centre.z = clampf(centre.z, -98.0, 92.0)
	var spot := fauna.perch(centre, dice, 12.0, kind)
	if spot.is_empty():
		spot = fauna.perch(centre, dice, 35.0, kind)
	if spot.is_empty():
		wait = 2.0
		return
	home = spot.pos
	tree = spot.tree
	_route(spot.pos, {"arara": 10.0, "saira": 2.5}.get(kind, 4.0))
	state = "voa"
	if scared:
		Sfx.voice("asas" if kind in ["saira", "galo"] else "asas_grandes", from, -8.0, 10.0)
		if dice.randf() < 0.6:
			cry(1.06)


func _route(to: Vector3, rise: float) -> void:
	var from := position
	var d := (to - from) * Vector3(1, 0, 1)
	var bow := d.cross(Vector3.UP) * dice.randf_range(-0.25, 0.25)
	_path = PackedVector3Array([from, from + d * 0.25 + bow + Vector3.UP * rise, to - d * 0.25 + bow + Vector3.UP * rise, to])
	_dur = maxf(0.8, (from.distance_to(to) + rise) / float(me.run))
	_t = 0.0
	_body.visible = false
	_wings.visible = true


## Segue a curva do voo batendo asas; verdadeiro enquanto está no ar.
func _fly(delta: float) -> bool:
	if _path.size() != 4:
		return false
	_t += delta / _dur
	if _t >= 1.0:
		position = _path[3]
		_path.clear()
		_body.visible = true
		_wings.visible = false
		basis = Basis(Vector3.UP, _yaw)
		state = "galho"
		wait = dice.randf_range(8.0, 30.0)
		return false
	var was := position
	position = _path[0].bezier_interpolate(_path[1], _path[2], _path[3], _t)
	_glide(position - was, delta, 1.0 - smoothstep(0.55, 0.75, _t) * 0.6 if kind == "arara" else 1.0)
	return true


## Aponta o corpo para onde voa, inclina na curva e bate as asas com a força dada.
func _glide(v: Vector3, delta: float, power: float) -> void:
	if v.length() < 0.0001:
		return
	var yaw := atan2(-v.x, -v.z)
	var turn := angle_difference(_yaw, yaw) / maxf(delta, 0.001)
	_yaw = yaw
	var up := clampf(asin(clampf(v.normalized().y, -1.0, 1.0)), -0.7, 0.9)
	var want := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, up * 0.7) * Basis(Vector3.BACK, clampf(turn * 0.35, -0.8, 0.8))
	basis = Basis(Quaternion(basis.orthonormalized()).slerp(Quaternion(want), 1.0 - exp(-delta * 7.0)))
	_phase = fmod(_phase + delta * float(me.beat) * lerpf(0.6, 1.0, power), TAU * 64.0)
	_wing_mat.set_shader_parameter("phase", _phase)
	_wing_mat.set_shader_parameter("flap", 0.75 * power)
	_wing_mat.set_shader_parameter("fold", 0.0)


## Galo-da-serra: dança no chão limpo dele. Curva-se, abre as asas, pula e vira.
func _galo(delta: float) -> void:
	if _fly(delta):
		return
	if state == "":
		position = Relief.on(home)
		state = "danca"
	if alarm > 0.0 and state != "galho":
		_take_off(true)
		return
	if state == "galho": # espera passar o perigo e volta ao terreiro
		if alarm <= 0.0 and wait <= 0.0:
			tree = -1
			_route(Relief.on(fauna.lek + Vector3(dice.randf_range(-1.4, 1.4), 0, dice.randf_range(-1.4, 1.4))), 1.5)
			state = "volta"
			wait = 2.0
		return
	if _path.size() == 0 and position.y > Relief.at(position.x, position.z) + 0.6: # pousou longe do chão
		state = "galho"
		return
	state = "danca"
	var open := wait < 1.3 and wait > 0.0
	_body.visible = not open
	_wings.visible = open
	var y := Relief.at(position.x, position.z)
	if open:
		var t := 1.3 - wait
		_phase += delta * 9.0
		_wing_mat.set_shader_parameter("phase", _phase)
		_wing_mat.set_shader_parameter("flap", 0.28)
		_wing_mat.set_shader_parameter("fold", 0.15)
		position.y = y + 0.13 + absf(sin(t * 7.0)) * 0.10
		basis = Basis(Vector3.UP, _yaw + sin(t * 4.8) * 0.9) * Basis(Vector3.RIGHT, 0.75)
	else:
		position.y = y
		basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -0.35 * maxf(0.0, sin(Time.get_ticks_msec() * 0.004 + get_index())))
	if wait <= 0.0:
		wait = dice.randf_range(2.5, 7.0)
		_yaw += dice.randf_range(-1.5, 1.5)
		if dice.randf() < 0.5 and fauna.hush <= 0.0:
			cry()


## Harpia: roda alto sobre a mata; de tempos em tempos pousa na copa mais alta e observa.
func _harpia(delta: float) -> void:
	if state == "":
		_side = dice.randf() * TAU
		state = "ronda"
		wait = dice.randf_range(45.0, 90.0)
		goal = home
	if state == "pousa" or state == "sobe":
		if _fly(delta):
			return
		if state == "sobe":
			state = "ronda"
			wait = dice.randf_range(50.0, 90.0)
		else:
			state = "galho"
	if state == "galho":
		if wait <= 0.0 or fauna.gone(tree):
			_route(_ring(0.0), 6.0)
			state = "sobe"
			Sfx.voice("asas_grandes", position, -2.0, 22.0)
		return
	_body.visible = false
	_wings.visible = true
	_side += delta * float(me.run) / 24.0
	goal = goal.lerp(fauna.eye, delta * 0.01) # a ronda acompanha de longe quem anda pela mata
	var was := position
	position = position.lerp(_ring(0.0), 1.0 - exp(-delta * 2.0))
	_glide(position - was, delta, maxf(0.06, smoothstep(0.75, 0.95, sin(Time.get_ticks_msec() * 0.0005)))) # quase sempre plana
	if wait <= 0.0:
		var top := fauna.tall_tree(position, dice)
		if top >= 0:
			tree = top
			_route(fauna.crown_top(top), 3.0)
			state = "pousa"
			wait = dice.randf_range(18.0, 35.0)


func _ring(ahead: float) -> Vector3:
	return Vector3(goal.x + cos(_side + ahead) * 24.0, 27.0 + sin(_side * 0.7) * 3.0, goal.z + sin(_side + ahead) * 24.0)


## Primatas: de galho em galho, em grupo. Macaco-prego desce para comer; bugio quase não anda, mas ruge.
func _macaco(delta: float) -> void:
	if _hop(delta):
		return
	if state == "":
		var spot := fauna.limb(home, dice, 26.0)
		if spot.is_empty():
			return
		position = spot.pos
		tree = spot.tree
		state = "galho"
		wait = dice.randf_range(0.5, 6.0)
	if state == "uiva" and wait > 0.0 and alarm <= 0.0:
		return
	if state == "come":
		_ground(delta)
		if alarm <= 0.0 and wait > 0.0:
			return
		state = "galho" # volta para cima
		_climb_back()
		return
	if fauna.gone(tree):
		alarm = maxf(alarm, 2.0)
	if alarm <= 0.0 and wait > 0.0:
		return
	state = "galho"
	if alarm <= 0.0 and kind == "prego" and dice.randf() < 0.18 and position.y - Relief.at(position.x, position.z) < 7.0:
		var foot := fauna.foot(tree) + Vector3(cos(_side), 0, sin(_side)) * (fauna.trunk_radius(tree, 0.4) + 0.7)
		if fauna.open_at(foot):
			_leap_to(Relief.on(foot), 4.0, 0.3)
			state = "come"
			wait = dice.randf_range(7.0, 16.0)
			return
	# puxado pelo líder do grupo, ou para longe do perigo
	var lead := group[0] if not group.is_empty() else self
	var pull := Vector3.ZERO
	if alarm > 0.0:
		pull = (position - danger).normalized()
	elif lead != self and lead.position.distance_to(position) > 5.0:
		pull = (lead.position - position).normalized()
	elif lead == self:
		if goal == Vector3.INF or Game.flat_dist(goal, position) < 6.0 or dice.randf() < 0.05:
			_roam(22.0)
		pull = (goal - position).normalized()
	var next := fauna.next_limb(position, pull, dice)
	if next.is_empty():
		wait = 1.0
		if pull == Vector3.ZERO or dice.randf() < 0.3:
			goal = Vector3.INF
		return
	tree = next.tree
	var d: float = position.distance_to(next.pos)
	_leap_to(next.pos, me.run * (1.35 if alarm > 0.0 else 1.0), d * 0.16)
	if d > 2.5 and dice.randf() < 0.3:
		Sfx.voice("folhagem", next.pos, -14.0, 9.0)
	var calm: float = {"bugio": 14.0, "cheiro": 1.2, "prego": 5.0}.get(kind, 3.0)
	wait = _dur + (0.08 if alarm > 0.0 else dice.randf_range(0.15, 1.0) * calm)


func _climb_back() -> void:
	var up := fauna.limb(position, dice, 9.0)
	if up.is_empty():
		return
	tree = up.tree
	_leap_to(up.pos, 4.5, 0.4)
	wait = _dur + dice.randf_range(2.0, 6.0)


## Quatis: o grupo fuça o chão, cada um no seu canto, e muda de lugar junto.
func _bando(delta: float) -> void:
	if state == "":
		position = Relief.on(fauna.clear_spot(home, dice, 3.0))
		state = "fareja"
	if alarm > 0.0:
		state = "corre"
		if wait <= 0.0:
			_away(me.run, delta)
		home = position
		return
	var lead := group[0]
	if lead == self and dice.randf() < delta * 0.02:
		home = fauna.clear_spot(home, dice, 16.0)
	if lead != self:
		home = lead.position
	if goal != Vector3.INF:
		state = ""  if goal == Vector3.INF else "anda"
		var hurry := 2.2 if Game.flat_dist(goal, position) > 6.0 else 1.0
		if not _walk(goal, me.walk * hurry, delta) or Game.flat_dist(goal, position) < 0.3:
			goal = Vector3.INF
			state = "fareja"
			wait = dice.randf_range(2.0, 6.0)
	else:
		state = "fareja"
		_ground(delta)
		if wait <= 0.0:
			_roam(3.2)


## Tatu: cava atrás de comida, jogando terra; assustado, dispara.
func _tatu(delta: float) -> void:
	if state == "":
		position = Relief.on(fauna.clear_spot(home, dice, 4.0))
		state = "cava"
		wait = dice.randf_range(4.0, 9.0)
	if alarm > 0.0:
		state = "corre"
		if wait <= 0.0:
			_away(me.run, delta)
		return
	if state == "corre":
		home = position
		state = "cava"
		wait = dice.randf_range(3.0, 6.0)
	if state == "cava":
		_ground(delta)
		if dice.randf() < delta * 5.0 and fauna.eye.distance_to(position) < 25.0:
			Game.world.breaks._spray(position + basis * Vector3(0, 0.03, -0.3), basis * Vector3(0, 0.5, 0.8), Color(0.30, 0.21, 0.13), 1, 1.3)
		if dice.randf() < delta * 0.25 and fauna.hush <= 0.0:
			Sfx.voice("tatu", position, -15.0, 5.0)
		if wait <= 0.0:
			_roam(7.0)
			state = "anda"
	elif not _walk(goal, me.walk, delta) or Game.flat_dist(goal, position) < 0.3:
		state = "cava"
		wait = dice.randf_range(6.0, 14.0)


## Paca: arisca, fica quieta no mato fechado e atravessa correndo quando alguém chega.
func _paca(delta: float) -> void:
	if state == "":
		position = Relief.on(fauna.clear_spot(home, dice, 4.0))
		state = "quieta"
		wait = dice.randf_range(3.0, 12.0)
	if alarm > 0.0:
		if state != "corre":
			state = "corre"
			Sfx.voice("folhagem", position, -10.0, 9.0)
			if dice.randf() < 0.4:
				cry()
		if wait <= 0.0:
			_away(me.run, delta)
		home = position
		return
	if state == "anda":
		if not _walk(goal, me.walk, delta) or Game.flat_dist(goal, position) < 0.3:
			state = "quieta"
			wait = dice.randf_range(4.0, 14.0)
	else:
		state = "quieta"
		_ground(delta)
		if wait <= 0.0:
			_roam(6.0)
			state = "anda"


## Jaguatirica: ronda em silêncio, evita gente, espreita bicho de chão e dá o bote.
func _cacador(delta: float) -> void:
	if state == "":
		position = Relief.on(fauna.clear_spot(home, dice, 5.0))
		state = "ronda"
	if alarm > 0.0:
		state = "some"
		_away(me.run, delta)
		home = position
		return
	var prey := fauna.prey(position, 20.0) if state in ["ronda", "espreita", "bote"] else null
	match state:
		"some", "descansa":
			_ground(delta)
			if wait <= 0.0:
				state = "ronda"
				goal = Vector3.INF
		"ronda":
			if prey:
				state = "espreita"
				wait = 14.0
			elif goal == Vector3.INF or not _walk(goal, me.walk, delta) or Game.flat_dist(goal, position) < 0.5:
				_roam(26.0)
		"espreita": # colada ao chão, devagar
			if prey == null or wait <= 0.0:
				state = "ronda"
				goal = Vector3.INF
			elif Game.flat_dist(prey.position, position) < 5.0:
				state = "bote"
				wait = 1.8
				prey.scare(position, 5.0)
			else:
				_walk(prey.position, 0.5, delta)
				position.y -= 0.05
		"bote":
			if prey == null or wait <= 0.0: # a presa quase sempre escapa
				state = "descansa"
				wait = dice.randf_range(8.0, 16.0)
				home = position
			else:
				_walk(prey.position, me.run, delta)
