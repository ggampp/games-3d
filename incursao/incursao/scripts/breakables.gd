class_name Breakables
extends Node3D

signal struck(rec: Dictionary, at: Vector3, damage: float) ## bala que acertou algo; vazio = chão

## Cenário que quebra com tiros e explosões. Cada coisa registrada tem uma resistência:
## árvore tomba e deixa o toco, caixa e pedra viram pedaços, lona desaba, planta é ceifada.
## O que tem PIECES é montado em pedaços ligados aos vizinhos. O tiro trinca e solta só os da área
## atingida; o que ficou sem apoio até o chão cai junto, e quando sobra pouco o resto desaba. São três
## camadas: pedaço grande com física de verdade (Jolt), lasca, e poeira. Cada material reage do seu jeito.
## A malha de navegação não muda: o toco fica no lugar da árvore, e onde havia uma caixa
## a IA continua dando a volta. A ponte não quebra, senão a missão poderia ficar sem saída.

## Resistência (um tiro de fuzil tira uns 30), cor das lascas, cor do miolo, som.
## Árvore e bambu calculam a resistência pela grossura do tronco.
const KINDS := {
	"chao": {"chip": Color(0.24, 0.18, 0.11), "core": Color(0.2, 0.15, 0.1), "snd": "terra", "dust": Color(0.36, 0.30, 0.21, 0.6)},
	"ponte": {"chip": Color(0.45, 0.33, 0.21), "core": Color(0.5, 0.37, 0.24), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"arvore": {"chip": Color(0.60, 0.45, 0.28), "core": Color(0.70, 0.54, 0.34), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"bambu": {"chip": Color(0.55, 0.55, 0.25), "core": Color(0.70, 0.66, 0.40), "snd": "madeira", "dust": Color(0.42, 0.40, 0.24, 0.4)},
	"toco": {"hp": 320.0, "chip": Color(0.60, 0.45, 0.28), "core": Color(0.70, 0.54, 0.34), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"tora": {"hp": 260.0, "chip": Color(0.60, 0.45, 0.28), "core": Color(0.70, 0.54, 0.34), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"caixa": {"hp": 230.0, "chip": Color(0.48, 0.36, 0.23), "core": Color(0.38, 0.28, 0.18), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"palicada": {"hp": 760.0, "chip": Color(0.50, 0.37, 0.23), "core": Color(0.62, 0.47, 0.30), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"tronco": {"hp": 620.0, "chip": Color(0.50, 0.37, 0.23), "core": Color(0.42, 0.31, 0.20), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"sacos": {"hp": 900.0, "chip": Color(0.55, 0.46, 0.31), "core": Color(0.30, 0.25, 0.17), "snd": "terra", "dust": Color(0.66, 0.56, 0.38, 0.75)},
	"pedra": {"hp": 1900.0, "chip": Color(0.42, 0.42, 0.38), "core": Color(0.28, 0.30, 0.29), "snd": "pedra", "dust": Color(0.55, 0.54, 0.48, 0.65)},
	"fogueira": {"hp": 420.0, "chip": Color(0.28, 0.24, 0.20), "core": Color(0.24, 0.20, 0.17), "snd": "pedra", "dust": Color(0.40, 0.38, 0.35, 0.6)},
	"mesa": {"hp": 420.0, "chip": Color(0.34, 0.32, 0.26), "core": Color(0.25, 0.23, 0.18), "snd": "metal", "dust": Color(0.35, 0.33, 0.30, 0.5)},
	"municao": {"hp": 200.0, "chip": Color(0.36, 0.36, 0.22), "core": Color(0.30, 0.28, 0.18), "snd": "metal", "dust": Color(0.36, 0.33, 0.25, 0.5)},
	"mastro": {"hp": 520.0, "chip": Color(0.9, 0.7, 0.35), "core": Color(0.3, 0.3, 0.3), "snd": "metal", "dust": Color(0.4, 0.4, 0.4, 0.4)},
	# campo de tiro
	"aco": {"chip": Color(1.0, 0.8, 0.4), "core": Color(0.42, 0.42, 0.42), "snd": "aco", "dust": Color(0.55, 0.55, 0.55, 0.4)},
	"papel": {"chip": Color(0.88, 0.85, 0.76), "core": Color(0.75, 0.72, 0.62), "snd": "palha", "dust": Color(0.8, 0.78, 0.7, 0.3)},
	"garrafa": {"hp": 12.0, "chip": Color(0.30, 0.48, 0.28), "core": Color(0.28, 0.45, 0.27), "snd": "vidro", "end": "vidro", "dust": Color(0.6, 0.7, 0.6, 0.25)},
	"lata": {"hp": 12.0, "chip": Color(0.7, 0.7, 0.68), "core": Color(0.4, 0.4, 0.38), "snd": "lata", "end": "lata", "dust": Color(0.6, 0.6, 0.6, 0.25)},
	"melancia": {"hp": 26.0, "chip": Color(0.78, 0.14, 0.12), "core": Color(0.80, 0.16, 0.13), "snd": "fruta", "end": "fruta", "dust": Color(0.75, 0.2, 0.18, 0.5)},
	"vaso": {"hp": 48.0, "chip": Color(0.62, 0.33, 0.20), "core": Color(0.60, 0.33, 0.21), "snd": "barro", "end": "barro", "dust": Color(0.6, 0.42, 0.3, 0.5)},
	"manequim": {"hp": 340.0, "chip": Color(0.78, 0.66, 0.38), "core": Color(0.72, 0.60, 0.34), "snd": "palha", "end": "queda", "dust": Color(0.7, 0.62, 0.42, 0.5)},
	"barril": {"hp": 230.0, "chip": Color(1.0, 0.75, 0.35), "core": Color(0.22, 0.20, 0.18), "snd": "metal", "end": "metal", "dust": Color(0.45, 0.3, 0.25, 0.4)},
	"conteiner": {"hp": 520.0, "chip": Color(0.80, 0.78, 0.70), "core": Color(0.45, 0.34, 0.18), "snd": "metal", "end": "metal", "dust": Color(0.45, 0.36, 0.22, 0.45)},
	"botijao": {"hp": 150.0, "chip": Color(1.0, 0.75, 0.35), "core": Color(0.25, 0.25, 0.26), "snd": "metal", "end": "metal", "dust": Color(0.4, 0.42, 0.45, 0.4)},
	"geladeira": {"hp": 430.0, "chip": Color(0.85, 0.84, 0.78), "core": Color(0.45, 0.45, 0.42), "snd": "metal", "end": "quebra", "dust": Color(0.65, 0.64, 0.6, 0.4)},
	"pneus": {"hp": 1300.0, "chip": Color(0.09, 0.09, 0.09), "core": Color(0.08, 0.08, 0.08), "snd": "borracha", "end": "queda", "dust": Color(0.25, 0.24, 0.22, 0.4)},
	"tijolos": {"hp": 760.0, "chip": Color(0.58, 0.28, 0.19), "core": Color(0.52, 0.27, 0.19), "snd": "pedra", "end": "racha", "dust": Color(0.62, 0.42, 0.34, 0.65)},
	"material": {"hp": 520.0, "chip": Color(0.42, 0.36, 0.25), "core": Color(0.25, 0.22, 0.16), "snd": "madeira", "end": "quebra", "dust": Color(0.42, 0.36, 0.26, 0.5)}, # equipamento do acampamento: queima no lugar
	"utilitario": {"hp": 2600.0, "chip": Color(1.0, 0.75, 0.35), "core": Color(0.2, 0.2, 0.18), "snd": "metal", "end": "metal", "dust": Color(0.4, 0.4, 0.35, 0.4)},
	"escavadeira": {"hp": 4400.0, "chip": Color(1.0, 0.75, 0.35), "core": Color(0.2, 0.2, 0.18), "snd": "aco", "end": "metal", "dust": Color(0.45, 0.36, 0.22, 0.4)},
	"jipe": {"hp": 2600.0, "chip": Color(1.0, 0.75, 0.35), "core": Color(0.2, 0.2, 0.18), "snd": "metal", "end": "metal", "dust": Color(0.4, 0.4, 0.35, 0.4)},
	# acampamentos inimigos (campo.gd): palha e tábua desabam, máquina e madeirame ficam queimados, torre e mastro tombam
	"palhoca": {"hp": 900.0, "chip": Color(0.50, 0.40, 0.24), "core": Color(0.30, 0.23, 0.14), "snd": "madeira", "dust": Color(0.48, 0.40, 0.28, 0.5)},
	"maquina": {"hp": 1500.0, "chip": Color(1.0, 0.75, 0.35), "core": Color(0.2, 0.2, 0.18), "snd": "metal", "end": "metal", "dust": Color(0.4, 0.36, 0.3, 0.4)},
	"madeirame": {"hp": 1000.0, "chip": Color(0.48, 0.36, 0.23), "core": Color(0.38, 0.28, 0.18), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"torre": {"hp": 1500.0, "chip": Color(0.50, 0.37, 0.23), "core": Color(0.42, 0.31, 0.20), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"terra": {"chip": Color(0.46, 0.34, 0.20), "core": Color(0.4, 0.3, 0.18), "snd": "terra", "dust": Color(0.56, 0.44, 0.28, 0.7)},
	"pilha": {"chip": Color(0.50, 0.37, 0.23), "core": Color(0.42, 0.31, 0.20), "snd": "madeira", "dust": Color(0.42, 0.34, 0.24, 0.5)},
	"lona": {"hp": 700.0, "chip": Color(0.30, 0.31, 0.20), "core": Color(0.07, 0.07, 0.05), "snd": "terra", "dust": Color(0.45, 0.42, 0.32, 0.4)},
}
## Em quantos pedaços cada modelo se parte, a espessura da casca (0 = maciço) e o jeito do corte: "tabua" separa
## cada face em tábuas, "fibra" faz lascas no sentido do comprimento; "estacas" parte cada tronco da paliçada em dois; sem nada, cacos irregulares.
const PIECES := {"caixa": [16, 0.05, "tabua"], "sacos": [30, 0.0], "pedra": [26, 0.0], "tronco": [18, 0.12, "fibra"], "palicada": [15, 0.0, "estacas"], "fogueira": [14, 0.07], "mesa_radio": [10, 0.03], "caixa_municao": [10, 0.03, "tabua"],
	"garrafa": [16, 0.006], "melancia": [14, 0.0], "vaso": [13, 0.025], "manequim": [14, 0.0], "barril": [9, 0.012], "conteiner": [14, 0.02], "botijao": [8, 0.02], "geladeira": [12, 0.035], "pneus": [12, 0.07], "tijolos": [28, 0.0],
	"suprimentos": [20, 0.05], "estante": [16, 0.03], "bau_municao": [16, 0.04, "tabua"], "caixa_reforcada": [16, 0.04, "tabua"], "caixa_metal": [10, 0.02, "tabua"], "beliche": [14, 0.04], "beliche_velho": [14, 0.04],
	"cama_ferro": [9, 0.03], "cama_rustica": [9, 0.04], "cama_velha": [9, 0.04],
	"caixotes_bicho": [18, 0.03, "tabua"], "gaiolas": [14, 0.02], "fardos": [18, 0.0], "sacos_carvao": [18, 0.0], "carotes": [9, 0.012], "mesa_ouro": [10, 0.03], "mesa_caca": [10, 0.03],
	"bancada_lab": [10, 0.02], "terrarios": [14, 0.012], "tabuas": [16, 0.0, "fibra"], "tambores": [12, 0.015]}
## Como cada material se comporta, pelo som dele em KINDS. `grip`: quanto os pedaços se seguram, sobre a
## parte de cada um na resistência total; `spread`: quanto do tiro passa aos vizinhos; `keep`: com menos que
## isto de pé, o resto desaba; `mass` em kg por metro cúbico; `bounce`; `chip`, o tamanho da lasca.
const STUFF := {
	"madeira": {"grip": 2.6, "spread": 0.28, "keep": 0.35, "mass": 500.0, "bounce": 0.18, "chip": Vector3(0.12, 0.010, 0.018)}, # racha em lascas compridas
	"terra": {"grip": 2.0, "spread": 0.20, "keep": 0.35, "mass": 1500.0, "bounce": 0.0, "chip": Vector3(0.022, 0.016, 0.020)}, # vaza e murcha
	"pedra": {"grip": 1.8, "spread": 0.35, "keep": 0.35, "mass": 2300.0, "bounce": 0.10, "chip": Vector3(0.045, 0.030, 0.036)},
	"metal": {"grip": 3.2, "spread": 0.15, "keep": 0.50, "mass": 900.0, "bounce": 0.28, "chip": Vector3(0.05, 0.004, 0.012)}, # solta faísca
	"barro": {"grip": 1.2, "spread": 0.60, "keep": 0.60, "mass": 1700.0, "bounce": 0.08, "chip": Vector3(0.04, 0.010, 0.03)},
	"palha": {"grip": 2.2, "spread": 0.20, "keep": 0.40, "mass": 120.0, "bounce": 0.05, "chip": Vector3(0.09, 0.004, 0.006)},
	"borracha": {"grip": 3.0, "spread": 0.10, "keep": 0.40, "mass": 600.0, "bounce": 0.35, "chip": Vector3(0.05, 0.014, 0.018)},
	"fruta": {"grip": 1.0, "spread": 0.80, "keep": 0.80, "mass": 900.0, "bounce": 0.05, "chip": Vector3(0.03, 0.020, 0.024)},
	"vidro": {"grip": 0.1, "spread": 1.00, "keep": 1.00, "mass": 2400.0, "bounce": 0.10, "chip": Vector3(0.035, 0.003, 0.028)}, # estilhaça de uma vez
}
const MAX_ROLLING := 40 ## pedaços com física ao mesmo tempo; os outros caem do jeito simples
const BIG := 0.34 ## diagonal, em metros, a partir da qual o pedaço tem física
const BLAST := 5.0 ## explosão contra o cenário vale isto a mais
const Marcas := preload("res://scripts/marcas.gd") ## o desenho do furo em cada material
const MAX_MARKS := 220
const TORRAO := Color(0.075, 0.045, 0.026) ## terra que o tiro espirra
const MAX_CHIPS := 240
const MAX_CHUNKS := 130
const MAX_FALLEN := 26
const CELL := 4.0

static var _broken_up := {} ## modelo -> pedaços prontos; serve para todas as partidas
static var _tasks := {}
static var _cuts := {} ## modelo -> onde a tarefa que o corta deixa o resultado
static var cut_ms := {} ## quanto demorou o corte de cada modelo, para os testes
static var _tris := {} ## modelo -> malha para achar o ponto exato do furo

var recs: Array[Dictionary] = []
var by_body := {}
var species := {} ## espécie -> {profile, sides, flute, bark, crown, leaf e o que forest.gd usa}
var forest: Forest
var plants := {} ## quadrado do mapa -> plantas que uma bala pode ceifar
var falling: Array[Dictionary] = []
var fallen: Array[Dictionary] = []
var chunks: Array[Dictionary] = []
var _yard: Node3D ## onde ficam os corpos dos pedaços com física
var felled := 0
var _dice := RandomNumberGenerator.new()
var _marks: MultiMesh
var _mark_owner: Array[Dictionary] = []
var _mark_i := 0
var _chips: MultiMesh
var _chip: Array[Dictionary] = []
var _chip_i := 0
var _sound_at := {}
var _warm := {} ## modelo -> [material, cor do miolo]: pedaços que ainda viram malha, um por quadro
var _cores := {}


func _ready() -> void:
	_dice.seed = 31
	_yard = Node3D.new()
	add_child(_yard)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_marks = _pool(quad, Marcas.material(), MAX_MARKS, true)
	_mark_owner.resize(MAX_MARKS)
	var solid := StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.roughness = 0.9
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_chips = _pool(box, solid, MAX_CHIPS)
	for i in MAX_CHIPS:
		_chip.append({"left": 0.0})


func _pool(mesh: Mesh, material: Material, n: int, custom := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, _none())
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400))
	add_child(node)
	return mm


func _none(at := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at)


# --- cadastro -----------------------------------------------------------------------

## Registra algo que quebra. `extra`: node, cover (registro em Game.covers), model, extras (o que some junto).
func add(kind: String, body: CollisionObject3D, pos: Vector3, r: float, extra := {}) -> Dictionary:
	var rec := {"kind": kind, "body": body, "pos": pos, "r": r, "hp": KINDS[kind].get("hp", INF), "broken": false, "marks": [], "cut": -1.0}
	rec.merge(extra, true)
	by_body[body] = rec
	if rec.hp < INF:
		recs.append(rec)
	var id: String = rec.get("model", "")
	if PIECES.has(id):
		_prepare(id, _mesh_of(rec.node).mesh)
		if not _warm.has(id):
			_warm[id] = [_mesh_of(rec.node).get_active_material(0), KINDS[kind].core]
		_tri(_mesh_of(rec.node).mesh) # já pronta para o primeiro tiro
	return rec


## Árvore da mata: `id` é o número dela em Forest e `r`, o raio do tronco.
func add_tree(kind: String, body: CollisionObject3D, xf_trunk: Transform3D, xf_crown: Transform3D, id: int, r: float, cover: Vector3) -> void:
	var rec := add("bambu" if World.clump(kind) else "arvore", body, xf_trunk.origin + Vector3.UP * 0.05, cover.y,
		{"species": kind, "xf_trunk": xf_trunk, "xf_crown": xf_crown, "tree": id, "canopy": xf_crown * (species[kind].crown as Mesh).get_aabb().get_center(), "cover": cover})
	rec.hp = 200.0 if World.clump(kind) else 130.0 + 3300.0 * r * r + 350.0 * r
	recs.append(rec)


func add_plant(mm: MultiMesh, i: int, pos: Vector3, h: float, r: float, bush := {}, node: Node3D = null) -> void:
	var key := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	if not plants.has(key):
		plants[key] = []
	plants[key].append({"mm": mm, "i": i, "pos": pos, "h": h, "r": r, "lives": 5 if node else 2, "bush": bush, "node": node})


func _mesh_of(n: Node3D) -> MeshInstance3D:
	return n if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)[0]


# --- dano ---------------------------------------------------------------------------

## Uma bala bateu no cenário.
func hit(body: Object, at: Vector3, normal: Vector3, dir: Vector3, damage: float) -> void:
	var rec: Dictionary = by_body.get(body, {})
	var look: Dictionary = KINDS[rec.get("kind", "chao")]
	if not rec.get("broken", false):
		_mark(rec, at, normal, dir, look)
	var lasca: Color = TORRAO if rec.is_empty() else look.chip
	_spray(at, normal, lasca, 4 if look.snd != "terra" else 3, 2.6, false, STUFF.get(look.snd, STUFF.madeira).chip)
	Fx.puff(at, look.dust)
	_sound(look.snd, at)
	if rec.get("model", "") == "barraco_lona" and Game.world.get("panos"):
		Game.world.panos.tranco(at, dir)
	if rec.is_empty() or rec.broken:
		struck.emit(rec, at, damage)
		return
	if rec.has("canopy") and _dice.randf() < 0.35: # a copa sente a pancada
		_leaves(rec.canopy - Vector3.UP * 0.8, rec.species, 2, 1.2)
	hurt(rec, damage, dir, at)
	struck.emit(rec, at, damage)


func hurt(rec: Dictionary, damage: float, dir: Vector3, at: Vector3, power := 1.0) -> void:
	if rec.broken:
		return
	rec.hp -= damage
	var y := clampf(at.y - (rec.pos as Vector3).y, 0.45, 1.9) # a árvore parte onde levou mais tiros
	rec.cut = y if rec.cut < 0.0 else lerpf(rec.cut, y, 0.25)
	if rec.hp > 0.0 and not (PIECES.has(rec.get("model", "")) and _chip_away(rec, damage, dir, at, power)):
		return
	rec.broken = true
	var flat := Vector3(dir.x, 0, dir.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD.rotated(Vector3.UP, _dice.randf() * TAU)
	_remove(rec)
	match rec.kind:
		"arvore", "bambu": _fell(rec, flat)
		"mastro", "torre": _topple(rec, flat)
		"lona", "palhoca": _collapse(rec, flat)
		"tora": _split_log(rec, flat, power)
		"lata": _fling(rec, flat, power)
		"jipe", "utilitario", "escavadeira", "maquina", "madeirame": _burn(rec)
		"material" when not PIECES.has(rec.get("model", "")): _burn(rec)
		_: _shatter(rec, flat, power)


## Explosão: pega tudo em volta, abre uma cratera na grama e ceifa as plantas.
func blast(pos: Vector3, radius: float, damage: float) -> void:
	for rec: Dictionary in recs.duplicate():
		var away: Vector3 = rec.pos - pos
		away.y = 0
		var d := maxf(0.0, away.length() - float(rec.r))
		if d < radius:
			hurt(rec, damage * BLAST * (1.0 - 0.6 * d / radius), away, (rec.pos as Vector3) + Vector3.UP * 0.7, 2.2)
	for x in range(floori((pos.x - radius) / CELL), floori((pos.x + radius) / CELL) + 1):
		for z in range(floori((pos.z - radius) / CELL), floori((pos.z + radius) / CELL) + 1):
			for p: Dictionary in plants.get(Vector2i(x, z), []).duplicate():
				if Game.flat_dist(p.pos, pos) < radius * 0.6:
					_mow(p, 99)
	if pos.z < World.BANK_N or pos.z > World.BANK_S:
		_spray(pos + Vector3.UP * 0.2, Vector3.UP, KINDS.chao.chip, 14, 7.0)
		Game.world.crater(pos, radius * 0.36)
	if Game.world.vento: # a onda da explosão deita o mato
		Game.world.vento.press(pos, radius * 1.3, 1.8)


## Tira a colisão, a cobertura da IA, os furos e o que estava preso à coisa.
func _remove(rec: Dictionary) -> void:
	by_body.erase(rec.body)
	recs.erase(rec)
	if is_instance_valid(rec.body):
		rec.body.collision_layer = 0
		rec.body.queue_free()
	if rec.has("cover"):
		Game.covers.erase(rec.cover)
	for i: int in rec.marks:
		_marks.set_instance_transform(i, _none())
		_mark_owner[i] = {}
	rec.marks.clear()
	for n: Variant in rec.get("extras", []):
		if is_instance_valid(n):
			n.queue_free()
	if rec.has("on_break"):
		rec.on_break.call()


# --- árvores ------------------------------------------------------------------------

## Fatia do tronco entre `lo` e `hi` (0 a 1), com a ponta lascada onde partiu.
## O mesmo `jag` nas duas metades faz o encaixe bater.
func _trunk_slice(kind: String, lo: float, hi: float, jag: PackedFloat32Array, jag_lo: bool, jag_hi: bool) -> ArrayMesh:
	var s: Dictionary = species[kind]
	var sides: int = s.sides
	var rows: Array[float] = [lo]
	for r: Array in s.profile:
		if r[0] > lo + 0.02 and r[0] < hi - 0.02:
			rows.append(r[0])
	rows.append(hi)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [PackedVector3Array(), PackedVector3Array()]
	for r in rows.size():
		var h := rows[r]
		var base := _radius(kind, h)
		var force: float = s.flute[1] * maxf(0.0, 1.0 - h / 0.14)
		for i in sides + 1:
			var a := TAU * i / sides
			var rad := base * (1.0 + force * sin(a * s.flute[0]) + 0.05 * sin(a * 3.0))
			var tone := 0.8 + 0.3 * absf(sin(a * 2.5))
			var y := h + (jag[i % sides] if (r == 0 and jag_lo) or (r == rows.size() - 1 and jag_hi) else 0.0)
			var v := Vector3(cos(a) * rad, y, sin(a) * rad)
			st.set_color(Color(tone, tone, tone))
			st.set_uv(Vector2(float(i) / sides * 2.0, y * 6.0))
			st.set_normal(Vector3(cos(a), 0.1, sin(a)).normalized())
			st.add_vertex(v)
			if r == 0:
				rings[0].append(v)
			if r == rows.size() - 1:
				rings[1].append(v)
	for r in rows.size() - 1:
		for i in sides:
			var a := r * (sides + 1) + i
			var b := a + sides + 1
			for idx: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(idx)
	var mesh := st.commit()
	mesh.surface_set_material(0, s.bark)
	st = SurfaceTool.new() # miolo claro nas pontas
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in 2:
		var mid := Vector3(0, lo if e == 0 else hi, 0)
		st.set_normal(Vector3.DOWN if e == 0 else Vector3.UP)
		for i in sides:
			for v: Vector3 in [mid, rings[e][i], rings[e][i + 1]]:
				st.add_vertex(v)
	st.commit(mesh)
	mesh.surface_set_material(1, _core(KINDS.arvore.core))
	return mesh


func _radius(kind: String, h: float) -> float:
	var prof: Array = species[kind].profile
	for i in prof.size() - 1:
		if h <= prof[i + 1][0]:
			return lerpf(prof[i][1], prof[i + 1][1], (h - prof[i][0]) / (prof[i + 1][0] - prof[i][0]))
	return prof[-1][1]


func _core(c: Color) -> StandardMaterial3D:
	if not _cores.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c * 1.35 # a textura de ruído escurece
		m.albedo_texture = Game.world.noise_tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.45
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cores[c] = m
	return _cores[c]


func _fell(rec: Dictionary, dir: Vector3) -> void:
	felled += 1
	var kind: String = rec.species
	var s: Dictionary = species[kind]
	var xf: Transform3D = rec.xf_trunk
	var top: Transform3D = rec.xf_crown
	var h := xf.basis.y.length()
	var cut: float = rec.cut
	forest.remove(rec.tree)
	var pivot := Node3D.new()
	add_child(pivot)
	var length := h - cut
	if World.clump(kind):
		cut = 0.0
		length = 5.0
		pivot.global_position = rec.pos
	else:
		pivot.global_position = Vector3(rec.pos.x, xf.origin.y + cut, rec.pos.z)
		var jag := PackedFloat32Array()
		for i: int in s.sides:
			jag.append(_dice.randf_range(-0.1, 0.16) / h)
		var stump := MeshInstance3D.new()
		stump.mesh = _trunk_slice(kind, 0.0, cut / h, jag, false, true)
		add_child(stump)
		stump.global_transform = xf
		if s.has("cut"): # a casca de verdade por fora; a fatia fica por dentro, como miolo
			_bark_part(stump, s, Vector2(-1.0, cut / h), xf)
		var shape := CylinderShape3D.new()
		shape.radius = rec.r
		shape.height = cut
		var body := _body(shape, Transform3D(Basis.IDENTITY, rec.pos + Vector3.UP * cut * 0.5), Game.L_WORLD)
		var left := add("toco", body, rec.pos, rec.r, {"node": stump})
		left.hp = 160.0 + float(rec.r) * 500.0
		var log_ := MeshInstance3D.new()
		log_.mesh = _trunk_slice(kind, cut / h, 1.0, jag, true, false)
		pivot.add_child(log_)
		log_.global_transform = xf
		_spray(pivot.global_position, dir, KINDS.arvore.chip, 14, 4.0)
	var crown := MeshInstance3D.new()
	crown.mesh = s.crown
	var leaf: ShaderMaterial = s.leaf.duplicate()
	# o tom de cada copa sai do lugar dela; fixa o tom para não piscar enquanto cai
	var n := sin(top.origin.x * 12.9898 + top.origin.z * 78.233) * 43758.5453
	leaf.set_shader_parameter("fixed_shade", 0.75 + 0.5 * (n - floorf(n)))
	crown.material_override = leaf
	pivot.add_child(crown)
	crown.global_transform = top
	if s.has("cut"):
		_bark_part(pivot, s, Vector2(cut / h, 9.0), xf)
	falling.append({"pivot": pivot, "axis": Vector3.UP.cross(dir).normalized(), "dir": dir, "angle": 0.02, "speed": 0.12, "len": length, "cut": cut,
		"end": _rest_angle(pivot.global_position, dir, length, cut), "kind": kind, "r": float(rec.r), "h": h, "leaf": top.basis.x.length(), "bounces": 0})
	_sound("estalo", pivot.global_position)
	Game.noise(pivot.global_position, 30.0)


## Deixa prontos, na carga, os materiais que só uma árvore caindo usa: sem isto, a primeira
## a tombar trava o jogo por quase um segundo. As peças ficam enterradas, em tamanho mínimo.
func warm_up() -> void:
	for kind: String in species:
		var s: Dictionary = species[kind]
		var hide := Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3(0, -3.0, World.CAMP.z))
		var holder := Node3D.new()
		add_child(holder)
		var crown := MeshInstance3D.new()
		crown.mesh = s.crown
		crown.material_override = s.leaf
		holder.add_child(crown)
		crown.global_transform = hide
		if s.has("cut"):
			_bark_part(holder, s, Vector2(0.1, 9.0), hide)
		if s.has("bark"):
			var piece := MeshInstance3D.new()
			piece.mesh = _trunk_slice(kind, 0.0, 0.2, PackedFloat32Array(range(s.sides).map(func(_i: int) -> float: return 0.0)), false, true)
			holder.add_child(piece)
			piece.global_transform = hide


## Pedaço da casca modelada, entre duas alturas do modelo.
func _bark_part(parent: Node3D, s: Dictionary, keep: Vector2, xf: Transform3D) -> void:
	var n := MeshInstance3D.new()
	n.mesh = s.casca
	var m: ShaderMaterial = s.bark.duplicate()
	m.shader = s.cut
	m.set_shader_parameter("keep", keep)
	n.material_override = m
	parent.add_child(n)
	n.global_transform = xf


## Até onde o tronco tomba: para no primeiro ponto do terreno que encosta nele.
func _rest_angle(from: Vector3, dir: Vector3, length: float, cut: float) -> float:
	var end := PI
	for i in range(3, 11):
		var s := length * i / 10.0
		var drop := from.y - maxf(Ragdoll.ground(from + dir * s), Relief.WATER)
		end = minf(end, PI / 2 + (asin(clampf((drop - 0.15) / s, -0.6, 0.6)) if cut > 0.0 else asin(clampf(drop / s, -0.6, 0.6)) - 0.18))
	return end


func _topple(rec: Dictionary, dir: Vector3) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = rec.pos
	for n: Node3D in rec.get("nodes", [rec.get("node")]):
		n.reparent(pivot)
	falling.append({"pivot": pivot, "axis": Vector3.UP.cross(dir).normalized(), "dir": dir, "angle": 0.02, "speed": 0.15, "len": rec.get("tall", 9.0), "cut": 0.0,
		"end": PI / 2 - float(rec.get("rest", 0.03)), "kind": "", "r": 0.25, "h": rec.get("tall", 9.0), "leaf": 0.0, "bounces": 0})
	_spray(rec.pos + Vector3.UP * 0.5, Vector3.UP, KINDS[rec.kind].chip, 12, 4.0)
	_sound("metal" if rec.kind == "mastro" else "estalo", rec.pos)


func _swing(f: Dictionary, delta: float) -> bool:
	f.speed += 1.5 * 9.8 / f.len * sin(f.angle) * delta
	f.angle += f.speed * delta
	if f.angle >= f.end:
		f.angle = f.end
		if f.bounces == 0:
			_crash(f)
		f.bounces += 1
		f.speed *= -0.16
		if f.bounces > 3 or absf(f.speed) < 0.05:
			f.pivot.basis = Basis(f.axis, f.end)
			_settle(f)
			return true
	f.pivot.basis = Basis(f.axis, f.angle)
	return false


## O tronco bate no chão: fere quem estava embaixo e quebra o que acertou.
func _crash(f: Dictionary) -> void:
	var a: Vector3 = f.pivot.global_position
	a.y -= f.cut
	var b: Vector3 = a + f.dir * f.len
	b.y = Ragdoll.ground(b)
	_sound("queda", a.lerp(b, 0.6))
	for i in 7:
		var p := a.lerp(b, (i + 1) / 7.0) + Vector3(_dice.randf_range(-0.6, 0.6), 0.3, _dice.randf_range(-0.6, 0.6))
		p.y = Ragdoll.ground(p) + 0.3
		if p.y > Relief.WATER:
			Fx.puff(p, Color(0.42, 0.36, 0.26, 0.55), 5.0, 1.1)
	if f.kind != "":
		_leaves(b, f.kind, 26, 3.0)
	for s: Soldier in Game.enemies + Game.squad:
		var near := Geometry3D.get_closest_point_to_segment(s.global_position, a + f.dir * 0.8, b)
		if s.active() and near.distance_to(s.global_position) < 0.45 + f.r:
			var force := 160.0 * clampf(f.r * 2.5, 0.35, 1.0) * (1.0 if s is Enemy else 0.3)
			s._jolt(force, near - f.dir)
			s.hurt(force, a)
	for rec: Dictionary in recs.duplicate():
		if rec.kind in ["caixa", "lona", "palhoca", "mesa", "mastro", "municao", "fogueira"]:
			var near := Geometry3D.get_closest_point_to_segment(rec.pos, a, b)
			if near.distance_to(rec.pos) < f.r + rec.r:
				hurt(rec, 1500.0 * f.r, f.dir, near + Vector3.UP * 0.6)


## Caída, a tora segura bala, mas não prende ninguém: só os tiros enxergam a colisão.
func _settle(f: Dictionary) -> void:
	if World.clump(f.kind) or f.kind == "":
		fallen.append({"pivot": f.pivot})
	else:
		var shape := CylinderShape3D.new()
		shape.radius = f.r * 0.75
		shape.height = f.len
		var xf: Transform3D = f.pivot.global_transform
		var body := _body(shape, Transform3D(xf.basis, xf * Vector3(0, f.len * 0.5, 0)), Game.L_PROP)
		var mid := xf * Vector3(0, f.len * 0.5, 0)
		var rec := add("tora", body, Vector3(mid.x, Ragdoll.ground(mid), mid.z), 1.2, {"node": f.pivot, "species": f.kind, "from": f.cut / f.h, "len": f.len, "xf": f.pivot.get_child(0).global_transform})
		rec.hp = 200.0 + f.r * 700.0
		fallen.append({"pivot": f.pivot, "rec": rec})
	if fallen.size() > MAX_FALLEN: # as mais antigas afundam no mato
		var old: Dictionary = fallen.pop_front()
		if old.has("rec") and not old.rec.broken:
			old.rec.broken = true
			_remove(old.rec)
		if is_instance_valid(old.pivot):
			_sink(old.pivot, 3.0)


func _split_log(rec: Dictionary, dir: Vector3, power: float) -> void:
	var xf: Transform3D = rec.xf
	var pivot: Node3D = rec.node
	fallen = fallen.filter(func(f: Dictionary) -> bool: return f.pivot != pivot)
	var crown: MeshInstance3D = pivot.get_child(1)
	_leaves(crown.global_transform * crown.mesh.get_aabb().get_center(), rec.species, 24, 2.4)
	crown.reparent(self)
	var tw := crown.create_tween().set_parallel()
	tw.tween_property(crown, "scale", crown.scale * Vector3(1.1, 0.25, 1.1), 0.9)
	tw.tween_property(crown, "position:y", Ragdoll.ground(crown.global_position) - 1.6, 2.5).set_delay(0.6)
	tw.chain().tween_callback(crown.queue_free)
	pivot.queue_free()
	var n := 5
	var jag := PackedFloat32Array()
	for i: int in species[rec.species].sides:
		jag.append(_dice.randf_range(-0.012, 0.012))
	for i in n:
		var lo := lerpf(rec.from, 1.0, float(i) / n)
		var hi := lerpf(rec.from, 1.0, float(i + 1) / n)
		var mid := Vector3(0, (lo + hi) * 0.5, 0)
		_chunk(_trunk_slice(rec.species, lo, hi, jag, true, true), mid, Transform3D(xf.basis, xf * mid), dir * _dice.randf_range(0.3, 1.2) * power + Vector3.UP * _dice.randf_range(0.6, 2.0) * power, 1.2)
	_spray((rec.pos as Vector3) + Vector3.UP * 0.4, Vector3.UP, KINDS.tora.chip, 14, 4.0)
	_sound("quebra", rec.pos)


func _body(shape: Shape3D, xf: Transform3D, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	add_child(b)
	b.global_transform = xf
	return b


# --- barracas -----------------------------------------------------------------------

## Os esteios quebram e a lona cai sobre si mesma.
func _collapse(rec: Dictionary, dir: Vector3) -> void:
	var n: Node3D = rec.node
	var mi := _mesh_of(n)
	var lean := n.basis.inverse() * dir
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/crumple.gdshader")
	m.set_shader_parameter("skin", (mi.get_active_material(0) as BaseMaterial3D).albedo_texture)
	m.set_shader_parameter("noise_tex", Game.world.noise_tex)
	m.set_shader_parameter("lean", Vector2(lean.x, lean.z))
	m.set_shader_parameter("half_size", float(rec.r))
	mi.material_override = m
	var tw := n.create_tween()
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("fall", k), 0.0, 1.0, 1.15).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for i in 8:
		var a := i * TAU / 8
		get_tree().create_timer(0.85).timeout.connect(Fx.puff.bind(rec.pos + Vector3(cos(a), 0.12, sin(a)) * 2.6, Color(0.42, 0.36, 0.26, 0.5), 5.0, 1.0))
	_sound("pano", rec.pos)
	_sound("estalo", rec.pos)


# --- pedaços ------------------------------------------------------------------------

## Reparte a malha em pedaços fechados, numa tarefa em segundo plano, uma vez por modelo.
func _prepare(id: String, mesh: Mesh) -> void:
	if _broken_up.has(id) or _tasks.has(id):
		return
	var arrays := mesh.surface_get_arrays(0)
	var box := mesh.get_aabb()
	var out := [null, 0]
	_cuts[id] = out
	_tasks[id] = WorkerThreadPool.add_task(func() -> void:
		var t := Time.get_ticks_msec()
		out[0] = _fracture(arrays, box, PIECES[id][0], PIECES[id][1], PIECES[id][2] if PIECES[id].size() > 2 else "")
		out[1] = Time.get_ticks_msec() - t)


## O modelo já foi cortado? Com `wait`, espera acabar.
static func _is_cut(id: String, wait := false) -> bool:
	if _tasks.has(id) and (wait or WorkerThreadPool.is_task_completed(_tasks[id])):
		WorkerThreadPool.wait_for_task_completion(_tasks[id])
		_tasks.erase(id)
		_broken_up[id] = _cuts[id][0]
		cut_ms[id] = _cuts[id][1]
		_cuts.erase(id)
	return _broken_up.has(id)


## Corta em `n` células de lados retos. Com `skin` = 0 o pedaço é maciço; senão é casca
## com essa espessura, como tábua.
static func _fracture(arrays: Array, box: AABB, n: int, skin: float, cut := "") -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if cut == "estacas":
		return _stakes(vs, ns, uv, ix, n, dice)
	# o corte é feito em um espaço esticado, e desfeito no fim: é o que dá forma aos pedaços
	var warp := Vector3.ONE
	if cut == "tabua": # como se fosse um cubo: os cantos saem em meia-esquadria
		warp = Vector3.ONE / box.size
	elif cut == "fibra":
		warp[box.size.max_axis_index()] = 0.30
	var seeds := PackedVector3Array()
	if cut == "tabua": # três tábuas (ou duas) em cada lado, o resto na tampa, e um fundo
		var rows := 3 if n > 12 else 2
		for f: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			for k in rows:
				seeds.append(Vector3(0.5, (k + 0.5 + dice.randf_range(-0.12, 0.12)) / rows, 0.5) + f * 0.46)
		var top := n - rows * 4 - 1
		for k in maxi(1, top):
			seeds.append(Vector3((k + 0.5 + dice.randf_range(-0.1, 0.1)) / maxi(1, top), 0.96, 0.5))
		if top > 0:
			seeds.append(Vector3(0.5, 0.04, 0.5))
		n = seeds.size()
		for i in n:
			seeds[i] = (box.position + box.size * seeds[i]) * warp
	else:
		for i in n:
			seeds.append((box.position + box.size * Vector3(dice.randf(), dice.randf(), dice.randf())) * warp)
	vs = vs.duplicate()
	for k in vs.size():
		vs[k] *= warp
	var near := PackedInt32Array() # célula de cada vértice
	near.resize(vs.size())
	for k in vs.size():
		var best_d := INF
		for i in n:
			var d := vs[k].distance_squared_to(seeds[i])
			if d < best_d:
				best_d = d
				near[k] = i
	var cells := []
	for i in n:
		cells.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "u": PackedVector2Array(), "cuts": {}})
	for t in range(0, ix.size(), 3):
		var tri := [ix[t], ix[t + 1], ix[t + 2]]
		if near[tri[0]] == near[tri[1]] and near[tri[1]] == near[tri[2]]: # a célula é convexa: está todo dentro
			var c: Dictionary = cells[near[tri[0]]]
			for k: int in tri:
				c.v.append(vs[k])
				c.n.append(ns[k])
				c.u.append(uv[k])
			continue
		for i in n:
			var poly := []
			for k: int in tri:
				poly.append([vs[k], ns[k], uv[k], -1])
			for j in n:
				if j != i and poly.size() > 2:
					poly = _clip(poly, seeds[i], seeds[j], j)
			if poly.size() < 3:
				continue
			for k in poly.size(): # bordas que ficaram sobre um corte
				var j: int = poly[k][3]
				if j >= 0:
					if not cells[i].cuts.has(j):
						cells[i].cuts[j] = []
					cells[i].cuts[j].append([poly[k][0], poly[(k + 1) % poly.size()][0]])
			for k in range(1, poly.size() - 1):
				for v: Array in [poly[0], poly[k], poly[k + 1]]:
					cells[i].v.append(v[0])
					cells[i].n.append(v[1])
					cells[i].u.append(v[2])
	var out := []
	var middle := box.get_center()
	for i in n:
		var c: Dictionary = cells[i]
		if c.v.size() < 12:
			continue
		for k: int in c.v.size():
			c.v[k] /= warp
		var center := Vector3.ZERO
		var low := INF
		for v: Vector3 in c.v:
			center += v
			low = minf(low, v.y)
		center /= c.v.size()
		var cv := PackedVector3Array()
		var cn := PackedVector3Array()
		if skin == 0.0:
			center = center.lerp(middle, 0.18)
			_fill(c.v, center, middle, cv, cn)
		for j: int in c.cuts if skin > 0.0 else {}: # a espessura da tábua em cada corte
			var side := ((seeds[j] - seeds[i]) * warp).normalized()
			for e: Array in c.cuts[j]:
				var a: Vector3 = e[0] / warp
				var b: Vector3 = e[1] / warp
				var a2 := a.move_toward(middle, skin)
				var b2 := b.move_toward(middle, skin)
				cv.append_array([a - center, b - center, b2 - center, a - center, b2 - center, a2 - center])
				cn.append_array([side, side, side, side, side, side])
		if skin > 0.0 and c.v.size() < 6000: # o avesso da tábua
			for k in range(0, c.v.size(), 3):
				for o: int in [0, 2, 1]:
					cv.append((c.v[k + o] as Vector3).move_toward(middle, skin) - center)
					cn.append(-c.n[k + o])
		for k: int in c.v.size():
			c.v[k] -= center
		out.append({"v": c.v, "n": c.n, "u": c.u, "cv": cv, "cn": cn, "center": center, "cell": i, "seed": seeds[i], "warp": warp, "cuts": c.cuts.keys(),
			"base": low < box.position.y + box.size.y * 0.10, "hull": _hull(c.v, cv)})
	var place := {} # célula -> lugar na lista
	for k in out.size():
		place[out[k].cell] = k
	for p: Dictionary in out: # com quem cada pedaço está ligado
		p.links = p.cuts.filter(func(j: int) -> bool: return place.has(j)).map(func(j: int) -> int: return place[j])
	return out


## A paliçada de terrain.gd: `n` estacas de pé e depois as travessas, cada tronco com o mesmo número de
## triângulos. Cada estaca quebra numa altura; a travessa parte em três.
static func _stakes(vs: PackedVector3Array, ns: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array, n: int, dice: RandomNumberGenerator) -> Array:
	var out := []
	var each := 32 * 3
	var warp := Vector3(1.0, 0.3, 1.0)
	for k in ix.size() / each:
		var upright := k < n
		var axis := Vector3.UP if upright else Vector3.RIGHT
		var marks := [-9.0, dice.randf_range(0.55, 1.15), 9.0] if upright else [-9.0, -0.5, 0.6, 9.0]
		for part in marks.size() - 1:
			var p := {"v": PackedVector3Array(), "n": PackedVector3Array(), "u": PackedVector2Array(), "cuts": []}
			var ends := {}
			for t in range(k * each, (k + 1) * each, 3):
				var poly := []
				for i in 3:
					poly.append([vs[ix[t + i]], ns[ix[t + i]], uv[ix[t + i]], -1])
				for end in 2: # entre os dois cortes
					var at: float = marks[part + end]
					var way := axis * (1.0 if end else -1.0)
					if poly.size() > 2:
						poly = _clip(poly, axis * at - way * 0.5, axis * at + way * 0.5, end)
				if poly.size() < 3:
					continue
				for i in poly.size():
					if poly[i][3] >= 0:
						if not ends.has(poly[i][3]):
							ends[poly[i][3]] = []
						ends[poly[i][3]].append([poly[i][0], poly[(i + 1) % poly.size()][0]])
				for i in range(1, poly.size() - 1):
					for v: Array in [poly[0], poly[i], poly[i + 1]]:
						p.v.append(v[0])
						p.n.append(v[1])
						p.u.append(v[2])
			var center := Vector3.ZERO
			for v: Vector3 in p.v:
				center += v / p.v.size()
			var cv := PackedVector3Array()
			var cn := PackedVector3Array()
			for end: int in ends: # a madeira partida, com uma ponta lascada
				var way := axis * (1.0 if end else -1.0)
				var tip := Vector3.ZERO
				for g: Array in ends[end]:
					tip += (g[0] + g[1]) * 0.5 / ends[end].size()
				tip += way * 0.07
				for g: Array in ends[end]:
					cv.append_array([g[0] - center, tip - center, g[1] - center, g[0] - center, g[1] - center, tip - center])
					for i in 6:
						cn.append(way)
			for i: int in p.v.size():
				p.v[i] -= center
			p.merge({"cv": cv, "cn": cn, "center": center, "cell": out.size(), "seed": center * warp, "warp": warp, "base": upright and part == 0, "hull": _hull(p.v, cv), "links": []})
			out.append(p)
	for i in n: # a de cima se apoia na de baixo e nas vizinhas, amarradas pela travessa
		_tie(out, i * 2, i * 2 + 1)
		if i + 1 < n:
			_tie(out, i * 2 + 1, i * 2 + 3)
	for r in range(n * 2, out.size()):
		for i in n:
			if absf(out[i * 2].center.x - out[r].center.x) < 0.7:
				_tie(out, r, i * 2 + (1 if out[r].center.y > 0.9 else 0))
	return out


static func _tie(out: Array, a: int, b: int) -> void:
	out[a].links.append(b)
	out[b].links.append(a)


## Os pontos mais distantes em 26 direções: bastam para a colisão do pedaço.
static func _hull(a: PackedVector3Array, b: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var n := Vector3(x, y, z)
				var far := -INF
				var at := Vector3.ZERO
				for list: PackedVector3Array in [a, b]:
					for v in list:
						var d := n.dot(v)
						if d > far:
							far = d
							at = v
				if n != Vector3.ZERO and not out.has(at):
					out.append(at)
	return out


## Miolo maciço: um bloco facetado que envolve a casca do pedaço por dentro, sem nunca
## passar dela.
static func _fill(points: PackedVector3Array, center: Vector3, middle: Vector3, cv: PackedVector3Array, cn: PackedVector3Array) -> void:
	var planes: Array[Plane] = []
	var deep := (center.lerp(middle, 0.35) - center)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				if x == 0 and y == 0 and z == 0:
					continue
				var n := Vector3(x, y, z).normalized()
				var d := n.dot(deep)
				for v in points:
					d = maxf(d, n.dot(v - center))
				planes.append(Plane(n, maxf(d * 0.84, 0.004)))
	var corners := Geometry3D.compute_convex_mesh_points(planes)
	for p in planes:
		var ring := []
		var mid := Vector3.ZERO
		for v in corners:
			if absf(p.distance_to(v)) < 0.0015:
				ring.append(v)
				mid += v
		if ring.size() < 3:
			continue
		mid /= ring.size()
		var u: Vector3 = (ring[0] - mid).normalized()
		var w := p.normal.cross(u)
		ring.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2((a - mid).dot(w), (a - mid).dot(u)) < atan2((b - mid).dot(w), (b - mid).dot(u)))
		for k in ring.size():
			cv.append_array([mid, ring[(k + 1) % ring.size()], ring[k]])
			cn.append_array([p.normal, p.normal, p.normal])


## Guarda o lado do plano mais perto de `a` que de `b`. O último valor de cada ponto diz
## sobre qual corte fica a borda que sai dele (-1 = borda do próprio triângulo).
static func _clip(poly: Array, a: Vector3, b: Vector3, j: int) -> Array:
	var normal := (b - a).normalized()
	var d := normal.dot((a + b) * 0.5)
	var out := []
	for k in poly.size():
		var p: Array = poly[k]
		var q: Array = poly[(k + 1) % poly.size()]
		var dp := normal.dot(p[0]) - d
		var dq := normal.dot(q[0]) - d
		if dp <= 0.0:
			out.append(p)
		if (dp <= 0.0) != (dq <= 0.0):
			var w := dp / (dp - dq)
			out.append([p[0].lerp(q[0], w), p[1].lerp(q[1], w), p[2].lerp(q[2], w), j if dp <= 0.0 else p[3]])
	return out


## Um pedaço vira malha por quadro, para o primeiro tiro não ter de fazer todos.
func _warm_pieces() -> void:
	for id: String in _warm:
		if not _is_cut(id):
			continue
		for p: Dictionary in _broken_up[id]:
			if not p.has("mesh"):
				_to_mesh(p, _warm[id][0], _warm[id][1])
				return
		_warm.erase(id)
		return


## Pedaços prontos para desenhar: [malha, centro].
func _pieces(id: String, skin: Material, core: Color) -> Array:
	_is_cut(id, true)
	var out := []
	for p: Dictionary in _broken_up[id]:
		_to_mesh(p, skin, core)
		out.append([p.mesh, p.center])
	return out


func _to_mesh(p: Dictionary, skin: Material, core: Color) -> void:
	if p.has("mesh"):
		return
	var m := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p.v
	a[Mesh.ARRAY_NORMAL] = p.n
	a[Mesh.ARRAY_TEX_UV] = p.u
	if skin is BaseMaterial3D and skin.vertex_color_use_as_albedo: # a sombra dos cantos não vai para os pedaços: fica o tom médio dela
		var tone := PackedColorArray()
		tone.resize(p.v.size())
		tone.fill(Color(0.72, 0.70, 0.67))
		a[Mesh.ARRAY_COLOR] = tone
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if not p.cv.is_empty():
		a = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p.cv
		a[Mesh.ARRAY_NORMAL] = p.cn
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(1, _core(core))
	m.surface_set_material(0, skin)
	p.mesh = m


# --- objetos montados em pedaços ----------------------------------------------------------

func _stuff(rec: Dictionary) -> Dictionary:
	return STUFF.get(KINDS[rec.kind].snd, STUFF.madeira)


## Quando algo trinca, troca a peça inteira pela montada em pedaços, igual por fora. A colisão passa
## a ser a de cada pedaço: a bala entra pelo buraco que se abriu.
func _open_up(rec: Dictionary) -> void:
	var mi := _mesh_of(rec.node)
	rec.skin = mi.get_active_material(0)
	rec.made = _pieces(rec.model, rec.skin, KINDS[rec.kind].core)
	rec.open = true
	var body: CollisionObject3D = rec.body
	var to := body.global_transform.affine_inverse() * mi.global_transform
	var home := body.get_parent() # fora do mundo enquanto muda: dentro, o Jolt refaz o corpo a cada forma
	home.remove_child(body)
	for c in body.get_children():
		if c is CollisionShape3D:
			body.remove_child(c)
			c.queue_free()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY # a peça inteira fica só para a sombra, que sai em um desenho só
	var all: Array = _broken_up[rec.model]
	for i in all.size():
		var p: Dictionary = all[i]
		var shape := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for v: Vector3 in p.hull:
			pts.append(to * (v + p.center))
		shape.points = pts
		var c := CollisionShape3D.new()
		c.shape = shape
		body.add_child(c)
		var n := MeshInstance3D.new()
		n.mesh = p.mesh
		n.set_surface_override_material(0, rec.skin)
		n.position = p.center
		n.visibility_range_end = 70.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_child(n)
		rec.parts[i].shape = c
		rec.parts[i].node = n
	home.add_child(body)
	rec.erase("tri")


## O estrago vai para o pedaço atingido e, em parte, para os vizinhos: trincam, soltam-se, e o que
## perdeu o apoio cai. Devolve se sobrou tão pouco que o resto desaba.
func _chip_away(rec: Dictionary, damage: float, dir: Vector3, at: Vector3, power: float) -> bool:
	if not rec.has("parts"):
		if not _is_cut(rec.model):
			return false # ainda sendo cortada: aguenta mais um tiro
		rec.parts = []
		var n: int = _broken_up[rec.model].size()
		var hold: float = float(KINDS[rec.kind].hp) / n * float(_stuff(rec).grip)
		for i in n:
			rec.parts.append({"hp": hold, "full": hold, "on": true, "shift": Transform3D.IDENTITY})
	var all: Array = _broken_up[rec.model]
	var how := _stuff(rec)
	var xf := _mesh_of(rec.node).global_transform
	var here := xf.affine_inverse() * at
	var hurt_ := {}
	if power > 1.0: # explosão: todos sentem, mais os de perto
		for i in all.size():
			hurt_[i] = damage * 1.6 / all.size() * float(how.grip)
	else:
		var best := -1
		var gap := INF
		for i in all.size():
			var d := (here * (all[i].warp as Vector3)).distance_squared_to(all[i].seed) # a célula do corte em que a bala entrou
			if rec.parts[i].on and d < gap:
				gap = d
				best = i
		if best < 0:
			return true
		var blow := minf(damage, 70.0)
		hurt_[best] = blow
		for j: int in all[best].links:
			hurt_[j] = blow * float(how.spread)
	var loose := []
	for i: int in hurt_:
		var p: Dictionary = rec.parts[i]
		if not p.on:
			continue
		p.hp -= hurt_[i]
		if p.hp < p.full * 0.55 and not rec.has("open"):
			_open_up(rec)
		if p.hp <= 0.0:
			loose.append(i)
		elif p.hp < p.full * 0.55 and p.shift == Transform3D.IDENTITY: # trincou: sai um pouco do lugar
			var a := 0.035 if rec.kind != "sacos" else 0.06
			p.shift = Transform3D(Basis.from_euler(Vector3(_dice.randf_range(-a, a), _dice.randf_range(-a, a), _dice.randf_range(-a, a))), (all[i].center as Vector3).normalized() * -0.004 + (xf.basis.inverse() * dir) * 0.008)
			p.node.transform = Transform3D(Basis.IDENTITY, all[i].center) * (p.shift as Transform3D)
	if loose.is_empty():
		return false
	for i: int in loose:
		rec.parts[i].on = false
	# quem ainda tem ligação até o chão?
	var held := {}
	var edge := []
	for i in all.size():
		if rec.parts[i].on and all[i].base:
			edge.append(i)
			held[i] = true
	while edge:
		for j: int in all[edge.pop_back()].links:
			if rec.parts[j].on and not held.has(j):
				held[j] = true
				edge.append(j)
	if held.size() < all.size() * float(how.keep):
		for i: int in loose: # desaba tudo: estes vão junto
			rec.parts[i].on = true
		return true
	var mid := xf * _mesh_of(rec.node).mesh.get_aabb().get_center()
	for i in all.size():
		var p: Dictionary = rec.parts[i]
		var fell: bool = p.on and not held.has(i)
		if not fell and i not in loose:
			continue
		p.on = false
		p.shape.queue_free()
		p.node.visible = false
		var out := (xf * (all[i].center as Vector3) - mid)
		out = Vector3(out.x, maxf(0.0, out.y), out.z).normalized()
		var vel := (out * _dice.randf_range(0.2, 0.7) + Vector3.UP * 0.2) if fell else (out * _dice.randf_range(0.6, 1.5) + dir * _dice.randf_range(0.2, 0.9) + Vector3.UP * _dice.randf_range(0.4, 1.6)) * power
		_release(rec, i, xf, vel, 2.0 if fell else 6.0)
	for k: int in rec.marks.duplicate(): # os furos do que saiu vão junto
		var q := xf.affine_inverse() * _marks.get_instance_transform(k).origin
		var owner_ := 0
		for i in all.size():
			if (q * (all[i].warp as Vector3)).distance_squared_to(all[i].seed) < (q * (all[owner_].warp as Vector3)).distance_squared_to(all[owner_].seed):
				owner_ = i
		if not rec.parts[owner_].on:
			_marks.set_instance_transform(k, _none())
			_mark_owner[k] = {}
			rec.marks.erase(k)
	var look: Dictionary = KINDS[rec.kind]
	_spray(at, -dir, look.chip, 7, 3.4, false, how.chip)
	Fx.puff(at, look.dust, 4.0, 0.6)
	if look.snd == "metal":
		_spray(at, -dir, Color(1.0, 0.75, 0.3), 5, 5.0, false, Vector3(0.03, 0.004, 0.004))
	elif look.snd == "terra": # a areia escorre pelo rasgo
		for i in 4:
			get_tree().create_timer(0.12 * i).timeout.connect(_spray.bind(at, Vector3(0, -0.4, 0) - dir * 0.4, look.chip, 3, 1.2, false, how.chip))
	_sound("lasca" if look.snd != "vidro" else "vidro", at)
	_unrest(rec.pos, float(rec.r) + 0.8)
	return false


## Solta o pedaço `i` no ar.
func _release(rec: Dictionary, i: int, xf: Transform3D, vel: Vector3, spin: float, shrink := 1.0) -> void:
	var p: Dictionary = _broken_up[rec.model][i]
	var made: Array = rec.made if rec.has("made") else _pieces(rec.model, _mesh_of(rec.node).get_active_material(0), KINDS[rec.kind].core)
	var shift: Transform3D = rec.parts[i].shift if rec.has("parts") else Transform3D.IDENTITY
	var at := xf * Transform3D(Basis.IDENTITY, p.center) * shift
	_chunk(made[i][0], Vector3.ZERO, Transform3D(at.basis * Basis.from_scale(Vector3.ONE * shrink), at.origin), vel, spin, p.hull, _stuff(rec))
	(chunks[-1].node as MeshInstance3D).set_surface_override_material(0, rec.skin if rec.has("skin") else _mesh_of(rec.node).get_active_material(0))


## O que estava apoiado aqui perde o apoio: volta a cair.
func _unrest(pos: Vector3, r: float) -> void:
	for c in chunks:
		if c.has("done") and is_instance_valid(c.node) and Game.flat_dist(c.pos, pos) < r and c.pos.y - _below(c, c.rot) > Ragdoll.ground(c.pos) + 0.12:
			c.erase("done")
			c.vel = Vector3.ZERO
			c.spin = Vector3(_dice.randf_range(-1, 1), 0, _dice.randf_range(-1, 1))
			c.rest = 0.0
			c.hits = 2


static func finish_tasks() -> void:
	for id: String in _tasks.keys():
		_is_cut(id, true)


func _exit_tree() -> void:
	finish_tasks()


func _shatter(rec: Dictionary, dir: Vector3, power: float) -> void:
	var look: Dictionary = KINDS[rec.kind]
	var node: Node3D = rec.node
	var mi := _mesh_of(node)
	var xf := mi.global_transform
	var mid := xf * mi.mesh.get_aabb().get_center()
	var how := _stuff(rec)
	if rec.kind == "toco":
		for i in 3: # o toco racha em três
			var out := Vector3(_dice.randf_range(-1, 1), 0.3, _dice.randf_range(-1, 1))
			_chunk(mi.mesh, mi.mesh.get_aabb().get_center(), Transform3D(xf.basis * Basis.from_scale(Vector3(0.45, 0.7, 0.45)), mid + Vector3(_dice.randf_range(-0.2, 0.2), 0, _dice.randf_range(-0.2, 0.2))),
				out * _dice.randf_range(0.8, 2.2) + dir * _dice.randf_range(0.4, 1.8) + Vector3.UP * _dice.randf_range(0.5, 2.4), 9.0)
	else:
		_pieces(rec.model, mi.get_active_material(0), look.core) # espera o corte, se ainda não acabou
		var all: Array = _broken_up[rec.model]
		var shrink := 0.82 if PIECES[rec.model][1] == 0.0 else 1.0 # o que era maciço vira pó em parte: a pilha fica menor que o original
		var speed := power * (1.25 if rec.kind in ["pedra", "sacos", "tronco"] else 1.0) * (0.55 if rec.has("parts") else 1.0) # já desmontada, só desaba
		for i in all.size():
			if rec.has("parts") and not rec.parts[i].on:
				continue
			var out := xf * (all[i].center as Vector3) - mid
			out = Vector3(out.x, maxf(0.0, out.y), out.z).normalized()
			_release(rec, i, xf, (out * _dice.randf_range(0.8, 2.2) + dir * _dice.randf_range(0.4, 1.8) + Vector3.UP * _dice.randf_range(0.5, 2.4)) * speed, 9.0, shrink)
	node.queue_free()
	_spray(mid, Vector3.UP, look.chip, 16, 4.5, false, how.chip)
	for i in 4:
		Fx.puff(mid + Vector3(_dice.randf_range(-0.5, 0.5), _dice.randf_range(-0.3, 0.3), _dice.randf_range(-0.5, 0.5)), look.dust, 6.0, 0.9)
	_sound(look.get("end", {"madeira": "quebra", "terra": "queda", "metal": "quebra", "pedra": "racha"}.get(look.snd, "quebra")), rec.pos)
	_unrest(rec.pos, float(rec.r) + 0.8)
	if rec.kind == "fogueira": # brasas voam e sobra fumaça
		_spray(mid, Vector3.UP, Color(1.0, 0.45, 0.1), 20, 5.0)
		for i in 6:
			get_tree().create_timer(0.2 + i * 0.5).timeout.connect(Fx.puff.bind(rec.pos + Vector3(_dice.randf_range(-0.3, 0.3), 0.5 + i * 0.12, _dice.randf_range(-0.3, 0.3)), Color(0.3, 0.29, 0.27, 0.5), 6.0, 2.2))
	if rec.kind == "mesa": # curto-circuito
		_spray(mid, Vector3.UP, Color(1.0, 0.75, 0.3), 14, 5.0)
	if rec.kind == "caixa": # a caixa de cima cai junto
		for other: Dictionary in recs.duplicate():
			if other.kind == "caixa" and other.pos.y > 0.5 and rec.pos.y < 0.5 and Game.flat_dist(other.pos, rec.pos) < 1.3:
				hurt(other, 999.0, dir, other.pos)


## Carregador vazio no chão; some depois de um tempo. `xf` é onde a malha está agora.
func litter(mesh: Mesh, xf: Transform3D, vel: Vector3) -> void:
	var mid := mesh.get_aabb().get_center()
	_chunk(mesh, mid, Transform3D(xf.basis.orthonormalized(), xf * mid), vel, 7.0)
	chunks[-1].litter = true
	var n: Node3D = chunks[-1].node
	var tw := n.create_tween()
	tw.tween_interval(30.0)
	tw.tween_callback(_sink.bind(n, 0.4))


## Lata: sai voando inteira.
func _fling(rec: Dictionary, dir: Vector3, power: float) -> void:
	var mi := _mesh_of(rec.node)
	var mid := mi.mesh.get_aabb().get_center()
	_chunk(mi.mesh, mid, Transform3D(mi.global_basis, mi.global_transform * mid), (dir * _dice.randf_range(4.0, 6.5) + Vector3.UP * _dice.randf_range(2.5, 4.0)) * power, 14.0)
	(chunks[-1].node as MeshInstance3D).material_override = mi.get_active_material(0)
	rec.node.queue_free()


## Veículo: fica no lugar, queimado.
func _burn(rec: Dictionary) -> void:
	var m: StandardMaterial3D = _mesh_of(rec.node).get_active_material(0).duplicate()
	m.albedo_color = Color(0.13, 0.12, 0.11)
	_mesh_of(rec.node).material_override = m
	for i in 10:
		get_tree().create_timer(0.3 + i * 0.45).timeout.connect(Fx.puff.bind(rec.pos + Vector3(_dice.randf_range(-0.7, 0.7), 1.3, _dice.randf_range(-0.7, 0.7)), Color(0.10, 0.10, 0.09, 0.75), 9.0, 2.4))


## Vidro de verdade: translúcido e brilhante.
func glassy(node: Node3D) -> void:
	var mi := _mesh_of(node)
	var m: StandardMaterial3D = mi.get_active_material(0).duplicate()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.72)
	m.roughness = 0.08
	m.metallic_specular = 0.9
	mi.material_override = m


## Tira uma coisa inteira do mundo, sem quebrar (campo de tiro).
func discard(rec: Dictionary) -> void:
	if not rec.broken:
		rec.broken = true
		rec.erase("on_break")
		_remove(rec)
		if rec.has("tree"):
			forest.remove(rec.tree)
	if is_instance_valid(rec.get("node")):
		rec.node.queue_free()


## Recolhe pedaços, tocos e toras perto de um ponto.
func tidy(pos: Vector3, r: float) -> void:
	for c in chunks.filter(func(c: Dictionary) -> bool: return is_instance_valid(c.node) and Game.flat_dist(c.pos, pos) < r):
		_stop(c)
		_sink(c.node, 0.6)
		chunks.erase(c)
	for rec: Dictionary in recs.duplicate():
		var base: Vector3 = rec.node.global_position if rec.kind == "tora" else rec.pos
		if rec.kind in ["toco", "tora"] and Game.flat_dist(base, pos) < 0.6:
			discard(rec)
	for f: Dictionary in (falling + fallen).filter(func(f: Dictionary) -> bool: return is_instance_valid(f.pivot) and Game.flat_dist(f.pivot.global_position, pos) < 0.6):
		f.pivot.queue_free()
		falling.erase(f)
		fallen.erase(f)


func wipe_marks() -> void:
	for i in MAX_MARKS:
		_marks.set_instance_transform(i, _none())
		if not _mark_owner[i].is_empty():
			_mark_owner[i].marks.clear()
		_mark_owner[i] = {}


## Solta um pedaço no ar. `off` é o ponto da malha que fica em `xf.origin`.
func _chunk(mesh: Mesh, off: Vector3, xf: Transform3D, vel: Vector3, spin: float, hull := PackedVector3Array(), how := {}) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	var box := mesh.get_aabb()
	var size := box.size * Vector3(xf.basis.x.length(), xf.basis.y.length(), xf.basis.z.length())
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if size.length() > 1.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 70.0
	add_child(n)
	var c := {"node": n, "base": xf.basis, "rot": Basis.IDENTITY, "off": off, "pos": xf.origin, "vel": vel, "box": box,
		"spin": Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1)) * spin, "rest": 0.0, "hits": 0, "goal": Basis.IDENTITY}
	_place(c)
	if hull.size() > 3 and size.length() > BIG and _yard.get_child_count() < MAX_ROLLING:
		_roll(c, hull, how, size)
	chunks.append(c)
	if chunks.size() > MAX_CHUNKS:
		var first: Dictionary = chunks.pop_front()
		_stop(first)
		var old: Variant = first.node
		if is_instance_valid(old):
			_sink(old, 1.0)


## Dá física de verdade a um pedaço grande: massa pelo material, e bate no cenário e nos outros.
func _roll(c: Dictionary, hull: PackedVector3Array, how: Dictionary, size: Vector3) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = Game.L_DEBRIS
	b.collision_mask = Game.L_WORLD | Game.L_DEBRIS
	b.mass = clampf(size.x * size.y * size.z * 0.45 * float(how.mass), 0.4, 400.0)
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.85
	b.physics_material_override.bounce = how.bounce
	b.angular_damp = 1.2
	var pts := PackedVector3Array()
	for v in hull: # um pouco menor: os pedaços nascem encostados
		pts.append((c.base as Basis) * v * 0.86)
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	_yard.add_child(b)
	b.global_position = c.pos
	b.linear_velocity = c.vel
	b.angular_velocity = c.spin
	c.body = b
	c.age = 0.0
	c.calm = 0.0


## Tira a física: o pedaço fica onde está.
func _stop(c: Dictionary) -> void:
	if c.has("body"):
		if is_instance_valid(c.body):
			c.body.queue_free()
		c.erase("body")


## Acompanha o corpo; parado, vira cenário e deixa de custar. Devolve se acabou.
func _follow(c: Dictionary, delta: float) -> bool:
	var b: RigidBody3D = c.body
	var was: Vector3 = c.vel
	c.pos = b.global_position
	c.rot = b.global_basis.orthonormalized()
	c.vel = b.linear_velocity
	c.age += delta
	if (c.vel - was).length() > 1.6 and c.hits < 3 and c.age > 0.05:
		c.hits += 1
		_sound("lasca", c.pos)
	_place(c)
	if c.pos.y < Relief.WATER - 0.4 and Relief.grid: # caiu no rio
		_stop(c)
		_sink(c.node, 1.0)
		chunks.erase(c)
		return true
	c.calm = c.calm + delta if c.vel.length() < 0.16 and b.angular_velocity.length() < 0.5 else 0.0
	if c.calm > 0.35 or b.sleeping or c.age > 4.0:
		var up: bool = c.age > 4.0 and c.pos.y - _below(c, c.rot) > Ragdoll.ground(c.pos) + 1.0 # ficou preso no alto: cai do jeito simples
		_stop(c)
		c.vel = Vector3.ZERO
		c.spin = Vector3.ZERO
		return not up
	return false


func _place(c: Dictionary) -> void:
	var b: Basis = c.rot * c.base
	c.node.transform = Transform3D(b, c.pos - b * c.off)


func _sink(n: Node3D, depth: float) -> void:
	var tw := n.create_tween()
	tw.tween_property(n, "position:y", n.position.y - depth, 3.0)
	tw.tween_callback(n.queue_free)


## Distância do centro do pedaço até o ponto mais baixo dele.
func _below(c: Dictionary, rot: Basis) -> float:
	var b: Basis = rot * c.base
	var low := 0.0
	for i in 8:
		low = minf(low, (b * ((c.box as AABB).get_endpoint(i) - c.off)).y)
	return -low


func _move_chunk(c: Dictionary, delta: float) -> bool:
	if c.has("body"):
		return _follow(c, delta)
	if c.rest > 0.0: # assenta deitado
		c.rest -= delta
		c.rot = (c.rot as Basis).orthonormalized().slerp(c.goal, minf(1.0, delta * 9.0))
		c.pos.y = lerpf(c.pos.y, Ragdoll.ground(c.pos) + _below(c, c.rot) * 0.8, minf(1.0, delta * 12.0))
		_place(c)
		return c.rest <= 0.0
	c.vel.y -= 11.0 * delta
	c.pos += c.vel * delta
	var spin: Vector3 = c.spin
	if spin.length() > 0.01:
		c.rot = Basis(spin.normalized(), spin.length() * delta) * c.rot
	var floor_y := Ragdoll.ground(c.pos)
	var low := _below(c, c.rot)
	if c.pos.y - low < floor_y and c.vel.y < 0.0:
		if floor_y < -1.0: # caiu no rio
			_sink(c.node, 1.0)
			chunks.erase(c)
			return true
		c.pos.y = floor_y + low
		c.hits += 1
		if c.hits < 4:
			_sound("lasca", c.pos)
		c.vel = Vector3(c.vel.x * 0.5, -c.vel.y * 0.25, c.vel.z * 0.5)
		c.spin *= 0.55
		if c.vel.length() < 0.7 or c.hits > 4:
			c.rest = 0.5
			c.goal = _lying(c)
	_place(c)
	return false


## Giro mais próximo que deixa o lado mais fino do pedaço na vertical.
func _lying(c: Dictionary) -> Basis:
	var rot := (c.rot as Basis).orthonormalized()
	var size: Vector3 = (c.box as AABB).size * Vector3(c.base.x.length(), c.base.y.length(), c.base.z.length())
	var thin: Vector3 = (c.base as Basis)[size.min_axis_index()].normalized()
	var now := rot * thin
	var want := Vector3.UP if now.y >= 0.0 else Vector3.DOWN
	return (Basis(Quaternion(now, want)) * rot).orthonormalized()


# --- plantas ------------------------------------------------------------------------

## A bala ceifa o mato por onde passa; moita muito rala deixa de esconder.
func mow(from: Vector3, to: Vector3) -> void:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var length := minf(a.distance_to(b), 60.0)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x) * 0.6
	var cells := {}
	var s := 0.0
	while s <= length:
		for o: Vector2 in [a + dir * s, a + dir * s + side, a + dir * s - side]:
			cells[Vector2i(floori(o.x / CELL), floori(o.y / CELL))] = true
		s += 2.0
	var full := a.distance_to(b)
	var shown := 0
	for key: Vector2i in cells:
		if not plants.has(key):
			continue
		for p: Dictionary in plants[key].duplicate():
			var at := Vector2(p.pos.x, p.pos.z)
			var t := (at - a).dot(dir)
			if t < 0.8 or t > full + 0.2 or absf((at - a).dot(Vector2(-dir.y, dir.x))) > p.r:
				continue
			if lerpf(from.y, to.y, t / full) - p.pos.y < p.h:
				_mow(p, 1, shown < 3)
				shown += 1


