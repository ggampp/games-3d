class_name Ally
extends Soldier
## Soldado do posto amigo que a equipe vai socorrer: defende uma barricada, muda para a que está sendo atacada,
## cai ferido e pode ser levantado. O socorrista faz isso sozinho, se estiver de pé. Se todos morrem, o posto cai.

const BLEED := 80.0 ## tempo até o ferido morrer
const REACH := 42.0 ## até onde escolhe alvo

var look := "guarnicao"
var gun := "m4"
var title := "Soldado"
var medic := false
var post := 0 ## qual de `World.posts`
var target: Enemy
var bleed := BLEED
var hurt_ago := 99.0
var _think := randf() * 0.3
var _burst := 0
var _still := 0.0 ## há quanto tempo não vê ninguém
var _heal := 0.0
var _jam := 0.0
var _label: Label3D


func _ready() -> void:
	weapon = Arsenal.enemy(gun)
	weapon.damage *= 0.95
	weapon.sound = "fuzil"
	ammo = weapon.mag
	reserve = 9999
	hp = 100.0
	max_hp = 100.0
	target_mask = Game.L_ENEMY
	_setup(look, Game.L_SQUAD)
	rotation.y = Game.world.posts[post][1]
	_label = Label3D.new()
	_label.font = MenuSkin.FACE
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.0022
	_label.font_size = 48
	_label.outline_size = 12
	_label.position.y = 2.12
	_label.visibility_range_end = 30.0
	add_child(_label)
	_name()


func _name() -> void:
	_label.text = title if active() else ("Ferido: %s" % title if not dead else "")
	_label.modulate = Color(0.80, 0.90, 0.62) if active() else Color(1.0, 0.42, 0.28)
	_label.no_depth_test = downed and not dead
	_label.position.y = 2.12 if active() else 0.9


func _physics_process(delta: float) -> void:
	_tick(delta)
	hurt_ago += delta
	if not active():
		_move(Vector3.ZERO, 0.0, delta)
		if downed and not dead and Game.phase != Game.Phase.ENDED:
			bleed -= delta
			if bleed <= 0.0:
				_die()
		_animate(delta)
		return
	if hurt_ago > 8.0 and hp < max_hp * 0.8:
		hp += 4.0 * delta
	_think -= delta
	if _think <= 0.0:
		_think = 0.3
		_choose()
	var hurt_one := _patient() if medic else null
	if hurt_one:
		_treat(hurt_one, delta)
	else:
		_hold(delta)
	_animate(delta)


func _hands_on() -> bool:
	return reload_left > 0.0 or Game.alarm


## O inimigo mais perto que está à vista; sem ninguém à vista por uns segundos, vai para a barricada mais ameaçada.
func _choose() -> void:
	target = null
	if not Game.post_awake():
		return
	var best := REACH
	var near: Enemy = null
	var gap := 60.0
	for e in Game.enemies:
		if e.dead:
			continue
		var d := e.global_position.distance_to(global_position)
		if d < gap:
			gap = d
			near = e
		if d < best and Game.can_see(head(), e.chest()):
			best = d
			target = e
	_still = 0.0 if target else _still + 0.3
	if _still > 4.0 and near and Game.wave_on:
		_still = 0.0
		var score := INF
		var to := post
		for i in Game.world.posts.size():
			if Game.allies.any(func(a: Ally) -> bool: return a != self and a.active() and a.post == i):
				continue
			var at: Vector3 = Game.world.posts[i][0]
			var s := Game.flat_dist(at, near.global_position) + 0.6 * Game.flat_dist(at, global_position)
			if s < score:
				score = s
				to = i
		post = to


## O lugar da barricada, já ajustado à malha por onde se anda.
func _barricade() -> Vector3:
	var p: Array = Game.world.posts[post]
	if p.size() < 3:
		var near := Game.on_nav(p[0])
		if Game.flat_dist(near, p[0]) < 2.5: # nos primeiros instantes a malha ainda não está toda lá
			p[0] = near
			p.append(true)
	return p[0]


