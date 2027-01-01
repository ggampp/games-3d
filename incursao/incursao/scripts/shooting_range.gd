class_name ShootingRange
extends World
## Campo de tiro: alvos de aço e de papel em distâncias medidas, objetos que quebram e uma
## mesa de testes em que se escolhe o objeto e a distância. O placar compara as armas.
## A linha de tiro fica em z = LINE e os alvos vão para -Z.

const LINE := -5.0
const DISTANCES := [10, 25, 50, 75, 90]
const PAD_X := 2.6
const ENEMY_HP := 75.0 ## vida de um inimigo da missão, para dizer quantos tiros ele aguenta
const RING := 0.045 ## largura de cada anel do alvo de papel
const BACK_IN := 5.0 ## segundos até um objeto quebrado voltar

## Objetos da mesa de testes: tipo em Breakables.KINDS, modelo e caixa de colisão.
## `stand` põe em cima do suporte; `tree` é uma espécie de World.TREES; `boom` explode.
const OBJECTS := [
	{"title": "Garrafa de vidro", "kind": "garrafa", "size": Vector3(0.09, 0.32, 0.09), "stand": true},
	{"title": "Lata", "kind": "lata", "size": Vector3(0.24, 0.27, 0.24), "stand": true},
	{"title": "Melancia", "kind": "melancia", "size": Vector3(0.32, 0.30, 0.32), "stand": true},
	{"title": "Vaso de barro", "kind": "vaso", "size": Vector3(0.40, 0.42, 0.40), "stand": true},
	{"title": "Boneco de palha", "kind": "manequim", "size": Vector3(0.50, 1.75, 0.34)},
	{"title": "Caixa de madeira", "kind": "caixa", "size": Vector3(1.08, 1.1, 1.08)},
	{"title": "Barril", "kind": "barril", "size": Vector3(0.60, 0.90, 0.60), "boom": true},
	{"title": "Botijão de gás", "kind": "botijao", "size": Vector3(0.38, 0.60, 0.38), "boom": true},
	{"title": "Geladeira", "kind": "geladeira", "size": Vector3(0.66, 1.55, 0.66)},
	{"title": "Pilha de pneus", "kind": "pneus", "size": Vector3(1.0, 0.85, 1.0)},
	{"title": "Muro de tijolos", "kind": "tijolos", "size": Vector3(1.35, 1.0, 0.42)},
	{"title": "Sacos de areia", "kind": "sacos", "size": Vector3(3.9, 1.0, 0.8)},
	{"title": "Pedra", "kind": "pedra", "size": Vector3(1.8, 0.95, 1.65)},
	{"title": "Tronco caído", "kind": "tronco", "size": Vector3(4.0, 0.9, 1.0), "scale": Vector3(2.15, 1.0, 0.95)},
	{"title": "Árvore comum", "tree": "carvalho", "h": 11.0},
	{"title": "Árvore gigante", "tree": "antigo", "h": 14.0},
	{"title": "Bambu", "tree": "bambu", "h": 1.05},
	{"title": "Paliçada", "kind": "palicada", "size": PALISADE},
	{"title": "Tora", "kind": "tronco", "size": Vector3(3.4, 0.42, 0.46), "scale": Vector3(1.83, 0.47, 0.44)},
	{"title": "Jipe abandonado", "kind": "jipe", "size": Vector3(1.75, 1.45, 3.9), "yaw": 0.9, "boom": true},
]

var slots: Array[Dictionary] = [] ## tudo que volta depois de quebrado
var steels: Array[Dictionary] = []
var sheets: Array[Dictionary] = []
var pad := {} ## a vaga da mesa de testes
var pick := 5
var far := 1 ## índice em DISTANCES
var last := {} ## último tiro
var log_: Array[Dictionary] = [] ## o que cada arma quebrou
var shots := 0
var hits := 0
var _gun := ""
var _hit_now := false
var _who: Operative
var _clock := 0.0
var _pad_sign: Label3D
var _pad_mark: MeshInstance3D


