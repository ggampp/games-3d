class_name Operative
extends Soldier
## Um dos três operadores: obedece ao jogador ou à IA de companheiro.

const DATA := {
	"batedora": {
		"name": "Batedora", "role": "Reconhecimento", "hp": 80.0, "walk": 3.7, "run": 6.9, "sneak": 2.3,
		"noise": 0.5, "visibility": 0.75, "ability": "Marcar inimigos", "recharge": 8.0,
		"weapon": {"name": "Carabina silenciada", "model": "carabina_furtiva", "auto": true, "damage": 26.0, "rate": 0.14, "mag": 30, "reserve": 150, "spread": 0.5, "range": 110.0, "noise": 11.0, "reload": 1.9, "suppress": 0.15, "sound": "carabina"},
		"second": {"name": "Pistola silenciada", "model": "pistola_silenciada", "auto": false, "damage": 30.0, "rate": 0.17, "mag": 15, "reserve": 60, "spread": 0.8, "range": 60.0, "noise": 6.0, "reload": 1.4, "suppress": 0.1, "sound": "pistola_silenciada"},
	},
	"lider": {
		"name": "Líder", "role": "Comando", "hp": 110.0, "walk": 3.4, "run": 6.1, "sneak": 1.9,
		"noise": 1.0, "visibility": 1.0, "ability": "Morteiro pelo rádio", "recharge": 60.0,
		"weapon": {"name": "Fuzil de assalto", "model": "fuzil", "auto": true, "damage": 29.0, "rate": 0.12, "mag": 30, "reserve": 180, "spread": 0.8, "range": 100.0, "noise": 38.0, "reload": 2.2, "suppress": 0.25, "sound": "fuzil"},
		"second": {"name": "Revólver", "model": "revolver", "auto": false, "drum": true, "damage": 58.0, "rate": 0.34, "mag": 6, "reserve": 36, "spread": 0.7, "range": 70.0, "noise": 38.0, "reload": 2.4, "suppress": 0.25, "sound": "revolver"},
	},
	"pesado": {
		"name": "Pesado", "role": "Força", "hp": 175.0, "walk": 2.9, "run": 4.9, "sneak": 1.5,
		"noise": 1.6, "visibility": 1.25, "ability": "Fogo de supressão", "recharge": 25.0,
		"weapon": {"name": "Metralhadora", "model": "metralhadora", "auto": true, "damage": 21.0, "rate": 0.085, "mag": 100, "reserve": 300, "spread": 1.7, "range": 90.0, "noise": 42.0, "reload": 4.2, "suppress": 0.35, "sound": "metralhadora"},
		"second": {"name": "Escopeta", "model": "escopeta", "auto": false, "pellets": 8, "damage": 15.0, "rate": 0.8, "mag": 7, "reserve": 35, "spread": 3.2, "range": 32.0, "noise": 45.0, "reload": 3.0, "suppress": 0.5, "sound": "escopeta"},
	},
}
const BLEED_TIME := 60.0
const MARK_RANGE := 75.0

var id := ""
var guns: Array[Dictionary] = []
var bags: Array[Array] = [] ## munição guardada de cada arma: [no carregador, reserva]
var _full := [[1.0, 1.0], [1.0, 1.0]] ## quanto cada carregador e cada reserva têm, de 0 a 1
var slot := 0
var info := {}
var ability_wait := 0.0
var suppress_left := 0.0
var bleed := BLEED_TIME
var bloom := 0.0
var interact := {}
var interact_t := 0.0
var order := Vector3.INF
var hold_pos := Vector3.INF
var focus: Enemy
var hurt_from := Vector3.INF
var hurt_ago := 99.0
var _exposed := 0.0
static var _warned := false ## já avisou como é andar no rio
var _step := 0.0
var _think := 0.0
var _burst := 0
var _target: Enemy
var _revive_t := 0.0
# companheiro: cada um tem lugar, cautela e ritmo próprios
var _post := Vector3.INF ## onde está parado ou para onde vai
var _heading := Vector3.FORWARD ## rumo de quem ele segue
var _moving := false
var _low := false
var _low_t := 0.0
var _look_dir := Vector3.ZERO
var _look_t := 0.0
# descanso na base: `way` são os pontos por onde vai a pé, o último em frente ao assento
# abrigo do jogador: encostado no obstáculo ele se encolhe sozinho; mirar o tira de trás, e soltar o devolve
var wall := {} ## n (da parede para ele), top, face
var tucked := false
var can_pass := {} ## o que o espaço faria aqui, para o aviso na tela
var _auto_low := false ## foi o abrigo que o agachou, não a tecla
var _no_tuck := false ## levantou-se de propósito: só volta a se encolher em outro lugar
var _wall_t := 0.0
var _order_gap := INF ## cumprida a ordem, o mais perto que quem comanda esteve
var _order_t := 0.0
var _behind_t := 0.0 ## há quanto tempo está parado longe de quem deveria seguir
var _sign: Node3D ## caído: o facho que mostra onde está
var _home := Vector3.INF ## de onde saiu para atirar pelo lado
var _lean := Vector3.INF
var _pull_t := 0.0 ## gatilho puxado antes de ter linha de tiro
static var _told := false
static var trail := {} ## por onde o jogador passou: os companheiros passam atrás
var _threat := Vector3.INF ## companheiro: de onde vem o perigo
var _threat_t := 0.0
var rest := {} ## way, at (o assento), yaw e seat (a altura dele)
var seated := false
var _rest_i := 0


func init(kind: String) -> void:
	id = kind
	info = Themes.join(DATA[kind], Themes.now.squad[kind])
	guns = [Arsenal.weapon(kind), Arsenal.weapon(kind, 1)]
	bags = [[guns[0].mag, guns[0].reserve], [guns[1].mag, guns[1].reserve]]
	weapon = guns[0]
	hp = info.hp
	max_hp = info.hp
	ammo = weapon.mag
	reserve = weapon.reserve
	target_mask = Game.L_ENEMY


func _ready() -> void:
	_setup(info.get("body", id), Game.L_SQUAD)
	rig.set_weapon(weapon.model, true, guns[1].model)


func on_control() -> void:
	order = Vector3.INF
	hold_pos = Vector3.INF
	_post = Vector3.INF
	interact_t = 0.0
	wall = {}
	_untuck()
	if shield:
		shield.drop()
	Sfx.play("click", -6.0)


func suppress_radius() -> float:
	return 6.0 if suppress_left > 0.0 else (2.6 if id == "pesado" else 1.6)


