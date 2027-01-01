class_name Flora
extends Terrain
## Segunda camada do mundo: árvores, samambaias, moitas e tudo que cresce. As espécies e a parte
## de cada uma vêm do tema (ver Terrain.TREES).

const LOD_AT := 18.0 ## distância em que a mata troca para a malha simples
var forest: Forest
var _lods := [] ## [MultiMesh, malha de perto, malha de longe, centro do bloco]
var _lod_at := {} ## bloco de 30 m -> os de `_lods` que estão nele
var _lod_i := 0
var _boulder_skin: Material
var _feet: Array[Vector2] = [] ## sumaúmas: debaixo delas o mato é ralo


var beira: Beira


## As margens: barranco, parede de folha, galhada e árvores caídas.
func _riverside() -> void:
	if beira == null:
		return
	beira.cortinas(_debrucadas, func(p: Vector2) -> float: return _alturas.get(p, 5.0))
	beira.planta()
	beira.pinguelas()


var _verde := {}

## O material do que é feito por Folhagem: um por balanço, para todas as plantas saírem juntas.
func verde(balanco: float) -> ShaderMaterial:
	if not _verde.has(balanco):
		_verde[balanco] = Folhagem.material(Color(0.56, 0.81, 0.58) * (Themes.now.plants.tone as Color), balanco, true)
	return _verde[balanco]


## Perto a malha cheia, longe a simples. A cada quadro confere os blocos em volta de quem olha, e
## mais alguns do resto do mapa, para o caso de a câmera ter saltado de lugar.
func _swap_lods() -> void:
	if Game.camera == null or _lods.is_empty() or Engine.get_process_frames() % 4 != 0:
		return
	var eye := Game.camera.eye()
	var turn: Array = []
	for i in 3:
		_lod_i = (_lod_i + 1) % _lods.size()
		turn.append(_lods[_lod_i])
	var c := Vector2i(floori(eye.x / 30.0), floori(eye.z / 30.0))
	for cz in range(c.y - 2, c.y + 3):
		for cx in range(c.x - 2, c.x + 3):
			turn.append_array(_lod_at.get(Vector2i(cx, cz), []))
	for l: Array in turn:
		var d := maxf(absf(eye.x - l[3].x), absf(eye.z - l[3].z)) - 15.0
		var near: bool = d < LOD_AT * Options.reach() + (3.0 if l[0].mesh == l[1] else -3.0)
		var want: Mesh = l[1] if near else l[2]
		if l[0].mesh != want:
			l[0].mesh = want


# --- vegetação ------------------------------------------------------------------


## Folhagem com foto de art/mata/. `tone` clareia ou escurece a foto; `tint` é a cor das folhas soltas.
func _photo_leaf(photo: String, tone: Color, tint: Color, sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Terrain.shade("foliage")
	m.set_shader_parameter("skin", load("res://art/mata/%s.png" % photo))
	m.set_shader_parameter("tone", Vector3(tone.r, tone.g, tone.b))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("sway", sway)
	return m


## Cartão com a foto de um galho: sai de `root` na direção `along` e verga na ponta.
## A luz vem de `n`, a direção da copa naquele ponto, e não da face plana do cartão.
func _card(st: SurfaceTool, root: Vector3, along: Vector3, side: Vector3, n: Vector3, droop: float, sway := Vector2(0.4, 0.8)) -> void:
	var mid := root + along * 0.55
	var tip := root + along + Vector3.DOWN * droop
	var rows := [[root, 1.0, sway.x], [mid, 0.45, (sway.x + sway.y) * 0.5], [tip, 0.0, sway.y]]
	st.set_normal(n)
	for i in 2:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for v: Array in [[a, -1.0], [b, -1.0], [a, 1.0], [a, 1.0], [b, -1.0], [b, 1.0]]:
			st.set_uv(Vector2(0.5, v[0][2]))
			st.set_uv2(Vector2(0.5 + 0.5 * v[1], v[0][1]))
			st.add_vertex(v[0][0] + side * v[1])


## Folha arqueada com foto: sai da base, sobe e cai na ponta, dobrada em V na nervura.
func _frond(st: SurfaceTool, yaw: float, length: float, width: float, rise: float, droop: float, segs: int, shade: float) -> void:
	var out := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-out.z, 0, out.x) * width * 0.5
	var fold := Vector3.DOWN * width * 0.14
	var n := (Vector3.UP + out * 0.45).normalized()
	for i in segs:
		var row := []
		for t: float in [float(i) / segs, float(i + 1) / segs]:
			row.append([out * length * t * (1.0 - 0.15 * t) + Vector3.UP * (rise * t - droop * t * t), t])
		var s := shade * lerpf(0.45, 1.0, (i + 0.5) / segs) # o miolo da touceira fica na sombra
		st.set_color(Color(s, s, s))
		st.set_normal(n)
		for sx: float in [-1.0, 1.0]:
			for v: Array in [[0, 0.0], [1, 0.0], [0, sx], [0, sx], [1, 0.0], [1, sx]]:
				var r: Array = row[v[0]]
				st.set_uv(Vector2(0.5, r[1]))
				st.set_uv2(Vector2(0.5 + 0.5 * v[1], 1.0 - r[1]))
				st.add_vertex(r[0] + side * v[1] + (fold if v[1] != 0.0 else Vector3.ZERO))


func _palm_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 17:
		var high := i % 2 == 0
		_frond(st, TAU * i / 17.0 + rng.randf_range(-0.2, 0.2), rng.randf_range(2.9, 3.7), 1.5,
			rng.randf_range(2.0, 3.0) if high else rng.randf_range(0.5, 1.4), rng.randf_range(2.4, 3.4), 5, rng.randf_range(0.85, 1.15))
	return st.commit()


## Copa de embaúba: galhos em candelabro, cada um com um guarda-sol de folhas recortadas.
func _umbrella_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	for i in 8:
		var yaw := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw)) * (rng.randf_range(1.2, 2.3) if i < 7 else 0.0)
		var tip := out + Vector3.UP * rng.randf_range(0.7, 2.0)
		st.set_color(Color(0.095, 0.085, 0.065, 0.0))
		st.set_uv(Vector2(0.5, 0.2))
		for k in 3: # galho
			var a := TAU * k / 3.0
			var b := TAU * (k + 1) / 3.0
			var ra := Vector3(cos(a), 0, sin(a)) * 0.05
			var rb := Vector3(cos(b), 0, sin(b)) * 0.05
			st.set_normal((ra + rb).normalized())
			var low := Vector3.DOWN * 0.6
			for v: Vector3 in [low + ra, tip + ra * 0.6, low + rb, low + rb, tip + ra * 0.6, tip + rb * 0.6]:
				st.add_vertex(v)
		for k in 7: # cada folha é um guarda-sol raso, inclinado para fora
			var a := TAU * k / 6.0 + rng.randf_range(-0.2, 0.2)
			var d := Vector3(cos(a), 0, sin(a)) * (1.0 if k < 6 else 0.0)
			var up := (Vector3.UP + d * rng.randf_range(0.35, 0.8)).normalized()
			var x := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			var z := x.cross(up)
			var r := rng.randf_range(0.48, 0.70)
			var mid := tip + d * 0.62 + Vector3.UP * rng.randf_range(0.0, 0.25)
			var s := rng.randf_range(0.8, 1.15)
			st.set_color(Color(s, s, s))
			st.set_normal((Vector3.UP + d * 0.5).normalized())
			for q in 4:
				for v: Array in [[0.0, 0.0], [cos(TAU * (q + 0.5) / 4.0), sin(TAU * (q + 0.5) / 4.0)], [cos(TAU * (q + 1.5) / 4.0), sin(TAU * (q + 1.5) / 4.0)]]:
					var e := Vector2(v[0], v[1]) * sqrt(2.0)
					st.set_uv(Vector2(0.5, 0.7))
					st.set_uv2(Vector2(0.5, 0.5) + e * 0.5)
					st.add_vertex(mid + (x * e.x + z * e.y) * r - up * 0.22 * r * e.length())
	return st.commit()