## Um veículo passa por cima: a muda deita para a frente e para o lado de fora, o mato baixo dobra e volta
## a meio caminho, e o tronco fino parte. Devolve que fração da velocidade isso custou.
func run_over(pos: Vector3, fwd: Vector3, half: float, front: float, speed: float, heavy: bool) -> float:
	var right := fwd.cross(Vector3.UP)
	var nose := pos + fwd * front * 0.5
	var lost := 0.0
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var key := Vector2i(floori(nose.x / CELL) + dx, floori(nose.z / CELL) + dz)
			for p: Dictionary in plants.get(key, []):
				if p.has("bent") or p.mm == null:
					continue
				var d: Vector3 = p.pos - pos
				var along := d.dot(fwd)
				var side := d.dot(right)
				if along < -front or along > front or absf(side) > half + 0.12:
					continue
				lost += _bend(p, (fwd + right * clampf(side, -0.6, 0.6) * 0.9).normalized(), speed)
			if heavy and speed > 2.2:
				for rec: Dictionary in _thin_trees().get(key, []):
					if rec.broken:
						continue
					var d: Vector3 = rec.pos - pos
					if d.dot(fwd) > 0.0 and d.dot(fwd) < front + 0.35 and absf(d.dot(right)) < half + 0.15:
						hurt(rec, 99999.0, fwd, rec.pos + Vector3.UP * 0.6)
						Sfx.play_at("muda", rec.pos, 3.0)
						lost += 0.22
	return minf(lost, 0.35)


