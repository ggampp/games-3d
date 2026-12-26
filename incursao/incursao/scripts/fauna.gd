class_name Fauna
extends Node3D
## Os animais do mapa: onde nascem, onde podem pousar e andar, e o que os assusta.
## Bicho levantando voo entrega que há gente por perto, da equipe ou inimiga.

## espécie, quantos por grupo, onde ficam os grupos
const PACKS := [
	["sapo", 3, [Vector2(6, 15), Vector2(-40, 5)]],
	["esquilo", 1, [Vector2(-9, 84), Vector2(15, 60), Vector2(-14, 36), Vector2(24, -8), Vector2(-30, -26)]],
	["saira", 3, [Vector2(7, 80), Vector2(-9, 50), Vector2(6, -10)]],
	["sagui", 3, [Vector2(16, 48)]],
	["jaguatirica", 1, [Vector2(-34, 62)]],
	["quati", 4, [Vector2(14, 82), Vector2(-28, -8)]],
	["tatu", 1, [Vector2(-8, 70), Vector2(22, 28), Vector2(30, -52)]],
	["paca", 1, [Vector2(-16, 58), Vector2(20, 40), Vector2(-24, 22), Vector2(26, -20)]],
	["arara", 2, [Vector2(-10, 94), Vector2(20, 0)]],
	["tucano", 2, [Vector2(5, 62), Vector2(-20, -16)]],
	["galo", 2, [Vector2(-17, 78)]],
	["harpia", 1, [Vector2(5, 60)]],
	["mico", 3, [Vector2(-6, 88)]],
	["prego", 3, [Vector2(-14, 46)]],
	["cheiro", 5, [Vector2(20, 26)]],
	["bugio", 2, [Vector2(-32, 34)]],
]
const CELL := 4.0

var all: Array[Bicho] = []
var eye := Vector3.ZERO
var hush := 0.0 ## depois de tiro, a mata cala
var lek := Vector3.ZERO ## terreiro do galo-da-serra
var forest: Forest
var _limbs: Array[Dictionary] = [] ## galhos em que cabe um bicho: {pos, tree}
var _by_cell := {} ## célula de 6 m -> índices em _limbs
var _trunks := {} ## célula -> [Vector3(x, raio, z)]
var _low: Array[Vector3] = [] ## poleiros baixos: pedras, troncos caídos e moitas
var _solid: Array[int] = [] ## árvores da área de jogo
var _humans: Array = [] ## [posição, quanto chama a atenção]
var _tick := 0.0
var _river: AudioStreamPlayer3D


func setup(f: Forest) -> void:
	forest = f
	for c in Game.covers:
		var r: float = c.y
		for x in range(floori((c.x - r) / CELL), floori((c.x + r) / CELL) + 1):
			for z in range(floori((c.z - r) / CELL), floori((c.z + r) / CELL) + 1):
				var key := Vector2i(x, z)
				if not _trunks.has(key):
					_trunks[key] = []
				_trunks[key].append(c)
	_find_limbs()
	for r: Dictionary in Game.world.breaks.recs:
		if r.kind in ["pedra", "tronco"] and r.pos.y > -0.3 and Game.flat_dist(r.pos, World.CAMP) > 28.0:
			_low.append(r.pos + Vector3.UP * (0.86 * float((r.node as Node3D).scale.y)))
	for b in Game.bushes:
		if Game.flat_dist(Vector3(b.x, 0, b.z), World.CAMP) > 32.0:
			_low.append(Relief.on(Vector3(b.x, 0, b.z), 1.45))
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	for p: Array in PACKS:
		for at: Vector2 in p[2]:
			var group: Array[Bicho] = []
			for i: int in p[1]:
				var b := Bicho.new()
				add_child(b)
				b.setup(p[0], self, dice.randi())
				b.home = Relief.on(World.warp(at.x, at.y))
				b.position = b.home
				group.append(b)
				all.append(b)
			for b in group:
				b.group = group
			if p[0] == "galo":
				lek = clear_spot(World.warp(at.x, at.y), dice, 6.0)
				Game.world.crater(lek, 1.5) # terreiro limpo
				for i in group.size():
					group[i].home = lek + Vector3(-0.8 + i * 1.6, 0, 0.3 * i)
			elif p[0] == "sapo":
				for b in group:
					b.position = bank_point(b.home, dice, 3.0)
	_river = AudioStreamPlayer3D.new()
	_river.stream = load("res://sons/rio_1.ogg")
	_river.stream.loop = true
	_river.unit_size = 7.0
	_river.max_distance = 45.0
	_river.volume_db = -4.0
	add_child(_river)
	_river.play()


