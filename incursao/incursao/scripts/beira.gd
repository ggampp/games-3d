class_name Beira
extends RefCounted
## A beira dos rios, como nos igarapés do Acre: barranco de barro com raiz à mostra, parede de folha colada nele, galhos e
## cortinas de cipó por cima da água, árvores tombadas e balseiros (a madeira que a cheia amontoa). Vale para o riozinho que se
## atravessa a pé (z = 10) e para o rio navegável (Rio). Chamada por Flora, que tem as árvores; as plantas são de Folhagem.

const PASSO := 1.0 ## metros entre dois pontos da margem
const TRONCO_Y := 0.5 ## em tombada.glb, a altura do meio do tronco; a raiz fica em +Z
const PORTO := 11.0 ## distância ao trapiche em que a margem fica limpa

var w: World
var dado := RandomNumberGenerator.new()
var pontos: Array[Array] = [] ## [beira da água, rumo para a terra, é o rio grande]
var mais := 1.0 ## quanto mato a mata desta fase põe na margem
var _listas := {} ## planta -> transformações


func _init(mundo: World) -> void:
	w = mundo
	dado.seed = 61 + w._seed()
	mais = 1.0 if World.mata.beach == 0.0 else (0.45 if World.mata.beach < 5.0 else 0.10) # garimpo: margem remexida; praia: areia, com uma moita aqui e ali
	if not w.mission and w.get_script() != World: # base: não tem rio
		return
	for lado: float in [-1.0, 1.0]:
		var x := 4.0 - World.HALF_X
		while x < World.HALF_X - 4.0:
			_acha(Vector2(x, 10.0), Vector2(0, lado), 2.0, 7.0, false)
			x += PASSO
	if not Rio.on():
		return
	for i in Rio.line.size() - 1:
		var rumo := Rio.heading(i)
		for lado: float in [-1.0, 1.0]:
			for k in int(Rio.STEP / PASSO):
				var p := Rio.along(i + k * PASSO / Rio.STEP)
				if absf(p.x) < World.HALF_X + 14.0 and p.y < World.SOUTH + 14.0 and p.y > Rio.north:
					_acha(p, Vector2(-rumo.y, rumo.x) * lado, Rio.wide[i] - 5.0, Rio.wide[i] + 8.0, true)


## Anda do meio da água para a terra até sair dela.
func _acha(meio: Vector2, fora: Vector2, de: float, ate: float, largo: bool) -> void:
	var d := de
	while d < ate:
		var p := meio + fora * d
		if Relief.at(p.x, p.y) > Relief.WATER:
			pontos.append([p, fora, largo])
			return
		d += 0.3


## Cabe mato aqui? As passagens ficam abertas: trilha, ponte, corda, portos e clareiras.
func _livre(p: Vector2, largo: bool, folga := 0.0) -> bool:
	if w.path_dist(p) < 2.6 + folga or World.road_at(p).z < 4.2 + folga:
		return false
	if largo:
		if Rio.by_port(p) < PORTO + folga:
			return false
	elif minf(absf(p.x - World.BRIDGE_X), absf(p.x - World.ROPE_X)) < 3.6 + folga:
		return false
	var q := Vector3(p.x, 0, p.y)
	return Game.flat_dist(q, World.EXTRACTION) > World.EXTRACTION_R + 2.0 and Game.flat_dist(q, World.START) > (World.START_R + 1.0 if not Rio.on() else 12.0) and Game.flat_dist(q, World.CAMP) > World.CAMP_R + 3.0


## Árvores que se debruçam na água: [lugar, giro], para Flora plantar com as outras.
func arvores(tomado: Array[Vector2]) -> Array:
	var out := []
	var falta := {false: 4.0, true: 6.0}
	for a: Array in pontos:
		falta[a[2]] -= PASSO
		if falta[a[2]] > 0.0:
			continue
		var p: Vector2 = a[0] + a[1] * dado.randf_range(1.3, 2.6)
		if not _livre(p, a[2], 1.6) or (a[2] and Rio.inside(p) > -0.9) or dado.randf() > maxf(mais, 0.25) or tomado.any(func(q: Vector2) -> bool: return q.distance_squared_to(p) < 9.0):
			continue
		falta[a[2]] = dado.randf_range(8.0, 15.0) if a[2] else dado.randf_range(12.0, 22.0)
		out.append([p, atan2(a[1].x, a[1].y) + dado.randf_range(-0.35, 0.35)])
		tomado.append(p)
	return out


## Cada uma dessas árvores leva a sua cortina de cipó, do lado da água.
func cortinas(arvores_: Array, altura: Callable) -> void:
	for a: Array in arvores_:
		for n in 2:
			if dado.randf() > 0.72:
				continue
			var fora := Vector2(-sin(a[1]), -cos(a[1])).rotated(dado.randf_range(-0.9, 0.9))
			var p: Vector2 = a[0] + fora * dado.randf_range(1.2, 3.4)
			var topo: float = altura.call(a[0]) - dado.randf_range(0.0, 0.9)
			var k := minf(dado.randf_range(0.75, 1.25), (topo - Relief.WATER - 0.2) / 4.8)
			_poe("cortina", Vector3(p.x, topo, p.y), dado.randf() * TAU, k)


