class_name Vehicle
extends CharacterBody3D
## Moto, quadriciclo ou jipe. Quem o jogador controla sempre dirige; um companheiro vai na garupa (no
## jipe cabem todos), e outro pode vir atrás em um segundo veículo, seguindo o rastro do primeiro.
## A colisão segue o relevo; por cima dela a carroceria (`frame`) anda em molas, que é o que lhe dá peso:
## afunda, empina ao arrancar, mergulha ao frear e joga nas curvas, e cada roda acompanha o chão sozinha.

## Medidas no espaço do modelo: frente em -Z, chão em zero. `seats` são os quadris de quem dirige
## e da garupa; `feet`, os tornozelos; `grip`, a manopla direita. No jipe (`car`), `feet` é o pé direito a
## partir do meio do banco, `sill` a altura por cima de que se passa, `enter` o z por onde se entra em cada
## lugar, `hold` onde a mão se apoia ao entrar, `out` a que distância do meio se fica em pé.
const SPEC := {
	"moto": {"name": "moto", "engine": "moto", "top": 13.5, "accel": 7.0, "turn": 9.0, "base": 1.42, "wide": 0.34, "noise": 34.0,
		"seats": [Vector3(0, 1.02, 0.20), Vector3(0, 1.05, 0.56)], "feet": [Vector3(0.23, 0.44, 0.13), Vector3(0.22, 0.51, 0.46)], "grip": Vector3(0.39, 1.185, -0.21), "lamp": Vector3(0, 0.98, -0.58), "tail": [Vector3(0, 0.86, 0.94)], "pipe": Vector3(0.18, 0.62, 0.86)},
	"moto_velha": {"name": "moto", "engine": "moto", "top": 12.5, "accel": 6.2, "turn": 8.5, "base": 1.52, "wide": 0.32, "noise": 34.0,
		"seats": [Vector3(0, 0.88, 0.27), Vector3(0, 0.92, 0.62)], "feet": [Vector3(0.25, 0.42, 0.14), Vector3(0.23, 0.44, 0.48)], "grip": Vector3(0.38, 1.065, -0.27), "lamp": Vector3(0, 0.86, -0.62), "tail": [Vector3(0, 0.74, 0.92)], "pipe": Vector3(0.18, 0.36, 0.80)},
	"moto_carga": {"name": "moto de carga", "engine": "moto", "top": 11.5, "accel": 5.4, "turn": 7.5, "base": 1.37, "wide": 0.38, "noise": 34.0,
		"seats": [Vector3(0, 0.92, 0.28)], "feet": [Vector3(0.32, 0.40, 0.10)], "grip": Vector3(0.46, 1.02, -0.16), "lamp": Vector3(0, 0.88, -0.55), "tail": [Vector3(0, 0.62, 1.00)], "pipe": Vector3(0.18, 0.36, 0.86)},
	"quadri": {"name": "quadriciclo", "engine": "quadri", "top": 10.5, "accel": 5.6, "turn": 6.5, "base": 1.37, "wide": 0.50, "noise": 30.0,
		"seats": [Vector3(0, 0.95, 0.16), Vector3(0, 0.98, 0.56)], "feet": [Vector3(0.38, 0.45, -0.06), Vector3(0.40, 0.45, 0.20)], "grip": Vector3(0.38, 1.135, -0.25), "lamp": Vector3(0, 0.78, -1.02), "beams": [Vector3(-0.27, 0.74, -0.95), Vector3(0.27, 0.74, -0.95)], "tail": [Vector3(0, 0.78, 1.04)], "pipe": Vector3(0.22, 0.52, 0.98)},
	"quadri_areia": {"name": "quadriciclo", "engine": "quadri", "top": 10.5, "accel": 5.6, "turn": 6.5, "base": 1.37, "wide": 0.50, "noise": 30.0,
		"seats": [Vector3(0, 0.95, 0.16), Vector3(0, 0.98, 0.56)], "feet": [Vector3(0.38, 0.45, -0.06), Vector3(0.40, 0.45, 0.20)], "grip": Vector3(0.38, 1.135, -0.25), "lamp": Vector3(0, 0.78, -1.02), "beams": [Vector3(-0.27, 0.74, -0.95), Vector3(0.27, 0.74, -0.95)], "tail": [Vector3(0, 0.78, 1.04)], "pipe": Vector3(0.22, 0.52, 0.98)},
	"jipe_militar": {"name": "jipe", "car": true, "engine": "jipe", "top": 15.0, "accel": 5.4, "turn": 6.2, "tight": 2.4, "base": 2.185, "wide": 0.72, "noise": 40.0, "long": 3.55, "balls": [-1.0, 1.0],
		"seats": [Vector3(-0.42, 1.00, 0.20), Vector3(0.42, 1.00, 0.20), Vector3(-0.24, 1.09, 1.20), Vector3(0.36, 1.09, 1.20)],
		"feet": [Vector3(0.12, 0.73, -0.62), Vector3(0.12, 0.73, -0.62), Vector3(0.11, 0.86, -0.50), Vector3(0.11, 0.86, -0.50)],
		"enter": [0.02, 0.02, 0.50, 0.50], "sill": [0.72, 0.92], "hold": [Vector3(0.68, 1.45, -0.42), Vector3(0.65, 1.52, 0.72)], "out": 1.10,
		"grip": Vector3(-0.408, 1.323, -0.228), "lamp": Vector3(0, 0.95, -1.72), "beams": [Vector3(-0.42, 0.93, -1.60), Vector3(0.42, 0.93, -1.60)], "tail": [Vector3(-0.70, 0.71, 1.66), Vector3(0.70, 0.71, 1.66)], "pipe": Vector3(-0.45, 0.36, 1.70),
		"upright": Vector3(0.20, 1.50, 1.10), "deck": 0.73, "bar": Vector3(0, 1.86, 0.76), "rack": Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0.26, 0.966), Vector3(0, -0.966, 0.26)), Vector3(0.0, 0.92, 0.36))},
}
const HELM := Vector3(0, 0.589, 0.808) ## eixo do volante do jipe
const REACH := 2.6 ## de que distância se sobe
const STEP_SECS := 1.7 ## duração do gesto de subir
const CRUMB := 0.7 ## metros entre dois pontos do rastro

var kind := "moto"
var spec := {}
var seats: Array[Soldier] = []
var speed := 0.0
var turn := 0.0 ## quanto o guidão está virado, de -1 (esquerda) a 1
var trail: Array[Vector3] = [] ## por onde passou, para quem vem atrás
var gone := 0 ## pontos do rastro já esquecidos
var gas := 0.0
var frame: Node3D ## o que inclina nas curvas e balança
var bikes := false
var car := false
var _helm: Node3D ## volante
var _wheels: Array[Dictionary] = []
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _rest := 0.0 ## tombada no descanso lateral
var _rise := 0.0 ## velocidade vertical
var _floor := 0.0
var _sag := Vector3.ZERO ## molas: altura (m), arfagem e rolagem (rad) da carroceria sobre as rodas...
var _sag_v := Vector3.ZERO ## ...e a velocidade de cada uma
var _was_speed := 0.0
var _push := 0.0 ## aceleração para a frente, amaciada
var _swing := 0.0 ## aceleração para o lado, na curva
var _was_rise := 0.0
var _rough := 0.0 ## quanto o chão está sacudindo as rodas
var _thud := 0.0 ## tempo até a próxima batida de mola poder soar
var _spray := 0.0
var _track := 0.0 ## bitola; zero nas motos
var _rpm := 0.0
var _skid := 0.0 ## quanto escorrega para a direita, em m/s: na lama, a traseira sai nas curvas
var _slip := 0.0 ## quanto os pneus deslizam ou patinam: marca, torrões e som
var _patina := 0.0 ## a roda gira mais depressa do que o carro anda
var _brake := 0.0
var _dirt := 0.0 ## barro na lataria, de 0 a 1
var _dirt_shown := -1.0
var _fresh := 0.0 ## barro ainda molhado
var _skins: Array[MeshInstance3D] = []
var _clods: Array[CPUParticles3D] = [] ## torrões que as rodas de trás jogam
var _glows: Array[MeshInstance3D] = [] ## faróis e lanternas acesos
var _beams: Array[MeshInstance3D] = []
var _smoke := 0.0
var _loops: Array[AudioStreamPlayer3D] = []
var _on := 0.0 ## motor: 0 desligado, 1 ligado
var _noise := 0.0
var _path_gap := 0.0
var _check := 0.0
var _mud := 0.0
var _stuck := 0.0
var _done := -1 ## até que ponto do rastro do líder já veio: só anda para a frente, mesmo se ele fez voltas
var _anchor := Vector3.INF
var _rail := false ## neste quadro, o veículo foi levado pelo rastro
var _ghost := false ## preso: volta ao rastro sem colidir com nada
var _warned := false
var _spot: MeshInstance3D
var _lamp: SpotLight3D
var _route := PackedVector3Array() ## comboio inimigo: por onde vem, um ponto por metro
var _leg := 0
var _halt := false ## comboio inimigo: freia, e todos descem
var _ahead: Vehicle ## quem vai na frente
var _bend := 0.0 ## quanto vira no trilho, em radianos por segundo
static var _hinted := false


