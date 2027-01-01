class_name RioMundo
extends Node3D
## O que há no rio navegável de uma fase: trapiches e balsa, lanchas da equipe e dos bandidos, troncos à deriva, barreiras
## e barcos de pesca. World o cria quando o traçado tem a chave "rio"; a geometria do rio está em Rio.

const POOL := 3 ## lanchas prontas e escondidas: montar uma no meio da fuga engasga
const CROWD := 3 ## perseguindo ao mesmo tempo

var world: World
var ours: Boat ## a da equipe
var pool: Array[Boat] = []
var _floats: Array = [] ## [nó, x, z, rumo, balanço] do que boia
var _pack: Array[Boat] = [] ## as que estão na água


func build(w: World) -> void:
	world = w
	for id: String in Rio.ports:
		var p: Dictionary = Rio.ports[id]
		if p.raft:
			world._campo("flutuante", _at(p.head), atan2(-p.side.y, p.side.x))
		else: # na ficha, o rio fica para -Z
			world._campo("trapiche", _at(p.shore), p.yaw)
	for t: Array in Rio.things:
		var at: Vector3 = _at(t[1])
		match t[0]:
			"tronqueira", "boias", "flutuante":
				world._campo(t[0], at, t[2])
			"barreira":
				world._campo("barreira", at, t[2])
				Rio.add_deck(at, t[2], Vector2(2.6, 1.7), Relief.WATER + 0.545)
			"balseiro":
				var n := world._prop("balseiro", at + Vector3.DOWN * 0.42, t[2])
				n.rotation += Vector3(0.10 * sin(at.x), 0, 0.10 * cos(at.z)) # cada um assentou de um jeito
				var m: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
				m.material_override = world.lenho(m)
				m.visibility_range_end = 190.0
				var s := BoxShape3D.new()
				s.size = Vector3(6.2, 1.9, 5.6)
				var rec := world.breaks.add("tronco", world._collider(s, at, t[2], Game.L_WORLD, true), at, 3.0, {"node": n, "model": "balseiro"})
				rec.hp = INF # bala e granada não desmancham
			"tombada":
				var out := Vector2(sin(t[2]), cos(t[2]))
				world.beira.tomba(t[1] + out * 4.6, t[1] - out * 5.0, 0.35, Relief.WATER + 0.12)
			"pesqueiro", "canoa":
				_moor(t[0], at, t[2])
	if world.mission.has("barco"):
		var kind: String = world.mission.get("lancha", "patrulha")
		var id := "sul" if world.mission.barco != "fuga" else "norte"
		var b := Rio.berth(id, Boat.HULLS[kind].beam, Vector2(0, -1) if id == "sul" else Vector2(0, 1))
		ours = _boat(kind)
		ours.position = b[0]
		ours._yaw = b[1]
		ours.rotation.y = b[1]
		Game.vehicles.append(ours)
	for i in POOL:
		var e := _boat("inimiga")
		e.visible = false
		e.process_mode = Node.PROCESS_MODE_DISABLED
		pool.append(e)


func _boat(kind: String) -> Boat:
	var b := Boat.new()
	b.setup(kind, Vector3.ZERO, 0.0)
	world.add_child(b)
	return b


func _at(p: Vector2) -> Vector3:
	return Vector3(p.x, Relief.WATER, p.y)


## Barco de pesca fundeado: só balança. O casco segura quem bate nele.
func _moor(kind: String, at: Vector3, yaw: float) -> void:
	var n := Boat.look(kind)
	n.position = at
	n.rotation.y = yaw
	world.add_child(n)
	_floats.append([n, at.x, at.z, yaw, 1.0 if kind == "canoa" else 0.5])
	var s := BoxShape3D.new()
	s.size = Vector3(1.3, 1.1, 6.0) if kind == "canoa" else Vector3(3.4, 3.2, 11.0)
	world._collider(s, at + Vector3.UP * s.size.y * 0.35, yaw, Game.L_WORLD, true)


## Nas fases em que se chega pelo rio, a equipe já está a bordo: o Líder no leme, o Pesado na metralhadora.
func settle_team() -> void:
	if ours == null or world.mission.barco == "fuga":
		return
	var line := Game.squad.duplicate()
	line.sort_custom(func(a: Operative, b: Operative) -> bool: return ["lider", "pesado", "batedora"].find(a.id) < ["lider", "pesado", "batedora"].find(b.id))
	for i in 3:
		ours.mount(line[i], i, true)


# --- a guarnição do rio ---------------------------------------------------------------

## Patrulhas nas fases em que se chega pelo rio, e quem guarda as barreiras.
func garrison() -> void:
	var m := world.mission
	for beat: Array in m.get("patrulhas", []): # de onde a onde do curso (0 sul, 1 norte)
		if pool.is_empty():
			break
		var a: float = beat[0] * (Rio.line.size() - 1)
		var b: float = beat[1] * (Rio.line.size() - 1)
		var i := lerpf(a, b, world.rng.randf_range(0.35, 0.85))
		var boat := send(i, 1.0, Boat.Duty.PATROL, 3)
		if boat:
			boat.beat = Vector2(a, b)
	for t: Array in Rio.things:
		if t[0] == "barreira":
			for spot: Vector2 in [Vector2(-1.3, 0.6), Vector2(1.5, 0.2)]:
				var at := _at(t[1]) + Vector3(spot.x, 0, spot.y).rotated(Vector3.UP, t[2])
				at.y = Relief.WATER + 0.56
				var e := world.spawn_enemy(at, [at] as Array[Vector3], world._draw_gun())
				e.rooted = true
				e._base_yaw = t[2] + PI
				e.rotation.y = e._base_yaw


