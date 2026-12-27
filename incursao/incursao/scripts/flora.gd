class_name Flora
extends Terrain
## Segunda camada do mundo: árvores, samambaias, moitas e tudo que cresce. As espécies e a parte
## de cada uma vêm do tema (ver Terrain.TREES).

const LOD_AT := 18.0 ## distância em que a mata troca para a malha simples
var forest: Forest
var _lods := [] ## [MultiMesh, malha de perto, malha de longe, centro do bloco]
var _lod_at := {} ## bloco de 30 m -> os de `_lods` que estão nele
var _lod_i := 0
var _boulder_skin: BaseMaterial3D


## Mato que desce até a água, nas duas margens.
func _riverside() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 6 + _seed()
	var fern: Array[Transform3D] = []
	var reed: Array[Transform3D] = []
	var reach := HALF_X + 16.0
	for i in int(620.0 * reach / 86.0):
		var x := dice.randf_range(-reach, reach)
		var side := -1.0 if i % 2 else 1.0
		var off := dice.randf_range(3.9, 7.4)
		if minf(absf(x - BRIDGE_X), absf(x - ROPE_X)) < 3.2:
			continue
		var p := Relief.on(Vector3(x, 0, 10.0 + side * off), -0.03)
		if p.y < Relief.WATER + 0.05:
			continue
		var k := dice.randf_range(0.45, 0.95)
		var xf := Transform3D(Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(k, k, k)), p)
		if dice.randf() < 0.55:
			fern.append(xf)
		else:
			reed.append(xf)
	_scatter(_plant(9, 0.95, 0.36, 0.80, 0.75, 3), _low(_photo_leaf("samambaia", _hue(0.46, 0.58, 0.54), Color(0.13, 0.25, 0.07), 0.08)), fern, 60.0, false, _plant(6, 0.95, 0.46, 0.80, 0.75, 1))
	_scatter(_plant(9, 0.9, 0.10, 1.35, 0.55, 3), _leaf_mat(_hue(0.17, 0.24, 0.07), Color(0.35, 0.42, 0.12), 0.12), reed, 60.0, false, _plant(7, 0.9, 0.13, 1.35, 0.55, 1))


## Perto a malha cheia, longe a simples. A cada quadro confere os blocos em volta de quem olha, e
## mais alguns do resto do mapa, para o caso de a câmera ter saltado de lugar.
func _swap_lods() -> void:
	if Game.camera == null or _lods.is_empty():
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
		var near: bool = d < (LOD_AT + 3.0 if l[0].mesh == l[1] else LOD_AT - 3.0)
		var want: Mesh = l[1] if near else l[2]
		if l[0].mesh != want:
			l[0].mesh = want


# --- vegetação ------------------------------------------------------------------

## Cor de um mato, com a do tema por cima.
func _hue(red: float, green: float, blue: float) -> Color:
	return Color(red, green, blue) * (Themes.now.plants.tone as Color)