func setup(k: String, at: Vector3, yaw: float) -> void:
	kind = k
	spec = SPEC[k]
	seats.resize(spec.seats.size())
	bikes = k.begins_with("moto")
	car = spec.has("car")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = Game.L_VEHICLE
	collision_mask = Game.L_WORLD | Game.L_BARRIER
	for z: float in spec.get("balls", [-0.62, 0.62]):
		var s := SphereShape3D.new()
		s.radius = spec.wide
		var c := CollisionShape3D.new()
		c.shape = s
		c.position = Vector3(0, spec.wide + 0.22, z)
		add_child(c)
	frame = Node3D.new()
	add_child(frame)
	var body: Node3D = (load("res://models/%s.glb" % k) as PackedScene).instantiate()
	frame.add_child(body)
	for w: Node in body.get_children():
		if String(w.name).begins_with("roda"):
			var c: Vector3 = (w as Node3D).position
			_wheels.append({"node": w, "r": c.y, "front": String(w.name).begins_with("roda_f"), "at": Vector3(c.x, 0, c.z), "e": 0.0, "wet": false})
			_track = maxf(_track, absf(c.x) * 2.0)
	if bikes:
		_track = 0.0
	_helm = body.get_node_or_null("volante")
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 95.0
	if car:
		_backs = _seat_backs(body)
	_paint(body)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.7, 4.9) if car else Vector2(1.5 if bikes else 2.0, 3.0)
	plane.material = ShaderMaterial.new()
	plane.material.shader = load("res://shaders/contact.gdshader")
	_spot = MeshInstance3D.new()
	_spot.mesh = plane
	_spot.position.y = 0.05
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spot.visibility_range_end = 40.0
	add_child(_spot)
	for id: String in ["%s_lenta" % spec.engine, "%s_acelera" % spec.engine, "pneu"]:
		var p := AudioStreamPlayer3D.new()
		p.stream = load("res://sons/%s_1.ogg" % id)
		p.stream.loop = true
		p.unit_size = 9.0
		p.max_distance = 170.0
		p.volume_db = -80.0
		add_child(p)
		_loops.append(p)
	_yaw = yaw
	position = at
	_settle(true)


var _backs: Array[MeshInstance3D] = [] ## encostos dos bancos da frente: motorista e carona
static var _cut := {} ## as três partes da carroceria do jipe, cortada uma vez só


## O modelo é uma peça só: separa dele os encostos da frente, para poderem sumir.
func _seat_backs(body: Node3D) -> Array[MeshInstance3D]:
	var whole: MeshInstance3D = body.get_node("corpo") if body.get_node_or_null("corpo") is MeshInstance3D else body.get_node("corpo").find_children("*", "MeshInstance3D", true, false)[0]
	if not _cut.has(kind):
		var a := whole.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var to := Transform3D.IDENTITY # do modelo para o carro
		var n: Node3D = whole
		while n != body:
			to = n.transform * to
			n = n.get_parent()
		var parts := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		var box := AABB(Vector3(0.12, 0.93, 0.36), Vector3(0.56, 0.50, 0.325))
		for i in range(0, idx.size(), 3):
			var c := to * ((vs[idx[i]] + vs[idx[i + 1]] + vs[idx[i + 2]]) / 3.0)
			var part := 0
			if box.has_point(Vector3(absf(c.x), c.y, c.z)):
				part = 1 if c.x < 0.0 else 2
			parts[part].append_array([idx[i], idx[i + 1], idx[i + 2]])
		var made := []
		for p: PackedInt32Array in parts:
			var b := a.duplicate()
			b[Mesh.ARRAY_INDEX] = p
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
			m.surface_set_material(0, whole.get_active_material(0))
			made.append(m)
		_cut[kind] = made
	whole.mesh = _cut[kind][0]
	var out: Array[MeshInstance3D] = []
	for k in 2:
		var n := MeshInstance3D.new()
		n.name = "encosto_%d" % k
		n.mesh = _cut[kind][k + 1]
		n.visibility_range_end = 95.0
		whole.add_child(n)
		out.append(n)
	return out


# --- quem está em cima --------------------------------------------------------------

## Quem está ao guidão; quem ainda vem chegando a pé não conta.
func driver() -> Soldier:
	return seats[0] if seats[0] and seats[0].mount == self else null


## Há um inimigo em cima, ou descendo?
func hostile() -> bool:
	return seats.any(func(s: Soldier) -> bool: return s is Enemy)


## Aonde ir para subir no lugar `i`.
func meet(_i: int, _who: Soldier) -> Vector3:
	return global_position


## O lugar `i` serve para `who`? No jipe, a mochila grande só cabe atrás.
func suits(i: int, who: Soldier) -> bool:
	return not car or (i == 2) == (float(Rig.PACK.get(who.rig.kind, 0.0)) > 0.15)


## Só no barco (Boat): quem está solto no convés, e se ele se ajoelha.
func loose(_i: int) -> bool:
	return false


func low(_i: int) -> bool:
	return false


func free_seat() -> int:
	return seats.find(null, 1)


## Onde fica quem senta em `i`: a origem do personagem é o chão debaixo do banco.
func seat_xf(i: int) -> Transform3D:
	return frame.global_transform * Transform3D(Basis.IDENTITY, Vector3(spec.seats[i].x, 0, spec.seats[i].z))


## Mochila grande não cabe entre o encosto e a tampa: quem a leva atrás vai de pé, seguro na barra.
func stands(i: int) -> bool:
	return car and i > 1 and seats[i] != null and float(Rig.PACK.get(seats[i].rig.kind, 0.0)) > 0.15


## Postura de cada lugar, no espaço de quem senta. Ver Rig.sit.
func pose(i: int) -> Dictionary:
	var hip: Vector3 = spec.seats[i]
	var o := Vector3(hip.x, 0, hip.z)
	if stands(i):
		var at: Vector3 = spec.upright * Vector3(signf(hip.x), 1, 1) - o
		var bar: Vector3 = spec.bar - o
		return {"hip": at, "feet": [Vector3(at.x - 0.17, spec.deck, at.z - 0.10), Vector3(at.x + 0.17, spec.deck, at.z + 0.10)], "bend": 0.16, "style": "guiao", "chest": true, "standing": true,
			"hands": [Vector3(at.x - 0.27, bar.y, bar.z), Vector3(at.x + 0.27, bar.y, bar.z)]}
	if car:
		if seats[i]: # com mochila, senta-se mais na ponta do banco
			hip.z -= 0.9 * minf(0.11, float(Rig.PACK.get(seats[i].rig.kind, 0.0)))
		var f: Vector3 = spec.feet[i]
		var way := {"hip": hip - o, "feet": [f * Vector3(-1, 1, 1), f], "bend": 0.04, "style": "banco"}
		if i == 0: # as mãos acompanham o volante
			var hub: Vector3 = spec.grip - o
			way.style = "guiao"
			way.bend = 0.10
			way.rack = spec.rack.translated(-o) # o fuzil vai em pé entre os bancos, e não nas costas
			way.hands = []
			for s: float in [-1.0, 1.0]:
				var a := turn * 0.8
				way.hands.append(hub + Basis(Vector3.RIGHT, -0.63) * Vector3(cos(a) * s, -sin(a) * s, 0) * 0.20)
		return way
	var foot: Vector3 = spec.feet[i] - o
	var out := {"hip": hip - o, "feet": [foot * Vector3(-1, 1, 1), foot], "bend": 0.30 if bikes else 0.20}
	if i == 0:
		var g: Vector3 = spec.grip - o
		out.hands = [g * Vector3(-1, 1, 1), g]
		out.style = "guiao"
	else: # segura a cintura de quem dirige
		var front: float = spec.seats[0].z - hip.z
		out.hands = [Vector3(-0.19, spec.seats[0].y + 0.17, front + 0.02), Vector3(0.19, spec.seats[0].y + 0.17, front + 0.02)]
		out.style = "garupa"
		out.bend = 0.12
	return out