func build() -> void:
	start = Vector3(0, 0, LINE + 0.7)
	_begin()
	_light()
	_haze(CLIMAS[clima].merged({"density": 0.0035, "mist": 0.0}, true)) # os alvos de 90 m precisam aparecer
	wet = 0.0
	_ground()
	_trees()
	_undergrowth()
	_backdrop()
	_line()
	_steel_lane()
	_paper_lane()
	_stock()
	_bake_navigation()
	pad = _slot({}, Vector3.ZERO, 0.0)
	set_pad()
	breaks.struck.connect(_on_struck)
	Game.fired.connect(_on_fired)


# --- terreno -------------------------------------------------------------------------

## Chão plano: as distâncias são medidas.
func _lay(gm: Material) -> void:
	_mesh(_box_mesh(Vector3(180, 4, 260)), gm, Vector3(0, -2, 0))
	var s := BoxShape3D.new()
	s.size = Vector3(HALF_X * 2, 4, 260)
	_collider(s, Vector3(0, -2, 0))


func _mask_at(p: Vector2) -> float:
	var side := 1.0 - smoothstep(12.0, 17.0, absf(p.x))
	return 0.8 * side * smoothstep(-116.0, -110.0, p.y) * (1.0 - smoothstep(5.0, 9.0, p.y))


func _camp_trees() -> Array[Vector2]:
	return []


func _also() -> Array:
	return super() + ["carvalho", "antigo", "bambu"] # as da mesa de testes


func floor_of(p: Vector3) -> String: # fora da pista já é mata
	return "terra" if _mask_at(Vector2(p.x, p.z)) > 0.4 else "folha"


func path_dist(p: Vector2) -> float:
	return maxf(absf(p.x) - 18.0, maxf(p.y - 5.0, -112.0 - p.y))


func _is_clear(x: float, z: float, path_gap: float, _extra := 0.0) -> bool:
	return path_dist(Vector2(x, z)) > maxf(0.0, path_gap - 1.5)


func spawn_garrison() -> void:
	pass


## Linha de tiro: bancadas, faixa no chão, placas de distância e o barranco do fundo.
func _line() -> void:
	_barrier(Vector3(180, 6, 0.4), Vector3(0, 2, 3.8))
	var paint := mat(Color(0.75, 0.62, 0.2))
	_mesh(_box_mesh(Vector3(22, 0.02, 0.12)), paint, Vector3(0, 0.01, LINE))
	for x: float in [-7.0, -3.6, 5.6, 9.0]:
		var bench := _prop("bancada", Vector3(x, 0, LINE - 0.1), PI)
		var s := BoxShape3D.new()
		s.size = Vector3(1.5, 0.9, 0.75)
		breaks.add("ponte", _collider(s, Vector3(x, 0.45, LINE - 0.1)), Vector3(x, 0, LINE), 0.7, {"title": "Bancada", "node": bench})
	var wood := mat(Color(0.30, 0.21, 0.13))
	for d: int in DISTANCES:
		for sx: float in [-1.0, 1.0]:
			var at := Vector3(sx * 15.2, 0, LINE - d)
			_mesh(_box_mesh(Vector3(0.1, 1.5, 0.1)), wood, at + Vector3.UP * 0.75)
			_mesh(_box_mesh(Vector3(1.25, 0.55, 0.05)), wood, at + Vector3.UP * 1.6)
			_label("%d m" % d, at + Vector3(0, 1.6, 0.04), 120, 0.0036)
		_mesh(_box_mesh(Vector3(30, 0.015, 0.06)), mat(Color(0.52, 0.47, 0.36)), Vector3(0, 0.006, LINE - d))
	_pad_sign = _label("", Vector3.ZERO, 64, 0.004)
	_pad_mark = _mesh(_cyl(1.0, 1.0, 0.02, 32), mat(Color(0.42, 0.36, 0.25)), Vector3.ZERO)


