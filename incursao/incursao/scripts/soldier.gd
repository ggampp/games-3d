class_name Soldier
extends CharacterBody3D
## Base comum da equipe e dos inimigos: corpo, navegação, tiro e dano.

const GRAVITY := 18.0

var hp := 100.0
var max_hp := 100.0
var weapon := {}
var ammo := 0
var reserve := 0
var cooldown := 0.0
var reload_left := 0.0
var crouching := false
var aiming := false
var aim_point := Vector3.ZERO
var downed := false
var dead := false
var target_mask := 0
var hidden_in_bush := false
var visibility := 1.0 ## quanto se nota: agachado, menos
var wreck := 1.0 ## quanto o tiro vale contra o cenário, sobre o dano da arma
var rig: Rig
var leap := Travessia.new(self) ## pular, passar com a mão e escalar
var shield: Abrigo ## atrás do que luta; nulo em quem nunca precisou
var _cut_t := 0.0
var _port := 0.0 ## arma de través no peito, atrás do abrigo
var pace: Passada ## o corpo novo; nulo em quem ainda não chegou perto da câmera
var _away := false ## o corpo novo ficou parado: recomeça do repouso
var _want := Vector3.ZERO ## velocidade pedida, antes de a água segurar
var _path := PackedVector3Array()
var _path_i := 0
var _path_to := Vector3.INF
var _path_age := 0.0
var _stuck := 0.0
var _shot_ago := 99.0
var steps := 0 ## passos dados, para os testes
var wade := 0.0 ## metros de água em volta: zero no seco, 1,1 no meio do rio
var _ripple := 0.0 ## quanto falta andar até a próxima onda
var _soak := 0.0 ## até que altura a roupa está molhada
var _soak_shown := 0.0
var mount: Node3D ## veículo ou helicóptero em que está sentado
var seat := 0
var _hop := 0.0 ## subindo ou descendo: 1 no começo, 0 no lugar
var _hop_secs := 0.5
var _hop_from := Transform3D.IDENTITY
var _hop_to := Transform3D.IDENTITY
var _off := false ## descendo da moto: o mesmo gesto de subir, ao contrário
var _side := -1 ## por que lado sobe ou desce: -1 esquerda, 1 direita
var _pending: Node3D ## veículo ou helicóptero a que está chegando a pé, com o lugar já guardado
var _pending_t := 0.0
var _way := {} ## gesto no helicóptero, em quadros-chave: ver HeliSteps
var _hiss: AudioStreamPlayer3D ## luva deslizando na corda
var _march := Vector3.INF ## recém-desembarcado: corre até aqui e ajoelha
var _march_yaw := 0.0
var _march_t := 0.0
var _anim_dt := 0.0
var _anim_skip := 0
var _shape: CapsuleShape3D
var porte := "padrao" ## proporções do corpo (scripts/porte.gd); escolher antes de entrar na cena
var _col: CollisionShape3D
var _spot: MeshInstance3D
static var _contact: PlaneMesh ## sombra sob os pés


func _setup(kind: String, layer: int) -> void:
	collision_layer = layer
	collision_mask = Game.L_WORLD | Game.L_BARRIER | Game.L_ROOT
	floor_max_angle = deg_to_rad(52.0) # o barranco do rio
	floor_snap_length = 0.3
	_shape = CapsuleShape3D.new()
	_shape.radius = 0.32
	_shape.height = 1.75
	_col = CollisionShape3D.new()
	_col.shape = _shape
	_col.position.y = 0.875
	add_child(_col)
	if _contact == null: # uma só para todos: criar por soldado engasga quando o inimigo aparece
		_contact = PlaneMesh.new()
		_contact.size = Vector2(1.3, 1.3)
		_contact.material = ShaderMaterial.new()
		_contact.material.shader = load("res://shaders/contact.gdshader")
	var spot := MeshInstance3D.new()
	spot.mesh = _contact
	spot.position.y = 0.03
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spot.visibility_range_end = 30.0
	add_child(spot)
	_spot = spot
	rig = Rig.new()
	rig.porte = porte
	add_child(rig)
	rig.setup(kind)
	_shape.height = 1.75 * rig.stature
	_col.position.y = _shape.height * 0.5
	rig.set_weapon(weapon.model, true)
	rig.update(0.0, Vector3.ZERO, false, false, 0.0, false)


func chest() -> Vector3:
	return global_position + Vector3.UP * ((0.72 if _hidden() == 1 else 0.85) if crouching else 1.35) * rig.stature


func head() -> Vector3:
	return global_position + Vector3.UP * (1.15 if crouching else 1.65) * rig.stature


