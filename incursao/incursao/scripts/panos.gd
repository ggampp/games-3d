class_name Panos
extends Node3D
## Os panos que o vento mexe de verdade nos acampamentos: a roupa dos varais, as redes camufladas e a lona dos barracos.
## Cada um é uma malha de pontos ligados por molas, calculada na placa (shaders/pano_molas.glsl) e desenhada por
## shaders/pano.gdshader. O vento é o de vento.gd: a rajada que deita o capim é a que levanta a roupa. Gente e arma
## empurram o pano, e quando o objeto quebra ele se solta e cai.
## O modelo do acampamento continua o mesmo: aqui só saem dele os triângulos de tecido. No celular e sem placa com
## computação (OpenGL, testes sem janela) nada disto acontece, e fica o tecido fixo do modelo.

const LADO := 32 ## pontos por quadro da folha
const COLUNAS := 8 ## quadros por linha da folha
const VOLTAS := 3 ## correções das molas em cada passo; com a do vento, dá um número par
const LONGE := 42.0 ## metros da câmera em que o pano para de ser calculado e fica como estava
const PERTO_BARRACO := 18.0 ## o mesmo para a lona dos barracos, que são muitos e de pano grande
const TOCA := 20.0 ## e além do qual gente não o empurra: de longe não se nota, e é metade do custo
const PERTO := 0.7 ## metros além do pano em que gente conta para a colisão
const MAX_CORPOS := 512
const AQUECE := 2.0 ## segundos em que todos são calculados ao entrar na fase: a lona assenta antes de alguém chegar perto
const CAIDO := 7.0 ## segundos até o pano que caiu parar de ser calculado

## Ladrilhos do atlas dos acampamentos (models/fontes/campo_inimigo/ladrilhos.py), na ordem de lá.
const PALHA_VERDE := 4
const SACO := 9
const AZUL := 14
const PRETA := 15
const VERDE := 16
const CORDA := 30
const CAMUFLADO := 38
## Cada peça: altura em metros, quilos por m² (frente e costas), se prende pelos ombros.
const ROUPAS := {"gandola": [0.82, 0.62, true], "camisa_preta": [0.80, 0.52, true], "camiseta": [0.68, 0.46, true], "regata": [0.70, 0.42, true], "camisa": [0.80, 0.50, true],
	"jeans": [1.04, 0.86, false], "calca_preta": [1.04, 0.70, false], "calca": [1.02, 0.70, false], "lenco": [0.95, 0.30, false]}
## O que se pendura: farda nos acampamentos do tráfico; nos outros, mais roupa de trabalho.
const FARDA := ["gandola", "calca_preta", "camisa_preta", "calca", "regata"]
const LIDA := ["jeans", "camiseta", "camisa", "regata", "gandola", "calca", "lenco"]
const TRAFICO := ["laboratorio", "deposito", "posto_radio"]
## Os paus da rede camuflada: x, z e altura, da ficha do modelo.
const PAUS := [[-2.9, 2.4, 2.2], [2.9, 2.4, 2.25], [-2.9, -2.4, 2.15], [2.9, -2.4, 2.2], [0.0, 0.0, 3.0], [0.0, 2.5, 2.4], [0.0, -2.5, 2.4]]

## Lona do teto e das paredes de cada barraco, com a cor que multiplica a foto.
const LONAS := [["lona_azul", Color(0.66, 0.74, 0.82), "lona_preta", Color(0.95, 0.95, 0.95)], ["lona_bege", Color(0.80, 0.82, 0.84), "lona_oliva", Color(0.80, 0.80, 0.74)],
	["lona_camuflada", Color(0.92, 0.92, 0.88), "lona_preta", Color(0.95, 0.95, 0.95)]]
const MODELOS := ["varal", "rede_camuflada", "barraco_lona"]

static var _nus := {} ## modelo -> malhas sem o tecido, feitas uma vez

var lista: Array[Dictionary] = []
var insone := false ## nos testes, ninguém dorme
var despertos := 0 ## quantos foram calculados no último quadro
var ultimas: Array = [] ## as cápsulas de gente do último quadro, para os testes
var folha := Texture2DRD.new()
var _was := {} ## de cada pessoa, onde as partes do corpo estavam no quadro anterior
var _preso := PackedFloat32Array()
var _manchas: Texture2D
var _rd: RenderingDevice
var _shader: RID
var _pipes: Array[RID] = [] ## vento, molas e última correção
var _tex: Array[RID] = []
var _sets: Array[RID] = []
var _amostra: RID
var _b_panos: RID
var _b_corpos: RID
var _agora := 0.0
var _trancos: Array = [] ## balas que acabaram de acertar um pano
var _molhado := 1.0 ## na chuva o tecido pesa mais


