class_name Wake
extends Node3D
## A água que o casco levanta: duas asas brancas que saem dos lados e a esteira que fica atrás. O cálculo é da placa de
## vídeo; daqui vão só os últimos lugares por onde o barco passou. A ideia vem da POC rio-amazonas (src/cena/asas.js).

const N := 24 ## instantes das asas
const M := 40 ## e da esteira
const LIFE := 0.95 ## segundos que uma gota fica no ar
const TRAIL := 9.0 ## e que a esteira dura

var boat: Boat
var _wings: MeshInstance3D
var _tail: MeshInstance3D
var _past: Array = [] ## [tempo, x, z, dx, dz, força a bombordo, a boreste, velocidade, percorrido]
var _marks: Array = []
var _t := 0.0
var _run := 0.0
var _gap := 0.0
static var _sheets: ArrayMesh
static var _ribbon: ArrayMesh


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	if _sheets == null:
		_sheets = _grid(N, 7, 4)
		_ribbon = _grid(M, 5, 1)
	var foam: Texture2D = Game.world.noise_tex
	for part: Array in [["asas", _sheets, 2], ["rastro", _ribbon, 1]]:
		var skin := ShaderMaterial.new()
		skin.shader = load("res://shaders/%s.gdshader" % part[0])
		skin.set_shader_parameter("noise_tex", foam)
		skin.render_priority = part[2]
		var n := MeshInstance3D.new()
		n.mesh = part[1]
		n.material_override = skin
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		add_child(n)
		if part[0] == "asas":
			_wings = n
		else:
			_tail = n
	var w: Array = boat.spec.wake
	(_wings.material_override as ShaderMaterial).set_shader_parameter("medida", Vector4(w[2], w[3], float(boat.spec.beam) * 0.92, float(boat.spec.long) * 0.10))
	(_tail.material_override as ShaderMaterial).set_shader_parameter("largura", w[4])


## Grade em que x é a coluna, y a linha (0 a 1) e z a folha: o lugar de verdade sai no shader.
static func _grid(cols: int, rows: int, sheets: int) -> ArrayMesh:
	var vs := PackedVector3Array()
	var idx := PackedInt32Array()
	for f in sheets:
		for i in cols:
			for j in rows:
				vs.append(Vector3(i, float(j) / (rows - 1), f))
				if i < cols - 1 and j < rows - 1:
					var a := (f * cols + i) * rows + j
					idx.append_array([a, a + 1, a + rows, a + 1, a + rows + 1, a + rows])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func clear() -> void:
	_past.clear()
	_marks.clear()
	if _wings:
		_wings.visible = false
		_tail.visible = false


func _physics_process(delta: float) -> void:
	_t += delta
	var v := maxf(0.0, boat.speed)
	_run += v * delta
	var w: Array = boat.spec.wake
	var p := boat.global_position
	var f := boat.forward()
	var fast := smoothstep(w[0], w[1], v) * (1.0 - boat._aground)
	var bend := clampf(boat.spin * v / 9.0, -1.0, 1.0) # para a direita: a água cresce a bombordo, do lado de fora
	_past.push_front([_t, p.x, p.z, f.x, f.z, minf(1.8, fast * (1.0 + 0.85 * bend)), minf(1.8, fast * (1.0 - 0.85 * bend)), v, _run])
	while _past.size() > 2 and _past[-1][0] < _t - LIFE - 0.1:
		_past.pop_back()
	_gap += delta
	if _gap >= TRAIL / (M - 1) or _marks.is_empty():
		_gap = 0.0
		var back := p - f * float(boat.spec.long) * 0.49
		_marks.push_front([_t, back.x, back.z, f.x, f.z, smoothstep(1.0, float(w[1]) * 0.75, v), _run])
		if _marks.size() > M - 1:
			_marks.pop_back()
	var near := Game.camera != null and Game.camera.eye().distance_to(p) < 190.0
	_wings.visible = near and _past.size() > 3 and _past.any(func(h: Array) -> bool: return h[5] + h[6] > 0.02)
	_tail.visible = near and _marks.any(func(h: Array) -> bool: return h[5] > 0.02)
	if _wings.visible:
		_send_wings()
	if _tail.visible:
		_send_tail(p, f, v)


func _send_wings() -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var c := PackedVector2Array()
	var k := 0
	var box := AABB(Vector3(_past[0][1], 0, _past[0][2]), Vector3.ZERO)
	for i in N:
		var age := LIFE * pow(float(i) / (N - 1), 1.25)
		var when := _t - age
		while k < _past.size() - 2 and _past[k + 1][0] > when:
			k += 1
		var x: Array = _past[k]
		var y: Array = _past[k + 1]
		var q := clampf((x[0] - when) / maxf(0.0001, x[0] - y[0]), 0.0, 1.0)
		var gone: bool = when < y[0]
		a.append(Vector4(lerpf(x[1], y[1], q), lerpf(x[2], y[2], q), lerpf(x[3], y[3], q), lerpf(x[4], y[4], q)))
		b.append(Vector4(0.0 if gone else lerpf(x[5], y[5], q), 0.0 if gone else lerpf(x[6], y[6], q), lerpf(x[7], y[7], q), age))
		c.append(Vector2(lerpf(x[8], y[8], q), 0.0))
		box = box.expand(Vector3(a[-1].x, 0, a[-1].y))
	var m := _wings.material_override as ShaderMaterial
	m.set_shader_parameter("lugar", a)
	m.set_shader_parameter("forca", b)
	m.set_shader_parameter("corrido", c)
	m.set_shader_parameter("agua", Relief.WATER)
	_wings.custom_aabb = box.grow(7.0)


func _send_tail(p: Vector3, f: Vector3, _v: float) -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var back := p - f * float(boat.spec.long) * 0.49
	var box := AABB(Vector3(back.x, 0, back.z), Vector3.ZERO)
	for i in M: # a primeira coluna anda com a popa; as outras ficam na água
		var h: Array = [_t, back.x, back.z, f.x, f.z, _marks[0][5], _run] if i == 0 else _marks[mini(i - 1, _marks.size() - 1)]
		a.append(Vector4(h[1], h[2], h[3], h[4]))
		b.append(Vector4(clampf((_t - h[0]) / TRAIL, 0.0, 1.0), h[5] if i <= _marks.size() else 0.0, h[6], 0.0))
		box = box.expand(Vector3(h[1], 0, h[2]))
	var m := _tail.material_override as ShaderMaterial
	m.set_shader_parameter("lugar", a)
	m.set_shader_parameter("dado", b)
	m.set_shader_parameter("agua", Relief.WATER + 0.035)
	_tail.custom_aabb = box.grow(6.0)
