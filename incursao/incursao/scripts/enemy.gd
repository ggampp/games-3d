class_name Enemy
extends Soldier
## Mercenário: patrulha, investiga ruídos, combate com cobertura e procura. O que ele faz junto com os outros, e o quanto é
## esperto em cada dificuldade, está em tatica.gd.

enum State { PATROL, INVESTIGATE, COMBAT, SEARCH }

const WEAPON := {"name": "Fuzil", "model": "fuzil_inimigo", "damage": 8.0, "rate": 0.13, "mag": 24, "reserve": 9999, "spread": 2.0, "range": 80.0, "reload": 2.6, "sound": "inimigo"}
const SIGHT := 36.0

var gun := "" ## modelo do arsenal; vazio usa a arma padrão acima
var look := "inimigo" ## aparência: uma das que o tema lista em "foes"

var state := State.PATROL
var route: Array[Vector3] = []
var hunter := false
var apart := false ## das ondas atrás da equipe: cada um vem por um lado, longe dos outros, e só fecha perto dela. Os que atacam o posto amigo, não
var _flank := Vector3.INF
var rooted := false ## guarda de balsa: não sai do lugar
var boss := false ## alvo da missão: mais resistente e anunciado
var marked := 0.0
var detect := 0.0
var suppressed := 0.0
var last_known := Vector3.ZERO
var found_body := false
var target: Soldier
var _leg := 0
var _wait := 0.0
var _sense := 0.0
var _combat_t := 0.0
var _lost_t := 0.0
var _search_t := 0.0
var _burst := 0
var _cover := Vector3.INF
var _cover_t := 0.0
var _dash := false ## correndo de uma cobertura a outra, sem atirar
var _goal := Vector3.INF
var ultimo: Soldier ## o último que viu
var sem_ver := 99.0 ## segundos desde que viu alguém da equipe
var folga := 0.0 ## descanso até poder pedir a vez de atirar
var _rota: Array[Vector3] = [] ## dando a volta: por onde ainda passa
var _rota_t := 0.0
var _espiadas := 0 ## deste abrigo
var _base_yaw := 0.0
var _sway := randf() * 50.0
var _icon: Label3D
var _marker: MeshInstance3D


func _init() -> void:
	hp = 75.0
	max_hp = 75.0
	target_mask = Game.L_SQUAD


func _ready() -> void:
	weapon = WEAPON if gun == "" else Arsenal.enemy(gun)
	ammo = weapon.mag
	weapon = weapon.duplicate()
	weapon.damage *= float(Missions.level().damage)
	wreck = 2.5 / float(Missions.level().damage) # o tiro deles machuca menos a equipe, mas quebra o cenário como os outros
	reserve = weapon.reserve
	_setup(look, Game.L_ENEMY)
	_sense = randf() * 0.15
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false): # a 85 m, a neblina já o cobre
		m.visibility_range_end = 85.0
	_base_yaw = PI + randf_range(-0.4, 0.4)
	rotation.y = _base_yaw
	_icon = Label3D.new()
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.no_depth_test = true
	_icon.fixed_size = true
	_icon.pixel_size = 0.0011
	_icon.font_size = 40
	_icon.outline_size = 10
	_icon.position.y = 2.6
	add_child(_icon)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.17
	cone.bottom_radius = 0.0
	cone.height = 0.28
	cone.radial_segments = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.66, 0.1)
	m.no_depth_test = true
	m.disable_fog = true
	m.render_priority = 10
	_marker = MeshInstance3D.new()
	_marker.mesh = cone
	_marker.material_override = m
	_marker.position.y = 2.15
	_marker.visible = false
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)


## Vira o chefe: aguenta mais, e a etiqueta aparece quando alguém o marca ou o enfrenta.
func crown() -> void:
	boss = true
	hp = 210.0
	max_hp = 210.0


func guards_camp() -> bool:
	return Game.flat_dist(global_position, World.CAMP) < 26.0


## Quem guarda a balsa só se vira.
func _move(dir: Vector3, speed: float, delta: float) -> void:
	super(Vector3.ZERO if rooted else dir, speed, delta)


