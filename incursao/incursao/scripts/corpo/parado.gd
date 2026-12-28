extends RefCounted
## O que o corpo faz enquanto espera: respira, troca o peso de perna, ajeita os pés e, de vez em quando,
## mexe os ombros, olha para um lado ou endireita as costas. Cada soldado tem o seu, com ritmo e sorteio
## próprios: dois lado a lado nunca se movem juntos, e ninguém repete a mesma sequência.
## A captura de quem está parado (82_08) tem só 1,3 s; dela fica a postura média.
var hip := Vector3.ZERO ## metros, nas medidas do Líder
var rot := Vector3.ZERO
var girdle := Vector2.ZERO ## inclinação da linha dos ombros e subida deles
var twist := 0.0 ## giro da bacia
var feet := [[Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0]] ## para onde cada pé se ajeitou: lugar e giro
var side := 0.0 ## peso: -1 na perna esquerda, 1 na direita
var lean := 0.0 ## sentado: 1 debruçado, -1 recostado
var offset := 0.0 ## desencontra as contas que outros fazem com o relógio
var pace := 1.0

var _dice := RandomNumberGenerator.new()
var _w := 0.0
var _air := 0.0
var _air_rate := 1.5
var _slow := [] ## balanço lento: [fase, velocidade] de cada onda
var _from := 0.0
var _to := 0.0
var _u := 1.0
var _len := 1.0
var _wait := 0.0 ## até trocar o peso
var _foot_wait := 0.0
var _open := 0.0
var _act := "" ## gesto em curso
var _act_u := 0.0
var _act_len := 1.0
var _act_way := 1.0
var _act_wait := 0.0


func _init() -> void:
	_dice.seed = randi()
	pace = _dice.randf_range(0.82, 1.18)
	offset = _dice.randf() * 100.0
	_air = _dice.randf() * TAU
	for i in 8:
		_slow.append([_dice.randf_range(-PI, PI), TAU / _dice.randf_range(6.0, 17.0)])
	_from = _dice.randf_range(-0.8, 0.8)
	_to = _from
	side = _from
	lean = _dice.randf_range(-0.6, 0.6)
	_wait = _dice.randf_range(0.5, 6.0)
	_foot_wait = _dice.randf_range(3.0, 14.0)
	_act_wait = _dice.randf_range(2.0, 14.0)


func _wave(i: int) -> float:
	return sin(_slow[i][0]) * 0.6 + sin(_slow[i + 1][0]) * 0.4


## `calm`: 1 à vontade, 0 com a arma apontada (só respira). `still`: de pé e parado, pode ajeitar os pés.
func step(delta: float, calm := 1.0, still := true) -> void:
	_w = move_toward(_w, 1.0, delta / 0.8)
	for s: Array in _slow:
		s[0] += s[1] * delta
		if s[0] >= PI: # no zero da onda, onde a duração pode mudar sem quina
			s[0] -= TAU
			s[1] = TAU / _dice.randf_range(6.0, 17.0)
	var was := _air
	_air = fposmod(_air + _air_rate * delta, TAU)
	if _air < was: # cada fôlego dura um pouco mais ou menos que o anterior
		_air_rate = TAU / (_dice.randf_range(3.3, 5.2) / pace)
	var chest := sin(_air - 0.45 * cos(_air)) # enche depressa, esvazia devagar
	_wait -= delta * pace
	if _wait <= 0.0:
		_wait = _dice.randf_range(3.5, 12.0)
		_from = side
		# quase sempre passa para a outra perna; às vezes fica no meio
		_to = _dice.randf_range(-0.25, 0.25) if _dice.randf() < 0.22 else -signf(side + 0.001) * _dice.randf_range(0.45, 1.0)
		_len = _dice.randf_range(0.9, 2.0) / pace
		_u = 0.0
	_u = minf(1.0, _u + delta / _len)
	side = lerpf(_from, _to, smoothstep(0.0, 1.0, _u))
	lean = lerpf(lean, side, 1.0 - exp(-delta * 1.1))
	if still and _u >= 1.0 and calm > 0.9:
		_foot_wait -= delta * pace
		if _foot_wait <= 0.0:
			_foot_wait = _dice.randf_range(8.0, 26.0)
			_settle_foot(0 if side > 0.0 else 1) # o que está sem peso
	var act := _gesture(delta, calm)
	var k := _w * calm
	var up := _w * lerpf(0.45, 1.0, calm)
	var open: float = maxf((feet[0][0] as Vector3).length(), (feet[1][0] as Vector3).length())
	_open = lerpf(_open, open, 1.0 - exp(-delta * 7.0)) # base mais aberta, quadril um pouco mais baixo
	hip = Vector3(0.030 * side + 0.004 * _wave(0), -0.010 * absf(side), 0.007 * _wave(2)) * k - Vector3(0, 0.11 * _open, 0) * _w
	rot = Vector3(0.011 * chest * up + (0.013 * _wave(3)) * k, (0.030 * side + 0.032 * _wave(4)) * k, 0.032 * side * k) + (act[0] as Vector3) * k
	girdle = Vector2(-0.030 * side + 0.012 * _wave(5), 0.0) * k + Vector2(0.0, 0.0035 * chest) * up + (act[1] as Vector2) * k
	twist = (0.045 * side + 0.020 * _wave(6)) * k


