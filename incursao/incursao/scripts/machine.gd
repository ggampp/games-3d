class_name Machine
extends Node3D
## Escavadeira do garimpo escondida na mata, debaixo de folhas de palmeira. Acha-se pela marca da
## esteira (World.TREADS), tira-se a palha e arma-se a carga no motor. O morteiro
## do Líder também a destrói, em duas chamadas, e os tiros, com uns cinco carregadores: é metal grosso.

enum State { HIDDEN, BARE, ARMED, BURNT }

const FUSE := 8 ## segundos da carga
const SEEN := 11.0 ## a que distância a equipe percebe o que há debaixo da palha
const FALL := 1.5 ## quanto a palha leva para cair

var state := State.HIDDEN
var found := false
var _offer := {}
var _rec := {}
var _hull: Array[Array] = [] ## caixas de colisão: forma e lugar
var _straw: Array[Array] = [] ## as duas palhas, a de pé e a do telhado: malha e onde começa em `_lean`
var _lean: Array[Array] = [] ## de cada folha: como está, quanto gira ao cair e onde cai
var _fall := -1.0


func _ready() -> void:
	name = "escavadeira"
	var body: Node3D = (load("res://models/escavadeira.glb") as PackedScene).instantiate()
	add_child(body)
	# corpo com as esteiras, e o braço dobrado na frente
	for b: Array in [[Vector3(2.9, 2.9, 3.9), Vector3(0, 1.45, 1.2)], [Vector3(0.9, 3.4, 1.5), Vector3(0, 1.7, -2.4)]]:
		var s := BoxShape3D.new()
		s.size = b[0]
		_hull.append([s, b[1]])
	_rec = Game.world.breaks.add("escavadeira", _solid(0), global_position, 2.6, {"node": body, "nomark": true})
	Game.world.breaks.by_body[_solid(1)] = _rec # tiro no braço conta igual
	_rec.on_break = func() -> void: _burnt.call_deferred()
	for z: float in [1.6, -1.2]:
		var c := global_transform * Vector3(0, 0, z)
		Game.covers.append(Vector3(c.x, 1.7, c.z))
	_thatch()
	_offer = {"pos": global_position, "radius": 5.2, "time": 3.5, "only": "", "label": Missions.say("escavadeira", "label"), "action": uncover}
	Game.interactables.append(_offer)


func _solid(i: int) -> StaticBody3D:
	return Game.world._collider(_hull[i][0], global_transform * (_hull[i][1] as Vector3), global_rotation.y)


