class_name Travessia
extends RefCounted
## Pular, passar por cima com a mão e escalar. Olha o que há no caminho com a física do jogo, decide o
## gesto pela altura e conduz o corpo enquanto ele dura. O desenho do gesto está em corpo/passar.gd e no
## banco de capturas ("Pular"); as medidas de cada um, em ../../poc-motion-matching/DESENVOLVIMENTO.md.
##   até 0,62 m: pula; até 1,20 m: uma mão no topo; até 2,15 m: escala; acima, ou grosso demais: não passa.
const Passar = preload("res://scripts/corpo/passar.gd")
const Motion = preload("res://scripts/corpo/movimento.gd")
const HOP := 0.62
const REACH := 0.25 ## folga do corpo além da borda do que ele salta
const WAIT := 60 ## passos esperando o lugar certo depois do comando

var who: Soldier
var jump := -1 ## relógio do salto, em passos; -1 é ninguém pulando
var fast := false
var high := false
var cross: Passar ## passando com as mãos
var ended: Passar ## acabou neste passo: a captura continua da pose em que ele chegou
var pending := 0
var toward := Vector3.ZERO ## enquanto espera, para onde vai (velocidade); zero deixa o comando valer
var still := false ## saltando parado: agacha no lugar e só no fim empurra
var thing := {} ## o obstáculo da vez: ver `scan`
var course := Vector3.ZERO ## rumo escolhido por quem não segue o teclado
var _from_y := 0.0
var _to_y := 0.0
var _over: PhysicsBody3D ## o que está debaixo dele no ar não o segura


func _init(s: Soldier) -> void:
	who = s


## No meio de um gesto: não mira, não atira, não interage.
func busy() -> bool:
	return cross != null or jump >= 0


func in_air() -> bool:
	return jump >= Motion.PREP[fast] and jump < Motion.PREP[fast] + Motion.AIR[high]


## Pede para passar. `along` é o rumo de quem é conduzido pela IA; o jogador vai para onde está indo.
func ask(along := Vector3.ZERO) -> void:
	if busy() or pending > 0 or who.pace == null or not who.active() or who.mount or who.rising() or who.wade > 0.1:
		return
	pending = WAIT
	course = along
	thing = {}


func cancel() -> void:
	pending = 0
	toward = Vector3.ZERO
	jump = -1
	_land_on(null)
	if cross:
		cross = null
		who.rig.crossing = null


## Um passo; verdadeiro quando é daqui que sai a posição do soldado.
func step(want: Vector3, delta: float) -> bool:
	toward = Vector3.ZERO
	if not who.active() or who.mount:
		if busy() or pending:
			cancel()
		return false
	if cross:
		return _ride(delta)
	if who.wade > 0.1 or who.rising():
		pending = 0
	if pending > 0 and jump < 0:
		_try(want)
		if cross:
			return _ride(delta)
	return jump >= 0 and _hop(want, delta)


# --- o que há no caminho -------------------------------------------------------------------

func _ray(from: Vector3, to: Vector3, mask := Game.L_WORLD) -> Dictionary:
	return who.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


