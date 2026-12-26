class_name Vehicle
extends CharacterBody3D
## Moto ou quadriciclo. Quem o jogador controla sempre dirige; um companheiro vai na garupa, e
## outro pode vir atrás em um segundo veículo, seguindo o rastro do primeiro.
## O corpo não toca o chão: a altura e a inclinação saem do terreno debaixo de cada roda.

## Medidas no espaço do modelo: frente em -Z, chão em zero. `seats` são os quadris de quem dirige
## e da garupa; `feet`, os tornozelos; `grip`, a manopla direita.
const SPEC := {
	"moto": {"name": "moto", "engine": "moto", "top": 13.5, "accel": 7.0, "turn": 9.0, "base": 1.47, "wide": 0.34, "noise": 34.0,
		"seats": [Vector3(0, 0.97, 0.24), Vector3(0, 1.01, 0.62)], "feet": [Vector3(0.27, 0.40, 0.06), Vector3(0.24, 0.47, 0.42)], "grip": Vector3(0.40, 1.185, -0.25), "lamp": Vector3(0, 0.95, -0.58)},
	"moto_velha": {"name": "moto", "engine": "moto", "top": 12.5, "accel": 6.2, "turn": 8.5, "base": 1.52, "wide": 0.32, "noise": 34.0,
		"seats": [Vector3(0, 0.88, 0.27), Vector3(0, 0.92, 0.62)], "feet": [Vector3(0.25, 0.42, 0.14), Vector3(0.23, 0.44, 0.48)], "grip": Vector3(0.38, 1.065, -0.27), "lamp": Vector3(0, 0.86, -0.62)},
	"moto_carga": {"name": "moto de carga", "engine": "moto", "top": 11.5, "accel": 5.4, "turn": 7.5, "base": 1.37, "wide": 0.38, "noise": 34.0,
		"seats": [Vector3(0, 0.92, 0.28)], "feet": [Vector3(0.32, 0.40, 0.10)], "grip": Vector3(0.46, 1.02, -0.16), "lamp": Vector3(0, 0.88, -0.55)},
	"quadri": {"name": "quadriciclo", "engine": "quadri", "top": 10.5, "accel": 5.6, "turn": 6.5, "base": 1.27, "wide": 0.50, "noise": 30.0,
		"seats": [Vector3(0, 0.92, 0.08), Vector3(0, 0.99, 0.50)], "feet": [Vector3(0.34, 0.43, -0.12), Vector3(0.36, 0.43, 0.20)], "grip": Vector3(0.36, 1.105, -0.31), "lamp": Vector3(0, 0.80, -0.95)},
	"quadri_areia": {"name": "quadriciclo", "engine": "quadri", "top": 10.5, "accel": 5.6, "turn": 6.5, "base": 1.59, "wide": 0.50, "noise": 30.0, "raise": 0.19, "hubs": [Vector3(0.45, 0.30, -0.765), Vector3(0.42, 0.30, 0.83)],
		"seats": [Vector3(0, 0.82, 0.20), Vector3(0, 0.90, 0.58)], "feet": [Vector3(0.30, 0.42, -0.02), Vector3(0.32, 0.44, 0.32)], "grip": Vector3(0.36, 1.02, -0.31), "lamp": Vector3(0, 0.80, -0.95)},
}
const REACH := 2.3 ## de que distância se sobe
const CRUMB := 0.7 ## metros entre dois pontos do rastro

var kind := "moto"
var spec := {}
var seats: Array[Soldier] = []
var speed := 0.0
var turn := 0.0 ## quanto o guidão está virado, de -1 (esquerda) a 1
var trail: Array[Vector3] = [] ## por onde passou, para quem vem atrás
var gas := 0.0
var frame: Node3D ## o que inclina nas curvas e balança
var bikes := false
var _wheels: Array[Dictionary] = []
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _rise := 0.0 ## velocidade vertical
var _floor := 0.0
var _bob := 0.0
var _bob_v := 0.0
var _rpm := 0.0
var _loops: Array[AudioStreamPlayer3D] = []
var _on := 0.0 ## motor: 0 desligado, 1 ligado
var _noise := 0.0
var _path_gap := 0.0
var _check := 0.0
var _mud := 0.0
var _stuck := 0.0
var _ghost := false ## preso: volta ao rastro sem colidir com nada
var _warned := false
var _spot: MeshInstance3D
var _lamp: SpotLight3D
static var _hinted := false