func _physics_process(delta: float) -> void:
	hush = maxf(0.0, hush - delta)
	Sfx.jungle(hush)
	if Game.camera:
		eye = Game.camera.eye()
	_river.global_position = Vector3(eye.x, Relief.WATER, clampf(eye.z, 6.5, 13.5))
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.15
	_humans.clear()
	for s: Soldier in Game.squad + Game.enemies:
		if not is_instance_valid(s) or not s.active():
			continue
		var v := s.velocity.length()
		_humans.append([s.global_position, (0.45 if s.crouching else 0.65 if v < 0.4 else 1.0 if v < 4.2 else 1.5)])


## Barulho de tiro ou explosão: cala a mata e espanta quem está perto.
func startle(pos: Vector3, radius: float) -> void:
	hush = maxf(hush, 7.0 if radius < 50.0 else 14.0)
	for b in all:
		if b.global_position.distance_to(pos) < radius * 0.85:
			b.scare(pos, b.dice.randf_range(5.0, 9.0))


func nearest_human(at: Vector3, reach: float) -> Vector3:
	for h: Array in _humans:
		if at.distance_to(h[0]) < reach * float(h[1]):
			return h[0]
	return Vector3.INF


## Bicho de chão que a jaguatirica caçaria.
func prey(at: Vector3, reach: float) -> Bicho:
	var best: Bicho = null
	for b in all:
		if b.kind in ["paca", "quati", "tatu"] and b.alarm <= 0.0:
			var d := Game.flat_dist(b.position, at)
			if d < reach:
				reach = d
				best = b
	return best


# --- árvores ----------------------------------------------------------------------------

## Pontos altos dos galhos grossos de cada árvore, tirados da malha da casca.
func _find_limbs() -> void:
	var local := {}
	for kind: String in forest.species:
		var pts: Array[Vector3] = []
		var s: Dictionary = forest.species[kind]
		if s.has("cut"):
			var a := (s.casca as Mesh).surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in v.size():
				if n[i].y > 0.75 and v[i].y > 0.26 and v[i].y < 0.56 and Vector2(v[i].x, v[i].z).length() > 0.05:
					if pts.all(func(p: Vector3) -> bool: return p.distance_to(v[i]) > 0.075):
						pts.append(v[i])
		local[kind] = pts
	for i in forest._x.size():
		var o := forest._trunk[i].origin
		if absf(o.x) > 66.0 or absf(o.z) > 106.0:
			continue
		_solid.append(i)
		for p: Vector3 in local[forest._kind[i]]:
			var at := forest._trunk[i] * p
			var key := Vector2i(floori(at.x / 6.0), floori(at.z / 6.0))
			if not _by_cell.has(key):
				_by_cell[key] = []
			_by_cell[key].append(_limbs.size())
			_limbs.append({"pos": at, "tree": i})


func gone(i: int) -> bool: # -2 é poleiro fora de árvore
	return i != -2 and (i < 0 or forest._gone[i] == 1)


func _near_limbs(at: Vector3, reach: float) -> Array:
	var out := []
	for x in range(floori((at.x - reach) / 6.0), floori((at.x + reach) / 6.0) + 1):
		for z in range(floori((at.z - reach) / 6.0), floori((at.z + reach) / 6.0) + 1):
			for i: int in _by_cell.get(Vector2i(x, z), []):
				if not gone(_limbs[i].tree):
					out.append(_limbs[i])
	return out


## Um galho qualquer a até `reach` metros.
func limb(at: Vector3, dice: RandomNumberGenerator, reach: float) -> Dictionary:
	var list := _near_limbs(at, reach)
	return list[dice.randi() % list.size()] if list else {}


## O próximo galho de quem salta: perto, e de preferência na direção `pull`.
func next_limb(at: Vector3, pull: Vector3, dice: RandomNumberGenerator) -> Dictionary:
	var best := {}
	var top := -INF
	for l: Dictionary in _near_limbs(at, 7.0):
		var d: Vector3 = l.pos - at
		var far := d.length()
		if far < 0.7 or far > 7.0 or absf(d.y) > 3.5:
			continue
		var score := d.normalized().dot(pull) * 2.0 - far * 0.22 + dice.randf() * 1.4
		if score > top:
			top = score
			best = l
	return best