static func pode() -> bool:
	return not Options.touch and RenderingServer.get_rendering_device() != null


## Troca por pano o tecido dos varais e das redes desta fase. Devolve null se não há nenhum, ou se a máquina não dá conta.
static func pendura(w: World) -> Panos:
	var recs := w.breaks.recs.filter(func(r: Dictionary) -> bool: return r.get("model", "") in MODELOS)
	if recs.is_empty() or not pode():
		return null
	var p := Panos.new()
	w.add_child(p)
	if World.CLIMAS[w.clima].get("falls", "") == "chuva":
		p._molhado = 1.45
	var dice := RandomNumberGenerator.new()
	dice.seed = 63 + w._seed()
	var barracos := w._seed() # fases vizinhas começam por lonas diferentes
	for r: Dictionary in recs:
		var antes := p.lista.size()
		match r.model:
			"varal": p._varal(r.node, dice)
			"rede_camuflada": p._rede(r.node)
			"barraco_lona":
				p._barraco(r.node, LONAS[barracos % LONAS.size()])
				barracos += 1
		var meus := range(antes, p.lista.size())
		r.panos = meus
		var depois: Callable = r.get("on_break", Callable())
		r.on_break = func() -> void:
			if depois.is_valid():
				depois.call()
			if is_instance_valid(p):
				p.solta(meus)
	p._pronto(w.noise_tex)
	return p


# --- o que se pendura -------------------------------------------------------------------------

## Tira de um objeto de campo os ladrilhos de `fora` e os triângulos que `corta` recusa.
## `corta` recebe o ladrilho e o meio do triângulo, no espaço do modelo.
static func _despe(id: String, no: Node3D, fora: Array, corta: Callable) -> void:
	for m: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false):
		var key := id + "/" + m.name
		if not _nus.has(key):
			var a := m.mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var xf := no.global_transform.affine_inverse() * m.global_transform
			var fica := PackedInt32Array()
			for t in range(0, ix.size(), 3):
				var q := (uv[ix[t]] + uv[ix[t + 1]] + uv[ix[t + 2]]) / 3.0
				var qual := int(q.y * 11.0) * 4 + int(q.x * 4.0)
				if not (qual in fora or corta.call(qual, xf * ((v[ix[t]] + v[ix[t + 1]] + v[ix[t + 2]]) / 3.0))):
					fica.append_array([ix[t], ix[t + 1], ix[t + 2]])
			a[Mesh.ARRAY_INDEX] = fica
			var nova := ArrayMesh.new()
			if not fica.is_empty():
				nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			_nus[key] = nova
		m.mesh = _nus[key]
		if m.mesh.get_surface_count() > 0:
			m.set_surface_override_material(0, Campo.skin())


func _varal(no: Node3D, dice: RandomNumberGenerator) -> void:
	_despe("varal", no, [VERDE, CAMUFLADO, SACO], func(q: int, p: Vector3) -> bool: return q != CORDA and absf(p.z) < 0.05 and p.y > 1.70 and absf(p.x) < 1.95) # a roupa e os pregadores
	var xf := no.global_transform.orthonormalized()
	var fio := func(x: float) -> Vector3: return xf * Vector3(x, 1.75 + 0.03 * absf(x) + 0.0156 * x * x, 0)
	var monte: Array = (FARDA if World.mission.get("acampamento", World.plot.camp_id) in TRAFICO else LIDA).duplicate()
	for i in range(monte.size() - 1, 0, -1): # embaralha com o dado da fase
		var j := dice.randi_range(0, i)
		var t: String = monte[i]
		monte[i] = monte[j]
		monte[j] = t
	var roupas := []
	var largura := 0.0
	for r: String in monte:
		var w := _largo(r)
		if roupas.size() < 5 and largura + w + 0.13 * (roupas.size() + 2) < 3.84:
			roupas.append(r)
			largura += w
	var vao := (3.84 - largura) / (roupas.size() + 1)
	var x := -1.92 + vao
	for r: String in roupas:
		var alto: float = ROUPAS[r][0]
		var largo := _largo(r)
		var n := Vector2i(clampi(roundi(largo / 0.055), 9, 20), clampi(roundi(alto / 0.055), 12, 20))
		var a: Vector3 = fio.call(x)
		var b: Vector3 = fio.call(x + largo)
		var pega := []
		for f: float in ([0.27, 0.73] if ROUPAS[r][2] else [0.0, 1.0]):
			var c := roundi(f * (n.x - 1))
			var at: Vector3 = fio.call(x + largo * c / (n.x - 1))
			pega.append([c, 0, at, 0.0])
			_pregador(at, xf.basis)
		var forma := func(u: float, v: float) -> Vector3: return a.lerp(b, u) - Vector3(0, alto * v, 0)
		add(r, n, Vector2(largo, alto), forma, pega, [], {"foto": _foto(r), "corta": 0.0 if r == "lenco" else 1.0, "passa": 0.25, "tom": Color(0.9, 0.9, 0.88)},
			ROUPAS[r][1], 0.05, 1.0, 0.25)
		x += largo + vao


