class_name HeliSteps
## Os gestos de entrar, sair e descer pela corda, no espaço do helicóptero.
## Tirados de vídeos de treino real: embarque e desembarque a frio (3-126 de Infantaria, dvidshub 1008701)
## e descida rápida por corda (Guarda Nacional de Maryland, dvidshub 398416).
## Entrar e sair são passos, um pé de cada vez: `Gait` guarda de onde a onde vai cada pé, e o quadril sai
## deles. O peso vai para o pé de apoio antes de o outro sair; subindo, a perna da frente dobra e depois
## estica, erguendo o corpo; descendo, é a de trás que dobra e segura, até a ponta do outro pé tocar.
## O calcanhar sobe antes de o pé sair do chão. Degraus de 41 cm: neles o joelho da frente dobra perto de
## 120 graus e o de trás, 73 (Smutnick e Bohannon, 2009).
## Corda: senta na soleira, agarra com as duas mãos, gira para fora e escorrega com as botas na corda.

const LANE := -4.35 ## por onde se passa na porta
const TREADS := [Vector3(-2.12, 0.41, LANE), Vector3(-1.77, 0.82, LANE)] ## degraus da escada da porta
const SILL := Vector3(-1.34, 1.22, LANE)
const SEAT := 0.60 ## do piso aos quadris de quem está sentado
const WAIT_X := -2.54 ## onde se espera para subir
const POST := Vector3(-1.44, 2.15, -5.02) ## onde a mão segura o batente
const ROPES := [Vector3(-2.02, 3.02, -4.66), Vector3(-2.02, 3.02, -3.72)] ## de onde as cordas pendem
const CLEAR := 1.75 ## segundos até o próximo poder começar a subir
const NEAR := 1.10 ## e até ele poder encostar na escada

# colunas de um quadro
enum { T, HIP, YAW, LEFT, RIGHT, BEND, GRIP, BASE }