## Touceira de bambu: colmos que se abrem para fora, com tufos de folhas finas no alto.
func _bamboo() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)
	for i in 13:
		var yaw := TAU * i / 13.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var root := out * rng.randf_range(0.05, 0.5)
		var h := rng.randf_range(5.0, 8.0)
		var bend := rng.randf_range(0.6, 2.2)
		var at := func(t: float) -> Vector3: return root + out * bend * t * t + Vector3.UP * h * (t - 0.12 * t * t * t)
		var shade := rng.randf_range(0.8, 1.2)
		st.set_color(Color(0.13 * shade, 0.17 * shade, 0.055 * shade, 0.0))
		for k in 5:
			var t := k / 5.0
			var t2 := (k + 1) / 5.0
			var p: Vector3 = at.call(t)
			var q: Vector3 = at.call(t2)
			for m in 4:
				var a := Vector3(cos(TAU * m / 4.0), 0, sin(TAU * m / 4.0))
				var b := Vector3(cos(TAU * (m + 1) / 4.0), 0, sin(TAU * (m + 1) / 4.0))
				var r1 := 0.045 * (1.0 - 0.7 * t)
				var r2 := 0.045 * (1.0 - 0.7 * t2)
				st.set_normal((a + b).normalized())
				for v: Array in [[p + a * r1, t], [q + a * r2, t2], [p + b * r1, t], [p + b * r1, t], [q + a * r2, t2], [q + b * r2, t2]]:
					st.set_uv(Vector2(0.5, v[1] * v[1]))
					st.add_vertex(v[0])
		for k in 7: # ramos de folhas
			var t := rng.randf_range(0.35, 1.0)
			var p: Vector3 = at.call(t)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), rng.randf_range(-0.2, 0.5), sin(a)).normalized()
			var l := rng.randf_range(0.9, 1.4)
			var s := rng.randf_range(0.8, 1.15)
			st.set_color(Color(s, s, s))
			_card(st, p, d * l, d.cross(Vector3.UP).normalized().rotated(d, rng.randf_range(-0.9, 0.9)) * l * 0.5,
				(d + Vector3.UP).normalized(), 0.35, Vector2(t * t, t * t))
	return st.commit()


## Vara de seção triangular entre dois pontos, sem foto: galho, cipó, estipe.
func _stick(st: SurfaceTool, from: Vector3, to: Vector3, thick: float, thin: float, tone: Color, sway := 0.0) -> void:
	var d := (to - from).normalized()
	var x := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var y := x.cross(d)
	st.set_color(tone)
	st.set_uv2(Vector2.ZERO)
	for m in 3:
		var a := x * cos(TAU * m / 3.0) + y * sin(TAU * m / 3.0)
		var b := x * cos(TAU * (m + 1) / 3.0) + y * sin(TAU * (m + 1) / 3.0)
		st.set_normal((a + b).normalized())
		st.set_uv(Vector2(0.5, sway))
		for v: Vector3 in [from + a * thick, to + a * thin, from + b * thick, from + b * thick, to + a * thin, to + b * thin]:
			st.add_vertex(v)


## Touceira de açaí: estipes finos que se curvam, cada um com a sua coroa de folhas caídas.
func _acai() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var yaw := TAU * i / 5.0 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var root := out * rng.randf_range(0.12, 0.35)
		var h := rng.randf_range(6.0, 11.0)
		var bend := rng.randf_range(0.5, 1.6)
		var at := func(t: float) -> Vector3: return root + out * bend * t * t + Vector3.UP * h * t
		for k in 4:
			_stick(st, at.call(k / 4.0), at.call((k + 1) / 4.0), lerpf(0.075, 0.05, k / 4.0), lerpf(0.075, 0.05, (k + 1) / 4.0), Color(0.185, 0.165, 0.128, 0.0), 0.05 * k)
		var top: Vector3 = at.call(1.0)
		for k in 9:
			var a := TAU * k / 9.0 + rng.randf_range(-0.2, 0.2)
			var d := Vector3(cos(a), rng.randf_range(0.2, 0.9), sin(a)).normalized()
			var l := rng.randf_range(1.5, 2.1)
			var s := rng.randf_range(0.8, 1.15)
			st.set_color(Color(s, s, s))
			_card(st, top, d * l, d.cross(Vector3.UP).normalized() * l * 0.27, (d + Vector3.UP).normalized(), 0.9, Vector2(0.3, 0.7))
	return st.commit()


## Coroa de babaçu: folhas de cinco metros, quase de pé, que só vergam na ponta.
func _babacu_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 15:
		var high := i % 3
		_frond(st, TAU * i / 15.0 + rng.randf_range(-0.15, 0.15), rng.randf_range(2.6, 3.4) * (0.75 + 0.25 * high), 1.55,
			[6.6, 5.6, 4.2][high] * rng.randf_range(0.9, 1.1), [2.4, 2.8, 3.0][high], 5, rng.randf_range(0.85, 1.15))
	return st.commit()


## Raiz em tábua da sumaúma: lâminas que saem do tronco e descem até o chão. Medidas em metros.
const FINS := 5
func _buttress() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 7
	for side: float in [-1.0, 1.0]:
		var n := Vector3(0, 0.12, side).normalized()
		for i in N:
			var rows := []
			for t: float in [float(i) / N, float(i + 1) / N]:
				var x := lerpf(0.7, 4.6, t)
				rows.append([x, 5.4 * pow(1.0 - t, 1.75) + 0.12, 0.16 * (1.0 - 0.65 * t)]) # distância, altura e meia espessura
			st.set_normal(n)
			var turn := [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]
			if side < 0.0: # a outra face da lâmina também olha para fora
				turn.reverse()
			for v: Array in turn:
				var r: Array = rows[v[0]]
				var s := 0.62 + 0.35 * float(v[1])
				st.set_color(Color(s, s, s))
				st.set_uv(Vector2(r[0] * 0.5, r[1] * 0.5 * v[1]))
				st.add_vertex(Vector3(r[0], -0.5 if v[1] == 0 else r[1], side * r[2] * (1.35 if v[1] == 0 else 0.55)))
	for i in N: # o fio de cima
		var a := Vector2(lerpf(0.7, 4.6, float(i) / N), 5.4 * pow(1.0 - float(i) / N, 1.75) + 0.12)
		var b := Vector2(lerpf(0.7, 4.6, float(i + 1) / N), 5.4 * pow(1.0 - float(i + 1) / N, 1.75) + 0.12)
		var wa := 0.16 * (1.0 - 0.65 * i / N) * 0.55
		var wb := 0.16 * (1.0 - 0.65 * (i + 1) / N) * 0.55
		st.set_normal(Vector3(0.5, 0.86, 0))
		st.set_color(Color(1, 1, 1))
		for v: Vector3 in [Vector3(a.x, a.y, -wa), Vector3(a.x, a.y, wa), Vector3(b.x, b.y, -wb), Vector3(b.x, b.y, -wb), Vector3(a.x, a.y, wa), Vector3(b.x, b.y, wb)]:
			st.set_uv(Vector2(v.x * 0.5, v.y * 0.5))
			st.add_vertex(v)
	return st.commit()