func active() -> bool:
	return not downed and not dead


# --- sentado: moto, quadriciclo ou helicóptero ------------------------------------------

## Sobe em `on`, no lugar `i`; quem o leva dali em diante é ele. `quick` pula o gesto.
func board(on: Node3D, i: int, quick := false) -> void:
	leap.cancel()
	_hop_from = global_transform
	_hop = 0.0 if quick else 1.0
	_hop_secs = 0.75
	_off = false
	_pending = null
	mount = on
	seat = i
	if on is Vehicle:
		var car := on as Vehicle
		_hop_secs = Vehicle.STEP_SECS * (1.0 if car.bikes else (1.15 if car.car else 0.85))
		var to := car.seat_xf(i).orthonormalized()
		var moved := to.affine_inverse() * global_transform.orthonormalized()
		_side = -1 if moved.origin.x < 0.0 else 1
		rig.sit(car.pose(i) if quick else car.step(i, 0.0, _side, rig), moved, 0.30)
		global_transform = to
		velocity = Vector3.ZERO
		crouching = false
		aiming = false
		reload_left = 0.0
		_path = PackedVector3Array()
		return
	var ship := on as Heli
	collision_layer = 0
	velocity = Vector3.ZERO
	crouching = false
	aiming = false
	reload_left = 0.0
	_march = Vector3.INF
	_path = PackedVector3Array()
	ship.line.erase(self)
	if quick:
		_way = {}
		_hop = 0.0
		rig.captured = Passada.on
		rig._snap_t = 0.0
		rig.sit(ship.pose(i))
		rig._snap_t = 0.0
		global_transform = ship.seat_xf(i)
		return
	rig.captured = Passada.on
	_way = ship.way_in(self, i)
	_hop_secs = _way.secs
	var first := HeliSteps.at(_way, 0.0)
	var to := (ship.global_transform * (first.xf as Transform3D)).orthonormalized()
	rig.sit(first.pose, to.affine_inverse() * global_transform.orthonormalized(), 0.30)
	global_transform = to
	Sfx.play_at("troca", global_position + Vector3.UP * 2.0, -6.0, 0.0, 0.5)


## Em que instante do gesto do helicóptero está.
func _way_t() -> float:
	return (1.0 - _hop) * _hop_secs


## Sai do helicóptero pelo gesto `way`; no chão, corre até `spot` e ajoelha virado para `yaw`.
func get_off(way: Dictionary, spot: Vector3, yaw: float) -> void:
	_way = way
	_off = true
	_hop = 1.0
	_hop_secs = way.secs
	_march = spot
	_march_yaw = yaw
	_march_t = 0.0
	rig.sit(HeliSteps.at(way, 0.0).pose, Transform3D.IDENTITY, 0.35)


## Direto no chão, ajoelhado no lugar.
func land(spot: Vector3, yaw: float) -> void:
	mount = null
	_off = false
	_way = {}
	_hop = 0.0
	_pending = null
	rig.stand()
	velocity = Vector3.ZERO
	spot.y = Vehicle.height(spot) + 0.05
	global_transform = Transform3D(Basis(Vector3.UP, yaw), spot)
	_march = spot
	_march_yaw = yaw


## Depois de descer, afasta-se do rotor e faz a segurança ajoelhado; falso quando está liberado.
func _marching(delta: float) -> bool:
	if _march == Vector3.INF:
		return false
	_march_t += delta
	var d := (_march - global_position) * Vector3(1, 0, 1)
	if Game.phase == Game.Phase.BASE: # em casa: sai andando, sem ajoelhar
		crouching = false
		if d.length() < 0.6 or _march_t > 4.0:
			_march = Vector3.INF
			return false
		_move(d.normalized(), 1.8, delta)
		_face(d, delta, 9.0)
		return true
	if d.length() < 0.35 or _march_t > 4.0:
		crouching = true
		_move(Vector3.ZERO, 0.0, delta)
		_face(Vector3(-sin(_march_yaw), 0, -cos(_march_yaw)), delta, 6.0)
	else:
		crouching = false
		_move(d.normalized(), clampf(d.length() * 3.0, 1.2, 4.0), delta)
		_face(d, delta, 9.0)
	return true


## Vai a pé até o lado do veículo e só então sobe; no helicóptero, espera a vez na fila.
func approach(car: Node3D, i: int) -> void:
	seat = i
	_pending = car
	_pending_t = 0.0
	crouching = false
	aiming = false


