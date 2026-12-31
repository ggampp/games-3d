class_name Forest
extends Node3D
## Todas as árvores do mapa, em três níveis: perto o modelo com galhos, no meio uma versão leve
## e longe uma imagem de cada árvore vista de 8 lados. Fora da visão, só existe a sombra.
## As imagens são geradas por models/fontes/arvores/imagens.tscn.

static var NEAR := 17.0 ## até aqui, o modelo completo
static var FAR := 46.0 ## daqui em diante, a imagem
static var SHADOW := 34.0 ## até aqui, a árvore faz sombra mesmo fora da visão
const VIEWS := 8

const FULL := [17.0, 46.0, 34.0] ## as três na distância longa

var species := {} ## o mesmo dicionário de Breakables.species
var kinds := {} ## espécie -> {ids, os lotes de cada nível, dirty, moldura da imagem}
var count := PackedInt32Array([0, 0, 0]) ## quantas em cada nível agora, para os testes
var _kind: Array[String] = []
var _trunk: Array[Transform3D] = []
var _crown: Array[Transform3D] = []
var _x := PackedFloat32Array()
var _y := PackedFloat32Array()
var _z := PackedFloat32Array()
var _r := PackedFloat32Array()
var _state := PackedByteArray() ## 0 fora ou longe, 1 perto, 2 médio; soma 4 se faz sombra
var _gone := PackedByteArray()
const CELL := 24.0 ## lado dos blocos em que as árvores são guardadas, para só olhar as de perto
var _cells := {} ## bloco -> árvores nele
var _live := PackedInt32Array() ## as que estão à vista ou fazem sombra agora


## Encurta ou alonga as três distâncias (Opções, "Distância da mata").
static func stretch(k: float) -> void:
	NEAR = FULL[0] * k
	FAR = FULL[1] * k
	SHADOW = FULL[2] * k


## As distâncias mudaram: a imagem de longe tem de começar onde o modelo acaba.
func refit() -> void:
	for k: Dictionary in kinds.values():
		((k.far_skin) as ShaderMaterial).set_shader_parameter("near", FAR)
		k.dirty = true
		k.moved = true


## Largura e altura da moldura em que a árvore cabe, no tamanho de referência.
static func frame(s: Dictionary) -> Vector2:
	var w := 0.0
	var h := 0.0
	for p: Array in [[s.get("casca"), s.trunk0], [s.crown, s.crown0]]:
		if p[0] == null:
			continue
		for v: Vector3 in (p[0] as Mesh).get_faces():
			v = (p[1] as Transform3D) * v
			w = maxf(w, Vector2(v.x, v.z).length())
			h = maxf(h, v.y)
	return Vector2(w * 2.04, h * 1.02)


func plant(kind: String, trunk: Transform3D, crown: Transform3D) -> int:
	if not kinds.has(kind):
		_open(kind)
	var k: Dictionary = kinds[kind]
	var i := _kind.size()
	var scale_y := _tall(kind, trunk, crown)
	_kind.append(kind)
	_trunk.append(trunk)
	_crown.append(crown)
	_x.append(trunk.origin.x)
	_y.append(trunk.origin.y + k.frame.y * scale_y * 0.5)
	_z.append(trunk.origin.z)
	_r.append(k.frame.x * crown.basis.x.length() / (species[kind].crown0 as Transform3D).basis.x.length() * 0.5)
	_state.append(0)
	_gone.append(0)
	var cell := Vector2i(floori(trunk.origin.x / CELL), floori(trunk.origin.z / CELL))
	if not _cells.has(cell):
		_cells[cell] = PackedInt32Array()
	_cells[cell].append(i)
	k.ids.append(i)
	k.dirty = true
	k.moved = true
	return i


func remove(i: int) -> void:
	_gone[i] = 1
	_state[i] = 0
	kinds[_kind[i]].dirty = true
	kinds[_kind[i]].moved = true


