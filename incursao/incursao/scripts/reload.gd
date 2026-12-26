class_name Reload
extends RefCounted
## Gesto de recarregar: a mão esquerda solta o carregador vazio, busca outro no cinto,
## encaixa e puxa o ferrolho. Enquanto dura, a arma é desenhada em três peças (corpo,
## carregador e ferrolho); no resto do tempo é uma malha só, que pesa menos.
##
## `u` vai de 0 a 1 ao longo da recarga da arma. Cada estilo é uma lista de
## [instante, ponto onde a mão esquerda está]; entre um e outro ela desliza.

## Peças que saem com o carregador e peças que correm com o ferrolho, pelo nome no modelo.
const MAG := ["mag", "nerv1", "nerv2", "carregador", "caixa_municao"]
const BOLT := ["ferrolho", "manejo", "haste", "serrilhas", "ferrolho_trava", "ranhuras", "janela_ferrolho"]
## Armas fora do padrão. `box` recorta o carregador de modelos de peça única:
## [z mínimo, z máximo, altura abaixo da qual é carregador]. `latch` é o retém na lateral:
## nessas a mão bate nele, em vez de puxar o ferrolho.
const SPECIAL := {
	"carabina_furtiva": {"box": [-0.206, -0.10, -0.018], "latch": Vector3(-0.034, 0.045, -0.05)},
	"fuzil_inimigo": {"box": [-0.172, -0.068, 0.004], "latch": Vector3(-0.026, 0.045, -0.05)},
	"metralhadora": {"mag": ["caixa", "fecho", "aba"], "bolt": ["alavanca"]},
	"fuzil": {"bolt": [], "latch": Vector3(-0.024, 0.04, -0.045)},
	"carabina": {"bolt": [], "latch": Vector3(-0.024, 0.04, -0.045)},
	"revolver": {"style": "tambor"},
	"escopeta": {"style": "cartuchos", "bolt": ["bomba"]},
	"mk18": {"box": [-0.140, -0.066, -0.020], "latch": Vector3(-0.026, 0.030, -0.075)},
	"m4": {"box": [-0.160, -0.068, -0.024], "latch": Vector3(-0.026, 0.030, -0.085)},
	"m16": {"box": [-0.176, -0.074, -0.024], "latch": Vector3(-0.026, 0.028, -0.09)},
	# `pump` recorta a telha de modelos de peça única: [z mínimo, z máximo, altura abaixo da qual é telha]
	"spas12": {"style": "cartuchos", "pump": [-0.548, -0.292, 0.070]},
	"mossberg": {"style": "cartuchos", "pump": [-0.466, -0.289, 0.028]},
	"remington": {"style": "cartuchos", "pump": [-0.504, -0.302, 0.036]},
	"sks": {"style": "clipe", "mag": []},
	"m14": {"bolt": ["ferrolho", "haste"]},
}
const PISTOLS := ["pistola", "pistola_silenciada", "beretta92", "m1911", "glock", "tt33"]
const PULL := 0.065 ## curso do ferrolho

