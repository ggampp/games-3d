class_name Tatica
extends RefCounted
## O que os inimigos sabem fazer juntos, conforme a dificuldade: quanto mais alta, mais espertos. Abrigo e espiada são de
## todos (scripts/abrigo.gd). Aqui fica o que depende do grupo: de quem é a vez de atirar e quem dá a volta enquanto os
## outros seguram a equipe no lugar. Há uma só por partida, em Game.tatica.

## Uma linha para cada uma de Missions.LEVELS.
## vez: quantos atiram no mesmo alvo ao mesmo tempo. memoria: segundos atirando onde viram alguém pela última vez.
## flancos: quantos dão a volta juntos, e `folga`, os segundos entre uma volta e outra. medo: quanto pesa a bala que passa
## perto; calma: quanto disso passa por segundo. fora: tempo de exposição em cada espiada. muda: espiadas até trocar de
## abrigo (0: não troca). aviso: [segundos, metros] até contar aos outros onde a equipe está.
const NIVEIS := [
	{"vez": 2, "memoria": 0.0, "flancos": 0, "folga": 99.0, "medo": 1.6, "calma": 0.22, "fora": 1.35, "muda": 0, "aviso": [2.0, 16.0]},
	{"vez": 3, "memoria": 2.5, "flancos": 1, "folga": 26.0, "medo": 1.0, "calma": 0.35, "fora": 1.0, "muda": 0, "aviso": [1.2, 24.0]},
	{"vez": 4, "memoria": 4.5, "flancos": 1, "folga": 15.0, "medo": 0.75, "calma": 0.45, "fora": 0.85, "muda": 4, "aviso": [0.9, 34.0]},
	{"vez": 5, "memoria": 7.0, "flancos": 2, "folga": 9.0, "medo": 0.65, "calma": 0.5, "fora": 0.7, "muda": 2, "aviso": [0.5, 50.0]},
]
const VEZ := 5.0 ## segundos até a vez passar, mesmo sem ter atirado
const PRESSAO := 3 ## quantos têm de estar lutando para um poder sair do lugar
const PERTO := 14.0 ## a volta passa a esta distância de quem é cercado, no mínimo
const LONGE := 24.0

var _vez := {} ## quem está atirando -> [alvo, até quando]
var _volta: Array[Enemy] = [] ## quem está dando a volta
var _lado := 1.0 ## por que lado foi o último
var _proxima := 8.0
var _agora := 0.0
var _olha := 0.0
var _avisou := -99.0


static var prova := {} ## nos testes, um nível à parte


static func nivel() -> Dictionary:
	return prova if prova else NIVEIS[clampi(Missions.hard, 0, NIVEIS.size() - 1)]


static func lutando(e: Enemy) -> bool:
	return is_instance_valid(e) and not e.dead and e.state == Enemy.State.COMBAT


# --- a vez de atirar --------------------------------------------------------------------------

## Pode atirar agora? Quem está exposto passa na frente de quem só quer espiar.
func pede(e: Enemy, exposto := false) -> bool:
	if _vez.has(e):
		return true
	if e.folga > 0.0 and not exposto:
		return false
	var alvo: Object = e.target if e.target else (e.ultimo if is_instance_valid(e.ultimo) else Game.player)
	var quantos := 0
	for o: Enemy in _vez.keys():
		if is_instance_valid(o) and _vez[o][0] == alvo:
			quantos += 1
	var cabe: int = nivel().vez + (1 if not _volta.is_empty() else 0) # enquanto um dá a volta, os outros apertam
	if quantos >= cabe:
		return false
	_vez[e] = [alvo, _agora + VEZ]
	return true


## Terminou a rajada: passa a vez, e descansa um pouco antes de pedir outra.
func larga(e: Enemy) -> void:
	if _vez.erase(e):
		e.folga = randf_range(0.6, 1.3)


## Quantos estão com a vez contra `alvo`.
func atirando(alvo: Soldier) -> int:
	return _vez.values().filter(func(v: Array) -> bool: return v[0] == alvo).size()


func cercando() -> Array[Enemy]:
	return _volta


# --- dar a volta --------------------------------------------------------------------------------