var _thin := {} ## quadrado do mapa -> troncos finos, que o jipe parte
var _thin_of := -1


func _thin_trees() -> Dictionary:
	if _thin_of < 0:
		_thin_of = recs.size()
		for r: Dictionary in recs:
			if r.kind == "arvore" and World.TREES[r.species].has("pole"):
				var key := Vector2i(floori(r.pos.x / CELL), floori(r.pos.z / CELL))
				if not _thin.has(key):
					_thin[key] = []
				_thin[key].append(r)
	return _thin


var _bending: Array[Dictionary] = []
var flattened := 0 ## mudas deitadas por veículos, para os testes


func _bend(p: Dictionary, to: Vector3, speed: float) -> float:
	p.bent = true
	var tall: float = p.h
	var young := tall > 1.05 # muda com caule de pau: quebra e fica no chão
	var axis := Vector3.UP.cross(to).normalized()
	_bending.append({"p": p, "xf": (p.mm as MultiMesh).get_instance_transform(p.i), "axis": axis, "t": 0.0, "secs": clampf(0.55 - speed * 0.03, 0.16, 0.5),
		"down": _dice.randf_range(1.42, 1.54) if young else _dice.randf_range(1.15, 1.40), "stay": 1.0 if young else _dice.randf_range(0.45, 0.75)})
	if young:
		flattened += 1
		_spray(p.pos + Vector3.UP * tall * 0.5, to, Color(0.20, 0.32, 0.09), 4, 2.4, true)
		Sfx.play_at("muda", p.pos, linear_to_db(clampf(tall / 2.6, 0.35, 1.1)))
		return 0.014 * tall
	Sfx.play_at("folhagem", p.pos, -10.0)
	return 0.004