const STYLES := {
	# arranca o vazio e larga, busca outro no cinto, encaixa, arma o ferrolho e já volta ao guarda-mão
	"pente": [[0.0, "apoio"], [0.09, "pente"], [0.125, "pente"], [0.19, "fora"], [0.25, "longe"], [0.36, "cinto"], [0.41, "cinto"], [0.52, "fora"], [0.585, "pente"], [0.65, "pente"], [0.73, "ferrolho"], [0.79, "puxado"], [0.83, "ferrolho"], [0.97, "apoio"], [1.0, "apoio"]],
	# ainda havia bala na câmara: não precisa do ferrolho
	"pente_quente": [[0.0, "apoio"], [0.12, "pente"], [0.16, "pente"], [0.24, "fora"], [0.31, "longe"], [0.45, "cinto"], [0.51, "cinto"], [0.65, "fora"], [0.73, "pente"], [0.81, "pente"], [0.97, "apoio"], [1.0, "apoio"]],
	"pistola": [[0.0, "apoio"], [0.06, "apoio"], [0.25, "cinto"], [0.32, "cinto"], [0.50, "fora"], [0.60, "pente"], [0.66, "pente"], [0.75, "ferrolho"], [0.81, "puxado"], [0.84, "ferrolho"], [0.97, "apoio"], [1.0, "apoio"]],
	"pistola_quente": [[0.0, "apoio"], [0.08, "apoio"], [0.34, "cinto"], [0.42, "cinto"], [0.64, "fora"], [0.75, "pente"], [0.82, "pente"], [0.97, "apoio"], [1.0, "apoio"]],
	"tambor": [[0.0, "apoio"], [0.10, "tambor"], [0.24, "tambor"], [0.42, "cinto"], [0.50, "cinto"], [0.66, "tambor_fora"], [0.74, "tambor"], [0.86, "tambor"], [1.0, "apoio"]],
	"clipe": [[0.0, "apoio"], [0.10, "ferrolho"], [0.17, "puxado"], [0.36, "cinto"], [0.42, "cinto"], [0.58, "clipe_alto"], [0.63, "clipe"], [0.72, "clipe_fundo"], [0.76, "clipe"], [0.84, "puxado"], [0.89, "ferrolho"], [1.0, "apoio"]],
}

static var _cut := {} ## modelo -> {corpo, pente, ferrolho}

var rig: Rig
var model := ""
var style := "pente"
var keys: Array = []
var on := false
var weight := 0.0 ## quanto a arma já saiu da pose normal
var done_at := 0.93 ## a partir daqui a arma já desce para o ombro, enquanto a mão volta
var _seat := 9.0 ## instante em que o carregador novo entra
var _hot := false ## havia bala na câmara
var _u := 0.0
var _mag: MeshInstance3D
var _bolt: MeshInstance3D
var _full: Mesh
var _grab := Vector3.ZERO ## onde a mão pega no carregador, no espaço da arma
var _tug := Vector3.ZERO ## onde pega no ferrolho
var _port := Vector3.ZERO ## boca da escopeta ou alto da caixa na SKS
var _loads := 0
var _latch := false
var _low := 0.0
var _held := Transform3D.IDENTITY ## carregador em relação à mão


func _init(r: Rig) -> void:
	rig = r
	_mag = MeshInstance3D.new()
	_bolt = MeshInstance3D.new()
	for n: MeshInstance3D in [_mag, _bolt]:
		n.visible = false
		rig.add_child(n)


## `dry` = a arma ficou sem nenhuma bala; `missing` = quantas faltam.
func start(id: String, dry: bool, missing: int) -> void:
	if on:
		stop()
	model = id
	on = true
	_u = 0.0
	var how: Dictionary = SPECIAL.get(id, {})
	style = how.get("style", "pistola" if id in PISTOLS else "pente")
	var parts := split(id)
	_full = rig.gun_mesh.mesh
	rig.gun_mesh.mesh = parts.corpo
	_bolt.mesh = parts.ferrolho
	_bolt.visible = parts.ferrolho != null
	var box: AABB = parts.ferrolho.get_aabb() if parts.ferrolho else AABB(rig.port, Vector3.ZERO)
	_latch = how.has("latch")
	_tug = how.get("latch", Vector3(box.get_center().x * 1.2, box.end.y, box.get_center().z))
	_mag.mesh = parts.pente
	_mag.visible = parts.pente != null and style == "pente"
	_loads = 0
	match style:
		"pente":
			var m: AABB = parts.pente.get_aabb()
			_grab = Vector3(0, lerpf(m.position.y, m.end.y, 0.35), m.get_center().z)
			_low = 0.17
		"pistola":
			_grab = Vector3(0, -0.085, 0.024)
			_low = 0.12
			_tug = Vector3(-0.008, box.end.y, box.end.z - 0.03)
		"tambor":
			_port = Vector3(-0.03, 0.02, -0.07)
		"cartuchos":
			_port = Vector3(0, 0.012, -0.10)
			_loads = clampi(missing, 1, 5)
		"clipe":
			_port = Vector3(0, 0.05, -0.15)
	keys = _keys(dry)
	_hot = not dry
	_seat = 9.0
	done_at = 0.93
	if style in ["pente", "pistola"]:
		for i in keys.size():
			if keys[i][1] == "pente" and keys[i - 1][1] == "fora":
				_seat = keys[i][0]
		done_at = keys[-3][0]