## Voltou a andar: o próximo descanso começa do zero, com os pés na base.
func leave() -> void:
	_w = 0.0
	feet = [[Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0]]
	_foot_wait = _dice.randf_range(3.0, 14.0)
	_act = ""
	_act_wait = _dice.randf_range(3.0, 14.0)
	hip = Vector3.ZERO
	rot = Vector3.ZERO
	girdle = Vector2.ZERO
	twist = 0.0


## Um lugar novo para o pé, longe o bastante do atual para valer um passo.
func _settle_foot(i: int) -> void:
	var out := -1.0 if i == 0 else 1.0
	for n in 12:
		var at := Vector3(out * _dice.randf_range(-0.01, 0.045), 0.0, _dice.randf_range(-0.09, 0.025)) # pouco para trás: a perna não alcançaria
		if at.distance_to(feet[i][0]) > 0.075:
			feet[i] = [at, -out * _dice.randf_range(-0.05, 0.22)] # pontas para fora
			return


func _gesture(delta: float, calm: float) -> Array:
	if _act == "":
		_act_wait -= delta * pace
		if _act_wait > 0.0 or calm < 0.9:
			return [Vector3.ZERO, Vector2.ZERO]
		_act = ["ombros", "lado", "lado", "costas", "suspiro"][_dice.randi() % 5]
		_act_len = {"ombros": 1.7, "lado": _dice.randf_range(2.6, 5.0), "costas": _dice.randf_range(2.2, 3.4), "suspiro": 3.2}[_act] / pace
		_act_way = 1.0 if _dice.randf() < 0.5 else -1.0
		_act_u = 0.0
	_act_u += delta / _act_len
	var u := _act_u
	var e := smoothstep(0.0, 0.32, u) * (1.0 - smoothstep(0.62, 1.0, u))
	var turn := Vector3.ZERO
	var arms := Vector2.ZERO
	match _act:
		"ombros": # sobem, vão para trás e caem
			arms.y = 0.024 * sin(clampf(u, 0.0, 1.0) * PI) ** 2
			turn.x = 0.030 * e
		"lado": # olha para um lado com o tronco junto
			turn.y = 0.15 * e * _act_way
			turn.z = -0.015 * e * _act_way
		"costas": # endireita e solta
			turn.x = 0.055 * e
			arms.y = 0.008 * e
		"suspiro": # um fôlego fundo, e os ombros caem
			var full := sin(clampf(u / 0.55, 0.0, 1.0) * PI)
			arms.y = 0.016 * full - 0.006 * e
			turn.x = 0.028 * full
	if u >= 1.0:
		_act = ""
		_act_wait = _dice.randf_range(6.0, 22.0)
	return [turn, arms]