## As lâminas em volta de cada sumaúma, que também barram bala e gente: servem de abrigo.
func _buttresses(giants: Array) -> void:
	var list: Array[Transform3D] = []
	var dice := RandomNumberGenerator.new()
	dice.seed = 16 + _seed()
	for g: Array in giants:
		var turn := dice.randf() * TAU
		for k in FINS:
			var yaw := turn + TAU * k / FINS + dice.randf_range(-0.22, 0.22)
			var s := dice.randf_range(0.85, 1.1) * float(g[1])
			var b := Basis(Vector3.UP, yaw)
			var foot: Vector3 = g[0]
			foot.y = minf(foot.y, Relief.on(foot + b.x * 4.0 * s).y) + 0.05
			list.append(Transform3D(b * Basis.from_scale(Vector3(s, s, s)), foot))
			for part: Array in [[1.8, 1.5, 2.5], [3.3, 1.5, 0.9]]: # duas caixas seguem o perfil da lâmina: distância, comprimento, altura
				var box := BoxShape3D.new()
				box.size = Vector3(part[1], part[2], 0.36) * s
				_collider(box, foot + b.x * float(part[0]) * s + Vector3.UP * float(part[2]) * 0.5 * s, yaw)
	if list:
		_scatter(_buttress(), breaks.species.sumauma.bark, list, 90.0, true)


## Tronco unitário (altura 1, raio 1) com gomos na raiz.
func _trunk(prof: Array, sides: int, flute: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in prof.size():
		var force: float = flute[1] * maxf(0.0, 1.0 - prof[r][0] / 0.14)
		for i in sides + 1:
			var a := TAU * i / sides
			var rad: float = prof[r][1] * (1.0 + force * sin(a * flute[0]) + 0.05 * sin(a * 3.0))
			var s := 0.8 + 0.3 * absf(sin(a * 2.5))
			st.set_color(Color(s, s, s))
			st.set_uv(Vector2(float(i) / sides * 2.0, prof[r][0] * 6.0))
			st.set_normal(Vector3(cos(a), 0.1, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a) * rad, prof[r][0], sin(a) * rad))
	for r in prof.size() - 1:
		for i in sides:
			var a := r * (sides + 1) + i
			var b := a + sides + 1
			for idx: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(idx)
	return st.commit()


## Desenha muitas cópias divididas em blocos, para descartar o que está fora da tela.
## Devolve onde ficou cada uma, [MultiMesh, índice], para poder tirá-la depois.
## Com `lite`, os blocos distantes trocam para essa malha mais simples.
func _scatter(mesh: Mesh, material: Material, xforms: Array[Transform3D], far: float, shadows: bool, lite: Mesh = null, tag := "") -> Array:
	var chunks := {}
	var refs := []
	refs.resize(xforms.size())
	if Relief.flood > 0.0: # na cheia, o que é mais baixo que a água some, sem mudar a contagem
		var tall := mesh.get_aabb().end.y
		for n in xforms.size():
			var x := xforms[n]
			if x.origin.y + tall * x.basis.y.length() < Relief.WATER + 0.25:
				xforms[n] = Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), x.origin)
	for n in xforms.size():
		var x := xforms[n]
		var key := Vector2i(floori(x.origin.x / 30.0), floori(x.origin.z / 30.0))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(n)
	for key: Vector2i in chunks:
		var list: Array = chunks[key]
		var origin := Vector3(key.x * 30.0 + 15.0, 0, key.y * 30.0 + 15.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			var t := xforms[list[i]]
			t.origin -= origin
			mm.set_instance_transform(i, t)
			refs[list[i]] = [mm, i]
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = material
		n.position = origin
		n.visibility_range_end = far * Options.reach()
		n.set_meta("longe", far)
		n.add_to_group("mato")
		if lite:
			mm.mesh = lite # a cheia entra quando alguém chega perto
			_lods.append([mm, mesh, lite, origin])
			if not _lod_at.has(key):
				_lod_at[key] = []
			_lod_at[key].append(_lods[-1])
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tag:
			n.set_meta("mato", tag) # para tests/mata.tscn medir cada um
		add_child(n)
	return refs


func _yaw_xf(pos: Vector3, scale3: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(scale3), pos)


## O pé da árvore barra quem anda até onde a raiz é alta (Raizes), e a malha de navegação dá a volta nele.
func _foot_of(kind: String, t: Dictionary, h: float, trunk: Transform3D) -> void:
	Raizes.learn(kind, breaks.species[kind].casca, (t.h[0] + t.h[1]) * 0.5, float(t.r) * 0.9, float(t.profile[0][1]) * 1.25)
	var f := Raizes.field(kind, Raizes.size_of(h, t.h[0], t.h[1]))
	_root_body(f, Transform3D(trunk.basis.orthonormalized(), trunk.origin), false, h * float(t.r))


var _walls := [] ## pés de árvore à espera do muro: [mapa, transformação, segue a rampa]

func _root_body(f: Dictionary, xf: Transform3D, flat: bool, r: float) -> void:
	Raizes.put(f, xf, flat, r)
	if Raizes.on and Array(f.stop).max() > r + 0.1:
		_walls.append([f, xf, flat])


## Os muros das raízes altas, para quem anda e para a malha de navegação dar a volta.
func _raise_walls() -> void:
	var faces := Raizes.walls(_walls)
	for i in _walls.size():
		if (faces[i] as PackedVector3Array).is_empty():
			continue
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces[i])
		var xf: Transform3D = _walls[i][1]
		_collider(shape, xf.origin, 0.0, Game.L_ROOT, true).basis = xf.basis
		_collider(shape, xf.origin, 0.0, Game.L_NAV).basis = xf.basis
	_walls = []


var _troncos := [] ## árvores que não são vara nem touceira: [pé, raio, altura, espécie]
var _debrucadas: Array = [] ## as da margem: [lugar, giro]
var _alturas := {} ## lugar de cada uma delas -> altura da ponta do tronco
var _paus: Array[Transform3D] = []
var _emendas := [] ## onde cada mata-pau acaba no tronco: [lugar, raio]; a trepadeira esconde


## Material de mata para um modelo de madeira: com a luz, a névoa e o limo da casca das árvores. O comum fica quase preto na sombra.
func lenho(m: MeshInstance3D) -> ShaderMaterial:
	var plain := m.get_active_material(0) as BaseMaterial3D
	if _liso == null:
		var img := Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color(0.5, 0.5, 0.72))
		_liso = ImageTexture.create_from_image(img)
	var out := ShaderMaterial.new()
	out.shader = shade("bark")
	out.set_shader_parameter("skin", plain.albedo_texture)
	out.set_shader_parameter("bump", _liso)
	out.set_shader_parameter("noise_tex", noise_tex)
	out.set_shader_parameter("moss", 0.35)
	return out


var _liso: Texture2D


## Mata-pau: a figueira que abraçou a árvore e desceu raízes até o chão. Barra gente (Raizes) e bala.
func _mata_pau(pos: Vector3, r: float, dice: RandomNumberGenerator) -> void:
	var k := clampf(r / 0.66, 0.40, 0.85)
	_paus.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(k, k * 1.15, k)), pos + Vector3.DOWN * 0.08))
	var shape := CylinderShape3D.new()
	shape.radius = 1.05 * k
	shape.height = 2.6 * k
	_collider(shape, pos + Vector3.UP * 1.2 * k)
	_emendas.append([pos + Vector3.UP * 4.9 * k, r])


func _poe_mata_paus() -> void:
	if _paus.is_empty():
		return
	var scene: Node = (load("res://models/matapau.glb") as PackedScene).instantiate()
	var m: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	Raizes.learn("matapau", m.mesh, 1.0, 0.6, 2.9)
	for xf in _paus:
		var k := Raizes.size_of(xf.basis.x.length(), 0.4, 0.95)
		_root_body(Raizes.field("matapau", k), xf.orthonormalized(), false, 0.5 * k)
	_scatter(m.mesh, lenho(m), _paus, 60.0, false, null, "mata-pau")
	scene.free()
	_paus = []