func _keys(dry: bool) -> Array:
	if style == "cartuchos": # um cartucho de cada vez, e no fim puxa a bomba
		var out := [[0.0, "apoio"]]
		var span := 0.80 / _loads
		for i in _loads:
			var t := 0.03 + i * span
			out.append_array([[t + span * 0.32, "cinto"], [t + span * 0.42, "cinto"], [t + span * 0.74, "boca"], [t + span * 0.92, "boca_fundo"]])
		return out + [[0.88, "apoio"], [0.93, "bomba"], [0.98, "apoio"], [1.0, "apoio"]]
	return STYLES[style + "_quente"] if not dry and STYLES.has(style + "_quente") else STYLES[style]


## Fim ou interrupção: a arma volta a ser uma malha só.
func stop() -> void:
	if not on:
		return
	on = false
	rig.gun_mesh.mesh = _full
	_mag.visible = false
	_bolt.visible = false


## Postura da arma durante a recarga. Fuzil e pistola sobem para a altura do queixo, com o
## cano para cima e a boca do carregador virada para a mão: quem recarrega continua vendo o
## alvo por cima da arma. A coronha desce para junto das costelas.
func gun_pose(high: Vector3) -> Transform3D:
	var tilt := Vector3(0.70, 0.36, -0.40)
	var at := high + Vector3(-0.03, -0.13, 0.05)
	if model == "metralhadora": # pesada demais para erguer
		tilt = Vector3(0.24, 0.30, -0.42)
		at = high + Vector3(-0.03, -0.17, 0.03)
	match style:
		"pistola":
			tilt = Vector3(0.52, 0.34, -0.36)
			at = high + Vector3(-0.03, -0.08, 0.21)
		"tambor": # cano para cima derruba as cápsulas; para baixo recebe as novas
			var up := smoothstep(0.03, 0.12, _u) * (1.0 - smoothstep(0.26, 0.44, _u))
			var down := smoothstep(0.40, 0.58, _u) * (1.0 - smoothstep(0.84, 0.97, _u))
			tilt = Vector3(0.1 + 1.05 * up - 0.75 * down, 0.35, -0.35)
			at = high + Vector3(-0.04, -0.15 + 0.05 * up, 0.16)
		"cartuchos":
			tilt = Vector3(0.10, 0.28, -0.75 * (1.0 - smoothstep(0.80, 0.88, _u)))
			at = high + Vector3(-0.03, -0.17, 0.03)
		"clipe":
			tilt = Vector3(-0.10, 0.30, 0.18)
			at = high + Vector3(-0.03, -0.20, 0.02)
	# trancos: pente arrancado, pente encaixando e ferrolho batendo
	if style in ["pente", "pistola"]:
		at.y += 0.024 * _bump(_seat, 0.05)
		tilt.x += 0.09 * _bump(_seat, 0.05)
		if style == "pente":
			at.y -= 0.016 * _bump(keys[2][0] + 0.02, 0.05)
			tilt.x -= 0.06 * _bump(keys[2][0] + 0.02, 0.05)
		else: # um giro do punho joga o vazio fora
			tilt.z -= 0.35 * _bump(0.10, 0.09)
		if not _hot:
			at.z += 0.02 * _bump(done_at - 0.03, 0.05)
			tilt.z += (0.10 if _latch else 0.0) * _bump(done_at - 0.03, 0.05)
	elif style == "cartuchos":
		at.z += 0.025 * _bump(0.93, 0.05)
	else:
		at.z += 0.02 * _bump(0.86, 0.05)
	if rig.kind == "pesado": # peito largo e bolsos cheios: a arma sobe e abre para o antebraço passar
		at += Vector3(0.05, 0.05, -0.01)
	return Transform3D(Basis.from_euler(tilt), at)


func _bump(at: float, wide: float) -> float:
	return maxf(0.0, 1.0 - absf(_u - at) / wide)