## Uma caminhada passo a passo. Cada pé tem a sua lista de passos; o corpo, quadros-chave que saem deles.
class Gait:
	const OPEN := 0.105 ## do meio do corpo a cada pé
	const BALL := 0.13 ## do tornozelo à ponta que fica no chão quando o calcanhar sobe
	var t := 0.0
	var tall := 0.93
	var ankle := 0.11
	var span := 0.88 ## perna esticada
	var low := 0.0 ## quanto anda abaixado
	var soft := false ## corpo novo: a mão vai e volta do batente ao longo do passo, não num estalo
	var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## tornozelos, com o pé chato
	var face: Array[float] = [0.0, 0.0]
	var begin: Array = []
	var steps := [[], []]
	var body: Array[Array] = [] ## instante, quadril, giro, inclinação, mão no batente

	func _init(rig: Rig, at: Array, yaw: float, hip: Vector3, bend: float) -> void:
		tall = rig.hip_height()
		ankle = rig.ankle_h
		soft = rig.captured
		span = (rig.len_leg[0] + rig.len_leg[1]) * 0.995
		feet = [at[0], at[1]]
		face = [yaw, yaw]
		begin = [at[0], at[1], yaw]
		key(hip, yaw, bend, 0.0)

	func key(hip: Vector3, yaw: float, bend: float, grip: float) -> void:
		body.append([t, hip, yaw, bend, grip])

	## Lugar do pé `i` com o corpo em `at`, virado para `yaw`; `at.y` é o piso.
	func spot(i: int, at: Vector3, yaw: float) -> Vector3:
		return at + Basis(Vector3.UP, yaw) * Vector3(-OPEN if i == 0 else OPEN, 0, 0) + Vector3.UP * ankle

	## O pé `i` vai até `at` em `secs`, depois de `both` segundos com os dois no chão.
	func step(i: int, at: Vector3, yaw: float, secs: float, bend: float, grip := 0.0, both := 0.10) -> void:
		var from := feet[i]
		var stay := feet[1 - i]
		var to := spot(i, at, yaw)
		var rise := to.y - from.y
		var hip := func(p: Vector3, q: Vector3, k: float, y: float) -> Vector3:
			var m := p.lerp(q, k)
			return Vector3(m.x, y - ankle + tall - low, m.z)
		t += both
		key(hip.call(from, stay, 0.68, minf(from.y + 0.07, stay.y - 0.03)), (body[-1][2] + yaw) * 0.5, (body[-1][3] + bend) * 0.5, lerpf(body[-1][4], grip, 0.2) if soft else grip)
		var down := to.y < stay.y - 0.1
		steps[i].append({"from": from, "to": to, "t0": t, "t1": t + secs, "yaw0": face[i], "yaw1": yaw,
			"heel": -0.75 if down else (-0.62 if rise > 0.1 else -0.48), "roll": 0.30 if down else 0.17,
			"land": -0.42 if down else (0.0 if rise > 0.1 else 0.10)})
		t += secs
		feet[i] = to
		face[i] = yaw
		key(hip.call(stay, to, 0.36 if to.y > stay.y + 0.1 else 0.5, minf(stay.y, to.y + 0.05) - 0.02), yaw, bend, grip)

	## Onde está o pé `i`: tornozelo, inclinação e giro.
	func foot(i: int, now: float) -> Array:
		var p: Vector3 = begin[i]
		var yaw: float = begin[2]
		var tilt := 0.0
		for s: Dictionary in steps[i]:
			if now < s.t0: # ainda no chão: o calcanhar sobe antes de sair
				tilt += float(s.heel) * smoothstep(s.t0 - s.roll, s.t0, now)
				break
			if now >= s.t1:
				p = s.to
				yaw = s.yaw1
				tilt = float(s.land) * (1.0 - smoothstep(s.t1, s.t1 + 0.13, now))
				continue
			var w: float = (now - s.t0) / (s.t1 - s.t0)
			var e := smoothstep(0.0, 1.0, w)
			var a: Vector3 = s.from
			var b: Vector3 = s.to
			var c := a
			var d := b
			if b.y > a.y + 0.1: # subindo: o joelho ergue o pé antes de ele avançar
				c = a.lerp(b, 0.02)
				c.y = b.y + 0.14
				d = a.lerp(b, 0.80)
				d.y = b.y + 0.17
			elif b.y < a.y - 0.1: # descendo: sai da beira e só então baixa
				c = a.lerp(b, 0.62)
				c.y = a.y + 0.12
				d = b
				d.y = lerpf(a.y, b.y, 0.45)
			else:
				var high := 0.05 + 0.16 * minf(0.5, Vector2(b.x - a.x, b.z - a.z).length())
				c = a.lerp(b, 0.15) + Vector3.UP * high * 1.5
				d = a.lerp(b, 0.85) + Vector3.UP * high
			p = a.bezier_interpolate(c, d, b, e)
			yaw = lerpf(s.yaw0, s.yaw1, e)
			tilt = lerpf(s.heel, s.land, smoothstep(0.10, 0.85, w))
			break
		if tilt < 0.0: # apoiado na ponta, o tornozelo sobe e avança
			p += Vector3(-sin(yaw), 0, -cos(yaw)) * BALL * (1.0 - cos(tilt)) + Vector3.UP * BALL * absf(sin(tilt))
		return [p, tilt, yaw]

	## Quadril, giro, inclinação e mão em um instante.
	func trunk(now: float) -> Array:
		var k := 0
		while k < body.size() - 2 and now > body[k + 1][0]:
			k += 1
		var a: Array = body[maxi(k - 1, 0)]
		var b: Array = body[k]
		var c: Array = body[k + 1]
		var d: Array = body[mini(k + 2, body.size() - 1)]
		var gap: float = maxf(0.001, c[0] - b[0])
		var w := clampf((now - b[0]) / gap, 0.0, 1.0)
		var pre: float = minf(a[0] - b[0], -0.01)
		var post: float = maxf(d[0] - b[0], gap + 0.01)
		return [(b[1] as Vector3).cubic_interpolate_in_time(c[1], a[1], d[1], w, gap, pre, post),
			cubic_interpolate_in_time(b[2], c[2], a[2], d[2], w, gap, pre, post),
			cubic_interpolate_in_time(b[3], c[3], a[3], d[3], w, gap, pre, post), lerpf(b[4], c[4], smoothstep(0.0, 1.0, w))]

	func pose(now: float) -> Dictionary:
		var trunk_ := trunk(now)
		var hip: Vector3 = trunk_[0]
		var yaw: float = trunk_[1]
		var both := [foot(0, now), foot(1, now)]
		var side := Basis(Vector3.UP, yaw) * Vector3(0.09, 0, 0)
		for i in 2: # a perna não estica além do que é
			var p: Vector3 = both[i][0]
			var j := hip + side * (-1.0 if i == 0 else 1.0)
			var far := minf(Vector2(p.x - j.x, p.z - j.z).length(), span - 0.05)
			hip.y = minf(hip.y, p.y + sqrt(span * span - far * far))
		var floor_: float = minf(both[0][0].y, both[1][0].y) - ankle
		var root := Transform3D(Basis(Vector3.UP, yaw), Vector3(hip.x, floor_, hip.z))
		var inv := root.affine_inverse()
		return {"xf": root, "pose": {"hip": inv * hip, "feet": [inv * (both[0][0] as Vector3), inv * (both[1][0] as Vector3)],
			"toes": [both[0][1], both[1][1]], "turns": [wrapf(both[0][2] - yaw, -PI, PI), wrapf(both[1][2] - yaw, -PI, PI)], "bend": trunk_[2], "grip": trunk_[3]}}