func _leaf_mat(tint: Color, glow: Color, sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Terrain.shade("leaf")
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("pisa", 1.0)
	return m


## O mesmo material, para mato rasteiro: afasta-se de quem passa.
func _low(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("pisa", 1.0)
	return m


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


func _plant(count: int, length: float, width: float, rise: float, droop: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var k := rng.randf_range(0.75, 1.15)
		_frond(st, TAU * i / count + rng.randf_range(-0.25, 0.25), length * k, width, rise * rng.randf_range(0.7, 1.3), droop * k, segs, rng.randf_range(0.7, 1.2))
	return st.commit()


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
		st.set_color(Color(0.20, 0.18, 0.13, 0.0))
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
		st.set_color(Color(0.21 * shade, 0.25 * shade, 0.07 * shade, 0.0))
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
func _scatter(mesh: Mesh, material: Material, xforms: Array[Transform3D], far: float, shadows: bool, lite: Mesh = null) -> Array:
	var chunks := {}
	var refs := []
	refs.resize(xforms.size())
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
		n.visibility_range_end = far
		if lite:
			mm.mesh = lite # a cheia entra quando alguém chega perto
			_lods.append([mm, mesh, lite, origin])
			if not _lod_at.has(key):
				_lod_at[key] = []
			_lod_at[key].append(_lods[-1])
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	return refs


func _yaw_xf(pos: Vector3, scale3: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(scale3), pos)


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
		for t: Array in rooted[kind]:
			var s: float = t[1]
			list.append(Transform3D(Relief.lean(t[0], 1.0) * Basis(Vector3.UP, dice.randf() * TAU) * Basis.from_scale(Vector3(s, s, s)), t[0] + Vector3.UP * 0.04))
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
	bark.set_shader_parameter("moss", 0.35)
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
			s.crown_leve = s.crown
			s.leaf = _photo_leaf(t.photo, t.tone, t.leaf, t.sway)
			var size: float = (t.crown[0] + t.crown[1]) * 0.5
			s.crown0 = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
			if kind != "bambu":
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
				s.bark.set_shader_parameter("moss", 0.25 if t.skin == "casca_palmeira" else 0.6)
		out[kind] = s
	return out


## Espécies de que este mundo precisa mesmo que o tema não use.
func _also() -> Array:
	return Themes.now.camp_trees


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
	while placed.size() < int(450.0 * more) and tries < int(9000.0 * more):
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
		if p.y < 3.0 or p.y > 17.0:
			placed.append(p)
	var mix: Dictionary = mission.get("mix", {})
	var total := 0.0
	for k: String in breaks.species:
		total += TREES[k].share * float(mix.get(k, 1.0))
	var rooted := {} # espécie -> [lugar, raio] das que têm raiz à mostra
	for i in placed.size():
		var p := placed[i]
		var pick := dice.randf() * total
		var kind := ""
		for k: String in breaks.species:
			kind = k
			pick -= TREES[k].share * float(mix.get(k, 1.0))
			if pick < 0.0:
				break
		if TREES[kind].get("thick", false) and i < inside and path_dist(p) < 4.0: # tronco largo demais para a beira do rastro
			kind = Themes.now.trail_tree
		if i < ring: # copas largas, que se fecham por cima das barracas
			kind = Themes.now.camp_trees[i % Themes.now.camp_trees.size()]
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
			if t.get("roots", false) and i < inside:
				if not rooted.has(kind):
					rooted[kind] = []
				rooted[kind].append([pos, r])
		else:
			var wide: float = dice.randf_range(t.r[0], t.r[1])
			var s: float = dice.randf_range(t.crown[0], t.crown[1])
			trunk = Transform3D(spin * Basis.from_scale(Vector3(wide, h, wide)), pos)
			crown = Transform3D(spin * Basis.from_scale(Vector3(s, s, s)), pos + Vector3.UP * (h - 0.3) if kind != "bambu" else pos)
			if kind != "bambu":
				r = wide * 1.05
		var id := forest.plant(kind, trunk, crown)
		if i < inside:
			var shape := CylinderShape3D.new()
			shape.radius = r
			shape.height = 6.0
			var spot := Vector3(p.x, r, p.y)
			breaks.add_tree(kind, _collider(shape, pos + Vector3.UP * 3.05), trunk, crown, id, r, spot)
			Game.covers.append(spot)
	_roots(rooted)
	breaks.warm_up()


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
	var leaves := _leaf_mat(_hue(0.72, 0.76, 0.72), Color(0.45, 0.5, 0.2), 0.05) # a cor vem dos vértices
	# modelo, quantos, distância mínima e máxima da trilha, raio ocupado
	var more := wide()
	for k: Array in [["pedra", 18, 3.6, 9.0, 1.6], ["tronco", 10, 4.4, 10.0, 2.3], ["samambaia", 30, 2.6, 7.0, 1.0]]:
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
				_:
					_prop(id, p, yaw).scale = Vector3.ONE * size
					for m: MeshInstance3D in _last_prop.find_children("*", "MeshInstance3D", true, false):
						m.material_override = leaves
						m.visibility_range_end = 70.0
						m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					breaks.add_plant(null, 0, p, 1.1 * size, 0.9 * size, {}, _last_prop)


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
			_last_prop.scale = Vector3.ONE * size
			for m: MeshInstance3D in _last_prop.find_children("*", "MeshInstance3D", true, false):
				if _boulder_skin == null: # mais escura e esverdeada que a pedra solta: está ali há muito tempo
					_boulder_skin = m.get_active_material(0).duplicate()
					_boulder_skin.albedo_color = Color(0.50, 0.53, 0.44)
				m.material_override = _boulder_skin


func _undergrowth() -> void:
	var fern := _plant(9, 0.95, 0.36, 0.80, 0.75, 3)
	var fern_lite := _plant(6, 0.95, 0.46, 0.80, 0.75, 1)
	var broad_lite := _plant(5, 1.5, 0.46, 1.7, 1.25, 2)
	var broad := _plant(7, 1.5, 0.36, 1.7, 1.25, 4)
	var sets := [
		[fern, int(3300 * float(Themes.now.plants.fern) * wide()), 0.55, "samambaia", 44.0, 0.6, 1.3],
		[broad, int(1300 * float(Themes.now.plants.broad) * wide()), 1.25, "folha_larga", 60.0, 0.7, 1.35],
	]
	for s: Array in sets:
		var list: Array[Transform3D] = []
		for i: int in s[1]:
			var x := rng.randf_range(-HALF_X - 8.0, HALF_X + 8.0)
			var z := rng.randf_range(NORTH - 8.0, SOUTH + 8.0)
			if _is_clear(x, z, s[2], -1.0):
				var k := rng.randf_range(s[5], s[6])
				list.append(_yaw_xf(Relief.on(Vector3(x, 0, z), -0.03), Vector3(k, k, k)))
		var refs := _scatter(s[0], _low(_photo_leaf(s[3], _hue(0.46, 0.58, 0.54), Color(0.13, 0.25, 0.07), 0.08)), list, s[4], false, fern_lite if s[0] == fern else broad_lite)
		for i in list.size():
			var k := list[i].basis.y.length()
			breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, k * (0.65 if s[0] == fern else 1.3), k * (0.45 if s[0] == fern else 0.7))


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
		if z > 2.0 and z < 18.0:
			continue
		var k := rng.randf_range(2.2, 4.2)
		list.append(_yaw_xf(Relief.on(Vector3(x, 0, z), -0.1), Vector3(k, k * 1.25, k)))
	_scatter(_plant(8, 1.5, 0.45, 1.9, 1.1, 4), _photo_leaf("folha_larga", _hue(0.36, 0.46, 0.48), Color(0.10, 0.19, 0.06), 0.05), list, 110.0, false, _plant(6, 1.5, 0.55, 1.9, 1.1, 1))


## Moitas altas onde agachar esconde a equipe de verdade.
func _hiding_spots() -> void:
	var tall := _plant(11, 0.8, 0.26, 1.75, 0.75, 4)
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
	for n in spots.size():
		var p := spots[n]
		var belt := n >= ring and n < ring + 47
		var r := rng.randf_range(2.0, 2.9)
		Game.bushes.append(Vector3(p.x, r, p.y))
		var bush := {"spot": Vector3(p.x, r, p.y), "left": int(r * 9.0), "total": int(r * 9.0)}
		for i in int(r * 9.0):
			owner_of.append(bush)
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * r
			var k := rng.randf_range(0.8, 1.15) * (1.35 if belt else 1.0)
			var at := Vector2(p.x + cos(a) * d, p.y + sin(a) * d)
			if path_dist(at) < 0.6: # passagem
				k *= 0.55
			list.append(_yaw_xf(Relief.on(Vector3(at.x, 0, at.y), -0.03), Vector3(k, k, k)))
	var refs := _scatter(tall, _low(_photo_leaf("folha_larga", _hue(0.34, 0.42, 0.40), Color(0.30, 0.36, 0.09), 0.1)), list, 75.0, false, _plant(7, 0.8, 0.36, 1.75, 0.75, 1))
	for i in list.size():
		breaks.add_plant(refs[i][0], refs[i][1], list[i].origin, 1.6 * list[i].basis.y.length(), 0.4, owner_of[i])