## Avança até `u`, soltando o que tiver de cair no caminho.
func advance(u: float) -> void:
	var was := _u
	_u = maxf(u, _u)
	var passed := func(t: float) -> bool: return was < t and _u >= t
	match style:
		"pente":
			if passed.call(_time("longe") - 0.02):
				_drop(_mag.global_transform, Vector3(-0.4, -0.6, -0.1))
			_mag.visible = _u < _time("longe") - 0.02 or _u >= _time("cinto") + 0.02
		"pistola":
			if passed.call(0.10): # o botão solta o carregador, que cai sozinho
				_drop(rig.gun.global_transform, Vector3(0.0, -1.2, 0.1))
			_mag.visible = _u >= _time("cinto") + 0.02
		"tambor":
			if passed.call(0.17):
				rig.drop_shells(rig.reload_missing)
			_mag.visible = _u >= _time("cinto") + 0.02 and _u < 0.80
		"clipe":
			if passed.call(0.77): # o clipe vazio salta fora
				_drop(_mag.global_transform, Vector3(0.7, 1.2, 0.0))
			_mag.visible = _u >= _time("cinto") + 0.02 and _u < 0.77
		"cartuchos":
			var span := 0.80 / _loads
			var k := fposmod(_u - 0.03, span) / span
			_mag.visible = _u > 0.03 and _u < 0.83 and k > 0.37 and k < 0.92


func _time(point: String) -> float:
	for k: Array in keys:
		if k[1] == point:
			return k[0]
	return 0.0


func _drop(at: Transform3D, vel: Vector3) -> void:
	if Game.world and is_instance_valid(Game.world) and Game.world.breaks:
		var v := at.basis.orthonormalized() * vel + rig.global_basis * rig._vel_local()
		Game.world.breaks.litter(_mag.mesh, at, v)


## Põe carregador e ferrolho no lugar; chamado depois de a arma e a mão estarem prontas.
func place(hand: Transform3D) -> void:
	var g := rig.gun.transform
	var back := 0.0
	for i in keys.size() - 1: # o ferrolho corre com a mão
		if _u >= keys[i][0] and _u <= keys[i + 1][0]:
			var t := _ease(i)
			var a := 1.0 if keys[i][1] in ["puxado", "bomba"] else 0.0
			var b := 1.0 if keys[i + 1][1] in ["puxado", "bomba"] else 0.0
			back = lerpf(a, b, t)
	if style == "clipe" and _u > 0.17 and _u < 0.84:
		back = 1.0 # fica aberto até o fim
	if style == "pistola" and not _hot and _u < _time("puxado"):
		back = 1.0 # vazia, a pistola fica com o ferrolho travado atrás
	elif style == "pistola" and not _hot: # solto, ele bate de uma vez
		back = 1.0 - smoothstep(0.0, 0.015, _u - _time("puxado"))
	_bolt.transform = g * Transform3D(Basis.IDENTITY, Vector3(0, 0, PULL * back * (1.0 if style != "pistola" else 0.45)))
	if not _mag.visible:
		return
	var seated := false
	if style == "pente" or style == "pistola":
		seated = _u >= keys[-1][0] or (_u >= _last("pente")) or (style == "pente" and _u <= _time("pente"))
	if seated:
		_mag.transform = g
	else:
		_mag.transform = hand * _held.affine_inverse()


func _last(point: String) -> float:
	var out := 0.0
	for k: Array in keys:
		if k[1] == point:
			out = k[0]
	return out


func _ease(i: int) -> float:
	return smoothstep(0.0, 1.0, clampf((_u - keys[i][0]) / maxf(0.001, keys[i + 1][0] - keys[i][0]), 0.0, 1.0))


## Mão esquerda agora: ponto que ela segura, para onde vão os dedos e a palma.
func hand(support: Array) -> Array:
	var i := 0
	while i < keys.size() - 2 and _u > keys[i + 1][0]:
		i += 1
	var a := _point(keys[i][1], support)
	var b := _point(keys[i + 1][1], support)
	var t := _ease(i)
	var at: Vector3 = a[0].lerp(b[0], t)
	# a caminho do cinto ou da arma, a mão faz um arco para fora do corpo
	if (keys[i][1] == "cinto") != (keys[i + 1][1] == "cinto"):
		at += Vector3(-0.05, 0, -0.05) * sin(t * PI)
	return [at, (a[1] as Vector3).slerp(b[1], t).normalized(), (a[2] as Vector3).slerp(b[2], t).normalized()]


