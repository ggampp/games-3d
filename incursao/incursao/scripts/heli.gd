class_name Heli
extends Node3D
## Helicóptero de transporte: leva o esquadrão da base à missão e de volta. A porta fica do lado
## esquerdo; lá dentro, quatro lugares em um banco que vai de um lado ao outro, virado para a frente. Os gestos de entrar,
## sair e descer pela corda estão em heli_steps.gd.

const DOOR := Vector3(-2.75, 0, HeliSteps.LANE) ## onde se embarca, no chão, ao lado da porta
const FLOOR := 1.22 ## piso da cabine
const BENCH := [Vector3(0.98, FLOOR, -2.84), Vector3(0.33, FLOOR, -2.84), Vector3(-0.33, FLOOR, -2.84), Vector3(-0.98, FLOOR, -2.84)] ## do fundo para a porta
const HULL := [[Vector3(2.9, 2.6, 8.6), Vector3(0, 2.1, -3.2)], [Vector3(0.9, 1.4, 6.6), Vector3(0, 3.0, 4.3)]]
const GEAR := [2.25, 0.9, Vector3(0, 0.95, -1.3)] ## trem de pouso: raio, altura e lugar; redondo, para quem encosta escorregar
const REACH := 2.6

enum Mode { PARKED, ARRIVE, LEAVE, HOVER }

var mode := Mode.PARKED
var seats: Array[Soldier] = [null, null, null, null]
var spin := 0.0 ## giro do rotor, de 0 a 1
var power := 0.0 ## para onde o giro vai
var t := 0.0 ## andamento do voo, de 0 a 1
var secs := 8.0
var spot := Vector3.ZERO ## onde pousa ou de onde sai
var hover := 0.0 ## chegando, a que altura para; zero pousa
var ground := 0.0 ## altura do chão debaixo dele
var line: Array[Soldier] = [] ## fila na porta
var ropes: Array[Dictionary] = [] ## cordas de descida: nó, comprimento, estado
var far := Vector3.ZERO ## de onde vem ou para onde vai
var face := 0.0 ## rumo no chão
var film: Camera3D ## câmera das cenas de voo; nula fora delas
var shot := -1
var _rotor: Node3D
var _tail: Node3D
var _ladder: Node3D ## escada da porta: gira para baixo da barriga quando sai do chão
var _outside: AudioStreamPlayer3D
var _cabin: AudioStreamPlayer
var _hull: StaticBody3D
var _dust := 0.0
var _was := Vector3.ZERO
var _speed := Vector3.ZERO
var _lean := Vector3.ZERO
var _eye := Vector3.ZERO ## câmera parada no chão
var _mix := 0.0 ## passagem suave de um plano para o outro
var hum := false ## na tela do mapa, só se ouve de dentro


func _init() -> void:
	name = "heli"


func _ready() -> void:
	var body: Node3D = (load("res://models/helicoptero.glb") as PackedScene).instantiate()
	add_child(body)
	_rotor = body.get_node("rotor")
	_fittings()
	_tail = body.get_node("cauda")
	_outside = AudioStreamPlayer3D.new()
	_outside.stream = load("res://sons/heli_voo_1.ogg")
	_outside.stream.loop = true
	_outside.unit_size = 26.0
	_outside.max_distance = 300.0
	_outside.position = Vector3(0, 3, 0)
	add_child(_outside)
	_cabin = AudioStreamPlayer.new()
	_cabin.stream = load("res://sons/heli_cabine_1.ogg")
	_cabin.stream.loop = true
	add_child(_cabin)
	_hull = StaticBody3D.new()
	_hull.collision_layer = 0
	_hull.collision_mask = 0
	for h: Array in HULL:
		var s := BoxShape3D.new()
		s.size = h[0]
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = h[1]
		_hull.add_child(c)
	var legs := CylinderShape3D.new()
	legs.radius = GEAR[0]
	legs.height = GEAR[1]
	var round_ := CollisionShape3D.new()
	round_.shape = legs
	round_.position = GEAR[2]
	_hull.add_child(round_)
	add_child(_hull)


func solid(on: bool) -> void:
	_hull.collision_layer = Game.L_WORLD if on else 0


# --- lugares ------------------------------------------------------------------------

func seat_xf(i: int) -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, BENCH[i])


func pose(_i: int) -> Dictionary:
	return {"hip": Vector3(0, HeliSteps.SEAT, 0.0), "feet": [Vector3(-0.15, 0.11, -0.44), Vector3(0.15, 0.11, -0.44)], "bend": 0.10, "style": "banco", "heli": true}