func _process(delta: float) -> void:
	for i in range(_bending.size() - 1, -1, -1):
		var b := _bending[i]
		b.t += delta
		var u: float = b.t / b.secs
		var turn: float = b.down * minf(1.0, u * u)
		if u > 1.0: # bate no chão, quica um pouco e, se é mato, levanta em parte
			var after: float = b.t - b.secs
			turn = lerpf(b.down, b.down * b.stay, smoothstep(0.0, 1.6, after)) - 0.10 * exp(-after * 6.0) * absf(sin(after * 13.0))
			if after > 1.7:
				_bending.remove_at(i)
		var xf: Transform3D = b.xf
		(b.p.mm as MultiMesh).set_instance_transform(b.p.i, Transform3D(Basis(b.axis as Vector3, turn) * xf.basis, xf.origin))


func _mow(p: Dictionary, bite: int, show_leaves := true) -> void:
	p.lives -= bite
	if show_leaves:
		_spray(p.pos + Vector3.UP * p.h * 0.7, Vector3.UP, Color(0.20, 0.32, 0.09), 2 if p.lives > 0 else 4, 1.8, true)
	if p.lives > 0:
		return
	var key := Vector2i(floori(p.pos.x / CELL), floori(p.pos.z / CELL))
	plants[key].erase(p)
	if p.node:
		p.node.queue_free()
	else: # sobra o talo cortado
		var xf: Transform3D = p.mm.get_instance_transform(p.i)
		p.mm.set_instance_transform(p.i, Transform3D(xf.basis * Basis.from_scale(Vector3(0.45, 0.22, 0.45)), xf.origin))
	var bush: Dictionary = p.bush
	if not bush.is_empty():
		bush.left -= 1
		if bush.left == int(bush.total * 0.4):
			Game.bushes.erase(bush.spot)


