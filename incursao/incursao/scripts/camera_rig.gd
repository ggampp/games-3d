class_name CameraRig
extends Node3D
## Câmera sobre o ombro. O mouse gira; botão direito aproxima.

const SENS := 0.0022

var yaw := 0.0
var pitch := -0.08
var arm: SpringArm3D
var cam: Camera3D
var _kick := 0.0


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
	return p.global_position + Vector3.UP * (1.15 if p.crouching else (0.7 if p.downed else 1.62))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var k := SENS * cam.fov / 68.0
		yaw -= event.relative.x * k
		pitch = clampf(pitch - event.relative.y * k, -1.1, 0.9)


func kick(deg: float) -> void:
	_kick += deg_to_rad(deg)
	yaw += deg_to_rad(randf_range(-deg, deg) * 0.4)


func _process(delta: float) -> void:
	if Game.player == null:
		return
	var aim := Input.is_action_pressed("aim") and Game.player.active() and Game.phase not in [Game.Phase.ENDED, Game.Phase.BASE]
	global_position = global_position.lerp(_pivot(), 1.0 - exp(-delta * 16.0))
	var k := 1.0 - exp(-delta * 12.0)
	pitch = minf(0.9, pitch + _kick * k)
	_kick -= _kick * k
	rotation.y = yaw
	arm.rotation.x = pitch
	var scout := Game.player.id == "batedora"
	var big := Game.player.id == "pesado" # a mochila ocupa mais tela
	arm.position.x = lerpf(arm.position.x, (0.5 if aim else 0.62) * (1.5 if big else 1.0), k)
	arm.spring_length = lerpf(arm.spring_length, (1.35 if aim else 3.0) * (1.3 if big else 1.0), k)
	if Relief.grid and absf(global_position.z - 10.0) < 9.0 and pitch > 0.0: # olhando para cima, não mergulha no rio
		var above := global_position.y - Relief.WATER - 0.18
		arm.spring_length = minf(arm.spring_length, maxf(0.5, above / sin(maxf(pitch, 0.01))))
	cam.fov = lerpf(cam.fov, (26.0 if scout else 48.0) if aim else 68.0, k)


func eye() -> Vector3:
	return cam.global_position


func look_dir() -> Vector3:
	return -cam.global_basis.z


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
