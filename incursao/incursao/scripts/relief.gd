class_name Relief
extends RefCounted
## Alturas do terreno, em uma grade de 1 m. Tudo o que toca o chão pergunta a ela: colisão,
## navegação, grama, pés, corpos caídos e destroços. Sem grade montada (campo de tiro), é plano.

static var X0 := -90 ## canto da grade; o tamanho vem do traçado da fase (Terrain.plan)
static var Z0 := -130
static var NX := 181
static var NZ := 261
const LOW := -0.85 ## nível do rio fora da cheia
static var WATER := LOW ## nível da água: do rio e, na cheia, também do que entra na mata
static var flood := 0.0 ## metros de água sobre o chão da mata alagada; 0 fora da cheia
const STEEP := 0.62 ## subida máxima por metro: acima disso ninguém anda direito

static var grid := PackedFloat32Array()


static func clear() -> void:
	grid = PackedFloat32Array()


## Diz que parte do mundo a grade cobre, em metros inteiros.
static func frame(land: Rect2) -> void:
	X0 = int(land.position.x)
	Z0 = int(land.position.y)
	NX = int(land.size.x) + 1
	NZ = int(land.size.y) + 1


## Preenche a grade com `rise(Vector2) -> float`.
static func fill(rise: Callable) -> void:
	var rows := [] # uma linha por tarefa: o mapa comprido tem seis vezes mais pontos
	rows.resize(NZ)
	var task := WorkerThreadPool.add_group_task(func(j: int) -> void:
		var row := PackedFloat32Array()
		row.resize(NX)
		for i in NX:
			row[i] = rise.call(Vector2(X0 + i, Z0 + j))
		rows[j] = row, NZ)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var g := PackedFloat32Array()
	for row: PackedFloat32Array in rows:
		g.append_array(row)
	# amansa o que ficou íngreme, na ida e na volta; o leito do rio fica como está
	for back in 2:
		var s := 1 if back == 0 else -1
		for jj in NZ:
			var j := jj if s > 0 else NZ - 1 - jj
			if absf(Z0 + j - 10) < 7.5:
				continue
			for ii in NX:
				var i := ii if s > 0 else NX - 1 - ii
				var k := j * NX + i
				if i - s >= 0 and i - s < NX:
					g[k] = minf(g[k], g[k - s] + STEEP)
				if j - s >= 0 and j - s < NZ and absf(Z0 + j - s - 10) >= 7.5:
					g[k] = minf(g[k], g[k - s * NX] + STEEP)
	grid = g


## Pode haver água neste ponto? No rio, sempre; na cheia, em qualquer lugar; e no rio navegável, ao sul dele.
static func soaked(z: float, half: float) -> bool:
	return flood > 0.0 or absf(z - 10.0) < half or z > Rio.north


static func at(x: float, z: float) -> float:
	if grid.is_empty():
		return 0.0
	var fx := x - X0
	var fz := z - Z0
	if fx < 0.0 or fz < 0.0 or fx >= NX - 1 or fz >= NZ - 1:
		return 0.0
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var k := j * NX + i
	return lerpf(lerpf(grid[k], grid[k + 1], fx), lerpf(grid[k + NX], grid[k + NX + 1], fx), fz)


## O ponto mais alto do mapa.
static func top() -> float:
	var high := 0.0
	for h in grid:
		high = maxf(high, h)
	return high


static func normal(x: float, z: float, step := 0.5) -> Vector3:
	return Vector3(at(x - step, z) - at(x + step, z), 2.0 * step, at(x, z - step) - at(x, z + step)).normalized()


## O mesmo ponto, na altura do chão.
static func on(p: Vector3, up := 0.0) -> Vector3:
	return Vector3(p.x, at(p.x, p.z) + up, p.z)


## Gira algo em pé para acompanhar a inclinação do terreno em volta dele.
static func lean(p: Vector3, step := 0.5) -> Basis:
	return Basis(Quaternion(Vector3.UP, normal(p.x, p.z, step)))


static func shape() -> HeightMapShape3D:
	var s := HeightMapShape3D.new()
	s.map_width = NX
	s.map_depth = NZ
	s.map_data = grid
	return s


static func texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(NX, NZ, false, Image.FORMAT_RF, grid.to_byte_array()))


## Malha de um bloco do chão. Perto do rio há linhas a cada meio metro, calculadas por `rise`,
## para a beira d'água ficar redonda.
static func tile(x0: int, x1: int, z0: int, z1: int, rise: Callable) -> ArrayMesh:
	var rows := PackedFloat32Array()
	for z in range(z0, z1):
		rows.append(z)
		if z >= 3 and z < 17:
			rows.append(z + 0.5)
	rows.append(z1)
	var n := x1 - x0 + 1
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var idx := PackedInt32Array()
	var sunk := PackedByteArray() # debaixo da trilha dos veículos, que tem malha própria (Road), este chão sai
	for z in rows:
		var between := fmod(absf(z), 1.0) > 0.1
		for x in range(x0, x1 + 1):
			var under := not Road.line.is_empty() and Terrain.road_by(Vector2(x, z)).z < Road.OPEN
			sunk.append(1 if under else 0)
			vs.append(Vector3(x, (rise.call(Vector2(x, z)) if between else grid[(int(z) - Z0) * NX + x - X0]) - (0.4 if under else 0.0), z))
			var a := clampf(x, X0 + 1, X0 + NX - 2)
			var b := clampf(z, Z0 + 1, Z0 + NZ - 2)
			ns.append(normal(a, b, 0.99))
	for j in rows.size() - 1:
		for i in n - 1:
			var k := j * n + i
			if sunk[k + 1] + sunk[k + n] < 2 or sunk[k] == 0:
				idx.append_array([k, k + 1, k + n])
			if sunk[k + 1] + sunk[k + n] < 2 or sunk[k + n + 1] == 0:
				idx.append_array([k + 1, k + n + 1, k + n])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_NORMAL] = ns
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