func offer(who: Soldier) -> Dictionary:
	if seats[0] == null and not hostile():
		return {"label": "Subir %s" % ("no jipe" if car else ("no quadriciclo" if not bikes else "na moto")), "time": 0.15, "action": mount.bind(who, 0)}
	return {}


## Guarda o lugar e manda a pessoa subir; `quick` já a põe sentada.
func mount(who: Soldier, i: int, quick := false) -> void:
	seats[i] = who
	if who is Operative: # agora é da equipe: não some quando fica para trás
		Game.world._lent.erase(self)
	if quick:
		who.board(self, i, true)
	else:
		who.approach(self, i)
	if i == 0:
		collision_layer = 0
		trail.clear()
		gone = 0
		if _on == 0.0:
			_on = 0.01
			Sfx.play_at(spec.engine + "_liga", global_position + Vector3.UP * 0.5)
		if who == Game.player and not _hinted and Game.phase != Game.Phase.BASE:
			_hinted = true
			Game.say("W acelera, S freia e dá ré, A e D viram. Espere a equipe subir. O motor se ouve de longe!", 6.0)


## Desce pelo lado livre: esquerda, direita ou atrás.
func leave(who: Soldier, tossed := false) -> void:
	var i := seats.find(who)
	if i < 0 or who._off and not tossed:
		return
	if who.mount != self: # ainda vinha chegando
		who._pending = null
		seats[i] = null
		return
	if i == 0 and not tossed:
		gas = 0.0
		Sfx.play_at(spec.engine + "_desliga", global_position + Vector3.UP * 0.5)
		_on = 0.0
	if not tossed: # pela esquerda, como no vídeo; a garupa desce pelo outro lado
		var sides := [-1, 1] if i == 0 else [1, -1]
		if car: # cada um pela sua porta
			sides = [door_side(i)]
		for s: int in sides:
			if _free(seat_xf(i) * stand(i, s)):
				who.step_off(s)
				return
	var spot := global_position
	for way: Vector3 in [Vector3(-1.05, 0, 0.1), Vector3(1.05, 0, 0.1), Vector3(-0.9, 0, 1.3), Vector3(0.9, 0, 1.3), Vector3(0, 0, 1.9)]:
		spot = global_position + Basis(Vector3.UP, _yaw) * (way * Vector3(1.45, 1, 1.45) if car else way)
		if _free(spot):
			break
	spot.y = height(spot) + 0.05
	who.alight(spot, _yaw, Vector3(velocity.x, 0, velocity.z) if tossed else Vector3.ZERO)
	vacate(who)


## O lugar de quem acabou de descer.
func vacate(who: Soldier) -> void:
	seats[seats.find(who)] = null
	if seats[0] == null:
		gas = 0.0
		_check = 0.0
		if _on > 0.0:
			Sfx.play_at(spec.engine + "_desliga", global_position + Vector3.UP * 0.5)
			_on = 0.0
	collision_layer = Game.L_VEHICLE if seats.count(null) == seats.size() else 0


## Quem estava no lugar deixou de existir.
func forget(who: Soldier) -> void:
	var i := seats.find(who)
	if i < 0:
		return
	seats[i] = null
	if seats[0] == null:
		_on = 0.0
	collision_layer = Game.L_VEHICLE if seats.count(null) == seats.size() else 0


# --- subir e descer --------------------------------------------------------------------
# Como no vídeo de referência: mãos no guidão, o pé de dentro no pedal, o corpo se inclina para a
# frente e a outra perna passa por trás e por cima do banco. Descer é o mesmo caminho de volta.

## A que distância do meio fica quem está em pé ao lado.
func step_wide() -> float:
	return 0.62 if bikes else 0.86


## Onde fica quem está em pé ao lado do lugar `i`, no espaço de quem senta nele.
func stand(i: int, side: int) -> Vector3:
	if car:
		return Vector3(side * float(spec.out) - spec.seats[i].x, 0, spec.enter[i] - spec.seats[i].z)
	return Vector3(side * step_wide(), 0, 0.10)


## No jipe, o lado da porta de cada lugar: -1 esquerda, 1 direita.
func door_side(i: int) -> int:
	return -1 if spec.seats[i].x < 0.0 else 1


## Onde ficar em pé para subir no lugar `i`, do lado em que a pessoa já está; no jipe, do lado da porta,
## dando a volta pela frente ou por trás.
func step_spot(i: int, who: Soldier) -> Vector3:
	var xf := seat_xf(i).orthonormalized()
	if car:
		var s_ := float(door_side(i))
		var p := global_transform.orthonormalized().affine_inverse() * who.global_position
		var end := float(spec.long) * 0.5 + 0.55
		if p.x * s_ < 0.75 and absf(p.z) < end - 0.15: # do outro lado: primeiro até a ponta mais perto
			return global_transform * Vector3(signf(p.x) * maxf(absf(p.x), 1.3), 0, end * (1.0 if p.z > 0.0 else -1.0))
		if p.x * s_ < 0.75:
			return global_transform * Vector3(s_ * 1.3, 0, p.z)
		return xf * stand(i, int(s_))
	var s := -1.0 if (xf.affine_inverse() * who.global_position).x < 0.0 else 1.0
	return xf * Vector3(s * step_wide(), 0, 0.10)


## Postura em um instante do gesto: `u` 0 em pé ao lado, 1 sentado.
func step(i: int, u: float, side: int, rig: Rig) -> Dictionary:
	if car:
		return _step_in(i, u, side, rig)
	var end := pose(i)
	var s := float(side)
	var near := 0 if side < 0 else 1 # a perna que pisa no pedal
	var out := 1.0 if i == 0 else 0.9
	var hip: Vector3 = end.hip
	var peg: Vector3 = end.feet[near]
	var far_peg: Vector3 = end.feet[1 - near]
	var tall := rig.hip_height()
	var ankle := rig.ankle_h
	var x := s * step_wide()
	var up := maxf(hip.y + 0.30, peg.y + 0.74) # em pé no pedal
	var back := 0.68 if bikes else 0.52
	# instante, quadril, pé do pedal, pé que passa, inclinação do tronco
	var keys := [
		[0.00, Vector3(x, tall - 0.03, 0.10), Vector3(x + s * 0.10, ankle, 0.02), Vector3(x - s * 0.09, ankle, 0.20), 0.10],
		[0.20, Vector3(x * 0.96, tall - 0.05, 0.12), peg + Vector3(0, 0.01, 0), Vector3(x - s * 0.02, ankle, 0.24), 0.42],
		[0.42, Vector3(x * 0.52, lerpf(tall, up, 0.65), 0.06), peg, Vector3(x * 0.95, ankle + 0.22, 0.52), 0.80],
		[0.57, Vector3(x * 0.24, up, 0.04), peg, Vector3(x * 0.42, hip.y + 0.16, back), 0.98],
		[0.69, Vector3(s * 0.04, up, 0.05), peg, Vector3(-s * 0.14, hip.y + 0.24, back * 0.92), 0.92],
		[0.80, Vector3(0, lerpf(hip.y, up, 0.72), 0.04), peg, Vector3(-s * 0.36, hip.y - 0.08, 0.40), 0.74],
		[0.90, Vector3(0, lerpf(hip.y, up, 0.32), 0.01), peg, far_peg + Vector3(-s * 0.03, 0.04, 0.03), 0.50],
		[1.00, hip, peg, far_peg, float(end.bend)]]
	var k := 0
	while k < keys.size() - 2 and u > keys[k + 1][0]:
		k += 1
	var a: Array = keys[maxi(k - 1, 0)]
	var b: Array = keys[k]
	var c: Array = keys[k + 1]
	var d: Array = keys[mini(k + 2, keys.size() - 1)]
	var w := clampf((u - b[0]) / (c[0] - b[0]), 0.0, 1.0)
	var feet := [Vector3.ZERO, Vector3.ZERO]
	feet[near] = (b[2] as Vector3).lerp(c[2], smoothstep(0.0, 1.0, w)) + Vector3.UP * (0.10 * sin(PI * w) if k == 0 else 0.0)
	feet[1 - near] = (b[3] as Vector3).cubic_interpolate(c[3], a[3], d[3], w)
	var hold := smoothstep(0.0, 0.16, u)
	var hands := []
	for n in 2:
		var to: Vector3 = end.hands[n]
		if i == 1 and u < 0.88: # apoia-se nos ombros de quem dirige
			var front: float = spec.seats[0].z - spec.seats[1].z
			to = Vector3(-0.17 if n == 0 else 0.17, spec.seats[0].y + 0.50, front + 0.02).lerp(to, smoothstep(0.76, 0.88, u))
		if hold < 1.0:
			to = Vector3(x + (-0.24 if n == 0 else 0.24), tall + 0.02, -0.02).lerp(to, hold)
		hands.append(to)
	return {"hip": (b[1] as Vector3).cubic_interpolate(c[1], a[1], d[1], w), "feet": feet, "hands": hands, "style": end.style,
		"bend": cubic_interpolate(b[4], c[4], a[4], d[4], w) * out, "swing": 1 - near if u > 0.3 and u < 0.86 else -1}