func _physics_process(delta: float) -> void:
	_tick(delta)
	ability_wait = maxf(0.0, ability_wait - delta)
	suppress_left = maxf(0.0, suppress_left - delta)
	bloom = maxf(0.0, bloom - delta * 5.0)
	hurt_ago += delta
	_exposed = maxf(0.0, _exposed - delta)
	if Game.phase == Game.Phase.ENDED:
		aiming = false
		_move(Vector3.ZERO, 0, delta)
	elif not active():
		if mount is Boat: # caído a bordo: o barco o leva
			_carried(delta)
		else:
			_move(Vector3.ZERO, 0, delta)
		_bleed(delta)
	else:
		if hurt_ago > 6.0 and hp < max_hp * 0.6:
			hp = minf(max_hp * 0.6, hp + 6.0 * delta)
		if rest and (Game.player == self or Game.boarding):
			get_up()
		collision_mask = Game.L_WORLD | Game.L_BARRIER | Game.L_ROOT | (Game.L_VEHICLE if Game.player == self else 0)
		if _carried(delta):
			if mount is Boat:
				_afloat(delta)
			else:
				_riding()
		elif _approaching(delta):
			interact = {}
			aiming = false
		elif Game.player == self:
			_player(delta)
		else:
			_companion(delta)
		_stealth(delta)
	_animate(delta)


## Na base ninguém anda de arma na mão; ela sai do peito quando a missão é chamada.
func _at_ease() -> bool:
	return Game.phase == Game.Phase.BASE and not Game.boarding


## Depois de atirar, a arma fica um instante em guarda, com as duas mãos, antes de voltar para uma só.
func _hands_on() -> bool:
	return reload_left > 0.0 or (_shot_ago < 2.6 and velocity.length() < 4.2)


## Quem é controlado olha para onde a câmera aponta; os companheiros, para o lado que vigiam.
func _gaze() -> Vector2:
	if Game.player == self:
		var yaw := wrapf(Game.camera.yaw - rotation.y, -PI, PI)
		if absf(yaw) > 2.2: # câmera de frente para o rosto: olha para a frente
			return Vector2.ZERO
		if _shot_ago < 2.8: # confere em volta por cima da arma
			yaw += sin((_shot_ago - 1.0) * 3.6) * 0.5 * smoothstep(1.0, 1.4, _shot_ago) * (1.0 - smoothstep(2.3, 2.8, _shot_ago))
		return Vector2(clampf(yaw, -1.1, 1.1), clampf(Game.camera.pitch, -0.5, 0.5))
	var t := Time.get_ticks_msec() * 0.001 + get_index() * 7.0
	var look := Vector2((sin(t * 0.6) + 0.6 * sin(t * 1.4)) * 0.38, sin(t * 0.45) * 0.07)
	if _look_dir != Vector3.ZERO and velocity.length() < 0.4:
		look.x += clampf(wrapf(atan2(-_look_dir.x, -_look_dir.z) - rotation.y, -PI, PI), -0.9, 0.9)
	return look


func _stealth(delta: float) -> void:
	hidden_in_bush = Game.in_bush(global_position)
	var speed := Vector2(velocity.x, velocity.z).length()
	visibility = info.visibility
	if crouching:
		visibility *= 0.12 if hidden_in_bush else 0.5
	elif hidden_in_bush:
		visibility *= 0.5
	if speed > 4.2:
		visibility *= 1.4
	elif wade > 0.6: # só o peito para fora
		visibility *= 0.75
	if mount is Vehicle: # alto, depressa e fazendo barulho
		hidden_in_bush = false
		visibility = info.visibility * 1.5
		return
	var discreet := Game.player != self and not Game.weapons_free()
	if discreet: # companheiros não estragam a furtividade do jogador
		visibility = minf(visibility * 0.5, info.visibility * 0.25)
	if _exposed > 0.0:
		visibility = maxf(visibility, 1.6)
	_step -= speed * delta
	if _step <= 0.0 and speed > 0.5:
		_step = 1.8
		var r := 1.0 if crouching else (14.0 if speed > 4.2 else 6.0)
		if wade > 0.3: # andar na água não tem como ser silencioso
			r = 11.0
		Game.noise(global_position, r * info.noise * (0.4 if discreet else 1.0))


## Em cima de um veículo ou a bordo do helicóptero.
func _riding() -> void:
	interact = {}
	aiming = false
	var car := mount as Vehicle
	if car == null or _hop > 0.0 or _off:
		return
	if Game.player == self:
		var slow := absf(car.speed) < 3.5
		if slow:
			interact = {"label": "Descer" if Controls.touching() else Controls.hint("E", "X") + "   Descer", "time": 0.0, "blocked": true}
		if Input.is_action_just_pressed("interact"):
			if slow:
				car.leave(self)
			else:
				Game.say("Freie para descer.", 1.5)
	elif (Game.player.mount is not Vehicle or Game.player._off) and absf(car.speed) < 1.5:
		car.leave(self)


## A bordo de um barco: quem pilota só cuida do leme; os outros atiram, com a metralhadora ou com o que têm nas mãos.
func _afloat(delta: float) -> void:
	var boat := mount as Boat
	aiming = false
	if _hop > 0.0 or _off:
		interact = {}
		return
	var part := boat.role(seat)
	if Game.player == self:
		aim_point = Game.camera.aim_point()
		var calm: bool = Game.phase == Game.Phase.BASE
		var firing := Input.is_action_pressed("fire") and not calm
		var pull: bool = firing if weapon.auto else Input.is_action_just_pressed("fire")
		if part == "arma":
			boat.want_aim(seat, aim_point)
			if firing:
				boat.fire(self, aim_point)
		elif part == "tiro" and not calm:
			if firing or Input.is_action_pressed("aim") or reload_left > 0.0:
				boat.want_aim(seat, aim_point)
			aiming = boat.loose(seat) and (firing or Input.is_action_pressed("aim") or _exposed > 0.4)
			if Input.is_action_just_pressed("reload"):
				start_reload()
			_pull_t = 0.6 if pull else maxf(0.0, _pull_t - delta)
			if _pull_t > 0.0 and boat.loose(seat) and rig.aim_t > 0.6 and boat.facing(seat, aim_point) and can_fire():
				_pull_t = 0.0
				_fire_player()
			elif firing and ammo == 0:
				start_reload()
		if not calm and part != "piloto" and Input.is_action_just_pressed("ability"):
			use_ability()
		_update_interaction(delta)
		return
	interact = {}
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		_target = _pick_target()
	var gone: bool = Game.player.mount != boat or Game.player._off
	if gone and absf(boat.speed) < 1.5 and boat.crew().has(self):
		boat.leave(self)
		return
	if part == "piloto":
		return
	var hurt_one: Array = boat.crew().filter(func(s: Soldier) -> bool: return s is Operative and s.downed and not s.dead)
	if hurt_one and (part == "tiro" or _target == null):
		_revive_t += delta
		if _revive_t > 5.0:
			_revive_t = 0.0
			(hurt_one[0] as Operative).revive()
		return
	_revive_t = 0.0
	if _target:
		aim_point = _target.chest()
		if part == "arma":
			boat.want_aim(seat, aim_point)
			_rest_fire -= delta
			if _rest_fire <= 0.0 and boat.fire(self, aim_point):
				_burst += 1
				if _burst >= 12:
					_burst = 0
					_rest_fire = randf_range(0.7, 1.3)
		else:
			boat.want_aim(seat, aim_point)
			aiming = boat.loose(seat)
			if aiming and rig.aim_t > 0.6 and boat.facing(seat, aim_point) and can_fire():
				_shoot(aim_point, weapon.spread + 1.8)
				_burst += 1
				if _burst >= (10 if id == "pesado" else 4):
					_burst = 0
					cooldown = randf_range(0.6, 1.1)
	if ammo == 0 or (_target == null and ammo < weapon.mag * 0.4):
		start_reload()
	if reserve == 0:
		reserve = weapon.mag


