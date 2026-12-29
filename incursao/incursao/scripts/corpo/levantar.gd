extends RefCounted
## Levantar do chão com captura de corpo inteiro: 77_16 de bruços e 140_09 de costas (CMU).
## O corpo cai com a física do jogo, em qualquer posição. Daqui sai o lugar e o rumo em que a
## raiz tem de ficar para a captura começar onde o corpo está; a pose caída se desfaz nela.
const SETTLE := 24.0 ## passos para sair da pose caída
enum { SH_L, SH_R, HIP_L, HIP_R, HEAD, EL_L, EL_R, HA_L, HA_R, KN_L, KN_R, AN_L, AN_R }
static var data: Dictionary = {}
var name := "bruco"
var rows: Array
var tick := 0
var _pts: Array[PackedVector3Array] = [] ## o corpo em cada passo, já nas medidas dele
var _gun_from := Transform3D.IDENTITY

func _init(rig: Rig):
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string("res://dados/cmu.json")).levantar
	name = "costas" if rig.rag.front().y > 0.0 else "bruco"
	rows = data[name].samples

func length() -> int:
	return rows.size()

func _at(row: Array, j: int) -> Vector3:
	return Vector3(row[j * 3], row[j * 3 + 1], row[j * 3 + 2])

## Raiz nova: o eixo quadril-cabeça e o quadril da captura caem sobre os do corpo caído.
func root(rag: Ragdoll) -> Transform3D:
	var first: Array = rows[0]
	var hip := (_at(first, HIP_L) + _at(first, HIP_R)) * 0.5
	var axis := (_at(first, SH_L) + _at(first, SH_R)) * 0.5 - hip
	var belly := (rag.p[HIP_L] + rag.p[HIP_R]) * 0.5
	var lying := (rag.p[SH_L] + rag.p[SH_R]) * 0.5 - belly
	var yaw := atan2(lying.x, lying.z) - atan2(axis.x, axis.z)
	var turn := Basis(Vector3.UP, yaw)
	var at := belly - turn * hip
	return Transform3D(turn, Vector3(at.x, Ragdoll.ground(at, true) + minf(Raizes.walk(at), Raizes.WALL), at.z))

## Pontos do corpo no passo `k`, com as medidas deste personagem.
func points(rig: Rig, k: int) -> PackedVector3Array:
	var row: Array = rows[clampi(k, 0, rows.size() - 1)]
	var q := PackedVector3Array()
	q.resize(13)
	var hip_h := rig.pivot + rig.hips[0].y
	var low := 0.135 if name == "bruco" else 0.155
	var belly := (_at(row, HIP_L) + _at(row, HIP_R)) * 0.5
	var last: Array = rows[-1]
	var stand := (_at(last, HIP_L).y + _at(last, HIP_R).y) * 0.5
	var floor_y := INF
	for r: Array in [rows[0], rows[6], rows[12]]: floor_y = minf(floor_y, (r[7] + r[10]) * 0.5)
	belly.y = remap(belly.y, floor_y, stand, low, hip_h - 0.028)
	var chest := (_at(row, SH_L) + _at(row, SH_R)) * 0.5
	var up := (chest - (_at(row, HIP_L) + _at(row, HIP_R)) * 0.5).normalized()
	var across := (_at(row, HIP_R) - _at(row, HIP_L)).normalized()
	var wide := (rig.hips[1] - rig.hips[0]).length() * 0.5
	q[HIP_L] = belly - across * wide
	q[HIP_R] = belly + across * wide
	chest = belly + up * ((rig.shoulders[0] + rig.shoulders[1]) * 0.5 - (rig.hips[0] + rig.hips[1]) * 0.5).length()
	chest.y = maxf(chest.y, 0.14)
	across = (_at(row, SH_R) - _at(row, SH_L)).normalized()
	wide = (rig.shoulders[1] - rig.shoulders[0]).length() * 0.5
	q[SH_L] = chest - across * wide
	q[SH_R] = chest + across * wide
	var nod := (_at(row, HEAD) - (_at(row, SH_L) + _at(row, SH_R)) * 0.5).normalized()
	q[HEAD] = chest + nod * (rig._crown() - (rig.shoulders[0] + rig.shoulders[1]) * 0.5).length()
	q[HEAD].y = maxf(q[HEAD].y, 0.13)
	for i in 2:
		# pernas: o tornozelo vai aonde a captura pôs, a partir do quadril, sem entrar no chão
		var ankle: Vector3 = _at(row, AN_L + i)
		var knee: Vector3 = _at(row, KN_L + i)
		var hip: Vector3 = _at(row, HIP_L + i)
		var goal := Vector3(ankle.x, maxf(ankle.y, 0.0) + rig.ankle_h, ankle.z)
		var tilt: float = row[40 + 2 * i]
		goal.y = maxf(goal.y, 0.075 + 0.13 * sin(clampf(-tilt, 0.0, 1.2)))
		q[KN_L + i] = Rig._joint(q[HIP_L + i], goal, rig.len_leg[0], rig.len_leg[1], knee - (hip + ankle) * 0.5)
		q[KN_L + i].y = maxf(q[KN_L + i].y, 0.085)
		q[AN_L + i] = q[KN_L + i] + (goal - q[KN_L + i]).limit_length(rig.len_leg[1])
		# braços: na proporção do braço dele, e a mão que apoia no chão continua apoiada
		var hand: Vector3 = _at(row, HA_L + i)
		var elbow: Vector3 = _at(row, EL_L + i)
		var arm: Vector3 = _at(row, SH_L + i)
		var scale: float = (rig.len_arm[0] + rig.len_arm[1]) / 0.52
		var reach: Vector3 = q[SH_L + i] + (hand - arm) * scale
		var ground := 1.0 - smoothstep(0.02, 0.25, hand.y)
		reach.y = maxf(lerpf(reach.y, 0.055, ground), 0.055)
		q[EL_L + i] = Rig._joint(q[SH_L + i], reach, rig.len_arm[0], rig.len_arm[1], elbow - (arm + hand) * 0.5)
		q[EL_L + i].y = maxf(q[EL_L + i].y, 0.05)
		q[HA_L + i] = q[EL_L + i] + (reach - q[EL_L + i]).limit_length(rig.len_arm[1])
	return q

