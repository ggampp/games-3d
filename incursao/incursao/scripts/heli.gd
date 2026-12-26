class_name Heli
extends Node3D
## Helicóptero de transporte: leva o esquadrão da base à missão e de volta. A porta fica do lado
## esquerdo; lá dentro, quatro lugares no banco do meio, de frente para ela.

const DOOR := Vector3(-2.35, 0, -2.4) ## onde se embarca, no chão, ao lado da porta
const FLOOR := 1.46 ## piso da cabine
const BENCH := [Vector3(0.09, FLOOR, -2.72), Vector3(0.09, FLOOR, -2.04), Vector3(0.09, FLOOR, -1.34), Vector3(0.09, FLOOR, -0.72)]
const HULL := [[Vector3(3.0, 2.6, 7.6), Vector3(0, 2.15, -3.2)], [Vector3(0.9, 1.4, 6.4), Vector3(0, 3.0, 3.7)]]
const REACH := 2.6

enum Mode { PARKED, ARRIVE, LEAVE }

var mode := Mode.PARKED
var seats: Array[Soldier] = [null, null, null, null]
var spin := 0.0 ## giro do rotor, de 0 a 1
var power := 0.0 ## para onde o giro vai
var t := 0.0 ## andamento do voo, de 0 a 1
var secs := 8.0
var spot := Vector3.ZERO ## onde pousa ou de onde sai
var far := Vector3.ZERO ## de onde vem ou para onde vai
var face := 0.0 ## rumo no chão
var film: Camera3D ## câmera das cenas de voo; nula fora delas
var shot := -1
var _rotor: Node3D
var _tail: Node3D
var _outside: AudioStreamPlayer3D
var _cabin: AudioStreamPlayer
var _hull: StaticBody3D
var _dust := 0.0
var _was := Vector3.ZERO
var _speed := Vector3.ZERO
var _lean := Vector3.ZERO
var _eye := Vector3.ZERO ## câmera parada no chão


func _init() -> void:
	name = "heli"


func _ready() -> void:
	var body: Node3D = (load("res://models/helicoptero.glb") as PackedScene).instantiate()
	add_child(body)
	_rotor = body.get_node("rotor")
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
	add_child(_hull)


func solid(on: bool) -> void:
	_hull.collision_layer = Game.L_WORLD if on else 0


# --- lugares ------------------------------------------------------------------------

func seat_xf(i: int) -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, PI * 0.5), BENCH[i])


func pose(_i: int) -> Dictionary:
	return {"hip": Vector3(0, 0.55, 0.0), "feet": [Vector3(-0.15, 0.11, -0.44), Vector3(0.15, 0.11, -0.44)], "bend": 0.10, "style": "banco"}


func door() -> Vector3:
	var p := global_transform * DOOR
	return Vector3(p.x, Vehicle.height(p), p.z)


func on_ground() -> bool:
	return mode == Mode.PARKED


func take(who: Soldier) -> void:
	var i := seats.find(null)
	if i < 0 or who in seats:
		return
	seats[i] = who
	who.board(self, i)
	who.collision_layer = 0
	Sfx.play_at("troca", global_position + Vector3.UP * 2.0, -4.0)


## Põe todos no chão ao lado da porta, um depois do outro.
func unload(who: Soldier, at: Vector3, yaw: float) -> void:
	var i := seats.find(who)
	if i < 0:
		return
	seats[i] = null
	who.collision_layer = Game.L_SQUAD
	at.y = Vehicle.height(at) + 0.05
	who.alight(at, yaw)
	who._hop_secs = 0.8


# --- voo -------------------------------------------------------------------------------

func start_engine() -> void:
	if power < 1.0:
		power = 1.0
		Sfx.play_at("heli_liga", global_position + Vector3.UP * 3.0, 2.0)


func stop_engine() -> void:
	if power > 0.0:
		power = 0.0
		Sfx.play_at("heli_desliga", global_position + Vector3.UP * 3.0, 2.0)


