extends RefCounted
## O soldado como a busca o vê: posição, velocidade e o que ele está fazendo. Quem anda de verdade
## é o corpo físico (soldier.gd); daqui sai só a previsão de onde ele estará logo adiante.
const WALK := 3.4 ## velocidades do Líder, em que o banco foi montado
const AIM := WALK * 0.65
const RUN := 6.1
const STROLL := 1.9 ## ronda, sem mirar
const WADE := 1.5 ## passadas de referência dentro d'água: devagar e depressa
const WADE_FAST := 3.3
const SNEAK := 1.9 ## agachado
const HORIZONS := [12, 24, 36]
const PUSH := 1.0 - exp(-7.5 / 60.0) ## as mesmas contas de Soldier._move
const STOP := 1.0 - exp(-9.0 / 60.0)
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var aim_yaw := 0.0
var aiming := false
var crouching := false
var wade := 0.0 ## metros de água em volta
var stoop := 0.0 ## 1 debaixo do rotor
var down := false
## O salto, em passos: impulso, voo e pouso. Quem o conduz é ../travessia.gd.
const PREP := {true: 10, false: 15}
const AIR := {true: 34, false: 30}
const LAND := {true: 12, false: 20}
var jump := -1
var jump_fast := false
var jump_high := false


static func arc(high: bool, k: float) -> float:
	return maxf(0.0, 9.0 * k * (AIR[high] - k) / 3600.0) # meia gravidade do jogo


func jump_length() -> int:
	return PREP[jump_fast] + AIR[jump_high] + LAND[jump_fast]


## A água segura o passo pela mesma conta de Soldier._move.
func paced(want: Vector3) -> Vector3:
	return want * lerpf(1.0, 0.45, smoothstep(0.1, 1.0, wade)) if wade > 0.0 else want


## Um passo do controlador em piso plano: com ele se monta o banco (banco_cmu.gd).
func advance(want: Vector3) -> void:
	velocity = velocity.lerp(want, STOP if want.is_zero_approx() else PUSH)
	position += velocity / 60.0
	if aiming:
		yaw = lerp_angle(yaw, aim_yaw, 16.0 / 60.0)
	elif not want.is_zero_approx():
		yaw = lerp_angle(yaw, atan2(-want.x, -want.z), 10.0 / 60.0)


## Lugar e rumo do corpo em 0,2, 0,4 e 0,6 s, mantido o comando.
func predict(want: Vector3) -> PackedVector3Array:
	want = paced(want)
	var idle := want.is_zero_approx()
	var k := STOP if idle else PUSH
	var v := velocity
	var at := Vector3.ZERO
	var turn := yaw
	var goal := aim_yaw if aiming else atan2(-want.x, -want.z)
	var rate := 16.0 / 60.0 if aiming else (0.0 if idle else 10.0 / 60.0)
	var points := PackedVector3Array()
	var c := cos(yaw)
	var s := sin(yaw)
	for i in range(1, 37):
		v = v.lerp(want, k)
		at += v / 60.0
		if rate > 0.0:
			turn = lerp_angle(turn, goal, rate)
		if i % 12 == 0:
			points.append(Vector3(at.x * c - at.z * s, 0.0, at.x * s + at.z * c)) # no rumo do corpo
			points.append(Vector3(-sin(turn - yaw), 0.0, -cos(turn - yaw)))
	return points
