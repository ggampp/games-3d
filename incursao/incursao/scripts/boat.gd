class_name Boat
extends Vehicle
## Voadeira, lancha de patrulha ou lancha dos bandidos: o Vehicle que anda na água. Os modelos e a física do casco
## (planeio, hélice no raso, deriva na curva, sete apoios na onda) vêm da POC games-3d/rio-amazonas.
## Cada lugar tem um papel: `piloto` comanda, `arma` fica na metralhadora do barco e `tiro` atira com o que traz nas
## mãos. Quem não é o piloto continua lutando, e o jogador pode assumir qualquer um deles: o leme fica com o companheiro.

## Medidas no espaço do modelo: proa em -Z, linha d'água em zero. `floor`, a altura do piso; `rail`, a da borda; `beam`,
## `tight`: a metralhadora fica logo à frente da cabine, e olhando para a proa a câmera só pode recuar isto;
## a meia boca; `seats`: [papel, x, z, altura do quadril sentado]. `draft`, o calado parado e planando; `turn`: giro parado,
## `gun`: pino, quanto gira para cada lado, a que distância fica o atirador e quanto ele acompanha o giro com os pés;
## a mais andando e o que perde por m/s; `lift`, o quanto a proa empina e depois assenta; `wake`, ver Wake.
const HULLS := {
	"patrulha": {"name": "lancha de patrulha", "engine": "lancha", "top": 17.5, "accel": 3.6, "coast": 0.55, "turn": [0.24, 0.62, 0.024], "quick": 2.7, "slide": 0.20,
		"draft": [0.52, 0.34], "plane": [5.2, 11.5], "lift": [0.080, 0.045], "bank": 0.030, "beam": 1.40, "long": 8.3, "floor": 0.12, "rail": 1.02, "hull": 1300.0, "noise": 46.0, "motors": 2,
		"seats": [["piloto", 0.0, 0.64, 0.0], ["arma", 0.0, -1.94, 0.0], ["tiro", 0.44, 2.72, 0.60], ["tiro", -0.44, 2.72, 0.60]], "bench": 0.78,
		"wheel": [Vector3(0, 1.04, 0.20), Vector3(0, 0.50356, 0.86396), 0.19], "gun": [Vector3(0, 1.34, -2.80), 1.35, 0.86, 0.48], "low": false,
		"tight": 0.95, "lamp": Vector3(0, 2.62, -0.7), "wake": [5.0, 17.0, 3.2, 4.4, 2.6], "far": 9.5},
	"inimiga": {"name": "lancha capturada", "engine": "lancha", "top": 19.5, "accel": 4.4, "coast": 0.52, "turn": [0.24, 0.68, 0.026], "quick": 3.0, "slide": 0.24,
		"draft": [0.46, 0.30], "plane": [5.0, 11.0], "lift": [0.095, 0.055], "bank": 0.034, "beam": 1.20, "long": 7.7, "floor": 0.06, "rail": 0.84, "hull": 1100.0, "noise": 46.0, "motors": 2,
		"seats": [["piloto", 0.46, 0.30, 0.56], ["arma", 0.16, 1.68, 0.0], ["tiro", -0.46, 0.30, 0.56], ["tiro", 0.42, 2.72, 0.61]], "bench": 0.0,
		"wheel": [Vector3(0.46, 0.76, -0.24), Vector3(0, 0.4202, 0.90743), 0.17], "gun": [Vector3(0.16, 1.49, 0.82), 3.2, 0.86, 1.0], "low": false,
		"lamp": Vector3(0, 1.55, 0.5), "wake": [5.0, 18.0, 3.4, 4.8, 2.4], "far": 8.8},
	"voadeira": {"name": "voadeira", "engine": "popa", "top": 13.4, "accel": 3.1, "coast": 0.62, "turn": [0.30, 0.64, 0.034], "quick": 3.4, "slide": 0.30,
		"draft": [0.32, 0.20], "plane": [4.2, 10.4], "lift": [0.082, 0.040], "bank": 0.034, "beam": 0.70, "long": 6.5, "floor": 0.02, "rail": 0.50, "hull": 800.0, "noise": 36.0, "motors": 1,
		"seats": [["piloto", -0.24, 2.63, 0.485], ["tiro", 0.0, -1.45, 0.51], ["tiro", 0.10, 0.02, 0.49], ["tiro", -0.10, 1.35, 0.49]], "bench": -0.52,
		"tiller": Vector3(0.34, 0.80, 2.94), "low": true,
		"lamp": Vector3(0, 0.95, -3.0), "wake": [4.5, 13.0, 2.2, 3.0, 1.7], "far": 7.2},
}
const MG := {"name": "Metralhadora do barco", "model": "metralhadora", "auto": true, "damage": 30.0, "rate": 0.095, "mag": 100, "reserve": 999, "spread": 0.9, "range": 150.0, "noise": 60.0, "reload": 1.0, "suppress": 0.5, "sound": "metralhadora", "kick": 0.18}
const HOP := 1.9 ## segundos para entrar ou sair
const DOCK := 9.0 ## a que distância do porto o barco solto encosta sozinho

enum Duty { IDLE, PATROL, CHASE, BLOCK } ## o que um barco inimigo faz

var hull := 1000.0
var hull_max := 1000.0
var heat := 0.0 ## da metralhadora: em 1 ela para até esfriar
var jammed := false
var gun_yaw := 0.0
var gun_pitch := 0.0
var plane := 0.0 ## 0 no peso, 1 planando
var spin := 0.0 ## giro, em rad/s para a direita
var drift := 0.0 ## escorrega para a direita, em m/s
var duty := Duty.IDLE
var beat := Vector2.ZERO ## patrulha: entre que pontos do curso vai e volta
var moored := true ## encostado e desligado: não sai do lugar
var _waiting := 0.0 ## há quanto tempo tenta encostar
var _rope := [] ## amarrado: [lugar, rumo] para onde a corda o traz
var sunk := false
var wake: Wake
var _throttle := 0.0
var _helm_turn := 0.0
var _gun: Node3D
var _motors: Array[Node3D] = []
var _screws: Array[Node3D] = []
var _shield: StaticBody3D ## o casco que segura bala
var _gates := {} ## lugar -> ponto do lado de fora por onde se entra ou sai, no espaço do barco
var _loose := {} ## lugar -> em pé ou ajoelhado, livre para virar
var _calm := {} ## lugar -> há quanto tempo não atira
var _face := {} ## lugar -> para onde está virado, em relação ao barco
var _aim_at := Vector3.INF ## para onde a metralhadora deve virar
var _aim_age := 9.0
var _shot_wait := 0.0
var moved := Transform3D.IDENTITY ## quanto o convés andou neste quadro
var _was_at := Transform3D.IDENTITY
var _tilt := Vector2.ZERO ## arfagem e jogo do casco
var _tilt_v := Vector2.ZERO
var _lift := 0.0
var _lift_v := 0.0
var _aground := 0.0
var _hit_wait := 0.0
var _slap := 0.0
var _flank := 1.0
var _back := 0.0 ## manobra de ré: quanto falta
var _wander := randf() * 9.0
var _stay := 0.0 ## inimigo: há quanto tempo a equipe está em terra
var _hurt_smoke := 0.0
var _flash: MeshInstance3D
var _helmless := 0.0
var _turned := 0 ## patrulha: para que ponta vai
var _burst := 0
var _told_edge := 0.0
static var _coats := {}
static var _taught := {}