func _point(id: String, support: Array) -> Array:
	var g := rig.gun.transform
	var wrap_f := (g.basis * Vector3(0.30, 0.30, -0.90)).normalized() # abraça o carregador pela esquerda
	var wrap_p := (g.basis * Vector3(0.93, 0.32, 0.15)).normalized()
	var top_f := (g.basis * Vector3(0.88, -0.20, -0.42)).normalized() # por cima da arma
	var top_p := (g.basis * Vector3(-0.05, -0.95, 0.25)).normalized()
	if style == "pistola":
		wrap_f = (g.basis * Vector3(0.62, 0.25, -0.74)).normalized()
		wrap_p = (g.basis * Vector3(0.25, 0.94, 0.2)).normalized()
	match id:
		"pente":
			return [g * _grab, wrap_f, wrap_p]
		"fora":
			return [g * (_grab + Vector3(-0.015, -_low, 0.01)), wrap_f, wrap_p]
		"longe":
			return [g * (_grab + Vector3(-0.10, -_low - 0.04, 0.03)), wrap_f, wrap_p]
		"cinto": # bolsa na frente esquerda da cintura
			var tt := rig.torso.transform
			return [tt * Vector3(-0.15 * rig.wide, 0.09, -float(Rig.FRONT[rig.kind]) + 0.01), (tt.basis * Vector3(0.35, -0.85, -0.40)).normalized(), (tt.basis * Vector3(0.45, -0.25, 0.86)).normalized()]
		"ferrolho":
			if _latch:
				return [g * (_tug + Vector3(-0.07, 0, 0)), wrap_f, wrap_p]
			return [g * _tug, top_f, top_p]
		"puxado":
			if _latch:
				return [g * _tug, wrap_f, wrap_p]
			return [g * (_tug + Vector3(0, 0, PULL * (0.45 if style == "pistola" else 1.0))), top_f, top_p]
		"bomba":
			return [support[0] + g.basis * Vector3(0, 0, PULL), support[1], support[2]]
		"boca":
			return [g * (_port + Vector3(-0.01, -0.05, 0.0)), wrap_f, (g.basis * Vector3(0.35, 0.92, 0.1)).normalized()]
		"boca_fundo":
			return [g * (_port + Vector3(0, -0.012, -0.03)), wrap_f, (g.basis * Vector3(0.35, 0.92, 0.1)).normalized()]
		"tambor":
			return [g * _port, wrap_f, wrap_p]
		"tambor_fora":
			return [g * (_port + Vector3(-0.02, 0.02, 0.10)), wrap_f, wrap_p]
		"clipe":
			return [g * (_port + Vector3(0, 0.03, 0)), top_f, top_p]
		"clipe_alto":
			return [g * (_port + Vector3(-0.02, 0.13, 0.02)), top_f, top_p]
		"clipe_fundo":
			return [g * (_port + Vector3(0, -0.005, 0)), top_f, top_p]
	return support


## Referencial da mão a partir do ponto, dedos e palma.
static func frame(h: Array) -> Transform3D:
	var f: Vector3 = h[1]
	var p: Vector3 = (h[2] - f * f.dot(h[2])).normalized()
	return Transform3D(Basis(f, p, f.cross(p)), h[0])


## Como o carregador fica na mão: igual a quando ela o segura encaixado na arma.
func grip_now() -> void:
	var g := rig.gun.transform
	var id: String = {"pente": "pente", "pistola": "pente", "tambor": "tambor", "clipe": "clipe", "cartuchos": "boca"}[style]
	_held = g.affine_inverse() * frame(_point(id, []))


# --- peças ----------------------------------------------------------------------------

