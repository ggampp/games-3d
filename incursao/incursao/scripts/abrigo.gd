class_name Abrigo
extends RefCounted
## Lutar atrás de alguma coisa: caixa, sacos de areia, pedra, tronco caído ou árvore. Acha o lugar que
## tapa o tiro de quem ameaça, fica encolhido ali e só sai para atirar: por cima do que é baixo, pelo lado
## do que é alto. Quem protege de verdade é a física: a bala para no obstáculo, e ele quebra com os tiros.
const LOWEST := 0.80 ## mais baixo que isto não tapa nem quem está de joelhos
const OVER := 1.28 ## até aqui, em pé, atira-se por cima
const HUG := 0.48 ## do corpo à face do obstáculo
const RIGHT := 0.75 ## maior passo de lado para sair de trás

static var _turn := 0 ## uma busca por passo de física, para não pesar quando muitos procuram juntos

var who: Soldier
var spot := Vector3.INF ## onde se encolhe; INF: sem abrigo
var peek := Vector3.INF ## de onde atira
var low := false
var out := false ## fora do abrigo, atirando
var top := 0.0
var cover := Vector3.INF ## o registro em Game.covers
var exposto := 1.0 ## quanto cada espiada dura, em relação ao normal
var _t := 0.0
var _check := 0.0
var _going := false
var _saw := false ## nesta saída, viu em quem atirar
var _blind := 0 ## saídas seguidas sem ver ninguém
var _bad := Vector3.INF ## de trás deste não se vê o inimigo


func _init(s: Soldier) -> void:
	who = s


func has() -> bool:
	return spot != Vector3.INF


func drop() -> void:
	spot = Vector3.INF
	cover = Vector3.INF
	out = false


## Chegou e está encolhido.
func tucked() -> bool:
	return has() and not out and Game.flat_dist(spot, who.global_position) < (0.35 if low else 0.18) # atrás de um tronco, dois palmos já é fora


## Encolhido há tempo bastante para querer espiar.
func pronto() -> bool:
	return tucked() and _t <= 0.0


## Procura outro lugar, para não aparecer sempre no mesmo. Falso se não há, e fica onde está.
func troca(threat: Vector3, reach: float, mates: Array) -> bool:
	var old := _bad
	_bad = cover
	if seek(threat, who.global_position, reach, mates):
		return true
	_bad = old
	return false


# --- achar --------------------------------------------------------------------------------------

static func _hit(s: Soldier, from: Vector3, to: Vector3) -> Dictionary:
	return s.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Game.L_WORLD))


## Altura do que está na face `face`, olhando no rumo -n. INF: mais alto que um homem.
static func height(s: Soldier, face: Vector3, n: Vector3) -> float:
	var ground := Vehicle.height(face)
	var eye := Vector3(face.x, ground + 1.75, face.z)
	if _hit(s, eye + n * 0.3, eye - n * 0.25):
		return INF
	var hit := _hit(s, eye - n * 0.12, Vector3(face.x, ground - 0.2, face.z) - n * 0.12)
	return (hit.position as Vector3).y - ground if hit else 0.0


## O que o obstáculo em `c` (x, raio, z) oferece contra quem está em `threat`; vazio, nada.
static func offer(s: Soldier, c: Vector3, threat: Vector3) -> Dictionary:
	var p := Vector3(c.x, 0, c.z)
	p.y = Vehicle.height(p) + 0.5
	var away := (p - threat) * Vector3(1, 0, 1)
	away = away.normalized()
	var hit := _hit(s, p + away * (c.y + 1.4), p)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5:
		return {}
	var n := ((hit.normal as Vector3) * Vector3(1, 0, 1)).normalized()
	var face: Vector3 = hit.position
	var tall := height(s, face, n)
	if tall < LOWEST:
		return {}
	var at := face + n * HUG
	for i in 25: # raiz larga: encosta nela, e não no tronco
		if not Raizes.tight(at):
			break
		at += n * 0.1
	at.y = Vehicle.height(at)
	var eye := threat + Vector3.UP * 1.45
	var chest := threat + Vector3.UP * 1.25
	if tall <= OVER:
		if not _shut(s, eye, at) or not _walkable(at):
			return {}
		var open := _hit(s, at + Vector3.UP * 1.38, chest).is_empty()
		return {"spot": at, "peek": at, "low": true, "open": open, "top": tall}
	var right := away.cross(Vector3.UP)
	for k: float in [0.45, 0.60, 0.75, 1.1, 1.5, 1.9, 2.3]:
		if k > RIGHT and k > c.y + 0.8:
			break
		for side: float in [1.0, -1.0]:
			var to := at + right * side * k
			to.y = Vehicle.height(to)
			if Raizes.tight(to):
				continue
			if _hit(s, to + Vector3.UP * 1.38, chest) or _hit(s, at + Vector3.UP * 0.9, to + right * side * 0.3 + Vector3.UP * 0.9):
				continue
			var home := at if k <= RIGHT else to - right * side * 0.65 # coisa larga: encosta perto da quina
			if _shut(s, eye, home) and _walkable(home):
				return {"spot": home, "peek": to + right * side * 0.06, "low": false, "open": true, "top": tall}
	return {}