func _approaching(delta: float) -> bool:
	if _pending == null:
		return _marching(delta)
	_pending_t += delta
	var spot: Vector3 = _pending.step_spot(seat, self)
	var d := (spot - global_position) * Vector3(1, 0, 1)
	if _pending is Heli:
		var ship := _pending as Heli
		if ship.turn(self) and d.length() < 0.16 or _pending_t > 16.0:
			board(ship, seat, _pending_t > 16.0)
			return true
		_move(d.normalized() if d.length() > 0.08 else Vector3.ZERO, clampf(d.length() * 4.0, 0.8, 3.0), delta)
		_face(ship.global_basis.x if d.length() < 0.6 else d, delta, 10.0)
		return true
	var car := _pending as Vehicle
	if d.length() < 0.16 and (not car.car or Game.flat_dist(car.seat_xf(seat) * car.stand(seat, car.door_side(seat)), global_position) < 0.25) or _pending_t > (5.5 if car.car else 1.4):
		board(_pending, seat)
		return true
	_move(d.normalized(), clampf(d.length() * 5.0, 1.0, 3.4), delta)
	_face(_pending.forward() if d.length() < 0.5 else d, delta, 12.0)
	return true


## Começa a descer pelo lado `side`, com o veículo parado.
func step_off(side: int) -> void:
	_off = true
	_side = side
	_hop = 1.0
	_hop_secs = Vehicle.STEP_SECS * (0.92 if (mount as Vehicle).bikes else (1.0 if (mount as Vehicle).car else 0.8))


## Desce até `spot`; com `fling`, é arremessado.
func alight(spot: Vector3, yaw: float, fling := Vector3.ZERO) -> void:
	mount = null
	_off = false
	rig.stand()
	velocity = fling
	_hop_from = global_transform
	_hop_to = Transform3D(Basis(Vector3.UP, yaw), spot)
	_hop = 1.0 if fling == Vector3.ZERO else 0.0
	_hop_secs = 0.5
	if fling != Vector3.ZERO:
		global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(global_position.x, spot.y, global_position.z))


## Cuida da posição de quem está sentado, subindo ou descendo; falso se está a pé.
func _carried(delta: float) -> bool:
	if mount == null and _hop <= 0.0:
		return false
	_hop = maxf(0.0, _hop - delta / _hop_secs)
	if mount is Vehicle:
		var car := mount as Vehicle
		if car.loose(seat) and _hop <= 0.0 and not _off: # em pé no convés: o corpo é o de sempre, e o chão é que anda
			rig.ferry((car as Boat).moved)
			global_transform = car.seat_xf(seat)
			velocity = Vector3.ZERO
			crouching = car.low(seat)
			return true
		global_transform = car.seat_xf(seat)
		velocity = car.velocity
		if _off and _hop <= 0.0: # os dois pés no chão
			var here := global_transform.orthonormalized()
			var spot := here * car.stand(seat, _side)
			spot.y = Vehicle.height(spot) + 0.03
			var to := Transform3D(Basis(Vector3.UP, car._yaw), spot)
			mount = null
			_off = false
			velocity = Vector3.ZERO
			rig.stand(to.affine_inverse() * here, 0.25)
			global_transform = to
			car.vacate(self)
		elif _hop > 0.0 or _off:
			_settle_in(car.step(seat, _hop if _off else 1.0 - _hop, _side, rig))
		else:
			_settle_in(car.pose(seat))
		return true
	if mount is Heli:
		var ship := mount as Heli
		if _way.is_empty():
			global_transform = ship.seat_xf(seat)
			velocity = Vector3.ZERO
			return true
		var now := HeliSteps.at(_way, _way_t())
		var here := (ship.global_transform * (now.xf as Transform3D)).orthonormalized()
		global_transform = here
		velocity = Vector3.ZERO
		if _hop > 0.0:
			rig.ride = now.pose
			_rope_sound()
		elif _off: # os dois pés no chão
			var on := Transform3D(Basis(Vector3.UP, here.basis.get_euler().y), Vector3(here.origin.x, Vehicle.height(here.origin) + 0.03, here.origin.z))
			mount = null
			_off = false
			var was := _way
			velocity = -on.basis.z * float(_way.get("pace", 0.0)) # sai da escada já andando
			_way = {}
			rig.stand(on.affine_inverse() * here, 0.25)
			global_transform = on
			ship.vacate(self)
			if rig.captured: # segue andando da pose em que tocou o chão
				if pace == null:
					pace = Passada.new(rig)
				pace.resume(HeliSteps.ending(was, rig))
				_away = false
			if not _hiss: # pela corda, as botas já soaram ao tocar o chão
				Sfx.play_at("terra", on.origin, -4.0)
		else:
			_way = {}
			rig.sit(ship.pose(seat), ship.seat_xf(seat).orthonormalized().affine_inverse() * here, 0.40)
			global_transform = ship.seat_xf(seat)
		return true
	var to := _hop_to
	if _hop > 0.0:
		var k := smoothstep(0.0, 1.0, 1.0 - _hop)
		to = _hop_from.orthonormalized().interpolate_with(to.orthonormalized(), k)
		to.origin.y += sin(k * PI) * 0.28
	global_transform = to
	velocity = Vector3.ZERO
	return true