func setup(k: String, at: Vector3, yaw: float) -> void:
	kind = k
	spec = HULLS[k]
	seats.resize(spec.seats.size())
	car = true # entra-se nele pela borda, como no jipe
	hull = spec.hull
	hull_max = hull
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = Game.L_WORLD | Game.L_BARRIER
	var r: float = spec.beam * 0.86
	for z: float in [-0.36, 0.0, 0.34]: # acima da água: na margem, quem segura é o fundo
		var s := SphereShape3D.new()
		s.radius = r * (0.72 if z < -0.3 else 1.0)
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = Vector3(0, r + 0.22, z * float(spec.long))
		add_child(c)
	frame = Node3D.new()
	add_child(frame)
	var body := look(k)
	frame.add_child(body)
	_helm = body.get_node_or_null("volante")
	_gun = body.get_node_or_null("metralha")
	for i in int(spec.motors):
		var m: Node3D = body.get_node("motor_%d" % (i + 1))
		_motors.append(m)
		_screws.append(m.get_node("helice_%d" % (i + 1)))
	_shield = StaticBody3D.new()
	_shield.collision_layer = Game.L_PROP
	_shield.collision_mask = 0
	_shield.set_meta("barco", self)
	var side := BoxShape3D.new()
	side.size = Vector3(0.10, float(spec.rail) + 0.35, float(spec.long) * 0.78)
	var ends := BoxShape3D.new()
	ends.size = Vector3(float(spec.beam) * 1.5, float(spec.rail) + 0.35, 0.12)
	for p: Array in [[side, Vector3(-spec.beam * 0.94, 0, 0.45)], [side, Vector3(spec.beam * 0.94, 0, 0.45)], [ends, Vector3(0, 0, spec.long * 0.48)], [ends, Vector3(0, 0, -spec.long * 0.40)]]:
		var c := CollisionShape3D.new()
		c.shape = p[0]
		c.position = p[1] + Vector3.UP * (float(spec.rail) * 0.5 - 0.15)
		_shield.add_child(c)
	frame.add_child(_shield)
	for id: String in [spec.engine + "_lenta", spec.engine + "_acelera", "casco"]:
		var p := AudioStreamPlayer3D.new()
		p.stream = load("res://sons/%s_1.ogg" % id)
		p.stream.loop = true
		p.unit_size = 12.0
		p.max_distance = 260.0
		p.volume_db = -80.0
		add_child(p)
		_loops.append(p)
	wake = Wake.new()
	wake.boat = self
	add_child(wake)
	_yaw = yaw
	position = Vector3(at.x, Relief.WATER, at.z)
	rotation = Vector3(0, _yaw, 0)
	_lift = Rio.wave(at.x, at.z, 0.0)


## O modelo com o material dele; serve também aos barcos que só enfeitam.
static func look(k: String) -> Node3D:
	var body: Node3D = (load("res://models/rio/%s.glb" % k) as PackedScene).instantiate()
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var part := k + ("" if String(m.mesh.surface_get_material(i).resource_name).ends_with("pecas") or k != "voadeira" else "_2")
			m.set_surface_override_material(i, _skin(part))
		m.visibility_range_end = 320.0
	return body


static func _skin(part: String) -> StandardMaterial3D:
	if not _coats.has(part):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://models/rio/%s_cor.webp" % part)
		m.albedo_color = Color(1.12, 1.12, 1.12)
		m.normal_enabled = true
		m.normal_texture = load("res://models/rio/%s_n.webp" % part)
		m.roughness_texture = load("res://models/rio/%s_orm.webp" % part)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = m.roughness_texture
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic = 0.6 # sem reflexo de verdade, metal inteiro ficaria preto
		m.metallic_specular = 0.4
		m.ao_enabled = true
		m.ao_texture = m.roughness_texture
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.6
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_coats[part] = m
	return _coats[part]


# --- lugares ------------------------------------------------------------------------

func role(i: int) -> String:
	return spec.seats[i][0]


func has_gun() -> bool:
	return _gun != null


func crew() -> Array:
	return seats.filter(func(s: Soldier) -> bool: return s != null and s.mount == self)


## Quem comanda de fato: caído, ninguém.
func driver() -> Soldier:
	var d := seats[0]
	return d if d and d.mount == self and not d.downed and not d.dead else null


func suits(i: int, who: Soldier) -> bool:
	if role(i) == "arma":
		return who is Operative and ((who as Operative).id == "pesado" or not Game.squad.any(func(o: Operative) -> bool: return o.id == "pesado" and o.mount == null and o.active()))
	return i == 3 if who is Hostage else i == 2


func meet(i: int, who: Soldier) -> Vector3:
	return step_spot(i, who)


## Em pé ou ajoelhado no convés, solto para virar para qualquer lado?
func loose(i: int) -> bool:
	return _loose.get(i, false)


func low(_i: int) -> bool:
	return spec.low


func _deck_at(i: int) -> Vector3:
	return Vector3(spec.seats[i][1], spec.floor, spec.seats[i][2])


## Quanto quem está na metralhadora deu a volta no pino; entrando ou saindo, ela está de frente.
func _round(i: int) -> float:
	return gun_yaw * float(spec.gun[3]) if seats[i] and seats[i].mount == self and seats[i]._hop <= 0.0 and not seats[i]._off else 0.0


func seat_xf(i: int) -> Transform3D:
	var at := _deck_at(i)
	match role(i):
		"arma": # dá a volta no pino, atrás dela
			var pin: Vector3 = spec.gun[0]
			var turn_ := Basis(Vector3.UP, _round(i))
			var near: float = float(spec.gun[2]) - 0.27 * pow(sin(_round(i)), 2.0) # de lado, chega mais perto para não pisar fora
			return frame.global_transform * Transform3D(turn_, Vector3(pin.x, spec.floor, pin.z) + turn_.z * near)
		"tiro":
			if loose(i): # de prumo, por mais que o barco jogue
				var spot := frame.global_transform * at
				return Transform3D(Basis(Vector3.UP, _yaw + float(_face.get(i, 0.0))), spot)
			at.z += float(spec.bench)
	return frame.global_transform * Transform3D(Basis.IDENTITY, at)