func _physics_process(delta: float) -> void:
	if dead:
		_animate(delta)
		return
	_tick(delta)
	marked = maxf(0.0, marked - delta)
	suppressed = maxf(0.0, suppressed - delta * float(Tatica.nivel().calma))
	sem_ver += delta
	folga = maxf(0.0, folga - delta)
	_sense -= delta
	if _sense <= 0.0:
		_sense = 0.15
		_look(0.15)
	var held := _carried(delta)
	if held and mount is Boat:
		_aboard(delta)
	elif held: # chegando de moto: só vigia; quem decide parar é o veículo
		var car := mount as Vehicle
		if car and not _off and car.driver() == null and absf(car.speed) < 0.4: # quem dirigia caiu
			car.leave(self)
	elif Game.phase == Game.Phase.ENDED:
		aiming = false
		_move(Vector3.ZERO, 0, delta)
	else:
		match state:
			State.PATROL: _patrol(delta)
			State.INVESTIGATE: _investigate(delta)
			State.COMBAT: _combat(delta)
			State.SEARCH: _search(delta)
	_animate(delta)
	_marker.visible = marked > 0.0
	_marker.position.y = 2.15 + sin(Time.get_ticks_msec() * 0.005) * 0.05
	_icon.text = "!" if state == State.COMBAT else ("?" if state != State.PATROL or detect > 0.12 else "")
	_icon.modulate = Color(1, 0.25, 0.15) if state == State.COMBAT else Color(1, 0.8, 0.25)
	if boss and (marked > 0.0 or state == State.COMBAT):
		_icon.text = "Chefe"
		_icon.modulate = Color(1.0, 0.55, 0.15)
	_icon.visible = Game.player != null and global_position.distance_to(Game.player.global_position) < 50.0


## No barco: quem pilota só pilota; os outros atiram do lugar, em rajadas, pior quanto mais depressa os cascos andam.
func _aboard(delta: float) -> void:
	var boat := mount as Boat
	aiming = false
	if _hop > 0.0 or _off or boat.role(seat) == "piloto" and boat.driver() == self:
		return
	if state == State.INVESTIGATE or state == State.SEARCH: # ninguém ali: volta à ronda
		_search_t += delta
		if _search_t > 25.0:
			_search_t = 0.0
			state = State.PATROL
	if state != State.COMBAT or target == null or not target.active():
		if state == State.COMBAT and target == null:
			_lost_t += delta
		return
	aim_point = target.chest()
	var gap := global_position.distance_to(aim_point)
	if gap > 62.0:
		return
	var rush := (boat.velocity - (target.mount as Boat).velocity if target.mount is Boat else boat.velocity).length()
	if boat.role(seat) == "arma":
		boat.want_aim(seat, aim_point)
		_wait -= delta
		if _wait > 0.0:
			return
		if boat.fire(self, aim_point):
			_burst += 1
			if _burst >= 9:
				_burst = 0
				_wait = randf_range(1.0, 2.1)
		return
	boat.want_aim(seat, aim_point)
	aiming = boat.loose(seat)
	if ammo == 0:
		start_reload()
	if aiming and boat.facing(seat, aim_point) and can_fire() and suppressed < 0.85:
		_shoot(aim_point, weapon.spread + 2.2 + rush * 0.16 + suppressed * 6.0)
		_burst += 1
		if _burst >= weapon.get("burst", 4):
			_burst = 0
			cooldown = randf_range(0.9, 1.8) + suppressed


## Vigia: varre os lados, mais devagar quando anda.
func _gaze() -> Vector2:
	var t := Time.get_ticks_msec() * 0.001 + _sway
	var wide := 0.75 if velocity.length() < 0.3 else 0.32
	return Vector2((sin(t * 0.55) + 0.5 * sin(t * 1.27)) * wide * 0.7, sin(t * 0.4) * 0.08)


## Desconfiado ou procurando, já leva a arma nas duas mãos.
func _hands_on() -> bool:
	return mount == null and (reload_left > 0.0 or state != State.PATROL)


# --- sentidos ------------------------------------------------------------------------