# --- furos, lascas e som --------------------------------------------------------------

func _tri(mesh: Mesh) -> TriangleMesh:
	if not _tris.has(mesh):
		_tris[mesh] = mesh.generate_triangle_mesh()
	return _tris[mesh]


## Onde a bala toca o modelo de verdade: {at, normal, face, mi}. Vazio se ela passa por um vão: a caixa de colisão é
## maior que o objeto, e a marca ficaria no ar.
func _touch(rec: Dictionary, at: Vector3, dir: Vector3) -> Dictionary:
	var mi := _mesh_of(rec.node)
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return {}
	var inv := mi.global_transform.affine_inverse()
	var h: Dictionary = _tri(mi.mesh).intersect_ray(inv * (at - dir * 0.6), (inv.basis * dir).normalized())
	if h.is_empty():
		return {}
	var p := mi.global_transform * (h.position as Vector3)
	if p.distance_to(at) > 1.6: # do outro lado, ou em outra parte
		return {}
	var n := (inv.basis.transposed() * (h.normal as Vector3)).normalized()
	return {"at": p, "normal": -n if n.dot(dir) > 0.0 else n, "face": h.get("face_index", -1), "mi": mi}


## Quanto do lado da marca cabe ali, de 1 a 0,3: em cano fino ou beirada ela encolhe, para não sobrar no ar.
func _fits(hit_: Dictionary, lado: float) -> float:
	var mi: MeshInstance3D = hit_.mi
	var inv := mi.global_transform.affine_inverse()
	var n: Vector3 = hit_.normal
	var x := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := n.cross(x)
	for k: float in [1.0, 0.7, 0.5]:
		var all := true
		for o: Vector3 in [x, -x, y, -y]:
			var from: Vector3 = hit_.at + o * lado * k * 0.36 + n * 0.05
			var h: Dictionary = _tri(mi.mesh).intersect_ray(inv * from, (inv.basis * -n).normalized())
			if h.is_empty() or (mi.global_transform * (h.position as Vector3)).distance_to(from) > 0.05 + maxf(0.03, lado * k * 0.3):
				all = false
				break
		if all:
			return k
	return 0.3


