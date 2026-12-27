class_name Hostage
extends Soldier
## Quem se resgata (nome e corpo vêm da fase ou do tema): fica preso até alguém soltar, depois segue quem o
## jogador controla. Não luta. Se morrer, a missão acaba.

const SEAT := 0.47 ## altura do assento da cadeira

var free_ := false
var chair: Node3D
var _cords: Array[Node3D] = []
var _nod := randf() * 9.0
var _icon: Label3D


func _init() -> void:
	hp = 90.0
	max_hp = 90.0
	weapon = {"model": "glock", "mag": 1, "reload": 1.0}


func _ready() -> void:
	var who := Missions.hostage(World.mission)
	_setup(who.look, Game.L_SQUAD)
	rig.unarm()
	_tie()
	_icon = Label3D.new()
	_icon.text = who.name
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.no_depth_test = true
	_icon.fixed_size = true
	_icon.pixel_size = 0.0010
	_icon.font_size = 34
	_icon.outline_size = 9
	_icon.modulate = Color(0.95, 0.82, 0.45)
	_icon.position.y = 2.1
	add_child(_icon)


## Sentado em uma cadeira, com cordas no peito, nos pulsos (atrás do encosto) e nos tornozelos.
func _tie() -> void:
	chair = (load("res://models/cadeira.glb") as PackedScene).instantiate()
	chair.position = Vector3(0, 0, 0.06)
	add_child(chair)
	rig.ride = {"hip": Vector3(0, SEAT + 0.10, 0.03), "feet": [Vector3(-0.165, 0.10, -0.24), Vector3(0.165, 0.10, -0.24)],
		"hands": [Vector3(-0.045, SEAT + 0.13, 0.36), Vector3(0.045, SEAT + 0.13, 0.36)], "bend": 0.06, "style": "preso"}
	rig.gaze = Vector2(0.0, -0.42)
	for i in 3:
		rig.update(0.3, Vector3.ZERO, false, false, 0.0, false)
	rig._snap_t = 0.0
	# por onde a corda passa: a volta do peito com o encosto, medida no corpo já sentado
	for high: float in [0.70, 0.724, 0.748, 0.885, 0.909]:
		var ring := _girth(high - rig.torso.position.y)
		var back := 0.262 + (high - 0.6) * 0.18 # o encosto é inclinado
		ring.append_array([Vector2(-0.214, back), Vector2(0.214, back), Vector2(-0.214, back - 0.03), Vector2(0.214, back - 0.03)])
		_cords.append(_cord(ring, high, 0.010))
	for k in 3:
		for s: float in [-1.0, 1.0]: # tornozelos presos às pernas da frente da cadeira
			var ring := _loop(Vector2(s * 0.165, -0.228), Vector2(0.056, 0.064))
			ring.append_array([Vector2(s * 0.214, -0.150), Vector2(s * 0.176, -0.140)])
			_cords.append(_cord(ring, 0.175 + k * 0.021, 0.009))
		_cords.append(_cord(_loop(Vector2(0, 0.372), Vector2(0.074, 0.040)), SEAT + 0.170 + k * 0.020, 0.009)) # pulsos juntos, atrás


func _loop(at: Vector2, r: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in 14:
		out.append(at + Vector2(cos(a * TAU / 14.0) * r.x, sin(a * TAU / 14.0) * r.y))
	return out


## Contorno do tronco vestido na altura `y`, no espaço do personagem.
func _girth(y: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var tt := rig.torso.transform
	var base := Vector3(0, rig.pivot, 0)
	for v in rig.duo._skin(["Spine", "Spine1", "Spine2", "Hips", "LeftArm", "RightArm"]):
		var p := v - base
		if absf(p.y - y) < 0.02 and absf(p.x) < 0.24:
			var q := tt * p
			out.append(Vector2(q.x, q.z))
	return out


## Uma volta de corda esticada em torno dos pontos dados.
func _cord(pts: PackedVector2Array, high: float, thick: float) -> MeshInstance3D:
	var hull := Geometry2D.convex_hull(pts)
	hull.remove_at(hull.size() - 1)
	var mid := Vector2.ZERO
	for h in hull:
		mid += h / hull.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := hull.size()
	var sides := 6
	var tilt := randf_range(-0.05, 0.05)
	var spin := (hull[1] - hull[0]).cross(hull[2] - hull[1])
	for i in n:
		for j in sides:
			for q: Array in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]] if spin > 0.0 else [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]:
				var p := hull[(i + q[0]) % n]
				var out := (p - mid).normalized()
				var a: float = (j + q[1]) * TAU / sides
				var nrm := Vector3(out.x * cos(a), sin(a), out.y * cos(a))
				st.set_normal(nrm)
				st.add_vertex(Vector3(p.x + out.x * thick * 0.7, high + (p.x - mid.x) * tilt, p.y + out.y * thick * 0.7) + nrm * thick)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = Rig._textured("corda")
	add_child(m)
	return m