func _label(text: String, at: Vector3, px: int, size: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = MenuSkin.FACE
	l.font_size = px
	l.pixel_size = size
	l.modulate = Color(0.95, 0.90, 0.76)
	l.outline_size = 18
	l.outline_modulate = Color(0.08, 0.07, 0.04, 0.9)
	l.position = at
	add_child(l)
	return l


# --- alvos fixos ----------------------------------------------------------------------

## Silhuetas de aço penduradas: balançam e soam, não quebram. A última corre de um lado a outro.
func _steel_lane() -> void:
	for t: Array in [[-5.0, 10], [-8.0, 25], [-10.0, 50], [-8.0, 75], [-4.0, 90], [7.0, 40, true]]:
		var moving: bool = t.size() > 2
		var root := Node3D.new()
		root.position = Vector3(t[0], 0, LINE - t[1])
		add_child(root)
		var iron := mat(Color(0.22, 0.21, 0.20), 0.6, 0.6)
		for sx: float in [-0.42, 0.42]:
			_mesh(_box_mesh(Vector3(0.06, 1.95, 0.06)), iron, Vector3(sx, 0.97, -0.05), Vector3.ZERO, root)
		_mesh(_box_mesh(Vector3(0.96, 0.06, 0.06)), iron, Vector3(0, 1.92, -0.05), Vector3.ZERO, root)
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 1.86, 0)
		root.add_child(pivot)
		var white := mat(Color(0.86, 0.85, 0.80), 0.55, 0.3)
		for p: Array in [["corpo", Vector3(0.46, 0.76, 0.02), Vector3(0, -0.70, 0)], ["cabeça", Vector3(0.21, 0.25, 0.02), Vector3(0, -0.17, 0)]]:
			_mesh(_box_mesh(p[1]), white, p[2], Vector3.ZERO, pivot)
			var shape := BoxShape3D.new()
			shape.size = p[1]
			var body := StaticBody3D.new()
			body.collision_layer = Game.L_WORLD
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			body.position = p[2]
			pivot.add_child(body)
			var rec := breaks.add("aco", body, root.position, 0.5, {"title": "Alvo de aço", "zone": p[0], "steel": steels.size()})
			if moving:
				rec.nomark = true
		_mesh(_cyl(0.09, 0.09, 0.004, 20), mat(Color(0.72, 0.16, 0.10)), Vector3(0, -0.60, 0.013), Vector3(PI / 2, 0, 0), pivot)
		steels.append({"root": root, "pivot": pivot, "ang": 0.0, "vel": 0.0, "moving": moving})


## Folhas com anéis: valem pontos e mostram o agrupamento.
func _paper_lane() -> void:
	var img := Image.create(256, 340, false, Image.FORMAT_RGB8)
	for y in 340:
		for x in 256:
			var r := Vector2((x - 127.5) / 256.0 * 0.95, (y - 169.5) / 340.0 * 1.26).length() / RING
			var c := Color(0.90, 0.87, 0.78)
			if r < 5.0:
				c = Color(0.13, 0.13, 0.12)
			if r < 1.0:
				c = Color(0.70, 0.17, 0.11)
			if r < 10.05 and absf(r - roundf(r)) < 0.045 and roundf(r) > 0.0:
				c = Color(0.78, 0.75, 0.66) if r < 5.05 else Color(0.32, 0.30, 0.26)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wood := mat(Color(0.34, 0.24, 0.15))
	for t: Array in [[-6.0, 15], [-7.4, 30]]:
		var at := Vector3(t[0], 1.35, LINE - t[1])
		for sx: float in [-0.5, 0.5]:
			_mesh(_box_mesh(Vector3(0.05, 2.0, 0.05)), wood, Vector3(at.x + sx, 1.0, at.z - 0.04))
		var q := QuadMesh.new()
		q.size = Vector2(0.95, 1.26)
		_mesh(q, m, at)
		var s := BoxShape3D.new()
		s.size = Vector3(0.95, 1.26, 0.02)
		var sheet := {"at": at, "holes": [] as Array[Vector2], "points": 0}
		sheets.append(sheet)
		breaks.add("papel", _collider(s, at - Vector3(0, 0, 0.012)), Vector3(at.x, 0, at.z), 0.5, {"title": "Alvo de papel", "sheet": sheet})