## Folhas de palmeira cortadas: duas camadas em pé, encostadas em volta, e um telhado por cima, da
## cumeeira ao chão. Umas ainda verdes, outras já secas.
func _thatch() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 21
	var ground := func(p: Vector3) -> Vector3: return Vector3(p.x, Relief.on(global_transform * p).y - global_position.y, p.z)
	for k in 58:
		var a := TAU * k / 58.0 * 2.0 + dice.randf_range(-0.1, 0.1)
		var out := 1.0 if k < 29 else 0.86
		var foot := Vector3(cos(a) * 2.9 * out, 0, sin(a) * 4.7 * out - 0.1)
		var d := (Vector3(0, 0, foot.z * 0.55) - foot).normalized()
		var s := dice.randf_range(0.82, 1.06)
		foot = ground.call(foot) - Vector3(0, 0.08, 0)
		var b := Basis(Vector3.UP, atan2(-d.z, d.x))
		var size_ := Basis.from_scale(Vector3(s, s * dice.randf_range(0.9, 1.05), s))
		_lean.append([Transform3D(b * size_, foot), 2.25, foot + Vector3(0, 0.42, 0)])
	var high := _lean.size()
	for k in 58:
		var u := (k + 0.5) / 40.0
		var from := Vector3(0, 3.92 + dice.randf_range(-0.06, 0.10), lerpf(-3.0, 2.6, u))
		var d := Vector3(1.0 if k % 2 == 0 else -1.0, 0, dice.randf_range(-0.15, 0.15)).normalized()
		if k >= 40: # um leque fecha cada ponta
			var end := 1.0 if k % 2 == 0 else -1.0
			from.z = 2.3 if end > 0.0 else -2.7
			d = Vector3(0, 0, end).rotated(Vector3.UP, lerpf(-1.25, 1.25, (k - 40) / 2 / 8.0))
		var s := dice.randf_range(0.92, 1.14)
		var b := Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis.from_scale(Vector3(s, s, s))
		_lean.append([Transform3D(b, from), 0.88, ground.call(from + d * 2.1) + Vector3(0, 0.12, 0)])
	for part: Array in [[0, high, 4.9, 1.6], [high, _lean.size() - high, 0.5, 4.0]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Game.world._frond(st, 0.0, 3.7, 1.9, part[2], part[3], 5, 1.0)
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = st.commit()
		m.instance_count = part[1]
		for i: int in part[1]:
			m.set_instance_color(i, Color(0.72, 0.80, 0.62).lerp(Color(1.45, 0.95, 0.50), dice.randf() ** 0.8))
		var n := MultiMeshInstance3D.new()
		n.multimesh = m
		n.material_override = Game.world._photo_leaf("palma", Color(0.92, 0.80, 0.46), Color(0.26, 0.22, 0.09), 0.02)
		add_child(n)
		_straw.append([m, part[0]])
	_pose(0.0)


## `u`: 0 no lugar, 1 caída no chão, para fora.
func _pose(u: float) -> void:
	for s: Array in _straw:
		for k: int in (s[0] as MultiMesh).instance_count:
			var l: Array = _lean[s[1] + k]
			var t: Transform3D = l[0]
			var mine := smoothstep(0.0, 1.0, clampf(u * 1.5 - 0.5 * fmod(k * 0.37, 1.0), 0.0, 1.0)) # não caem todas juntas
			(s[0] as MultiMesh).set_instance_transform(k, Transform3D(t.basis * Basis(Vector3.BACK, float(l[1]) * mine), t.origin.lerp(l[2], mine)))


func _process(delta: float) -> void:
	if _fall >= 0.0:
		_fall += delta / FALL
		_pose(minf(_fall, 1.0))
		if _fall >= 1.0:
			_fall = -1.0


## Chamado pelo jogo a cada quadro: alguém da equipe já a viu?
func watch() -> void:
	if found or state != State.HIDDEN:
		return
	for o in Game.squad:
		if o.active() and Game.flat_dist(o.global_position, global_position) < SEEN:
			found = true
			Sfx.play("radio", -6.0)
			Game.say(Missions.say("escavadeira", "found"), 5.0)
			return


## Tira a palha e deixa o motor à mostra.
func uncover() -> void:
	if state != State.HIDDEN:
		return
	state = State.BARE
	found = true
	_fall = 0.0
	Sfx.play_at("palha", global_position, 4.0)
	Sfx.play_at("folhagem", global_position, 2.0)
	Game.noise(global_position, 12.0)
	Game.say(Missions.say("escavadeira", "bare"), 4.0)
	Game.interactables.erase(_offer)
	_offer = {"pos": global_position, "radius": 5.2, "time": 2.5, "only": "", "label": Missions.say("escavadeira", "arm"), "action": arm}
	Game.interactables.append(_offer)


func arm() -> void:
	if state != State.BARE:
		return
	state = State.ARMED
	Game.interactables.erase(_offer)
	Game.say("Carga armada: %d segundos. Afastem-se!" % FUSE, 4.0)
	for t in FUSE: # apita cada vez mais alto
		get_tree().create_timer(float(t), false).timeout.connect(func() -> void:
			if state == State.ARMED:
				Sfx.play_at("click", global_position, 2.0 + t))
	get_tree().create_timer(float(FUSE), false).timeout.connect(blow)


func blow() -> void:
	if state == State.BURNT:
		return
	Game.explode(global_position + Vector3.UP * 1.2, 8.0, 140.0)
	if not _rec.broken:
		Game.world.breaks.hurt(_rec, 99999.0, Vector3.UP, global_position + Vector3.UP * 1.2)


## A carcaça fica, queimando: continua barrando gente e bala.
func _burnt() -> void:
	if state == State.BURNT:
		return
	state = State.BURNT
	found = true
	Game.interactables.erase(_offer)
	for s in _straw: # a palha vai junto no fogo
		(s[0] as MultiMesh).visible_instance_count = 0
	for i in 2:
		_solid(i)
	for p: Array in [[Vector3(0, 2.4, 2.7), 3.0], [Vector3(-0.9, 1.1, -0.9), 1.9]]:
		Game.world._campfire(global_transform * (p[0] as Vector3)).scale = Vector3.ONE * float(p[1])
	Game.machine_burnt()


## Para onde a marca da tela aponta: o rastro, enquanto não a acham; depois, ela mesma.
func clue(from: Vector3) -> Vector3:
	if found or World.TREADS.is_empty():
		return global_position
	var best := 0
	var gap := INF
	for i in World.TREADS.size():
		var d := Vector2(from.x, from.z).distance_to(World.TREADS[i])
		if d < gap:
			gap = d
			best = i
	var at: Vector2 = World.TREADS[best if gap > 7.0 else mini(best + 9, World.TREADS.size() - 4)]
	return Relief.on(Vector3(at.x, 0, at.y))
