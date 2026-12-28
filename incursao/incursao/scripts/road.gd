class_name Road
extends RefCounted
## A trilha de terra dos veículos, aberta no mato por quem invadiu a área: serpenteia, tem dois sulcos
## fundos, buracos, atoleiros, valetas que a chuva abriu de través, calombos e raízes. O relevo (Relief) tem um ponto por metro e não guarda nada disso; aqui
## está o que falta, `dent`, somado a ele por tudo que toca o chão (Ragdoll.ground).

const RUT := 0.63 ## do meio da trilha ao meio do sulco: a bitola do jipe
const WIDE := 2.9 ## até onde vai a malha própria, para cada lado
const OPEN := 1.9 ## daqui para dentro o chão comum dá lugar a ela
const CELL := 4.0
const STEP := 0.5 ## metros entre duas fileiras da malha
const COLS := [-2.9, -2.45, -2.05, -1.70, -1.40, -1.15, -0.98, -0.84, -0.72, -0.60, -0.48, -0.34, -0.17, 0.0, 0.17, 0.34, 0.48, 0.60, 0.72, 0.84, 0.98, 1.15, 1.40, 1.70, 2.05, 2.45, 2.9]
const FINE := 4 ## pontos por metro da máscara do capim

static var line := PackedVector2Array() ## o meio da trilha, um ponto a cada STEP
static var pits: Array[Dictionary] = [] ## buracos: at, dir, r, deep e level, a altura da água (-99 seco)
static var roots: Array[Dictionary] = [] ## raízes que atravessam a trilha: at, side, deep (negativo)
static var _cells := {} ## quadrado do mapa -> buracos dali
static var _bumps := FastNoiseLite.new()


static func clear() -> void:
	line = PackedVector2Array()
	pits = []
	roots = []
	_cells = {}


## Trilha de verdade não é traçada: vai desviando de árvore. Arredonda as quinas e serpenteia, menos nas pontas.
static func wind(marks: Array, dice_seed: int) -> Array:
	_bumps.seed = 31 + dice_seed
	_bumps.frequency = 1.0
	_bumps.fractal_octaves = 2
	var out := []
	var total := 0.0
	for i in marks.size() - 1:
		total += (marks[i] as Vector2).distance_to(marks[i + 1])
	var s := 0.0
	for i in marks.size() - 1:
		var a: Vector2 = marks[i]
		var b: Vector2 = marks[i + 1]
		var before: Vector2 = marks[maxi(0, i - 1)]
		var after: Vector2 = marks[mini(marks.size() - 1, i + 2)]
		var n := maxi(1, roundi(a.distance_to(b) / 5.0))
		for k in n:
			var u := float(k) / n
			var p := a.cubic_interpolate(b, before, after, u)
			var d := (a.cubic_interpolate(b, before, after, u + 0.05) - p).normalized()
			var at := s + a.distance_to(b) * u
			var free := smoothstep(6.0, 40.0, at) * smoothstep(6.0, 40.0, total - at)
			out.append(p + Vector2(-d.y, d.x) * free * (2.3 * _bumps.get_noise_2d(at / 34.0, 3.0) + 0.7 * _bumps.get_noise_2d(at / 13.0, 9.0)))
		s += a.distance_to(b)
	out.append(marks[-1])
	return out


