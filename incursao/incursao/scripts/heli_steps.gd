class_name HeliSteps
## Os gestos de entrar, sair e descer pela corda, em quadros-chave no espaço do helicóptero.
## Tirados de vídeos de treino real: embarque e desembarque a frio (3-126 de Infantaria, dvidshub 1008701)
## e descida rápida por corda (Guarda Nacional de Maryland, dvidshub 398416).
## Entrar: uma mão no batente, um pé no estribo, o corpo dobra e sobe, anda curvado e senta.
## Sair: anda curvado até a porta com a arma em uma mão, pisa no estribo, depois no chão, e se afasta.
## Corda: senta na soleira, agarra com as duas mãos, gira para fora e escorrega com as botas na corda.

const LANE := -1.5 ## por onde se passa na porta
const STEP := Vector3(-1.68, 0.62, LANE) ## estribo
const POST := Vector3(-1.52, 2.22, -0.84) ## onde a mão segura o batente
const ROPES := [Vector3(-1.84, 3.12, -2.45), Vector3(-1.84, 3.12, -1.35)] ## de onde as cordas pendem
const CLEAR := 1.5 ## segundos até o próximo poder começar a subir
const NEAR := 0.95 ## e até ele poder encostar no estribo

# colunas de um quadro
enum { T, HIP, YAW, LEFT, RIGHT, BEND, GRIP, BASE }


## Piso da cabine: sobe um pouco da soleira para o meio.
static func deck(x: float) -> float:
	return lerpf(1.22, Heli.FLOOR, smoothstep(-1.0, -0.3, x))


static func _foot(x: float, z: float, yaw: float, side: float, ankle: float) -> Vector3:
	var q := Vector3(x, 0, z) + Basis(Vector3.UP, yaw) * Vector3(side * 0.11, 0, 0)
	return Vector3(q.x, deck(q.x) + ankle, q.z)


static func _seated(i: int, yaw: float) -> Array:
	var b: Vector3 = Heli.BENCH[i]
	var y := Heli.FLOOR + 0.11
	return [0.0, b + Vector3.UP * 0.55, yaw, Vector3(b.x - 0.44, y, b.z + 0.15), Vector3(b.x - 0.44, y, b.z - 0.15), 0.10, 0.0, Heli.FLOOR]


static func _done(keys: Array, extra: Dictionary) -> Dictionary:
	extra.keys = keys
	extra.secs = keys[-1][T]
	return extra


## Do chão ao lugar `i`. `g` é a altura do chão ao lado da porta.
static func enter(i: int, rig: Rig, g: float) -> Dictionary:
	var a := rig.ankle_h
	var tall := rig.hip_height()
	var z := LANE
	var on := STEP.y + a
	var yaw := -PI * 0.5
	var in_y := tall - 0.15
	var keys := [
		[0.00, Vector3(-2.16, g + tall - 0.03, z), yaw, Vector3(-2.14, g + a, z - 0.11), Vector3(-2.18, g + a, z + 0.11), 0.06, 0.0, g],
		[0.28, Vector3(-2.12, g + tall - 0.05, z), yaw, Vector3(-2.14, g + a, z - 0.11), Vector3(-2.10, g + a + 0.10, z + 0.11), 0.16, 0.6, g],
		[0.58, Vector3(-2.04, g + tall - 0.05, z), yaw, Vector3(-2.14, g + a, z - 0.11), Vector3(STEP.x, on, z + 0.11), 0.34, 1.0, g],
		[0.95, Vector3(-1.76, on + 0.60, z), yaw, Vector3(-2.02, g + a + 0.30, z - 0.11), Vector3(STEP.x, on, z + 0.11), 0.66, 1.0, g + 0.35],
		[1.22, Vector3(-1.56, on + 0.80, z), yaw, Vector3(-1.52, 1.36 + a, z - 0.12), Vector3(STEP.x, on, z + 0.11), 0.86, 1.0, g + 0.75],
		[1.48, Vector3(-1.34, 1.22 + in_y * 0.80, z), yaw, _foot(-1.10, z, yaw, -1.0, a), Vector3(STEP.x, on, z + 0.11), 0.92, 1.0, 1.10],
		[1.84, Vector3(-1.00, 1.22 + in_y, z), yaw, _foot(-1.10, z, yaw, -1.0, a), _foot(-0.90, z, yaw, 1.0, a), 0.74, 0.3, 1.22]]
	var end := _seated(i, 0.0)
	var way := signf((Heli.BENCH[i] as Vector3).z - z)
	var mid := 0.0 if way < 0.0 else -PI
	var last := PI * 0.5 if way < 0.0 else -PI * 1.5
	var next := _walk(keys, Vector2(-0.95, z), Vector2(-0.66, end[HIP].z), mid, LEFT, a, in_y)
	for n in 2: # os dois pés no lugar, girando para a porta
		var k: Array = keys[-1].duplicate()
		k[T] += 0.30
		k[next] = end[next]
		k[YAW] = lerpf(mid, last, 0.45 if n == 0 else 1.0)
		k[HIP] = Vector3(-0.58 if n == 0 else -0.32, Heli.FLOOR + in_y - 0.04 * n, end[HIP].z)
		k[BEND] = 0.62
		k[GRIP] = 0.0
		k[BASE] = Heli.FLOOR
		keys.append(k)
		next = LEFT + RIGHT - next
	end[T] = keys[-1][T] + 0.46
	end[YAW] = last
	keys.append(end)
	return _done(keys, {"hand": 1})