## Filodendro que sobe abraçado ao tronco, e bromélias no alto.
func _sobe_no_tronco() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 23 + _seed()
	var climb: Array[Transform3D] = []
	var perch: Array[Transform3D] = []
	for t: Array in _troncos:
		var pos: Vector3 = t[0]
		var r: float = t[1]
		if dice.randf() < 0.34:
			climb.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(r * 1.02, minf(float(t[2]) * 0.5, dice.randf_range(2.6, 6.5)), r * 1.02)), pos + Vector3.UP * dice.randf_range(0.0, 0.5)))
		for n in 2:
			if dice.randf() < 0.28:
				var b := Basis(Vector3.UP, dice.randf() * TAU)
				var k := dice.randf_range(0.7, 1.3)
				perch.append(Transform3D(b * Basis.from_scale(Vector3(k, k, k)), pos + b.x * r * 0.86 + Vector3.UP * dice.randf_range(2.6, minf(9.0, float(t[2]) * 0.55))))
	for e: Array in _emendas:
		for n in 2:
			climb.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(float(e[1]) * 1.25, 2.4, float(e[1]) * 1.25)), (e[0] as Vector3) + Vector3.UP * n * 0.5))
	_scatter(Folhagem.faz(42, "trepada", [7]), verde(0.02), climb, 34.0, false, Folhagem.faz(42, "trepada", [5]), "trepadeira")
	_scatter(Folhagem.faz(43, "epifitas"), verde(0.02), perch, 28.0, false, null, "trepadeira")


## Raízes que correm pelo chão em volta dos troncos grossos e seguem a rampa.
func _roots(rooted: Dictionary) -> void:
	if Relief.grid.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in 7: # medidas em raios de tronco
		var a := TAU * (r + dice.randf_range(-0.3, 0.3)) / 7.0
		var far := dice.randf_range(5.0, 8.5)
		var thick := dice.randf_range(0.34, 0.58)
		var wave := dice.randf() * TAU
		var first := r * 7 * 5
		for i in 7:
			var t := i / 6.0
			var turn := a + 0.32 * sin(t * 4.0 + wave) * t
			var out := Vector3(cos(turn), 0, sin(turn))
			var w := thick * (1.0 - 0.82 * t)
			var c := out * lerpf(1.5, far, t) + Vector3.UP * (w * 0.35 * absf(cos(t * 5.0 + wave)) - 0.24 * t * t * t)
			var side := Vector3(-out.z, 0, out.x)
			for k in 5:
				var u := PI * k / 4.0
				var n := side * cos(u) + Vector3.UP * sin(u)
				st.set_normal(n)
				st.set_color(Color(0.85, 0.85, 0.85))
				st.set_uv(Vector2(k * 0.25, t * far * 0.25))
				st.add_vertex(c + side * cos(u) * w + Vector3.UP * (sin(u) * w * 0.95 - w * 0.25))
		for i in 6:
			for k in 4:
				var v := first + i * 5 + k
				for idx: int in [v, v + 1, v + 5, v + 1, v + 6, v + 5]:
					st.add_index(idx)
	var mesh := st.commit()
	for kind: String in rooted:
		var list: Array[Transform3D] = []
		var t0: Dictionary = TREES[kind]
		Raizes.learn(kind + " chao", mesh, (t0.h[0] + t0.h[1]) * 0.5 * float(t0.r), 0.0, 6.0)
		for t: Array in rooted[kind]:
			var s: float = t[1]
			list.append(Transform3D(Relief.lean(t[0], 1.0) * Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(s, s, s)), t[0] + Vector3.UP * 0.04))
			var f := Raizes.field(kind + " chao", Raizes.size_of(s, float(t0.h[0]) * float(t0.r), float(t0.h[1]) * float(t0.r)))
			_root_body(f, Transform3D(list[-1].basis.orthonormalized(), list[-1].origin), true, s)
		_scatter(mesh, breaks.species[kind].bark, list, 38.0, false)


## Malhas e materiais de uma árvore convertida por models/fontes/arvores/ (altura 1, pé na origem).
func tree_parts(id: String, tone := Color.WHITE, tint := Color(0.13, 0.22, 0.06), sway := 0.012) -> Dictionary:
	var out := {}
	var scene: Node = (load("res://models/arvore_%s.glb" % id) as PackedScene).instantiate()
	for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		out[String(n.name)] = n.mesh
	scene.free()
	out.leaf = _photo_leaf("ramo_a", tone, tint, sway)
	out.leaf.set_shader_parameter("skin", load("res://art/arvores/%s_copa.png" % id))
	out.leaf.set_shader_parameter("edge", 1.0)
	var bark := ShaderMaterial.new()
	bark.shader = Terrain.shade("bark")
	bark.set_shader_parameter("skin", load("res://art/arvores/%s_casca.png" % id))
	bark.set_shader_parameter("bump", load("res://art/arvores/%s_casca_n.png" % id))
	bark.set_shader_parameter("noise_tex", noise_tex)
	bark.set_shader_parameter("moss", 0.45)
	var tan: Color = TREES[id].get("bark", Color.WHITE)
	bark.set_shader_parameter("tone", Vector3(tan.r, tan.g, tan.b))
	out.bark = bark
	return out


## O que forest.gd e breakables.gd precisam saber de cada espécie que existe no mapa.
## `trunk0` e `crown0` são a árvore no tamanho de referência, o das imagens de longe.
func tree_species(all := false) -> Dictionary:
	var out := {}
	for kind: String in TREES:
		var t: Dictionary = TREES[kind]
		if t.share == 0.0 and not all and kind not in _also():
			continue
		var s := {"profile": t.get("profile", []), "sides": t.get("sides", 10), "flute": t.get("flute", [3, 0.05]), "trunk0": Transform3D.IDENTITY, "crown0": Transform3D.IDENTITY}
		if t.has("model"):
			s.merge(tree_parts(kind, t.tone, t.leaf))
			s.crown = s.folhas
			s.crown_leve = s.folhas_leve
			s.cut = Terrain.shade("bark_cut")
		else:
			match kind:
				"palmeira": s.crown = _palm_crown()
				"embauba": s.crown = _umbrella_crown()
				"bambu": s.crown = _bamboo()
				"linheira":
					s.crown = Folhagem.faz(31, "copa_fina", [15])
					s.crown_leve = Folhagem.faz(31, "copa_fina", [9])
				"sumauma":
					s.crown = Folhagem.faz(32, "copa_alta", [9, 22, 8.0, ["ramo_d", "ramo_c", "ramo_d"]])
					s.crown_leve = Folhagem.faz(32, "copa_alta", [9, 22, 8.0, ["ramo_d", "ramo_c", "ramo_d"], true])
				"angelim":
					s.crown = Folhagem.faz(33, "copa_alta", [7, 17, 4.6, ["ramo_d", "ramo_d", "ramo_c"]])
					s.crown_leve = Folhagem.faz(33, "copa_alta", [7, 17, 4.6, ["ramo_d", "ramo_d", "ramo_c"], true])
				"macaranduba":
					s.crown = Folhagem.faz(34, "copa_alta", [6, 17, 4.1, ["ramo_c", "ramo_a"]])
					s.crown_leve = Folhagem.faz(34, "copa_alta", [6, 17, 4.1, ["ramo_c", "ramo_a"], true])
				"inga":
					s.crown = Folhagem.faz(35, "copa_de_beira", [84])
					s.crown_leve = Folhagem.faz(35, "copa_de_beira", [84, true])
				"paxiuba": s.crown = Folhagem.faz(36, "paxiuba")
				"acai": s.crown = _acai()
				"babacu": s.crown = _babacu_crown()
			if not s.has("crown_leve"):
				s.crown_leve = s.crown
			if t.has("viva"):
				s.leaf = Folhagem.material(t.tone, t.sway)
				s.leaf.set_shader_parameter("tint", t.leaf)
				s.leaf.set_shader_parameter("edge", 1.0)
			else:
				s.leaf = _photo_leaf(t.photo, t.tone, t.leaf, t.sway)
			var size: float = (t.crown[0] + t.crown[1]) * 0.5
			s.crown0 = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
			if not t.has("clump"):
				var r: float = (t.r[0] + t.r[1]) * 0.5
				var h: float = (t.h[0] + t.h[1]) * 0.5
				s.casca = _trunk(t.profile, t.sides, t.flute)
				s.casca_leve = s.casca
				s.trunk0 = Transform3D(Basis.from_scale(Vector3(r, h, r)), Vector3.ZERO)
				s.crown0.origin.y = h - 0.3
				s.bark = ShaderMaterial.new()
				s.bark.shader = Terrain.shade("bark")
				s.bark.set_shader_parameter("skin", load("res://art/mata/%s.png" % t.skin))
				s.bark.set_shader_parameter("bump", load("res://art/mata/%s_n.png" % t.skin))
				s.bark.set_shader_parameter("noise_tex", noise_tex)
				s.bark.set_shader_parameter("tone", Vector3(t.bark.r, t.bark.g, t.bark.b))
				s.bark.set_shader_parameter("moss", float(t.get("moss", 0.25 if t.skin == "casca_palmeira" else 0.6)))
		out[kind] = s
	return out