func arrive(at: Vector3, yaw: float, from: Vector3, time: float) -> void:
	mode = Mode.ARRIVE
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
			if mode == Mode.ARRIVE:
				mode = Mode.PARKED
				rotation = Vector3(0, face, 0)
				solid(true)
			elif film == null:
				queue_free()
	_wash(delta)
	var inside := shot == 1 and film != null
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
	if mode == Mode.ARRIVE: # chega de longe, freia em cima da clareira e desce reto
		var k := 1.0 - pow(1.0 - clampf(t / 0.72, 0.0, 1.0), 2.3)
		var y := lerpf(far.y, spot.y + 9.0, smoothstep(0.0, 0.70, t))
		y = lerpf(y, spot.y, smoothstep(0.60, 1.0, t))
		p = Vector3(lerpf(far.x, spot.x, k), y, lerpf(far.z, spot.z, k))
		want = lerp_angle(atan2(far.x - spot.x, far.z - spot.z), face, smoothstep(0.30, 0.72, t))
	else: # sobe reto, abaixa o nariz e vai embora
		var k := pow(smoothstep(0.0, 1.0, clampf((t - 0.22) / 0.78, 0.0, 1.0)), 1.7)
		p = Vector3(lerpf(spot.x, far.x, k), lerpf(spot.y, spot.y + 9.0, smoothstep(0.02, 0.45, t)) + (far.y - spot.y - 9.0) * k, lerpf(spot.z, far.z, k))
		want = lerp_angle(face, atan2(spot.x - far.x, spot.z - far.z), smoothstep(0.20, 0.62, t))
	var air := smoothstep(0.3, 3.0, p.y - spot.y)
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
	var low := global_position.y - spot.y if mode != Mode.PARKED else 0.0
	if spin < 0.6 or low > 9.0:
		return
	_dust -= delta
	if _dust <= 0.0:
		_dust = 0.09
		var a := randf() * TAU
		var p := global_position + Vector3(cos(a), 0, sin(a)) * randf_range(3.5, 7.5)
		p.y = Vehicle.height(p) + 0.35
		Fx.puff(p, Game.world.dust(Color(0.46, 0.42, 0.32, 0.13 * spin * (1.0 - low / 10.0))), 5.0, 0.8)
	if mode == Mode.ARRIVE and low < 6.0:
		for s: Soldier in Game.squad + ([Game.world.hostage] if Game.world.hostage else []):
			var at := global_transform.affine_inverse() * s.global_position
			if s.mount == null and absf(at.x) < 2.3 and at.z > -7.4 and at.z < 7.2:
				s.global_position += global_basis.x.normalized() * (-1.0 if at.x < 0.3 else 1.0) * delta * 4.5


# --- câmera das cenas ---------------------------------------------------------------------

## Liga a câmera de cena. 0: no chão, acompanhando; 1: do lado de fora da porta, voando junto.
func roll(which: int, from := Vector3.INF) -> void:
	if film == null:
		film = Camera3D.new()
		film.near = 0.1
		film.far = 260.0
		get_parent().add_child(film)
	shot = which
	if Game.world._rain: # não chove dentro da cabine
		Game.world._rain.visible = which == 0
	if which == 0:
		_eye = from
		_eye.y = maxf(_eye.y, Vehicle.height(from) + 1.5)
	film.make_current()
	_process(0.0)


func cut() -> void:
	if film:
		film.queue_free()
		film = null
		if is_instance_valid(Game.world) and Game.world._rain:
			Game.world._rain.visible = true
	shot = -1


func _process(_delta: float) -> void:
	if film == null:
		return
	if shot == 1:
		var c := Time.get_ticks_msec() * 0.001
		film.fov = 52.0
		film.global_transform = global_transform * Transform3D.IDENTITY.translated(Vector3(-2.9 + 0.07 * sin(c * 0.8), 2.62 + 0.05 * sin(c * 1.1), -3.15 + 0.10 * sin(c * 0.5))).looking_at(Vector3(0.1, 2.12, -1.95), Vector3.UP)
	else:
		var aim := global_transform * Vector3(0, 2.2, -1.0)
		film.fov = clampf(rad_to_deg(2.0 * atan(8.5 / maxf(6.0, _eye.distance_to(aim)))), 24.0, 62.0)
		film.look_at_from_position(_eye, aim)


func _exit_tree() -> void:
	cut()
