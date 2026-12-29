class_name Raizes
extends RefCounted
## O pé das árvores grandes: até onde vai a raiz de verdade, lida da própria malha. Raiz alta barra quem anda;
## na baixa se passa por cima: o corpo sobe por uma rampa curta (Soldier._animate) e o pé pisa na madeira. Bala e visão continuam só com o tronco.
## Cada árvore tem até dois mapas de altura: o pé do modelo e as raízes que correm pelo chão (Flora._roots).

const WALL := 0.42 ## acima disto, em metros, não se passa por cima andando
const HIGH := 1.7 ## altura da barreira
const RAMP := 0.45 ## quanto a rampa sobe por metro
const DEEP := 1.5 ## quanto o muro desce, para fechar também na ladeira
const STEP := 0.25 ## lado da célula, em metros
const SIZES := 4 ## tamanhos de cada espécie que dividem a mesma forma
const BODY := 0.34 ## meio corpo

static var on := true ## os testes desligam para comparar
static var _raw := {} ## nome -> mapa em unidades da malha
static var _fields := {} ## nome e tamanho -> mapa em metros
static var _near := {} ## bloco de 4 m -> árvores que chegam até ele
const BLOCK := 4.0


## Mundo novo: as árvores mudam, os mapas de cada espécie ficam.
static func clear() -> void:
	_near = {}


## Guarda o mapa de `mesh` com o nome `id`. `unit`: quantos metros vale 1 na malha, em média; `core`: raio do
## tronco, cheio por dentro; `reach`: até onde olhar, nas unidades da malha.
static func learn(id: String, mesh: Mesh, unit: float, core: float, reach: float) -> void:
	if _raw.has(id):
		return
	var n := ceili(reach * unit / STEP) * 2 + 3
	var cell := STEP / unit
	var half := (n - 1) * 0.5
	var top := HIGH / unit
	var h := PackedFloat32Array()
	h.resize(n * n)
	var f := mesh.get_faces()
	for i in range(0, f.size(), 3):
		var a := f[i]
		var b := f[i + 1]
		var c := f[i + 2]
		if minf(a.y, minf(b.y, c.y)) > top or maxf(a.y, maxf(b.y, c.y)) < 0.0:
			continue
		var x0 := maxi(0, ceili(minf(a.x, minf(b.x, c.x)) / cell + half - 0.35))
		var x1 := mini(n - 1, floori(maxf(a.x, maxf(b.x, c.x)) / cell + half + 0.35))
		var z0 := maxi(0, ceili(minf(a.z, minf(b.z, c.z)) / cell + half - 0.35))
		var z1 := mini(n - 1, floori(maxf(a.z, maxf(b.z, c.z)) / cell + half + 0.35))
		var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) < 1e-12:
			continue
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var px := (x - half) * cell
				var pz := (z - half) * cell
				var u := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / den
				var v := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / den
				if u < -0.25 or v < -0.25 or u + v > 1.25: # folga: triângulo menor que a célula também conta
					continue
				u = clampf(u, 0.0, 1.0)
				v = clampf(v, 0.0, 1.0 - u)
				var y := minf(top, a.y * u + b.y * v + c.y * (1.0 - u - v))
				var k := z * n + x
				h[k] = maxf(h[k], y)
	for z in n:
		for x in n:
			if Vector2(x - half, z - half).length() * cell < core:
				h[z * n + x] = top
	_raw[id] = {"n": n, "cell": cell, "h": h}