func pose(i: int) -> Dictionary:
	var who := seats[i]
	var tall := who.rig.hip_height() if who else 0.95
	var a := who.rig.ankle_h if who else 0.11
	if who and who.downed: # caído no convés, encostado na borda
		return {"hip": Vector3(0, 0.17, 0), "feet": [Vector3(-0.17, a, -0.74), Vector3(0.21, a, -0.60)], "bend": 0.50, "style": "banco", "look": Vector2(0.25, -0.5)}
	var hip := Vector3(0, float(spec.seats[i][3]), 0)
	match role(i):
		"piloto":
			if spec.has("tiller"): # sentado na popa, a mão direita na alavanca do motor
				var tip := _tiller()
				return {"hip": hip, "feet": [Vector3(-0.17, a, -0.44), Vector3(0.13, a, -0.50)], "bend": 0.17, "style": "leme", "hands": [Vector3.ZERO, tip - _deck_at(i)]}
			var hub: Vector3 = spec.wheel[0] - _deck_at(i)
			var axis: Vector3 = spec.wheel[1]
			var up := (Vector3.UP - axis * axis.y).normalized()
			var hands := []
			for s: float in [-1.0, 1.0]:
				var g := s * 1.05 + _helm_turn * 1.2
				hands.append(hub + (up * cos(g) + Vector3.RIGHT * sin(g)) * float(spec.wheel[2]))
			if float(spec.seats[i][3]) == 0.0: # em pé, joelhos moles
				var give := 0.05 + 0.03 * plane
				return {"hip": Vector3(-0.03 * _helm_turn, tall - give, 0), "feet": [Vector3(-0.17, a, -0.07), Vector3(0.17, a, 0.07)], "bend": 0.08 + 0.05 * plane, "style": "guiao", "chest": true, "standing": true, "hands": hands}
			return {"hip": hip, "feet": [Vector3(-0.14, a, -0.52), Vector3(0.14, a, -0.50)], "bend": 0.05 + 0.04 * plane, "style": "guiao", "chest": true, "hands": hands}
		"arma":
			var pin: Vector3 = spec.gun[0]
			var round_ := _round(i)
			var from := Vector3(0, pin.y - float(spec.floor), -(float(spec.gun[2]) - 0.27 * pow(sin(round_), 2.0)))
			var tip := Basis(Vector3.UP, gun_yaw - round_) * Basis(Vector3.RIGHT, gun_pitch)
			return {"hip": Vector3(0, tall - 0.07, 0.02), "feet": [Vector3(-0.20, a, -0.10), Vector3(0.20, a, 0.10)], "bend": 0.16 - gun_pitch * 0.35, "style": "guiao", "chest": true, "standing": true,
				"hands": [from + tip * Vector3(-0.08, 0.03, 0.50), from + tip * Vector3(0.08, 0.03, 0.50)]}
	return {"hip": hip, "feet": [Vector3(-0.16, a, -0.44), Vector3(0.16, a, -0.47)], "bend": 0.12, "style": "banco"}


## Ponta da alavanca, que gira com o motor.
func _tiller() -> Vector3:
	var pin: Vector3 = _motors[0].position
	return pin + _motors[0].basis * ((spec.tiller as Vector3) - pin)


func free_seat() -> int:
	return seats.find(null, 1)


func offer(who: Soldier) -> Dictionary:
	if seats[0] == null and not hostile() and not sunk:
		return {"label": "Embarcar na %s" % spec.name, "time": 0.15, "action": mount.bind(who, 0)}
	return {}


func mount(who: Soldier, i: int, quick := false) -> void:
	seats[i] = who
	_loose.erase(i)
	_face.erase(i)
	if quick:
		who.board(self, i, true)
	else:
		who.approach(self, i)
	if i == 0 and who is not Enemy:
		if _on == 0.0 and not quick:
			start_engine()
		if who == Game.player and Game.phase != Game.Phase.BASE:
			teach("piloto")


func start_engine() -> void:
	if _on == 0.0:
		_on = 0.01
		Sfx.play_at(spec.engine + "_liga", global_position + Vector3.UP * 0.5)


## Uma dica por papel, na primeira vez que o jogador o assume.
static func teach(what: String) -> void:
	if _taught.has(what):
		return
	_taught[what] = true
	match what:
		"piloto": Game.say("W acelera, S freia e dá ré, A e D viram. 1, 2 e 3 trocam de lugar: quem não pilota atira.", 7.0)
		"arma": Game.say("Metralhadora do barco: rajadas curtas, senão ela esquenta e para.", 5.0)
		"tiro": Game.say("Atire com a sua arma. O companheiro segue o rio sozinho.", 5.0)


## Descer ou cair. Só se desce onde dá pé: no trapiche, na margem ou no raso.
func leave(who: Soldier, tossed := false) -> void:
	var i := seats.find(who)
	if i < 0 or who._off and not tossed:
		return
	if who.mount != self: # ainda vinha chegando
		who._pending = null
		seats[i] = null
		return
	if tossed:
		if who is Enemy: # cai na água, com a velocidade do barco
			var out := global_basis.x * (1.0 if spec.seats[i][1] > 0.0 or randf() < 0.5 and spec.seats[i][1] == 0.0 else -1.0)
			var spot := who.global_position + out * 0.5
			who.rig.afloat = false
			who.alight(spot, who.rotation.y, velocity * 0.7 + out * 2.2 + Vector3.UP * 1.0)
			vacate(who)
			if Relief.at(spot.x, spot.z) < Relief.WATER - 0.4:
				Fx.splash(Vector3(spot.x + out.x, Relief.WATER, spot.z + out.z), 1.6)
				Sfx.play_at("mergulho", spot)
		return
	if not _find_gate(i):
		if who == Game.player:
			Game.say("Aqui não dá pé. Encoste no trapiche ou na margem.", 3.0)
		return
	if i == 0:
		gas = 0.0
		if _on > 0.0:
			Sfx.play_at(spec.engine + "_desliga", global_position + Vector3.UP * 0.5)
		_on = 0.0
	var was := seat_xf(i).orthonormalized()
	_loose.erase(i)
	who.rig.afloat = false
	who.aiming = false
	who.crouching = false
	who.step_off(door_side(i))
	who.rig.sit(step(i, 1.0, door_side(i), who.rig), seat_xf(i).orthonormalized().affine_inverse() * was, 0.35)


func vacate(who: Soldier) -> void:
	var i := seats.find(who)
	if i < 0:
		return
	who.rig.afloat = false
	seats[i] = null
	_loose.erase(i)
	if i == 0 and seats.all(func(s: Soldier) -> bool: return s == null):
		gas = 0.0
		_on = 0.0


func forget(who: Soldier) -> void:
	var i := seats.find(who)
	if i >= 0:
		seats[i] = null
		_loose.erase(i)


## Troca de lugar duas pessoas a bordo.
func swap(k := 1) -> void:
	var a := seats[0]
	seats[0] = seats[k]
	seats[k] = a
	for i in [0, k]:
		_loose.erase(i)
		if seats[i]:
			seats[i].rig.afloat = false
			seats[i].board(self, i, true)


## Lugar do lado de fora por onde quem senta em `i` entra ou sai, no espaço do barco.
func _find_gate(i: int) -> bool:
	var best := INF
	var seat := _deck_at(i)
	var xf := Transform3D(Basis(Vector3.UP, _yaw), global_position)
	for s: float in [-1.0, 1.0]:
		for k in 15:
			var z := -float(spec.long) * 0.46 + k * float(spec.long) * 0.86 / 14.0
			var narrow := 1.0 if z > -float(spec.long) * 0.2 else lerpf(1.0, 0.35, (-z / float(spec.long) - 0.2) / 0.26) # a proa afina
			var p := Vector3(s * (float(spec.beam) * narrow + 0.52), 0, z)
			var at := xf * p
			var d := absf(z - seat.z) + 0.4 * absf(p.x - seat.x) + maxf(0.0, Rio.depth(at) if Rio.deck(at) == -INF else 0.0) * 2.0
			if d < best and Rio.stand(at) and _free(at) and not crew().any(func(o: Soldier) -> bool: return o._off and o.seat != i and _gates.has(o.seat) and ((_gates[o.seat] as Vector3) - p).length() < 0.8):
				best = d
				_gates[i] = p
	return best < INF


func can_land(i: int) -> bool:
	return _find_gate(i)


func stand(i: int, side: int) -> Vector3:
	var g: Vector3 = _gates.get(i, Vector3(side * (float(spec.beam) + 0.52), 0, _deck_at(i).z))
	return (seat_xf(i).orthonormalized().affine_inverse() * (Transform3D(Basis(Vector3.UP, _yaw), global_position) * g)) * Vector3(1, 0, 1)