var _rest_fire := 0.0


## Companheiro a caminho de um lugar: no helicóptero que espera ou no veículo do comboio.
func _embark(delta: float) -> bool:
	return Soldier.embark(self, delta, info.run)


# --- controle do jogador -----------------------------------------------------------

func _player(delta: float) -> void:
	var cam := Game.camera
	var iv := Input.get_vector("left", "right", "forward", "back")
	var dir := (Basis(Vector3.UP, cam.yaw) * Vector3(iv.x, 0, iv.y)).limit_length(1.0)
	if wade > 0.3 and not _warned:
		_warned = true
		Game.say("No rio todos andam devagar, sem correr nem agachar, e fazem barulho.", 5.0)
	if Input.is_action_just_pressed("crouch"):
		crouching = not crouching
	var calm: bool = Game.phase == Game.Phase.BASE # na base ninguém aponta arma
	var firing := Input.is_action_pressed("fire") and not calm
	var pull: bool = firing if weapon.auto else Input.is_action_just_pressed("fire")
	var running := Input.is_action_pressed("run") and dir.length() > 0.1 and not firing and not Input.is_action_pressed("aim")
	if running:
		crouching = false
	if not calm and Input.is_action_just_pressed("jump"):
		leap.ask()
	aiming = not calm and not leap.busy() and (firing or Input.is_action_pressed("aim") or _exposed > 0.4)
	var speed: float = info.run if running else (info.sneak if crouching else info.walk)
	if Input.is_action_pressed("aim"):
		speed *= 0.65
	if suppress_left > 0.0:
		speed *= 0.6
	aim_point = cam.aim_point()
	if not calm:
		var side := _tuck(dir, running, delta)
		if side != Vector3.ZERO:
			dir = side
			speed = 2.6
		elif tucked and crouching:
			speed = info.sneak
	_move(dir, speed, delta)
	if leap.busy():
		interact = {}
		return
	_face(aim_point - global_position if aiming else dir, delta, 16.0 if aiming else 10.0)
	if calm:
		_update_interaction(delta)
		return
	if Input.is_action_just_pressed("reload"):
		start_reload()
	_pull_t = 0.45 if pull else maxf(0.0, _pull_t - delta)
	if (pull or _pull_t > 0.0 and not wall.is_empty()) and can_fire() and _clear_line():
		_pull_t = 0.0
		_fire_player()
	elif firing and ammo == 0:
		start_reload()
	if Input.is_action_just_pressed("ability"):
		use_ability()
	if Game.phase == Game.Phase.RANGE: # F e G escolhem o objeto e a distância
		_update_interaction(delta)
		return
	if Input.is_action_just_pressed("order"):
		give_order()
	if Input.is_action_just_pressed("hold"):
		toggle_hold()
	_update_interaction(delta)


## Encostado num obstáculo durante o tiroteio, ou agachado atrás dele, o jogador fica abrigado. Do que é
## baixo ele se ergue para mirar; do que é alto, dá um passo para o lado. Devolve esse passo, ou zero.
func _tuck(dir: Vector3, running: bool, delta: float) -> Vector3:
	_wall_t -= delta
	if running or leap.busy() or leap.pending > 0 or wade > 0.1:
		_untuck()
		can_pass = {}
		return Vector3.ZERO
	if _wall_t <= 0.0:
		_wall_t = 0.1
		var ahead := dir if dir.length() > 0.3 else -global_basis.z
		can_pass = leap.scan(ahead, 1.5)
		if _lean == Vector3.INF or dir.length() > 0.3:
			var was := wall
			wall = _wall(dir)
			if wall.is_empty() or was and (was.n as Vector3).dot(wall.n) < 0.5:
				_no_tuck = false
	if wall.is_empty() or dir.dot(wall.n) > 0.5:
		_untuck()
		return Vector3.ZERO
	if _auto_low and not crouching: # apertou agachar: quer ficar em pé
		_auto_low = false
		_no_tuck = true
	var hot := Game.weapons_free()
	var small: bool = wall.top <= Abrigo.OVER
	tucked = not _no_tuck and (hot or crouching or _low_again)
	if not tucked:
		return Vector3.ZERO
	if hot and not _told:
		_told = true
		Game.say("Abrigado. Mire ou atire para sair de trás; solte para voltar.", 4.0)
	if small:
		if not aiming:
			if not crouching:
				crouching = true
				_auto_low = true
		elif crouching and _blocked(global_position + Vector3.UP * 0.85, 1.6) and not _blocked(global_position + Vector3.UP * 1.35, 1.6):
			crouching = false
			_auto_low = false
			_low_again = true
		return Vector3.ZERO
	# alto: pelo lado mais perto que abre a linha de tiro
	if aiming and dir.length() < 0.3:
		var reach := 1.8 + Raizes.apart(global_position)
		if _lean == Vector3.INF and _blocked(global_position + Vector3.UP * 1.35, reach):
			var right := Basis(Vector3.UP, Game.camera.yaw).x
			for k: float in [0.4, 0.55, 0.7, 0.9, 1.1]:
				for s: float in [1.0, -1.0]:
					var to := global_position + right * s * k
					if _lean == Vector3.INF and not _blocked(to + Vector3.UP * 1.35, reach) and not Raizes.tight(to) and Abrigo._hit(self, global_position + Vector3.UP * 0.9, to + right * s * 0.3 + Vector3.UP * 0.9).is_empty():
						_home = global_position
						_lean = to + right * s * 0.05
	elif _lean != Vector3.INF and not aiming:
		_lean = Vector3.INF
	var goal := _lean if _lean != Vector3.INF else _home
	if dir.length() > 0.3:
		_home = Vector3.INF
		_lean = Vector3.INF
	elif goal != Vector3.INF:
		var d := (goal - global_position) * Vector3(1, 0, 1)
		if d.length() > 0.06:
			return d.normalized() * clampf(d.length() * 3.5, 0.25, 1.0)
		if _lean == Vector3.INF:
			_home = Vector3.INF
	return Vector3.ZERO