## O mapa de uma árvore de `size` metros por unidade: alturas vistas (`h`), alturas de andar (`walk`) e o alcance
## da raiz alta em cada rumo (`stop`).
static func field(id: String, size: float) -> Dictionary:
	var key := "%s %.3f" % [id, size]
	if _fields.has(key):
		return _fields[key]
	var r: Dictionary = _raw[id]
	var n: int = r.n
	var cell: float = r.cell * size
	var h := PackedFloat32Array()
	h.resize(n * n)
	for i in n * n:
		h[i] = r.h[i] * size
	# a rampa: de cada raiz baixa desce um cone, em duas varridas pela grade; onde ela é alta, um muro
	var walk := PackedFloat32Array()
	walk.resize(n * n)
	for i in n * n:
		walk[i] = minf(h[i], WALL * 0.8) if h[i] > 0.0 else -1.0
	var side := RAMP * cell
	var slant := side * 1.4142
	for pass_ in 2:
		var by := 1 if pass_ == 0 else -1
		for zz in n:
			var z := zz if by > 0 else n - 1 - zz
			for xx in n:
				var x := xx if by > 0 else n - 1 - xx
				var k := z * n + x
				var best := walk[k]
				var left := x - by >= 0 and x - by < n
				if left:
					best = maxf(best, walk[k - by] - side)
				if z - by >= 0 and z - by < n:
					best = maxf(best, walk[k - by * n] - side)
					if left:
						best = maxf(best, walk[k - by * n - by] - slant)
					if x + by >= 0 and x + by < n:
						best = maxf(best, walk[k - by * n + by] - slant)
				walk[k] = best
	for i in n * n:
		if h[i] > WALL:
			walk[i] = HIGH
	var half := (n - 1) * 0.5
	var stop := PackedFloat32Array() # até onde vai a barreira, em 16 rumos
	stop.resize(16)
	for z in n:
		for x in n:
			if h[z * n + x] > WALL:
				var at := Vector2(x - half, z - half) * cell
				var i := posmod(roundi(at.angle() / TAU * 16.0), 16)
				stop[i] = maxf(stop[i], at.length())
	_fields[key] = {"n": n, "cell": cell, "h": h, "walk": walk, "stop": stop, "far": half * cell}
	return _fields[key]


## Os muros de várias árvores de uma vez, em paralelo. `list`: [mapa, transformação, segue a rampa do chão].
static func walls(list: Array) -> Array:
	var out := []
	out.resize(list.size())
	if list:
		var task := WorkerThreadPool.add_group_task(func(i: int) -> void: out[i] = _wall(list[i][0], list[i][1], list[i][2]), list.size())
		WorkerThreadPool.wait_for_group_task_completion(task)
	return out


## O muro acompanha a curva em que a raiz passa de WALL acima do chão daquele lugar: em pé, sem degraus em que
## alguém enganche. Na ladeira, o lado de baixo da raiz é mais alto.
static func _wall(f: Dictionary, xf: Transform3D, flat: bool) -> PackedVector3Array:
	var n: int = f.n
	var cell: float = f.cell
	var half := (n - 1) * 0.5
	var h: PackedFloat32Array = f.h
	if not flat:
		h = h.duplicate()
		for i in n * n:
			if h[i] > 0.02:
				var p := xf * Vector3((i % n - half) * cell, 0, (i / n - half) * cell)
				h[i] += xf.origin.y - Relief.at(p.x, p.z)
	var faces := PackedVector3Array()
	var low := Vector3.DOWN * DEEP
	var up := Vector3.UP * HIGH
	for z in n - 1:
		for x in n - 1:
			var c := [h[z * n + x], h[z * n + x + 1], h[(z + 1) * n + x + 1], h[(z + 1) * n + x]] # em volta da célula
			var cut := []
			for i in 4:
				var a: float = c[i]
				var b: float = c[(i + 1) % 4]
				if (a > WALL) != (b > WALL):
					var from := Vector2(x + [0, 1, 1, 0][i], z + [0, 0, 1, 1][i])
					var to := Vector2(x + [1, 1, 0, 0][i], z + [0, 1, 1, 0][i])
					cut.append([from.lerp(to, (WALL - a) / (b - a)), a > WALL])
			for i in range(0, cut.size(), 2): # da raiz para fora no primeiro corte: a face olha sempre para fora
				var a: Array = cut[i] if cut[i][1] else cut[i + 1]
				var b: Array = cut[i + 1] if cut[i][1] else cut[i]
				var p := Vector3(a[0].x - half, 0, a[0].y - half) * cell
				var q := Vector3(b[0].x - half, 0, b[0].y - half) * cell
				faces.append_array([q + low, q + up, p + up, q + low, p + up, p + low])
	return faces