## No barco: levanta-se do banco para atirar, e volta a ele. `was` é onde estava.
func cast_off(was: Transform3D) -> void:
	var to := (mount as Vehicle).seat_xf(seat).orthonormalized()
	rig.stand(to.affine_inverse() * was.orthonormalized(), 0.40)
	rig.afloat = true
	global_transform = to


func sit_back(was: Transform3D) -> void:
	var boat := mount as Vehicle
	rig.afloat = false
	aiming = false
	crouching = false
	var to := boat.seat_xf(seat).orthonormalized()
	rig.sit(boat.pose(seat), to.affine_inverse() * was.orthonormalized(), 0.50)
	global_transform = to


## Segue a postura do veículo; quando ela muda de tipo (das mãos na porta para sentado), passa sem salto.
func _settle_in(how: Dictionary) -> void:
	if rig.ride and rig.ride.style != how.style:
		rig.sit(how, Transform3D.IDENTITY, 0.30)
	else:
		rig.ride = how


## As luvas chiam na corda enquanto ele desce, e as botas batem no chão.
func _rope_sound() -> void:
	if not _way.has("rope"):
		return
	var t := _way_t()
	if _hiss == null and t > float(_way.slide) and t < float(_way.down):
		_hiss = AudioStreamPlayer3D.new()
		_hiss.stream = load("res://sons/corda_desce_1.ogg")
		_hiss.unit_size = 9.0
		_hiss.max_distance = 90.0
		_hiss.position.y = 1.7
		_hiss.pitch_scale = clampf(_hiss.stream.get_length() / (float(_way.down) - t + 0.1), 0.85, 1.35) # acaba com a descida
		add_child(_hiss)
		_hiss.play()
	elif _hiss and _hiss.playing and t >= float(_way.down):
		_hiss.stop()
		Sfx.play_at("corda_chega", global_position + Vector3.UP * 0.2)


## Vai até o lugar que o espera, no helicóptero ou no comboio, e sobe; falso se não há nenhum.
static func embark(s: Soldier, delta: float, pace: float) -> bool:
	var spot := Vector3.INF
	var ride := []
	if Game.boarding:
		if Game.heli.seats.find(null) < 0:
			return false
		spot = Game.heli.door()
	elif Game.player.mount is Vehicle and (s is not Operative or ((s as Operative).order == Vector3.INF and (s as Operative).hold_pos == Vector3.INF)):
		ride = Game.ride_for(s)
		if ride.is_empty():
			return false
		spot = (ride[0] as Vehicle).meet(ride[1], s)
	else:
		return false
	var gap := Game.flat_dist(spot, s.global_position)
	if ride.is_empty() and gap < 3.4:
		Game.heli.take(s)
		return true
	if not ride.is_empty() and gap < (3.0 if (ride[0] as Vehicle).car else 1.7) and (ride[0] is not Boat or gap < 1.6):
		if absf((ride[0] as Vehicle).speed) < 2.5:
			(ride[0] as Vehicle).mount(s, ride[1])
			return true
	s.aiming = false
	s.crouching = false
	var dir := s._nav_dir(Game.on_nav(spot))
	if gap < 3.0 or dir == Vector3.ZERO: # o último trecho é reto: a malha não chega à porta
		dir = (spot - s.global_position) * Vector3(1, 0, 1)
	if ride.is_empty() and Game.flat_dist(Game.heli.global_position, s.global_position) < 9.6: # a malha não sabe do helicóptero: contorna o casco
		dir = (Game.heli.round_to_door(s.global_position) - s.global_position) * Vector3(1, 0, 1)
	dir = dir.normalized()
	s._move((dir + s._separation(Game.squad) * 0.5).limit_length(1.0), pace if gap > 3.0 else 2.6, delta)
	s._face(dir, delta)
	return true


## Está dentro do helicóptero: ninguém o vê nem o acerta.
func aboard() -> bool:
	return mount is Heli