## Chamado uma vez por passo de física, por Game.
func passo(delta: float) -> void:
	_agora += delta
	for e: Variant in _vez.keys():
		if not is_instance_valid(e) or not lutando(e) or _agora > _vez[e][1]:
			_vez.erase(e)
			if is_instance_valid(e):
				(e as Enemy).folga = randf_range(0.6, 1.3)
	_volta = _volta.filter(func(e: Variant) -> bool: return is_instance_valid(e) and lutando(e) and (e as Enemy).cercando())
	_proxima -= delta
	_olha -= delta
	if _olha > 0.0:
		return
	_olha = 0.5
	_conta()
	if _proxima <= 0.0 and _volta.size() < int(nivel().flancos):
		if _manda():
			_proxima = 1.5 if _volta.size() < int(nivel().flancos) else float(nivel().folga) * randf_range(0.8, 1.2)


## Escolhe quem vai e por onde. Falso se agora não dá.
func _manda() -> bool:
	var grupo: Array[Enemy] = []
	for e in Game.enemies:
		if lutando(e) and e.sem_ver < 8.0:
			grupo.append(e)
	if grupo.size() - _volta.size() < PRESSAO:
		return false
	var onde := Vector3.ZERO # a última posição que o grupo conhece, e não a de verdade
	var fresca := INF
	var meio := Vector3.ZERO
	for e in grupo:
		meio += e.global_position / grupo.size()
		if e.sem_ver < fresca:
			fresca = e.sem_ver
			onde = e.last_known
	var eixo := (meio - onde) * Vector3(1, 0, 1)
	if eixo.length() < 4.0:
		return false
	eixo = eixo.normalized()
	var lado := eixo.cross(Vector3.UP)
	var melhor: Enemy = null
	var melhor_s := -INF
	for e in grupo:
		var d := Game.flat_dist(e.global_position, onde)
		if e in _volta or e.boss or e.rooted or e.mount != null or e.suppressed > 0.35 or e.hp < e.max_hp * 0.5 or d < 9.0 or d > 48.0 or e.reload_left > 0.0:
			continue
		var s := absf((e.global_position - onde).dot(lado)) - d * 0.3 # quem já está mais para o lado e mais perto
		if not _volta.is_empty() and signf((e.global_position - onde).dot(lado)) == _lado:
			s -= 12.0 # o segundo vai pelo outro lado
		if s > melhor_s:
			melhor_s = s
			melhor = e
	if melhor == null:
		return false
	var por := signf((melhor.global_position - onde).dot(lado))
	if por == 0.0 or not _volta.is_empty():
		por = -_lado
	for k: float in [por, -por] if _volta.is_empty() else [por]:
		var caminho := _rota(onde, eixo, lado * k, Game.flat_dist(melhor.global_position, onde))
		if caminho:
			melhor.cerca(caminho)
			_volta.append(melhor)
			_lado = k
			return true
	return false


## Dois pontos: um de lado, longe, e outro quase às costas. Vazio se ali não se anda.
func _rota(onde: Vector3, eixo: Vector3, lado: Vector3, longe: float) -> Array[Vector3]:
	var r := clampf(longe * 0.75, PERTO, LONGE)
	for k: float in [1.0, 1.3, 0.8]:
		var a := onde + eixo * r * 0.35 * k + lado * r * 1.15 * k
		var b := onde - eixo * r * 0.30 * k + lado * r * 0.85 * k
		var na := Game.on_nav(a)
		var nb := Game.on_nav(b)
		if Game.flat_dist(a, na) < 4.0 and Game.flat_dist(b, nb) < 4.0 and minf(na.y, nb.y) > Relief.WATER:
			return [na, nb]
	return []


## A equipe avisa quando vê alguém dando a volta: dá tempo de reagir.
func _conta() -> void:
	if _agora - _avisou < 14.0 or Game.player == null:
		return
	for e in _volta:
		for o in Game.squad:
			if o.active() and o.global_position.distance_to(e.global_position) < 45.0 and Game.can_see(o.head(), e.chest()):
				var d := e.global_position - Game.player.global_position
				var direita := d.dot(Game.camera.cam.global_basis.x) if Game.camera else 0.0
				_avisou = _agora
				Game.say("Estão dando a volta pela %s!" % ("direita" if direita > 0.0 else "esquerda"), 3.0)
				return