func door() -> Vector3:
	var p := global_transform * DOOR
	return Vector3(p.x, Vehicle.height(p), p.z)


## Por onde ir a pé até a porta: quem está do outro lado ou atrás dá a volta pelo nariz ou pela lateral.
func round_to_door(from: Vector3) -> Vector3:
	var p := global_transform.affine_inverse() * from
	var to := DOOR
	if p.x > -1.9 and p.z > -8.2 and p.z < 8.0: # encostado no casco ou do lado de lá
		if p.x < 0.0: # atrás da porta, do lado certo: afasta-se da lateral
			to = Vector3(-3.2, 0, minf(p.z, 1.6))
		else:
			to = Vector3(maxf(p.x, 2.9), 0, -8.9) if p.z < 2.0 or p.x < 2.4 else Vector3(3.4, 0, 0)
	elif p.x > -1.9 and p.z <= -8.2: # já no nariz
		to = Vector3(-3.0, 0, -8.6)
	elif p.x > -2.9 and p.z > -2.6: # logo atrás do trem de pouso
		to = Vector3(-3.4, 0, p.z - 0.6)
	elif p.x > -1.9: # atrás da cauda
		to = Vector3(-3.4, 0, 6.0)
	return global_transform * to


func on_ground() -> bool:
	return mode == Mode.PARKED


## Guarda um lugar e entra na fila da porta; `quick` já põe sentado, sem o gesto.
func take(who: Soldier, quick := false) -> void:
	var i := seats.find(null)
	if i < 0 or who in seats:
		return
	seats[i] = who
	if quick or Game.flat_dist(who.global_position, door()) > 9.0:
		who.board(self, i, true)
	else:
		line.append(who)
		who.approach(self, i)


## Onde ficar em pé: ao lado do estribo, se é a vez dele, ou atrás de quem espera.
func step_spot(_i: int, who: Soldier) -> Vector3:
	var k := maxi(0, line.find(who))
	if k == 0 and not _door_free(HeliSteps.NEAR):
		k = 1
	var p := global_transform * Vector3(HeliSteps.WAIT_X - 0.85 * k, 0, HeliSteps.LANE - 0.30 * k)
	return Vector3(p.x, Vehicle.height(p), p.z)


## É a vez dele, e quem subiu antes já saiu da porta.
func turn(who: Soldier) -> bool:
	return line.find(who) <= 0 and _door_free()


func _door_free(after := HeliSteps.CLEAR) -> bool:
	return seats.all(func(s: Soldier) -> bool: return s == null or s.mount != self or s._way.is_empty() or s._way_t() > after)


## Desistiu ou caiu antes de entrar.
func leave(who: Soldier, _tossed := false) -> void:
	who._pending = null
	line.erase(who)
	if who in seats:
		seats[seats.find(who)] = null


func _ground_at(x: float, z: float) -> float:
	var p := global_transform * Vector3(x, 0, z)
	return Vehicle.height(p) - global_position.y


func way_in(who: Soldier, i: int) -> Dictionary:
	return HeliSteps.enter(i, who.rig, _ground_at(HeliSteps.WAIT_X, HeliSteps.LANE))


## Desce pela porta e, já no chão, corre até `at` e ajoelha virado para `yaw`.
func unload(who: Soldier, at: Vector3, yaw: float) -> void:
	var i := seats.find(who)
	if i >= 0:
		who.rig.captured = Passada.on
		who.get_off(HeliSteps.leave(i, who.rig, _ground_at(-2.8, HeliSteps.LANE)), at, yaw)


## Desce pela corda `n`.
func rope_down(who: Soldier, n: int, at: Vector3, yaw: float) -> void:
	var i := seats.find(who)
	if i >= 0:
		var r: Vector3 = HeliSteps.ROPES[n]
		ropes[n].who = who
		who.rig.captured = Passada.on
		who.get_off(HeliSteps.slide(i, who.rig, _ground_at(r.x, r.z), n), at, yaw)


## Já saiu: libera o lugar.
func vacate(who: Soldier) -> void:
	if who in seats:
		seats[seats.find(who)] = null
	who.collision_layer = Game.L_SQUAD
	for r in ropes:
		if r.who == who:
			r.who = null


## Põe no chão sem gesto nenhum, para quem pula a cena.
func put_down(who: Soldier, at: Vector3, yaw: float) -> void:
	vacate(who)
	who.land(at, yaw)


# --- estribo e cordas ---------------------------------------------------------------------