func _look(dt: float) -> void:
	var best: Soldier = null
	var best_rate := 0.0
	var fov := 0.05 if state == State.COMBAT else 0.45 # cosseno do meio-ângulo
	if mount is Boat: # no rio aberto, olha-se em volta
		fov = -2.0 if state != State.PATROL else -0.2
	for o: Soldier in Game.targets():
		if not o.active() or o.aboard():
			continue
		var d := o.global_position - global_position
		var dist := d.length()
		var reach: float = SIGHT * (1.25 if state == State.COMBAT else 1.0) * Game.world.sight
		if dist > reach or (dist > 0.8 and (-global_basis.z).dot(d.normalized()) < fov):
			continue
		if state != State.COMBAT and o.crouching and o.hidden_in_bush and dist > 6.0:
			continue
		if not Game.can_see(head(), o.chest()) and not Game.can_see(head(), o.head()):
			continue
		var vis := o.visibility
		if state == State.COMBAT:
			vis = maxf(vis, 0.5)
		var rate := (0.12 + 2.4 * pow(1.0 - dist / reach, 1.5)) * vis
		if rate > best_rate:
			best_rate = rate
			best = o
	if best:
		detect = minf(1.0, detect + best_rate * dt)
		if state == State.COMBAT:
			target = best
			ultimo = best
			sem_ver = 0.0
			last_known = best.global_position
			_lost_t = 0.0
		elif detect >= 1.0:
			alert(best.global_position)
			target = best
		elif detect > 0.4 and state == State.PATROL:
			_start_investigate(best.global_position)
		elif detect > 0.4:
			_goal = best.global_position
	else:
		detect = maxf(0.0, detect - 0.2 * dt)
		if state == State.COMBAT:
			target = null
	if state == State.PATROL:
		_check_bodies()


func _check_bodies() -> void:
	for e in Game.enemies:
		if e.dead and not e.found_body:
			var d := e.global_position - global_position
			if d.length() < 16.0 and (-global_basis.z).dot(d.normalized()) > 0.45 and Game.can_see(head(), e.global_position + Vector3.UP * 0.4):
				e.found_body = true
				_start_investigate(e.global_position)
				for ally in Game.enemies:
					if ally != self and not ally.dead and ally.global_position.distance_to(global_position) < 18.0:
						ally.hear(e.global_position)
				return


## Atrás de quem vai quem persegue: a equipe ou, na defesa do posto, quem estiver mais perto lá dentro.
func _quarry() -> Vector3:
	var best := Game.player.global_position
	if Game.phase == Game.Phase.DATA:
		for a in Game.allies:
			if a.active() and Game.flat_dist(a.global_position, global_position) < Game.flat_dist(best, global_position):
				best = a.global_position
	return best


func hear(pos: Vector3) -> void:
	match state:
		State.PATROL: _start_investigate(pos)
		State.INVESTIGATE, State.SEARCH:
			_goal = pos
			_search_t = 0.0
		State.COMBAT:
			if target == null:
				last_known = pos


func alert(pos: Vector3) -> void:
	last_known = pos
	if state != State.COMBAT:
		state = State.COMBAT
		_combat_t = 0.0
		_lost_t = 0.0
		_cover = Vector3.INF
		_cover_t = 0.0
		cooldown = randf_range(0.5, 0.9)


func suppress(amount: float) -> void:
	if mount is Vehicle:
		(mount as Vehicle).halt()
	suppressed = minf(1.0, suppressed + amount * float(Tatica.nivel().medo))
	if state != State.COMBAT and Game.player:
		alert(Game.player.global_position)


# --- estados ---------------------------------------------------------------------------

func _patrol(delta: float) -> void:
	aiming = false
	crouching = false
	if route.is_empty():
		_move(Vector3.ZERO, 0, delta)
		return
	var goal := route[_leg % route.size()]
	if Game.flat_dist(goal, global_position) > 1.2:
		var dir := _nav_dir(goal)
		_move(dir, 1.5, delta)
		_face(dir, delta, 4.0)
		_wait = randf_range(2.0, 4.5)
		return
	_move(Vector3.ZERO, 0, delta)
	_wait -= delta
	if route.size() == 1:
		rotation.y = lerp_angle(rotation.y, _base_yaw + sin(Time.get_ticks_msec() * 0.0004 + _base_yaw * 9.0) * 0.8, delta * 2.0)
	elif _wait <= 0.0:
		_leg += 1


func _start_investigate(pos: Vector3) -> void:
	state = State.INVESTIGATE
	_goal = pos
	_wait = 0.8