## Separa a arma em corpo, carregador e ferrolho, uma vez por modelo.
static func split(id: String) -> Dictionary:
	if _cut.has(id):
		return _cut[id]
	var how: Dictionary = SPECIAL.get(id, {})
	var mag: Array = how.get("mag", MAG)
	var bolt: Array = how.get("bolt", BOLT)
	var out := {"corpo": null, "pente": null, "ferrolho": null}
	if how.has("box"):
		var b: Array = how.box
		var inside := func(c: Vector3) -> bool: return c.z > b[0] and c.z < b[1] and c.y < b[2]
		out.corpo = Rig.merged_part(id, "corpo", func(_n: String) -> bool: return true, func(c: Vector3) -> bool: return not inside.call(c))
		out.pente = Rig.merged_part(id, "pente", func(_n: String) -> bool: return true, inside)
	elif how.has("pump"):
		var p: Array = how.pump
		var grip := func(c: Vector3) -> bool: return c.z > p[0] and c.z < p[1] and c.y < p[2]
		out.corpo = Rig.merged_part(id, "corpo", func(_n: String) -> bool: return true, func(c: Vector3) -> bool: return not grip.call(c))
		out.ferrolho = Rig.merged_part(id, "ferrolho", func(_n: String) -> bool: return true, grip)
	else:
		out.corpo = Rig.merged_part(id, "corpo", func(n: String) -> bool: return n not in mag and n not in bolt)
		out.pente = Rig.merged_part(id, "pente", func(n: String) -> bool: return n in mag)
		out.ferrolho = Rig.merged_part(id, "ferrolho", func(n: String) -> bool: return n in bolt)
	if out.pente == null:
		out.pente = _spare(id, how.get("style", "pistola"))
	_cut[id] = out
	return out


## O que a mão traz quando o modelo não tem carregador separado, já no lugar em que
## encaixa: pente de pistola, cartucho, clipe da SKS ou carregador rápido do revólver.
static func _spare(id: String, style_: String) -> Mesh:
	var steel := Rig._m(Color(0.10, 0.10, 0.11), 0.45)
	var brass := Rig._m(Color(0.80, 0.58, 0.24), 0.35)
	var red := Rig._m(Color(0.62, 0.10, 0.07), 0.5)
	var out := ArrayMesh.new()
	var put := func(mesh: PrimitiveMesh, m: Material, at: Vector3, rot := Vector3.ZERO) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(mesh, 0, Transform3D(Basis.from_euler(rot), at))
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	match style_:
		"cartuchos":
			put.call(Rig._cyl(0.0105, 0.0105, 0.046, 10), red, Vector3(0, -0.005, -0.108), Vector3(PI / 2, 0, 0))
			put.call(Rig._cyl(0.0115, 0.0115, 0.014, 10), brass, Vector3(0, -0.005, -0.080), Vector3(PI / 2, 0, 0))
		"clipe":
			put.call(Rig._box(0.014, 0.085, 0.004), steel, Vector3(0, 0.095, -0.128))
			for i in 5:
				put.call(Rig._cyl(0.004, 0.0055, 0.052, 8), brass, Vector3(0, 0.062 + i * 0.0165, -0.156), Vector3(-PI / 2, 0, 0))
		"tambor":
			put.call(Rig._cyl(0.017, 0.017, 0.014, 12), steel, Vector3(0, 0.022, -0.012), Vector3(PI / 2, 0, 0))
			for i in 6:
				var a := i * TAU / 6
				put.call(Rig._cyl(0.0052, 0.0052, 0.032, 8), brass, Vector3(cos(a) * 0.0115, 0.022 + sin(a) * 0.0115, -0.034), Vector3(PI / 2, 0, 0))
		_: # pistola: dentro do punho, inclinado como ele
			put.call(Rig._box(0.017, 0.092, 0.030), steel, Vector3(0, -0.034, 0.018), Vector3(-0.22, 0, 0))
			put.call(Rig._box(0.021, 0.008, 0.038), Rig._m(Color(0.05, 0.05, 0.05)), Vector3(0, -0.082, 0.028), Vector3(-0.22, 0, 0))
			put.call(Rig._cyl(0.0045, 0.0045, 0.022, 8), brass, Vector3(0, 0.014, 0.006), Vector3(PI / 2, 0, 0))
	return out