## Objetos espalhados à direita, que voltam sozinhos.
func _stock() -> void:
	var table := Vector3(9.5, 0, LINE - 13)
	_prop("bancada", table, 0.0)
	var s := BoxShape3D.new()
	s.size = Vector3(1.5, 0.78, 0.75)
	breaks.add("ponte", _collider(s, table + Vector3.UP * 0.39), table, 0.7, {"title": "Bancada"})
	var top := 0.80
	for i in 4:
		_slot(OBJECTS[0], table + Vector3(-0.62 + i * 0.2, top, 0.12), 0.0)
	_slot(OBJECTS[1], table + Vector3(0.25, top, 0.12), 0.4)
	_slot(OBJECTS[2], table + Vector3(0.58, top, 0.0), 0.8)
	for o: Array in [[3, Vector3(7.4, 0, -12), 0.0], [6, Vector3(12.0, 0, -15), 0.3], [7, Vector3(13.2, 0, -14.2), 0.0], [8, Vector3(11.6, 0, -20), -0.35],
			[9, Vector3(8.6, 0, -21), 0.0], [10, Vector3(13.6, 0, -24), -0.3], [4, Vector3(7.0, 0, -17), 0.0], [5, Vector3(9.8, 0, -26), 0.4], [19, Vector3(12.0, 0, -36), 0.9],
			[18, Vector3(-13.0, 0, -7), 0.0], [11, Vector3(-13.0, 0, -14), 0.0], [5, Vector3(-13.0, 0, -21), 0.0], [17, Vector3(-13.0, 0, -28), 0.0]]: # à esquerda, a pista de obstáculos
		_slot(OBJECTS[o[0]], (o[1] as Vector3) + Vector3(0, 0, LINE), o[2])
	for slot in slots:
		_fill_slot(slot)


# --- objetos --------------------------------------------------------------------------

func _slot(what: Dictionary, pos: Vector3, yaw: float) -> Dictionary:
	var s := {"what": what, "pos": pos, "yaw": yaw, "rec": {}, "wait": 0.0, "extra": []}
	slots.append(s)
	return s


func _fill_slot(s: Dictionary) -> void:
	var what: Dictionary = s.what
	var pos: Vector3 = s.pos
	s.wait = 0.0
	if what.has("tree"):
		_plant_tree(s)
		return
	if what.get("stand", false) and s == pad:
		s.extra.append(_mesh(_box_mesh(Vector3(0.5, 0.9, 0.5)), mat(Color(0.33, 0.24, 0.15)), pos + Vector3.UP * 0.45))
		var b := BoxShape3D.new()
		b.size = Vector3(0.5, 0.9, 0.5)
		var under := _collider(b, pos + Vector3.UP * 0.45)
		breaks.add("ponte", under, pos, 0.3, {"title": "Suporte"})
		s.extra.append(under)
		pos.y = 0.9
	var size: Vector3 = what.size
	var node := _prop(what.kind, pos, s.yaw)
	node.scale = what.get("scale", Vector3.ONE)
	if what.kind == "garrafa":
		breaks.glassy(node)
	var shape := BoxShape3D.new()
	shape.size = size
	var extra := {"node": node, "model": what.kind, "title": what.title}
	if what.has("boom"):
		extra.on_break = func() -> void: _boom.call_deferred(pos + Vector3.UP * 0.4, 5.0 if what.kind != "jipe" else 7.0)
	s.rec = breaks.add(what.kind, _collider(shape, pos + Vector3.UP * size.y * 0.5, s.yaw), pos, maxf(size.x, size.z) * 0.5, extra)
	s.rec.full = s.rec.hp


func _boom(at: Vector3, r: float) -> void:
	Game.explode(at, r, 80.0)