func _poe(qual: String, p: Vector3, giro: float, k: float, tomba := Vector2.ZERO) -> void:
	var b := Basis(Vector3.UP, giro) * Basis.from_scale(Vector3(k, k, k))
	if tomba != Vector2.ZERO:
		b = Basis(Quaternion(Vector3.UP, Vector3(tomba.x, 1.0, tomba.y).normalized())) * b
	if not _listas.has(qual):
		_listas[qual] = [] as Array[Transform3D]
	_listas[qual].append(Transform3D(b, p))


func _terra(p: Vector2, sobe := -0.04) -> Vector3:
	return Relief.on(Vector3(p.x, 0, p.y), sobe)


## A parede de folha, as raízes, a galhada e o que boia.
func planta() -> void:
	for n in pontos.size():
		var a: Array = pontos[n]
		var largo: bool = a[2]
		var beira: Vector2 = a[0]
		var fora: Vector2 = a[1]
		var ao_lado := Vector2(-fora.y, fora.x)
		if not _livre(beira, largo):
			continue
		# ora fecha, ora abre: em alguns trechos só há barro
		var cheio := clampf(0.72 + 1.1 * w._hill.get_noise_2d(beira.x * 1.9 + 90.0, beira.y * 1.9), 0.12, 1.0) * mais
		var solto := func(de: float, ate: float) -> Vector2: return beira + fora * dado.randf_range(de, ate) + ao_lado * dado.randf_range(-0.6, 0.6)
		if dado.randf() < 0.80 * cheio: # rente à água: samambaia e arbusto novo, caídos para ela
			var p: Vector2 = solto.call(0.25, 1.3)
			_poe("samambaia" if dado.randf() < 0.5 else "moita", _terra(p), dado.randf() * TAU, dado.randf_range(0.65, 1.15), -fora * dado.randf_range(0.2, 0.7))
		if largo: # do barco só se vê a parede; a pé, a outra margem precisa aparecer
			for k in 2:
				if dado.randf() < (0.90 if k == 0 else 0.62) * cheio:
					_poe("arbusto", _terra(solto.call(1.1 + k * 1.3, 2.6 + k * 1.6)), dado.randf() * TAU, dado.randf_range(1.2, 2.0) + 0.45 * k, -fora * dado.randf_range(0.0, 0.5))
			if dado.randf() < 0.42 * cheio:
				_poe("arvoreta", _terra(solto.call(2.0, 5.5)), dado.randf() * TAU, dado.randf_range(0.85, 1.5), -fora * dado.randf_range(0.0, 0.35))
			if dado.randf() < 0.10 * cheio:
				_poe("heliconia", _terra(solto.call(1.4, 3.6)), dado.randf() * TAU, dado.randf_range(0.9, 1.35))
			if dado.randf() < 0.05 * cheio:
				_poe("palmeirinha", _terra(solto.call(2.0, 4.5)), dado.randf() * TAU, dado.randf_range(1.0, 1.7), -fora * 0.2)
		else:
			if dado.randf() < 0.55 * cheio:
				_poe("arbusto", _terra(solto.call(1.0, 3.2)), dado.randf() * TAU, dado.randf_range(0.55, 1.05), -fora * dado.randf_range(0.0, 0.4))
			if dado.randf() < 0.16 * cheio:
				_poe("heliconia" if dado.randf() < 0.4 else "arvoreta", _terra(solto.call(1.6, 4.0)), dado.randf() * TAU, dado.randf_range(0.7, 1.15), -fora * dado.randf_range(0.0, 0.3))
		var alto := beira + fora * dado.randf_range(1.5, 2.2)
		var queda := Relief.at(alto.x, alto.y) - Relief.WATER
		if queda > 0.5 and dado.randf() < (0.42 if mais > 0.5 else 0.1): # o barranco se desfez e as raízes ficaram no ar
			_poe("raizes", _terra(alto, 0.07), atan2(-fora.x, -fora.y) + dado.randf_range(-0.25, 0.25), clampf(queda, 0.6, 1.15))
		if dado.randf() < 0.075:
			var p := beira - fora * dado.randf_range(-0.4, 0.9)
			_poe("galhada", Vector3(p.x, Relief.WATER - 0.05, p.y), dado.randf() * TAU, dado.randf_range(0.75, 1.5))
		if dado.randf() < 0.10:
			var p := beira - fora * dado.randf_range(0.5, 2.6)
			_poe("caidas", Vector3(p.x, Relief.WATER + 0.015, p.y), dado.randf() * TAU, dado.randf_range(0.35, 0.6))
	# planta, malha de longe, até onde aparece
	var largo := 78.0 if Rio.on() else 54.0
	var feitas := {
		"samambaia": [["samambaia", [9]], ["samambaia", [6, 1]], 42.0], "moita": [["arbusto", [8]], ["arbusto", [5, ["ramo_c", "ramo_d"], false]], 46.0],
		"arbusto": [["arbusto", [13]], ["arbusto", [5, ["ramo_c", "ramo_d", "ramo_a"], false]], largo], "arvoreta": [["arvoreta", [12]], ["arvoreta", [6]], largo],
		"heliconia": [["heliconia", [9, 2]], ["heliconia", [6, 1, 2]], 50.0], "palmeirinha": [["palmeirinha", [10]], ["palmeirinha", [7, 2]], 60.0],
		"raizes": [["raizes", [2, 1.9, 1.15]], [], 42.0], "galhada": [["galhada", [6]], ["galhada", [3]], 60.0], "caidas": [["caidas", [2, 0.7]], [], 26.0],
		"cortina": [["cortina", [3, 4.8, 3.0]], ["cortina", [2, 4.8, 3.0]], largo],
	}
	var pele := w.verde(0.07)
	for qual: String in _listas:
		var f: Array = feitas[qual]
		var lista: Array[Transform3D] = _listas[qual]
		var refs := w._scatter(Folhagem.faz(70, f[0][0], f[0][1]), pele, lista, f[2], false, Folhagem.faz(71, f[1][0], f[1][1]) if f[1] else null, "beira do rio")
		if qual in ["samambaia", "moita", "arbusto", "arvoreta", "heliconia"]:
			var alto: float = {"arvoreta": 2.4, "heliconia": 1.6}.get(qual, 0.9)
			for i in lista.size():
				if lista[i].origin.z < World.BANK_S + 8.0: # no rio grande ninguém ceifa a parede: seriam milhares à toa
					var k := lista[i].basis.y.length()
					w.breaks.add_plant(refs[i][0], refs[i][1], lista[i].origin, k * alto, k * 0.5)


