class_name Rio
extends RefCounted
## O rio navegável das fases de barco (chave "rio" do traçado): curso largo ao sul do mapa, por onde se chega ou se foge.
## Responde pela margem, pelo leito, pela onda e pelos portos. O riozinho que se atravessa a pé (z = 10) é outro, de Terrain.
## Curso, física do casco e onda vêm da POC games-3d/rio-amazonas.

const STEP := 4.0 ## metros entre dois pontos do curso
const CELL := 16.0
const REACH := 52.0 ## até onde `near` responde
const BANK := 2.5 ## largura da rampa do barranco; mais íngreme que isso ninguém sobe de volta
const DEEP := 3.4 ## fundo no meio do canal
const WADE := 1.2 ## mais fundo que isso, ninguém vai a pé
const PIER := 5.2 ## da beira d'água ao começo da cabeça do trapiche
const RAFT := 5.4 ## e ao meio do flutuante
const DECK := 0.75 ## altura da tábua acima da água

static var line := PackedVector2Array() ## meio do canal, do sul para o norte
static var wide := PackedFloat32Array() ## meia largura em cada ponto
static var north := 0.0 ## daqui para o sul pode haver água do rio grande
static var ports := {} ## "norte" e "sul": {shore, dir, base, yaw, berth, along, clearing}
static var decks: Array[Array] = [] ## tablados: [centro, eixo x, meia largura, meio comprimento, altura]
static var things := [] ## o que há no rio: [modelo, ponto, rumo]
static var _lane := PackedFloat32Array() ## quanto desviar do meio em cada ponto, para passar pelo que há no rio
static var _cells := {}


static func on() -> bool:
	return not line.is_empty()


static func clear() -> void:
	line = PackedVector2Array()
	wide = PackedFloat32Array()
	ports = {}
	decks = []
	things = []
	_shut = {}
	_lane = PackedFloat32Array()
	_cells = {}
	north = INF


## `d` é a chave "rio" do traçado; `flip` e `shift`, o espelho e o deslocamento da fase; com `raft`, o porto do sul é uma
## balsa (o flutuante) em vez de um trapiche.
static func plan(d: Dictionary, flip: float, shift: float, salt: int, raft := false, more := []) -> void:
	clear()
	var pts: Array = d.line.map(func(p: Vector2) -> Vector2: return Vector2(p.x * flip + shift, p.y))
	var rest := 0.0
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var before: Vector2 = pts[maxi(0, i - 1)]
		var after: Vector2 = pts[mini(pts.size() - 1, i + 2)]
		var n := maxi(1, roundi(a.distance_to(b) / STEP))
		for k in n:
			line.append(a.cubic_interpolate(b, before, after, float(k) / n))
	line.append(pts[-1])
	north = INF
	for i in line.size():
		rest = i * STEP + salt * 13.0
		var tight := 1.0 - smoothstep(0.0, 60.0, minf(i, line.size() - 1 - i) * STEP) # nas pontas do mapa o rio se estreita
		wide.append(float(d.half) * (1.0 + 0.13 * sin(rest * 0.021) + 0.08 * sin(rest * 0.053 + 1.7)) * (1.0 - 0.35 * tight))
		north = minf(north, line[i].y - wide[i] - 16.0)
	for i in line.size() - 1:
		var box := Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(REACH)
		for cz in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			for cx in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
				var key := Vector2i(cx, cz)
				if not _cells.has(key):
					_cells[key] = []
				_cells[key].append(i)
	for id: String in d.ports:
		var p: Array = d.ports[id]
		ports[id] = _port(Vector2(p[0].x * flip + shift, p[0].y), Vector2(p[1].x * flip + shift, p[1].y), raft and id == "sul")
	for t: Array in d.get("things", []) + more: # modelo, quanto do curso (0 sul, 1 norte), de que lado do meio (-1 a 1) e rumo em relação ao curso
		var i := clampi(roundi(t[1] * (line.size() - 1)), 1, line.size() - 2)
		var along := (line[i + 1] - line[i - 1]).normalized()
		var at := line[i] + Vector2(-along.y, along.x) * wide[i] * float(t[2]) * flip
		things.append([t[0], at, atan2(-along.x, -along.y) + float(t[3]) * flip])
		_block(i, wide[i] * float(t[2]) * flip, t[0], float(t[3]))
	_drift(salt)
	_find_lane()