var _low_again := false ## levantou só para atirar


func _untuck() -> void:
	if _auto_low:
		crouching = false
	_auto_low = false
	_low_again = false
	tucked = false
	_home = Vector3.INF
	_lean = Vector3.INF


func _hidden() -> int:
	if Game.player != self:
		return super()
	return 0 if not tucked or aiming or wall.is_empty() or _lean != Vector3.INF else (1 if wall.top <= Abrigo.OVER else 2)


## A face mais perto, a menos de um braço, que serve de abrigo.
func _wall(dir: Vector3) -> Dictionary:
	var from := global_position + Vector3.UP * 0.55
	var best := {}
	var near := 1.05 + Raizes.apart(global_position) # atrás de raiz larga, o tronco fica mais longe
	var looks: Array[Vector3] = []
	for i in 8:
		looks.append(Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0))
	if dir.length() > 0.3:
		looks.append(dir.normalized())
	if wall:
		looks.append(-(wall.n as Vector3))
	for l in looks:
		var h := Abrigo._hit(self, from, from + l * near)
		if h and absf((h.normal as Vector3).y) < 0.5:
			near = from.distance_to(h.position)
			best = h
	if best.is_empty():
		return {}
	var n := ((best.normal as Vector3) * Vector3(1, 0, 1)).normalized()
	var high := Abrigo.height(self, best.position, n)
	return {"n": n, "top": high, "face": best.position} if high >= Abrigo.LOWEST else {}


## Há algo entre `from` e o alvo, logo nos primeiros metros?
func _blocked(from: Vector3, reach: float) -> bool:
	var d := aim_point - from
	return not Abrigo._hit(self, from, from + d.limit_length(reach)).is_empty()


## Saindo do abrigo, espera ter linha de tiro para não acertar o próprio escudo.
func _clear_line() -> bool:
	return wall.is_empty() or not tucked or not _blocked(chest(), 1.4 + Raizes.apart(global_position)) or (_lean == Vector3.INF and not crouching)


func crossed(o: Dictionary) -> void:
	super(o)
	_untuck()
	if Game.player == self:
		trail = {"at": o.at, "n": o.n, "half": o.half, "body": o.body, "t": Game.elapsed}


func landed(weight: float) -> void:
	super(weight)
	if Game.phase not in [Game.Phase.BASE, Game.Phase.RANGE]:
		Game.noise(global_position, 9.0 * weight * info.noise)


func _fire_player() -> void:
	var spread: float = weapon.spread + bloom
	if not Input.is_action_pressed("aim"):
		spread *= 2.2
	if crouching:
		spread *= 0.7
	var was := ammo
	if _shoot(aim_point, spread):
		Game.hit_flash = 1.0
		Sfx.play("hit", -8.0)
	if ammo + reserve <= weapon.mag / 2 and suppress_left <= 0.0:
		Falas.team(self, "municao")
	if suppress_left > 0.0:
		ammo = was
		cooldown *= 0.7
	bloom = minf(bloom + 0.35, 2.5)
	Game.camera.kick(weapon.get("kick", 0.35 if id != "pesado" else 0.22) * (0.7 if id == "pesado" and weapon.has("kick") else 1.0))


func _on_shot(from: Vector3, to: Vector3) -> void:
	_exposed = 1.2 if weapon.noise > 15.0 else 0.5 # com silenciador, expõe menos
	Game.squad_shot(self, from, to)


## Alterna entre a arma principal e a secundária.
func swap_weapon(to := -1) -> void:
	to = 1 - slot if to < 0 else to
	if to == slot or not active() or suppress_left > 0.0 or mount and not (mount is Boat and (mount as Boat).loose(seat)) or _hop > 0.0:
		return
	bags[slot] = [ammo, reserve]
	slot = to
	weapon = guns[slot]
	ammo = bags[slot][0]
	reserve = bags[slot][1]
	reload_left = 0.0
	rig.set_weapon(weapon.model, false, guns[1 - slot].model, slot == 1)
	cooldown = rig.duo.secs * 0.92 # só atira com a arma já apontada
	Sfx.play_at("troca", global_position, -4.0, 0.0, 0.0, 0.9) # a que sai...
	Sfx.play_at("troca", global_position, 0.0, 0.0, rig.duo.secs * 0.42, 1.08) # ...e a que entra


## Põe nas mãos as armas escolhidas no arsenal, guardando a proporção de munição.
func equip() -> void:
	bags[slot] = [ammo, reserve]
	for i in 2:
		var new := Arsenal.weapon(id, i)
		var old := guns[i]
		if new.model == old.model:
			continue
		for k in 2: # guarda a fração exata: arredondar a cada troca criaria ou perderia balas
			var top: String = ["mag", "reserve"][k]
			if bags[i][k] != roundi(_full[i][k] * old[top]):
				_full[i][k] = float(bags[i][k]) / old[top]
			bags[i][k] = roundi(_full[i][k] * new[top])
		guns[i] = new
		if i == slot:
			weapon = new
			reload_left = 0.0
			cooldown = 0.4
	rig.set_weapon(weapon.model, true, guns[1 - slot].model, slot == 1)
	ammo = bags[slot][0]
	reserve = bags[slot][1]


## Enche a reserva das duas armas.
func refill() -> void:
	reserve = weapon.reserve
	bags[1 - slot][1] = guns[1 - slot].reserve


## Quanta munição ainda cabe, somando as duas armas.
func ammo_room() -> int:
	return maxi(0, weapon.reserve - reserve) + maxi(0, guns[1 - slot].reserve - bags[1 - slot][1])