## O tamanho partilhado mais perto de `v`, entre `lo` e `hi`.
static func size_of(v: float, lo: float, hi: float) -> float:
	return lerpf(lo, hi, roundf(inverse_lerp(lo, hi, v) * (SIZES - 1)) / (SIZES - 1))


## Anota que o mapa `f` está em `xf` (só giro e lugar). `flat`: segue a rampa do chão, em vez de ficar no prumo.
static func put(f: Dictionary, xf: Transform3D, flat: bool, r: float) -> void:
	var far: float = f.far
	var one := {"f": f, "inv": xf.affine_inverse(), "y": xf.origin.y, "flat": flat, "at": xf.origin, "r": r}
	for z in range(floori((xf.origin.z - far) / BLOCK), floori((xf.origin.z + far) / BLOCK) + 1):
		for x in range(floori((xf.origin.x - far) / BLOCK), floori((xf.origin.x + far) / BLOCK) + 1):
			var key := Vector2i(x, z)
			if not _near.has(key):
				_near[key] = []
			_near[key].append(one)


static func _read(p: Vector3, what: String) -> float:
	var list: Array = _near.get(Vector2i(floori(p.x / BLOCK), floori(p.z / BLOCK)), [])
	var best := 0.0
	for one: Dictionary in list:
		var f: Dictionary = one.f
		var q: Vector3 = one.inv * p
		var n: int = f.n
		var fx: float = q.x / f.cell + (n - 1) * 0.5
		var fz: float = q.z / f.cell + (n - 1) * 0.5
		if fx < 0.0 or fz < 0.0 or fx >= n - 1 or fz >= n - 1:
			continue
		var i := int(fx)
		var j := int(fz)
		fx -= i
		fz -= j
		var h: PackedFloat32Array = f[what]
		var k := j * n + i
		var y := lerpf(lerpf(h[k], h[k + 1], fx), lerpf(h[k + n], h[k + n + 1], fx), fz)
		if y > 0.02:
			best = maxf(best, y if one.flat else y + one.y - Relief.at(p.x, p.z))
	return best


## Altura da raiz que se vê neste ponto, acima do chão.
static func at(p: Vector3) -> float:
	return _read(p, "h") if on and _near else 0.0


## Altura em que o corpo anda neste ponto, acima do chão.
static func walk(p: Vector3) -> float:
	return _read(p, "walk") if on and _near else 0.0


## Não cabe um corpo em pé aqui: tem raiz alta no caminho.
static func tight(p: Vector3) -> bool:
	if _near.is_empty() or not _near.has(Vector2i(floori(p.x / BLOCK), floori(p.z / BLOCK))):
		return false
	for i in 9:
		if at(p + (Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * BODY if i < 8 else Vector3.ZERO)) > WALL:
			return true
	return false


## Quanto a raiz afasta do tronco quem está em `p`: zero longe das árvores grandes.
static func apart(p: Vector3) -> float:
	var out := 0.0
	if not on:
		return out
	for one: Dictionary in _near.get(Vector2i(floori(p.x / BLOCK), floori(p.z / BLOCK)), []):
		var d := Vector2(p.x - one.at.x, p.z - one.at.z)
		var q: Vector3 = one.inv.basis * Vector3(d.x, 0, d.y)
		var stop: float = one.f.stop[posmod(roundi(Vector2(q.x, q.z).angle() / TAU * 16.0), 16)]
		if d.length() < stop + 1.0:
			out = maxf(out, d.length() - one.r - 0.45)
	return clampf(out, 0.0, 2.6)