## O que a cheia trouxe e ficou preso nas margens: balseiros, de preferência por fora das curvas, e árvores tombadas na água.
static func _drift(salt: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77 + salt
	var i := 10.0
	while i < line.size() - 10:
		i += dice.randf_range(11.0, 21.0)
		var k := mini(int(i), line.size() - 3)
		var bend := heading(k - 6).angle_to(heading(mini(k + 6, line.size() - 2)))
		var side := signf(bend) if absf(bend) > 0.12 and dice.randf() < 0.75 else (1.0 if dice.randf() < 0.5 else -1.0)
		var along_ := heading(k)
		var kind := "balseiro" if dice.randf() < 0.6 else "tombada"
		var at := line[k] + Vector2(-along_.y, along_.x) * side * (wide[k] - (1.6 if kind == "balseiro" else 2.4))
		if by_port(at) < 26.0 or things.any(func(t: Array) -> bool: return (t[1] as Vector2).distance_to(at) < 20.0):
			continue
		# a balseiro, um giro qualquer; a tombada, com a raiz na margem e a ponta rio abaixo
		var out := Vector2(-along_.y, along_.x) * side
		var turn := dice.randf() * TAU if kind == "balseiro" else atan2(out.x, out.y) + dice.randf_range(0.25, 0.7) * (1.0 if dice.randf() < 0.5 else -1.0)
		things.append([kind, at, turn])
		_block(k, (wide[k] - 2.0) * side, kind, PI / 2)


const SIZES := {"balseiro": Vector2(3.4, 3.4), "tombada": Vector2(1.8, 5.0), "tronqueira": Vector2(1.6, 5.2), "canoa": Vector2(0.8, 3.2), "pesqueiro": Vector2(1.9, 5.8), "barreira": Vector2(3.2, 2.2), "boias": Vector2(4.3, 0.5)} ## meia largura e meio comprimento
const ROOM := 3.8 ## folga entre o meio do barco e a coisa
static var _shut := {} ## ponto do curso -> faixas tomadas, em metros a partir do meio


static func _block(i: int, side: float, id: String, turn: float) -> void:
	var s: Vector2 = SIZES.get(id, Vector2(3, 3))
	var across := absf(cos(turn)) * s.x + absf(sin(turn)) * s.y
	var length := absf(sin(turn)) * s.x + absf(cos(turn)) * s.y
	for k in range(i - ceili((length + 7.0) / STEP), i + ceili((length + 7.0) / STEP) + 1):
		if k >= 0 and k < line.size():
			_shut.get_or_add(k, []).append(Vector2(side - across - ROOM, side + across + ROOM))


## A passagem livre mais perto do meio, ponto a ponto, e depois amaciada para virar curva.
static func _find_lane() -> void:
	var raw := PackedFloat32Array()
	raw.resize(line.size())
	for i: int in _shut:
		var best := 0.0
		var cost := INF
		var edge := wide[i] - 5.0
		for k in range(-int(edge), int(edge) + 1):
			var free: bool = _shut[i].all(func(b: Vector2) -> bool: return k <= b.x or k >= b.y)
			if free and absf(k) < cost:
				cost = absf(k)
				best = k
		raw[i] = best
	_lane = raw.duplicate()
	for i in line.size(): # quem já tem de desviar mantém o desvio; antes e depois, chega a ele aos poucos
		if _shut.has(i):
			continue
		for k in range(1, 9):
			for j: int in [i - k, i + k]:
				if j >= 0 and j < line.size() and _shut.has(j):
					var w := raw[j] * smoothstep(9.0, 0.0, k)
					if absf(w) > absf(_lane[i]):
						_lane[i] = w


## Rota de quem pilota sozinho: o meio do canal, já desviado. `ahead` em metros, para o norte.
static func way(i: float, ahead := 0.0) -> Vector2:
	var k := clampf(i + ahead / STEP, 0.0, line.size() - 1.001)
	var h := heading(k)
	return along(k) + Vector2(-h.y, h.x) * lerpf(_lane[int(k)], _lane[int(k) + 1], fmod(k, 1.0))


## Porto: do ponto em terra até a beira mais próxima, com o trapiche em T saindo dela e o barco encostado na ponta.
static func _port(land: Vector2, clearing: Vector2, raft: bool) -> Dictionary:
	var n := near(land)
	var i := int(n.y)
	var dir := (line[i] - land).normalized()
	var shore := land
	for k in 400:
		if inside(shore) >= 0.0:
			break
		shore += dir * 0.1
	var side := Vector2(-dir.y, dir.x)
	var p := {"land": land, "shore": shore, "dir": dir, "side": side, "clearing": clearing, "yaw": atan2(-dir.x, -dir.y), "at": i, "head": shore + dir * (PIER + 1.0)}
	var y := Relief.WATER + DECK
	p.raft = raft
	p.edge = PIER + 2.0
	if raft:
		p.head = shore + dir * RAFT
		p.edge = RAFT + 2.85
		decks.append([p.head, side, 4.1, 2.45, Relief.WATER + 0.625])
		return p
	decks.append([shore + dir * 0.9, side, 1.05, 4.3, y])
	decks.append([shore + dir * (PIER + 0.85), side, 3.6, 1.0, y])
	return p


## Onde fica o meio de um barco de meia boca `beam` encostado no porto, e o rumo dele: ao longo do rio, do lado de `toward`.
static func berth(id: String, beam: float, toward := Vector2.ZERO) -> Array:
	var p: Dictionary = ports[id]
	var at: Vector2 = p.shore + p.dir * (float(p.edge) + beam + 0.22)
	var way: Vector2 = p.side
	if way.dot(toward) < 0.0:
		way = -way
	return [Vector3(at.x, Relief.WATER, at.y), atan2(-way.x, -way.y)]


## Distância ao meio do canal, em que ponto do curso e a meia largura ali. Longe do rio, 999.
static func near(p: Vector2) -> Vector3:
	var best := Vector3(999.0, 0.0, 1.0)
	for i: int in _cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
		var a := line[i]
		var ab := line[i + 1] - a
		var k := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := (a + ab * k).distance_to(p)
		if d < best.x:
			best = Vector3(d, i + k, lerpf(wide[i], wide[i + 1], k))
	return best


## Metros para dentro da água; negativo em terra.
static func inside(p: Vector2) -> float:
	if line.is_empty() or p.y < north:
		return -999.0
	var n := near(p)
	return n.z - n.x


## Altura do terreno já com o leito; `h` é a que ele teria sem o rio, e `wobble` entorta a beira.
## `steep`: 0 a beira sobe em rampa; 1 é barranco, que a água comeu: sobe um metro e meio de uma vez e fica plano.
static func bed(p: Vector2, h: float, wobble: float, steep := 0.0) -> float:
	var s := inside(p)
	if s < -26.0:
		return h
	s += wobble
	if s <= 0.0:
		var ramp := lerpf(-s * 0.26, minf(-s, BANK) * 0.62 + maxf(0.0, -s - BANK) * 0.05, steep)
		return lerpf(Relief.WATER + 0.03 + ramp, h, smoothstep(2.0 + 3.0 * steep, 24.0, -s))
	return Relief.WATER - minf(DEEP, 0.05 + s * 0.40)


## Distância à boca do porto mais perto, em terra.
static func by_port(p: Vector2) -> float:
	var best := 999.0
	for q: Dictionary in ports.values():
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, q.land, q.shore + (q.dir as Vector2) * 9.0).distance_to(p))
	return best