static func _on_deck(x: float, z: float) -> Vector3:
	return Vector3(x, Heli.FLOOR, z)


static func _seated(i: int) -> Array:
	var b: Vector3 = Heli.BENCH[i]
	var y := Heli.FLOOR + 0.11
	return [Vector3(b.x - 0.13, y, b.z - 0.46), Vector3(b.x + 0.13, y, b.z - 0.46)]


static func _done(keys: Array, extra: Dictionary) -> Dictionary:
	extra.keys = keys
	extra.secs = keys[-1][T]
	return extra


## Do chão ao lugar `i`. `g` é a altura do chão ao lado da porta.
static func enter(i: int, rig: Rig, g: float) -> Dictionary:
	var yaw := -PI * 0.5
	var z := LANE
	var from := Vector3(WAIT_X, g, z)
	var a := rig.ankle_h
	var w := Gait.new(rig, [from + Vector3(0, a, -Gait.OPEN), from + Vector3(0, a, Gait.OPEN)], yaw, from + Vector3(0, rig.hip_height() - 0.02, 0), 0.05)
	var hold := [0.0, 1.0, 1.0, 0.0] if rig.captured else [0.5, 1.0, 1.0, 0.35] # só agarra o batente quando o braço chega nele
	# quem tem o braço curto sobe mais perto do batente, para a mão chegar nele
	var near := Vector3(0, 0, -clampf((0.525 - rig.len_arm[0] - rig.len_arm[1]) * 1.8, 0.0, 0.16)) if rig.captured else Vector3.ZERO
	w.step(1, TREADS[0] + near - Vector3(0.05, 0, 0), yaw, 0.40, 0.24, hold[0], 0.16)
	w.step(0, TREADS[1] + near - Vector3(0.05, 0, 0), yaw, 0.46, 0.38, hold[1], 0.12)
	w.step(1, SILL + near + Vector3(0.06, 0, 0), yaw, 0.46, 0.50, hold[2], 0.12)
	w.low = 0.07
	w.step(0, _on_deck(-1.02, z + 0.06), yaw, 0.40, 0.52, hold[3], 0.10)
	var seat: Vector3 = Heli.BENCH[i]
	var goal := _on_deck(seat.x, seat.z - 0.46)
	var last := 0.0 # sentado, olha para a frente do helicóptero
	var travel := _stroll(w, Vector3(-1.05, 0, z + 0.05), Vector3(seat.x - 0.18, 0, z + 0.42), yaw - 0.18, 1) # passa por diante dos joelhos de quem já sentou
	var next: int = travel[0]
	var mid := lerpf(yaw, last, 0.55)
	w.step(next, goal.lerp(Vector3(seat.x, goal.y, z + 0.42), 0.55), mid, 0.28, 0.46, 0.0, 0.07) # vira e recua até o banco
	w.step(1 - next, goal, last, 0.30, 0.42, 0.0, 0.07)
	w.step(next, goal, last, 0.22, 0.40, 0.0, 0.05)
	var feet := _seated(i)
	for n in 2: # os pés terminam onde ficam sentados
		var s: Dictionary = w.steps[n][-1]
		s.to = feet[n]
		w.feet[n] = feet[n]
	w.t += 0.26
	w.key(seat + Vector3(0, SEAT + 0.17, -0.22), last, 0.62, 0.0) # o quadril vai para trás e o tronco compensa
	w.t += 0.22
	w.key(seat + Vector3(0, SEAT + 0.01, -0.02), last, 0.40, 0.0)
	w.t += 0.24
	w.key(seat + Vector3.UP * SEAT, last, 0.10, 0.0)
	return {"gait": w, "secs": w.t, "hand": 0, "gun": true, "near": -near.z} # sobe com o fuzil na mão direita; a esquerda vai ao batente e volta para ele