func door_side(i: int) -> int:
	return 1 if (_gates.get(i, Vector3.RIGHT) as Vector3).x > 0.0 else -1


func step_spot(i: int, _who: Soldier) -> Vector3:
	_find_gate(i)
	return Transform3D(Basis(Vector3.UP, _yaw), global_position) * (_gates.get(i, Vector3(spec.beam + 0.52, 0, 0)) as Vector3)


## Entrar: do trapiche (ou do raso), o pé de dentro passa por cima da borda e pisa no convés; o corpo vem atrás e vai ao
## lugar. Sair é o caminho de volta.
func step(i: int, u: float, side: int, rig: Rig) -> Dictionary:
	var end := pose(i)
	if role(i) == "tiro" and not end.has("hands"):
		end.hands = [Vector3(-0.15, 0.6, -0.3), Vector3(0.15, 0.6, -0.3)]
	var s := float(side)
	var into := 1 if side < 0 else 0
	var seat := _deck_at(i)
	if role(i) == "arma":
		var pin: Vector3 = spec.gun[0]
		seat = Vector3(pin.x, spec.floor, pin.z + float(spec.gun[2]))
	elif role(i) == "tiro":
		seat.z += float(spec.bench)
	var g: Vector3 = _gates.get(i, Vector3(s * (float(spec.beam) + 0.52), 0, seat.z))
	var out := global_transform * g
	var y0 := Vehicle.height(out) - (global_position.y + float(spec.floor)) # o chão de fora, a partir do convés
	var p := Vector3(g.x - seat.x, y0, g.z - seat.z)
	var rail := float(spec.rail) - float(spec.floor)
	var edge := s * float(spec.beam) - seat.x # x da borda
	var tall := rig.hip_height()
	var a := rig.ankle_h
	var over := maxf(rail, y0) + a + 0.10
	var in_x := edge - s * 0.42
	var z := lerpf(p.z, 0.0, 0.35)
	var hip: Vector3 = end.hip
	var keys := [
		[0.00, Vector3(p.x, y0 + tall - 0.02, p.z), Vector3(p.x + s * 0.10, y0 + a, p.z + 0.04), Vector3(p.x - s * 0.11, y0 + a, p.z - 0.03), 0.06],
		[0.16, Vector3(p.x, y0 + tall - 0.06, p.z), Vector3(p.x + s * 0.10, y0 + a, p.z + 0.04), Vector3(p.x - s * 0.20, y0 + a + 0.16, p.z - 0.05), 0.20],
		[0.32, Vector3(lerpf(p.x, edge, 0.5), y0 + tall - 0.09, p.z), Vector3(p.x + s * 0.10, y0 + a, p.z + 0.04), Vector3(edge, over, p.z - 0.05), 0.32],
		[0.46, Vector3(edge, lerpf(y0, 0.0, 0.5) + tall - 0.14, p.z), Vector3(p.x, y0 + a + 0.02, p.z + 0.04), Vector3(in_x, a, p.z - 0.05), 0.40],
		[0.62, Vector3(in_x, tall - 0.10, lerpf(p.z, z, 0.5)), Vector3(edge, over, lerpf(p.z, z, 0.5)), Vector3(in_x, a, p.z - 0.05), 0.34],
		[0.76, Vector3(in_x * 0.7, tall - 0.06, z), Vector3(in_x + s * 0.12, a, z + 0.05), Vector3(in_x * 0.75, a + 0.04, z - 0.06), 0.18],
		[0.88, Vector3(in_x * 0.25, lerpf(tall - 0.05, hip.y, 0.35), z * 0.35), Vector3(lerpf(in_x, end.feet[1 - into].x, 0.6), a + 0.06, lerpf(z, end.feet[1 - into].z, 0.6)), end.feet[into], 0.16],
		[1.00, hip, end.feet[1 - into], end.feet[into], float(end.bend)]]
	var k := 0
	while k < keys.size() - 2 and u > keys[k + 1][0]:
		k += 1
	var b: Array = keys[k]
	var c: Array = keys[k + 1]
	var w := smoothstep(0.0, 1.0, clampf((u - b[0]) / (c[0] - b[0]), 0.0, 1.0))
	var feet := [Vector3.ZERO, Vector3.ZERO]
	feet[1 - into] = (b[2] as Vector3).lerp(c[2], w)
	feet[into] = (b[3] as Vector3).lerp(c[3], w)
	return {"hip": (b[1] as Vector3).lerp(c[1], w), "feet": feet, "toes": [0.0, 0.0], "turns": [0.0, 0.0], "bend": lerpf(b[4], c[4], w), "style": "porta", "hand": -1, "hands": [Vector3.ZERO, Vector3.ZERO], "grip": 0.0}


# --- comando ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if sunk:
		_sink(delta)
		return
	var d := driver()
	var push := 0.0
	var steer := 0.0
	_aim_age += delta
	_shot_wait = maxf(0.0, _shot_wait - delta)
	heat = maxf(0.0, heat - delta * (0.34 if not jammed else 0.45))
	if jammed and heat < 0.30:
		jammed = false
	if d and d._hop <= 0.0 and not d._off and Game.phase != Game.Phase.ENDED and not Game.flying:
		if d == Game.player:
			push = Input.get_action_strength("forward") - Input.get_action_strength("back")
			steer = Input.get_action_strength("right") - Input.get_action_strength("left")
		elif d is Enemy:
			var order := _raid(delta)
			push = order.x
			steer = order.y
		else:
			var order := _sail()
			push = order.x
			steer = order.y
		if push != 0.0:
			moored = false
			start_engine()
	elif d == null:
		_find_helmsman(delta)
	gas = push
	_was_at = frame.global_transform
	_drive_hull(push, steer, delta)
	moved = frame.global_transform * _was_at.affine_inverse()
	_stances(delta)
	_swing_gun(delta)
	_engine(delta)
	_smoke_hull(delta)
	if d and d is not Enemy:
		if trail.is_empty() or Game.flat_dist(trail[-1], global_position) > CRUMB:
			trail.append(global_position)
			if trail.size() > 160:
				trail.pop_front()
				gone += 1


## Piloto caído: em um instante, outro assume o leme.
func _find_helmsman(delta: float) -> void:
	_helmless += delta
	if _helmless < 1.6:
		return
	_helmless = 0.0
	for i in range(seats.size() - 1, 0, -1):
		var s := seats[i]
		if s and s.mount == self and s.active() and not s._off and s._hop <= 0.0 and s is not Hostage and (seats[0] == null or seats[0].downed or seats[0].dead):
			swap(i)
			if s is Operative:
				Game.say("%s assumiu o leme." % (s as Operative).info.name, 3.0)
			return