## O modelo tem a soleira a mais de um metro do chão e nenhum degrau: ganha uma escada de dois, que se
## recolhe em voo, e as lanças das cordas.
func _fittings() -> void:
	var steel := Rig._textured("metal")
	var bar := func(on: Node3D, a: Vector3, b: Vector3, r: float) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = a.distance_to(b)
		c.radial_segments = 8
		c.rings = 0
		var m := MeshInstance3D.new()
		m.mesh = c
		m.material_override = steel
		m.transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
		on.add_child(m)
	_ladder = Node3D.new()
	_ladder.position = Vector3(-1.38, 1.08, HeliSteps.LANE) # dobradiça, na beira da soleira
	add_child(_ladder)
	var low: Vector3 = HeliSteps.TREADS[0] - _ladder.position
	var high: Vector3 = HeliSteps.TREADS[1] - _ladder.position
	for z: float in [-0.36, 0.36]:
		bar.call(_ladder, Vector3(0, 0, z), Vector3(low.x + 0.02, low.y - 0.03, z), 0.024)
		bar.call(_ladder, Vector3(high.x, high.y - 0.02, z), Vector3(0.10, -0.22, z), 0.014)
	for h: Vector3 in [low, high]:
		var tread := BoxMesh.new()
		tread.size = Vector3(0.25, 0.035, 0.76)
		var m := MeshInstance3D.new()
		m.mesh = tread
		m.material_override = steel
		m.position = Vector3(h.x, h.y - 0.018, 0)
		_ladder.add_child(m)
	for r: Vector3 in HeliSteps.ROPES:
		bar.call(self, Vector3(-1.15, 3.12, r.z), r + Vector3(-0.05, 0.05, 0), 0.032)


## Joga as cordas: caem até o chão, e a sobra se amontoa.
func drop_ropes() -> void:
	var green := StandardMaterial3D.new()
	green.albedo_texture = load("res://art/texturas/corda.png")
	green.albedo_color = Color(0.34, 0.42, 0.24)
	green.roughness = 1.0
	green.uv1_triplanar = true
	green.uv1_scale = Vector3.ONE * 9.0
	for r: Vector3 in HeliSteps.ROPES:
		var c := CylinderMesh.new()
		c.top_radius = 0.024
		c.bottom_radius = 0.024
		c.height = 0.1
		c.radial_segments = 8
		c.rings = 0
		var m := MeshInstance3D.new()
		m.mesh = c
		m.material_override = green
		get_parent().add_child(m)
		var top := global_transform * r
		ropes.append({"node": m, "at": r, "top": top, "low": Vehicle.height(top), "len": 0.1, "v": 1.0, "who": null, "tied": true, "sway": 1.0, "pile": null, "skin": green})
	Sfx.play_at("corda_joga", global_transform * HeliSteps.ROPES[0] + Vector3.DOWN * 4.0, 3.0)


## Solta as cordas, que caem no chão.
func cut_ropes() -> void:
	for r in ropes:
		r.tied = false
		r.v = 0.5


func _rope_step(delta: float) -> void:
	for r in ropes:
		var node: MeshInstance3D = r.node
		if r.tied:
			r.top = global_transform * (r.at as Vector3)
			var whole: float = r.top.y - r.low
			if r.len < whole:
				r.v += 16.0 * delta
				r.len = minf(whole, r.len + r.v * delta)
				if r.len >= whole and r.pile == null:
					_pile(r)
			else:
				r.len = whole
		elif r.len > 0.05:
			r.v += 18.0 * delta
			r.top.y -= r.v * delta
			r.len = maxf(0.05, r.top.y - r.low)
			if r.len <= 0.05:
				node.visible = false
				(r.pile as Node3D).scale = Vector3(1.25, 1.7, 1.25)
				Sfx.play_at("corda_cai", r.top)
		else:
			continue
		(node.mesh as CylinderMesh).height = r.len
		r.sway = move_toward(r.sway, 0.0 if r.who else 1.0, delta * 1.5)
		var c := Time.get_ticks_msec() * 0.001 + float(r.at.z)
		var tilt := Basis.from_euler(Vector3(sin(c * 1.7), 0, sin(c * 1.2 + 1.0)) * 0.018 * r.sway)
		node.global_transform = Transform3D(tilt, r.top - tilt.y * r.len * 0.5)


func _pile(r: Dictionary) -> void:
	var coil: Node3D = (load("res://models/corda_rolo.glb") as PackedScene).instantiate()
	get_parent().add_child(coil)
	coil.global_position = Vector3(r.top.x, r.low, r.top.z) - global_basis.x.normalized() * 0.30
	coil.rotation.y = randf() * TAU
	for m: MeshInstance3D in coil.find_children("*", "MeshInstance3D", true, false):
		m.material_override = r.skin
	r.pile = coil
	Fx.puff(coil.global_position, Game.world.dust(Color(0.46, 0.42, 0.32, 0.3)), 1.2, 0.8)