## Passos curvados na cabine, de `from` até `to`, virado para onde anda; se é perto, nenhum.
## O primeiro é do pé `next`. Devolve o pé da vez e para onde ficou virado.
static func _stroll(w: Gait, from: Vector3, to: Vector3, yaw: float, next: int) -> Array:
	var gap := Vector2(to.x - from.x, to.z - from.z).length()
	var n := roundi(maxf(0.0, gap - 0.12) / 0.40)
	if n == 0:
		return [next, w.face[1 - next]]
	for k in n:
		var p := from.lerp(to, (k + 1.0) / n)
		w.step(next, _on_deck(p.x, p.z), yaw, 0.28, 0.46, 0.0, 0.07)
		next = 1 - next
	return [next, yaw]


## Levanta do lugar `i` e vai curvado até a porta, na altura `lane`, já virado para fora. O pé da vez vem junto.
static func _to_door(i: int, rig: Rig, lane: float) -> Array:
	var out := PI * 0.5
	var seat: Vector3 = Heli.BENCH[i]
	var w := Gait.new(rig, _seated(i), 0.0, seat + Vector3.UP * SEAT, 0.10)
	w.low = 0.07
	w.t = 0.24
	w.key(seat + Vector3(0, SEAT + 0.01, -0.08), 0.0, 0.60, 0.0) # joga o tronco à frente e só então levanta
	w.t = 0.46
	w.key(seat + Vector3(0, SEAT + 0.19, -0.28), 0.0, 0.64, 0.0)
	w.t = 0.66
	w.key(Vector3(seat.x, Heli.FLOOR + w.tall - w.low, seat.z - 0.44), 0.0, 0.48, 0.0)
	var from := Vector3(seat.x, 0, seat.z - 0.46)
	var to := Vector3(-0.96, 0, lane)
	var got := _stroll(w, from, to, clampf(atan2(from.x - to.x, from.z - to.z), 0.4, out), 0) # a porta fica à esquerda
	return [w, got[0]]


## Do lugar `i` até o chão, pela escada, de frente, com a arma na mão direita. Sai andando.
static func leave(i: int, rig: Rig, g: float) -> Dictionary:
	var yaw := PI * 0.5
	var z := LANE
	var got := _to_door(i, rig, z)
	var w: Gait = got[0]
	var f: int = got[1]
	w.step(f, SILL + Vector3(0.02, 0, 0), yaw, 0.32, 0.40, 0.0, 0.08)
	w.low = 0.02
	w.step(1 - f, TREADS[1] + Vector3(0.02, 0, 0), yaw, 0.38, 0.24, 0.0, 0.09)
	w.step(f, TREADS[0] + Vector3(0.02, 0, 0), yaw, 0.36, 0.20, 0.0, 0.09)
	w.step(1 - f, Vector3(-2.54, g, z), yaw, 0.36, 0.16, 0.0, 0.09)
	w.step(f, Vector3(-3.04, g, z), yaw, 0.36, 0.12, 0.0, 0.08)
	var secs := w.t
	if rig.captured: # um quadro além do fim: o corpo chega ao chão já andando, sem parar e recomeçar
		w.t += 0.40
		w.key((w.body[-1][1] as Vector3) + Vector3(-1.5 * 0.40, 0.0, 0.0), yaw, 0.08, 0.0)
	return {"gait": w, "secs": secs, "hand": 0, "gun": true, "pace": 1.5}