## Marca o meio da trilha e sorteia os buracos.
static func lay(road: Array, dice_seed: int) -> void:
	var left := 0.0
	for i in road.size() - 1:
		var a: Vector2 = road[i]
		var b: Vector2 = road[i + 1]
		var far := a.distance_to(b)
		while left < far:
			line.append(a.lerp(b, left / far))
			left += STEP
		left -= far
	var dice := RandomNumberGenerator.new()
	dice.seed = 33 + dice_seed
	var i := int(10.0 / STEP)
	var next_mire := dice.randf_range(40.0, 70.0)
	var next_wash := dice.randf_range(18.0, 34.0)
	while i < line.size() - int(14.0 / STEP):
		var d := (line[i + 1] - line[i - 1]).normalized()
		var side := Vector2(-d.y, d.x)
		if i * STEP > next_mire: # atoleiro: os dois sulcos viram uma vala, por uns dez metros
			next_mire = i * STEP + dice.randf_range(75.0, 130.0)
			var long := dice.randi_range(4, 7)
			for k in long:
				var j := mini(i + int(k * 1.9 / STEP), line.size() - 3)
				var e := (line[j + 1] - line[j - 1]).normalized()
				for s: float in [-1.0, 1.0]:
					_dig(line[j] + Vector2(-e.y, e.x) * s * (RUT + dice.randf_range(-0.10, 0.16)), e, dice.randf_range(0.62, 0.90), dice.randf_range(0.19, 0.29))
			i += int((long * 1.9 + 4.0) / STEP)
			continue
		if i * STEP > next_wash: # o que corta a trilha de lado a lado, sempre torto: uma roda chega antes da outra
			next_wash = i * STEP + dice.randf_range(16.0, 42.0)
			var across := side.rotated(dice.randf_range(0.15, 0.50) * (1.0 if dice.randf() < 0.5 else -1.0))
			var pick := dice.randf()
			if pick < 0.40: # valeta da enxurrada
				_dig(line[i], across, dice.randf_range(0.55, 0.80), dice.randf_range(0.17, 0.27), 2.6)
			elif pick < 0.62: # calombo de terra
				_dig(line[i], across, dice.randf_range(0.85, 1.25), -dice.randf_range(0.11, 0.19), 2.4)
			else: # raízes, duas ou três juntas
				for k in dice.randi_range(2, 3):
					var at := line[mini(i + int(k * dice.randf_range(1.0, 1.9) / STEP), line.size() - 3)]
					var way := across.rotated(dice.randf_range(-0.22, 0.22))
					_dig(at, way, 0.42, -dice.randf_range(0.06, 0.10), 2.3 / 0.42)
					roots.append({"at": at, "side": way, "thick": dice.randf_range(0.035, 0.062), "seed": dice.randf() * 90.0})
			i += int(dice.randf_range(3.0, 5.5) / STEP)
			continue
		if dice.randf() < 0.62: # na passagem de uma das rodas
			_dig(line[i] + side * (RUT * (1.0 if dice.randf() < 0.5 else -1.0) + dice.randf_range(-0.14, 0.14)), d, dice.randf_range(0.48, 0.88), dice.randf_range(0.12, 0.23))
		else: # largo, que pega o carro inteiro
			_dig(line[i] + side * dice.randf_range(-0.40, 0.40), d.rotated(dice.randf_range(-0.6, 0.6)), dice.randf_range(1.0, 1.55), dice.randf_range(0.16, 0.26))
		i += int(dice.randf_range(2.2, 7.0) / STEP)


## Um buraco (ou, com `deep` negativo, um calombo) de raio `r`, `long` vezes mais comprido na direção `dir`.
static func _dig(at: Vector2, dir: Vector2, r: float, deep: float, long := 1.45) -> void:
	var pit := {"at": at, "dir": dir, "r": r, "deep": deep, "long": long, "level": -99.0}
	pits.append(pit)
	var reach := r * maxf(1.5, long)
	for cz in range(floori((at.y - reach) / CELL), floori((at.y + reach) / CELL) + 1):
		for cx in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				_cells[key] = []
			_cells[key].append(pit)