## Passos curvados na cabine, de `from` a `to` (x e z), virado para `yaw`; o primeiro é do pé `next`. Devolve o pé da vez.
static func _walk(keys: Array, from: Vector2, to: Vector2, yaw: float, next: int, ankle: float, high: float) -> int:
	var n := int(maxf(0.0, absf(to.y - from.y) - 0.30) / 0.36)
	for i in n:
		var p := from.lerp(to, (i + 0.8) / float(n))
		var k: Array = keys[-1].duplicate()
		k[T] += 0.29
		k[YAW] = yaw
		k[next] = _foot(p.x, p.y, yaw, -1.0 if next == LEFT else 1.0, ankle)
		var mid: Vector3 = (k[LEFT] + k[RIGHT]) * 0.5
		k[HIP] = Vector3(mid.x, deck(mid.x) + high, mid.z)
		k[BEND] = 0.62
		k[GRIP] = 0.0
		k[BASE] = deck(mid.x)
		keys.append(k)
		next = LEFT + RIGHT - next
	return next


## Levanta do lugar `i` e vai curvado até a porta, na altura `lane`, já virado para fora.
static func _to_door(i: int, rig: Rig, lane: float) -> Array:
	var a := rig.ankle_h
	var high := rig.hip_height() - 0.15
	var out := PI * 0.5
	var keys := [_seated(i, out)]
	var up: Array = keys[0].duplicate()
	up[T] = 0.42
	up[HIP] = Vector3(-0.30, Heli.FLOOR + high - 0.05, up[HIP].z)
	up[BEND] = 0.66
	keys.append(up)
	var z0: float = up[HIP].z
	var next := _walk(keys, Vector2(-0.45, z0), Vector2(-0.85, lane), 0.0 if lane < z0 else PI, LEFT if lane > z0 else RIGHT, a, high)
	for n in 2:
		var k: Array = keys[-1].duplicate()
		k[T] += 0.27
		k[YAW] = lerpf(keys[-1][YAW], out, 0.5 if n == 0 else 1.0)
		k[next] = _foot(-0.92 - 0.10 * n, lane, out, -1.0 if next == LEFT else 1.0, a)
		k[HIP] = Vector3(-0.72 - 0.20 * n, deck(-0.8) + high, lerpf(k[HIP].z, lane, 0.6 if n == 0 else 1.0))
		k[BEND] = 0.66
		k[BASE] = 1.25
		keys.append(k)
		next = LEFT + RIGHT - next
	return keys


## Do lugar `i` até o chão, pelo estribo, de frente, com a arma na mão direita.
static func leave(i: int, rig: Rig, g: float) -> Dictionary:
	var a := rig.ankle_h
	var tall := rig.hip_height()
	var z := LANE
	var on := STEP.y + a
	var yaw := PI * 0.5
	var keys := _to_door(i, rig, z)
	var t: float = keys[-1][T]
	var sill := Vector3(-1.27, 1.22 + a, z - 0.11)
	keys.append_array([
		[t + 0.30, Vector3(-1.06, 1.22 + tall - 0.24, z), yaw, keys[-1][LEFT], sill, 0.62, 0.8, 1.15],
		[t + 0.66, Vector3(-1.42, on + tall - 0.20, z), yaw, Vector3(STEP.x, on, z + 0.11), sill, 0.52, 1.0, g + 0.75],
		[t + 1.02, Vector3(-1.94, g + tall - 0.10, z), yaw, Vector3(STEP.x, on, z + 0.11), Vector3(-2.16, g + a, z - 0.11), 0.30, 0.9, g + 0.15],
		[t + 1.34, Vector3(-2.34, g + tall - 0.06, z), yaw, Vector3(-2.52, g + a, z + 0.11), Vector3(-2.16, g + a, z - 0.11), 0.20, 0.0, g]])
	return _done(keys, {"hand": 0, "gun": true})


## Do lugar `i` até o chão, pela corda `n`; `g` é a altura do chão debaixo dela.
static func slide(i: int, rig: Rig, g: float, n: int) -> Dictionary:
	var a := rig.ankle_h
	var tall := rig.hip_height()
	var rope: Vector3 = ROPES[n]
	var z := rope.z
	var yaw := PI * 0.5
	var keys := _to_door(i, rig, z)
	var t: float = keys[-1][T]
	var air := t + 0.30
	keys.append_array([ # senta na soleira, com as pernas para fora
		[t + 0.34, Vector3(-1.10, 1.22 + 0.42, z), yaw, Vector3(-1.62, 1.18, z + 0.10), Vector3(-1.30, 1.24 + a, z - 0.11), 0.34, 0.5, 1.0],
		[t + 0.72, Vector3(-1.20, 1.22 + 0.13, z), yaw, Vector3(-1.66, 0.74, z + 0.09), Vector3(-1.66, 0.72, z - 0.09), 0.20, 1.0, 0.7]])
	t += 0.95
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
	return _done(keys, {"rope": rope, "air": air, "slide": go, "down": t})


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
	if way.has("rope"):
		var rope: Vector3 = way.rope
		pose.style = "corda"
		pose.hands = [inv * Vector3(rope.x, hip.y + 0.86, rope.z), inv * Vector3(rope.x, hip.y + 0.68, rope.z)]
		pose.toe = -0.75 if hung else 0.0
	else:
		pose.style = "porta"
		pose.hand = way.hand
		pose.hands = [inv * POST, inv * POST]
		pose.gun = way.get("gun", false)
	return {"xf": root, "pose": pose}