func _drive_hull(push: float, steer: float, delta: float) -> void:
	var fwd := forward()
	var right := fwd.cross(Vector3.UP)
	var here := global_position
	var bow := here + fwd * float(spec.long) * 0.37
	var deep := Rio.depth(here)
	var draft := lerpf(spec.draft[0], spec.draft[1], plane)
	var bite := smoothstep(0.18, 0.9, deep) # hélice no lodo empurra menos
	_aground = 1.0 - smoothstep(draft * 0.55, draft * 1.25, minf(deep, Rio.depth(bow)))
	_helm_turn = lerpf(_helm_turn, clampf(steer, -1.0, 1.0), 1.0 - exp(-delta * 6.0))
	turn = _helm_turn
	_throttle = lerpf(_throttle, clampf(push, -1.0, 1.0), 1.0 - exp(-delta * (2.5 if push != 0.0 else 3.6)))
	var top: float = float(spec.top) * (0.45 if hull <= 0.0 else 1.0) * (1.42 if duty == Duty.CHASE else 1.0) # leves e envenenadas: alcançam sempre
	var goal := top * signf(_throttle) * pow(absf(_throttle), 0.92) * (0.42 if _throttle < 0.0 else 1.0) * lerpf(0.3, 1.0, bite) * (1.0 - 0.94 * _aground)
	var hold: float = spec.coast if absf(goal) < absf(speed) else 1.02
	if push * speed < -0.05: # motor contra o movimento: para depressa
		hold = 1.5
	speed += clampf((goal - speed) * hold - 0.16 * speed * spin * spin - _aground * speed * 3.2, -7.5, float(spec.accel)) * delta
	var v := absf(speed)
	var help := minf(1.0, 0.12 * v + 1.1 * absf(_throttle))
	var rate := (float(spec.turn[0]) + float(spec.turn[1]) * smoothstep(0.0, 4.0, v) - float(spec.turn[2]) * v) * help * (1.0 - 0.7 * _aground)
	spin = lerpf(spin, _helm_turn * rate * (-1.0 if speed < -0.2 else 1.0), 1.0 - exp(-delta * float(spec.quick)))
	_yaw = wrapf(_yaw - spin * delta, -PI, PI)
	drift = lerpf(drift, -spin * speed * float(spec.slide), 1.0 - exp(-delta * 2.6)) # escorrega para fora da curva
	if moored and _rope:
		var pull := 1.0 - exp(-delta * 1.8)
		global_position = global_position.lerp(Vector3(_rope[0].x, global_position.y, _rope[0].z), pull)
		_yaw = lerp_angle(_yaw, _rope[1], pull)
		here = global_position
	elif not moored:
		_rope = []
	if moored:
		speed = 0.0
		spin = 0.0
		drift = 0.0
	fwd = forward()
	right = fwd.cross(Vector3.UP)
	var asked := fwd * speed + right * drift + _tug(delta)
	# a margem: não sobe em terra, desliza ao longo dela
	var next := here + asked * delta
	var floor_ := 0.16
	if Rio.depth(next) < floor_ and Rio.depth(next) < deep:
		var e := 1.5
		var g := Vector3(Rio.depth(next + Vector3(e, 0, 0)) - Rio.depth(next - Vector3(e, 0, 0)), 0, Rio.depth(next + Vector3(0, 0, e)) - Rio.depth(next - Vector3(0, 0, e)))
		g = g.normalized() if g.length() > 0.01 else -fwd
		asked -= g * minf(0.0, asked.dot(g))
		asked += g * 0.3
		speed *= exp(-3.5 * delta)
	velocity = asked
	if asked.length() > 0.01:
		move_and_slide()
	_part_boats(delta)
	var got := (global_position - here) * Vector3(1, 0, 1) / delta
	var lost := asked.length() - got.length()
	_hit_wait -= delta
	if lost > 1.8 and get_slide_collision_count() > 0:
		var head_on := absf(asked.normalized().dot(get_slide_collision(0).get_normal()))
		if _hit_wait <= 0.0 and lost > 2.5:
			_hit_wait = 0.8
			_bang(lost)
		speed = signf(speed) * minf(absf(speed), maxf(got.length() * 0.8, absf(speed) * (1.0 - 0.75 * head_on)))
	velocity = got
	if absf(global_position.x) > World.HALF_X - 9.0 or global_position.z > World.SOUTH - 9.0:
		_told_edge -= delta
		if driver() == Game.player and _told_edge <= 0.0:
			_told_edge = 6.0
			Game.say("O rio continua, mas a missão não é para lá. Voltem.", 3.0)
	_ride_water(delta)


## Barcos não se atravessam: três círculos em cada casco.
func _part_boats(delta: float) -> void:
	for o in Game.vehicles:
		var b := o as Boat
		if b == null or b == self or b.sunk or Game.flat_dist(b.global_position, global_position) > 11.0:
			continue
		for i: float in [-0.32, 0.0, 0.32]:
			for j: float in [-0.32, 0.0, 0.32]:
				var d := (global_position + forward() * i * float(spec.long)) - (b.global_position + b.forward() * j * float(b.spec.long))
				d.y = 0.0
				var room := (float(spec.beam) + float(b.spec.beam)) * 0.95
				if d.length() < room and d.length() > 0.01:
					var shove := d.normalized() * (room - d.length())
					if b.crew().is_empty() and not crew().is_empty(): # barco à deriva cede a passagem
						b.global_position -= shove
					else:
						global_position += shove * (0.0 if moored else 0.5)
					var hit := (velocity - b.velocity).dot(-d.normalized())
					if hit > 3.0 and _hit_wait <= 0.0:
						_hit_wait = 0.8
						b._hit_wait = 0.8
						_bang(hit * 0.7)
						b.struck(hit * 9.0, b.global_position)
						spin += signf(shove.dot(forward().cross(Vector3.UP))) * 0.3


func _bang(power: float) -> void:
	Sfx.play_at("batida_metal", global_position, linear_to_db(clampf(power / 7.0, 0.35, 1.3)))
	_tilt_v += Vector2(-0.5, randf_range(-0.7, 0.7)) * clampf(power / 6.0, 0.3, 1.4)
	struck(power * 7.0, global_position)
	if Game.player.mount == self:
		Game.camera.kick(minf(power * 0.35, 2.6))