func setup(k: String, at: Vector3, yaw: float) -> void:
	kind = k
	spec = SPEC[k]
	seats.resize(spec.seats.size())
	bikes = k.begins_with("moto")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = Game.L_VEHICLE
	collision_mask = Game.L_WORLD | Game.L_BARRIER
	for z: float in [-0.62, 0.62]:
		var s := SphereShape3D.new()
		s.radius = spec.wide
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = Vector3(0, spec.wide + 0.22, z)
		add_child(c)
	frame = Node3D.new()
	add_child(frame)
	var body: Node3D = (load("res://models/%s.glb" % k) as PackedScene).instantiate()
	body.position.y = spec.get("raise", 0.0)
	frame.add_child(body)
	if spec.has("hubs"): # veio sem rodas: usa as do outro quadriciclo
		var donor: Node3D = (load("res://models/quadri.glb") as PackedScene).instantiate()
		for i in 4:
			var w: Node3D = donor.get_node(["roda_fe", "roda_fd", "roda_te", "roda_td"][i])
			w.owner = null
			w.reparent(frame, false)
			w.position = spec.hubs[i / 2] * Vector3(-1 if i % 2 == 0 else 1, 1, 1)
			_wheels.append({"node": w, "r": 0.30, "front": i < 2})
		donor.free()
	for w: Node in body.get_children():
		if String(w.name).begins_with("roda"):
			_wheels.append({"node": w, "r": (w as Node3D).position.y, "front": String(w.name).begins_with("roda_f")})
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 95.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.5 if bikes else 2.0, 3.0)
	plane.material = ShaderMaterial.new()
	plane.material.shader = load("res://shaders/contact.gdshader")
	_spot = MeshInstance3D.new()
	_spot.mesh = plane
	_spot.position.y = 0.05
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spot.visibility_range_end = 40.0
	add_child(_spot)
	for id: String in ["lenta", "acelera"]:
		var p := AudioStreamPlayer3D.new()
		p.stream = load("res://sons/%s_%s_1.ogg" % [spec.engine, id])
		p.stream.loop = true
		p.unit_size = 9.0
		p.max_distance = 170.0
		p.volume_db = -80.0
		add_child(p)
		_loops.append(p)
	_yaw = yaw
	position = at
	_settle(true)


# --- quem está em cima --------------------------------------------------------------

func driver() -> Soldier:
	return seats[0]


func free_seat() -> int:
	return seats.find(null, 1)


## Onde fica quem senta em `i`: a origem do personagem é o chão debaixo do banco.
func seat_xf(i: int) -> Transform3D:
	return frame.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, spec.seats[i].z))


## Postura de cada lugar, no espaço de quem senta. Ver Rig.sit.
func pose(i: int) -> Dictionary:
	var hip: Vector3 = spec.seats[i]
	var o := Vector3(0, 0, hip.z)
	var foot: Vector3 = spec.feet[i] - o
	var out := {"hip": hip - o, "feet": [foot * Vector3(-1, 1, 1), foot], "bend": 0.30 if bikes else 0.20}
	if i == 0:
		var g: Vector3 = spec.grip - o
		out.hands = [g * Vector3(-1, 1, 1), g]
		out.style = "guiao"
	else: # segura a cintura de quem dirige
		var front: float = spec.seats[0].z - hip.z
		out.hands = [Vector3(-0.19, spec.seats[0].y + 0.17, front + 0.02), Vector3(0.19, spec.seats[0].y + 0.17, front + 0.02)]
		out.style = "garupa"
		out.bend = 0.12
	return out


func offer(who: Soldier) -> Dictionary:
	if seats[0] == null:
		return {"label": "Subir %s" % ("no quadriciclo" if not bikes else "na moto"), "time": 0.2, "action": mount.bind(who, 0)}
	return {}