## Espécies de que este mundo precisa mesmo que a parte delas no tema seja zero.
func _also() -> Array:
	return Themes.now.camp_trees + mata.poles.keys() + (["sumauma"] if mata.giants > 0 else []) + (["inga"] if mission else [])


## Árvores em volta e na beira do acampamento: vistas de fora, as copas o escondem.
func _camp_trees() -> Array[Vector2]:
	var dice := RandomNumberGenerator.new()
	dice.seed = 12 + _seed()
	var out: Array[Vector2] = []
	for i in 400:
		var a := dice.randf() * TAU
		var p := Vector2(CAMP.x, CAMP.z) + Vector2(cos(a), sin(a)) * dice.randf_range(17.5, 29.0)
		var free := path_dist(p) > 2.4 and out.all(func(q: Vector2) -> bool: return q.distance_to(p) > 5.2)
		for c in Game.covers:
			free = free and Vector2(c.x, c.z).distance_to(p) > c.y + 1.7
		for v: Array in PARKED:
			free = free and Vector2(v[1].x, v[1].z).distance_to(p) > 3.0
		for c: Vector3 in CARGOES:
			free = free and Vector2(c.x, c.z).distance_to(p) > 3.4
		free = free and tread_dist(p) > 2.8
		if free:
			out.append(p)
	return out


## Em que beira do mapa fica algo da moldura: 0 leste, 1 oeste, 2 sul, 3 norte. No mapa comprido,
## as beiras maiores recebem mais.
func _edge(i := -1) -> int:
	if not plot.has("area"):
		return (rng.randi() if i < 0 else i) % 4
	var long := SOUTH - NORTH
	return rng.randi() % 2 if rng.randf() < long / (long + HALF_X * 2.0) else 2 + rng.randi() % 2


func _trees() -> void:
	breaks.species = tree_species()
	forest = Forest.new()
	forest.species = breaks.species
	breaks.forest = forest
	add_child(forest)
	var dice := RandomNumberGenerator.new() # sorteio próprio das espécies
	dice.seed = 8 + _seed()
	var placed: Array[Vector2] = []
	placed.assign(_camp_trees())
	var ring := placed.size()
	var tries := 0
	var more := wide()
	while placed.size() < int(450.0 * more * float(mata.trees)) and tries < int(9000.0 * more):
		tries += 1
		var p := Vector2(rng.randf_range(-HALF_X, HALF_X), rng.randf_range(NORTH, SOUTH))
		if not _is_clear(p.x, p.y, 2.3):
			continue
		var ok := true
		for q in placed:
			if q.distance_squared_to(p) < 17.0:
				ok = false
				break
		if ok:
			placed.append(p)
	var inside := placed.size()
	# moldura densa fora da área jogável
	for i in int(420.0 * around()):
		var a := _edge()
		var p := Vector2(rng.randf_range(-HALF_X - 18.0, HALF_X + 18.0), rng.randf_range(NORTH - 18.0, SOUTH + 18.0))
		if a < 2:
			p.x = (HALF_X + rng.randf_range(0, 18)) * (1 if a == 0 else -1)
		else:
			p.y = SOUTH + rng.randf_range(0, 18) if a == 2 else NORTH - rng.randf_range(0, 18)
		if (p.y < 3.0 or p.y > 17.0) and Rio.inside(p) < -1.5:
			placed.append(p)
	var mix := {} # a parte de cada espécie: a do tema, vezes a da mata, vezes a da fase
	var total := 0.0
	for k: String in breaks.species:
		mix[k] = float(TREES[k].share) * float(mata.mix.get(k, 1.0)) * float(mission.get("mix", {}).get(k, 1.0))
		total += mix[k]
	var giants := _spots(int(float(mata.giants) * more), 6.4, 5.6, placed, 11, 5.0)
	var poles := [] # [lugar, espécie]
	for k: String in mata.poles:
		for p: Vector2 in _spots(int(float(mata.poles[k]) * more), 0.75 if TREES[k].has("pole") else 1.5, 1.7, placed, hash(k)):
			poles.append([p, k])
	_debrucadas = []
	_alturas = {}
	if mission: # as da margem, com a copa virada para a água
		beira = Beira.new(self as Node as World)
		_debrucadas = beira.arvores(placed.duplicate())
	var plain := placed.size()
	for p: Vector2 in giants:
		placed.append(p)
	for a: Array in poles:
		placed.append(a[0])
	var shore := placed.size()
	for a: Array in _debrucadas:
		placed.append(a[0])
	var big := [] # sumaúmas: [lugar, raio]
	Raizes.clear()
	var rooted := {} # espécie -> [lugar, raio] das que têm raiz à mostra
	for i in placed.size():
		var p := placed[i]
		var pick := dice.randf() * total
		var kind := ""
		for k: String in breaks.species:
			kind = k
			pick -= mix[k]
			if pick < 0.0:
				break
		if TREES[kind].get("thick", false) and i < inside and path_dist(p) < 4.0: # tronco largo demais para a beira do rastro
			kind = Themes.now.trail_tree
		if i < ring: # copas largas, que se fecham por cima das barracas
			kind = Themes.now.camp_trees[i % Themes.now.camp_trees.size()]
		if i >= plain:
			kind = "sumauma" if i < plain + giants.size() else (poles[i - plain - giants.size()][1] if i < shore else "inga")
		var t: Dictionary = TREES[kind]
		var h: float = dice.randf_range(t.h[0], t.h[1])
		var spin := Basis(Vector3.UP, dice.randf() * TAU)
		var pos := Relief.on(Vector3(p.x, 0, p.y), -0.05)
		var r := 0.55 # o que barra quem passa
		var trunk: Transform3D
		var crown: Transform3D
		if t.has("model"):
			r = h * float(t.r)
			trunk = Transform3D(spin * Basis.from_scale(Vector3(h, h, h)), pos + Vector3.DOWN * h * 0.008)
			crown = trunk
			if t.get("roots", false) and (i < inside or i >= plain):
				if not rooted.has(kind):
					rooted[kind] = []
				rooted[kind].append([pos, r])
		else:
			var wide: float = dice.randf_range(t.r[0], t.r[1])
			var s: float = dice.randf_range(t.crown[0], t.crown[1])
			if i >= shore:
				spin = Basis(Vector3.UP, _debrucadas[i - shore][1])
				_alturas[p] = pos.y + h
			var top := pos + Vector3.UP * (h - 0.3)
			if t.has("pole"): # vara fina nunca sobe bem no prumo
				spin = Basis(Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU), dice.randf_range(0.0, 0.055)) * spin
				top = pos + spin.y * (h - 0.3)
			trunk = Transform3D(spin * Basis.from_scale(Vector3(wide, h, wide)), pos)
			crown = Transform3D(spin * Basis.from_scale(Vector3(s, s, s)), top if not t.has("clump") else pos)
			if kind == "sumauma":
				big.append([pos, wide])
			if not t.has("clump"):
				r = wide * (1.22 if kind == "sumauma" else 1.05)
		var id := forest.plant(kind, trunk, crown)
		if i < inside or i >= plain:
			var shape := CylinderShape3D.new()
			shape.radius = r
			shape.height = 6.0
			var spot := Vector3(p.x, r, p.y)
			# a malha aguenta 65 mil vértices: no mapa comprido, tronco fino longe da estrada fica fora dela
			var lost: bool = i >= plain and p.y > SWELL_FROM and path_dist(p) > 7.0
			breaks.add_tree(kind, _collider(shape, pos + Vector3.UP * 3.05, 0.0, Game.L_WORLD, lost), trunk, crown, id, r, spot)
			if t.has("model") and not lost and float(t.profile[0][1]) * h > r + 0.35: # pé bem mais largo que o tronco
				_foot_of(kind, t, h, trunk)
			if not t.has("pole"): # fino demais para servir de abrigo
				Game.covers.append(spot)
			if not t.has("pole") and not t.has("clump") and i < shore:
				_troncos.append([pos, r if not t.has("model") else h * float(t.r), h, kind])
				if mission and kind == "angelim" and i >= ring and path_dist(p) > 5.0 and dice.randf() < 0.20:
					_mata_pau(pos, r, dice)
	_poe_mata_paus()
	_roots(rooted)
	_raise_walls()
	for g: Array in big:
		_feet.append(Vector2(g[0].x, g[0].z))
	_buttresses(big)
	breaks.warm_up()