func _investigate(delta: float) -> void:
	aiming = _wait > 0.0 or Game.flat_dist(_goal, global_position) < 8.0 # vai em guarda e só ergue a arma ao chegar
	aim_point = _goal + Vector3.UP * 1.2
	_wait -= delta
	if _wait > 0.0:
		_face(_goal - global_position, delta, 5.0)
		_move(Vector3.ZERO, 0, delta)
		return
	var dir := _nav_dir(_goal)
	if dir == Vector3.ZERO or Game.flat_dist(_goal, global_position) < 1.8:
		state = State.SEARCH
		_search_t = 0.0
		_cover = global_position
		return
	_move(dir, 2.3, delta)
	_face(dir, delta, 5.0)


func _search(delta: float) -> void:
	aiming = _wait > 2.9 # aponta para o lado novo e segue com o cano baixo
	crouching = false
	_search_t += delta
	if _search_t > 14.0 and not hunter:
		state = State.PATROL
		detect = 0.0
		return
	if hunter and Game.flat_dist(_quarry(), global_position) > 28.0: # segue o rastro, correndo
		alert(_quarry())
		_lost_t = 3.1
		return
	if hunter and _search_t > 6.0:
		_search_t = 0.0
		_start_investigate(_quarry())
		return
	if Game.flat_dist(_goal, global_position) < 1.5 or _wait <= 0.0:
		_wait = 4.0
		var a := randf() * TAU
		_goal = Game.on_nav(_cover + Vector3(cos(a), 0, sin(a)) * randf_range(3, 8))
	_wait -= delta
	var dir := _nav_dir(_goal)
	_move(dir, 1.9, delta)
	_face(dir, delta, 4.0)
	aim_point = global_position - global_basis.z * 8.0 + Vector3.UP * 1.2


func _combat(delta: float) -> void:
	if leap.busy():
		_move(Vector3.ZERO, 0.0, delta)
		return
	aiming = not _dash
	# só quem está vendo a equipe avisa os outros e dispara o alarme
	if target:
		_combat_t += delta
	var aviso: Array = Tatica.nivel().aviso
	if target and _combat_t > aviso[0] and _combat_t - delta <= aviso[0]:
		for e in Game.enemies:
			if e != self and not e.dead and e.global_position.distance_to(global_position) < aviso[1]:
				e.alert(last_known)
				e.sem_ver = minf(e.sem_ver, 1.0) # contaram onde a equipe está
				e.ultimo = target
	if target and _combat_t > 7.0 and not Game.alarm and Game.flat_dist(global_position, World.CAMP) < 38.0:
		Game.raise_alarm()
	aim_point = (target.chest() if target else last_known + Vector3.UP * 1.2)
	if shield == null:
		shield = Abrigo.new(self)
		shield.exposto = Tatica.nivel().fora
	if cercando() and _cerca(delta):
		return
	_cover_t -= delta
	var threat := target.global_position if target else last_known
	if _cover_t <= 0.0 and not shield.out:
		# quem persegue avança de abrigo em abrigo; quem guarda fica por perto do seu
		if shield.seek(threat, global_position, 13.0, Game.enemies, 0.55 if hunter and suppressed < 0.3 else 0.0):
			_cover_t = randf_range(5.0, 9.0)
		else:
			_cover_t = randf_range(0.8, 1.6) if not shield.has() else 2.0
	var insiste := maxf(3.0, float(Tatica.nivel().memoria)) # segundos sem ver ninguém até largar o abrigo e ir procurar
	if shield.has() and _lost_t < insiste:
		if target == null and not shield.tucked(): # encolhido não vê ninguém: só conta quando espia
			_lost_t += delta
		# só sai para atirar quem está com a vez; os outros esperam encolhidos
		var fora := shield.out
		var medo := suppressed
		if (fora or shield.pronto()) and not Game.tatica.pede(self):
			medo = maxf(medo, 0.9)
		if shield.step(delta, threat, target != null, medo):
			if fora and not shield.out:
				_voltou()
			_covered(delta)
			return
		Game.tatica.larga(self)
		_cover_t = 0.0 # deram a volta, ou o abrigo se desfez: procura outro já
	var goal := Vector3.INF
	if target == null:
		_lost_t += delta
		if _lost_t > insiste:
			shield.drop()
			if hunter and Game.flat_dist(last_known, global_position) < 5.0 and Game.flat_dist(_quarry(), global_position) > 20.0:
				last_known = _quarry()
				_lost_t = 3.1
			goal = last_known
			if Game.flat_dist(goal, global_position) < 2.0 or _lost_t > 14.0:
				state = State.SEARCH
				_search_t = 0.0
				_cover = global_position
				_goal = global_position
				detect = 0.3
				return
			if apart and Game.flat_dist(goal, global_position) > 16.0:
				if _flank == Vector3.INF:
					_flank = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(5.0, 11.0)
				goal = Game.on_nav(goal + _flank)
	var dir := Vector3.ZERO
	if goal != Vector3.INF and Game.flat_dist(goal, global_position) > 0.9:
		dir = _nav_dir(goal)
	# até a cobertura longe, abaixa a arma e corre; perto dela freia, ergue a arma e atira
	var gap := Game.flat_dist(goal, global_position) if dir != Vector3.ZERO else 0.0
	if _dash:
		if gap < 1.6 or reload_left > 0.0:
			_dash = false
			cooldown = maxf(cooldown, 0.40)
	elif gap > 4.5 and suppressed < 0.5 and reload_left <= 0.0 and Game.flat_dist(aim_point, global_position) > 12.0:
		_dash = true
	if dir != Vector3.ZERO:
		_shortcut(goal, delta)
	if _dash:
		aiming = false
		crouching = false
		_move((dir + _separation(Game.enemies, 3.4 if apart else 1.1)).limit_length(1.0), 5.3, delta)
		_face(dir, delta, 9.0)
		return
	crouching = dir == Vector3.ZERO and (suppressed > 0.3 or reload_left > 0.0)
	_move((dir + _separation(Game.enemies)).limit_length(1.0), 4.2 * (1.0 - 0.6 * suppressed), delta)
	_face(aim_point - global_position, delta, 8.0)
	if ammo == 0:
		start_reload()
	if target and target.active() and can_fire() and suppressed < 0.85 and Game.tatica.pede(self, true):
		_shoot(aim_point, weapon.spread + suppressed * 7.0 + (1.2 if dir != Vector3.ZERO else 0.0))
		_burst += 1
		if _burst >= weapon.get("burst", 4):
			_burst = 0
			cooldown = randf_range(0.8, 1.6) + suppressed
			Game.tatica.larga(self)