## Furo na superfície de verdade: a colisão é uma caixa ou cilindro simples, o modelo não.
func _mark(rec: Dictionary, at: Vector3, normal: Vector3, dir: Vector3, look: Dictionary) -> void:
	var there := {}
	if rec.get("kind", "") == "bambu" or rec.has("nomark"):
		return
	if is_instance_valid(rec.get("node")) and not rec.has("xf_trunk") and (rec.node is MeshInstance3D or not (rec.node as Node).find_children("*", "MeshInstance3D", true, false).is_empty()):
		there = _touch(rec, at, dir)
		if there.is_empty():
			return
		at = there.at
		normal = there.normal
	elif rec.has("xf_trunk") and not World.clump(rec.species):
		var xf: Transform3D = rec.xf_trunk
		var out := Vector3(normal.x, 0, normal.z).normalized()
		at = Vector3(rec.pos.x, at.y, rec.pos.z) + out * xf.basis.x.length() * _radius(rec.species, clampf((at.y - xf.origin.y) / xf.basis.y.length(), 0.0, 1.0))
	var nome := Marcas.qual(rec, look, at, there)
	if nome == "": # água, palha solta, corda: a bala passa
		return
	var i := _mark_i
	_mark_i = (_mark_i + 1) % MAX_MARKS
	if not _mark_owner[i].is_empty():
		_mark_owner[i].marks.erase(i)
	_mark_owner[i] = rec
	if not rec.is_empty():
		rec.marks.append(i)
	var jeito: Array = Marcas.JEITO[nome]
	var lado := _dice.randf_range(jeito[0], jeito[1])
	if rec.get("r", 0.0) > 0.0: # em objeto pequeno a marca não passa da beira
		lado = minf(lado, maxf(rec.r * 1.4, 0.05))
	if there:
		lado = maxf(lado * _fits(there, lado), minf(lado, 0.045))
	var b := Marcas.base(nome, rec, normal, _dice.randf())
	_marks.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(lado, lado * _dice.randf_range(0.88, 1.08), 1)), at + normal * (0.008 if not rec.is_empty() else 0.02)))
	var tom := _dice.randf_range(0.86, 1.08)
	_marks.set_instance_color(i, Color(tom, tom, tom))
	var agora: float = Game.world.vento._now if Game.world and Game.world.get("vento") else 0.0
	var quente := 1.0 if nome in ["lata", "aco", "esmalte"] else 0.0
	_marks.set_instance_custom_data(i, Color(Marcas.NOMES.find(nome), jeito[2], agora, quente))
	if quente > 0.0: # faísca
		_spray(at, normal, Color(1.0, 0.75, 0.3), 4, 5.5, false, Vector3(0.032, 0.003, 0.003))
	elif nome in ["terra", "capim"]: # o chão espirra para cima
		_spray(at, normal, TORRAO, 5, 3.6, false, Vector3(0.020, 0.016, 0.018))


