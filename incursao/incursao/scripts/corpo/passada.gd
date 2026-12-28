class_name Passada
extends RefCounted
## O corpo novo: acha na captura a passada que combina com o que o soldado está fazendo, prende os
## pés no chão e entrega a pose ao Rig. Cada passo vale 1/60 s; tem de ser chamado em todos eles.
## O caminho até aqui, com as medidas de cada etapa, está em ../../poc-motion-matching/DESENVOLVIMENTO.md.
const Movimento = preload("res://scripts/corpo/movimento.gd")
const Busca = preload("res://scripts/corpo/busca.gd")
const Apoio = preload("res://scripts/corpo/apoio.gd")
const Corpo = preload("res://scripts/corpo/corpo.gd")
const Fuzil = preload("res://scripts/corpo/fuzil.gd")
const Levantar = preload("res://scripts/corpo/levantar.gd")

static var on := true ## os testes desligam para comparar
var rig: Rig
var m := Movimento.new()
var body: Corpo
var search: Busca
var support := Apoio.new()
var rifle := Fuzil.new()
var _asked := Vector3.ZERO
var _down := [true, true]
var _still := 0 ## acima de zero: parado, ou acabou de sair do lugar
var _fresh := true ## acabou de assumir o corpo


func _init(r: Rig) -> void:
	rig = r
	body = Corpo.new(r)
	restart()


## Monta o banco de movimentos durante o carregamento (um terço de segundo, uma vez só).
static func warm() -> void:
	if on:
		Busca.new(Corpo.ANKLE)
		Fuzil.new()


## Recomeça do repouso: depois do chão, de um veículo ou de voltar de longe.
func restart() -> void:
	search = Busca.new(Corpo.ANKLE) # a altura do tornozelo do Líder, em que o banco foi montado
	support = Apoio.new()
	_fresh = true


## Continua andando da pose em que outro gesto o deixou.
func resume(pose: Dictionary, clean := true) -> void:
	restart()
	search.resume(body.bank(pose), clean)


## Um golpe desequilibra: os pés dão um passo no rumo dele.
func shove(push: Vector3, power: float) -> void:
	support.giro.shove(push, power)


## `m` já tem o estado do soldado; `want` é a velocidade que ele quer. A água entra aqui dentro.
func step(want: Vector3) -> void:
	if rig.rising:
		Levantar.keep_feet(rig, m, support, body.size)
	# Quem segue um caminho muda a velocidade um pouco a cada passo: para a busca é o mesmo comando.
	if want == Vector3.ZERO or _asked == Vector3.ZERO or want.distance_to(_asked) > 0.22:
		_asked = want
	body.see(m, _asked)
	var raw: Dictionary = search.sample(body.view, body.want, body.rate)
	var name_: String = search.clips[search.clip].name
	var resting: bool = name_ in ["Repouso", "Ajoelhado"] and body.view.velocity.length() < 0.12
	if resting: # de pé, a base muda um pouco de tempos em tempos; quem dá o passinho é giro.gd
		_still = 14
		rig.idle.step(1.0 / 60.0, 0.0 if m.aiming else (1.0 if name_ == "Repouso" else 0.45), name_ == "Repouso")
		if name_ == "Repouso":
			raw = raw.duplicate(true)
			for i in 2:
				raw.feet[i].ankle += rig.idle.feet[i][0]
				raw.feet[i].yaw += rig.idle.feet[i][1]
	elif _still > 0:
		_still -= 1
		if _still == 0:
			rig.idle.leave()
	var pose: Dictionary = support.apply(raw, search.clips[search.clip], body.view, search.fade > 0)
	if _still > 0: # ao sair andando, o que sobrou do descanso se desfaz em um quarto de segundo
		var k := smoothstep(0.0, 1.0, _still / 14.0)
		var low := 0.35 if name_ == "Ajoelhado" else 1.0 # com o joelho no chão, a bacia quase não anda
		pose.hip += rig.idle.hip * k * low
		pose.rot += rig.idle.rot * k
		pose.twist += rig.idle.twist * k * low
		if pose.has("girdle"):
			pose.girdle += rig.idle.girdle * k
	rig.matched_pose = body.fit(pose)
	rig.rifle_pose = {} if rig.reach > 0.4 else rifle.sample(body.view.velocity.length())
	var moving := m.velocity.length() > 0.5
	for i in 2: # o som do passo sai quando o pé pousa
		var now: bool = raw.feet[i].down and raw.feet[i].ankle.y < 0.171
		if now and not _down[i] and moving and not _fresh:
			rig.footfall = true
		_down[i] = now
	_fresh = false