## Lutando de trás do abrigo: corre até ele, encolhe-se, sai para uma rajada e volta.
func _covered(delta: float) -> void:
	var gap := Game.flat_dist(shield.spot, global_position)
	var dir := shield.way()
	if gap < 1.6 or reload_left > 0.0:
		_dash = false
	elif gap > 3.5 and reload_left <= 0.0 and Game.flat_dist(aim_point, global_position) > 9.0:
		_dash = true
	if _dash:
		aiming = false
		crouching = false
		_shortcut(shield.spot, delta)
		_move((dir + _separation(Game.enemies)).limit_length(1.0), 5.3, delta)
		_face(dir, delta, 9.0)
		return
	var hid := shield.tucked()
	aiming = not hid
	crouching = hid and (shield.low or suppressed > 0.3 or reload_left > 0.0)
	_move((dir + _separation(Game.enemies) * (0.6 if gap > 1.0 else 0.0)).limit_length(1.0), (2.6 if gap < 1.2 else 4.2) * (1.0 - 0.4 * suppressed), delta)
	_face(aim_point - global_position, delta, 8.0)
	if ammo == 0 or hid and ammo < weapon.mag * 0.35:
		start_reload()
	if not hid and target and target.active() and can_fire() and suppressed < 0.85 and Game.tatica.pede(self, true):
		_shoot(aim_point, weapon.spread + suppressed * 7.0 + (1.2 if dir != Vector3.ZERO else 0.0))
		_burst += 1
		if _burst >= weapon.get("burst", 4):
			_burst = 0
			cooldown = randf_range(0.5, 0.9) + suppressed
			if shield.out:
				shield.duck()
				_voltou()
			else: # atirava a caminho do abrigo
				Game.tatica.larga(self)
	elif not hid and target == null and sem_ver < _lembra() and can_fire() and suppressed < 0.5 and Game.tatica.pede(self):
		# não vê mais ninguém, mas atira onde viu: quem ficou ali não levanta a cabeça, e quem saiu de mansinho ganha tempo
		_shoot(last_known + Vector3(randf_range(-0.7, 0.7), randf_range(0.5, 1.3), randf_range(-0.7, 0.7)), weapon.spread + 1.5)
		_burst += 1
		if _burst >= 3:
			_burst = 0
			cooldown = randf_range(0.7, 1.3)