## Depois do relevo pronto: quanto de água há em cada buraco. `wet` é a do clima e da mata.
static func flood(wet: float, dice_seed: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 35 + dice_seed
	for pit in pits:
		if pit.deep < 0.0:
			continue
		var fill := 0.12 + 0.34 * wet + dice.randf_range(-0.22, 0.22)
		if fill > 0.22:
			pit.level = Relief.at(pit.at.x, pit.at.y) - float(pit.deep) * (1.0 - minf(fill, 0.72)) - 0.02


## Quanto um buraco desce naquele ponto, de 0 a 1.
static func _bowl(pit: Dictionary, p: Vector2) -> float:
	var q: Vector2 = p - pit.at
	var along: float = q.dot(pit.dir) / (float(pit.r) * float(pit.long))
	var across: float = q.cross(pit.dir) / float(pit.r)
	var k := 1.0 - along * along - across * across
	return k * k * (3.0 - 2.0 * k) if k > 0.0 else 0.0


## O que a trilha tira do relevo ali, em metros: negativo no sulco e no buraco, positivo no lombo do meio.
static func dent(x: float, z: float) -> float:
	if line.is_empty():
		return 0.0
	var p := Vector2(x, z)
	var d := Terrain.road_by(p).z
	if d > 2.3:
		return 0.0
	var n := _bumps.get_noise_2d(x * 0.45, z * 0.45)
	var rut := 1.0 - smoothstep(0.13, 0.40, absf(d - RUT))
	var h := -rut * (0.085 + 0.07 * n)
	h -= rut * 0.09 * clampf(_bumps.get_noise_2d(x * 0.11 + 20.0, z * 0.11) * 2.0, 0.0, 1.0) # de trecho em trecho, sulco de caminhão
	h += 0.055 * (1.0 - smoothstep(0.05, 0.42, d)) # o lombo que sobra entre as rodas
	h += 0.045 * (1.0 - smoothstep(0.0, 0.32, absf(d - 1.22))) # e a terra espremida para os lados
	h += 0.055 * _bumps.get_noise_2d(x * 1.3 + 50.0, z * 1.3) * (1.0 - smoothstep(1.4, 2.2, d))
	var pit := 0.0
	var hump := 0.0
	for hole: Dictionary in _cells.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		var k := float(hole.deep) * _bowl(hole, p)
		pit = maxf(pit, k)
		hump = maxf(hump, -k)
	return h - pit + hump * (1.0 - smoothstep(1.7, 2.3, d))


## Metros de água na poça daquele ponto; zero no seco.
static func water(x: float, z: float) -> float:
	var best := 0.0
	for hole: Dictionary in _cells.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		if hole.level > -90.0 and _bowl(hole, Vector2(x, z)) > 0.0:
			best = maxf(best, float(hole.level) - Relief.at(x, z) - dent(x, z))
	return best


## Quanto o chão está pelado ali, de 0 a 1: os sulcos e os buracos sempre; o meio e as beiras, em manchas.
static func bare(p: Vector2, d: float) -> float:
	var n := _bumps.get_noise_2d(p.x * 0.23 + 70.0, p.y * 0.23)
	var v := 1.0 - smoothstep(0.20, 0.42, absf(d - RUT))
	v = maxf(v, (0.42 + 0.95 * n) * (1.0 - smoothstep(0.9, 2.4, d)))
	for hole: Dictionary in _cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
		v = maxf(v, minf(1.0, _bowl(hole, p) * 3.0))
	return clampf(v, 0.0, 1.0)


## Torrões miúdos, só para as molas: de -1 a 1.
static func grit(x: float, z: float) -> float:
	return clampf(_bumps.get_noise_2d(x * 1.9 + 20.0, z * 1.9) * 2.2, -1.0, 1.0)


## Onde o capim não nasce, com 25 cm de detalhe: a máscara do chão tem um metro e não separa os sulcos.
static func mask(land: Rect2) -> ImageTexture:
	var w := int(land.size.x) * FINE
	var h := int(land.size.y) * FINE
	var px := PackedByteArray()
	px.resize(w * h)
	for i in line.size() - 1:
		for half in 2: # a cada 25 cm
			var c := line[i].lerp(line[i + 1], half * 0.5)
			var d := (line[i + 1] - line[i]).normalized()
			var off := -2.6
			while off <= 2.6:
				var p := c + Vector2(-d.y, d.x) * off
				var x := int((p.x - land.position.x) * FINE)
				var y := int((p.y - land.position.y) * FINE)
				if x >= 0 and y >= 0 and x < w and y < h:
					px[y * w + x] = maxi(px[y * w + x], int(bare(p, absf(off)) * 255.0))
				off += 0.2
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_R8, px))


## A malha da trilha, em pedaços de 20 m. Cor: R chão pelado, G altura da água sobre o chão (0,5 = na
## superfície, meio metro de ponta a ponta), B fundo de buraco. UV: metros para o lado e ao longo.
static func meshes() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var rows := int(20.0 / STEP)
	var count := ceili(float(line.size() - 1) / rows)
	var made := []
	made.resize(count)
	var task := WorkerThreadPool.add_group_task(func(c: int) -> void:
		made[c] = _strip(c * rows, mini(c * rows + rows, line.size() - 1)), count)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for a: Array in made:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.append(m)
	return out