static func _foto(id: String) -> Texture2D:
	return load("res://art/panos/%s.webp" % id)


static func _largo(r: String) -> float:
	return float(ROUPAS[r][0]) * _foto(r).get_width() / _foto(r).get_height()


func _pregador(at: Vector3, giro: Basis) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(0.013, 0.075, 0.024)
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = Rig._textured("madeira")
	mi.visibility_range_end = 24.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(giro, at + Vector3(0, -0.012, 0))
	add_child(mi)


## A rede pende dos sete paus por laços curtos, com os cantos amarrados em estacas.
func _rede(no: Node3D) -> void:
	_despe("rede_camuflada", no, [CAMUFLADO, PALHA_VERDE], func(q: int, p: Vector3) -> bool: return q == CORDA and (absf(p.x) > 3.02 or absf(p.z) > 2.62)) # e os estais antigos
	var xf := no.global_transform.orthonormalized()
	var w := Vector2(3.55, 3.05)
	var forma := func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 2.0
		var z := (0.5 - v) * 2.0
		return xf * Vector3(x * w.x, 2.42 + 0.78 * (1.0 - absf(x)) * (1.0 - absf(z)), z * w.y)
	var laco := []
	for i in 2:
		for j in 2:
			var chao := xf * Vector3((i * 2 - 1) * 4.1, 0.0, (1 - j * 2) * 3.5)
			chao.y = Relief.at(chao.x, chao.z) + 0.06
			laco.append([i * 31, j * 27, chao, chao.distance_to(forma.call(float(i), float(j))) + 0.05])
	for t: Array in PAUS: # em cada pau, um laço que deixa a rede subir um palmo
		laco.append([roundi((t[0] / w.x * 0.5 + 0.5) * 31), roundi((0.5 - t[1] / w.y * 0.5) * 27), xf * Vector3(t[0], t[2] + 0.06, t[1]), 0.22])
	add("rede", Vector2i(32, 28), w * 2.06, forma, laco, PAUS.map(func(t: Array) -> Array: return [xf * Vector3(t[0], 0, t[1]), xf * Vector3(t[0], t[2], t[1]), 0.10, 0.5]),
		{"foto": _foto("rede"), "corta": 1.0, "passa": 0.10, "repete": Vector2(1.7, 2.0), "tom": Color(0.80, 0.88, 0.74)}, 0.30, 0.03, 1.1, 0.60)


## O barraco fica com a armação, a cama, a rede e o caixote; teto e três paredes viram lona amarrada com folga. A frente
## continua aberta. As caixas de colisão são as de sempre: a parede de lona barra gente, bala e visão.
## As medidas são as de models/fontes/campo_inimigo/barraco_lona.sculta.
func _barraco(no: Node3D, lonas: Array) -> void:
	_despe("barraco_lona", no, [AZUL, PRETA], func(q: int, p: Vector3) -> bool: return q == CORDA and (absf(p.x) > 2.16 or absf(p.z) > 1.98)) # e os estais antigos
	var xf := no.global_transform.orthonormalized()
	var teto := [_apoio(xf, Vector3(0, 2.60, 2.15), Vector3(0, 2.58, -2.15), 0.055)]
	var esteios := []
	for s: float in [-1.0, 1.0]:
		teto.append(_apoio(xf, Vector3(s * 2.05, 1.88, 2.1), Vector3(s * 2.05, 1.88, -2.1), 0.05))
		for z: float in [1.7, 0.6, -0.6, -1.7]:
			teto.append(_apoio(xf, Vector3(0, 2.60, z), Vector3(s * 2.30, 1.80, z), 0.035))
		for z: float in [-1.75, 0.0, 1.75]:
			esteios.append([xf * Vector3(s * 2.05, 0, z), xf * Vector3(s * 2.05, 1.9, z), 0.06, 0.15])
	var desde := lista.size()
	_telhado(xf, teto, lonas[0], lonas[1])
	var cama := [xf * Vector3(-1.375, 0.31, -0.15), Vector3(0.47, 0.31, 1.16), xf.basis.get_rotation_quaternion(), 0.3]
	var poste := [xf * Vector3(0, 0, -1.78), xf * Vector3(0, 2.6, -1.78), 0.065, 0.15]
	_parede(xf, Vector3(-2.0, 1.84, -1.86), Vector3(2.0, 1.84, -1.86), 1.80, Vector2i(25, 11), [esteios[0], esteios[3], poste], lonas[2], lonas[3])
	_parede(xf, Vector3(-2.13, 1.84, 1.70), Vector3(-2.13, 1.84, -1.72), 1.78, Vector2i(21, 11), esteios.slice(0, 3) + [cama], lonas[2], lonas[3])
	_parede(xf, Vector3(2.13, 1.84, -1.72), Vector3(2.13, 1.84, 1.70), 1.78, Vector2i(21, 11), esteios.slice(3, 6), lonas[2], lonas[3])
	for o in lista.slice(desde): # quando desaba, a lona fica por cima dos paus caídos e da cama
		o.monte = [[xf * Vector3(0.2, 0.16, 0), Vector3(1.5, 0.16, 1.4), cama[2], 0.9], [cama[0], Vector3(0.47, 0.28, 1.1), cama[2], 0.9]]