## Árvores tombadas que atravessam o riozinho, longe das passagens. Dá para se abrigar nelas.
func pinguelas() -> void:
	var quantas := 2
	var vistos: Array[float] = []
	for n in 60:
		if quantas == 0 or pontos.is_empty():
			break
		var a: Array = pontos[dado.randi() % pontos.size()]
		var p: Vector2 = a[0] + a[1] * 1.4
		if a[2] or not _livre(p, false, 5.5) or absf(p.x) > World.HALF_X - 12.0 or vistos.any(func(x: float) -> bool: return absf(x - p.x) < 22.0) or w._stones.any(func(s: Vector3) -> bool: return absf(s.x - p.x) < 2.6):
			continue
		vistos.append(p.x)
		quantas -= 1
		var ate: Vector2 = a[0] - a[1].rotated(dado.randf_range(-0.35, 0.35)) * 8.6
		tomba(p, ate, 0.30, minf(0.35, Relief.at(ate.x, ate.y) + 0.45))


## Deita a árvore caída com a raiz em `pe` e a galhada em `ate`; as alturas são do meio do tronco acima do chão e no mundo.
func tomba(pe: Vector2, ate: Vector2, sobe: float, y: float) -> void:
	var a := _terra(pe, sobe)
	var b := Vector3(ate.x, y, ate.y)
	var eixo := (b - a).normalized()
	var k := a.distance_to(b) / 9.6
	var base := Basis.looking_at(eixo) * Basis.from_scale(Vector3.ONE * k)
	var xf := Transform3D(base, (a + b) * 0.5 + Vector3.DOWN * TRONCO_Y * k)
	var no := w._prop("tombada", xf.origin)
	no.transform = xf
	var m: MeshInstance3D = no.find_children("*", "MeshInstance3D", true, false)[0]
	m.material_override = w.lenho(m)
	m.visibility_range_end = 120.0
	var tronco := BoxShape3D.new()
	tronco.size = Vector3(1.0, 1.05, 9.4) * k
	var corpo := w._collider(tronco, xf.origin, 0.0)
	corpo.transform = Transform3D(base.orthonormalized(), xf.origin + Vector3.UP * TRONCO_Y * k)
	var raiz := BoxShape3D.new()
	raiz.size = Vector3(3.0, 2.9, 1.1) * k
	w._collider(raiz, Vector3.ZERO, 0.0).transform = Transform3D(base.orthonormalized(), a + Vector3.UP * 0.45 * k)
	var rec := w.breaks.add("tronco", corpo, xf.origin, 1.6, {"node": no, "model": "tombada"})
	rec.hp = INF # grossa demais para bala ou granada
	Game.covers.append(Vector3(xf.origin.x, 1.6 * k, xf.origin.z))