## O rio: segura o passo, espirra e molha a roupa, que demora a secar.
func _water(delta: float) -> void:
	var was := wade
	wade = 0.0
	if Relief.grid and Relief.soaked(global_position.z, 6.5):
		wade = maxf(0.0, Relief.WATER - global_position.y)
	if wade < 0.05 and was < 0.05 and _soak <= 0.0:
		return
	if wade > 0.45: # agachado aqui, ficaria debaixo d'água
		crouching = false
	var top := Vector3(global_position.x, Relief.WATER, global_position.z)
	var speed := Vector2(velocity.x, velocity.z).length()
	if wade > 0.05:
		if was <= 0.05 and speed > 1.0:
			Fx.splash(top, 0.6)
			Sfx.play_at("mergulho", top, -6.0)
			_ripple = 0.8
		_ripple -= speed * delta
		if _ripple <= 0.0 and speed > 0.3:
			_ripple = 0.75
			var push := clampf(speed / 3.0, 0.4, 1.2)
			Fx.ripple(top + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12)), 0.7 + 0.7 * push)
			if speed > 1.4:
				Fx.splash(top + velocity.normalized() * 0.25, 0.3 * push)
			Sfx.play_at("agua", top, linear_to_db(push))
	_soak = maxf(_soak - delta / 45.0, minf(1.35, wade + 0.10) if wade > 0.05 else 0.0)
	if absf(_soak - _soak_shown) > 0.02 or (_soak == 0.0 and _soak_shown > 0.0):
		_soak_shown = _soak
		rig.soak(_soak)


func _tick(delta: float) -> void:
	if mount == null:
		_water(delta)
	cooldown = maxf(0.0, cooldown - delta)
	_shot_ago += delta
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			var n := mini(weapon.mag - ammo, reserve)
			ammo += n
			reserve -= n
	var h := ((1.02 if _hidden() == 1 else 1.25) if crouching else 1.75) * rig.stature
	_shape.height = lerpf(_shape.height, h, minf(1.0, delta * 10.0))
	_col.position.y = _shape.height * 0.5


func _move(dir: Vector3, speed: float, delta: float) -> void:
	if rising(): # ainda se levantando
		dir = Vector3.ZERO
	_want = dir * speed
	if leap.step(_want, delta):
		return
	if leap.toward != Vector3.ZERO: # a caminho do obstáculo que vai passar
		speed = leap.toward.length()
		dir = leap.toward / speed
		_want = leap.toward
	var want := dir * speed * lerpf(1.0, 0.45, smoothstep(0.1, 1.0, wade))
	# arranca e freia com peso, sem perder a resposta
	var k := 1.0 - exp(-delta * (7.5 if dir != Vector3.ZERO else 9.0))
	velocity.x = lerpf(velocity.x, want.x, k)
	velocity.z = lerpf(velocity.z, want.z, k)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	if global_position.z > Rio.north: # ninguém entra a pé no fundo do rio navegável
		Rio.hold(self, delta)


## Levantando do chão: não anda nem atira.
func rising() -> bool:
	return rig.rise_t > 0.35 or rig.captured and rig.rag != null and active()


## Perto e à vista, o corpo segue a captura, passo a passo; longe, o andar calculado, que aceita
## ser atualizado poucas vezes.
func _follows() -> bool:
	if leap.cross: # o gesto só existe no corpo novo
		return true
	return Passada.on and mount == null and _hop <= 0.0 and not rig.ride and (_anim_every() == 1)


func _capture(delta: float) -> void:
	var live := _follows()
	if rig.captured and rig.rag and rig.rising == null and active(): # reanimado: a raiz vai para onde o corpo caiu
		var was := global_transform
		var to: Transform3D = Passada.Levantar.new(rig).root(rig.rag)
		to.origin.y += 0.03
		rig.rise_from = to.affine_inverse() * was
		global_transform = to
		if pace:
			pace.restart()
	if live != rig.captured and active() and rig.rag == null and (live or mount == null):
		rig.captured = true # a pose guardada leva os ossos dos dois corpos
		if rig._clock > 0.0:
			rig._carry_pose(Transform3D.IDENTITY, 0.30)
		rig.captured = live
	if not live or not active() and rig.rag:
		rig.matched_pose = {}
		rig.rifle_pose = {}
		_away = true
		return
	if pace == null:
		pace = Passada.new(rig)
	elif _away:
		pace.restart()
	_away = false
	rig.crossing = leap.cross
	if leap.cross:
		return
	if leap.ended:
		pace.resume(leap.ended.ending(rig), false)
		leap.ended = null
	var m := pace.m
	m.jump = leap.jump
	m.jump_fast = leap.fast
	m.jump_high = leap.high
	m.position = global_position
	m.velocity = Vector3(velocity.x, 0.0, velocity.z)
	m.yaw = rotation.y
	m.aiming = aiming
	m.aim_yaw = atan2(global_position.x - aim_point.x, global_position.z - aim_point.z) if aiming else rotation.y
	m.crouching = crouching
	m.wade = wade
	m.stoop = rig.stoop
	var want := _want
	var wall := get_wall_normal() * Vector3(1, 0, 1)
	if is_on_wall() and wall.length() > 0.1 and leap.jump < 0: # encostado, não fica patinando
		want = want.slide(wall.normalized())
	if want.length() < 0.3:
		want = Vector3.ZERO
	pace.step(want)