## Põe na água uma lancha com `n` homens no ponto `i` do curso, no rumo `way` (1 norte, -1 sul).
func send(i: float, way: float, duty: Boat.Duty, n: int) -> Boat:
	if pool.is_empty():
		return null
	var b: Boat = pool.pop_back()
	var h := Rio.heading(i) * way
	var at := Rio.along(i)
	b.visible = true
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.launch(Vector3(at.x, 0, at.y), atan2(-h.x, -h.y), duty)
	Game.vehicles.append(b)
	_pack.append(b)
	for k in mini(n, b.seats.size()):
		var e := world.spawn_enemy(b.seat_xf(k).origin, [World.CAMP] as Array[Vector3], world._draw_gun())
		e.hunter = duty == Boat.Duty.CHASE
		if e.hunter:
			e.alert(Game.player.global_position)
		b.mount(e, k, true)
	return b


## Lanchas atrás da equipe: por trás, onde uma curva as esconde, e às vezes pela frente. Devolve quantos homens vieram.
func chase(n: int, turn: int) -> int:
	tidy()
	var me := Rio.near(Vector2(Game.player.global_position.x, Game.player.global_position.z))
	if me.x > 70.0:
		return 0
	var busy := _pack.filter(func(b: Boat) -> bool: return not b.sunk and b.hostile()).size()
	var way := -1.0 if Boat.harbor() == "sul" else 1.0 # para onde a equipe vai
	var came := 0
	var boats := clampi(ceili(n / 4.0), 1, 2)
	for k in boats:
		if busy + k >= CROWD or pool.is_empty():
			break
		var front: bool = turn % 3 == 2 and k == 0
		var from := -1.0
		for back in range(70, 190, 8):
			var i := me.y - way * back / Rio.STEP * (-1.0 if front else 1.0)
			if i < 2.0 or i > Rio.line.size() - 3:
				break
			var p := Rio.along(i)
			if world.unseen(Vector3(p.x, Relief.WATER + 0.6, p.y), 62.0):
				from = i - way * k * 4.0
				break
		if from < 0.0:
			continue
		var crew := clampi(n - came, 2, 3)
		if send(clampf(from, 2.0, Rio.line.size() - 3.0), -way if front else way, Boat.Duty.CHASE, crew):
			came += crew
	return came


## Lancha vazia, afundada ou perdida lá atrás volta para a reserva.
func tidy() -> void:
	for b: Boat in _pack.duplicate():
		if not is_instance_valid(b) or b.sunk:
			_pack.erase(b)
			if pool.size() < POOL:
				_refill()
			continue
		var lost := world.unseen(b.global_position + Vector3.UP, 150.0)
		if lost and b.duty != Boat.Duty.PATROL or b.crew().is_empty() and world.unseen(b.global_position + Vector3.UP, 60.0):
			for s in b.crew():
				Game.enemies.erase(s)
				s.queue_free()
			for i in b.seats.size():
				b.seats[i] = null
			_pack.erase(b)
			Game.vehicles.erase(b)
			b.visible = false
			b.process_mode = Node.PROCESS_MODE_DISABLED
			pool.append(b)


## Outra lancha para a reserva, feita com calma: uma de cada vez.
func _refill() -> void:
	var e := _boat("inimiga")
	e.visible = false
	e.process_mode = Node.PROCESS_MODE_DISABLED
	pool.append(e)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for f: Array in _floats:
		var n: Node3D = f[0]
		var a := Rio.wave(f[1], f[2] + 2.0, t)
		var b := Rio.wave(f[1] + 1.0, f[2] - 2.0, t)
		n.position.y = Relief.WATER + (a + b) * 0.5
		n.rotation = Vector3((a - b) * 0.25, f[3] + 0.02 * sin(t * 0.21), (a + b) * 0.9 * f[4])
	if world.wide_water == null or Game.camera == null:
		return
	# onde há casco, não há água: os quatro mais perto da câmera
	var eye := Game.camera.eye()
	var near: Array = []
	for v in Game.vehicles:
		if v is Boat and v.visible:
			near.append([v.global_position - v.forward() * float(v.spec.long) * 0.085, v.forward(), Vector2(float(v.spec.long) * 0.405, float(v.spec.beam) * 0.88)]) # a proa sai da água
	for f: Array in _floats:
		var n: Node3D = f[0]
		var small: bool = f[4] > 0.9
		near.append([n.global_position + n.global_basis.z * (0.45 if small else 0.95), -n.global_basis.z, Vector2(2.4, 0.56) if small else Vector2(4.4, 1.5)])
	near.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_squared_to(eye) < (b[0] as Vector3).distance_squared_to(eye))
	var at := PackedVector4Array()
	var size := PackedVector2Array()
	for i in 4:
		if i < near.size():
			at.append(Vector4(near[i][0].x, near[i][0].z, near[i][1].x, near[i][1].z))
			size.append(near[i][2])
		else:
			at.append(Vector4(0, -9999, 0, 1))
			size.append(Vector2(0.01, 0.01))
	world.wide_water.set_shader_parameter("cascos", at)
	world.wide_water.set_shader_parameter("medidas", size)