## Enroscado em saco ou barraca: volta para a malha mais perto.
func _free_up(moving: bool, delta: float) -> void:
	_jam = _jam + delta if moving and get_real_velocity().length() < 0.35 else 0.0
	if _jam > 1.2:
		_jam = 0.0
		var near := Game.on_nav(global_position)
		if Game.flat_dist(near, global_position) < 3.0:
			global_position = near + Vector3.UP * 0.05


func _hold(delta: float) -> void:
	var at := _barricade()
	var gap := Game.flat_dist(at, global_position)
	var dir := _nav_dir(at) if gap > 0.7 else Vector3.ZERO
	aiming = target != null
	_free_up(dir != Vector3.ZERO, delta)
	# atrás da barricada: abaixa para recarregar e depois de levar tiro, levanta para atirar
	crouching = gap < 1.0 and (reload_left > 0.0 or hurt_ago < 1.2 or cooldown > 0.35 or (target == null and Game.wave_on and int(_still) % 4 < 2))
	_move((dir + _separation(Game.allies)).limit_length(1.0), 4.6 if Game.wave_on or target else 2.2, delta)
	if target:
		aim_point = target.chest()
		_face(aim_point - global_position, delta, 10.0)
		if can_fire() and not crouching and absf(angle_difference(rotation.y, atan2(global_position.x - aim_point.x, global_position.z - aim_point.z))) < 0.3:
			_shoot(aim_point, weapon.spread + 0.8 + (1.5 if dir != Vector3.ZERO else 0.0))
			_burst += 1
			if _burst >= weapon.get("burst", 4):
				_burst = 0
				cooldown = randf_range(0.7, 1.5)
	elif dir != Vector3.ZERO:
		_face(dir, delta)
	else:
		var out: float = Game.world.posts[post][1]
		rotation.y = lerp_angle(rotation.y, out + 0.5 * sin(Time.get_ticks_msec() * 0.0005 + post * 2.0), minf(1.0, delta * 3.0))
	if ammo == 0 or (target == null and ammo < weapon.mag * 0.5):
		start_reload()


## Ferido mais perto que ninguém está levantando: gente do posto e, dentro dele, a equipe.
func _patient() -> Soldier:
	var best: Soldier = null
	var gap := 60.0
	for s: Soldier in Game.allies + Game.squad:
		if s != self and s.downed and not s.dead and Game.flat_dist(s.global_position, World.CAMP) < World.CAMP_R + 8.0:
			var d := Game.flat_dist(s.global_position, global_position)
			if d < gap:
				gap = d
				best = s
	return best


func _treat(who: Soldier, delta: float) -> void:
	aiming = false
	var gap := Game.flat_dist(who.global_position, global_position)
	if gap > 1.4:
		crouching = false
		_heal = 0.0
		var dir := _nav_dir(who.global_position)
		_move(dir, 5.0, delta)
		_face(dir, delta)
		_free_up(true, delta)
		return
	crouching = true
	_move(Vector3.ZERO, 0.0, delta)
	_face(who.global_position - global_position, delta)
	_heal += delta
	if _heal > 4.5:
		_heal = 0.0
		who.call("revive")


func _on_shot(from: Vector3, to: Vector3) -> void:
	for e in Game.enemies:
		if not e.dead:
			var c := e.global_position + Vector3.UP
			if Geometry3D.get_closest_point_to_segment(c, from, to).distance_to(c) < 1.4:
				e.suppress(0.10)


func hurt(amount: float, _from: Vector3) -> void:
	if not active() or Game.phase == Game.Phase.ENDED:
		return
	hp -= amount * 0.7
	hurt_ago = 0.0
	if hp <= 0.0:
		hp = 0.0
		downed = true
		bleed = BLEED
		aiming = false
		reload_left = 0.0
		_name()
		Game.say("%s do posto ferido. Levantem-no com E." % title, 3.5)


func revive() -> void:
	if dead:
		return
	downed = false
	hp = max_hp * 0.5
	hurt_ago = 0.0
	_name()
	Game.say("%s de volta à barricada." % title, 2.0)


func _die() -> void:
	dead = true
	_name()
	_col.set_deferred("disabled", true)
	Game.ally_lost(self)