func mount(who: Soldier, i: int) -> void:
	seats[i] = who
	who.board(self, i)
	if i == 0:
		collision_layer = 0
		trail.clear()
		if _on == 0.0:
			_on = 0.01
			Sfx.play_at(spec.engine + "_liga", global_position + Vector3.UP * 0.5)
		if who == Game.player and not _hinted and Game.phase != Game.Phase.BASE:
			_hinted = true
			Game.say("W acelera, S freia e dá ré, A e D viram. Espere a equipe subir. O motor se ouve de longe!", 6.0)


## Desce pelo lado livre: esquerda, direita ou atrás.
func leave(who: Soldier, tossed := false) -> void:
	var i := seats.find(who)
	if i < 0:
		return
	seats[i] = null
	var spot := global_position
	for way: Vector3 in [Vector3(-1.05, 0, 0.1), Vector3(1.05, 0, 0.1), Vector3(-0.9, 0, 1.3), Vector3(0.9, 0, 1.3), Vector3(0, 0, 1.9)]:
		if i == 1 and seats[0] == null and way.x < 0.0: # os dois descem juntos: um para cada lado
			continue
		spot = global_position + Basis(Vector3.UP, _yaw) * way
		if _free(spot):
			break
	spot.y = height(spot) + 0.05
	who.alight(spot, _yaw, Vector3(velocity.x, 0, velocity.z) if tossed else Vector3.ZERO)
	if seats[0] == null:
		gas = 0.0
		_check = 0.0
		if seats.count(null) == seats.size():
			Sfx.play_at(spec.engine + "_desliga", global_position + Vector3.UP * 0.5)
			_on = 0.0


## Dá o guidão a quem está na garupa.
func swap() -> void:
	var a := seats[0]
	seats[0] = seats[1]
	seats[1] = a
	for i in 2:
		if seats[i]:
			seats[i].board(self, i)