## Um carregador do inimigo; devolve quanto coube. Se a arma em uso está cheia, vai para a outra.
func take_ammo() -> int:
	var n := mini(mini(weapon.mag, 50), weapon.reserve - reserve)
	reserve += n
	if n == 0:
		var other := guns[1 - slot]
		n = mini(mini(other.mag, 50), other.reserve - bags[1 - slot][1])
		bags[1 - slot][1] += n
	return n


func use_ability() -> void:
	if ability_wait > 0.0:
		Game.say("%s: disponível em %d s." % [info.ability, ceili(ability_wait)], 1.5)
		return
	match id:
		"batedora": _mark_enemies()
		"lider": _call_mortar()
		"pesado":
			swap_weapon(0)
			suppress_left = 6.0
			ability_wait = info.recharge
			ammo = maxi(ammo, 20)
			reload_left = 0.0
			Game.say("Fogo de supressão! Segure o gatilho para travar os inimigos.", 3.0)
			Falas.team(self, "supressao")


func _mark_enemies() -> void:
	ability_wait = info.recharge
	Sfx.play("radio", -10.0)
	var cam := Game.camera
	var n := 0
	for e in Game.enemies:
		if e.dead:
			continue
		var d := e.head() - cam.eye()
		if d.length() < MARK_RANGE and d.angle_to(cam.look_dir()) < deg_to_rad(28) and Game.can_see(cam.eye(), e.head(), true): # ela acha movimento até entre as folhas
			e.marked = 30.0
			n += 1
			if e.guards_camp() and Game.allies.is_empty():
				Game.locate_camp()
	if n == 0:
		Game.say("Nenhum inimigo à vista nessa direção.", 2.0)
	elif Game.phase != Game.Phase.DATA or n > 0:
		Game.say("%d inimigo%s marcado%s." % [n, "s" if n > 1 else "", "s" if n > 1 else ""], 2.0)
	if n > 0:
		Falas.team(self, "marca")


func _call_mortar() -> void:
	var p := Game.camera.aim_point()
	if p.distance_to(global_position) > 85.0 or p.y - Ragdoll.ground(p) > 4.0:
		Game.say("Mire em um ponto no chão, a até 85 m.", 2.0)
		return
	ability_wait = info.recharge
	p.y = maxf(Ragdoll.ground(p), Relief.WATER)
	Sfx.play("radio")
	Game.say("Morteiro a caminho. Afastem-se do alvo!", 3.0)
	Falas.team(self, "morteiro")
	Fx.ring(p, 6.0, Color(1.0, 0.45, 0.12, 1.0), 5.0)
	for i in 4:
		var o := Vector3(randf_range(-2.8, 2.8), 0, randf_range(-2.8, 2.8)) if i > 0 else Vector3.ZERO
		var tw := create_tween()
		tw.tween_interval(2.8 + i * 0.45)
		tw.tween_callback(Game.explode.bind(p + o, 6.0, 130.0))


func give_order() -> void:
	if id != "lider":
		Game.say("Só o Líder dá ordens de avanço (tecla 2 para assumir).", 2.5)
		return
	var p := Game.camera.aim_point()
	var foe := Game.camera.aimed_enemy()
	Sfx.play("radio", -4.0)
	var i := 0
	for o in Game.squad:
		if o == self or not o.active():
			continue
		if foe:
			o.focus = foe
		else:
			var side := Basis(Vector3.UP, Game.camera.yaw) * Vector3(-1.0 if i == 0 else 1.0, 0, 0)
			o.order = Game.on_nav(Vector3(p.x, 0, p.z) + side)
			o._order_gap = INF
			o._order_t = 0.0
			o.hold_pos = Vector3.INF
		i += 1
	if foe:
		Game.say("Equipe: fogo no alvo!", 2.0)
		Falas.team(self, "fogo")
	else:
		Fx.ring(Vector3(p.x, Ragdoll.ground(p), p.z), 1.4, Color(0.95, 0.68, 0.15, 1.0), 1.6)
		Game.say("Equipe: avancem para a posição.", 2.0)
		Falas.team(self, "avancem")
	Falas.mate("certo", 0.7, 2.1)


## G: quem está em uma posição, ou indo para ela, volta a seguir; com todos seguindo, segura onde está.
func toggle_hold() -> void:
	Game.following = not Game.following or Game.squad.any(func(o: Operative) -> bool: return o.order != Vector3.INF)
	Sfx.play("radio", -8.0)
	for o in Game.squad:
		o.order = Vector3.INF
		o.hold_pos = Vector3.INF if Game.following else o.global_position
	Game.say("Equipe: comigo." if Game.following else "Equipe: segurem posição.", 2.0)
	Falas.team(self, "comigo" if Game.following else "segurem") # só o Líder tem estas; com outro, só vem a resposta
	Falas.mate("certo", 0.7, 1.9)


# --- interação ----------------------------------------------------------------------

func _find_interaction() -> Dictionary:
	if mount is Boat:
		var boat := mount as Boat
		for s in boat.crew():
			if s is Operative and s != self and s.downed and not s.dead:
				return {"label": "Reanimar %s" % s.info.name, "time": 3.0, "action": s.revive}
		if absf(boat.speed) < 2.5 and boat.can_land(seat):
			return {"label": "Descer", "time": 0.1, "action": boat.leave.bind(self), "keep": true}
		return {}
	for o in Game.squad:
		if o != self and o.downed and not o.dead and Game.flat_dist(o.global_position, global_position) < 2.0:
			return {"label": "Reanimar %s" % o.info.name, "time": 3.0, "action": o.revive}
	for a in Game.allies:
		if a.downed and not a.dead and Game.flat_dist(a.global_position, global_position) < 2.0:
			return {"label": "Socorrer: %s" % a.title, "time": 3.0, "action": a.revive}
	for e in Game.enemies:
		if not e.dead and e.state != Enemy.State.COMBAT and Game.flat_dist(e.global_position, global_position) < 1.9:
			if (-e.global_basis.z).dot((global_position - e.global_position).normalized()) < 0.1:
				return {"label": "Neutralizar em silêncio", "time": 0.5, "action": e.takedown}
	if Game.boarding and Game.flat_dist(Game.heli.door(), global_position) < Heli.REACH:
		return {"label": "Embarcar no helicóptero", "time": 0.15, "action": Game.heli.take.bind(self), "keep": true}
	for i in Game.interactables:
		if Game.flat_dist(i.pos, global_position) < i.radius:
			if i.only != "" and i.only != id:
				return {"label": i.denied, "time": 0.0, "blocked": true}
			return i
	var ride: Vehicle = null
	for v in Game.vehicles: # o mais perto, quando há dois lado a lado
		var d := Game.flat_dist(v.global_position, global_position)
		if d < Vehicle.REACH and v.seats[0] == null and not v.hostile() and (ride == null or d < Game.flat_dist(ride.global_position, global_position)):
			ride = v
	return ride.offer(self) if ride else {}