## Do lugar `i` até o chão, pela corda `n`; `g` é a altura do chão debaixo dela.
static func slide(i: int, rig: Rig, g: float, n: int) -> Dictionary:
	if rig.captured: return _slide(i, rig, g, n)
	var a := rig.ankle_h
	var tall := rig.hip_height()
	var rope: Vector3 = ROPES[n]
	var z := rope.z
	var yaw := PI * 0.5
	var got := _to_door(i, rig, z)
	var w: Gait = got[0]
	var f: int = got[1]
	w.step(f, _on_deck(-1.16, z), yaw, 0.30, 0.44, 0.0, 0.08)
	w.step(1 - f, _on_deck(-1.22, z), yaw, 0.28, 0.46, 0.0, 0.08)
	var t := w.t
	var walked := t
	var end: Array = w.body[-1]
	var keys := [[t, end[1], yaw, w.feet[0], w.feet[1], end[3], 0.0, 1.22]]
	var air := t + 0.34
	keys.append_array([ # agacha, senta na soleira e põe uma perna para fora de cada vez
		[t + 0.34, Vector3(-1.12, 1.22 + 0.48, z), yaw, w.feet[0], w.feet[1], 0.56, 0.3, 1.1],
		[t + 0.62, Vector3(-1.20, 1.22 + 0.20, z), yaw, Vector3(-1.76, 1.10, z + 0.11), w.feet[1], 0.36, 0.7, 0.9],
		[t + 0.90, Vector3(-1.32, 1.22 + 0.14, z), yaw, Vector3(-1.82, 0.76, z + 0.10), Vector3(-1.78, 0.92, z - 0.10), 0.22, 1.0, 0.7]])
	t += 1.10
	# contorna a corda, de costas para fora, e fica de frente para o helicóptero
	for k: Array in [[0.0, 0.0, 1.28, 0.46], [0.26, 0.5, 1.12, 0.43], [0.52, 1.0, 0.80, 0.42]]:
		keys.append(_hang(rope, yaw + PI * float(k[1]), k[2], k[3], t + float(k[0]), tall))
	yaw += PI
	t += 0.52
	var go := t
	var y := 0.80
	var v := 1.6
	var stop := g + 0.74
	while y - v * 0.2 > stop: # escorrega, até cinco metros por segundo, e freia nas botas perto do chão
		t += 0.2
		v = minf(5.2, v + 1.7) if y - stop > 1.6 else maxf(3.0, v - 1.0)
		y = maxf(stop, y - v * 0.2)
		keys.append(_hang(rope, yaw, y, 0.42, t, tall))
	t += maxf(0.05, (y - stop) / v)
	var land := func(at: float, back: float, high: float, bend: float, grip: float) -> Array:
		var p := rope - _ahead(yaw) * back
		var side := Basis(Vector3.UP, yaw) * Vector3(0.14, 0, 0)
		var toes := rope - _ahead(yaw) * (back - 0.06)
		toes.y = g + a
		return [t + at, Vector3(p.x, g + high, p.z), yaw, toes - side, toes + side, bend, grip, g]
	keys.append_array([land.call(0.0, 0.42, 0.72, 0.10, 1.0), land.call(0.16, 0.44, 0.50, 0.42, 1.0), land.call(0.52, 0.46, tall - 0.08, 0.22, 0.0)])
	return _done(keys, {"gait": w, "walked": walked, "rope": rope, "air": air, "slide": go, "down": t})