func _spray(at: Vector3, normal: Vector3, c: Color, n: int, speed: float, leaf := false, chip := Vector3(0.07, 0.014, 0.022)) -> void:
	if Game.camera and Game.camera.eye().distance_to(at) > 60.0:
		return
	for k in n:
		var i := _chip_i
		_chip_i = (_chip_i + 1) % MAX_CHIPS
		var out := (normal + Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-0.3, 1), _dice.randf_range(-1, 1)) * 0.8).normalized()
		var tone := _dice.randf_range(0.7, 1.15)
		var s := _dice.randf_range(0.6, 1.4)
		_chip[i] = {"left": _dice.randf_range(2.5, 5.0), "pos": at, "vel": out * speed * _dice.randf_range(0.4, 1.0), "leaf": leaf, "rest": false,
			"rot": Basis.from_euler(Vector3(_dice.randf(), _dice.randf(), _dice.randf()) * TAU), "spin": Vector3(_dice.randf_range(-12, 12), _dice.randf_range(-12, 12), _dice.randf_range(-12, 12)) * (0.3 if leaf else 1.0),
			"size": Vector3(0.09, 0.004, 0.05) * s if leaf else chip * s}
		_chips.set_instance_color(i, Color(c.r * tone, c.g * tone, c.b * tone))