## O casco na água: altura pela média de sete pontos da onda, a proa empina ao arrancar e assenta ao planar, e joga nas curvas.
func _ride_water(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 * (1.0 if not get_tree().paused else 0.0)
	var f := forward()
	var r := f.cross(Vector3.UP)
	var p := global_position + velocity * 0.12
	var a: float = float(spec.long) * 0.36
	var chop := 1.0 + 1.3 * plane # correndo, bate mais nas ondas
	var at := func(u: float, w: float) -> float: return Rio.wave(p.x + f.x * u + r.x * w, p.z + f.z * u + r.z * w, t) * chop
	var bow: float = at.call(a, 0.0)
	var stern: float = at.call(-a, 0.0)
	var left: float = at.call(0.0, -float(spec.beam))
	var rite: float = at.call(0.0, float(spec.beam))
	var mean: float = (bow + stern + left + rite + at.call(0.0, 0.0)) * 0.2
	var v := absf(speed)
	plane = smoothstep(spec.plane[0], spec.plane[1], v)
	var ground := 0.10 - Rio.depth(global_position) + float(spec.draft[1]) # no raso, descansa no fundo
	var want := maxf(mean + 0.06 * plane, minf(ground, 0.25))
	_lift_v += ((want - _lift) * 60.0 - _lift_v * 9.0) * delta
	_lift += _lift_v * delta
	var rise := float(spec.lift[0]) * smoothstep(1.2, float(spec.plane[0]) + 2.0, v) - float(spec.lift[1]) * plane
	var pitch_ := atan2(bow - stern, 2.0 * a) + rise * signf(speed) + 0.02 * _throttle
	var roll_ := atan2(left - rite, 2.0 * float(spec.beam)) * 0.7 - clampf(float(spec.bank) * spin * v, -0.30, 0.30)
	_tilt_v += ((Vector2(pitch_, roll_) - _tilt) * 46.0 - _tilt_v * 8.0) * delta
	_tilt += _tilt_v * delta
	global_position.y = Relief.WATER
	rotation = Vector3(0, _yaw, 0)
	frame.position.y = _lift
	frame.rotation = Vector3(_tilt.x, 0, _tilt.y)
	_sag = Vector3(_lift, _tilt.x, _tilt.y)
	_sag_v = Vector3(_lift_v, 0, 0)
	_slap -= delta
	if plane > 0.5 and _lift_v < -0.22 and _slap <= 0.0:
		_slap = 0.4
		Sfx.play_at("batida_agua", global_position + f * 2.0, -9.0)
	for m in _motors:
		m.rotation.y = -_helm_turn * 0.42 if spec.has("tiller") else -_helm_turn * 0.5
	for s in _screws:
		s.rotation.z += (_on * 6.0 + absf(_throttle) * 40.0) * delta
	if _helm:
		var axis: Vector3 = (spec.wheel[1] as Vector3).normalized()
		_helm.basis = Basis(axis, -_helm_turn * 1.2)


## Solto perto do porto, o barco se deixa levar até encostar: a corda e o cabeço fazem o resto.
func _tug(delta: float) -> Vector3:
	if absf(_throttle) > 0.12 or absf(speed) > 4.5 or hostile() or moored:
		_waiting = 0.0
		return Vector3.ZERO
	for id: String in Rio.ports:
		var b := Rio.berth(id, spec.beam, Vector2(forward().x, forward().z))
		var d: Vector3 = (b[0] - global_position) * Vector3(1, 0, 1)
		if d.length() < DOCK:
			_yaw = lerp_angle(_yaw, b[1], 1.0 - exp(-delta * 1.4))
			speed = lerpf(speed, 0.0, 1.0 - exp(-delta * 1.8))
			_waiting += delta
			if (d.length() < 1.1 or _waiting > 4.0) and absf(angle_difference(_yaw, b[1])) < 0.45 and absf(speed) < 1.2: # a corda no cabeço puxa o resto
				_waiting = 0.0
				moored = true
				_rope = b
			return d.limit_length(1.0) * minf(d.length() * 1.2, 1.9)
	return Vector3.ZERO


## Encostado num porto?
func docked() -> bool:
	return moored and Rio.ports.values().any(func(p: Dictionary) -> bool: return Vector2(global_position.x, global_position.z).distance_to(p.head) < 6.0)


# --- o companheiro no leme ----------------------------------------------------------

## Para que porto ir: no alarme de fuga, o da extração; antes disso, o do acampamento.
static func harbor() -> String:
	var mode: String = World.mission.get("barco", "")
	if mode == "":
		return ""
	return "sul" if Game.phase == Game.Phase.EXTRACT and mode != "ida" else "norte"


func _sail() -> Vector2:
	if Game.player.mount != self or Game.player._off: # o jogador desceu
		return Vector2.ZERO
	var to := harbor()
	if to == "" or crew().size() < _expected():
		return Vector2.ZERO
	var b := Rio.berth(to, spec.beam, Vector2(forward().x, forward().z))
	var gap := Game.flat_dist(b[0], global_position)
	if gap < DOCK * 0.8:
		return Vector2(-0.6 if speed > 3.5 else 0.0, 0.0)
	var here := Rio.near(Vector2(global_position.x, global_position.z))
	var end: float = Rio.ports[to].at
	var way := signf(end - here.y)
	var look_ahead := 9.0 + absf(speed) * 1.5
	var goal := Rio.way(here.y, way * look_ahead)
	if gap < look_ahead + 8.0:
		goal = Vector2(b[0].x, b[0].z)
	var hot := Game.vehicles.any(func(v: Vehicle) -> bool: return v is Boat and v != self and v.hostile() and (v as Boat).duty == Duty.CHASE and Game.flat_dist(v.global_position, global_position) < 45.0)
	var pace := clampf(0.30 + (gap - 14.0) * 0.045, 0.30, 0.80 if hot else 0.94) * float(spec.top) # na luta, um pouco menos: dá para mirar
	return _steer(goal, pace)


## Quantos ainda têm de subir: a equipe de pé e o refém solto.
func _expected() -> int:
	return Game.crew().filter(func(s: Soldier) -> bool: return s.active() and (s is Operative or (s as Hostage).free_) and Game.flat_dist(s.global_position, global_position) < 45.0 or s.mount == self).size()


## Leme e manete para ir a `goal` a `pace` metros por segundo.
func _steer(goal: Vector2, pace: float) -> Vector2:
	var to := goal - Vector2(global_position.x, global_position.z)
	var off := wrapf(atan2(-to.x, -to.y) - _yaw, -PI, PI)
	# para o outro lado e com a proa quase na margem: dá ré virando, como quem manobra em rio estreito
	var nose := Vector2(global_position.x, global_position.z) + Vector2(forward().x, forward().z) * float(spec.long) * 0.7
	_back = maxf(0.0, _back - get_physics_process_delta_time())
	if absf(off) > 0.9 and Rio.inside(nose) < 3.0:
		_back = 1.4
	if _back > 0.0:
		return Vector2(-0.85, signf(off))
	pace *= lerpf(1.0, 0.35, smoothstep(0.35, 1.3, absf(off)))
	var push := clampf((pace - speed) * 0.5 + pace / (float(spec.top) * (1.42 if duty == Duty.CHASE else 1.0)) * 0.9, -0.7, 1.0)
	if absf(off) > 0.7 and speed < 4.0: # sem motor não há leme
		push = maxf(push, 0.5)
	return Vector2(push, clampf(-off * 2.2 - spin * 0.6, -1.0, 1.0))


## Se há tronco, balsa ou pedra entre o barco e `goal`, segue antes a rota do canal, que já passa por fora.
func _dodge(goal: Vector2) -> Vector2:
	var here := Vector2(global_position.x, global_position.z)
	for t: Array in Rio.things:
		var q := Geometry2D.get_closest_point_to_segment(t[1], here, goal)
		var ahead := ((t[1] as Vector2) - here).dot((goal - here).normalized())
		if ahead > -1.0 and q.distance_to(t[1]) < 7.0 + float(spec.beam):
			var me := Rio.near(here)
			var up := Rio.heading(me.y)
			return Rio.way(me.y, signf((goal - here).dot(up)) * 13.0)
	return goal


# --- os barcos deles ----------------------------------------------------------------

## Alguém a bordo viu a equipe, ou levou tiro: a patrulha vira perseguição.
func halt() -> void:
	if duty == Duty.PATROL:
		duty = Duty.CHASE


func _raid(delta: float) -> Vector2:
	var prey := Game.player.mount as Boat
	var quarry := Game.player.global_position
	_wander += delta
	if duty == Duty.PATROL:
		for s in crew():
			if s is Enemy and (s as Enemy).state == Enemy.State.COMBAT:
				duty = Duty.CHASE
		var ear: Enemy = driver() as Enemy
		if ear and ear.state == Enemy.State.INVESTIGATE: # ouviu um motor: vai ver, pelo canal
			var me := Rio.near(Vector2(global_position.x, global_position.z))
			var it := Rio.near(Vector2(ear._goal.x, ear._goal.z))
			if it.x < 60.0 and absf(it.y - me.y) > 3.0:
				return _steer(Rio.way(me.y, signf(it.y - me.y) * 14.0), 9.0)
		var n := Rio.near(Vector2(global_position.x, global_position.z))
		if n.y >= beat.y - 1.0:
			_turned = -1
		elif n.y <= beat.x + 1.0:
			_turned = 1
		if _turned == 0:
			_turned = 1
		return _steer(Rio.way(n.y, _turned * 13.0), 4.5)
	var gap := Game.flat_dist(quarry, global_position)
	var here := Rio.near(Vector2(global_position.x, global_position.z))
	var there := Rio.near(Vector2(quarry.x, quarry.z))
	_stay = _stay + delta if prey == null else 0.0
	if prey == null and _stay > 2.0 and there.x < 60.0 and gap < 60.0: # em terra: encosta e desembarca atrás deles
		return _beach(quarry, gap)
	if prey == null and gap > 34.0 or gap > 46.0: # pelo canal, até chegar perto
		if there.x > 900.0:
			return Vector2.ZERO
		var way := signf(there.y - here.y)
		return _steer(Rio.way(here.y, way * (10.0 + absf(speed) * 1.4)), float(spec.top) * (1.45 if gap > 70.0 else 1.12))
	if prey == null:
		return _steer(Rio.way(here.y, 6.0 * sin(_wander * 0.4)), 3.0)
	# emparelha com a lancha deles, ora de um lado, ora do outro, sem encostar
	if int(_wander / 9.0) % 2 == 0:
		_flank = absf(_flank) * (1.0 if get_instance_id() % 2 else -1.0)
	else:
		_flank = absf(_flank) * (-1.0 if get_instance_id() % 2 else 1.0)
	var f := prey.forward()
	var r := f.cross(Vector3.UP)
	var reach := 11.0 + 3.0 * sin(_wander * 0.7)
	var goal3 := prey.global_position + r * _flank * reach + f * (6.0 * sin(_wander * 0.33) + 7.0) + prey.velocity * 0.7
	var goal := Vector2(goal3.x, goal3.z)
	if Rio.inside(goal) < 4.0: # daquele lado é mato: passa para o outro
		_flank = -_flank
		goal = Vector2(prey.global_position.x, prey.global_position.z) + Vector2(r.x, r.z) * _flank * reach + Vector2(f.x, f.z) * 4.0
	if Rio.inside(goal) < 3.0:
		goal = Rio.along(there.y, signf(prey.forward().dot(Vector3(Rio.heading(there.y).x, 0, Rio.heading(there.y).y))) * -9.0)
	var along := (goal3 - global_position).dot(f)
	var pace := clampf(absf(prey.speed) + along * 0.45, 3.5, float(spec.top) * 1.3)
	for o in Game.vehicles: # e sem subir em cima de outro barco dos seus
		if o is Boat and o != self and o != prey and Game.flat_dist(o.global_position, global_position) < 9.0:
			var push := global_position - o.global_position
			goal += Vector2(push.x, push.z).normalized() * 7.0
	return _steer(_dodge(goal), pace)


func _beach(quarry: Vector3, gap: float) -> Vector2:
	if gap > 26.0 or not _find_gate(0):
		var here := Vector2(global_position.x, global_position.z)
		var to := (Vector2(quarry.x, quarry.z) - here).normalized()
		return _steer(_dodge(here + to * 10.0), 5.0 if gap > 22.0 else 2.6)
	if absf(speed) > 0.8:
		return Vector2(-1.0 if speed > 1.0 else 0.0, 0.0)
	for i in range(seats.size() - 1, -1, -1):
		if seats[i] and seats[i].mount == self and not seats[i]._off and _find_gate(i):
			leave(seats[i])
	return Vector2.ZERO


## Entra na água em `at`, já correndo, atrás da equipe.
func launch(at: Vector3, yaw: float, what: Duty) -> void:
	_yaw = yaw
	global_position = Vector3(at.x, Relief.WATER, at.z)
	rotation.y = yaw
	speed = float(spec.top) * (0.8 if what == Duty.CHASE else 0.2)
	hull = hull_max
	heat = 0.0
	jammed = false
	moored = false
	sunk = false
	duty = what
	_on = 1.0
	_stay = 0.0
	_loose = {}
	_face = {}
	frame.position = Vector3.ZERO
	frame.rotation = Vector3.ZERO
	wake.clear()


# --- tiro a bordo -------------------------------------------------------------------

## Alguém quer atirar para `to` de onde está; quem é de `tiro` se levanta do banco e se vira para lá.
func want_aim(i: int, to: Vector3) -> void:
	_calm[i] = 0.0
	if role(i) == "arma":
		_aim_at = to
		_aim_age = 0.0
	elif role(i) == "tiro":
		if not loose(i) and seats[i]._hop <= 0.0 and not seats[i].downed:
			_loose[i] = true
			var was := frame.global_transform * Transform3D(Basis.IDENTITY, _deck_at(i) + Vector3(0, 0, float(spec.bench)))
			_face[i] = 0.0
			seats[i].cast_off(was)
		var d := to - seat_xf(i).origin
		_face[i] = lerp_angle(float(_face.get(i, 0.0)), wrapf(atan2(-d.x, -d.z) - _yaw, -PI, PI), 1.0 - exp(-get_physics_process_delta_time() * 9.0))


## Já está virado para lá?
func facing(i: int, to: Vector3) -> bool:
	if role(i) == "arma":
		var pin := _gun.global_position
		var d := (to - pin).normalized()
		return d.dot(-_gun.global_basis.z) > 0.992
	var d := to - seat_xf(i).origin
	return absf(angle_difference(_yaw + float(_face.get(i, 0.0)), atan2(-d.x, -d.z))) < 0.22


## Quem parou de atirar há um tempo volta a se sentar.
func _stances(delta: float) -> void:
	for i: int in _loose.keys():
		_calm[i] = float(_calm.get(i, 0.0)) + delta
		var s := seats[i]
		if s == null or s.mount != self:
			_loose.erase(i)
			continue
		if _calm[i] > 5.0 and s.reload_left <= 0.0 and not (s == Game.player and Game.alarm) or s.downed:
			var was := seat_xf(i)
			_loose.erase(i)
			s.sit_back(was)


func _swing_gun(delta: float) -> void:
	if _gun == null:
		return
	var yaw := 0.0
	var pitch_ := 0.0
	var on_it: bool = seats[1] != null and seats[1].mount == self and seats[1]._hop <= 0.0 and not seats[1]._off and not seats[1].downed
	if on_it and _aim_age < 3.0:
		var d := frame.global_transform.affine_inverse() * _aim_at - (spec.gun[0] as Vector3)
		yaw = clampf(atan2(-d.x, -d.z), -float(spec.gun[1]), float(spec.gun[1]))
		pitch_ = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.32, 0.42)
	elif on_it:
		yaw = 0.35 * sin(Time.get_ticks_msec() * 0.0004)
	var fast: float = 3.4 if on_it and seats[1] == Game.player else 1.9
	gun_yaw = move_toward(gun_yaw, yaw, fast * delta) if float(spec.gun[1]) < 3.0 else wrapf(gun_yaw + clampf(angle_difference(gun_yaw, yaw), -fast * delta, fast * delta), -PI, PI)
	gun_pitch = move_toward(gun_pitch, pitch_, 1.6 * delta)
	_gun.basis = Basis(Vector3.UP, gun_yaw) * Basis(Vector3.RIGHT, gun_pitch)
	if _flash and _flash.visible:
		_flash.visible = _shot_wait > float(MG.rate) * 0.55