func _animate(delta: float) -> void:
	# longe ou atrás da câmera, o esqueleto é atualizado menos vezes
	_anim_dt += delta
	_anim_skip -= 1
	if _anim_skip > 0:
		return
	delta = _anim_dt
	_anim_dt = 0.0
	_anim_skip = _anim_every()
	if _spot.visible and Relief.grid:
		var river := global_position.z > World.BANK_N and global_position.z < World.BANK_S
		_spot.global_basis = Basis.IDENTITY if river else Relief.lean(global_position)
	_spot.visible = wade < 0.1 and mount == null
	rig.sling = active() and _at_ease()
	rig.on_guard = active() and (_hands_on() or wade > 0.4)
	var hid := _hidden() if active() and not aiming else 0
	rig.duck = move_toward(rig.duck, 1.0 if hid == 1 and crouching else 0.0, delta * 4.0)
	_port = move_toward(_port, 0.45 if hid and reload_left <= 0.0 else 0.0, delta * 1.6)
	rig.on_guard = rig.on_guard or active() and hid > 0
	rig.raised = maxf(_port, smoothstep(0.35, 0.8, wade)) # na água funda, a arma vai erguida para não molhar
	rig.reload_u = 1.0 - reload_left / float(weapon.reload) if active() and reload_left > 0.0 else -1.0
	rig.gaze = _gaze() if active() else Vector2.ZERO
	rig.stoop = move_toward(rig.stoop, 1.0 if _under_rotor() else 0.0, delta * 2.6)
	var flat := Game.flat_dist(aim_point, global_position)
	var pitch := clampf(atan2(aim_point.y - chest().y, maxf(flat, 0.5)), -1.0, 1.0)
	var v := global_basis.inverse() * get_real_velocity() if mount == null else Vector3.ZERO
	# por cima da raiz baixa, quem sobe é o desenho; o corpo da física segue rente ao chão
	rig.position.y = lerpf(rig.position.y, minf(Raizes.walk(global_position), Raizes.WALL * 0.8) if is_on_floor() and active() and mount == null else 0.0, 1.0 - exp(-delta * 14.0))
	_capture(delta)
	rig.update(delta, Vector3.ZERO if not active() else v, crouching, aiming and active(), pitch, not active() and mount is not Boat)
	if rig.footfall:
		rig.footfall = false
		if mount == null and wade < 0.05 and is_on_floor(): # na água, quem soa é a água
			_footstep(Vector2(v.x, v.z).length())


## A bota no chão: mais forte correndo, quase nada agachado, e conforme o piso.
func _footstep(speed: float) -> void:
	steps += 1
	if Road.line and Road.water(global_position.x, global_position.z) > 0.008: # pisou na poça
		Game.world.stir(global_position - global_basis.z * 0.2, 0.16 + 0.05 * speed)
		Fx.splash(global_position + Vector3.UP * 0.05, 0.10 + 0.05 * speed)
		Sfx.play_at("poca", global_position, -13.0 + 1.6 * minf(speed, 5.0))
	var db := -13.0 if crouching else lerpf(-5.0, 2.0, smoothstep(2.2, 5.0, speed))
	Sfx.foot(Game.world.floor_of(global_position), global_position, db + _tread().x, _tread().y, speed > 4.2)


## Peso do passo de cada um: volume, em dB, e tom.
func _tread() -> Vector2:
	return Vector2(-2.0, 1.0)


## Perto de um rotor girando baixo, anda-se curvado.
func _under_rotor() -> bool:
	var ship := Game.heli
	if ship == null or not is_instance_valid(ship) or mount or aiming or collision_layer != Game.L_SQUAD or (Game.phase == Game.Phase.BASE and not Game.boarding): # de volta à base, ninguém se curva
		return false
	return ship.spin > 0.35 and ship.global_position.y - global_position.y < 4.0 and Game.flat_dist(ship.global_position, global_position) < 6.2