func _tall(kind: String, trunk: Transform3D, crown: Transform3D) -> float:
	var s: Dictionary = species[kind]
	return trunk.basis.y.length() / (s.trunk0 as Transform3D).basis.y.length() if s.get("casca") else crown.basis.y.length() / (s.crown0 as Transform3D).basis.y.length()


func _open(kind: String) -> void:
	var s: Dictionary = species[kind]
	var k := {"ids": PackedInt32Array(), "dirty": true, "moved": true, "frame": frame(s)}
	var off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var only := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var bark: Material = s.get("bark")
	k.near_bark = _batch(s.get("casca"), bark, off)
	k.near_leaf = _batch(s.crown, s.leaf, off)
	k.mid_bark = _batch(s.get("casca_leve"), bark, off)
	k.mid_leaf = _batch(s.crown_leve, s.leaf, off)
	k.shadow_bark = _batch(s.get("casca_leve"), bark, only)
	var dark := ShaderMaterial.new()
	dark.shader = load("res://shaders/tree_shadow.gdshader")
	dark.set_shader_parameter("skin", s.leaf.get_shader_parameter("skin"))
	k.shadow_leaf = _batch(s.crown_leve, dark, only)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
		st.set_uv(Vector2(v.x, 1.0 - v.y))
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3((v.x - 0.5) * k.frame.x, v.y * k.frame.y, 0))
	var m := ShaderMaterial.new()
	m.shader = Terrain.shade("tree_far")
	m.set_shader_parameter("cor", load("res://art/arvores/%s_longe.png" % kind))
	m.set_shader_parameter("lado", load("res://art/arvores/%s_longe_n.png" % kind))
	m.set_shader_parameter("near", FAR)
	m.set_shader_parameter("tall", k.frame.y)
	k.far_skin = m
	k.far = _batch(st.commit(), m, off)
	add_to_group("mata_longe")
	kinds[kind] = k


func _batch(mesh: Mesh, material: Material, shadow: int) -> MultiMesh:
	if mesh == null:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = material
	n.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
	var land := Terrain.land().grow(30.0)
	n.custom_aabb = AABB(Vector3(land.position.x, -5, land.position.y), Vector3(land.size.x, 80, land.size.y)) # quem decide o que aparece é este script
	add_child(n)
	return mm


func _fill(mm: MultiMesh, list: PackedInt32Array, from: Array[Transform3D]) -> void:
	if mm == null:
		return
	if mm.instance_count < list.size():
		mm.instance_count = list.size() + 12
	for n in list.size():
		mm.set_instance_transform(n, from[list[n]])
	mm.visible_instance_count = list.size()


var _seen_from := Transform3D() ## de onde se olhava na última conferência
var _wait := 0

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		# quem anda devagar e quase não vira a câmera só precisa de uma conferência a cada três quadros
		var now := cam.global_transform
		_wait -= 1
		if _wait > 0 and now.origin.distance_squared_to(_seen_from.origin) < 0.09 and now.basis.z.dot(_seen_from.basis.z) > 0.9994:
			return
		_wait = 3
		_seen_from = now
		var size := cam.get_viewport().get_visible_rect().size
		refresh(cam.global_position, -cam.global_basis.z, tan(deg_to_rad(cam.fov * 0.5)) * size.x / size.y)