## Quem mira pediu um rumo fora do alcance do pino?
func blind() -> bool:
	var d := frame.global_transform.affine_inverse() * _aim_at - (spec.gun[0] as Vector3)
	return float(spec.gun[1]) < 3.0 and absf(atan2(-d.x, -d.z)) > float(spec.gun[1]) + 0.12


func muzzle() -> Vector3:
	return _gun.global_transform * Vector3(0, 0.05, -1.10)


## Uma bala da metralhadora do barco, se ela já aponta para lá e não esquentou demais. Devolve se atirou.
func fire(who: Soldier, to: Vector3) -> bool:
	want_aim(1, to)
	if _shot_wait > 0.0 or jammed or who._hop > 0.0:
		return false
	var from := muzzle()
	var ahead := -_gun.global_basis.z
	if (to - from).normalized().dot(ahead) < 0.985:
		return false
	_shot_wait = MG.rate
	heat += 0.030
	if heat >= 1.0:
		heat = 1.0
		jammed = true
		Sfx.play_at("click", from, 4.0)
		if who == Game.player:
			Game.say("A metralhadora esquentou demais. Espere esfriar.", 2.5)
	var w := MG.duplicate()
	var spread := 0.9
	if who is Enemy:
		w.damage = 5.5 * float(Missions.level().damage)
		spread = 3.3
	var res := who.volley(from, from + ahead * 100.0 if who == Game.player else to, spread + 0.10 * absf(speed) * 0.4, w)
	Sfx.play_at("metralhadora", from, 0.0, 0.0, 0.0, 0.88)
	_blaze()
	who._shot_ago = 0.0
	who._on_shot(from, res[1])
	if who == Game.player:
		Game.camera.kick(MG.kick)
		if res[0]:
			Game.hit_flash = 1.0
			Sfx.play("hit", -8.0)
	return true