## Para onde a cabeça olha sem mirar: giro e inclinação em relação ao corpo.
func _gaze() -> Vector2:
	return Vector2.ZERO


## Guarda a força do golpe para o corpo reagir ou cair na direção certa.
func _jolt(amount: float, from: Vector3, blast := false) -> void:
	var d := global_position - from
	d.y = 0.0
	d = d.normalized()
	rig.push = d * clampf(0.5 + amount * 0.018, 0.6, 2.2)
	if blast:
		rig.push = d * randf_range(2.6, 4.0) + Vector3.UP * randf_range(1.8, 3.0)
	rig.carry = Vector3(velocity.x, 0, velocity.z)
	rig.limp = randf_range(0.0, 0.45)
	rig.hit_dir = rig.global_basis.inverse() * d
	rig.hit_t = 1.0
	if pace:
		pace.shove(d, clampf(amount / 25.0, 0.6, 1.6))


## Encolhido num abrigo: 1 atrás do que é baixo, 2 atrás do que é alto, 0 se não está.
func _hidden() -> int:
	if shield and shield.tucked():
		return 1 if shield.low else 2
	return 0


## À vontade: a arma longa pende da bandoleira.
func _at_ease() -> bool:
	return false


## Precisa das duas mãos na arma mesmo sem mirar?
func _hands_on() -> bool:
	return reload_left > 0.0


func _anim_every() -> int:
	if Game.camera == null or Game.player == self:
		return 1
	var d := global_position - Game.camera.eye()
	if d.length() < 12.0:
		return 1
	if d.dot(Game.camera.look_dir()) < 0.0:
		return 10
	return 1 if d.length() < 26.0 else (2 if d.length() < 45.0 else (5 if d.length() < 85.0 else 20))


func _face(dir: Vector3, delta: float, rate := 9.0) -> void:
	if leap.cross or leap.in_air():
		return
	if leap.toward != Vector3.ZERO:
		dir = leap.toward
		rate = maxf(rate, 14.0)
	if Vector2(dir.x, dir.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * rate))


## Direção para chegar ao destino pela malha de navegação.
## As distâncias são medidas no plano, porque a malha fica um pouco acima do chão.
func _nav_dir(target: Vector3) -> Vector3:
	target.y = Ragdoll.ground(target, true)
	var dt := get_physics_process_delta_time()
	_path_age += dt
	_stuck = _stuck + dt if get_real_velocity().length() < 0.4 else 0.0
	if _path_to.distance_to(target) > 0.6 or _stuck > 0.6 or _path_age > 3.0:
		var map := get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return Vector3.ZERO
		_path = NavigationServer3D.map_get_path(map, global_position, target, true)
		_path_to = target
		_path_i = 0
		_path_age = randf_range(-1.5, 0.0) # cada um refaz o caminho em um instante diferente
		_stuck = 0.0
	# folga pequena: maior que isso corta quinas e prende na entrada da ponte
	while _path_i < _path.size() and Game.flat_dist(_path[_path_i], global_position) < 0.25:
		_path_i += 1
	if _path_i >= _path.size():
		return Vector3.ZERO
	var d := _path[_path_i] - global_position
	d.y = 0
	return d.normalized()


## Quem anda sozinho e teria de dar uma volta grande passa por cima do que está no caminho. Só perto da
## câmera: longe, o corpo não faz o gesto e a volta não se nota.
func _shortcut(goal: Vector3, delta: float) -> void:
	_cut_t -= delta
	if _cut_t > 0.0 or leap.busy() or leap.pending > 0 or pace == null or not rig.captured or velocity.length() < 1.6:
		return
	_cut_t = 0.35
	var d := (goal - global_position) * Vector3(1, 0, 1)
	if d.length() < 2.6 or _path_i >= _path.size():
		return
	var long := Game.flat_dist(_path[_path_i], global_position)
	for i in range(_path_i + 1, _path.size()):
		long += Game.flat_dist(_path[i], _path[i - 1])
	if long - d.length() < 1.2:
		return
	var o := leap.scan(d.normalized(), 2.6)
	if o.is_empty() or o.has("no") or (goal - (o.at as Vector3)).dot(o.n) < float(o.half) + 0.7:
		return
	if o.top > 1.2 and long - d.length() < 6.0: # escalar demora mais que a volta curta
		return
	leap.ask(o.n)


## Começou a passar por cima de `o`.
func crossed(_o: Dictionary) -> void:
	_path = PackedVector3Array()
	_path_to = Vector3.INF
	Sfx.play_at("troca", global_position + Vector3.UP, -8.0, 0.0, 0.15, 0.8)