## Cumeeira, frechal ou caibro: a lona só o toca por cima, e escorrega para o lado de fora.
func _apoio(xf: Transform3D, a: Vector3, b: Vector3, r: float) -> Array:
	var x := (a.x + b.x) * 0.5
	return [xf * a, xf * b, r, 0.15, (xf.basis * Vector3(0.36 * signf(x) if absf(x) > 0.3 else 0.0, 1, 0)).normalized()]


## Um pano só por cima da cumeeira, 7% maior que a armação: sobra lona para encher e cair com a rajada.
func _telhado(xf: Transform3D, armacao: Array, foto: String, tom: Color) -> void:
	const W := 2.05 # da cumeeira ao frechal
	const ALTO := 2.64
	const BAIXO := 1.92
	const FUNDO := 2.17
	const N := Vector2i(25, 19) # lona grossa: um ponto a cada palmo basta
	var queda := (ALTO - BAIXO) / W
	var desce := sqrt(1.0 + queda * queda)
	var meia := (W + 0.40) * desce * 1.07
	var forma := func(u: float, v: float) -> Vector3:
		var s := (u - 0.5) * 2.0 * meia / desce
		return xf * Vector3(s, ALTO + 0.10 - absf(s) * queda, (0.5 - v) * 2.0 * FUNDO)
	var laco := []
	for i in 2:
		for j in 2: # cantos: corda até a estaca
			var chao := xf * Vector3((i * 2 - 1) * 2.95, 0.0, (1 - j * 2) * 2.45)
			chao.y = Relief.at(chao.x, chao.z) + 0.10
			laco.append([i * (N.x - 1), j * (N.y - 1), chao, chao.distance_to(forma.call(float(i), float(j))) + 0.25])
		for k: int in [6, 12]: # meio das beiras: laço no frechal
			var onde := xf * Vector3((i * 2 - 1) * W, BAIXO, (0.5 - k / 18.0) * 2.0 * FUNDO)
			laco.append([i * (N.x - 1), k, onde, onde.distance_to(forma.call(float(i), k / 18.0)) + 0.40])
	for j in 2: # pontas da cumeeira
		laco.append([N.x / 2, j * (N.y - 1), xf * Vector3(0, ALTO, (1 - j * 2) * (FUNDO - 0.04)), 0.16])
	var o := add("teto", N, Vector2(meia, FUNDO) * 2.0, forma, laco, armacao, {"foto": _foto(foto), "tom": tom, "passa": 0.30, "aspero": 0.75}, 0.34, 0.07, 1.15, 0.0)
	o.longe = PERTO_BARRACO


## Pende do frechal por laços, com 9% de sobra que vira dobra, e a barra presa a cada esteio por cordinha frouxa.
func _parede(xf: Transform3D, a: Vector3, b: Vector3, alto: float, n: Vector2i, armacao: Array, foto: String, tom: Color) -> void:
	a = xf * a
	b = xf * b
	var fora := (b - a).cross(Vector3.UP).normalized()
	var larga := a.distance_to(b)
	var laco := []
	var quantos := roundi(larga / 0.62)
	for i in quantos + 1:
		var c := roundi(float(i) / quantos * (n.x - 1))
		laco.append([c, 0, a.lerp(b, float(c) / (n.x - 1)) + Vector3.UP * 0.03, 0.05])
	for t: float in [0.0, 0.5, 1.0]: # em cada esteio: a parede não pode abrir além de onde a caixa dela barra
		var c := roundi(t * (n.x - 1))
		laco.append([c, n.y - 1, a.lerp(b, t) - Vector3.UP * (alto - 0.10), 0.16 if t == 0.5 else 0.20])
	var forma := func(u: float, v: float) -> Vector3: return a.lerp(b, u) - Vector3.UP * alto * v + fora * 0.055 * sin(u * quantos * TAU) * (0.3 + 0.7 * v)
	var o := add("parede", n, Vector2(larga * 1.09, alto), forma, laco, armacao, {"foto": _foto(foto), "tom": tom, "passa": 0.14, "aspero": 0.7}, 0.32, 0.05, 1.15, 0.0)
	o.longe = PERTO_BARRACO