func _update_interaction(delta: float) -> void:
	var found := _find_interaction()
	if found.get("label", "") != interact.get("label", ""):
		interact_t = 0.0
	interact = found
	if interact.is_empty() or interact.has("blocked") or not Input.is_action_pressed("interact"):
		interact_t = 0.0
		return
	if interact_t == 0.0 and String(interact.label).begins_with("Reanimar"):
		Falas.team(self, "socorre")
	interact_t += delta
	if interact_t >= interact.time:
		interact_t = 0.0
		var done := interact
		interact = {}
		if not done.has("keep"): # na base, os postos continuam ali
			Game.interactables.erase(done)
		done.action.call()


# --- companheiro controlado pela IA ---------------------------------------------------

func _companion(delta: float) -> void:
	interact = {}
	if rest:
		_relax(delta)
		return
	if slot != 0:
		swap_weapon(0)
	var lead := Game.player
	_think -= delta
	if _think <= 0.0:
		_think = 0.25
		_target = _pick_target()
		_choose_posture()
	_end_order(lead, delta)
	if _catch_up(lead, delta):
		return
	var goal := _goal(lead)
	var dist := Game.flat_dist(goal, global_position)
	var patient := _patient()
	if patient:
		goal = patient.global_position
		dist = Game.flat_dist(goal, global_position)
		if dist < 1.6:
			crouching = true
			if _revive_t == 0.0:
				Falas.team(self, "socorre")
			_revive_t += delta
			if _revive_t > 4.0:
				_revive_t = 0.0
				patient.revive()
			_move(Vector3.ZERO, 0, delta)
			aiming = false
			return
	_revive_t = 0.0
	if _embark(delta):
		return
	if _follow_over(lead, delta) or _fight_covered(lead, delta):
		return
	var settled := order != Vector3.INF or hold_pos != Vector3.INF
	crouching = _low if not settled else (dist < 1.5)
	var dir := Vector3.ZERO
	var slack := 0.9 if settled else 0.7
	if dist > slack:
		dir = _nav_dir(goal)
	var speed: float = info.walk
	if dist > 7.0 or (lead.velocity.length() > 4.5 and dist > 2.5):
		speed = info.run * 1.08
		crouching = false
	elif crouching:
		speed = maxf(info.sneak, 2.3)
	elif dist < 3.0 and not settled: # chega andando devagar, sem parar de repente
		speed *= clampf(dist / 3.0, 0.45, 1.0)
	if dist > slack:
		_shortcut(goal, delta)
	_move((dir + _separation(Game.squad)).limit_length(1.0), speed, delta)
	aiming = _target != null
	if _target:
		_engage(delta)
	elif dir != Vector3.ZERO:
		_face(dir, delta)
		_look_t = randf_range(0.6, 1.5)
	else:
		_watch(delta)
	if ammo == 0 or (_target == null and ammo < weapon.mag * 0.4):
		start_reload()
	if reserve == 0:
		reserve = weapon.mag


## A ordem de avançar vale até quem comanda ir embora dali: 14 m além do mais perto que chegou, volta a seguir.
func _end_order(lead: Operative, delta: float) -> void:
	if order == Vector3.INF:
		return
	_order_t += delta
	if Game.flat_dist(order, global_position) > 2.0 and _order_t < 25.0: # ainda a caminho
		return
	var gap := Game.flat_dist(lead.global_position, order)
	_order_gap = minf(_order_gap, gap)
	if gap > _order_gap + 14.0:
		order = Vector3.INF
		_post = Vector3.INF


## Rede de segurança: parado há 6 s, longe de quem segue e fora da vista, reaparece atrás dele, também fora da vista.
func _catch_up(lead: Operative, delta: float) -> bool:
	var lost := order == Vector3.INF and hold_pos == Vector3.INF and lead.mount == null and not leap.busy() and _pending == null \
		and Game.flat_dist(lead.global_position, global_position) > 22.0 and get_real_velocity().length() < 0.4 and Game.phase not in [Game.Phase.BASE, Game.Phase.RANGE]
	_behind_t = _behind_t + delta if lost else 0.0
	if _behind_t < 6.0 or _seen(global_position):
		return false
	_behind_t = 4.0 # se não houver lugar agora, tenta de novo em 2 s
	var back := Vector3(sin(Game.camera.yaw), 0, cos(Game.camera.yaw))
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var p := Game.on_nav(lead.global_position + back.rotated(Vector3.UP, turn) * 15.0)
		var gap := Game.flat_dist(p, lead.global_position)
		if gap < 8.0 or gap > 20.0 or p.y < Relief.WATER or _seen(p) or Game.enemies.any(func(e: Enemy) -> bool: return not e.dead and Game.flat_dist(e.global_position, p) < 10.0):
			continue
		global_position = p + Vector3.UP * 0.1
		velocity = Vector3.ZERO
		on_nav_reset()
		_behind_t = 0.0
		return true
	return false


func on_nav_reset() -> void:
	_post = Vector3.INF
	_path = PackedVector3Array()
	_path_to = Vector3.INF
	if shield:
		shield.drop()


## Um corpo ali apareceria na tela?
func _seen(p: Vector3) -> bool:
	var eye := Game.camera.eye()
	var d := p + Vector3.UP - eye
	return d.normalized().dot(Game.camera.look_dir()) > 0.35 and (Game.can_see(eye, p + Vector3.UP * 0.6) or Game.can_see(eye, p + Vector3.UP * 1.6))


## Vira-se para o alvo e atira em rajadas; verdadeiro quando uma delas acaba.
func _engage(delta: float) -> bool:
	aim_point = _target.chest()
	_face(aim_point - global_position, delta, 10.0)
	if can_fire() and absf(angle_difference(rotation.y, atan2(global_position.x - aim_point.x, global_position.z - aim_point.z))) < 0.3:
		_shoot(aim_point, weapon.spread + 1.6)
		_burst += 1
		if _burst >= (10 if id == "pesado" else 4):
			_burst = 0
			cooldown = randf_range(0.6, 1.1)
			return true
	return false


