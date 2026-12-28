class_name Vento
extends Node
## Vento e passos na vegetação. Faz as manchas de vento andarem, guarda em um mapa por onde alguém
## passou (gente, bicho, veículo, explosão) e sopra o mato debaixo do helicóptero.
## Quem desenha é shaders/vento.gdshaderinc: o mapa só diz para onde, quanto e quando; a folha volta sozinha.

const N := 128
const SIDE := 44.8 ## metros que o mapa cobre; depois se repete (o mesmo de PISADO_LADO)
const CELL := SIDE / N
const REACH := 20.0 ## só conta quem está a menos disso da câmera: além, o mapa já é o de outro lugar
const LONG_AGO := -1000.0

var strength := 1.0
var air := Vector4.ZERO ## sopro do rotor: x, z, raio e força
var _way := Vector2(0.85, 0.53)
var _gone := 0.0
var _now := 0.0
var _turn := 0
var _map := PackedFloat32Array()
var _img: Image
var _tex: ImageTexture
var _last := {} ## quem -> [lugar, quando], para não carimbar à toa quem está parado
var _dirty := true


## `wind` é a pressa das nuvens do clima (temas/comum/climas.gd): 0,001 é brisa, 0,004 é temporal.
func setup(noise: Texture2D, wind: float) -> void:
	strength = clampf(0.55 + (wind - 0.001) / 0.003 * 1.15, 0.4, 2.2)
	_map.resize(N * N * 4)
	for i in N * N:
		_map[i * 4 + 2] = LONG_AGO
		_map[i * 4 + 3] = 1.0
	_img = Image.create_from_data(N, N, false, Image.FORMAT_RGBAF, _map.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("vento_manchas", noise)
	RenderingServer.global_shader_parameter_set("pisado", _tex)
	RenderingServer.global_shader_parameter_set("rotor", Vector4.ZERO)
	_tell()


func _tell() -> void:
	RenderingServer.global_shader_parameter_set("agora", _now)
	RenderingServer.global_shader_parameter_set("vento", Vector4(_way.x, _way.y, strength, _gone))


func _process(delta: float) -> void:
	_now += delta
	_gone += delta * (2.6 + 2.4 * strength)
	_tell()
	_blow()
	_turn += 1
	if _turn % 2 == 0: # 30 vezes por segundo bastam
		_walk()
		if _dirty:
			_dirty = false
			_img.set_data(N, N, false, Image.FORMAT_RGBAF, _map.to_byte_array())
			_tex.update(_img)


## O sopro do rotor: forte embaixo, some com a altura.
func _blow() -> void:
	var ship := Game.heli
	air = Vector4.ZERO
	if ship and is_instance_valid(ship) and ship.spin > 0.2:
		var p := ship.global_position
		var high := maxf(0.0, p.y - Relief.at(p.x, p.z))
		air = Vector4(p.x, p.z, 13.0 + high * 0.5, ship.spin * (1.0 - smoothstep(10.0, 30.0, high)))
	RenderingServer.global_shader_parameter_set("rotor", air)


func _walk() -> void:
	if Game.camera == null:
		return
	var eye := Game.camera.eye()
	for s: Soldier in Game.squad + Game.enemies + Game.allies:
		if s.mount == null and Game.flat_dist(s.global_position, eye) < REACH:
			_step(s, s.global_position, 0.85, 1.0, Vector2(s.velocity.x, s.velocity.z))
	for v in Game.vehicles:
		if v.visible and Game.flat_dist(v.global_position, eye) < REACH:
			_step(v, v.global_position, 1.75 if v.car else 1.05, 2.2, Vector2(v.velocity.x, v.velocity.z))
	var life: Fauna = Game.world.get("fauna") if Game.world is World else null
	if life:
		for b in life.all:
			if is_instance_valid(b) and Game.flat_dist(b.global_position, eye) < REACH and b.global_position.y - Relief.at(b.global_position.x, b.global_position.z) < 0.3:
				_step(b, b.global_position, 0.5, 0.7, Vector2.ZERO)


## Carimba quem andou; quem está parado, só de vez em quando, para a folha continuar afastada.
func _step(who: Object, at: Vector3, r: float, weight: float, vel: Vector2) -> void:
	var was: Array = _last.get(who.get_instance_id(), [Vector3.INF, -9.0])
	if (was[0] as Vector3).distance_squared_to(at) < 0.006 and _now - float(was[1]) < 0.10:
		return
	_last[who.get_instance_id()] = [at, _now]
	press(at, r, weight, vel)


## Empurra a folhagem para fora de `at`, até `r` metros.
func press(at: Vector3, r: float, weight: float, vel := Vector2.ZERO) -> void:
	var p := Vector2(at.x, at.z)
	var drag := vel.limit_length(4.0) * 0.12
	for z in range(floori((p.y - r) / CELL), floori((p.y + r) / CELL) + 1):
		for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
			var d := Vector2((x + 0.5) * CELL, (z + 0.5) * CELL) - p
			var far := d.length() / r
			if far >= 1.0:
				continue
			var k := 1.0 - far * far
			var push := (d / (d.length() + 0.08) + drag) * k
			var i := (posmod(z, N) * N + posmod(x, N)) * 4
			var left := Vector2(_map[i], _map[i + 1]).length() * exp(-1.7 * maxf(0.0, _now - _map[i + 2]) / _map[i + 3])
			if push.length() < left * 0.7: # outro acabou de passar aqui, mais forte
				continue
			_map[i] = push.x
			_map[i + 1] = push.y
			_map[i + 2] = _now
			_map[i + 3] = weight
	_dirty = true
