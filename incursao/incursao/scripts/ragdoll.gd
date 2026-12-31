class_name Ragdoll
extends RefCounted
## Corpo que cai: pontos nas articulações, ligados por distâncias fixas, com gravidade,
## atrito, limites de joelho e cotovelo e colisão com o cenário. A arma cai junto, solta.
## Tudo em coordenadas do mundo; Rig transforma os pontos em pose.

enum { SH_L, SH_R, HIP_L, HIP_R, HEAD, EL_L, EL_R, HA_L, HA_R, KN_L, KN_R, AN_L, AN_R, MUZZLE, STOCK, BELLY }
const STEP := 1.0 / 90.0
const RADIUS := [0.12, 0.12, 0.115, 0.115, 0.11, 0.05, 0.05, 0.04, 0.04, 0.075, 0.075, 0.075, 0.075, 0.025, 0.03, 0.025]
const SOLID := [SH_L, SH_R, HIP_L, HIP_R, HEAD, HA_L, HA_R, KN_L, KN_R, AN_L, AN_R] ## pontos que batem no cenário

var p := PackedVector3Array()
var asleep := false
var age := 0.0
var _old := PackedVector3Array()
var _links: Array[Array] = [] ## [a, b, distância mínima, máxima, firmeza]
var _tone: Array[float] = [0.0, 0.0] ## por quanto tempo cada perna ainda segura o peso
var _leg: Array[float] = [0.0, 0.0]
var _release := 0.0 ## quando a mão larga a arma
var _hand: Array[Array] = []
var _pack := 0.0 ## volume nas costas (mochila)
var _still := 0.0
var _thrown := false
var _left := 0.0
var _space: PhysicsDirectSpaceState3D


## `rest` são os mesmos pontos com o corpo ereto, para tirar as distâncias; `vel` a velocidade
## que ele já tinha; `push` o empurrão no peito; `limp` 1 apaga na hora, 0 resiste um pouco.
func start(points: PackedVector3Array, rest: PackedVector3Array, vel: Vector3, push: Vector3, limp: float, pack: float, space: PhysicsDirectSpaceState3D) -> void:
	p = points.duplicate()
	_space = space
	_pack = pack
	for a: Array in [[SH_L, SH_R], [HIP_L, HIP_R], [SH_L, HIP_L], [SH_R, HIP_R], [SH_L, HIP_R], [SH_R, HIP_L], [HEAD, SH_L], [HEAD, SH_R],
			[SH_L, EL_L], [SH_R, EL_R], [EL_L, HA_L], [EL_R, HA_R], [HIP_L, KN_L], [HIP_R, KN_R], [KN_L, AN_L], [KN_R, AN_R],
			[MUZZLE, STOCK], [MUZZLE, BELLY], [STOCK, BELLY]]:
		var d := rest[a[0]].distance_to(rest[a[1]])
		var soft: bool = a[0] <= SH_R and a[1] in [HIP_L, HIP_R] # a cintura dobra um pouco
		_links.append([a[0], a[1], d * (0.90 if soft else 1.0), d, 1.0])
	for h in [HIP_L, HIP_R]: # pescoço não dobra até o peito nem até as costas
		_links.append([HEAD, h, rest[HEAD].distance_to(rest[h]) * 0.90, 9.0, 0.7])
	_links.append([KN_L, KN_R, 0.17, 0.75, 0.6])
	_links.append([AN_L, AN_R, 0.16, 1.1, 0.6])
	_links.append([SH_L, HA_L, 0.20, 9.0, 0.5])
	for i in 2:
		_links.append([SH_L + i, KN_L + i, 0.40, 9.0, 0.5])
	_links.append([SH_R, HA_R, 0.20, 9.0, 0.5])
	for i in 2:
		_leg[i] = p[HIP_L + i].distance_to(p[AN_L + i])
		_links.append([HIP_L + i, AN_L + i, 0.36, 9.0, 0.6])
		_tone[i] = lerpf(randf_range(0.12, 0.5), 0.03, limp)
	_release = randf_range(0.10, 0.30)
	for g: int in [STOCK, BELLY, MUZZLE]:
		_hand.append([HA_R, g, p[HA_R].distance_to(p[g])])
	var mass := [1.0, 1.0, 0.45, 0.45, 1.15, 0.6, 0.6, 0.45, 0.45, 0.2, 0.2, 0.0, 0.0, 0.5, 0.5, 0.5]
	_thrown = push.y > 1.0
	if _thrown: # explosão: o corpo inteiro é arremessado, uma ponta mais que a outra
		var spin := randf_range(0.35, 0.75) * (1.0 if randf() < 0.75 else -1.0) # quase sempre as pernas ficam para trás
		for i in mass.size():
			mass[i] = 1.0 + spin * (p[i].y - p[HIP_L].y) * 0.9 + randf_range(-0.15, 0.15) if i < MUZZLE else 0.7
	var twist := randf_range(-0.5, 0.5) * push.length()
	_old.resize(p.size())
	for i in p.size():
		var v := vel + push * float(mass[i])
		if i == SH_L or i == SH_R: # o tiro raramente pega no centro: gira o corpo
			v += push.normalized() * twist * (1.0 if i == SH_L else -1.0)
		if i >= MUZZLE:
			v += Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.5), randf_range(-0.4, 0.4))
		_old[i] = p[i] - v * STEP