func _free(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.34
	q.shape = s
	q.transform.origin = Vector3(p.x, height(p) + 0.9, p.z)
	q.collision_mask = Game.L_WORLD | Game.L_BARRIER
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# --- direção ------------------------------------------------------------------------

static func height(p: Vector3) -> float:
	return Ragdoll.ground(p, true) if Relief.grid else 0.0


func forward() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


func _physics_process(delta: float) -> void:
	var d := driver()
	if d == null and absf(speed) < 0.05 and _rise == 0.0 and _on == 0.0: # parado e vazio
		if _loops[0].playing:
			_engine(delta)
		return
	var steer := 0.0
	gas = 0.0
	var brake := 0.0
	if d and d.active() and d._hop <= 0.0 and Game.phase != Game.Phase.ENDED:
		if d == Game.player:
			gas = Input.get_action_strength("forward") - Input.get_action_strength("back")
			steer = Input.get_action_strength("right") - Input.get_action_strength("left")
		else:
			var order := _follow(delta)
			gas = order.x
			steer = order.y
			brake = order.z
	elif d == null or Game.phase == Game.Phase.ENDED:
		brake = 1.0
	_drive(gas, steer, brake, delta)
	_engine(delta)
	if d:
		_run_over()
		if trail.is_empty() or Game.flat_dist(trail[-1], global_position) > CRUMB:
			trail.append(global_position)
			if trail.size() > 160:
				trail.pop_front()


func _drive(push: float, steer: float, brake: float, delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		_path_gap = Game.world.path_dist(Vector2(global_position.x, global_position.z)) if Relief.grid else 0.0
	# fora do rastro o mato segura; morro acima também
	var top: float = spec.top * lerpf(1.0, 0.68, smoothstep(2.0, 5.0, _path_gap)) * (0.55 if Game.phase == Game.Phase.BASE else 1.0)
	var grip := 1.0 if _rise == 0.0 or global_position.y - _floor < 0.05 else 0.0
	if push * speed < -0.05 or brake > 0.0: # freio
		speed = move_toward(speed, 0.0, 12.0 * maxf(absf(push), brake) * grip * delta)
	elif push > 0.0:
		speed += spec.accel * push * maxf(-0.6, 1.0 - speed / top) * grip * delta
	elif push < 0.0:
		speed = maxf(speed + spec.accel * 0.6 * push * grip * delta, -2.6)
	else:
		speed = move_toward(speed, 0.0, (1.6 + 0.22 * absf(speed)) * grip * delta)
	speed -= 6.0 * sin(_pitch) * grip * delta if absf(speed) > 0.4 or push != 0.0 else 0.0
	turn = move_toward(turn, clampf(steer, -1.0, 1.0), delta * (5.0 if steer != 0.0 else 7.0))
	var rate := minf(absf(speed) / 1.25, float(spec.turn) / maxf(absf(speed), 1.0)) * turn * signf(speed) # curva aberta quando corre
	rate = clampf(rate, -2.3, 2.3) * lerpf(0.25, 1.0, grip)
	_yaw = wrapf(_yaw - rate * delta, -PI, PI)
	_roll = lerpf(_roll, atan(speed * rate / 9.8) * -0.85 if bikes else speed * rate * 0.008, 1.0 - exp(-delta * 7.0))
	_ford(delta)
	var fwd := forward()
	var was := global_position
	var asked := speed
	velocity = fwd * speed * cos(_pitch)
	if asked != 0.0:
		move_and_slide()
		var got := (global_position - was).dot(fwd) / delta / maxf(0.5, cos(_pitch))
		if absf(asked) > 0.5 and got * signf(asked) < absf(asked) * 0.80: # bateu
			var lost := absf(asked) - maxf(0.0, got * signf(asked))
			speed = signf(asked) * maxf(0.0, got * signf(asked))
			if lost > 3.0:
				_crash(lost)
	velocity = (global_position - was) / delta
	_settle(false, delta)
	velocity.y = _rise
	if absf(speed) > 3.0 and absf(rate * speed) > float(spec.turn) * 0.86 and _mud <= 0.0 and _path_gap < 2.0:
		_mud = 0.5
		Sfx.play_at("derrapa", global_position, -10.0)
	_mud -= delta
	if push > 0.5 and absf(speed) > 1.0 and fmod(_mud, 0.16) < delta and grip > 0.0 and wet() < 1.5:
		Fx.puff(global_position - fwd * 0.9 + Vector3.UP * 0.12, Game.world.dust(Color(0.40, 0.34, 0.24, 0.16)), 3.0, 0.5)
	for w in _wheels:
		w.spin = fmod(w.get("spin", 0.0) - speed / w.r * delta, TAU)
		(w.node as Node3D).basis = Basis(Vector3.UP, -turn * 0.42 * (1.0 - 0.6 * minf(1.0, absf(speed) / 9.0)) if w.front else 0.0) * Basis(Vector3.RIGHT, w.spin)


func wet() -> float:
	return Game.world.wet if Game.world else 0.0


## Altura e inclinação pelo chão debaixo das rodas; em lombada, sai do chão e cai.
func _settle(snap: bool, delta := 0.016) -> void:
	var half := forward() * float(spec.base) * 0.5
	var at := global_position if is_inside_tree() else position
	var hf := height(at + half)
	var hr := height(at - half)
	var y := (hf + hr) * 0.5
	var want := atan2(hf - hr, float(spec.base))
	if snap:
		_floor = y
		_pitch = want
		at.y = y
	else:
		var climb := clampf((y - _floor) / delta, -7.0, 7.0)
		_floor = y
		if at.y > y + 0.04 or (_rise - climb > 3.2 and absf(speed) > 5.0): # no ar
			_rise -= Soldier.GRAVITY * delta
			at.y += _rise * delta
			if at.y <= y:
				_bob_v += _rise * 0.35
				if _rise < -4.0:
					Sfx.play_at("batida", at, -16.0)
				at.y = y
				_rise = climb
			_pitch = lerpf(_pitch, want, 1.0 - exp(-delta * 3.0))
		else:
			_bob_v -= clampf(climb - _rise, -3.0, 3.0) * 0.10
			at.y = lerpf(at.y, y, 1.0 - exp(-delta * 25.0))
			_rise = climb if absf(speed) > 0.1 else 0.0
			_pitch = lerpf(_pitch, want, 1.0 - exp(-delta * 12.0))
		_bob_v += (-190.0 * _bob - 13.0 * _bob_v) * delta
		_bob = clampf(_bob + _bob_v * delta, -0.09, 0.09)
	if is_inside_tree():
		global_position = at
	else:
		position = at
	rotation = Vector3(_pitch, _yaw, 0)
	# descanso lateral: a moto parada e vazia fica tombada para a esquerda
	var rest := 0.14 if bikes and driver() == null else 0.0
	var side := 0.0
	if Relief.grid and not bikes: # quadriciclo acompanha a inclinação de lado
		var r := Basis(Vector3.UP, _yaw).x * 0.4
		side = atan2(height(at + r) - height(at - r), 0.8)
	frame.rotation.z = _roll + rest + side
	frame.position.y = _bob


## Água funda afoga o motor: o veículo para na beira.
func _ford(_delta: float) -> void:
	if not Relief.grid or absf(global_position.z - 10.0) > 8.0 or speed == 0.0:
		return
	var nose := global_position + forward() * (float(spec.base) * 0.5 + 0.35) * signf(speed)
	var on_rope := absf(nose.x - World.ROPE_X) < 1.3 and nose.z > World.BANK_N and nose.z < World.BANK_S
	if height(nose) < Relief.WATER - 0.22 or on_rope:
		speed = 0.0
		if driver() == Game.player and not _warned:
			_warned = true
			get_tree().create_timer(6.0).timeout.connect(func() -> void: _warned = false)
			Game.say("A ponte de corda não aguenta o peso." if on_rope else "Fundo demais para o motor. Passe pela ponte ou desça e atravesse a pé.", 4.0)


func _crash(lost: float) -> void:
	Sfx.play_at("batida", global_position, linear_to_db(clampf(lost / 7.0, 0.3, 1.2)))
	_bob_v += 0.6
	for s in seats:
		if s == Game.player:
			Game.camera.kick(minf(lost * 0.35, 3.0))
		if s and lost > 6.5 and Game.phase != Game.Phase.BASE:
			s.hurt((lost - 5.0) * 3.0, global_position + forward())


## Quem fica na frente de um veículo depressa é atropelado.
func _run_over() -> void:
	if absf(speed) < 4.5:
		return
	var nose := global_position + forward() * 0.9 * signf(speed)
	for e in Game.enemies:
		if not e.dead and Game.flat_dist(e.global_position, nose) < 0.55 + spec.wide and absf(e.global_position.y - global_position.y) < 1.5:
			var blow := absf(speed) * 13.0
			e._jolt(blow, global_position - forward() * 2.0)
			e.rig.push = forward() * minf(4.0, absf(speed) * 0.4) + Vector3.UP * 1.2
			e.hurt(blow, global_position)
			speed *= 0.72
			_crash(2.4)


# --- companheiro ao guidão ------------------------------------------------------------

## Segue o rastro do veículo do jogador. Devolve acelerador, guidão e freio.
func _follow(delta: float) -> Vector3:
	var lead := Game.player.mount as Vehicle
	if lead == null or lead == self:
		_ghost = false
		return Vector3(0, 0, 1)
	var gap := Game.flat_dist(lead.global_position, global_position)
	if gap < 4.6 or lead.trail.size() < 2:
		_stuck = 0.0
		return Vector3(0, 0, 1)
	var near := 0
	var best := INF
	for i in lead.trail.size():
		var g := Game.flat_dist(lead.trail[i], global_position)
		if g <= best:
			best = g
			near = i
	if lead.trail.size() - near < 6 and gap < 7.0 and lead.speed < 2.0:
		return Vector3(0, 0, 1)
	var goal := lead.trail[mini(near + 2 + int(absf(speed) * 0.28), lead.trail.size() - 1)]
	if gap > 42.0: # ficou para trás de vez: reaparece mais adiante, fora da vista
		var spot := lead.trail[maxi(0, lead.trail.size() - 26)]
		var d := spot - Game.camera.eye()
		var here := global_position - Game.camera.eye()
		if d.dot(Game.camera.look_dir()) < -4.0 and here.dot(Game.camera.look_dir()) < 0.0:
			global_position = spot
			_settle(true)
			return Vector3.ZERO
	var off := wrapf(atan2(-(goal.x - global_position.x), -(goal.z - global_position.z)) - _yaw, -PI, PI)
	# preso em uma árvore: atravessa até reencontrar o rastro, por onde se sabe que dá para passar
	_stuck = _stuck + delta if absf(speed) < 0.6 else maxf(0.0, _stuck - delta * 2.0)
	if _stuck > 0.9:
		_ghost = true
	if _ghost:
		var to := lead.trail[mini(near + 2, lead.trail.size() - 1)]
		var step := global_position.move_toward(to, 4.0 * delta)
		global_position = Vector3(step.x, global_position.y, step.z)
		_yaw = lerp_angle(_yaw, atan2(-(to.x - step.x), -(to.z - step.z)), 1.0 - exp(-delta * 5.0))
		speed = 2.0
		_ghost = best > 0.45
		_stuck = 0.0
		return Vector3.ZERO
	var want := clampf((gap - 4.0) * 1.5, 1.6, float(spec.top) * 1.2) * lerpf(1.0, 0.35, smoothstep(0.3, 1.2, absf(off)))
	return Vector3(clampf((want - speed) * 1.2, 0.0, 1.0) * (1.6 if gap > 12.0 else 1.0), clampf(-off * 2.4, -1.0, 1.0), clampf((speed - want) * 0.25, 0.0, 1.0))


# --- som, luz e barulho -----------------------------------------------------------------

func _engine(delta: float) -> void:
	var on := _on > 0.0
	_on = minf(1.0, _on + delta / 1.1) if on else 0.0
	# marchas: a rotação sobe dentro de cada uma e cai na troca
	var v := absf(speed)
	var gears := [0.0, 3.4, 6.2, 9.2, 20.0]
	var want := 0.0
	for i in 4:
		if v >= gears[i] and v < gears[i + 1]:
			want = lerpf(0.10 if i == 0 else 0.42, 1.0, (v - gears[i]) / (minf(gears[i + 1], spec.top) - gears[i]))
	want = clampf(want * lerpf(0.72, 1.0, maxf(0.0, gas)) + 0.12 * maxf(0.0, gas), 0.0, 1.1)
	_rpm = lerpf(_rpm, want if on else 0.0, 1.0 - exp(-delta * 7.0))
	for i in 2:
		var p := _loops[i]
		var k := (1.0 - smoothstep(0.10, 0.45, _rpm)) if i == 0 else smoothstep(0.08, 0.40, _rpm)
		k *= smoothstep(0.55, 1.0, _on)
		if k > 0.01 and not p.playing and on:
			p.play(randf() * 2.0)
		elif k <= 0.01 and not on and p.playing:
			p.stop()
		p.volume_db = linear_to_db(maxf(0.0001, k)) + (-7.0 if i == 0 else lerpf(-8.0, -3.0, maxf(0.0, gas)))
		p.pitch_scale = 0.94 + 0.9 * _rpm if i == 0 else 0.62 + 0.62 * _rpm
	if on and driver() and Game.phase not in [Game.Phase.BASE, Game.Phase.ENDED]:
		_noise -= delta
		if _noise <= 0.0:
			_noise = 0.45
			Game.noise(global_position, lerpf(10.0, spec.noise, clampf(_rpm, 0.0, 1.0)))
	var dark: bool = Game.world != null and Game.world.clima == "noite"
	var lit := on and dark and driver() == Game.player # um farol só: cada luz pesa na placa de vídeo integrada
	if lit and _lamp == null:
		_lamp = SpotLight3D.new()
		_lamp.position = spec.lamp
		_lamp.rotation.x = -0.07
		_lamp.spot_range = 32.0
		_lamp.spot_angle = 33.0
		_lamp.light_energy = 16.0
		_lamp.light_color = Color(1.0, 0.90, 0.70)
		frame.add_child(_lamp)
	if _lamp:
		_lamp.visible = lit