## Entrar no jipe, sem portas: a mão de fora se apoia, o pé de dentro passa por cima da soleira e pisa no
## assoalho, o quadril escorrega para o banco e a outra perna vem por último. Sair é o caminho de volta.
func _step_in(i: int, u: float, side: int, rig: Rig) -> Dictionary:
	var end := pose(i)
	var s := float(side)
	var into := 1 if side < 0 else 0 # o pé de dentro
	var hip: Vector3 = end.hip
	var last_in: Vector3 = end.feet[into]
	var last_out: Vector3 = end.feet[1 - into]
	var p := stand(i, side)
	var x := p.x
	var z := p.z
	var tall := rig.hip_height()
	var a := rig.ankle_h
	var over: float = spec.sill[i / 2] + a
	var planted := Vector3(x + s * 0.10, a, z + 0.04)
	# instante, quadril, pé de fora, pé de dentro, tronco, inclinação dos dois pés
	var keys := [
		[0.00, Vector3(x, tall - 0.02, z), planted, Vector3(x - s * 0.11, a, z - 0.02), 0.06, 0.0, 0.0],
		[0.14, Vector3(x + s * 0.04, tall - 0.04, z), planted, Vector3(x - s * 0.13, a + 0.08, z - 0.03), 0.14, 0.0, -0.45],
		[0.30, Vector3(x * 0.94, tall - 0.05, z), planted, Vector3(x * 0.56, over + 0.13, z - 0.16), 0.26, 0.0, 0.0],
		[0.46, Vector3(x * 0.72, lerpf(tall, hip.y, 0.30), z * 0.85), planted, Vector3(x * 0.22 + last_in.x * 0.6, last_in.y + 0.02, lerpf(z - 0.20, last_in.z, 0.6)), 0.40, -0.30, 0.0],
		[0.64, Vector3(x * 0.24, hip.y + 0.13, z * 0.45), Vector3(x * 0.90, a + 0.17, z * 0.8), last_in, 0.42, -0.75, 0.0],
		[0.78, Vector3(x * 0.05, hip.y + 0.03, 0.02), Vector3(x * 0.62, over + 0.14, lerpf(z, last_out.z, 0.45)), last_in, 0.30, -0.40, 0.0],
		[0.90, hip + Vector3.UP * 0.01, Vector3(lerpf(x, last_out.x, 0.80), maxf(over, last_out.y) + 0.08, last_out.z * 0.95), last_in, 0.16, 0.0, 0.0],
		[1.00, hip, last_out, last_in, float(end.bend), 0.0, 0.0]]
	var k := 0
	while k < keys.size() - 2 and u > keys[k + 1][0]:
		k += 1
	var b: Array = keys[k]
	var c: Array = keys[k + 1]
	var before: Array = keys[maxi(k - 1, 0)]
	var after: Array = keys[mini(k + 2, keys.size() - 1)]
	var w := clampf((u - b[0]) / (c[0] - b[0]), 0.0, 1.0)
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var toes := [0.0, 0.0]
	for n in 2:
		var f := into if n else 1 - into
		feet[f] = (b[2 + n] as Vector3).cubic_interpolate(c[2 + n], before[2 + n], after[2 + n], w) if b[2 + n] != c[2 + n] else b[2 + n]
		toes[f] = lerpf(b[5 + n], c[5 + n], w)
	var held: Vector3 = spec.hold[mini(i / 2, 1)] * Vector3(s, 1, 1) - Vector3(spec.seats[i].x, 0, spec.seats[i].z)
	return {"hip": (b[1] as Vector3).cubic_interpolate(c[1], before[1], after[1], w), "feet": feet, "toes": toes, "turns": [0.0, 0.0],
		"bend": cubic_interpolate(b[4], c[4], before[4], after[4], w), "style": "porta", "hand": 1 - into, "hands": [held, held],
		"grip": smoothstep(0.04, 0.22, u) * (1.0 - smoothstep(0.80, 0.96, u))}


## Dá o guidão a quem está no lugar `k`.
func swap(k := 1) -> void:
	var a := seats[0]
	seats[0] = seats[k]
	seats[k] = a
	for i in [0, k]:
		if seats[i]:
			seats[i].board(self, i, true)