# --- a folha de panos -------------------------------------------------------------------------

## `forma` recebe (u, v) de 0 a 1 e devolve o lugar no mundo. `amarras`: [coluna, linha, lugar, folga em metros].
## `corpos`: cápsulas [a, b, raio, atrito] ou caixas [centro, meio tamanho, giro, atrito]. `fura`: quanto do vento passa pelo tecido.
func add(nome: String, n: Vector2i, tamanho: Vector2, forma: Callable, amarras: Array, corpos: Array, cor: Dictionary, kg: float, dobra: float, ar: float, fura: float) -> Dictionary:
	var i := lista.size()
	var canto := Vector2i(i % COLUNAS, i / COLUNAS) * LADO
	var box := AABB(forma.call(0.0, 0.0), Vector3.ZERO)
	for k in 25:
		box = box.expand(forma.call((k % 5) / 4.0, (k / 5) / 4.0))
	var meio := box.get_center()
	var o := {"nome": nome, "n": n, "tamanho": tamanho, "passo": tamanho / Vector2(n.x - 1, n.y - 1), "forma": forma, "amarras": amarras, "corpos": corpos, "canto": canto, "cordas": [],
		"kg": kg * _molhado, "dobra": dobra, "ar": ar, "fura": fura, "chao": Relief.at(meio.x, meio.z), "ate": INF, "base": box, "longe": LONGE, "monte": []}
	var pende := amarras.all(func(t: Array) -> bool: return t[1] == 0) # só preso em cima: alcança a própria altura para qualquer lado
	o.caixa = box.grow(tamanho.y * 1.15 if pende else 0.3 + maxf(tamanho.x, tamanho.y) * 0.3) # até onde ele pode ir
	var m := ShaderMaterial.new()
	m.shader = World.shade("pano")
	m.set_shader_parameter("folha", folha)
	m.set_shader_parameter("quadro", canto)
	m.set_shader_parameter("pontos", n)
	m.set_shader_parameter("trama", tamanho * 420.0)
	for k: String in cor:
		m.set_shader_parameter(k, cor[k])
	var fina := 7.0 if nome in ["teto", "parede"] else 16.0
	for k in 2: # de perto, dois quadrinhos por malha; de longe, um
		var chapa := PlaneMesh.new()
		chapa.size = Vector2.ONE
		chapa.subdivide_width = (n.x - 1) * (2 - k) - 1
		chapa.subdivide_depth = (n.y - 1) * (2 - k) - 1
		var mi := MeshInstance3D.new()
		mi.mesh = chapa
		mi.material_override = m
		mi.custom_aabb = o.caixa
		if k == 0:
			mi.visibility_range_end = fina
		else:
			mi.visibility_range_begin = fina
		add_child(mi)
	for t: Array in amarras:
		if t[3] > 0.02:
			var c := _corda(canto + Vector2i(t[0], t[1]), t[2], t[3], o.caixa)
			add_child(c)
			o.cordas.append(c)
	lista.append(o)
	return o