## Lugares livres na área jogável, a `gap` metros do rastro e a `apart` de tudo que já foi plantado.
## `wide`: folga a mais em volta das clareiras, para o que se espalha pelo chão.
func _spots(count: int, gap: float, apart: float, taken: Array[Vector2], salt: int, wide := 0.0) -> Array[Vector2]:
	var dice := RandomNumberGenerator.new()
	dice.seed = 40 + _seed() + salt
	var cells := {} # blocos de 6 m, para só conferir os vizinhos
	var key := func(p: Vector2) -> Vector2i: return Vector2i(floori(p.x / 6.0), floori(p.y / 6.0))
	for p in taken:
		var c: Vector2i = key.call(p)
		if not cells.has(c):
			cells[c] = []
		cells[c].append(p)
	var out: Array[Vector2] = []
	for i in count * 8:
		if out.size() >= count:
			break
		var p := Vector2(dice.randf_range(-HALF_X, HALF_X), dice.randf_range(NORTH, SOUTH))
		if not _is_clear(p.x, p.y, gap, wide) or road_at(p).z < 3.7: # beira de estrada livre para o jipe
			continue
		var c: Vector2i = key.call(p)
		var free := true
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				for q: Vector2 in cells.get(c + Vector2i(dx, dz), []):
					if q.distance_squared_to(p) < apart * apart:
						free = false
						break
		if free:
			out.append(p)
			if not cells.has(c):
				cells[c] = []
			cells[c].append(p)
	return out


## Deita o último bloco posto sobre a rampa em que ele está; `length` é o quanto ele se estende.
func _slant(length: float) -> void:
	var rec: Dictionary = breaks.recs[-1]
	var at: Vector3 = rec.pos
	var turn := Relief.lean(at, length * 0.5)
	var body: Node3D = rec.body
	var half := body.position.y - at.y
	# meio-termo entre o centro e as pontas, para não flutuar nem sumir na terra
	var along := _last_prop.basis.x.normalized() * length * 0.45
	at.y = lerpf(at.y, (Relief.at(at.x + along.x, at.z + along.z) + Relief.at(at.x - along.x, at.z - along.z)) * 0.5, 0.5) - 0.04
	rec.pos = at
	_last_prop.transform = Transform3D(turn * _last_prop.basis, at)
	body.transform = Transform3D(turn * body.basis, at + turn * Vector3.UP * half)


## Pedras, troncos caídos e samambaias grandes à beira das trilhas.
## Sorteio próprio, para não mudar o lugar das árvores.
func _landmarks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11 + _seed()
	var taken: Array[Vector3] = Game.covers.duplicate()
	# modelo, quantos, distância mínima e máxima da trilha, raio ocupado
	var more := wide()
	for k: Array in [["pedra", 18, 3.6, 9.0, 1.6], ["tronco", 10, 4.4, 10.0, 2.3], ["tora", 9, 2.9, 6.5, 1.8]]:
		var id: String = k[0]
		var left := int(k[1] * more)
		for t in int(4000.0 * more):
			if left == 0:
				break
			var p := Vector3(dice.randf_range(8.0 - HALF_X, HALF_X - 8.0), 0, dice.randf_range(NORTH + 8.0, SOUTH - 10.0))
			var gap := path_dist(Vector2(p.x, p.z))
			if gap > k[3] or not _is_clear(p.x, p.z, k[2], 1.0):
				continue
			var free := true
			for c in taken:
				if Vector2(c.x - p.x, c.z - p.z).length() < c.y + k[4] + 0.6:
					free = false
					break
			if not free:
				continue
			left -= 1
			taken.append(Vector3(p.x, k[4], p.z))
			var yaw := dice.randf() * TAU
			var size := dice.randf_range(0.9, 1.35)
			p = Relief.on(p)
			match id:
				"pedra":
					_block(id, Vector3(1.8, 0.95, 1.65) * size, p, yaw)
					_slant(1.8 * size)
					_last_prop.scale = Vector3.ONE * size
				"tronco": # esticado: o modelo é um pedaço curto
					_block(id, Vector3(4.0, 0.9, 1.0), p, yaw)
					_slant(3.4)
					_last_prop.scale = Vector3(2.15, 1.0, 0.95)
				"tora": # fina: salta-se sem pôr a mão
					_block("tronco", Vector3(3.4, 0.42, 0.46), p, yaw, false)
					_slant(3.0)
					breaks.recs[-1].hp = 240.0
					# baixa demais para a malha de navegação, que na ladeira passava por cima dela: quem só anda (o refém) parava ali
					var bar := BoxShape3D.new()
					bar.size = Vector3(3.4, 1.8, 0.46)
					_collider(bar, p + Vector3.UP * 0.9, yaw, Game.L_NAV)
					_last_prop.scale = Vector3(1.83, 0.47, 0.44)
	# árvores inteiras no chão, com a raiz arrancada
	var fallen := int(4.0 * more)
	for t in 900:
		if fallen == 0 or beira == null:
			break
		var p := Vector2(dice.randf_range(14.0 - HALF_X, HALF_X - 14.0), dice.randf_range(NORTH + 14.0, SOUTH - 16.0))
		var d := Vector2.from_angle(dice.randf() * TAU) * 9.4
		var free := true
		for k in 5:
			var q := p + d * (k / 4.0)
			free = free and path_dist(q) > 4.6 and _is_clear(q.x, q.y, 4.6, 3.0) and taken.all(func(c: Vector3) -> bool: return Vector2(c.x - q.x, c.z - q.y).length() > c.y + 1.3)
		if not free or absf(Relief.at(p.x, p.y) - Relief.at(p.x + d.x, p.y + d.y)) > 2.2:
			continue
		fallen -= 1
		taken.append(Vector3(p.x + d.x * 0.5, 4.5, p.y + d.y * 0.5))
		beira.tomba(p, p + d, 0.42, Relief.at(p.x + d.x, p.y + d.y) + 0.42)


