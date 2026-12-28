extends RefCounted
## Leva os movimentos a qualquer corpo. A busca e o apoio pensam sempre no Líder: aqui a posição e
## a velocidade entram nas medidas dele, e a pose sai nas medidas de quem está andando.
##   size: tamanho das pernas em relação às do Líder
##   rate: quantos passos do banco cabem em um passo do jogo (cadência)
## Para o Líder os dois são 1, e nada muda.
const Motion = preload("res://scripts/corpo/movimento.gd")
const LEG := 0.81205 ## coxa e canela do Líder
const HIP := 0.93727 ## altura do quadril dele em repouso
const ANKLE := 0.13078
const SOLE := Vector3(0, -0.131, -0.035)
const HIP_AT := Vector3(0.108985, 0, -0.036328) ## articulação da coxa dele, a partir do eixo do corpo
## Velocidades do jogo: andar, correr e agachado (operative.gd e enemy.gd).
const PACES := {"lider": [3.4, 6.1, 1.9], "batedora": [3.7, 6.9, 2.3], "pesado": [2.9, 4.9, 1.5]}
const FOE := [4.2, 5.3, 1.9]

var size := 1.0
var rate := 1.0
var walk := 3.4
var run := 6.1
var sneak := 1.9
var view := Motion.new() ## o controlador visto nas medidas do Líder
var want := Vector3.ZERO
var build := {}
var ahead := 0.0 ## quanto levar o quadril à frente: há esqueleto com ele mais atrás que os pés
var skew := 0.0 ## e com um lado mais atrás que o outro
var tall := HIP - ANKLE ## do tornozelo ao quadril, de pé, com a perna tão esticada quanto a do Líder
var _rig: Rig

func _init(rig: Rig):
	_rig = rig
	if rig.kind != "lider":
		size = (rig.len_leg[0] + rig.len_leg[1]) / LEG
	var p: Array = PACES.get(rig.kind, FOE)
	walk = p[0]
	run = p[1]
	sneak = p[2]
	build = {"leg": 1.0, "trunk": 0.0, "arm": 0.0, "ankle": 0.131}
	if rig.kind != "lider":
		# bacia mais larga ou mais atrás gasta perna: o quadril desce o que faltar
		var gap := func(hip: Vector3, k: float) -> float: return Vector2(absf(hip.x) - 0.09 * k, hip.z).length()
		var used := sqrt(tall * tall + pow(gap.call(HIP_AT, 1.0), 2)) / LEG
		tall = sqrt(maxf(0.1, pow(used * size * LEG, 2) - pow(gap.call(Vector3(rig.hips[1].x, 0, HIP_AT.z * size), size), 2))) / size
		ahead = HIP_AT.z * size - (rig.hips[0].z + rig.hips[1].z) * 0.5
		skew = atan2(rig.hips[1].z - rig.hips[0].z, rig.hips[1].x - rig.hips[0].x)
		build = {"leg": (rig.pivot + rig.hips[0].y) / HIP, "trunk": rig.shoulders[0].y - rig.hips[0].y - 0.494, "arm": rig.len_arm[0] + rig.len_arm[1] - 0.52964, "ankle": rig.ankle_h, "bones": rig.len_leg[0] + rig.len_leg[1]}

## A passada do banco mais próxima da que o corpo pede: a cadência cobre o que falta.
func _cadence(m, v: float) -> float:
	if m.wade > 0.08 and not m.crouching or m.jump >= 0: return 1.0 # a água já ajusta a dela
	var gears: Array
	if m.crouching: gears = [Motion.SNEAK * 0.65, Motion.SNEAK] if m.aiming else [Motion.SNEAK]
	elif m.aiming: gears = [Motion.AIM, Motion.WALK]
	else: gears = [Motion.STROLL, Motion.WALK, Motion.RUN]
	var best := 1.0
	var off := INF
	for g: float in gears:
		var k := v / g
		var far := absf(log(k))
		if far < off:
			off = far
			best = k
	return 1.0 if absf(best - 1.0) < 0.02 else clampf(best, 0.72, 1.36)

func see(m, asked: Vector3):
	var v: float = asked.length() / size
	if v > 0.05: rate = _cadence(m, v)
	elif m.velocity.length() < 0.3: rate = 1.0
	var k := 1.0 / (size * rate)
	view.position = m.position / size
	view.velocity = m.velocity * k
	view.yaw = m.yaw
	view.aim_yaw = m.aim_yaw
	view.wade = m.wade / size
	for key in ["aiming", "crouching", "stoop", "jump", "jump_fast", "jump_high", "down"]: view.set(key, m.get(key))
	want = asked * k

## Pose do banco nas medidas deste corpo. A sola fica exatamente onde estava, em escala.
func fit(pose: Dictionary) -> Dictionary:
	if _rig.kind == "lider": return pose
	var out := pose.duplicate(true)
	var high: float = size * (tall + pose.hip.y) + _rig.ankle_h
	out.hip = Vector3(pose.hip.x * size, high - (_rig.hips[0].y + _rig.hips[1].y) * 0.5 - _rig.pivot, pose.hip.z * size + ahead)
	out.twist += skew
	for f: Dictionary in out.feet:
		var turn := Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.tilt)
		f.ankle = (f.ankle + turn * SOLE) * size - turn * _rig.sole_at
		if f.has("knee"): f.knee *= size
	return out

## Caminho inverso: uma pose deste corpo no formato do banco (fim de passar.gd).
func bank(pose: Dictionary) -> Dictionary:
	if _rig.kind == "lider": return pose
	var out := pose.duplicate(true)
	out.hip = Vector3(pose.hip.x / size, (pose.hip.y + (_rig.hips[0].y + _rig.hips[1].y) * 0.5 + _rig.pivot - _rig.ankle_h) / size - tall, (pose.hip.z - ahead) / size)
	out.twist -= skew
	for f: Dictionary in out.feet:
		var turn := Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.tilt)
		f.ankle = (f.ankle + turn * _rig.sole_at) / size - turn * SOLE
		if f.has("knee"): f.knee /= size
	return out