func _corda(ponto: Vector2i, fixo: Vector3, folga: float, caixa: AABB) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 1.0
	c.height = 1.0
	c.radial_segments = 5
	c.rings = 6
	c.cap_top = false
	c.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/corda_pano.gdshader")
	m.set_shader_parameter("folha", folha)
	m.set_shader_parameter("ponto", ponto)
	m.set_shader_parameter("fixo", fixo)
	m.set_shader_parameter("folga", folga)
	m.set_shader_parameter("foto", load("res://art/texturas/corda.png"))
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	mi.custom_aabb = caixa.expand(fixo)
	mi.visibility_range_end = 30.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _pronto(manchas: Texture2D) -> void:
	_manchas = manchas
	visible = false # até a placa ter os pontos
	var w := COLUNAS * LADO
	var h := ceili(float(lista.size()) / COLUNAS) * LADO
	var lugar := PackedFloat32Array()
	var guia := PackedFloat32Array()
	lugar.resize(w * h * 4)
	_preso.resize(w * h * 4)
	guia.resize(w * h * 4)
	var panos := PackedFloat32Array()
	for o in lista:
		var n: Vector2i = o.n
		var laco := {}
		for t: Array in o.amarras:
			laco[Vector2i(t[0], t[1])] = t
		for y in n.y:
			for x in n.x:
				var at: int = ((o.canto.y + y) * w + o.canto.x + x) * 4
				var p: Vector3 = o.forma.call(float(x) / (n.x - 1), float(y) / (n.y - 1))
				var mine: Array = laco.get(Vector2i(x, y), [])
				if mine and mine[3] <= 0.02:
					p = mine[2]
				lugar[at] = p.x
				lugar[at + 1] = p.y
				lugar[at + 2] = p.z
				lugar[at + 3] = 1.0
				_preso[at + 3] = -1.0
				if mine:
					_preso[at] = mine[2].x
					_preso[at + 1] = mine[2].y
					_preso[at + 2] = mine[2].z
					_preso[at + 3] = 0.0 if mine[3] <= 0.02 else mine[3]
				else: # o ponto amarrado mais perto, medido no pano esticado
					var best := INF
					for k: Vector2i in laco:
						var far := (Vector2(k.x - x, k.y - y) * (o.passo as Vector2)).length()
						if far < best:
							best = far
							guia[at] = o.canto.x + k.x
							guia[at + 1] = o.canto.y + k.y
							guia[at + 2] = far * 1.015
				guia[at + 3] = 1.0
		panos.append_array([n.x, n.y, o.passo.x, o.passo.y, o.kg, o.dobra, o.ar, o.fura, 0, 0, 1, 0, o.chao, 0, 0, 0])
	if manchas.get_image() == null: # o ruído do vento é gerado em segundo plano
		await manchas.changed
	RenderingServer.call_on_render_thread(_montar.bind(Vector2i(w, h), lugar.to_byte_array(), _preso.to_byte_array(), guia.to_byte_array(), panos.to_byte_array(), manchas.get_rid()))


func _montar(size: Vector2i, lugar: PackedByteArray, preso: PackedByteArray, guia: PackedByteArray, panos: PackedByteArray, manchas: RID) -> void:
	_rd = RenderingServer.get_rendering_device()
	_shader = _rd.shader_create_from_spirv((load("res://shaders/pano_molas.glsl") as RDShaderFile).get_spirv())
	for k in 3:
		var c := RDPipelineSpecializationConstant.new()
		c.constant_id = 0
		c.value = k
		_pipes.append(_rd.compute_pipeline_create(_shader, [c]))
	var f := RDTextureFormat.new()
	f.width = size.x
	f.height = size.y
	f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	for d: PackedByteArray in [lugar, lugar, lugar, preso, guia]:
		_tex.append(_rd.texture_create(f, RDTextureView.new(), [d]))
	var s := RDSamplerState.new()
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	s.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	_amostra = _rd.sampler_create(s)
	_b_panos = _rd.storage_buffer_create(panos.size(), panos)
	_b_corpos = _rd.storage_buffer_create(MAX_CORPOS * 64)
	for way in 2:
		var us: Array[RDUniform] = []
		for k in 5:
			var u := RDUniform.new()
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
			u.binding = k
			u.add_id(_tex[[way, 1 - way, 2, 3, 4][k]])
			us.append(u)
		var t := RDUniform.new()
		t.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		t.binding = 5
		t.add_id(_amostra)
		t.add_id(RenderingServer.texture_get_rd_texture(manchas))
		us.append(t)
		for k in 2:
			var b := RDUniform.new()
			b.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
			b.binding = 6 + k
			b.add_id([_b_panos, _b_corpos][k])
			us.append(b)
		_sets.append(_rd.uniform_set_create(us, _shader, 0))
	folha.texture_rd_rid = _tex[0]
	show.call_deferred()


## Solta estes panos: as amarras somem e eles caem. Chamado quando o objeto quebra.
func solta(quais: Array) -> void:
	for i: int in quais:
		var o := lista[i]
		if o.ate < INF:
			continue
		o.ate = _agora + CAIDO
		o.corpos = _caixas(o.base) + o.monte
		o.caixa = (o.caixa as AABB).expand(Vector3(o.base.get_center().x, o.chao, o.base.get_center().z)).grow(0.8)
		for c: Node in o.cordas:
			c.queue_free()
		for t: Array in o.amarras:
			_preso[((o.canto.y + t[1]) * COLUNAS * LADO + o.canto.x + t[0]) * 4 + 3] = -1.0
	for m in get_children():
		if m is MeshInstance3D and m.mesh is PlaneMesh:
			for i: int in quais:
				if (m.material_override as ShaderMaterial).get_shader_parameter("quadro") == lista[i].canto:
					m.custom_aabb = lista[i].caixa
	var dados := _preso.to_byte_array()
	RenderingServer.call_on_render_thread(func() -> void:
		if _tex.size() > 3:
			_rd.texture_update(_tex[3], 0, dados))