## Rochedos nas encostas dos morros do mapa comprido: pedras de dois a cinco metros, sozinhas ou
## em grupo, meio enterradas. Sorteio próprio.
func _boulders() -> void:
	if not plot.has("swell"):
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 15 + _seed()
	var left := int(9.0 * wide())
	for t in 5000:
		if left == 0:
			break
		var p := Vector3(dice.randf_range(8.0 - HALF_X, HALF_X - 8.0), 0, dice.randf_range(SWELL_FROM, SOUTH - 10.0))
		if Relief.normal(p.x, p.z, 1.5).y > 0.945 or not _is_clear(p.x, p.z, 4.6, 2.0):
			continue
		left -= 1
		for n in dice.randi_range(1, 3):
			var q := p + Vector3(dice.randf_range(-3.4, 3.4), 0, dice.randf_range(-3.4, 3.4)) * float(mini(n, 1))
			var size := dice.randf_range(1.5, 2.9)
			var free := _is_clear(q.x, q.z, 4.4)
			for c in Game.covers:
				if Vector2(c.x - q.x, c.z - q.z).length() < c.y + size * 0.9 + 0.4:
					free = false
					break
			if not free:
				continue
			_block("pedra", Vector3(1.8, 0.95, 1.65) * size, Relief.on(q, -0.22 * size), dice.randf() * TAU)
			_slant(1.8 * size)
			if Rio.on(): # a encosta do rio é íngreme: mais enterrada, para não se debruçar numa ponta só
				for n3: Node3D in [_last_prop, breaks.recs[-1].body]:
					n3.position.y -= 0.24 * size
				breaks.recs[-1].pos.y -= 0.24 * size
			_last_prop.scale = Vector3.ONE * size
			for m: MeshInstance3D in _last_prop.find_children("*", "MeshInstance3D", true, false):
				if _boulder_skin == null: # mais escura e esverdeada que a pedra solta: está ali há muito tempo
					var plain := m.get_active_material(0).duplicate() as BaseMaterial3D
					plain.albedo_color = Color(0.50, 0.53, 0.44)
					_boulder_skin = plain
					if Rio.on(): # do meio do rio se vê longe: sem a luz e a névoa da mata, pareceria solto no ar
						_boulder_skin = _limosa(plain.albedo_texture)
				m.material_override = _boulder_skin


## Pedra da mata: escura, molhada no pé, com limo por cima.
func _limosa(skin: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shade("rochedo")
	m.set_shader_parameter("skin", skin)
	m.set_shader_parameter("noise_tex", noise_tex)
	m.set_shader_parameter("musgo", load("res://art/mata/musgo.png"))
	m.set_shader_parameter("rocha", load("res://art/mata/pedra_musgo.png"))
	m.set_shader_parameter("tone", _vec(Color(0.66, 0.67, 0.60)))
	return m


func _undergrowth() -> void:
	# malha, malha de longe, quantas, distância do rastro, até onde aparece, tamanhos, altura e raio para as balas, nome
	var sets := [
		[Folhagem.faz(1, "samambaia", [9]), Folhagem.faz(1, "samambaia", [6, 1]), mata.fern * float(Themes.now.plants.fern), 0.55, 34.0, 0.6, 1.3, 0.65, 0.45, "samambaia"],
		[Folhagem.faz(2, "heliconia", [9, 1]), Folhagem.faz(2, "heliconia", [6, 1, 2]), mata.broad * 0.5 * float(Themes.now.plants.broad), 1.25, 48.0, 0.7, 1.2, 1.5, 0.6, "helicônia"],
		[Folhagem.faz(3, "arbusto", [10]), Folhagem.faz(3, "arbusto", [5, ["ramo_c", "ramo_a"], false]), mata.shrub * 0.62, 0.50, 40.0, 0.5, 1.25, 0.9, 0.6, "moita"],
		[Folhagem.faz(4, "arvoreta", [12]), Folhagem.faz(4, "arvoreta", [7]), mata.sapling * 0.62, 0.85, 54.0, 0.55, 1.45, 2.4, 0.5, "muda"],
		[Folhagem.faz(5, "palmeirinha", [9]), Folhagem.faz(5, "palmeirinha", [7, 2]), mata.palmlet * 0.72, 1.15, 46.0, 0.55, 1.3, 1.5, 0.9, "palmeirinha"],
		[Folhagem.faz(6, "arbusto", [11, ["ramo_d", "ramo_c", "ramo_d"]]), Folhagem.faz(6, "arbusto", [5, ["ramo_d", "ramo_c"], false]), mata.shrub * 0.42, 0.50, 40.0, 0.6, 1.5, 0.9, 0.6, "moita de ingá"],
		[Folhagem.faz(7, "arvoreta", [14, ["ramo_d", "ramo_d", "ramo_c"]]), Folhagem.faz(7, "arvoreta", [8, ["ramo_d", "ramo_c"]]), mata.sapling * 0.45, 0.85, 54.0, 0.6, 1.6, 2.4, 0.5, "muda de ingá"],
		[Folhagem.faz(8, "leques", [7]), Folhagem.faz(8, "leques", [4]), mata.palmlet * 0.34, 1.9, 46.0, 0.5, 1.1, 1.4, 0.7, "leque"],
		[Folhagem.faz(9, "mudinhas", [7, 0.85]), null, 2600.0 * float(mata.leaves), 0.35, 16.0, 0.7, 1.5, 0.3, 0.5, "mudinha"],
	]
	var skin := verde(0.08)
	for s: Array in sets:
		var list: Array[Transform3D] = []
		for i: int in int(float(s[2]) * wide()):
			var x := rng.randf_range(-HALF_X - 8.0, HALF_X + 8.0)
			var z := rng.randf_range(NORTH - 8.0, SOUTH + 8.0)
			if _is_clear(x, z, s[3], -1.0) and (i % 4 == 0 or not _feet.any(func(f: Vector2) -> bool: return f.distance_squared_to(Vector2(x, z)) < 22.0)):
				var k := rng.randf_range(s[5], s[6])
				list.append(_yaw_xf(Relief.on(Vector3(x, 0, z), -0.03), Vector3(k, k, k)))
		var refs := _scatter(s[0], skin, list, s[4], false, s[1], s[9])
		if s[1] == null: # rente ao chão, ninguém ceifa
			continue
		for i in list.size():
			var k := list[i].basis.y.length()
			breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, k * float(s[7]), k * float(s[8]))
	if ROADS:
		_verge(sets)
	_palm_litter()
	_vines()
	_sobe_no_tronco()


## Há água de poça ali, ou a menos de `perto` metros?
func _na_agua(p: Vector2, perto: float) -> bool:
	for o: Vector2 in [Vector2.ZERO, Vector2(perto, 0), Vector2(-perto, 0), Vector2(0, perto), Vector2(0, -perto)]:
		if Road.water(p.x + o.x, p.y + o.y) > 0.012:
			return true
	return false


## O mato que toma a trilha dos veículos: fecha as beiras, cresce no lombo entre as rodas e, aqui e ali,
## uma muda alta no meio do caminho. Tudo deita quando um carro passa (Breakables.run_over).
func _verge(sets: Array) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 19 + _seed()
	var lists := {0: [], 2: [], 3: []} # samambaia, moita e muda, os mesmos desenhos do resto da mata
	var put := func(which: int, i: int, off: float, k: float) -> void:
		var d := (Road.line[mini(i + 1, Road.line.size() - 1)] - Road.line[maxi(i - 1, 0)]).normalized()
		var p := Road.line[i] + Vector2(-d.y, d.x) * off
		if p.distance_to(Vector2(START.x, START.z)) > START_R + 1.0 and not _na_agua(p, 0.22 + 0.45 * k): # na poça e na beira dela não nasce mato
			lists[which].append(_yaw_xf(Vector3(p.x, Ragdoll.ground(Vector3(p.x, 0, p.y)) - 0.03, p.y), Vector3(k, k, k)))
	var tall := 30
	for i in range(8, Road.line.size() - 8):
		for side: float in [-1.0, 1.0]:
			var thick := 0.5 + 0.5 * _hill.get_noise_2d(Road.line[i].x * 2.0 + side * 60.0, Road.line[i].y * 2.0) * 2.0 # ora fecha, ora abre
			if dice.randf() < 0.16 + 0.34 * thick:
				var which: int = [0, 2, 2, 3][dice.randi() % 4]
				put.call(which, i, side * dice.randf_range(1.35, 2.7), dice.randf_range(0.40, 0.90) * (0.75 if which == 3 else 1.0))
		if dice.randf() < 0.13: # no lombo do meio
			put.call([0, 2, 3][dice.randi() % 3], i, dice.randf_range(-0.22, 0.22), dice.randf_range(0.22, 0.42))
		tall -= 1
		if tall <= 0: # arvorezinha nova bem na passagem
			tall = dice.randi_range(26, 70)
			for n in dice.randi_range(1, 3):
				put.call(3, clampi(i + n * 2, 0, Road.line.size() - 1), dice.randf_range(-0.95, 0.95), dice.randf_range(0.85, 1.35))
	for w: int in lists:
		var s: Array = sets[w]
		var list: Array[Transform3D] = []
		list.assign(lists[w])
		var refs := _scatter(s[0], verde(0.08), list, s[4], false, s[1], "beira")
		for i in list.size():
			var k := list[i].basis.y.length()
			breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, k * float(s[7]), k * float(s[8]))