## Uma árvore só, da mesma floresta que a mata usa.
func _plant_tree(s: Dictionary) -> void:
	var kind: String = s.what.tree
	var h: float = s.what.h
	var wide := h * float(TREES[kind].r) if kind != "bambu" else 0.55
	var xf := Transform3D(Basis.from_scale(Vector3.ONE * h), s.pos + Vector3.DOWN * 0.05)
	var shape := CylinderShape3D.new()
	shape.radius = wide
	shape.height = 6.0
	breaks.add_tree(kind, _collider(shape, s.pos + Vector3.UP * 3.0), xf, xf, forest.plant(kind, xf, xf), wide, Vector3(s.pos.x, wide, s.pos.z))
	s.rec = breaks.recs[-1]
	s.rec.title = s.what.title
	s.rec.full = s.rec.hp


## Tira o que há em uma vaga, inteiro ou em pedaços.
func _clear_slot(s: Dictionary) -> void:
	if not s.rec.is_empty():
		breaks.discard(s.rec)
	s.rec = {}
	for n: Variant in s.extra:
		if is_instance_valid(n):
			breaks.by_body.erase(n)
			n.queue_free()
	s.extra.clear()
	breaks.tidy(s.pos, 5.0 if s == pad else 1.6)


## Troca o objeto ou a distância da mesa de testes.
func set_pad(step_object := 0, step_far := 0) -> void:
	pick = posmod(pick + step_object, OBJECTS.size())
	far = posmod(far + step_far, DISTANCES.size())
	if not pad.what.is_empty():
		_clear_slot(pad)
	pad.what = OBJECTS[pick]
	pad.pos = Vector3(PAD_X, 0, LINE - DISTANCES[far])
	pad.yaw = pad.what.get("yaw", 0.0)
	_pad_mark.position = pad.pos + Vector3.UP * 0.01
	_pad_sign.position = pad.pos + Vector3(-2.6 - 0.02 * DISTANCES[far], 0.6 + 0.01 * DISTANCES[far], 0.6)
	_pad_sign.text = "%s\n%d m" % [pad.what.title, DISTANCES[far]]
	_pad_sign.pixel_size = 0.004 + 0.00012 * DISTANCES[far]
	_fill_slot(pad)


## Põe tudo de volta e zera o placar.
func reset_all() -> void:
	for s in slots:
		_clear_slot(s)
		_fill_slot(s)
	breaks.wipe_marks()
	for sheet in sheets:
		sheet.holes.clear()
		sheet.points = 0
	log_.clear()
	last = {}
	shots = 0
	hits = 0


# --- placar ---------------------------------------------------------------------------

func _on_struck(rec: Dictionary, at: Vector3, damage: float) -> void:
	var from := Game.player.chest()
	var now := {"title": rec.get("title", ""), "dist": Game.flat_dist(at, from), "damage": damage, "at": at, "age": 0.0, "note": ""}
	if rec.is_empty() or now.title == "":
		if not _hit_now and not _showing_hit():
			last = now.merged({"title": "Chão" if rec.is_empty() else "Cenário", "miss": true}, true)
		return
	_hit_now = true
	if rec.has("steel"):
		var head: bool = rec.zone == "cabeça"
		var real := damage * (2.2 if head else 1.0)
		var n := ceili(ENEMY_HP / real)
		now.damage = real
		now.title = "Alvo de aço, %s" % rec.zone
		now.note = "Um inimigo cairia com %d %s assim" % [n, "tiro" if n == 1 else "tiros"]
		var st: Dictionary = steels[rec.steel]
		st.vel -= clampf(damage * 0.05, 0.6, 3.0)
	elif rec.has("sheet"):
		var sheet: Dictionary = rec.sheet
		var hole := Vector2(at.x - sheet.at.x, at.y - sheet.at.y)
		var points := clampi(10 - int(hole.length() / RING), 0, 10)
		sheet.holes.append(hole)
		sheet.points += points
		now.points = points
		now.sheet = sheet
		now.note = "Total: %d pontos em %d %s" % [sheet.points, sheet.holes.size(), "tiro" if sheet.holes.size() == 1 else "tiros"]
	elif rec.has("full"):
		if not rec.has("first"):
			rec.first = _clock
			rec.count = 0
			rec.gun = Game.player.weapon.name
		if rec.gun != Game.player.weapon.name:
			rec.gun = "várias armas"
		if rec.get("tick", -1.0) != _clock: # os chumbos de um cartucho contam como um tiro
			rec.count += 1
			rec.tick = _clock
		now.left = maxf(0.0, rec.hp)
		now.full = rec.full
		if rec.hp <= 0.0:
			if not rec.has("logged"):
				rec.logged = true
				var secs: float = _clock - rec.first
				now.note = "Quebrou com %d %s em %s s" % [rec.count, "tiro" if rec.count == 1 else "tiros", ("%.1f" % secs).replace(".", ",")]
				log_.push_front({"gun": rec.gun, "title": rec.title, "n": rec.count, "secs": secs, "dist": now.dist})
				if log_.size() > 7:
					log_.pop_back()
		else:
			var n := ceili(rec.hp / damage)
			now.note = "Faltam uns %d %s" % [n, "tiro" if n == 1 else "tiros"]
	last = now