## Põe cada árvore no nível certo para quem olha de `eye` na direção `look`.
func refresh(eye: Vector3, look: Vector3, wide: float) -> void:
	var f := Vector2(look.x, look.z)
	var level := f.length() # 1 olhando reto, 0 olhando para o chão ou o céu
	f = f.normalized() if level > 0.01 else Vector2.UP
	var slope := (wide + 0.12) / maxf(level, 0.2)
	# só as árvores dos blocos em volta de quem olha podem aparecer; as outras, que apareciam, somem
	var reach := FAR + 1.5
	for i in _live:
		if _state[i] and (absf(_x[i] - eye.x) > reach or absf(_z[i] - eye.z) > reach):
			_state[i] = 0
			kinds[_kind[i]].dirty = true
	var close := PackedInt32Array()
	for cz in range(floori((eye.z - reach) / CELL), floori((eye.z + reach) / CELL) + 1):
		for cx in range(floori((eye.x - reach) / CELL), floori((eye.x + reach) / CELL) + 1):
			close.append_array(_cells.get(Vector2i(cx, cz), PackedInt32Array()))
	_live = PackedInt32Array()
	for i in close:
		if _gone[i]:
			continue
		var dx := _x[i] - eye.x
		var dz := _z[i] - eye.z
		var d := sqrt(dx * dx + dz * dz)
		var was := _state[i]
		var now := 0
		if d < FAR + 1.5:
			var dy := _y[i] - eye.y
			var away := sqrt(d * d + dy * dy) # a mesma conta de tree_far.gdshader
			if away < FAR + 1.0:
				var ahead := dx * f.x + dz * f.y
				if d < _r[i] + 3.0 or absf(dx * f.y - dz * f.x) < (ahead + _r[i]) * slope + _r[i]:
					now = 1 if d < (NEAR + 1.5 if was & 3 == 1 else NEAR) else 2
			if d < (SHADOW + 1.5 if was & 4 else SHADOW):
				now |= 4
		if now != was:
			_state[i] = now
			kinds[_kind[i]].dirty = true
		if now:
			_live.append(i)
	var shown := {} ## espécie que mudou -> [perto, médias, com sombra]
	for i in _live:
		if kinds[_kind[i]].dirty:
			if not shown.has(_kind[i]):
				shown[_kind[i]] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
			var s := _state[i]
			if s & 3:
				shown[_kind[i]][(s & 3) - 1].append(i)
			if s & 4:
				shown[_kind[i]][2].append(i)
	for kind: String in kinds:
		var k: Dictionary = kinds[kind]
		if not k.dirty:
			continue
		k.dirty = false
		var lists: Array = shown.get(kind, [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()])
		var near: PackedInt32Array = lists[0]
		var mid: PackedInt32Array = lists[1]
		var shadow: PackedInt32Array = lists[2]
		if near.size() + mid.size() > 1: # da frente para trás: o que está tapado nem é pintado
			var by := {}
			for i in near + mid:
				by[i] = Vector2(_x[i] - eye.x, _z[i] - eye.z).length_squared()
			near = _sorted(near, by)
			mid = _sorted(mid, by)
		_fill(k.near_bark, near, _trunk)
		_fill(k.near_leaf, near, _crown)
		_fill(k.mid_bark, mid, _trunk)
		_fill(k.mid_leaf, mid, _crown)
		if shadow != k.get("shadow", PackedInt32Array([-1])):
			k.shadow = shadow
			_fill(k.shadow_bark, shadow, _trunk)
			_fill(k.shadow_leaf, shadow, _crown)
		k.near = near.size()
		k.mid = mid.size()
		if k.moved:
			k.moved = false
			_fill_far(kind, k)
	count = PackedInt32Array([0, 0, 0])
	for kind: String in kinds:
		count[0] += kinds[kind].near
		count[1] += kinds[kind].mid
		count[2] += kinds[kind].far.visible_instance_count


func _sorted(list: PackedInt32Array, by: Dictionary) -> PackedInt32Array:
	var l := Array(list)
	l.sort_custom(func(a: int, b: int) -> bool: return by[a] < by[b])
	return PackedInt32Array(l)


func _fill_far(kind: String, k: Dictionary) -> void:
	var list := PackedInt32Array()
	var xf: Array[Transform3D] = []
	for i: int in k.ids:
		if _gone[i]:
			continue
		list.append(xf.size())
		var wide := _crown[i].basis.x.length() / (species[kind].crown0 as Transform3D).basis.x.length()
		var yaw := _crown[i].basis.get_euler().y
		xf.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(wide, _tall(kind, _trunk[i], _crown[i]), wide)), _trunk[i].origin))
	_fill(k.far, list, xf)