## Botas de volta ao chão; `weight` de 0 a 1.
func landed(weight: float) -> void:
	Sfx.foot(Game.world.floor_of(global_position), global_position, -4.0 + 5.0 * weight + _tread().x, _tread().y * 0.92, true)


## Afasta um pouco de companheiros próximos, para não andarem sobrepostos.
## `room`: quanto espaço cada um quer em volta.
func _separation(group: Array, room := 1.1) -> Vector3:
	var push := Vector3.ZERO
	for s: Soldier in group:
		if s != self and s.active():
			var d := global_position - s.global_position
			d.y = 0
			if d.length() < room:
				push += d.normalized() * (room - d.length()) * (1.1 / room)
	return push


func start_reload() -> void:
	if not leap.busy() and reload_left <= 0.0 and ammo < weapon.mag and reserve > 0:
		reload_left = weapon.reload
		Sfx.play_at("recarga", global_position, 0.0, weapon.reload)
		rig.reload_dry = ammo == 0
		rig.reload_missing = weapon.mag - ammo


func can_fire() -> bool:
	return not rising() and not leap.busy() and cooldown <= 0.0 and reload_left <= 0.0 and ammo > 0 and active()


## Dispara a arma; devolve quem foi atingido, ou null. A escopeta solta vários projéteis.
func _shoot(point: Vector3, spread_deg: float) -> Soldier:
	ammo -= 1
	cooldown = weapon.rate
	rig.shot(clampf(weapon.get("kick", 0.35) / 0.35, 0.5, 2.0))
	_shot_ago = 0.0
	spread_deg *= 1.0 + 0.5 * wade # sem apoio firme
	var from := chest()
	var res := volley(from, point, spread_deg, weapon)
	rig.flash()
	Sfx.play_at(weapon.sound, from, 0.0, 0.0, 0.0, weapon.get("pitch", 1.0))
	if weapon.has("pellets"): # puxa a bomba da escopeta
		Sfx.play_at("bomba", from, 0.0, 0.0, 0.28)
	rig.eject(Vector3(velocity.x, 0, velocity.z))
	_on_shot(from, res[1])
	return res[0]


## O caminho das balas de `gun`, de `from` para `point`: [quem foi atingido ou nulo, onde a última parou].
func volley(from: Vector3, point: Vector3, spread_deg: float, gun: Dictionary) -> Array:
	var skip: Array[RID] = [get_rid()]
	if mount is Boat: # a borda do próprio barco não segura o tiro de quem está nele
		skip.append((mount as Boat)._shield.get_rid())
	var aim := (point - from).normalized()
	var side := aim.cross(Vector3.UP).normalized()
	var victim: Soldier = null
	var total := {}
	var heads := {}
	var last := point
	for i: int in gun.get("pellets", 1):
		var r := deg_to_rad(spread_deg) * sqrt(randf())
		var dir := aim.rotated(side, r).rotated(aim, randf() * TAU)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * gun.range, Game.L_WORLD | Game.L_PROP | target_mask, skip)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		last = hit.position if hit else q.to
		if last.y < Relief.WATER - 0.05 and from.y > Relief.WATER and Relief.grid: # o tiro que morre no rio
			var skin := from.lerp(last, (from.y - Relief.WATER) / (from.y - last.y))
			if Relief.soaked(skin.z, 6.0) and Relief.at(skin.x, skin.z) < Relief.WATER:
				Fx.splash(skin, 0.5)
				Fx.ripple(skin, 0.7)
				if not hit or hit.collider is not Soldier:
					last = skin
					continue
		if hit:
			var s := hit.collider as Soldier
			if s == null:
				if (hit.collider as Object).has_meta("barco"):
					(hit.collider.get_meta("barco") as Boat).struck(gun.damage * wreck, last)
				Game.world.breaks.hit(hit.collider, last, hit.normal, dir, gun.damage * wreck)
			else:
				Fx.puff(last, Color(0.42, 0.36, 0.28, 0.6))
				victim = s
				var high := last.y > s.global_position.y + s._shape.height - 0.3
				total[s] = total.get(s, 0.0) + gun.damage * (2.2 if high else 1.0)
				if high:
					heads[s] = true
		Game.world.breaks.mow(from, last)
	for s: Soldier in total:
		s._jolt(total[s], from)
		if heads.has(s): # na cabeça, apaga na hora
			s.rig.limp = 1.0
		s.hurt(total[s], from)
	return [victim, last]


func _on_shot(_from: Vector3, _to: Vector3) -> void:
	pass


func hurt(_amount: float, _from: Vector3) -> void:
	pass