func advance(delta: float) -> void:
	if asleep:
		return
	_left = minf(_left + delta, 0.2)
	while _left >= STEP:
		_left -= STEP
		_tick()


func _tick() -> void:
	age += STEP
	var was := p.duplicate()
	var drag := 0.992
	for i in p.size():
		var v := (p[i] - _old[i]) * drag
		_old[i] = p[i]
		p[i] += v + Vector3.DOWN * 9.8 * STEP * STEP
	# tônus: antes de apagar, as pernas ainda seguram parte do peso e o tronco resiste
	for i in 2:
		if age < _tone[i]:
			var k := age / _tone[i]
			_pull(HIP_L + i, AN_L + i, _leg[i] * (1.0 - 0.45 * k * k), 9.0, 0.8 * (1.0 - k * 0.6))
	var hold := 1.0 - age / maxf(maxf(_tone[0], _tone[1]), 0.01)
	if hold > 0.0:
		for i in [SH_L, SH_R, HEAD]:
			p[i].y += 9.8 * STEP * STEP * 0.7 * hold
	for n in 7:
		for l in _links:
			_pull(l[0], l[1], l[2], l[3], l[4])
		if age < _release:
			for l in _hand:
				_pull(l[0], l[1], l[2], l[2], 1.0)
		_limits()
		if age > 0.35: # já no chão, os músculos relaxam: tronco e pernas se abrem devagar
			var open := smoothstep(0.35, 1.3, age)
			for i in 2:
				_spread(SH_L + i, KN_L + i, lerpf(0.42, 0.84, open), 0.16)
				_spread(HIP_L + i, AN_L + i, lerpf(0.36, 0.70, open), 0.12)
		_floor()
	_scenery(was)
	# dorme quando para
	var fast := 0.0
	for i in p.size():
		fast = maxf(fast, p[i].distance_squared_to(_old[i]))
	_still = _still + STEP if sqrt(fast) < 0.16 * STEP else 0.0
	if _still > 0.25 or age > 7.0:
		asleep = true


func _pull(a: int, b: int, lo: float, hi: float, firm: float) -> void:
	var d := p[b] - p[a]
	var n := d.length()
	if n < 0.0001 or (n >= lo and n <= hi):
		return
	var fix := d * ((n - clampf(n, lo, hi)) / n * 0.5 * firm)
	p[a] += fix
	p[b] -= fix


## Afasta dois pontos arrastando-os pelo chão, sem levantar nenhum.
func _spread(a: int, b: int, least: float, firm: float) -> void:
	var d := p[b] - p[a]
	var gap := least - d.length()
	d.y = 0.0
	if gap <= 0.0 or d.length() < 0.02:
		return
	d = d.normalized() * gap * 0.5 * firm
	p[a] -= d
	p[b] += d


## Frente da bacia, pelo plano do tronco.
func front() -> Vector3:
	var up := p[SH_L] + p[SH_R] - p[HIP_L] - p[HIP_R]
	return up.cross(p[HIP_R] - p[HIP_L] + p[SH_R] - p[SH_L]).normalized()