## Uma bala acertou a lona: ela dá um tranco naquele ponto.
func tranco(at: Vector3, dir: Vector3) -> void:
	if _trancos.size() < 6 and lista.any(func(o: Dictionary) -> bool: return o.get("acordado", false) and (o.caixa as AABB).has_point(at)):
		var vai := dir.normalized() * 5.0
		_trancos.append([at - dir.normalized() * 0.16, at, 0.09, vai, vai, 4])


## As caixas do que está embaixo: fardo, caixote, tambor. O pano que cai fica jogado por cima.
func _caixas(onde: AABB) -> Array:
	var area := onde.grow(1.0)
	area.position.y -= 3.0
	area.size.y += 3.0
	var out := []
	for r: Dictionary in Game.world.breaks.recs:
		if r.broken or not is_instance_valid(r.body) or not area.has_point((r.pos as Vector3) + Vector3.UP * 0.5):
			continue
		for c: CollisionShape3D in (r.body as Node).find_children("*", "CollisionShape3D", true, false):
			if c.shape is BoxShape3D and out.size() < 24:
				out.append([c.global_position, (c.shape as BoxShape3D).size * 0.5, c.global_basis.get_rotation_quaternion(), 0.5])
	return out


# --- cada quadro ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _sets.is_empty() or not visible:
		return
	_agora += minf(delta, 0.1)
	# passos de 1/240 s; abaixo de 30 quadros o pano anda mais devagar, em vez de pesar ainda mais
	var dt := minf(delta, 1.0 / 30.0)
	var passos := clampi(ceili(dt * 240.0 - 0.1), 2, 8)
	var corpos := PackedFloat32Array()
	var faixas := []
	var caps := []
	var olho := get_viewport().get_camera_3d()
	despertos = 0
	for o in lista:
		o.acordado = _agora < o.ate and (insone or _agora < AQUECE or _vale(o, olho))
		o.toca = insone or olho and olho.global_position.distance_to(o.base.get_center()) < TOCA
		despertos += int(o.acordado)
	if despertos == 0:
		_was.clear()
		return
	caps = _capsulas(dt)
	ultimas = caps
	for c: Array in _trancos: # a bala empurra por três quadros
		c[0] += c[3] * dt
		c[1] = c[0]
		c[5] -= 1
	_trancos = _trancos.filter(func(c: Array) -> bool: return c[5] > 0)
	for o in lista:
		var first: int = corpos.size() / 16
		if o.acordado:
			for c: Array in o.corpos:
				if c.size() == 5: # apoio de mão única, com o lado de cima
					corpos.append_array([c[0].x, c[0].y, c[0].z, c[2], c[1].x, c[1].y, c[1].z, c[3], 0, 0, 0, 1, c[4].x, c[4].y, c[4].z, 0])
				elif c[2] is Quaternion: # caixa: centro, meio tamanho, giro, atrito
					var q: Quaternion = c[2]
					corpos.append_array([c[0].x, c[0].y, c[0].z, -1.0, c[1].x, c[1].y, c[1].z, c[3], q.x, q.y, q.z, q.w, 0, 0, 0, 0])
				else:
					corpos.append_array([c[0].x, c[0].y, c[0].z, c[2], c[1].x, c[1].y, c[1].z, c[3], 0, 0, 0, 0, 0, 0, 0, 0])
			var box: AABB = (o.caixa as AABB).grow(PERTO)
			for c: Array in (caps if o.toca else []) + _trancos:
				if corpos.size() / 16 < MAX_CORPOS and (box.has_point(c[0]) or box.has_point(c[1])):
					corpos.append_array([c[0].x, c[0].y, c[0].z, c[2], c[1].x, c[1].y, c[1].z, 0.35, c[3].x, c[3].y, c[3].z, 0, c[4].x, c[4].y, c[4].z, 0])
		faixas.append([first, corpos.size() / 16 - first, 1, int(o.acordado)])
	var v: Vento = Game.world.vento
	var sopro := PackedFloat32Array([v._way.x, v._way.y, v.strength, v._gone, v.air.x, v.air.y, v.air.z, v.air.w])
	RenderingServer.call_on_render_thread(_rodar.bind(passos, dt / passos, corpos.to_byte_array(), faixas, sopro, v._now))


func _vale(o: Dictionary, olho: Camera3D) -> bool:
	if olho == null:
		return false
	var meio: Vector3 = o.caixa.get_center()
	var dist := olho.global_position.distance_to(meio)
	return dist < float(o.longe) * Options.reach() and (dist < 5.0 + o.caixa.size.length() * 0.5 or not olho.is_position_behind(meio))