## Folha de palmeira seca caída no chão, deitada na rampa.
func _palm_litter() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 17 + _seed()
	var list: Array[Transform3D] = []
	for i in int(float(mata.litter) * wide()):
		var p := Vector3(dice.randf_range(-HALF_X, HALF_X), 0, dice.randf_range(NORTH, SOUTH))
		if not _is_clear(p.x, p.z, -0.4, -1.0):
			continue
		var k := dice.randf_range(0.6, 1.25)
		p = Relief.on(p, 0.03)
		var turn := Relief.lean(p, 0.8) if Relief.grid else Basis.IDENTITY
		list.append(Transform3D(turn * Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(k, k * dice.randf_range(0.5, 1.3), k)), p))
	var half := list.size() / 2 # metade é folha de palmeira, metade folha larga de toda espécie
	_scatter(Folhagem.faz(40, "palha_no_chao"), verde(0.0), list.slice(0, half), 26.0, false, null, "palha")
	_scatter(Folhagem.faz(41, "caidas", [5, 0.9]), verde(0.0), list.slice(half), 20.0, false, null, "palha")


## Cipós pendurados perto das árvores grandes.
func _vines() -> void:
	if forest == null or mata.vines == 0:
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 18 + _seed()
	var hosts: Array[Vector3] = []
	for r: Dictionary in breaks.recs:
		if r.kind == "arvore" and not TREES[r.species].has("pole") and path_dist(Vector2(r.pos.x, r.pos.z)) > 1.6:
			hosts.append(Vector3(r.cover.x, r.cover.y, r.cover.z))
	if hosts.is_empty():
		return
	var lists: Array = [[], []]
	for i in int(float(mata.vines) * wide()):
		var c := hosts[dice.randi() % hosts.size()]
		var a := dice.randf() * TAU
		var p := Relief.on(Vector3(c.x + cos(a) * (c.y + 0.5), 0, c.z + sin(a) * (c.y + 0.5)))
		var k := dice.randf_range(0.8, 1.35)
		lists[i % 2].append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(k, k, k)), p))
	for l: Array in lists:
		var xf: Array[Transform3D] = []
		xf.assign(l)
		var odd := lists.find(l) == 1
		_scatter(Folhagem.faz(50, "cipos", [5, 8.5]) if odd else Folhagem.faz(51, "cortina_alta"), verde(0.03), xf, 48.0, false, null, "cipó")


## Parede de mata além dos limites, para esconder o fim do mapa.
func _backdrop() -> void:
	var list: Array[Transform3D] = []
	for i in int(900.0 * around()):
		var side := _edge(i)
		var x := rng.randf_range(-HALF_X - 18.0, HALF_X + 18.0)
		var z := rng.randf_range(NORTH - 18.0, SOUTH + 18.0)
		if side < 2:
			x = (HALF_X + 1.0 + rng.randf() * 17.0) * (1 if side == 0 else -1)
		else:
			z = SOUTH + 1.0 + rng.randf() * 17.0 if side == 2 else NORTH - 1.0 - rng.randf() * 17.0
		if z > 2.0 and z < 18.0 or Rio.inside(Vector2(x, z)) > -1.0:
			continue
		var k := rng.randf_range(2.2, 4.2)
		list.append(_yaw_xf(Relief.on(Vector3(x, 0, z), -0.1), Vector3(k, k * 1.25, k)))
	_scatter(Folhagem.faz(62, "arbusto", [11]), verde(0.05), list, 110.0, false, Folhagem.faz(62, "arbusto", [6, ["ramo_c", "ramo_d"], false]), "fundo")


## Moitas altas onde agachar esconde a equipe de verdade.
func _hiding_spots() -> void:
	var tall := Folhagem.faz(60, "heliconia", [11, 1])
	var leafy := Folhagem.faz(61, "arbusto", [11, ["ramo_c", "ramo_c", "ramo_d"]])
	var spots: Array[Vector2] = []
	for p: Vector2 in plot.hiding:
		var at := to_map(p)
		spots.append(Vector2(at.x, at.z))
	var tries := 0
	var ring := spots.size()
	for i in 47: # cinturão em volta do acampamento, mais alto que uma pessoa
		var a := TAU * i / 47.0
		spots.append(Vector2(CAMP.x, CAMP.z) + Vector2(cos(a), sin(a)) * (THICKET_R + rng.randf_range(-1.2, 1.2)))
	var more := wide()
	while spots.size() < 135 + int(74.0 * (more - 1.0)) and tries < int(3000.0 * more):
		tries += 1
		var p := Vector2(rng.randf_range(8.0 - HALF_X, HALF_X - 8.0), rng.randf_range(NORTH + 8.0, SOUTH - 18.0))
		if _is_clear(p.x, p.y, 1.6, 1.0):
			spots.append(p)
	var list: Array[Transform3D] = []
	var owner_of := []
	var small: Array[Transform3D] = [] # folha miúda: três de cada quatro
	var small_of := []
	for n in spots.size():
		var p := spots[n]
		var belt := n >= ring and n < ring + 47
		var r := rng.randf_range(2.0, 2.9)
		Game.bushes.append(Vector3(p.x, r, p.y))
		var bush := {"spot": Vector3(p.x, r, p.y), "left": int(r * 9.0), "total": int(r * 9.0)}
		for i in int(r * 9.0):
			var fine := i % 4 != 0
			(small_of if fine else owner_of).append(bush)
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var k := rng.randf_range(0.8, 1.15) * (1.35 if belt else 1.0)
			var at := Vector2(p.x + cos(a) * d, p.y + sin(a) * d)
			var gap := minf(path_dist(at), tread_dist(at) - 0.7)
			if gap < 1.5: # passagem: mato baixo, que se atravessa vendo o outro lado
				if gap < 0.8 and fine:
					small_of.pop_back()
					continue
				k *= 0.42
			if fine: # mais alta que a moita comum
				small.append(_yaw_xf(Relief.on(Vector3(at.x, 0, at.y), -0.03), Vector3(k * 1.05, k * 1.38, k * 1.05)))
			else:
				list.append(_yaw_xf(Relief.on(Vector3(at.x, 0, at.y), -0.03), Vector3(k, k, k)))
	var refs := _scatter(tall, verde(0.1), list, 75.0, false, Folhagem.faz(60, "heliconia", [7, 1, 2]), "esconderijo")
	var fine_refs := _scatter(leafy, verde(0.08), small, 75.0, false, Folhagem.faz(61, "arbusto", [5, ["ramo_c", "ramo_c", "ramo_d"], false]), "esconderijo")
	for i in small.size():
		breaks.add_plant(fine_refs[i][0], fine_refs[i][1], small[i].origin, 1.2 * small[i].basis.y.length(), 0.5, small_of[i])
	for i in list.size():
		breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, 1.6 * list[i].basis.y.length(), 0.4, owner_of[i])