## A mesma descida no corpo novo. O fuzil vai para as costas antes da porta; sentado na soleira, as botas
## prendem a corda, uma mão agarra e depois a outra, na altura do rosto; sai com o peito junto dela.
## No chão solta, dá dois passos para trás e traz o fuzil de volta. `sling` diz quanto a arma está nas costas,
## `hold` quanto cada mão segura a corda e `rest` quanto a esquerda se apoia na soleira.
static func _slide(i: int, rig: Rig, g: float, n: int) -> Dictionary:
	var a := rig.ankle_h
	var tall := rig.hip_height()
	var rope: Vector3 = ROPES[n]
	var z := rope.z
	var yaw := PI * 0.5
	var near: float = Rig.FRONT.get(rig.kind, 0.28) * 0.72 + 0.12 # do quadril à corda, com o colete no meio
	var got := _to_door(i, rig, z)
	var w: Gait = got[0]
	var f: int = got[1]
	w.step(f, _on_deck(-1.16, z), yaw, 0.30, 0.44, 0.0, 0.08)
	w.step(1 - f, _on_deck(-1.22, z), yaw, 0.28, 0.46, 0.0, 0.08)
	var t := w.t
	var walked := t
	var end: Array = w.body[-1]
	var clamp_l := Vector3(rope.x + 0.13, 0.84, z + 0.075)
	var clamp_r := Vector3(rope.x + 0.10, 0.80, z - 0.075)
	var keys := [[t, end[1], yaw, w.feet[0], w.feet[1], end[3], 0.0, 1.22],
		[t + 0.36, Vector3(-1.04, 1.22 + 0.46, z), yaw, w.feet[0], w.feet[1], 0.60, 0.0, 1.15], # agacha, a esquerda procura o piso
		[t + 0.70, Vector3(-1.16, 1.22 + 0.17, z), yaw, Vector3(-1.74, 1.12, z + 0.11), w.feet[1], 0.30, 0.0, 0.95], # senta e põe uma perna para fora
		[t + 1.00, Vector3(-1.25, 1.22 + 0.14, z), yaw, clamp_l, Vector3(-1.72, 1.02, z - 0.11), 0.30, 0.0, 0.75],
		[t + 1.28, Vector3(-1.36, 1.22 + 0.13, z), yaw, clamp_l, clamp_r, 0.42, 1.0, 0.65], # as botas prendem a corda; vai à beirada
		[t + 1.48, Vector3(-1.46, 1.22 + 0.13, z), yaw, clamp_l, clamp_r, 0.36, 1.0, 0.60]]
	var air := t + 0.36
	var first := [t + 0.74, t + 1.10] # a direita, em cima
	var second := [t + 1.08, t + 1.40]
	t += 1.70
	for k: Array in [[0.0, 0.10, 1.26, near + 0.06], [0.28, 0.55, 1.10, near + 0.02], [0.54, 1.0, 0.80, near]]:
		keys.append(_hang(rope, yaw + PI * float(k[1]), k[2], k[3], t + float(k[0]), tall))
	yaw += PI
	t += 0.54
	var go := t
	var y := 0.80
	var v := 1.6
	var stop := g + 0.74
	while y - v * 0.2 > stop: # escorrega, até cinco metros por segundo, e freia nas botas perto do chão
		t += 0.2
		v = minf(5.2, v + 1.7) if y - stop > 2.6 else maxf(2.4, v - 1.0) # aperta mãos e botas nos últimos metros
		y = maxf(stop, y - v * 0.2)
		var brake := 1.0 - smoothstep(0.6, 2.2, y - stop)
		var now := _hang(rope, yaw + 0.16 * sin((t - go) * 2.6), y, near, t, tall) # o corpo gira um pouco na corda
		now[BEND] = lerpf(-0.04, 0.10, brake)
		now[LEFT].y += 0.05 * brake # encolhe as pernas para a chegada
		now[RIGHT].y += 0.05 * brake
		keys.append(now)
	t += maxf(0.17, (y - stop) / v) # tempo para as pernas se abrirem antes de tocar o chão
	var land := func(at: float, back: float, high: float, bend: float) -> Array:
		var p := rope - _ahead(yaw) * back
		var side := Basis(Vector3.UP, yaw) * Vector3(0.14, 0, 0)
		var toes := rope - _ahead(yaw) * (near + 0.02)
		toes.y = g + a
		return [t + at, Vector3(p.x, g + high, p.z), yaw, toes - side, toes + side, bend, 1.0, g]
	keys.append_array([land.call(0.0, near + 0.02, 0.74, 0.12), land.call(0.17, near + 0.08, 0.56, 0.40), land.call(0.50, near + 0.05, tall - 0.10, 0.20)])
	var out := {"gait": w, "walked": walked, "rope": rope, "air": air, "slide": go, "down": t, "hand": 0, "gun": true, "keys": keys,
		"sling": [0.55, walked - 0.10], "first": first, "second": second, "free": [t + 0.12, t + 0.44], "calm": [t, t + 0.4]}
	# dois passos para trás, e o fuzil volta das costas
	var last: Array = keys[-1]
	var b := Gait.new(rig, [last[LEFT], last[RIGHT]], yaw, last[HIP], last[BEND])
	b.t = last[T]
	b.body[0][T] = b.t
	b.low = 0.04
	var spot := Vector3(rope.x, g, z) - _ahead(yaw) * (near + 0.02)
	b.step(1, spot - _ahead(yaw) * 0.32, yaw, 0.34, 0.16, 0.0, 0.08)
	b.step(0, spot - _ahead(yaw) * 0.50, yaw, 0.34, 0.08, 0.0, 0.10)
	for side in 2: # de costas, pisa com a ponta primeiro
		b.steps[side][-1].heel = -0.22
		b.steps[side][-1].land = -0.20
	b.t += 0.20
	b.key(b.body[-1][HIP] + Vector3(0, 0.03, 0) - _ahead(yaw) * 0.02, yaw, 0.04, 0.0)
	out.after = b
	out.back = last[T]
	out.unsling = [out.back - 0.02, out.back + 0.86]
	out.secs = b.t
	return out


