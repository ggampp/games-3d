class_name Guard
extends Soldier
## Gente da Base Harpia: faz a ronda ou fica no posto, e acompanha com os olhos quem passa.

var look := "guarnicao"
var gun := "m4" ## vazio: de mãos livres
var route: Array[Vector3] = [] ## um ponto só é posto fixo
var facing := 0.0
var title := ""
var bench := 0.0 ## altura do assento; acima de zero, fica sentado
var _leg := 0
var _wait := 0.0


func _ready() -> void:
	weapon = {"model": gun if gun else "glock", "mag": 1, "reload": 1.0}
	_setup(look, Game.L_SQUAD)
	if gun == "":
		rig.unarm()
	else:
		rig.duo.strap()
		rig.hang()
	rotation.y = facing
	if bench > 0.0:
		rig.sit({"hip": Vector3(0, bench + 0.09, 0), "feet": [Vector3(-0.16, 0.10, -0.42), Vector3(0.17, 0.10, -0.36)], "bend": 0.22, "style": "banco"})
	_wait = randf_range(0.0, 3.0)
	if title:
		var l := Label3D.new()
		l.text = title
		l.font = MenuSkin.FACE
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.pixel_size = 0.0022
		l.font_size = 48
		l.outline_size = 12
		l.modulate = Color(0.93, 0.90, 0.80)
		l.position.y = 2.12
		l.visibility_range_end = 9.0
		add_child(l)


func _physics_process(delta: float) -> void:
	_tick(delta)
	if bench > 0.0:
		velocity = Vector3.ZERO
		_animate(delta)
		return
	var goal := route[_leg % route.size()]
	var dir := Vector3.ZERO
	if Game.flat_dist(goal, global_position) > 0.7:
		dir = _nav_dir(goal)
		_face(dir, delta, 4.0)
	elif route.size() > 1:
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(2.0, 6.0)
			_leg += 1
	else:
		rotation.y = lerp_angle(rotation.y, facing, minf(1.0, delta * 2.0))
	_move(dir, 1.35, delta)
	_animate(delta)


func _at_ease() -> bool:
	return true


func _gaze() -> Vector2:
	var d := Game.player.global_position - global_position
	var yaw := wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI)
	if d.length() < 6.5 and absf(yaw) < 1.5:
		return Vector2(clampf(yaw, -1.0, 1.0), 0.0)
	var t := Time.get_ticks_msec() * 0.001 + get_index() * 5.0
	return Vector2((sin(t * 0.5) + 0.5 * sin(t * 1.3)) * 0.4, sin(t * 0.4) * 0.05)