## O último acerto fica na tela um tempo antes de um tiro perdido tomar o lugar.
func _showing_hit() -> bool:
	return not last.is_empty() and not last.has("miss") and last.age < 3.0


## Maior distância entre dois furos.
static func spread_of(holes: Array[Vector2]) -> float:
	var best := 0.0
	for i in holes.size():
		for j in range(i + 1, holes.size()):
			best = maxf(best, holes[i].distance_to(holes[j]))
	return best


func _on_fired(_from: Vector3, to: Vector3) -> void:
	shots += 1
	if _hit_now:
		hits += 1
	elif (last.is_empty() or last.age > 0.0) and not _showing_hit(): # nem chão nem alvo: passou do alcance ou foi para o céu
		last = {"title": "Sem acerto", "miss": true, "dist": Game.flat_dist(to, Game.player.global_position), "damage": 0.0, "at": to, "age": 0.0,
			"note": "O alcance desta arma é de %d m" % int(Game.player.weapon.range)}
	_hit_now = false


func _physics_process(delta: float) -> void:
	_clock += delta
	if not last.is_empty():
		last.age += delta
	_take_turns()
	var p := Game.player
	if p.weapon.model != _gun: # a precisão é de cada arma
		_gun = p.weapon.model
		shots = 0
		hits = 0
	p.reserve = p.weapon.reserve # munição à vontade
	p.ability_wait = minf(p.ability_wait, 4.0)
	for o in Game.squad:
		o.hp = o.max_hp
	for st in steels:
		st.vel += (-st.ang * 42.0 - st.vel * 1.3) * delta
		st.ang = clampf(st.ang + st.vel * delta, -1.1, 1.1)
		st.pivot.rotation.x = -st.ang
		if st.moving:
			st.root.position.x = 8.0 + sin(_clock * 0.55) * 3.6
	for s in slots:
		if not s.rec.is_empty() and s.rec.broken:
			s.wait += delta
			if s.wait > BACK_IN and Game.flat_dist(s.pos, p.global_position) > 2.0:
				_clear_slot(s)
				_fill_slot(s)


## Quem assume o controle vai para a linha; os outros dois esperam atrás.
func _take_turns() -> void:
	var p := Game.player
	if p == _who:
		return
	Game.following = false
	if _who:
		p.global_position = _who.global_position
	_who = p
	var side := -1.0
	for o in Game.squad:
		o.velocity = Vector3.ZERO
		if o != p:
			o.global_position = Vector3(side * 8.0, 0.05, LINE + 4.5)
			o.hold_pos = o.global_position
			o.rotation.y = -side * 0.3
			side = 1.0
	Game.camera.snap()