func _free(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.34
	q.shape = s
	q.transform.origin = Vector3(p.x, height(p) + 0.9, p.z)
	q.collision_mask = Game.L_WORLD | Game.L_BARRIER
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# --- direção ------------------------------------------------------------------------

static func height(p: Vector3) -> float:
	return Ragdoll.ground(p, true) if Relief.grid else 0.0


func forward() -> Vector3:
	return Vector3(-sin(_yaw), 0, -cos(_yaw))


func _physics_process(delta: float) -> void:
	var d := driver()
	if d == null and absf(speed) < 0.05 and _rise == 0.0 and _on == 0.0 and (not bikes or _rest > 0.13): # parado e vazio
		if _loops[0].playing:
			_engine(delta)
		return
	var steer := 0.0
	gas = 0.0
	var brake := 0.0
	if d and d.active() and d._hop <= 0.0 and Game.phase != Game.Phase.ENDED:
		if d == Game.player:
			gas = Input.get_action_strength("forward") - Input.get_action_strength("back")
			steer = Input.get_action_strength("right") - Input.get_action_strength("left")
		else:
			var order := _arrive(delta) if d is Enemy else _follow(delta)
			gas = order.x
			steer = order.y
			brake = order.z
	else:
		brake = 1.0
	_drive(gas, steer, brake, delta)
	_engine(delta)
	_touch(delta)
	if d:
		_run_over()
		if trail.is_empty() or Game.flat_dist(trail[-1], global_position) > CRUMB:
			trail.append(global_position)
			if trail.size() > 160:
				trail.pop_front()
				gone += 1


func _drive(push: float, steer: float, brake: float, delta: float) -> void:
	if _rail: # quem o moveu foi _follow
		_rail = false
		turn = move_toward(turn, clampf(_bend * 0.7, -1.0, 1.0), delta * 4.0)
		_roll = lerpf(_roll, atan(speed * _bend / 9.8) * -0.85 if bikes else 0.0, 1.0 - exp(-delta * 7.0))
		_swing = speed * _bend
		_skid = 0.0
		_slip = 0.0
		_patina = 0.0
		velocity = forward() * speed
		_settle(false, delta)
		_spin_wheels(delta)
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		_path_gap = Game.world.path_dist(Vector2(global_position.x, global_position.z)) if Relief.grid else 0.0
	# fora do rastro o mato segura; morro acima também
	var top: float = spec.top * lerpf(1.0, 0.68, smoothstep(2.0, 5.0, _path_gap)) * (0.55 if Game.phase == Game.Phase.BASE else 1.0)
	var grip := 1.0 if _rise == 0.0 or global_position.y - _floor < 0.05 else 0.0
	if push * speed < -0.05 or brake > 0.0: # freio
		speed = move_toward(speed, 0.0, 12.0 * maxf(absf(push), brake) * grip * delta)
	elif push > 0.0:
		speed += spec.accel * push * maxf(-0.6, 1.0 - speed / top) * grip * delta
	elif push < 0.0:
		speed = maxf(speed + spec.accel * 0.6 * push * grip * delta, -2.6)
	else:
		speed = move_toward(speed, 0.0, (1.6 + 0.22 * absf(speed)) * grip * delta)
	speed -= 6.0 * sin(_pitch) * grip * delta if absf(speed) > 0.4 or push != 0.0 else 0.0
	turn = move_toward(turn, clampf(steer, -1.0, 1.0), delta * (5.0 if steer != 0.0 else 7.0))
	var rate := minf(absf(speed) / float(spec.get("tight", 1.25)), float(spec.turn) / maxf(absf(speed), 1.0)) * turn * signf(speed) # curva aberta quando corre
	rate = clampf(rate, -2.3, 2.3) * lerpf(0.25, 1.0, grip)
	_yaw = wrapf(_yaw - rate * delta, -PI, PI)
	_roll = lerpf(_roll, atan(speed * rate / 9.8) * -0.85 if bikes else 0.0, 1.0 - exp(-delta * 7.0))
	_swing = speed * rate
	speed -= speed * minf(0.40, _rough * 0.17) * grip * delta # buraco come velocidade
	_slide(rate, push, brake, grip, delta)
	_ford(delta)
	var fwd := forward()
	var was := global_position
	var asked := speed
	velocity = fwd * speed * cos(_pitch) + fwd.cross(Vector3.UP) * _skid
	if asked != 0.0:
		move_and_slide()
		var got := (global_position - was).dot(fwd) / delta / maxf(0.5, cos(_pitch))
		if absf(asked) > 0.5 and got * signf(asked) < absf(asked) * 0.80: # bateu
			var lost := absf(asked) - maxf(0.0, got * signf(asked))
			if get_slide_collision_count() > 0 and get_slide_collision(0).get_normal().dot(fwd * signf(asked)) < -0.7:
				lost = absf(asked) # de frente, para de vez: não importa em que fração do quadro encostou
			speed = signf(asked) * (absf(asked) - lost)
			if lost > 3.0:
				_crash(lost)
	velocity = (global_position - was) / delta
	_settle(false, delta)
	velocity.y = _rise
	if absf(speed) > 3.0 and absf(rate * speed) > float(spec.turn) * 0.86 and _mud <= 0.0 and _path_gap < 2.0:
		_mud = 0.5
		Sfx.play_at("derrapa", global_position, -10.0)
	_mud -= delta
	_spin_wheels(delta)


func _spin_wheels(delta: float) -> void:
	if _helm:
		_helm.basis = Basis(HELM, -turn * 0.8)
	for w in _wheels:
		w.spin = fmod(w.get("spin", 0.0) - (speed + (0.0 if w.front else _patina)) / w.r * delta, TAU)
		(w.node as Node3D).basis = Basis(Vector3.UP, -turn * 0.42 * (1.0 - 0.6 * minf(1.0, absf(speed) / 9.0)) if w.front else 0.0) * Basis(Vector3.RIGHT, w.spin)


## O que as rodas fazem no chão: marca, poeira no seco, barro espirrado na poça e as mudas que derrubam.
func _touch(delta: float) -> void:
	if absf(speed) < 0.4 or _rise != 0.0 and global_position.y - _floor > 0.06:
		return
	var turned := Basis(Vector3.UP, _yaw)
	var far := Game.camera == null or Game.camera.eye().distance_to(global_position) > 60.0
	_spray -= delta
	var puff := _spray <= 0.0 and (absf(speed) > 2.5 or _slip > 1.2) and not far
	_throw(not far, delta)
	var in_pool := false
	if puff:
		_spray = lerpf(0.20, 0.09, clampf(absf(speed) / 12.0, 0.0, 1.0))
	for i in _wheels.size():
		var w := _wheels[i]
		var at: Vector3 = global_position + turned * (w.at as Vector3)
		var floor_: String = Game.world.floor_of(at)
		var pool := Road.water(at.x, at.z) if not far else 0.0
		if w.front and absf(turn) < 0.12: # em linha reta, a de trás passa por cima
			pass
		elif not far and floor_ in ["terra", "folha"]:
			Game.world.marks().roll("%d/%d" % [get_instance_id(), i], at, turned.x, (0.085 if car else (0.10 if not bikes else 0.055)) * (1.0 + 0.55 * _scuff(w)), 0.0 if pool > 0.005 else 1.0, _scuff(w))
		in_pool = in_pool or pool > 0.01
		if pool > 0.006 and Game.flat_dist(w.get("stirred", Vector3.INF), at) > 0.34:
			w.stirred = at
			Game.world.stir(at, 0.38 + absf(speed) * 0.10)
		if pool > 0.015 and absf(speed) > 1.2:
			if not w.wet:
				w.wet = true
				Sfx.play_at("poca", at, linear_to_db(clampf(absf(speed) / 8.0, 0.25, 1.1)))
				Fx.mud(at + Vector3.UP * pool, clampf(absf(speed) / 6.0, 0.4, 1.6))
				Fx.sheet(at + Vector3.UP * pool, turned.x * (1.0 if (w.at as Vector3).x >= 0.0 else -1.0) - forward() * 0.35 * signf(speed), clampf(absf(speed) / 6.0, 0.3, 1.5))
			elif puff:
				Fx.mud(at + Vector3.UP * pool, clampf(absf(speed) / 11.0, 0.2, 0.9))
				if absf(speed) > 3.0:
					Fx.sheet(at + Vector3.UP * pool, turned.x * (1.0 if (w.at as Vector3).x >= 0.0 else -1.0) - forward() * 0.35 * signf(speed), clampf(absf(speed) / 8.0, 0.3, 1.2))
		else:
			w.wet = false
			if puff and not w.front and wet() < 1.3 and floor_ == "terra":
				Fx.puff(at + Vector3.UP * 0.15 - forward() * 0.2, Game.world.dust(Color(0.44, 0.34, 0.22, 0.10 + 0.012 * absf(speed) + 0.05 * minf(_slip, 2.0))), 6.5 + 1.5 * minf(_slip, 2.0), 1.3)
	_grime(in_pool, delta)
	if absf(speed) > 0.8 and Game.world.breaks:
		var lost: float = Game.world.breaks.run_over(global_position, forward() * signf(speed), 0.78 if car else (0.52 if not bikes else 0.34), 1.95 if car else 1.05, absf(speed), car)
		if lost > 0.0:
			speed *= 1.0 - lost
			_sag_v += Vector3(0.25, 0.35, 0.0) * lost * 4.0


## Quanto esta roda está arrastando, de 0 a 1.
func _scuff(w: Dictionary) -> float:
	return clampf((_slip - 0.55) * 0.8, 0.0, 1.0) * (0.6 if w.front and _patina > 0.5 else 1.0)


## O carro não vai para onde aponta: na curva a inércia o leva para fora, e quanto mais mole o chão, mais.
## Arrancar com tudo na lama faz a roda patinar; frear com tudo, arrastar.
func _slide(rate: float, push: float, brake: float, grip: float, delta: float) -> void:
	var soft := clampf(wet() / 1.5, 0.0, 1.0) if Relief.grid else 0.0
	_brake = clampf(maxf(brake, absf(push) if push * speed < -0.05 else 0.0), 0.0, 1.0)
	var hold := lerpf(8.5, 3.4, soft) * (0.60 if _brake > 0.5 and absf(speed) > 4.0 else 1.0)
	_skid -= speed * rate * (0.70 if not bikes else 0.32) * grip * delta
	_skid -= _skid * minf(1.0, hold * maxf(grip, 0.15) * delta)
	var lunge := maxf(0.0, push) * (1.0 - smoothstep(1.5, 5.5, absf(speed))) if speed > -0.2 else 0.0
	_patina = lerpf(_patina, lunge * lerpf(1.2, 5.0, soft) * grip, 1.0 - exp(-delta * 7.0))
	_slip = absf(_skid) * 1.1 + _patina * 0.45 + _brake * smoothstep(2.5, 7.0, absf(speed)) * 1.5
	speed -= speed * minf(0.5, absf(_skid) * 0.10) * grip * delta


# --- o que se vê: lataria, barro, torrões e luzes ---------------------------------------

static var _paints := {} ## textura -> material da lataria

func _paint(body: Node3D) -> void:
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var was := m.get_active_material(0) as BaseMaterial3D
		if was == null or was.albedo_texture == null:
			continue
		var key := was.albedo_texture.resource_path + "/" + kind
		if not _paints.has(key):
			var p := ShaderMaterial.new()
			p.shader = load("res://shaders/lataria.gdshader")
			p.set_shader_parameter("skin", was.albedo_texture)
			p.set_shader_parameter("eixo", float(spec.base) * 0.5)
			_paints[key] = p
		var skin: ShaderMaterial = _paints[key]
		skin.set_shader_parameter("noise_tex", Game.world.noise_tex if Game.world else null)
		skin.set_shader_parameter("terra", World.mata.get("soil", Vector3.ONE) if World.mata else Vector3.ONE)
		m.material_override = skin
		m.set_instance_shader_parameter("roda", 1.0 if String(m.name).begins_with("roda") or String(m.get_parent().name).begins_with("roda") else 0.0)
		if m.name == "volante" or String(m.get_parent().name) == "volante": # as mãos o mantêm limpo
			m.set_instance_shader_parameter("sujo", 0.0)
		else:
			_skins.append(m)
	_dirt = 0.16 + 0.14 * absf(sin(float(hash(kind)) + position.x)) # ninguém chega aqui de carro lavado
	_grime(false, 0.0)


## A terra gruda enquanto anda: devagar no seco, depressa na poça. O rio e a chuva lavam.
func _grime(in_pool: bool, delta: float) -> void:
	var soft := clampf(wet() / 1.5, 0.0, 1.0)
	if Relief.grid and absf(speed) > 0.5:
		var river := Relief.soaked(global_position.z, 6.0) and height(global_position) < Relief.WATER
		if river:
			_dirt = maxf(0.05, _dirt - 0.25 * delta)
		else:
			_dirt = minf(1.0, _dirt + (0.045 if in_pool else lerpf(0.0025, 0.0055, soft)) * clampf(absf(speed) / 6.0, 0.2, 1.4) * (1.0 + _slip) * delta)
		_fresh = move_toward(_fresh, 1.0 if in_pool else soft * 0.8, delta * (0.8 if in_pool else 0.05))
	if absf(_dirt - _dirt_shown) > 0.015:
		_dirt_shown = _dirt
		for m in _skins:
			m.set_instance_shader_parameter("sujo", _dirt)
			m.set_instance_shader_parameter("fresco", _fresh)


## Torrões que saem das rodas de trás quando elas patinam, arrastam ou andam depressa na terra.
func _throw(near: bool, delta: float) -> void:
	if _clods.is_empty():
		if not near:
			return
		for w in _wheels:
			if not w.front:
				_clods.append(_clod_source())
	var on: bool = near and _slip + absf(speed) * 0.10 > 0.85 and Game.world.floor_of(global_position) == "terra"
	var back := Basis(Vector3.UP, _yaw)
	var i := 0
	for w in _wheels:
		if w.front:
			continue
		var c := _clods[i]
		i += 1
		c.emitting = on
		if on:
			c.global_position = global_position + back * ((w.at as Vector3) + Vector3(0, 0.10, float(w.r) * 0.8))
			c.global_basis = back
			var power := clampf(absf(speed) * 0.35 + _slip * 1.3, 1.0, 5.5)
			c.initial_velocity_min = power * 0.5
			c.initial_velocity_max = power * 1.25
	_smoke -= delta
	if _smoke <= 0.0 and near and gas > 0.4 and _on > 0.6 and absf(speed) < 7.0:
		_smoke = 0.16
		Fx.puff(frame.global_transform * (spec.pipe as Vector3), Game.world.dust(Color(0.34, 0.34, 0.36, 0.13)), 4.6, 0.8)


static var _clod: ArrayMesh
static var _clod_mat: StandardMaterial3D

func _clod_source() -> CPUParticles3D:
	if _clod == null: # um torrão: tetraedro torto
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var v := [Vector3(0, 0.030, 0), Vector3(0.028, -0.012, 0.010), Vector3(-0.020, -0.014, 0.024), Vector3(-0.006, -0.010, -0.030)]
		for f: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
			for k: int in f:
				st.add_vertex(v[k])
		st.generate_normals()
		_clod = st.commit()
	if _clod_mat == null:
		_clod_mat = StandardMaterial3D.new()
		_clod_mat.roughness = 0.95
		_clod_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var soil: Vector3 = World.mata.get("soil", Vector3.ONE)
	_clod_mat.albedo_color = Game.world.dust(Color(0.17 * soil.x, 0.105 * soil.y, 0.060 * soil.z))
	var p := CPUParticles3D.new()
	p.mesh = _clod
	p.material_override = _clod_mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	p.amount = 16
	p.lifetime = 0.75
	p.local_coords = false
	p.direction = Vector3(0, 0.75, 1)
	p.spread = 20.0
	p.gravity = Vector3(0, -9.8, 0)
	p.angle_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.09
	add_child(p)
	return p


static var _glow_mesh: QuadMesh
static var _glow_mats := {}

func _glow_at(at: Vector3, c: Color, size: float) -> MeshInstance3D:
	if _glow_mesh == null:
		_glow_mesh = QuadMesh.new()
		_glow_mesh.size = Vector2.ONE
	if not _glow_mats.has(c):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.10, 0.34, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.disable_fog = true
		m.albedo_texture = t
		m.albedo_color = c
		_glow_mats[c] = m
	var n := MeshInstance3D.new()
	n.mesh = _glow_mesh
	n.material_override = _glow_mats[c]
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at
	n.scale = Vector3.ONE * size
	n.visible = false
	frame.add_child(n)
	return n


## Faróis no escuro e na chuva, lanternas, e a luz de freio a qualquer hora.
func _lights(lit: bool) -> void:
	var heads: Array = spec.get("beams", [spec.lamp])
	if _glows.is_empty():
		for at: Vector3 in heads:
			_glows.append(_glow_at(at + Vector3(0, 0, -0.06), Color(1.0, 0.90, 0.68), 0.75 if heads.size() > 1 else 0.85))
		for at: Vector3 in spec.tail:
			_glows.append(_glow_at(at + Vector3(0, 0, 0.05), Color(0.72, 0.06, 0.03), 0.3))
	for i in _glows.size():
		if i < heads.size():
			_glows[i].visible = lit
		else:
			var stop := _on > 0.0 and _brake > 0.15 and driver() != null
			_glows[i].visible = lit or stop
			_glows[i].scale = Vector3.ONE * (0.70 if stop else 0.30)
	if lit and _beams.is_empty() and float(World.CLIMAS[Game.world.clima].density) > 0.005: # o facho só aparece com névoa ou chuva no ar
		for at: Vector3 in heads:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.07
			cone.bottom_radius = 1.05
			cone.height = 7.5
			cone.cap_top = false
			cone.cap_bottom = false
			cone.radial_segments = 18
			cone.rings = 1
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/facho.gdshader")
			m.set_shader_parameter("forca", 0.085 / float(World.CLIMAS[Game.world.clima].exposure))
			var n := MeshInstance3D.new()
			n.mesh = cone
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.basis = Basis(Vector3.RIGHT, PI * 0.5 - 0.06)
			n.position = at + n.basis * Vector3(0, -3.75, 0)
			frame.add_child(n)
			_beams.append(n)
	for b in _beams:
		b.visible = lit


func wet() -> float:
	return Game.world.wet if Game.world else 0.0


## O relevo largo, sem os buracos e sulcos da trilha: é ele que a colisão segue.
static func _level(p: Vector3) -> float:
	return height(p) - (Road.dent(p.x, p.z) if Relief.grid and (p.z < World.BANK_N or p.z > World.BANK_S) else 0.0)


## Altura e inclinação pelo relevo debaixo dos eixos; em lombada, sai do chão e cai.
func _settle(snap: bool, delta := 0.016) -> void:
	var half := forward() * float(spec.base) * 0.5
	var at := global_position if is_inside_tree() else position
	var hf := _level(at + half)
	var hr := _level(at - half)
	var y := (hf + hr) * 0.5
	var want := atan2(hf - hr, float(spec.base))
	if snap:
		_floor = y
		_pitch = want
		at.y = y
	else:
		var climb := clampf((y - _floor) / delta, -7.0, 7.0)
		_floor = y
		if at.y > y + 0.04 or (_rise - climb > 3.2 and absf(speed) > 5.0): # no ar
			_rise -= Soldier.GRAVITY * delta
			at.y += _rise * delta
			if at.y <= y:
				_sag_v.x += _rise * 0.45
				if _rise < -3.0:
					_bump(-_rise * 0.35)
				at.y = y
				_rise = climb
			_pitch = lerpf(_pitch, want, 1.0 - exp(-delta * 3.0))
		else:
			at.y = lerpf(at.y, y, 1.0 - exp(-delta * 25.0))
			_rise = climb if absf(speed) > 0.1 else 0.0
			_pitch = lerpf(_pitch, want, 1.0 - exp(-delta * 12.0))
	if is_inside_tree():
		global_position = at
	else:
		position = at
	rotation = Vector3(_pitch, _yaw, 0)
	# descanso lateral: a moto parada e vazia fica tombada para a esquerda
	var d := driver()
	_rest = lerpf(_rest, 0.14 if bikes and (d == null or d._hop > 0.0 and (d._hop if not d._off else 1.0 - d._hop) > 0.55) else 0.0, 1.0 if snap else 1.0 - exp(-delta * 5.0))
	_springs(at, snap, delta)


## Molas: a carroceria persegue o plano das quatro rodas com atraso e balanço; as rodas, o chão.
func _springs(at: Vector3, snap: bool, delta: float) -> void:
	var turned := Basis(Vector3.UP, _yaw)
	var goal := Vector3.ZERO # para onde a carroceria iria sem inércia: altura, arfagem, rolagem
	var axle := [0.0, 0.0]
	var side := [0.0, 0.0]
	var shake := 0.0
	var each := 2.0 / _wheels.size() # rodas por eixo, ao contrário
	for w in _wheels:
		var p: Vector3 = at + turned * (w.at as Vector3)
		var e := height(p) - (at.y - (w.at as Vector3).z * tan(_pitch))
		var felt := clampf(e, -0.40, 0.40)
		if Relief.grid and absf(speed) > 0.3: # torrões e raízes miúdas, que se sentem e não se veem
			felt += 0.016 * Road.grit(p.x, p.z) * clampf(absf(speed) / 4.0, 0.0, 1.0)
		shake += absf(felt - float(w.get("felt", felt))) / delta / _wheels.size()
		w.felt = felt
		w.e = e
		goal.x += felt / _wheels.size()
		axle[0 if w.front else 1] += felt * each
		if _track > 0.0:
			side[0 if (w.at as Vector3).x < 0.0 else 1] += felt * 0.5
	goal.y = atan2(axle[0] - axle[1], float(spec.base))
	goal.z = atan2(side[1] - side[0], _track) if _track > 0.0 else 0.0
	if snap:
		_sag = goal
		_sag_v = Vector3.ZERO
		_was_speed = speed
		_was_rise = _rise
		_push = 0.0
		_rough = 0.0
	else:
		_rough = lerpf(_rough, minf(shake, 3.0), 1.0 - exp(-delta * 4.0))
		_push = lerpf(_push, clampf((speed - _was_speed) / delta, -14.0, 14.0), 1.0 - exp(-delta * 9.0))
		_was_speed = speed
		var heave := clampf((_rise - _was_rise) / delta, -25.0, 25.0)
		_was_rise = _rise
		var stiff := Vector3(115.0, 88.0, 74.0) if car else (Vector3(240.0, 190.0, 1.0) if bikes else Vector3(175.0, 130.0, 120.0))
		var damp := Vector3(6.6, 5.4, 4.8) if car else (Vector3(12.0, 10.0, 1.0) if bikes else Vector3(9.0, 7.5, 7.0))
		var force := Vector3(-0.5 * heave, _push * (0.52 if car else 0.9), _swing * (0.62 if car else 0.5) if _track > 0.0 else 0.0)
		_sag_v += ((goal - _sag) * stiff - _sag_v * damp + force) * delta
		_sag += _sag_v * delta
		var room := 0.12 if car else 0.09 # fim de curso
		if absf(_sag.x - goal.x) > room:
			var hit := absf(_sag_v.x)
			_sag.x = goal.x + signf(_sag.x - goal.x) * room
			_sag_v.x *= -0.15
			if hit > 0.55:
				_bump(hit)
		_sag.y = clampf(_sag.y, -0.30, 0.30)
		_sag.z = clampf(_sag.z, -0.30, 0.30)
		_thud -= delta
	for i in _backs.size(): # a mochila grande toma o lugar do encosto
		_backs[i].visible = seats[i] == null or seats[i].mount != self or float(Rig.PACK.get(seats[i].rig.kind, 0.0)) <= 0.15
	frame.position.y = _sag.x
	frame.rotation = Vector3(_sag.y, 0, _roll + _rest + _sag.z)
	var up := 0.19 if car else 0.09
	var down := 0.29 if car else 0.12
	for w in _wheels:
		var o: Vector3 = w.at
		var arch := _sag.x - o.z * _sag.y + o.x * _sag.z # onde a carroceria está em cima dela
		(w.node as Node3D).position.y = float(w.r) + clampf(float(w.e) - arch, -down, up)


## A mola chegou ao fim: pancada seca, que sacode a câmera e segura o carro.
func _bump(power: float) -> void:
	if _thud > 0.0:
		return
	_thud = 0.22
	Sfx.play_at("suspensao", global_position + Vector3.UP * 0.4, linear_to_db(clampf(power * 0.75, 0.2, 1.2)))
	if Game.player and Game.player.mount == self:
		Game.camera.kick(clampf(power * 0.55, 0.15, 1.3))


## Água funda afoga o motor: o veículo para na beira.
func _ford(_delta: float) -> void:
	if not Relief.grid or absf(global_position.z - 10.0) > 8.0 or speed == 0.0:
		return
	var nose := global_position + forward() * (float(spec.base) * 0.5 + (0.55 if car else 0.35)) * signf(speed)
	var on_rope := absf(nose.x - World.ROPE_X) < 1.3 and nose.z > World.BANK_N and nose.z < World.BANK_S
	if height(nose) < Relief.WATER - 0.22 or on_rope:
		speed = 0.0
		if driver() == Game.player and not _warned:
			_warned = true
			get_tree().create_timer(6.0).timeout.connect(func() -> void: _warned = false)
			Game.say("A ponte de corda não aguenta o peso." if on_rope else "Fundo demais para o motor. Passe pela ponte ou desça e atravesse a pé.", 4.0)


func _crash(lost: float) -> void:
	Sfx.play_at("batida", global_position, linear_to_db(clampf(lost / 7.0, 0.3, 1.2)))
	_sag_v += Vector3(0.3, -1.3, 0.0) # o nariz mergulha
	for s in seats:
		if s == Game.player:
			Game.camera.kick(minf(lost * 0.35, 3.0))
		if s and lost > 6.5 and Game.phase != Game.Phase.BASE:
			s.hurt((lost - 5.0) * 3.0, global_position + forward())


## Quem fica na frente de um veículo depressa é atropelado.
func _run_over() -> void:
	if absf(speed) < 4.5 or driver() is Enemy:
		return
	var nose := global_position + forward() * (1.7 if car else 0.9) * signf(speed)
	for e in Game.enemies:
		if not e.dead and Game.flat_dist(e.global_position, nose) < 0.55 + spec.wide and absf(e.global_position.y - global_position.y) < 1.5:
			var blow := absf(speed) * 13.0
			e._jolt(blow, global_position - forward() * 2.0)
			e.rig.push = forward() * minf(4.0, absf(speed) * 0.4) + Vector3.UP * 1.2
			e.hurt(blow, global_position)
			speed *= 0.72
			_crash(2.4)


# --- comboio inimigo -------------------------------------------------------------------

## Põe o veículo no ponto `from` do caminho, já andando, atrás de `ahead`.
func ride_in(way: PackedVector3Array, from: int, ahead: Vehicle) -> void:
	_route = way
	_leg = from + 1
	_ahead = ahead
	_halt = false
	var to := way[mini(from + 2, way.size() - 1)] - way[from]
	_yaw = atan2(-to.x, -to.z)
	global_position = way[from]
	speed = spec.top * 0.6
	_on = 1.0
	_settle(true)


## Alguém atirou neles ou viu a equipe: para onde está.
func halt() -> void:
	_halt = true


## Inimigo ao guidão: vem pelo caminho e para quando vê a equipe, quando chega perto ou no fim.
## Anda no trilho, sem colidir, para nunca ficar preso em uma árvore.
func _arrive(delta: float) -> Vector3:
	while _leg < _route.size() and Game.flat_dist(_route[_leg], global_position) < 2.6:
		_leg += 1
	if _leg >= _route.size():
		_halt = true
	# a equipe foge de motor, no mesmo rumo: cola nela em vez de parar assim que a avista
	var prey := Game.player.mount as Vehicle
	var hot := prey != null and absf(prey.speed) > 3.0 and prey.velocity.dot(forward()) > 0.0 and (prey.global_position - global_position).dot(forward()) > 0.0
	for o in Game.squad:
		if o.active() and Game.flat_dist(o.global_position, global_position) < (8.0 if hot else 15.0):
			_halt = true
	for s in seats:
		if not hot and s and (s as Enemy).target and Game.flat_dist((s as Enemy).target.global_position, global_position) < 32.0:
			_halt = true
	var room := INF
	if _ahead and is_instance_valid(_ahead):
		room = Game.flat_dist(_ahead.global_position, global_position)
		if _ahead._halt and room < 6.5:
			_halt = true
	var want: float = 0.0 if _halt else float(spec.top) * (0.96 if hot else 0.78)
	var off := 0.0
	if not _halt:
		var to := _route[_leg] - global_position
		off = wrapf(atan2(-to.x, -to.z) - _yaw, -PI, PI)
		want = minf(want * lerpf(1.0, 0.38, smoothstep(0.25, 1.0, absf(off))), maxf(0.0, (room - 4.5) * 2.0))
	gas = 1.0 if want > speed + 0.3 else 0.0
	speed = move_toward(speed, want, (float(spec.accel) if want > speed else 9.0) * delta)
	if _halt and speed < 0.1:
		speed = 0.0
		for i in range(seats.size() - 1, -1, -1): # quem dirige desce por último
			if seats[i]:
				leave(seats[i])
		return Vector3(0, 0, 1)
	_bend = -clampf(off * 3.2, -2.2, 2.2) * minf(1.0, speed / 2.0)
	_yaw = wrapf(_yaw - _bend * delta, -PI, PI)
	global_position += forward() * speed * delta
	_rail = true
	return Vector3(gas, 0, 0)


# --- companheiro ao guidão ------------------------------------------------------------

## Segue o rastro do veículo do jogador. Devolve acelerador, guidão e freio.
func _follow(delta: float) -> Vector3:
	var lead := Game.player.mount as Vehicle
	if lead == null or lead == self:
		_ghost = false
		return Vector3(0, 0, 1)
	var gap := Game.flat_dist(lead.global_position, global_position)
	if gap < (6.0 if lead.car or car else 4.6) or lead.trail.size() < 2:
		_stuck = 0.0
		return Vector3(0, 0, 1)
	var near := 0
	var best := INF
	var first := _done - lead.gone
	var known := first >= 0 and first < lead.trail.size() and Game.flat_dist(lead.trail[first], global_position) < 9.0
	for i in range(first if known else 0, mini(lead.trail.size(), first + 14) if known else lead.trail.size()):
		var g := Game.flat_dist(lead.trail[i], global_position)
		if g <= best:
			best = g
			near = i
	_done = near + lead.gone
	if lead.trail.size() - near < 6 and gap < 7.0 and lead.speed < 2.0:
		return Vector3(0, 0, 1)
	var goal := lead.trail[mini(near + 2 + int(absf(speed) * 0.28), lead.trail.size() - 1)]
	if gap > 42.0: # ficou para trás de vez: reaparece mais adiante, fora da vista
		var spot := lead.trail[maxi(0, lead.trail.size() - 26)]
		var d := spot - Game.camera.eye()
		var here := global_position - Game.camera.eye()
		if d.dot(Game.camera.look_dir()) < -4.0 and here.dot(Game.camera.look_dir()) < 0.0:
			global_position = spot
			_settle(true)
			return Vector3.ZERO
	var off := wrapf(atan2(-(goal.x - global_position.x), -(goal.z - global_position.z)) - _yaw, -PI, PI)
	# preso em uma árvore: atravessa até reencontrar o rastro, por onde se sabe que dá para passar
	_stuck += delta
	if Game.flat_dist(_anchor, global_position) > 0.6: # está andando
		_anchor = global_position
		_stuck = 0.0
	if _stuck > 1.1:
		_ghost = true
	if _ghost or (Relief.grid and absf(global_position.z - 10.0) < 9.0): # nas cabeceiras da ponte não há folga: vai no trilho
		var pace := clampf((gap - 4.0) * 1.3, 2.5, 7.0)
		var to := lead.trail[mini(near + 2, lead.trail.size() - 1)]
		var step := global_position.move_toward(to, pace * delta)
		global_position = Vector3(step.x, global_position.y, step.z)
		_yaw = lerp_angle(_yaw, atan2(-(to.x - step.x), -(to.z - step.z)), 1.0 - exp(-delta * 5.0))
		speed = pace
		_bend = 0.0
		_ghost = _ghost and best > 0.45
		_rail = true
		_stuck = 0.0
		return Vector3.ZERO
	var want := clampf((gap - 4.0) * 1.5, 1.6, float(spec.top) * 1.2) * lerpf(1.0, 0.35, smoothstep(0.3, 1.2, absf(off)))
	return Vector3(clampf((want - speed) * 1.2, 0.0, 1.0) * (1.6 if gap > 12.0 else 1.0), clampf(-off * 2.4, -1.0, 1.0), clampf((speed - want) * 0.25, 0.0, 1.0))


# --- som, luz e barulho -----------------------------------------------------------------

func _engine(delta: float) -> void:
	var on := _on > 0.0
	_on = minf(1.0, _on + delta / 1.1) if on else 0.0
	# marchas: a rotação sobe dentro de cada uma e cai na troca
	var v := absf(speed)
	var gears := [0.0, 3.4, 6.2, 9.2, 20.0]
	var want := 0.0
	for i in 4:
		if v >= gears[i] and v < gears[i + 1]:
			want = lerpf(0.10 if i == 0 else 0.42, 1.0, (v - gears[i]) / (minf(gears[i + 1], spec.top) - gears[i]))
	want = clampf(want * lerpf(0.72, 1.0, maxf(0.0, gas)) + 0.12 * maxf(0.0, gas), 0.0, 1.1)
	_rpm = lerpf(_rpm, want if on else 0.0, 1.0 - exp(-delta * 7.0))
	for i in 2:
		var p := _loops[i]
		var k := (1.0 - smoothstep(0.10, 0.45, _rpm)) if i == 0 else smoothstep(0.08, 0.40, _rpm)
		k *= smoothstep(0.55, 1.0, _on)
		if k > 0.01 and not p.playing and on:
			p.play(randf() * 2.0)
		elif k <= 0.01 and not on and p.playing:
			p.stop()
		p.volume_db = linear_to_db(maxf(0.0001, k)) + (-7.0 if i == 0 else lerpf(-8.0, -3.0, maxf(0.0, gas)))
		p.pitch_scale = (0.94 + 0.9 * _rpm if i == 0 else 0.62 + 0.62 * _rpm) * float(spec.get("pitch", 1.0))
	var roll := _loops[2] # os pneus no chão
	var rolling := smoothstep(0.8, 9.0, v) * (1.0 if _rise == 0.0 or global_position.y - _floor < 0.05 else 0.2)
	if rolling > 0.01 and not roll.playing:
		roll.play(randf() * 3.0)
	elif rolling <= 0.01 and roll.playing:
		roll.stop()
	roll.volume_db = linear_to_db(maxf(0.0001, rolling)) - (6.0 if car else 11.0)
	roll.pitch_scale = 0.75 + 0.035 * v
	if on and driver() and Game.phase not in [Game.Phase.BASE, Game.Phase.ENDED]:
		_noise -= delta
		if _noise <= 0.0 and driver() is not Enemy: # o motor deles não os assusta
			_noise = 0.45
			Game.noise(global_position, lerpf(10.0, spec.noise, clampf(_rpm, 0.0, 1.0)))
	var dark: bool = Game.world != null and World.CLIMAS[Game.world.clima].get("lamps", false)
	_lights(on and (dark or World.CLIMAS[Game.world.clima].get("falls", "") == "chuva") if Game.world and Game.world.clima else false)
	var lit := on and dark and driver() == Game.player # um farol só: cada luz pesa na placa de vídeo integrada
	if lit and _lamp == null:
		_lamp = SpotLight3D.new()
		_lamp.position = spec.lamp
		_lamp.rotation.x = -0.07
		_lamp.spot_range = 32.0
		_lamp.spot_angle = 33.0
		_lamp.light_energy = 16.0
		_lamp.light_color = Color(1.0, 0.90, 0.70)
		frame.add_child(_lamp)
	if _lamp:
		_lamp.visible = lit