static func _strip(from: int, to: int) -> Array:
	var n := COLS.size()
	var vs := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	for j in range(from - 1, to + 2): # uma fileira a mais em cada ponta, só para as normais
		var i := clampi(j, 0, line.size() - 1)
		var d := (line[mini(i + 3, line.size() - 1)] - line[maxi(i - 3, 0)]).normalized()
		var c := line[i] + d * STEP * (j - i)
		for off: float in COLS:
			var p := c + Vector2(-d.y, d.x) * off
			var y := Relief.at(p.x, p.y) + dent(p.x, p.y)
			var level := -99.0
			var deep := 0.0
			for hole: Dictionary in _cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
				var b := _bowl(hole, p)
				if b > 0.0 and hole.deep > 0.0:
					deep = maxf(deep, b)
					level = maxf(level, hole.level)
			vs.append(Vector3(p.x, y - 0.10 * smoothstep(2.3, 2.9, absf(off)), p.y)) # a borda mergulha no chão comum
			cs.append(Color(bare(p, absf(off)), clampf(0.5 + (level - y) * 2.0, 0.0, 1.0), deep))
			uv.append(Vector2(off, i * STEP))
	var ns := PackedVector3Array()
	var keep_v := PackedVector3Array()
	var keep_c := PackedColorArray()
	var keep_u := PackedVector2Array()
	for j in to - from + 1:
		for k in n:
			var at := (j + 1) * n + k
			var side := vs[at + 1 if k < n - 1 else at] - vs[at - 1 if k > 0 else at]
			var along := vs[at + n] - vs[at - n]
			var up := side.cross(along)
			ns.append((up if up.y > 0.0 else -up).normalized())
			keep_v.append(vs[at])
			keep_c.append(cs[at])
			keep_u.append(uv[at])
	var idx := PackedInt32Array()
	for j in to - from:
		for k in n - 1:
			var a := j * n + k
			# mesma ordem do chão comum: de cima, no sentido do relógio
			var turn := (keep_v[a + 1] - keep_v[a]).cross(keep_v[a + n] - keep_v[a]).y < 0.0
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n] if turn else [a, a + n, a + 1, a + 1, a + n, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = keep_v
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = keep_c
	arr[Mesh.ARRAY_TEX_UV] = keep_u
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## As raízes que aparecem: cordões que acompanham o chão de um lado a outro, em uma malha por trecho de 60 m.
static func root_meshes() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	var from := 0
	while from < roots.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var base := 0
		var first: Vector2 = roots[from].at
		while from < roots.size() and first.distance_to(roots[from].at) < 60.0:
			var r := roots[from]
			from += 1
			var side: Vector2 = r.side
			var on := Vector2(-side.y, side.x)
			for k in 23:
				var u := (k - 11) * 0.24
				var wave := 0.17 * sin(u * 2.1 + float(r.seed)) + 0.08 * sin(u * 5.3 + float(r.seed) * 2.0) + 0.03 * sin(u * 13.0 + float(r.seed))
				var p: Vector2 = r.at + side * u + on * wave
				var thick := float(r.thick) * (1.0 - 0.75 * pow(absf(u) / 2.7, 2.0)) * (1.0 + 0.20 * sin(u * 9.0 + float(r.seed)) + 0.16 * sin(u * 17.0 + float(r.seed) * 3.0))
				var y := Relief.at(p.x, p.y) + dent(p.x, p.y) - thick * 0.25 + 0.03 * sin(u * 3.7 + float(r.seed)) - 0.22 * smoothstep(1.3, 2.4, absf(u)) # ora aparece, ora mergulha; as pontas entram na terra
				for j in 6:
					var a := j * TAU / 6.0
					var n := Vector3(on.x * cos(a), sin(a), on.y * cos(a))
					st.set_normal(n)
					st.set_uv(Vector2(j / 6.0, u * 0.7))
					st.add_vertex(Vector3(p.x, y, p.y) + n * thick)
			for k in 22:
				for j in 6:
					var a0 := base + k * 6 + j
					var a1 := base + k * 6 + (j + 1) % 6
					for q: int in [a0, a1, a0 + 6, a1, a1 + 6, a0 + 6]:
						st.add_index(q)
			base += 23 * 6
		st.generate_tangents()
		out.append(st.commit())
	return out