func foot(k: int, i: int) -> Basis:
	var row: Array = rows[clampi(k, 0, rows.size() - 1)]
	return Basis(Vector3.UP, row[39 + 2 * i]) * Basis(Vector3.RIGHT, row[40 + 2 * i])

## Perto do chão a arma deita, em vez de o cano entrar na terra. `height` é a altura do punho.
static func _above(barrel: Vector3, height: float) -> Vector3:
	var least := clampf(-height / 0.72, -0.95, 0.3)
	if barrel.y >= least: return barrel
	var flat := Vector3(barrel.x, 0, barrel.z) + Vector3(0.10, 0, -0.35)
	flat = flat.normalized() * sqrt(1.0 - least * least)
	return Vector3(flat.x, least, flat.z)

## Prepara todos os passos e amacia: a captura toca mais depressa do que foi feita.
func bake(rig: Rig):
	var clean: Array[PackedVector3Array] = []
	for k in rows.size(): clean.append(points(rig, k))
	for k in rows.size():
		var q := PackedVector3Array()
		q.resize(13)
		var total := 0.0
		for d in range(-6, 7):
			var w := exp(-d * d / 13.0)
			total += w
			for j in 13: q[j] += clean[clampi(k + d, 0, rows.size() - 1)][j] * w
		for j in 13: q[j] /= total
		_pts.append(q)

## Avança um passo. Devolve falso quando já está em pé.
func step(rig: Rig, delta: float) -> bool:
	if tick == 0:
		_gun_from = rig._snap.arma
		bake(rig)
	tick += maxi(1, roundi(delta * 60.0))
	if tick >= rows.size(): return false
	var q := _pts[tick]
	rig._pose_points(q, [foot(tick, 0), foot(tick, 1)])
	# A mão direita passa pela arma caída e a traz junto, com o cano ao longo do antebraço.
	var along := (q[HA_R] - q[EL_R]).normalized()
	var ahead := smoothstep(0.55, 1.0, float(tick) / rows.size())
	var barrel := (along + Vector3(0.0, 0.25, 0.0)).slerp(Vector3(0.25, -0.12, -1.0), ahead * 0.8).normalized()
	barrel = _above(barrel, q[HA_R].y - 0.03)
	var turn := Rig._aligned(-barrel, Vector3.UP if absf(barrel.y) < 0.9 else Vector3.RIGHT)
	var held := Transform3D(turn, q[HA_R] - turn * rig._wrist_in_gun(rig.reach > 0.4))
	held.origin.y = maxf(held.origin.y, 0.09)
	var g := _gun_from.interpolate_with(held, smoothstep(0.0, 34.0, float(tick)))
	g.origin.y = maxf(g.origin.y, 0.06)
	var aim := -g.basis.z.normalized()
	var safe := _above(aim, g.origin.y - 0.02)
	if not safe.is_equal_approx(aim): g.basis = Basis(Quaternion(aim, safe)) * g.basis.orthonormalized()
	rig.gun.transform = g
	return true

## Enquanto se levanta, o apoio acompanha os pés: quando a captura acaba, eles já estão presos.
static func keep_feet(rig: Rig, motion, support, size := 1.0):
	var soles := []
	var turns := []
	for i in 2:
		var turn: Basis = rig._turns[["LeftFoot", "RightFoot"][i]]
		var at: Vector3 = rig.global_transform * (rig._joints[11 + i] + turn * rig.sole_at)
		soles.append(Vector3(at.x, 0, at.z) / size)
		turns.append(motion.yaw + turn.get_euler().y)
	support.giro.plant(soles, turns, motion.yaw)