static func depth(p: Vector3) -> float:
	return Relief.WATER - Relief.at(p.x, p.z)


## O mesmo ponto do curso, `ahead` metros adiante (para o norte), e o rumo ali.
static func along(i: float, ahead := 0.0) -> Vector2:
	var k := clampf(i + ahead / STEP, 0.0, line.size() - 1.001)
	return line[int(k)].lerp(line[int(k) + 1], fmod(k, 1.0))


static func heading(i: float) -> Vector2:
	var k := clampi(int(i), 1, line.size() - 2)
	return (line[k + 1] - line[k - 1]).normalized()


## Tábua do trapiche debaixo deste ponto: a altura dela, ou -INF.
static func deck(p: Vector3) -> float:
	for d in decks:
		var v := Vector2(p.x, p.z) - (d[0] as Vector2)
		var u := v.dot(d[1])
		if absf(u) < d[2] and absf(v.dot(Vector2(-d[1].y, d[1].x))) < d[3]:
			return d[4]
	return -INF


## Uma balsa parada também tem piso.
static func add_deck(at: Vector3, yaw: float, half: Vector2, y: float) -> void:
	decks.append([Vector2(at.x, at.z), Vector2(cos(yaw), -sin(yaw)), half.x, half.y, y])


## Balanço da água, em metros: três ondas baixas. O rio é calmo; quem o agita são os barcos.
static func wave(x: float, z: float, t: float) -> float:
	return 0.035 * sin(x * 0.42 + z * 0.23 + t * 1.25) + 0.022 * sin(z * 0.71 - x * 0.31 + t * 1.9) + 0.012 * sin(x * 1.3 + z * 1.1 - t * 2.7)


## Dá para ficar em pé ali? Na tábua, na margem ou na água rasa.
static func stand(p: Vector3) -> bool:
	return deck(p) > -INF or depth(p) < 0.95


## Quem está a pé não passa do raso: volta para onde dá pé.
static func hold(who: CharacterBody3D, delta: float) -> void:
	var p := who.global_position
	if p.z < north or depth(p) < WADE or deck(p) > -INF:
		return
	var up := Vector3(Relief.at(p.x + 1.0, p.z) - Relief.at(p.x - 1.0, p.z), 0, Relief.at(p.x, p.z + 1.0) - Relief.at(p.x, p.z - 1.0))
	if up.length() < 0.01:
		var n := near(Vector2(p.x, p.z))
		var c := line[int(n.y)]
		up = Vector3(p.x - c.x, 0, p.z - c.y)
	var out := up.normalized()
	var v := who.velocity
	who.global_position += out * maxf(0.8, -v.dot(out) * 1.05) * delta