## Encolhido em `at`, o tiro de `eye` não chega?
static func _shut(s: Soldier, eye: Vector3, at: Vector3) -> bool:
	return not _hit(s, eye, at + Vector3.UP * 0.80).is_empty()


static func _walkable(at: Vector3) -> bool:
	return at.y > Relief.WATER - 0.1 and Game.flat_dist(Game.on_nav(at), at) < 0.55 if Relief.grid else true


## Procura abrigo contra `threat`, até `reach` metros de `center`. `close` puxa para perto do inimigo: quem
## persegue avança de abrigo em abrigo. Falso se não achou, ou se não é a vez dele de procurar.
func seek(threat: Vector3, center: Vector3, reach: float, mates: Array, close := 0.0, gap := 7.0) -> bool:
	var now := Engine.get_physics_frames()
	if _turn == now:
		return false
	_turn = now
	var here := who.global_position
	var list := []
	for c in Game.covers:
		var d := Vector2(c.x - center.x, c.z - center.z).length()
		if d > reach or c == _bad:
			continue
		var far := Vector2(c.x - threat.x, c.z - threat.z).length()
		if far < gap:
			continue
		var score := Vector2(c.x - here.x, c.z - here.z).length() + far * close
		if c == cover:
			score -= 1.5 # não troca à toa
		list.append([score, c])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := {}
	var best_s := INF
	for i in mini(7, list.size()):
		if best and list[i][0] > best_s:
			break
		var got := offer(who, list[i][1], threat)
		if got.is_empty():
			continue
		var s: float = list[i][0] + (0.0 if got.open and not Game.thicket(got.peek, threat) else 6.0) # de trás da folhagem não vê ninguém
		for m: Soldier in mates: # um por lugar
			if m != who and m.active() and (Game.flat_dist(m.global_position, got.spot) < 1.0 or m.shield and m.shield.has() and Game.flat_dist(m.shield.spot, got.spot) < 1.1):
				s += 20.0
				break
		if s < best_s:
			best_s = s
			best = got
			best.cover = list[i][1]
	if best.is_empty() or best_s > reach + 12.0:
		return false
	if best.cover != cover:
		out = false
		_t = randf_range(0.3, 0.8)
	spot = best.spot
	peek = best.peek
	low = best.low
	top = best.top
	cover = best.cover
	return true


# --- lutar ---------------------------------------------------------------------------------------

## Fim da rajada, ou levou tiro: volta a se encolher.
func duck(secs := -1.0) -> void:
	out = false
	_t = secs if secs > 0.0 else randf_range(0.7, 1.5)


## Um passo. `sees`: tem alguém à vista; `scared`, de 0 a 1, quanto o fogo contra ele o segura.
## Falso quando o abrigo já não serve: foi destruído ou o inimigo deu a volta.
func step(delta: float, threat: Vector3, sees: bool, scared: float) -> bool:
	if not has():
		return false
	_t -= delta
	_check -= delta
	if tucked():
		if _check <= 0.0:
			_check = 0.4
			if not _shut(who, threat + Vector3.UP * 1.45, who.global_position):
				drop()
				return false
		if _t <= 0.0 and who.reload_left <= 0.0 and scared < 0.6:
			out = true
			_saw = false
			_t = randf_range(1.8, 2.8) * exposto
			who.cooldown = maxf(who.cooldown, 0.30) # primeiro sai, depois atira
	elif out:
		_saw = _saw or sees
		if _t <= 0.0 or who.reload_left > 0.0 or scared > 0.8:
			_blind = 0 if _saw else _blind + 1
			if _blind >= 2:
				_blind = 0
				_bad = cover
				drop()
				return false
			duck()
	return true


## Para onde ir agora: até o lugar, pela malha; os últimos passos, retos.
func way() -> Vector3:
	var goal := peek if out else spot
	var d := (goal - who.global_position) * Vector3(1, 0, 1)
	if d.length() < (0.10 if _going else (0.30 if low or out else 0.17)): # parado, não fica se ajeitando em passinhos
		_going = false
		return Vector3.ZERO
	_going = true
	if d.length() < 1.5:
		return d.normalized() * clampf(d.length() * 3.0, 0.55, 1.0)
	return who._nav_dir(goal)