func _limits() -> void:
	var f := front()
	var chest := (p[SH_L] + p[SH_R]) * 0.5
	var belly := (p[HIP_L] + p[HIP_R]) * 0.5
	for i in 2:
		# joelho só dobra para a frente e cotovelo só para trás
		_hinge(HIP_L + i, KN_L + i, AN_L + i, f, 0.015, 0.8)
		_hinge(SH_L + i, EL_L + i, HA_L + i, -f, 0.01, 0.35)
		# a coxa quase não vai para trás do tronco
		var thigh := p[KN_L + i] - p[HIP_L + i]
		var back := -thigh.dot(f) - 0.12
		if back > 0.0:
			p[KN_L + i] += f * back * 0.4
			p[HIP_L + i] -= f * back * 0.2
		# braços não atravessam o tronco
		for j: int in [EL_L + i, HA_L + i]:
			var on := Geometry3D.get_closest_point_to_segment(p[j], belly, chest)
			var out := p[j] - on
			var wide := 0.21 if j < HA_L else 0.19
			if out.length() < wide:
				p[j] = on + (out.normalized() if out.length() > 0.001 else f) * wide


func _hinge(a: int, k: int, c: int, side: Vector3, least: float, firm: float) -> void:
	var gap := least - (p[k] - (p[a] + p[c]) * 0.5).dot(side)
	if gap > 0.0:
		p[k] += side * gap * 0.5 * firm
		p[a] -= side * gap * 0.25 * firm
		p[c] -= side * gap * 0.25 * firm


## Altura do chão, contando as pontes. No rio, o que cai boia rente à superfície; com `bed`,
## a resposta é o leito, onde se pisa.
static func ground(at: Vector3, bed := false) -> float:
	if at.z < World.BANK_N or at.z > World.BANK_S:
		if at.z > Rio.north: # a tábua do trapiche passa por cima da água
			return maxf(Rio.deck(at), Relief.at(at.x, at.z))
		return Relief.at(at.x, at.z) + Road.dent(at.x, at.z)
	if absf(at.x - World.BRIDGE_X) < 1.95:
		return 0.03
	if absf(at.x - World.ROPE_X) < 1.05 and is_instance_valid(Game.world) and Game.world.rope_deployed:
		return 0.02 - 0.45 * maxf(0.0, 1.0 - ((at.z - 10.0) / 5.2) ** 2)
	var low := Relief.at(at.x, at.z) if Relief.grid else -1.35
	return low if bed else maxf(-1.10, low)


func _floor() -> void:
	var lying := maxf(0.0, -front().y) # frente para baixo
	var up_face := maxf(0.0, front().y) # frente para cima: a mochila fica por baixo
	for i in p.size():
		var r: float = RADIUS[i]
		if i <= HIP_R:
			r += _pack * up_face * (1.0 if i <= SH_R else 0.35) + 0.02 * lying
		var y := ground(p[i]) + minf(Raizes.at(p[i]), Raizes.WALL) + r # deita por cima da raiz baixa
		if p[i].y < y:
			var v := p[i] - _old[i]
			p[i].y = y
			# atrito: o pé de quem estava parado prende no chão enquanto o corpo tomba
			var grip := 0.55 if i >= AN_L and i <= AN_R and age < 0.45 and not _thrown else 0.10
			_old[i].x += v.x * grip
			_old[i].z += v.z * grip
			_old[i].y = p[i].y + minf(v.y, 0.0) * 0.12 # quase não quica


## Caixas, sacos, árvores e barracas: barra o ponto que atravessaria.
func _scenery(was: PackedVector3Array) -> void:
	if _space == null or age > 4.0 or not Engine.is_in_physics_frame():
		return
	for i: int in SOLID:
		var move := p[i] - was[i]
		if move.length_squared() < 0.000004:
			continue
		var r: float = RADIUS[i]
		var q := PhysicsRayQueryParameters3D.create(was[i], p[i] + move.normalized() * r, Game.L_WORLD)
		var hit := _space.intersect_ray(q)
		if hit and hit.position.y > ground(p[i]) + 0.06:
			p[i] = hit.position + hit.normal * r
			_old[i] = p[i] - (move - hit.normal * move.dot(hit.normal)) * 0.5