static func _ahead(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


## Pendurado: quadris atrás da corda, joelhos à frente e as botas prendendo-a.
static func _hang(rope: Vector3, yaw: float, y: float, back: float, t: float, tall: float) -> Array:
	var p := rope - _ahead(yaw) * back
	var side := Basis(Vector3.UP, yaw) * Vector3(0.065, 0, 0)
	var foot := rope - _ahead(yaw) * 0.12
	foot.y = y - 0.66
	return [t, Vector3(p.x, y, p.z), yaw, foot - side, foot + side + Vector3.UP * 0.05, -0.06, 1.0, y - tall]


## Um instante do gesto: onde fica o personagem, no espaço do helicóptero, e a postura para o Rig.
static func at(way: Dictionary, t: float) -> Dictionary:
	var done: bool = way.has("after") and t >= float(way.back)
	if way.has("gait") and t <= float(way.get("walked", INF)) or done:
		var now: Dictionary = ((way.after if done else way.gait) as Gait).pose(t)
		var how: Dictionary = now.pose
		var inv_ := (now.xf as Transform3D).affine_inverse()
		how.style = "porta"
		how.heli = true
		how.hand = way.get("hand", 0)
		var high := clampf(((now.xf as Transform3D) * (how.hip as Vector3)).y + 0.50, 1.50, POST.y) # a mão escorrega pelo batente, na altura do ombro
		how.hands = [inv_ * Vector3(POST.x, high, POST.z), inv_ * Vector3(POST.x, high, POST.z)]
		how.gun = way.get("gun", false)
		if way.has("sling"): how.sling = 1.0 - _part(way.unsling, t) if done else _part(way.sling, t)
		how.near = way.get("near", 0.0) # mais perto do batente, mais para fora vai a arma: ela passa ao lado dos degraus
		how.sills = [inv_ * Vector3(-1.35, Heli.FLOOR, LANE)] # as bordas que o cano não pode atravessar: o piso e os degraus,
		for tread: Vector3 in TREADS: how.sills.append(inv_ * (tread - Vector3(0.125, 0, 0)))
		if done: how.erase("sills") # no chão, longe da porta
		var seat: Vector3 = (now.xf as Transform3D) * (how.hip as Vector3)
		how.sit = smoothstep(0.86, 0.66, seat.y - Heli.FLOOR) * smoothstep(-3.60, -3.20, seat.z) # quanto já está sentando
		how.inward = inv_.basis * Vector3.RIGHT # e para que lado fica a cabine
		return now
	var keys: Array = way.keys
	var k := 0
	while k < keys.size() - 2 and t > keys[k + 1][T]:
		k += 1
	var a: Array = keys[maxi(k - 1, 0)]
	var b: Array = keys[k]
	var c: Array = keys[k + 1]
	var d: Array = keys[mini(k + 2, keys.size() - 1)]
	var span: float = c[T] - b[T]
	var w := clampf((t - b[T]) / span, 0.0, 1.0)
	var before: float = minf(a[T] - b[T], -0.01)
	var after: float = maxf(d[T] - b[T], span + 0.01)
	var hip := (b[HIP] as Vector3).cubic_interpolate_in_time(c[HIP], a[HIP], d[HIP], w, span, before, after)
	var yaw := lerpf(b[YAW], c[YAW], smoothstep(0.0, 1.0, w))
	var root := Transform3D(Basis(Vector3.UP, yaw), Vector3(hip.x, lerpf(b[BASE], c[BASE], w), hip.z))
	var inv := root.affine_inverse()
	var hung: bool = t > float(way.get("air", INF)) and t < float(way.get("down", INF))
	var feet := []
	for f: int in [LEFT, RIGHT]:
		var p: Vector3 = b[f]
		var q: Vector3 = c[f]
		if hung:
			feet.append(inv * p.cubic_interpolate_in_time(q, a[f], d[f], w, span, before, after))
			continue
		var rise := q.y - p.y # subindo, primeiro ergue e depois avança; descendo, o contrário
		var over := smoothstep(0.35 if rise > 0.2 else 0.0, 0.65 if rise < -0.2 else 1.0, w)
		var high := smoothstep(0.35 if rise < -0.2 else 0.0, 0.65 if rise > 0.2 else 1.0, w)
		var lift := 0.07 * sin(PI * w) if Vector2(q.x - p.x, q.z - p.z).length() > 0.06 else 0.0
		feet.append(inv * Vector3(lerpf(p.x, q.x, over), lerpf(p.y, q.y, high) + lift, lerpf(p.z, q.z, over)))
	var pose := {"hip": inv * hip, "feet": feet, "bend": lerpf(b[BEND], c[BEND], smoothstep(0.0, 1.0, w)), "grip": lerpf(b[GRIP], c[GRIP], w)}
	var rope: Vector3 = way.rope
	pose.style = "corda"
	pose.heli = true
	pose.hands = [inv * Vector3(rope.x, hip.y + 0.86, rope.z), inv * Vector3(rope.x, hip.y + 0.68, rope.z)]
	pose.toe = -0.75 if hung else 0.0
	if way.has("first"): _grab(way, t, pose, root, hip, hung)
	return {"xf": root, "pose": pose}


## A pose do fim do gesto, como a busca a entende: a caminhada continua dela.
static func ending(way: Dictionary, rig: Rig) -> Dictionary:
	var how: Dictionary = at(way, way.secs).pose
	var hip: Vector3 = how.hip
	var feet := []
	for i in 2:
		var ankle: Vector3 = how.feet[i]
		feet.append({"side": -1.0 if i == 0 else 1.0, "ankle": ankle, "knee": rig._joints[9 + i] - Vector3(0, hip.y, 0), "yaw": how.turns[i], "tilt": how.toes[i], "down": ankle.y < rig.ankle_h + 0.06})
	return {"hip": Vector3(0, hip.y - rig.pivot - rig.hips[0].y, 0), "rot": Vector3(-0.12, 0, 0), "twist": 0.0, "phase": 0.0, "feet": feet, "v": Vector3(0, 0, -float(way.get("pace", 0.0))), "path": PackedVector3Array()}


static func _part(span: Array, t: float) -> float:
	return smoothstep(span[0], span[1], t)


## O que o corpo novo precisa saber na corda: quanto cada mão segura, onde a outra se apoia e para onde olha.
static func _grab(way: Dictionary, t: float, pose: Dictionary, root: Transform3D, hip: Vector3, hung: bool) -> void:
	var inv := root.affine_inverse()
	var rope: Vector3 = way.rope
	var free := _part(way.free, t)
	var second := _part(way.second, t)
	pose.hold = [second * (1.0 - free), _part(way.first, t) * (1.0 - _part([way.free[0] - 0.08, way.free[1] - 0.08], t))]
	pose.hands = [inv * Vector3(rope.x, hip.y + 0.46, rope.z), inv * Vector3(rope.x, hip.y + 0.62, rope.z)]
	var walked: float = way.walked
	pose.rest = [_part([walked + 0.10, walked + 0.42], t) * (1.0 - _part([way.second[0] - 0.10, way.second[1] - 0.06], t)), 0.0]
	pose.sill = inv * Vector3(minf(hip.x + 0.10, -1.10), Heli.FLOOR, rope.z + 0.33) # a esquerda no piso, ao lado do quadril
	var down := smoothstep(walked + 0.5, walked + 1.2, t) * (1.0 - _part(way.calm, t))
	pose.toes = [-0.62 * down, -0.62 * down] if hung else [0.0, 0.0]
	pose.turns = [0.0, 0.0]
	pose.open = smoothstep(walked + 0.3, walked + 1.0, t) * (1.0 - _part([way.down, way.back], t)) # joelhos abertos, com a corda no meio
	pose.look = Vector2(0.0, -0.40 * smoothstep(walked, walked + 0.6, t) * (1.0 - _part([way.down, way.back], t)))
	pose.erase("toe")