## Segundos que ele insiste no último lugar em que viu alguém; mais, se um companheiro está dando a volta.
func _lembra() -> float:
	return float(Tatica.nivel().memoria) * (1.5 if not Game.tatica.cercando().is_empty() else 1.0)


## Encolheu-se de novo: passa a vez e, nos níveis altos, não espia muitas vezes do mesmo lugar.
func _voltou() -> void:
	Game.tatica.larga(self)
	_espiadas += 1
	var muda: int = Tatica.nivel().muda
	if muda > 0 and _espiadas >= muda and suppressed < 0.3 and not rooted:
		if shield.troca(target.global_position if target else last_known, 10.0, Game.enemies):
			_espiadas = 0


# --- dar a volta ----------------------------------------------------------------------------

func cercando() -> bool:
	return not _rota.is_empty()


## Ordem de Tatica: sair do abrigo e ir por estes pontos, enquanto os outros seguram a equipe.
func cerca(por: Array[Vector3]) -> void:
	_rota = por
	_rota_t = 0.0
	Game.tatica.larga(self)
	if shield:
		shield.drop()


## Corre agachado de atenção, sem atirar, até ficar de lado. Falso quando a volta acabou: daí em diante, luta dali.
func _cerca(delta: float) -> bool:
	_rota_t += delta
	var olho := last_known
	var chegou := Game.flat_dist(_rota[0], global_position) < 1.8
	if chegou:
		_rota.remove_at(0)
	var acaba := _rota.is_empty() or _rota_t > 18.0 or suppressed > 0.7
	if not acaba and target and _rota.size() == 1 and Game.flat_dist(target.global_position, global_position) < 22.0: # já o vê de lado
		acaba = true
	if acaba:
		_rota.clear()
		_dash = false
		folga = 0.0
		_espiadas = 0
		_cover_t = 0.0
		cooldown = maxf(cooldown, 0.35)
		return false
	var ultimo_trecho := _rota.size() == 1 and Game.flat_dist(_rota[0], global_position) < 7.0
	_dash = not ultimo_trecho
	aiming = ultimo_trecho
	crouching = false
	aim_point = olho + Vector3.UP * 1.2
	var dir := _nav_dir(_rota[0])
	if dir == Vector3.ZERO:
		_rota.remove_at(0)
		return cercando()
	_shortcut(_rota[0], delta)
	_move((dir + _separation(Game.enemies)).limit_length(1.0), 3.4 if ultimo_trecho else 5.3, delta)
	_face((olho - global_position) if ultimo_trecho else dir, delta, 9.0)
	return true




# --- dano --------------------------------------------------------------------------------

func hurt(amount: float, from: Vector3) -> void:
	if dead:
		return
	if mount is Vehicle:
		(mount as Vehicle).halt()
	hp -= amount * (1.6 if state == State.PATROL else 1.0)
	if shield and shield.out: # levou tiro: volta para trás
		shield.duck(randf_range(1.0, 1.8))
		Game.tatica.larga(self)
	if hp <= 0.0:
		_die()
	else:
		alert(from)
		if Tatica.nivel().muda > 0: # dos níveis altos, responde para onde veio o tiro
			sem_ver = minf(sem_ver, 0.5)


func takedown() -> void:
	if not dead:
		rig.push = global_basis.z * 0.5 # puxado para trás, amolece devagar
		rig.carry = Vector3.ZERO
		rig.limp = 0.1
		_die()


## Tirado do mapa em cima de um veículo: o lugar fica livre.
func _exit_tree() -> void:
	if is_instance_valid(mount) and mount is Vehicle:
		(mount as Vehicle).forget(self)


func _die() -> void:
	leap.cancel()
	if shield:
		shield.drop()
	if mount is Vehicle: # cai do veículo, com a velocidade dele
		(mount as Vehicle).leave(self, true)
	dead = true
	hp = 0.0
	Game.kills += 1
	if Game.player_shot_ago < 0.4 and Game.weapons_free():
		Falas.team(Game.player, "abate", 0.4)
	if boss:
		Game.boss_down()
	Game.world.drop_ammo(global_position)
	collision_layer = 0
	_icon.visible = false
	_marker.visible = false
	_col.set_deferred("disabled", true)