## O jogador acabou de passar por cima de alguma coisa: passa no mesmo lugar, atrás dele.
func _follow_over(lead: Operative, delta: float) -> bool:
	if leap.busy():
		_move(Vector3.ZERO, 0.0, delta)
		return true
	if trail.is_empty() or Game.elapsed - float(trail.t) > 7.0 or not is_instance_valid(trail.body) or order != Vector3.INF or hold_pos != Vector3.INF or pace == null or not rig.captured or _target:
		return false
	var n: Vector3 = trail.n
	var gap := (trail.at - global_position as Vector3).dot(n)
	if gap < 0.2 or (lead.global_position - trail.at as Vector3).dot(n) < 0.2 or Game.flat_dist(trail.at, global_position) > 9.0:
		return false
	var beside: Vector3 = trail.at - n * (float(trail.half) + 1.1)
	var d := (beside - global_position) * Vector3(1, 0, 1)
	aiming = false
	crouching = false
	if gap < float(trail.half) + 1.6 and (d - n * d.dot(n)).length() < 0.8 or leap.pending > 0:
		leap.ask(n)
		_move(n, info.walk, delta)
		_face(n, delta)
		return true
	var dir := _nav_dir(beside) if d.length() > 1.6 else d.normalized()
	_move((dir + _separation(Game.squad) * 0.5).limit_length(1.0), info.run, delta)
	_face(dir, delta)
	return true


## No tiroteio, luta de trás de alguma coisa perto do jogador (ou de onde mandaram ficar).
func _fight_covered(lead: Operative, delta: float) -> bool:
	if shield == null or not shield.tucked(): # encolhido não vê ninguém: o perigo não passou por isso
		_threat_t -= delta
	if _target:
		_threat = _target.global_position
		_threat_t = 4.0
	elif hurt_ago < 0.2 and hurt_from != Vector3.INF:
		_threat = hurt_from * Vector3(1, 0, 1) + Vector3(0, Vehicle.height(hurt_from), 0)
		_threat_t = 4.0
	var center := order if order != Vector3.INF else (hold_pos if hold_pos != Vector3.INF else lead.global_position)
	if _threat_t <= 0.0 or not Game.weapons_free() or lead.mount or Game.boarding or Vector2(lead.velocity.x, lead.velocity.z).length() > 4.6 and Game.flat_dist(lead.global_position, global_position) > 6.0:
		if shield:
			shield.drop()
		return false
	if shield == null:
		shield = Abrigo.new(self)
	if shield.has() and Game.flat_dist(shield.spot, center) > 11.0:
		shield.drop()
	if not shield.has():
		_cover_t -= delta
		if _cover_t > 0.0 or not shield.seek(_threat, center, 8.0, Game.squad):
			if _cover_t <= 0.0:
				_cover_t = 0.7
			return false
	var scared := clampf(1.0 - hurt_ago, 0.0, 1.0)
	if not shield.step(delta, _threat, _target != null, scared):
		return false
	var dir := shield.way()
	var gap := Game.flat_dist(shield.spot, global_position)
	crouching = shield.tucked() and (shield.low or reload_left > 0.0 or scared > 0.0)
	aiming = _target != null and not shield.tucked() and gap < 6.0
	_move((dir + _separation(Game.squad) * (0.4 if gap > 1.0 else 0.0)).limit_length(1.0), info.run if gap > 4.0 else (2.6 if gap < 1.2 else info.walk), delta)
	if aiming:
		if _engage(delta) and shield.out:
			shield.duck()
	elif gap > 1.2:
		_face(dir, delta)
	else:
		aim_point = _threat + Vector3.UP * 1.2
		_face(_threat - global_position, delta, 7.0)
	if ammo == 0 or (_target == null and ammo < weapon.mag * 0.4):
		start_reload()
	if reserve == 0:
		reserve = weapon.mag
	return true


var _cover_t := 0.0


## Na base, vai andando sem pressa até o seu lugar na fogueira ou no refeitório e se senta.
func _relax(delta: float) -> void:
	aiming = false
	crouching = false
	if seated:
		velocity = Vector3.ZERO
		return
	var to: Vector3 = rest.way[_rest_i]
	var d := (to - global_position) * Vector3(1, 0, 1)
	var last: bool = _rest_i == rest.way.size() - 1
	if d.length() < (0.22 if last else 0.8):
		if not last:
			_rest_i += 1
			return
		_move(Vector3.ZERO, 0.0, delta)
		_face(Vector3(-sin(rest.yaw), 0, -cos(rest.yaw)), delta, 5.0)
		if absf(angle_difference(rotation.y, rest.yaw)) < 0.15:
			sit_down()
		return
	var dir := d.normalized() if last else _nav_dir(to) # o último trecho é entre o banco e o fogo: reto
	_move((dir + _separation(Game.squad) * 0.4).limit_length(1.0), 1.75 * (clampf(d.length() / 0.8, 0.4, 1.0) if last else 1.0), delta)
	_face(dir, delta, 6.0)


## `quick`: já aparece sentado.
func sit_down(quick := false) -> void:
	var to := Transform3D(Basis(Vector3.UP, rest.yaw), rest.at)
	rig.sit({"hip": Vector3(0, float(rest.seat) + 0.09, 0), "feet": [Vector3(-0.16, 0.10, -0.42), Vector3(0.17, 0.10, -0.36)], "bend": 0.22, "style": "banco"},
		to.affine_inverse() * global_transform.orthonormalized(), 0.9)
	if quick:
		rig._snap_t = 0.0
	global_transform = to
	velocity = Vector3.ZERO
	seated = true


func get_up() -> void:
	if seated:
		var to := Transform3D(Basis(Vector3.UP, rest.yaw), rest.way[-1])
		rig.stand(to.affine_inverse() * global_transform.orthonormalized(), 0.6)
		global_transform = to
	seated = false
	rest = {}
	_rest_i = 0


func _tread() -> Vector2:
	var t: Vector2 = {"batedora": Vector2(-3.0, 1.12), "lider": Vector2(0.0, 1.0), "pesado": Vector2(2.5, 0.86)}[id]
	return t if Game.player == self else t - Vector2(4.0, 0.0) # os passos de quem se controla ficam na frente