## Poleiro de ave: a saíra gosta de pedra, tronco caído e moita; a arara, do alto das palmeiras; as outras, de galho.
func perch(at: Vector3, dice: RandomNumberGenerator, reach: float, kind: String) -> Dictionary:
	if kind == "saira" and dice.randf() < 0.85:
		var near := _low.filter(func(p: Vector3) -> bool: return Game.flat_dist(p, at) < reach)
		if near:
			return {"pos": near[dice.randi() % near.size()] + Vector3(dice.randf_range(-0.35, 0.35), 0, dice.randf_range(-0.35, 0.35)), "tree": -2}
	if kind == "arara" or dice.randf() < 0.25:
		for n in 120:
			var i := _solid[dice.randi() % _solid.size()]
			var o := forest._trunk[i].origin
			if kind == "arara" and n < 80 and forest._kind[i] != "palmeira":
				continue
			if not gone(i) and Vector2(o.x - at.x, o.z - at.z).length() < reach and forest._kind[i] != "bambu":
				return {"pos": crown_top(i) + Vector3(dice.randf_range(-0.5, 0.5), 0, dice.randf_range(-0.5, 0.5)), "tree": i}
	return limb(at, dice, reach)


func crown_top(i: int) -> Vector3:
	var kind := forest._kind[i]
	if forest.species[kind].has("cut"):
		return forest._trunk[i] * Vector3(0, 0.955, 0)
	return forest._crown[i].origin + Vector3.UP * (0.35 if kind == "palmeira" else 0.9)


func tall_tree(at: Vector3, dice: RandomNumberGenerator) -> int:
	var best := -1
	var top := 0.0
	for n in 60:
		var i := _solid[dice.randi() % _solid.size()]
		var p := crown_top(i)
		if not gone(i) and Game.flat_dist(p, at) < 40.0 and p.y > top:
			top = p.y
			best = i
	return best


func near_tree(at: Vector3, dice: RandomNumberGenerator, reach: float) -> int:
	var list := _solid.filter(func(i: int) -> bool: return not gone(i) and forest._kind[i] != "bambu" and Game.flat_dist(forest._trunk[i].origin, at) < reach)
	return list[dice.randi() % list.size()] if list else -1


func foot(i: int) -> Vector3:
	return Relief.on(forest._trunk[i].origin)


func trunk_radius(i: int, high: float) -> float:
	var xf := forest._trunk[i]
	return Game.world.breaks._radius(forest._kind[i], clampf(high / xf.basis.y.length(), 0.0, 1.0)) * xf.basis.x.length()


func trunk_point(i: int, side: float, high: float) -> Vector3:
	var o := forest._trunk[i].origin
	return o + Vector3(cos(side), 0, sin(side)) * trunk_radius(i, high) + Vector3.UP * high


# --- chão -------------------------------------------------------------------------------

func open_at(p: Vector3, gap := 0.2) -> bool:
	if absf(p.x) > 66.0 or p.z > 104.0 or p.z < -106.0 or absf(p.z - 10.0) < 6.0 or Game.flat_dist(p, World.CAMP) < 21.0:
		return false
	for c: Vector3 in _trunks.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		if Vector2(c.x - p.x, c.z - p.z).length() < c.y + gap:
			return false
	return true


## Direção livre mais próxima da desejada; zero se está cercado.
func steer(p: Vector3, dir: Vector2, ahead: float) -> Vector2:
	for a: float in [0.0, 0.4, -0.4, 0.85, -0.85, 1.4, -1.4, 2.1, -2.1]:
		var d := dir.rotated(a)
		if open_at(p + Vector3(d.x, 0, d.y) * ahead):
			return d
	return Vector2.ZERO


func clear_spot(at: Vector3, dice: RandomNumberGenerator, reach: float) -> Vector3:
	for n in 60:
		var a := dice.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * dice.randf() * (reach + n * 0.1)
		if open_at(p, 0.5):
			return p
	return at


## Barro molhado na beira do rio, logo acima da água.
func bank_point(at: Vector3, dice: RandomNumberGenerator, reach := 2.0) -> Vector3:
	var side := 1.0 if at.z >= 10.0 else -1.0
	var x := clampf(at.x + dice.randf_range(-reach, reach), -64.0, 64.0)
	var z := 10.0 + side * 6.4
	while absf(z - 10.0) > 1.5 and Relief.at(x, z) > Relief.WATER + dice.randf_range(0.05, 0.30):
		z -= side * 0.08
	return Relief.on(Vector3(x, 0, z))