# --- voo -------------------------------------------------------------------------------

func start_engine() -> void:
	if power < 1.0:
		power = 1.0
		Sfx.play_at("heli_liga", global_position + Vector3.UP * 3.0, 2.0)


func stop_engine() -> void:
	if power > 0.0:
		power = 0.0
		Sfx.play_at("heli_desliga", global_position + Vector3.UP * 3.0, 2.0)


func arrive(at: Vector3, yaw: float, from: Vector3, time: float, high := 0.0) -> void:
	mode = Mode.ARRIVE
	hover = high
	ground = at.y
	spot = at
	face = yaw
	far = at + from
	secs = time
	t = 0.0
	spin = 1.0
	power = 1.0
	solid(false)
	_place(0.0, true)


func depart(to: Vector3, time: float) -> void:
	mode = Mode.LEAVE
	if hover == 0.0:
		ground = global_position.y
	spot = global_position
	face = rotation.y
	far = spot + to
	secs = time
	t = 0.0
	power = 1.0
	spin = 1.0
	solid(false)
	_was = global_position


func _physics_process(delta: float) -> void:
	spin = move_toward(spin, power, delta / (5.0 if power > spin else 9.0))
	_rotor.rotate_y(delta * 27.0 * spin * spin)
	_tail.rotate_x(delta * 41.0 * spin * spin)
	if mode != Mode.PARKED:
		t = minf(1.0, t + delta / secs)
		_place(delta)
		if t >= 1.0:
			if mode == Mode.ARRIVE and hover > 0.0:
				mode = Mode.HOVER
			elif mode == Mode.ARRIVE:
				mode = Mode.PARKED
				rotation = Vector3(0, face, 0)
				solid(true)
			elif film == null:
				queue_free()
	var up := 1.0 if mode != Mode.PARKED and global_position.y - ground > 1.2 else 0.0
	_ladder.rotation.z = move_toward(_ladder.rotation.z, up * 2.3, delta * (60.0 if mode == Mode.ARRIVE and t < 0.1 else 2.2))
	_rope_step(delta)
	_wash(delta)
	var inside := shot == 1 and film != null or hum
	if spin > 0.02 and not _outside.playing:
		_outside.play()
	elif spin <= 0.02 and _outside.playing:
		_outside.stop()
	_outside.volume_db = linear_to_db(maxf(0.0001, spin * spin)) + (-12.0 if inside else 0.0)
	_outside.pitch_scale = 0.55 + 0.45 * spin
	if inside != _cabin.playing:
		_cabin.playing = inside


## Lugar, inclinação e rumo em um instante do voo.
func _place(delta: float, snap := false) -> void:
	var p: Vector3
	var want := face
	if mode in [Mode.ARRIVE, Mode.HOVER]: # chega de longe, freia em cima da clareira e desce reto
		var k := 1.0 - pow(1.0 - clampf(t / 0.72, 0.0, 1.0), 2.3)
		var y := lerpf(far.y, spot.y + maxf(9.0, hover + 3.0), smoothstep(0.0, 0.70, t))
		y = lerpf(y, spot.y + hover, smoothstep(0.60, 1.0, t))
		p = Vector3(lerpf(far.x, spot.x, k), y, lerpf(far.z, spot.z, k))
		want = lerp_angle(atan2(far.x - spot.x, far.z - spot.z), face, smoothstep(0.30, 0.72, t))
	else: # sobe reto, abaixa o nariz e vai embora
		var k := pow(smoothstep(0.0, 1.0, clampf((t - 0.22) / 0.78, 0.0, 1.0)), 1.7)
		p = Vector3(lerpf(spot.x, far.x, k), lerpf(spot.y, spot.y + 9.0, smoothstep(0.02, 0.45, t)) + (far.y - spot.y - 9.0) * k, lerpf(spot.z, far.z, k))
		want = lerp_angle(face, atan2(spot.x - far.x, spot.z - far.z), smoothstep(0.20, 0.62, t))
	var air := smoothstep(0.3, 3.0, p.y - ground)
	var c := Time.get_ticks_msec() * 0.001
	p += Vector3(sin(c * 0.9) * 0.10, sin(c * 1.3) * 0.09, cos(c * 0.7) * 0.10) * air
	if snap:
		_was = p
		_speed = Vector3.ZERO
	global_position = p
	if delta > 0.0: # inclina para onde acelera
		var v := (p - _was) / delta
		var acc := (v - _speed) / delta
		_speed = _speed.lerp(v, 1.0 - exp(-delta * 6.0))
		_was = p
		var own := Basis(Vector3.UP, want).inverse() * (acc.limit_length(9.0) * 0.022 + v * Vector3(1, 0, 1) * 0.0045)
		_lean = _lean.lerp(Vector3(clampf(own.z, -0.26, 0.26), 0, clampf(-own.x, -0.22, 0.22)), 1.0 - exp(-delta * 1.6))
	rotation = Vector3(_lean.x * air, want, _lean.z * air)