func _goal(lead: Operative) -> Vector3:
	if order != Vector3.INF:
		return order
	if hold_pos != Vector3.INF:
		return hold_pos
	# segue quando o principal se afasta; parado, escolhe um lugar e fica nele
	var v := Vector3(lead.velocity.x, 0, lead.velocity.z)
	var going := v.length() > 0.8
	if going:
		_heading = _heading.slerp(v.normalized(), 0.08).normalized() if _heading.dot(v) > -0.9 * v.length() else v.normalized()
	var gap := Game.flat_dist(lead.global_position, global_position)
	if _post == Vector3.INF or gap > 5.0:
		_moving = true
	elif not going and Game.flat_dist(_post, global_position) < 0.9:
		_moving = false
	if _moving and (going or _post == Vector3.INF or Game.flat_dist(_post, lead.global_position) > 6.0):
		var slot := Vector2(-2.3, 1.8) if id == "batedora" else Vector2(1.9, 2.6)
		if id == "pesado":
			slot = Vector2(2.4 if lead.id == "lider" else -1.6, 3.6)
		var right := _heading.cross(Vector3.UP)
		_post = Game.on_nav(lead.global_position + right * slot.x - _heading * slot.y)
		if _post.y < Relief.WATER and lead.wade < 0.1: # ninguém espera dentro do rio
			_post = Game.on_nav(lead.global_position - _heading * slot.y * 0.5)
	return _post


## Fica em pé ou se abaixa por conta própria: perto de inimigos que ainda não viram
## a equipe, ao levar tiro, ao recarregar ou para atirar com mais firmeza.
func _choose_posture() -> void:
	_low_t -= _think
	if _low_t > 0.0:
		return
	var want := false
	if Game.weapons_free():
		var still := Vector2(velocity.x, velocity.z).length() < 0.6
		if still and _target and not Game.can_see(global_position + Vector3.UP * 0.85, _target.chest()):
			want = false # abaixado, a cobertura taparia o tiro
		elif still:
			want = hurt_ago < 3.0 or reload_left > 0.0 or (_target != null and randf() < 0.3)
	else:
		var care: float = {"batedora": 24.0, "lider": 17.0, "pesado": 12.0}[id]
		for e in Game.enemies:
			if not e.dead and e.global_position.distance_to(global_position) < care:
				want = true
				break
	if want != _low:
		_low = want
		_low_t = randf_range(1.5, 3.5)


## Parado, cada um vigia um lado e muda o olhar de tempos em tempos.
func _watch(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = randf_range(2.5, 6.0)
		var side: float = {"batedora": 0.7, "lider": -0.6, "pesado": -2.3}[id]
		_look_dir = _heading.rotated(Vector3.UP, side + randf_range(-0.7, 0.7))
	_face(_look_dir, delta, 2.5)


func _patient() -> Operative:
	for o in Game.squad:
		if o.downed and not o.dead and Game.flat_dist(o.global_position, global_position) < 40.0:
			for other in Game.squad:
				if other != self and other != Game.player and other.active():
					if Game.flat_dist(other.global_position, o.global_position) < Game.flat_dist(global_position, o.global_position):
						return null
			return o
	return null


func _pick_target() -> Enemy:
	if focus and (focus.dead or not is_instance_valid(focus)):
		focus = null
	if focus and Game.can_see(head(), focus.chest()):
		return focus
	if not Game.weapons_free():
		return null
	var best: Enemy = null
	var best_d := 45.0 if mount is not Boat else 85.0
	for e in Game.enemies:
		if e.dead:
			continue
		var d := e.global_position.distance_to(global_position)
		if e.state != Enemy.State.COMBAT:
			d += 15.0
		if d < best_d and Game.can_see(head(), e.chest()):
			best = e
			best_d = d
	return best


func start_reload() -> void:
	var was := reload_left
	super()
	if reload_left > was and Game.weapons_free() and Game.phase != Game.Phase.RANGE:
		Falas.team(self, "recarga", 0.7)


# --- dano e reanimação -----------------------------------------------------------------

func hurt(amount: float, from: Vector3) -> void:
	if not active() or aboard() or Game.flying or Game.phase == Game.Phase.ENDED:
		return
	if mount is Boat and (mount as Boat).role(seat) == "arma": # as chapas da metralhadora seguram parte
		amount *= 0.55
	hp -= amount * (1.0 if Game.player == self else 0.5)
	hurt_from = from
	hurt_ago = 0.0
	if Game.player == self:
		Controls.rumble(0.3, 0.7, 0.18)
	if hp <= 0.0:
		hp = 0.0
		downed = true
		bleed = BLEED_TIME
		aiming = false
		reload_left = 0.0
		suppress_left = 0.0
		interact = {}
		if mount is Boat: # fica no convés, e outro assume o que ele fazia
			rig.afloat = false
			rig.sit((mount as Boat).pose(seat), Transform3D.IDENTITY, 0.45)
		elif mount is Vehicle or _pending:
			(mount as Vehicle if mount else _pending).leave(self, true)
		Game.say("%s caiu! Reanime com E." % info.name, 4.0)
		Falas.team(self, "ferido")
		Game.operative_fell()


func _bleed(delta: float) -> void:
	if dead:
		return
	_show_fallen()
	bleed -= delta
	if bleed <= 0.0:
		dead = true
		_hide_fallen()
		Game.say("Perdemos: %s." % info.name, 5.0)
		Falas.radio("perda", 0.8)


func revive() -> void:
	if dead:
		return
	downed = false
	_hide_fallen()
	hp = max_hp * 0.45
	hurt_ago = 0.0
	order = Vector3.INF
	Game.say("%s de volta à ação." % info.name, 2.5)
	Falas.team(self, "volta")


## Caído: facho e anel vermelhos sobre ele. O sinal na tela é de `Hud._fallen`, e a marca nos mapas, de `FieldMap`.
func _show_fallen() -> void:
	if _sign == null:
		var red := Color(1.0, 0.24, 0.14)
		_sign = Node3D.new()
		_sign.top_level = true
		add_child(_sign)
		var beam := MeshInstance3D.new()
		beam.mesh = World.beam_mesh(Color(red, 0.75), Vector2(0.8, 3.6))
		beam.position.y = 1.8
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.95
		torus.outer_radius = 1.03
		torus.ring_segments = 4
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = red
		torus.material = glow
		ring.mesh = torus
		ring.position.y = 0.06
		for n: MeshInstance3D in [beam, ring]:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_sign.add_child(n)
	_sign.global_transform = Transform3D(Basis.IDENTITY, Vector3(global_position.x, Ragdoll.ground(global_position), global_position.z))


func _hide_fallen() -> void:
	if _sign:
		_sign.queue_free()
		_sign = null