func _empty(size: Vector3, xf: Transform3D, but: PhysicsBody3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	q.shape = box
	q.transform = xf
	q.collision_mask = Game.L_WORLD | Game.L_BARRIER | Game.L_ROOT
	q.exclude = [but.get_rid()] as Array[RID]
	return who.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## O obstáculo mais perto no rumo `dir`, até `reach` metros. Vazio: caminho livre. Com `no`, não dá para
## passar, e ali diz por quê. Senão: at (chão no meio dele), n (rumo da passagem), half, top e gap (até o meio).
func scan(dir: Vector3, reach: float) -> Dictionary:
	var here := who.global_position
	var right := dir.cross(Vector3.UP)
	var hit := {}
	var near := INF
	for side: float in [0.0, -0.24, 0.24]:
		var from := here + right * side + Vector3.UP * 0.38
		var h := _ray(from, from + dir * reach)
		if h and absf((h.normal as Vector3).y) < 0.5 and from.distance_to(h.position) < near: # ladeira não conta
			near = from.distance_to(h.position)
			hit = h
	if hit.is_empty():
		return {}
	var body := hit.collider as PhysicsBody3D
	var cs: CollisionShape3D = null
	if body and body.get_child_count() > 0:
		cs = body.get_child(0) as CollisionShape3D
	if cs == null or cs.shape is not BoxShape3D or body.has_meta("frouxo"): # tronco de árvore, lona, veículo
		return {"no": "forma", "gap": near}
	var xf := cs.global_transform
	var size: Vector3 = (cs.shape as BoxShape3D).size
	var local: Vector3 = xf.basis.inverse() * (hit.normal as Vector3)
	var side_on := absf(local.x) > absf(local.z)
	var n: Vector3 = (xf.basis.x if side_on else xf.basis.z) * Vector3(1, 0, 1)
	n = n.normalized() * (-signf(local.x) if side_on else -signf(local.z))
	var half: float = (size.x if side_on else size.z) * 0.5
	var wide: float = (size.z if side_on else size.x) * 0.5
	var across := n.cross(Vector3.UP)
	var off := (here - xf.origin).dot(across) # passa por onde está, mas com o corpo inteiro em cima dele
	var gap := (xf.origin - here).dot(n)
	off += dir.dot(across) / maxf(0.3, dir.dot(n)) * maxf(0.0, gap - half - 0.9)
	var lane := clampf(off, minf(0.0, 0.34 - wide), maxf(0.0, wide - 0.34))
	var out := {"n": n, "half": half, "gap": gap, "body": body, "face": near}
	if n.dot(dir) < 0.5 or absf(off - lane) > 0.42:
		out.no = "de lado"
		return out
	var at := xf.origin + across * lane
	at.y = Vehicle.height(at)
	out.at = at
	out.top = xf.origin.y + size.y * 0.5 - at.y
	if out.top > Passar.TALLEST or out.top > HOP and half > Passar.THICK or half > 1.0:
		out.no = "alto" if out.top > Passar.TALLEST else "largo"
		return out
	var turn := Basis(Vector3.UP, atan2(-n.x, -n.z))
	var above: Vector3 = at + Vector3.UP * (out.top + 0.62)
	var past: Vector3 = at + n * (half + 0.85)
	past.y = Vehicle.height(past)
	if past.y - at.y < -1.2 or past.y - at.y > 0.5 or not _empty(Vector3(0.5, 0.9, half * 2.0 + 0.3), Transform3D(turn, above), body) \
			or not _empty(Vector3(0.6, 1.2, 1.0), Transform3D(turn, past + Vector3.UP * 0.95), body):
		out.no = "sem espaço"
	return out


# --- decidir -----------------------------------------------------------------------------------

func _try(want: Vector3) -> void:
	pending -= 1
	var v := who.velocity * Vector3(1, 0, 1)
	var walk: float = who.pace.body.walk
	var run: float = who.pace.body.run
	var dir := course
	if dir == Vector3.ZERO:
		dir = want.normalized() if want.length() > 0.3 else (v.normalized() if v.length() > 0.8 else -who.global_basis.z)
	var had := not thing.is_empty()
	var pace := maxf(v.length(), want.length())
	thing = scan(dir, maxf(pace, walk) * 1.0 + 0.9)
	if thing.is_empty() or thing.has("no") and thing.get("face", thing.gap) > maxf(pace, walk) * 0.70 + 0.4:
		if had or course != Vector3.ZERO: # desviou: desiste
			pending = 0
			return
		_begin(maxf(pace, walk) > (walk + run) * 0.5 - 0.15, false, 0)
		return
	if thing.has("no"):
		pending = 0
		return
	var speed := maxf(v.length(), want.length())
	still = false
	var close: bool = v.length() < 1.2 and thing.gap < thing.half + 1.0
	if thing.top < 0.5 and close: # encostado, sem correr antes
		if (-who.global_basis.z).dot(thing.n) > 0.86:
			_begin(false, true, 0)
			still = true
		else:
			toward = thing.n * 0.2
		return
	if thing.top <= HOP and not close:
		speed = maxf(speed, walk)
		fast = speed > (walk + run) * 0.5 - 0.15
		var need: float = 2.0 * (thing.half + REACH) * 1.08
		high = clears(false, thing.top, speed) < need * 1.2
		if clears(high, thing.top, speed) >= need:
			toward = thing.n * speed if want.length() < 0.3 or course else Vector3.ZERO
			var ticks: float = thing.gap / speed * 60.0 - Motion.AIR[high] * 0.5
			if ticks > Motion.PREP[fast]:
				return
			if ticks < 3.0: # em cima da hora: melhor parar do que bater
				pending = 0
				return
			_begin(fast, high, Motion.PREP[fast] - int(ticks))
			return
		if thing.top < 0.55:
			pending = 0
			return
	_hands(want, v)


## Metros que o corpo percorre acima de `top` à velocidade `speed`.
static func clears(tall: bool, top: float, speed: float) -> float:
	var peak := Motion.arc(tall, Motion.AIR[tall] * 0.5)
	return 0.0 if peak <= top else 2.0 * sqrt(2.0 * (peak - top) / Soldier.GRAVITY) * speed


## Com as mãos: chega de frente e só então começa.
func _hands(want: Vector3, v: Vector3) -> void:
	var n: Vector3 = thing.n
	var speed := maxf(0.0, v.dot(n))
	var start := maxf(Passar.reach(thing.top, thing.half, speed), thing.half + 0.42)
	var straight := (-who.global_basis.z).dot(n) > 0.86
	if thing.gap > start or not straight:
		if want.length() < 0.3 or course != Vector3.ZERO or thing.gap < start + 0.6:
			var pace := maxf(want.length(), 1.7)
			toward = n * (pace if thing.gap > start else 0.2)
		return
	pending = 0
	toward = Vector3.ZERO
	var at: Vector3 = thing.at
	var past: Vector3 = at + n * (thing.half + 0.8)
	var was := who.global_transform.orthonormalized()
	was.origin.y = Vehicle.height(was.origin)
	cross = Passar.new(Transform3D(Basis(Vector3.UP, atan2(-n.x, -n.z)), at), thing.top, thing.half, thing.gap, speed, Vehicle.height(past) - at.y, who.pace.body.build)
	cross.moved = cross.root(1).affine_inverse() * was
	who.reload_left = 0.0 # a recarga se perde: as duas mãos têm mais o que fazer
	who.crossed(thing)


# --- conduzir ------------------------------------------------------------------------------------

func _ride(delta: float) -> bool:
	cross.tick += 1
	who.aiming = false
	who.crouching = false
	var to := cross.root(cross.tick)
	cross.placed = to
	who.velocity = (to.origin - who.global_position) * Vector3(1, 0, 1) / delta
	who.global_transform = to
	if cross.tick >= cross.ticks:
		who.velocity = to.basis * Vector3(0, 0, -cross.leave)
		who.global_position.y = Vehicle.height(to.origin) + 0.01
		ended = cross
		cross = null
		who.landed(0.5)
	return true


func _begin(quick: bool, tall: bool, at: int) -> void:
	pending = 0
	still = false
	fast = quick
	high = tall
	jump = at
	if not thing.is_empty():
		_land_on(thing.body)


func _land_on(body: PhysicsBody3D) -> void:
	if is_instance_valid(_over):
		who.remove_collision_exception_with(_over)
	_over = body
	if body:
		who.add_collision_exception_with(body)


## Impulso, voo e pouso. No pouso quem manda já é o comando.
func _hop(want: Vector3, delta: float) -> bool:
	who.aiming = false
	who.crouching = false
	var prep: int = Motion.PREP[fast]
	var air: int = Motion.AIR[high]
	if in_air():
		var k := jump - prep + 1
		var y := lerpf(_from_y, _to_y, float(k) / air) + Motion.arc(high, k)
		who.velocity.y = (y - who.global_position.y) / delta
		who.floor_snap_length = 0.0
		who.move_and_slide()
		jump += 1
		if jump >= prep + air:
			who.floor_snap_length = 0.3
			who.velocity.y = 0.0
			_land_on(null)
			who.landed(1.0)
		return true
	jump += 1
	if jump > prep:
		if jump >= prep + air + Motion.LAND[fast]:
			jump = -1
		return false
	# o impulso não perde velocidade
	var v := who.velocity * Vector3(1, 0, 1)
	var push := v.normalized() if v.length() > 0.5 else (want.normalized() if want.length() > 0.3 else -who.global_basis.z)
	var go := push * maxf(v.length(), who.pace.body.run if fast else who.pace.body.walk)
	if still and jump < prep - 4:
		v *= 0.8
	else:
		v = v.lerp(go, 0.5 if still else 0.25).lerp(go, Motion.PUSH)
	who.velocity = Vector3(v.x, 0.0 if who.is_on_floor() else who.velocity.y - Soldier.GRAVITY * delta, v.z)
	who.move_and_slide()
	if jump == prep:
		_from_y = who.global_position.y
		_to_y = _from_y
		var spot := who.global_position + v * (air / 60.0)
		var hit := _ray(spot + Vector3.UP * 1.2, spot - Vector3.UP * 2.5)
		if hit and hit.collider != _over:
			_to_y = (hit.position as Vector3).y
	return true