## Vento do rotor: poeira no chão, e ninguém fica debaixo de quem está pousando.
func _wash(delta: float) -> void:
	var low := global_position.y - ground if mode != Mode.PARKED else 0.0
	if spin < 0.6 or low > 12.0:
		return
	_dust -= delta
	if _dust <= 0.0:
		_dust = 0.09
		var a := randf() * TAU
		var p := global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.5, 7.5)
		p.y = Vehicle.height(p) + 0.35
		Fx.puff(p, Game.world.dust(Color(0.46, 0.42, 0.32, 0.13 * spin * (1.0 - low / 13.0))), 5.0, 0.8)
	if mode == Mode.ARRIVE and low < 6.0 and hover == 0.0:
		for s: Soldier in Game.squad + ([Game.world.hostage] if Game.world.hostage else []):
			var at := global_transform.affine_inverse() * s.global_position
			if s.mount == null and absf(at.x) < 2.3 and at.z > -7.4 and at.z < 7.2:
				s.global_position += global_basis.x.normalized() * (-1.0 if at.x < 0.3 else 1.0) * delta * 4.5


# --- câmera das cenas ---------------------------------------------------------------------

## Liga a câmera de cena. 0: no chão, acompanhando; 1: do lado de fora da porta, voando junto;
## 2: de fora, ao lado, com o helicóptero inteiro; 3: no chão, mostrando dele até a ponta das cordas.
func roll(which: int, from := Vector3.INF) -> void:
	if film == null:
		film = Camera3D.new()
		film.near = 0.1
		film.far = 260.0
		get_parent().add_child(film)
	var was := shot
	shot = which
	if Game.world._rain: # não chove dentro da cabine
		Game.world._rain.visible = which != 1
	if from != Vector3.INF:
		_eye = from
		_eye.y = maxf(_eye.y, Vehicle.height(from) + 1.5)
	film.make_current()
	_mix = 1.0 if which == 3 and was == 0 else 0.0
	_process(0.0)


func cut() -> void:
	if film:
		film.queue_free()
		film = null
		if is_instance_valid(Game.world) and Game.world._rain:
			Game.world._rain.visible = true
	shot = -1


func _process(delta: float) -> void:
	if film == null:
		return
	_mix = maxf(0.0, _mix - delta / 1.6)
	if shot == 1:
		var c := Time.get_ticks_msec() * 0.001
		film.fov = 52.0
		film.global_transform = global_transform * Transform3D.IDENTITY.translated(Vector3(-2.5 + 0.07 * sin(c * 0.8), 2.45 + 0.05 * sin(c * 1.1), -5.0 + 0.10 * sin(c * 0.5))).looking_at(Vector3(0.0, 1.95, -2.9), Vector3.UP)
	elif shot == 2: # voa ao lado, um pouco à frente e acima, e se deixa ficar para trás aos poucos
		var c := Time.get_ticks_msec() * 0.001
		var turn_ := Basis(Vector3.UP, rotation.y)
		var off := turn_ * Vector3(-13.5 + 0.4 * sin(c * 0.5), 3.4 + 0.3 * sin(c * 0.7), -7.5 + 5.0 * t)
		film.fov = 54.0
		film.look_at_from_position(global_position + off, global_position + turn_ * Vector3(0, 1.6, 0.6))
	else:
		var aim := global_transform * Vector3(0, 2.2, -1.0)
		film.fov = clampf(rad_to_deg(2.0 * atan(8.5 / maxf(6.0, _eye.distance_to(aim)))), 24.0, 62.0)
		if shot == 3:
			var k := smoothstep(0.0, 1.0, _mix)
			var mid := global_position + global_transform.basis * Vector3(-1.2, 0, -1.0)
			mid.y = ground + hover * 0.50
			film.fov = lerpf(68.0, film.fov, k)
			aim = mid.lerp(aim, k)
		film.look_at_from_position(_eye, aim)


func _exit_tree() -> void:
	cut()
	for r in ropes:
		if is_instance_valid(r.node):
			(r.node as Node).queue_free()