func _blaze() -> void:
	if _flash == null:
		_flash = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.62, 0.62)
		q.material = _glow_mat(Color(1.0, 0.76, 0.36))
		_flash.mesh = q
		_flash.position = Vector3(0, 0.05, -1.22)
		_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gun.add_child(_flash)
	_flash.visible = true
	_flash.rotation.z = randf() * TAU
	_flash.scale = Vector3.ONE * randf_range(0.7, 1.25)


func _glow_mat(c: Color) -> StandardMaterial3D:
	var n := _glow_at(Vector3.ZERO, c, 1.0)
	var m := n.material_override as StandardMaterial3D
	n.queue_free()
	return m


# --- dano ---------------------------------------------------------------------------

## Bala ou batida no casco.
func struck(damage: float, at: Vector3) -> void:
	if sunk or Game.flying:
		return
	hull -= damage * (1.0 if hostile() else 0.55)
	if hostile():
		halt()
		if hull <= 0.0:
			blow()
		return
	if hull <= 0.0 and hull + damage * 0.55 > 0.0:
		hull = 0.0
		if crew().any(func(s: Soldier) -> bool: return s is Operative):
			Game.say("Motor atingido! A %s perdeu força." % spec.name, 4.0)
		Fx.puff(at, Color(0.1, 0.1, 0.1, 0.5), 5.0, 2.0)
	hull = maxf(0.0, hull)


## O combustível explode: o barco vira fogo e afunda com quem estava nele.
func blow() -> void:
	if sunk:
		return
	sunk = true
	var at := global_position + Vector3.UP * 0.6
	for s in crew():
		if s is Enemy:
			s._jolt(200.0, at, true)
			s.hurt(9999.0, at)
	Game.explode(at, 6.5, 110.0)
	var fire: Node3D = Game.world._campfire(Vector3.ZERO)
	fire.reparent(frame, false)
	fire.position = Vector3(0, 0.5, 1.2)
	fire.scale = Vector3.ONE * 1.8
	_shield.collision_layer = 0
	_on = 0.0
	for p in _loops:
		p.stop()
	_rest = 0.0


func _sink(delta: float) -> void:
	_rest += delta
	speed = lerpf(speed, 0.0, 1.0 - exp(-delta * 0.9))
	global_position += forward() * speed * delta
	velocity = forward() * speed
	frame.position.y = -0.26 * maxf(0.0, _rest - 2.0)
	frame.rotation = Vector3(minf(0.55, 0.07 * _rest), 0, minf(0.35, 0.05 * _rest))
	if _rest > 13.0:
		Game.vehicles.erase(self)
		queue_free()


func _smoke_hull(delta: float) -> void:
	var worn := hull / hull_max
	_hurt_smoke -= delta
	if worn < 0.5 and _hurt_smoke <= 0.0 and Game.camera and Game.camera.eye().distance_to(global_position) < 130.0:
		_hurt_smoke = lerpf(0.10, 0.30, worn * 2.0)
		Fx.puff(frame.global_transform * Vector3(0, 1.2, float(spec.long) * 0.46), Game.world.dust(Color(0.12, 0.12, 0.12, 0.34)), 6.0 + 5.0 * (0.5 - worn), 1.4)


# --- som e luz ----------------------------------------------------------------------

func _engine(delta: float) -> void:
	var on := _on > 0.0
	_on = minf(1.0, _on + delta / 1.2) if on else 0.0
	var v := absf(speed)
	_rpm = lerpf(_rpm, clampf(0.10 + 0.62 * absf(_throttle) + 0.28 * v / float(spec.top), 0.0, 1.0) if on else 0.0, 1.0 - exp(-delta * 4.0))
	for i in 2:
		var p := _loops[i]
		var k := (1.0 - smoothstep(0.16, 0.50, _rpm)) if i == 0 else smoothstep(0.12, 0.46, _rpm)
		k *= smoothstep(0.45, 1.0, _on)
		if k > 0.01 and not p.playing and on:
			p.play(randf() * 2.0)
		elif k <= 0.01 and p.playing:
			p.stop()
		p.volume_db = linear_to_db(maxf(0.0001, k)) + (-6.0 if i == 0 else lerpf(-8.0, -3.0, absf(_throttle)))
		p.pitch_scale = 0.92 + 0.5 * _rpm if i == 0 else 0.72 + 0.42 * _rpm
	var wash := _loops[2]
	var flow := smoothstep(0.8, 11.0, v)
	if flow > 0.01 and not wash.playing:
		wash.play(randf() * 2.0)
	elif flow <= 0.01 and wash.playing:
		wash.stop()
	wash.volume_db = linear_to_db(maxf(0.0001, flow)) - 5.0
	wash.pitch_scale = 0.85 + 0.02 * v
	if on and driver() and driver() is not Enemy and Game.phase not in [Game.Phase.BASE, Game.Phase.ENDED]:
		_noise -= delta
		if _noise <= 0.0:
			_noise = 0.45
			Game.noise(global_position, lerpf(9.0, spec.noise, clampf(_rpm, 0.0, 1.0)))
	var dark: bool = World.CLIMAS[Game.world.clima].get("lamps", false)
	if dark and on and _lamp == null and (driver() == Game.player or duty != Duty.IDLE):
		_lamp = SpotLight3D.new()
		_lamp.position = spec.lamp
		_lamp.rotation.x = -0.09
		_lamp.spot_range = 46.0
		_lamp.spot_angle = 26.0
		_lamp.light_energy = 18.0
		_lamp.light_color = Color(1.0, 0.92, 0.76)
		frame.add_child(_lamp)
	if _lamp:
		_lamp.visible = on and dark and (driver() is not Enemy or Game.camera.eye().distance_to(global_position) < 110.0)


func _exit_tree() -> void:
	for i in seats.size():
		seats[i] = null