func _leaves(at: Vector3, kind: String, n: int, wide: float) -> void:
	var c: Color = species[kind].leaf.get_shader_parameter("tint")
	for i in n:
		_spray(at + Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-0.3, 0.6), _dice.randf_range(-1, 1)) * wide, Vector3.UP, c * 1.3, 1, 1.5, true)


func _sound(id: String, at: Vector3) -> void:
	var now := Time.get_ticks_msec()
	if now - _sound_at.get(id, -999) < 45: # rajada não empilha dezenas de sons
		return
	_sound_at[id] = now
	Sfx.play_at(id, at)


func _physics_process(delta: float) -> void:
	if _warm:
		_warm_pieces()
	for i in range(falling.size() - 1, -1, -1):
		if _swing(falling[i], delta):
			falling.remove_at(i)
	for c: Dictionary in chunks.duplicate() if _awake() else []:
		if not is_instance_valid(c.node):
			_stop(c)
			chunks.erase(c)
		elif not c.has("done") and _move_chunk(c, delta):
			c.done = true
	for i in MAX_CHIPS:
		var c := _chip[i]
		if c.left <= 0.0:
			continue
		c.left -= delta
		if c.left <= 0.0:
			_chips.set_instance_transform(i, _none())
			continue
		if c.rest:
			continue
		c.vel.y -= (2.2 if c.leaf else 9.8) * delta
		if c.leaf:
			c.vel *= 1.0 - 1.6 * delta
		c.pos += c.vel * delta
		c.rot = Basis.from_euler(c.spin * delta) * c.rot
		var y := Ragdoll.ground(c.pos)
		if c.pos.y < y + 0.01:
			c.pos.y = y + 0.01
			c.rest = true
			c.rot = Basis(Vector3.UP, c.spin.x)
		_chips.set_instance_transform(i, Transform3D(c.rot * Basis.from_scale(c.size), c.pos))


func _awake() -> bool:
	for c in chunks:
		if not c.has("done"):
			return true
	return false