## As partes do corpo de quem está perto de um pano acordado, com a velocidade: [a, b, raio, velocidade de a, velocidade de b].
func _capsulas(dt: float) -> Array:
	var out := []
	for s: Soldier in Game.squad + Game.enemies + Game.allies:
		var r: Rig = s.rig if is_instance_valid(s) else null
		if r == null or r._joints.size() < 13 or not r.is_visible_in_tree():
			continue
		var aqui := r.global_position + Vector3.UP
		if not lista.any(func(o: Dictionary) -> bool: return o.acordado and o.toca and (o.caixa as AABB).grow(1.3).has_point(aqui)):
			_was.erase(r.get_instance_id())
			continue
		var j: Array[Vector3] = []
		for p in r._joints:
			j.append(r.global_transform * p)
		j.resize(13)
		j.append(r.gun.global_position) # a arma também empurra: sem ela, o cano fura o pano
		j.append(r.muzzle_pos())
		var id := r.get_instance_id()
		var old: Array = _was.get(id, j)
		if (old[2] as Vector3).distance_to(j[2]) > 1.0: # mudou de lugar de repente
			old = j
		_was[id] = j
		for c: Array in PARTES:
			var a: Vector3 = (j[c[0]] + j[c[1]]) * 0.5
			var b: Vector3 = (j[c[2]] + j[c[3]]) * 0.5
			out.append([a, b, c[4], (a - (old[c[0]] + old[c[1]]) * 0.5) / dt, (b - (old[c[2]] + old[c[3]]) * 0.5) / dt])
	return out


## Cada parte vai do meio de duas articulações de Rig._joints ao meio de outras duas; a última medida é o raio.
const PARTES := [[13, 13, 14, 14, 0.085], [5, 5, 7, 7, 0.065], [6, 6, 8, 8, 0.065], [0, 0, 5, 5, 0.075], [1, 1, 6, 6, 0.075], [9, 9, 11, 11, 0.08], [10, 10, 12, 12, 0.08],
	[2, 2, 9, 9, 0.105], [3, 3, 10, 10, 0.105], [4, 4, 4, 4, 0.15], [0, 0, 1, 1, 0.12], [0, 1, 2, 3, 0.20]]


func _rodar(passos: int, h: float, corpos: PackedByteArray, faixas: Array, sopro: PackedFloat32Array, agora: float) -> void:
	if corpos.size() > 0:
		_rd.buffer_update(_b_corpos, 0, corpos.size(), corpos)
	for i in faixas.size():
		_rd.buffer_update(_b_panos, i * 64 + 32, 16, PackedFloat32Array(faixas[i]).to_byte_array())
	var colunas := mini(lista.size(), COLUNAS) * LADO / 8
	var linhas := ceili(float(lista.size()) / COLUNAS) * LADO / 8
	var push := sopro.to_byte_array()
	push.resize(64)
	push.encode_float(32, h)
	push.encode_float(52, lista.size())
	var l := _rd.compute_list_begin()
	var way := 0
	for s in passos:
		push.encode_float(36, agora - (passos - s) * h)
		push.encode_s32(40, s)
		push.encode_float(48, (passos - 1 - s) * h)
		for m in 1 + VOLTAS:
			push.encode_float(44, 1.0 if m > 1 else 0.8)
			_rd.compute_list_bind_compute_pipeline(l, _pipes[0 if m == 0 else (2 if m == VOLTAS else 1)])
			_rd.compute_list_bind_uniform_set(l, _sets[way], 0)
			_rd.compute_list_set_push_constant(l, push, 64)
			_rd.compute_list_dispatch(l, colunas, linhas, 1)
			_rd.compute_list_add_barrier(l)
			way = 1 - way
	_rd.compute_list_end()


## Traz os pontos da placa, para os testes: um PackedVector3Array por pano.
func pontos() -> Array:
	var got := []
	RenderingServer.call_on_render_thread(func() -> void: got.append(_rd.texture_get_data(_tex[0], 0)))
	RenderingServer.force_sync()
	var f := (got[0] as PackedByteArray).to_float32_array()
	var out := []
	for o in lista:
		var l := PackedVector3Array()
		for y in o.n.y:
			for x in o.n.x:
				var at: int = ((o.canto.y + y) * COLUNAS * LADO + o.canto.x + x) * 4
				l.append(Vector3(f[at], f[at + 1], f[at + 2]))
		out.append(l)
	return out


func _exit_tree() -> void:
	folha.texture_rd_rid = RID()
	var rd := _rd
	var all := _sets + _pipes + [_shader, _b_panos, _b_corpos, _amostra] + _tex
	_sets.clear()
	_pipes.clear()
	_tex.clear()
	_rd = null
	RenderingServer.call_on_render_thread(func() -> void:
		for r: RID in all:
			if rd and r.is_valid():
				rd.free_rid(r))