## Cordas cortadas: ele se levanta, a cadeira fica e a corda cai no chão.
func release() -> void:
	free_ = true
	for c in _cords:
		c.queue_free()
	_cords.clear()
	var spot := global_transform
	chair.reparent(get_parent())
	var coil: Node3D = (load("res://models/corda_rolo.glb") as PackedScene).instantiate()
	coil.position = spot * Vector3(0.45, 0.0, 0.10)
	get_parent().add_child(coil)
	Sfx.play_at("pano", global_position + Vector3.UP, -2.0)
	alight(spot * Vector3(0, 0, -0.62), rotation.y)
	_hop_secs = 0.9
	Game.rescued()


func _gaze() -> Vector2:
	if free_:
		return Vector2.ZERO
	# cabisbaixo; ergue o rosto quando alguém da equipe chega perto
	_nod += get_physics_process_delta_time()
	var d := Game.player.global_position - global_position
	var yaw := wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI)
	if d.length() < 5.0 and absf(yaw) < 1.6:
		return Vector2(clampf(yaw, -0.9, 0.9), 0.05)
	return Vector2(sin(_nod * 0.4) * 0.12, -0.55 + sin(_nod * 0.9) * 0.05)


func _physics_process(delta: float) -> void:
	_tick(delta)
	_icon.visible = active() and free_ and Game.phase != Game.Phase.ENDED
	if active() and _carried(delta):
		if mount is Vehicle and _hop <= 0.0 and not _off and (Game.player.mount is not Vehicle or Game.player._off) and absf((mount as Vehicle).speed) < 1.5:
			(mount as Vehicle).leave(self)
		_animate(delta)
		return
	if active() and _approaching(delta):
		_animate(delta)
		return
	if active() and free_ and Game.phase != Game.Phase.ENDED and Soldier.embark(self, delta, 5.6):
		_animate(delta)
		return
	if active() and not free_: # amarrado
		velocity = Vector3.ZERO
		_animate(delta)
		return
	if not active() or not free_ or Game.phase == Game.Phase.ENDED:
		_move(Vector3.ZERO, 0.0, delta)
		_animate(delta)
		return
	var lead := Game.player
	var gap := Game.flat_dist(lead.global_position, global_position)
	var dir := Vector3.ZERO
	if gap > 2.2:
		dir = _nav_dir(Game.on_nav(lead.global_position + lead.global_basis.z * 1.6))
	crouching = (lead.crouching and gap < 7.0) or (gap <= 2.2 and Game.weapons_free())
	var speed := 1.9 if crouching else (5.6 if gap > 6.0 else 3.2)
	_move((dir + _separation(Game.squad)).limit_length(1.0), speed, delta)
	if dir != Vector3.ZERO:
		_face(dir, delta)
	_animate(delta)


func hurt(amount: float, _from: Vector3) -> void:
	if not active() or aboard() or Game.flying or Game.phase == Game.Phase.ENDED:
		return
	hp -= amount * 0.5
	if hp <= 0.0:
		rig.ride = {}
		if mount is Vehicle or _pending:
			(mount as Vehicle if mount else _pending).leave(self, true)
		dead = true
		_col.set_deferred("disabled", true)
		Game.finish(false, Missions.say("refem", "lost"))
