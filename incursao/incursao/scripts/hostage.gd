class_name Hostage
extends Soldier
## O pesquisador da missão do Javari: fica preso até alguém soltar, depois segue quem o
## jogador controla. Não luta. Se morrer, a missão acaba.

var free_ := false
var _icon: Label3D


func _init() -> void:
	hp = 90.0
	max_hp = 90.0
	weapon = {"model": "glock", "mag": 1, "reload": 1.0}


func _ready() -> void:
	_setup("aventureiro", Game.L_SQUAD)
	rig.unarm()
	crouching = true
	_icon = Label3D.new()
	_icon.text = "Davi"
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.no_depth_test = true
	_icon.fixed_size = true
	_icon.pixel_size = 0.0010
	_icon.font_size = 34
	_icon.outline_size = 9
	_icon.modulate = Color(0.95, 0.82, 0.45)
	_icon.position.y = 2.1
	add_child(_icon)


func release() -> void:
	free_ = true
	crouching = false
	Game.rescued()


func _physics_process(delta: float) -> void:
	_tick(delta)
	_icon.visible = active() and free_ and Game.phase != Game.Phase.ENDED
	if active() and _carried(delta):
		if mount is Vehicle and _hop <= 0.0 and Game.player.mount is not Vehicle and absf((mount as Vehicle).speed) < 1.5:
			(mount as Vehicle).leave(self)
		_animate(delta)
		return
	if active() and free_ and Game.phase != Game.Phase.ENDED and Soldier.embark(self, delta, 5.6):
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
		if mount is Vehicle:
			(mount as Vehicle).leave(self, true)
		dead = true
		_col.set_deferred("disabled", true)
		Game.finish(false, "O pesquisador morreu.")
