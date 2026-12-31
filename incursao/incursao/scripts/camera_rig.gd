class_name CameraRig
extends Node3D
## Câmera sobre o ombro. O mouse gira; botão direito aproxima.

const SENS := 0.0022

var yaw := 0.0
var pitch := -0.08
var arm: SpringArm3D
var cam: Camera3D
var _kick := 0.0
var _still := 9.0 ## há quanto tempo o mouse não gira a câmera


func _ready() -> void:
	arm = SpringArm3D.new()
	arm.collision_mask = Game.L_WORLD
	arm.margin = 0.15
	arm.spring_length = 3.0
	add_child(arm)
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.08
	cam.far = 260.0
	arm.add_child(cam)
	cam.make_current()


func snap() -> void:
	global_position = _pivot()
	rotation.y = yaw


func _pivot() -> Vector3:
	var p := Game.player
	if p.mount is Heli: # embarcando, a câmera fica do lado de fora da porta
		return (p.mount as Heli).door() + Vector3.UP * 1.9 - p.mount.global_basis.x * 0.9
	if p.mount is Boat:
		return p.global_position + Vector3.UP * (1.95 if p.seat == 0 else (1.40 if p.crouching else 1.72))
	if p.mount is Vehicle or (p.mount and p._hop > 0.0):
		return p.global_position + Vector3.UP * 1.72
	return p.global_position + Vector3.UP * (1.15 if p.crouching else (0.7 if p.downed else 1.62))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := SENS * cam.fov / 68.0
		_still = 0.0
		var turn := Options.turn()
		yaw -= event.relative.x * k * turn.x
		pitch = clampf(pitch - event.relative.y * k * turn.y, -1.1, 0.9)


## O dedo arrastado na tela, já em radianos. Sobre um inimigo a mira pesa, como no controle de videogame.
func sweep(by: Vector2) -> void:
	by *= cam.fov / 68.0 * (0.5 if aimed_enemy() else 1.0)
	_still = 0.0
	yaw -= by.x
	pitch = clampf(pitch - by.y * (-1.0 if Options.now.inverte == 1 else 1.0), -1.1, 0.9)


func kick(deg: float) -> void:
	_kick += deg_to_rad(deg)
	Controls.rumble(clampf(deg * 0.9, 0.15, 0.7), clampf(deg * 0.5, 0.0, 0.8), 0.07)
	yaw += deg_to_rad(randf_range(-deg, deg) * 0.4)


func _process(delta: float) -> void:
	if Game.player == null:
		return
	var pad := Controls.look(delta) if Controls.playing() and not Game.flying else Vector2.ZERO
	if pad != Vector2.ZERO:
		_still = 0.0
		pad *= cam.fov / 68.0 * (0.5 if aimed_enemy() else 1.0) # sobre um inimigo, a mira pesa: sem mouse, é o que deixa acertar
		yaw -= pad.x
		pitch = clampf(pitch - pad.y, -1.1, 0.9)
	var car := Game.player.mount as Vehicle
	var boat := car as Boat
	var fights := boat != null and Game.player.seat > 0 # no barco, quem não pilota mira como em terra
	if fights:
		car = null
	var aim := Input.is_action_pressed("aim") and Game.player.active() and (Game.player.mount == null or fights) and Game.phase not in [Game.Phase.ENDED, Game.Phase.BASE]
	global_position = global_position.lerp(_pivot(), 1.0 - exp(-delta * (30.0 if car or fights else 16.0)))
	_still += delta
	if car and _still > 1.0 and absf(car.speed) > 1.5: # sem mexer no mouse, a câmera fica atrás do veículo
		yaw = lerp_angle(yaw, car._yaw, 1.0 - exp(-delta * 2.6))
		pitch = lerpf(pitch, -0.14, 1.0 - exp(-delta * 1.5))
	var k := 1.0 - exp(-delta * 12.0)
	pitch = minf(0.9, pitch + _kick * k)
	_kick -= _kick * k
	rotation.y = yaw
	arm.rotation.x = pitch
	# de carro, a câmera sente um pouco do balanço da carroceria
	var lean := clampf(car._sag.z * 0.30 + car._roll * 0.25, -0.07, 0.07) if car and car.frame else 0.0
	arm.rotation.z = lerpf(arm.rotation.z, lean, 1.0 - exp(-delta * 7.0))
	if car and Game.phase != Game.Phase.BASE:
		pitch = clampf(pitch + car._sag_v.x * 0.004, -1.1, 0.9)
	var scout := Game.player.id == "batedora"
	var big := Game.player.id == "pesado" # a mochila ocupa mais tela
	arm.position.x = lerpf(arm.position.x, (0.5 if aim else 0.62) * (1.5 if big else 1.0), k)
	var room := 9.0 ## quanto a câmera pode recuar
	if fights and boat.spec.has("tight") and boat.role(Game.player.seat) == "arma": # atrás está a cabine: senão ela olharia por cima do teto
		room = lerpf(float(boat.spec.tight), 2.6, smoothstep(0.6, 1.35, absf(angle_difference(yaw, boat._yaw))))
		arm.position.x = lerpf(arm.position.x, 0.42, k)
	arm.spring_length = lerpf(arm.spring_length, minf(room, (1.35 if aim else (((float(boat.spec.far) if boat else 5.6) if car.car else 4.6) if car else 3.0)) * (1.3 if big and not boat else 1.0)), k)
	if Relief.grid and Relief.soaked(global_position.z, 9.0) and Relief.at(global_position.x, global_position.z) < Relief.WATER + 0.3 and pitch > 0.0: # olhando para cima, não mergulha no rio
		var above := global_position.y - Relief.WATER - 0.18
		arm.spring_length = minf(arm.spring_length, maxf(0.5, above / sin(maxf(pitch, 0.01))))
	cam.fov = lerpf(cam.fov, (26.0 if scout else 48.0) if aim else (68.0 + clampf(absf(car.speed) * 0.7, 0.0, 9.0) if car else 68.0), k)


## A câmera em uso: a do jogador ou a da cena de voo.
func _live() -> Camera3D:
	return Game.heli.film if is_instance_valid(Game.heli) and Game.heli.film else cam


func eye() -> Vector3:
	return _live().global_position


func look_dir() -> Vector3:
	return -_live().global_basis.z


func _ray(mask: int) -> Dictionary:
	# começa à frente do personagem, para ignorar o que está entre ele e a câmera
	var from := eye() + look_dir() * (arm.get_hit_length() + 0.4)
	var q := PhysicsRayQueryParameters3D.create(from, eye() + look_dir() * 200.0, mask)
	return get_world_3d().direct_space_state.intersect_ray(q)


func aim_point() -> Vector3:
	var hit := _ray(Game.L_WORLD | Game.L_ENEMY)
	return hit.position if hit else eye() + look_dir() * 200.0


func aimed_enemy() -> Enemy:
	var hit := _ray(Game.L_WORLD | Game.L_ENEMY)
	return hit.collider as Enemy if hit else null
