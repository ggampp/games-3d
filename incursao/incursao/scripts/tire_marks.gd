class_name TireMarks
extends Node3D
## Marcas que os pneus deixam no chão: uma fita por roda, em pedaços; os mais velhos somem primeiro.

const GAP := 0.24 ## metros entre duas fileiras
const CHUNK := 36 ## fileiras por pedaço
const MOST := 15 ## pedaços por roda: uns 130 m

var count := 0 ## fileiras já postas, para os testes
var _runs := {} ## roda -> {last, side, far, pieces}
var _mat: ShaderMaterial


## A roda `key` está em `at`, virada para `right`; `half` é meia largura do pneu; `drag`, quanto ela arrasta, de 0 a 1.
func roll(key: String, at: Vector3, right: Vector3, half: float, weight := 1.0, drag := 0.0) -> void:
	var run: Dictionary = _runs.get(key, {})
	if run.is_empty():
		run = {"last": Vector3.INF, "far": 0.0, "pieces": []}
		_runs[key] = run
	var gap := Game.flat_dist(run.last, at) if run.last != Vector3.INF else INF
	if gap < GAP:
		return
	if gap > 1.6 or run.pieces.is_empty(): # recomeça
		_piece(run)
	elif run.pieces[-1].rows.size() >= CHUNK:
		var last: Array = run.pieces[-1].rows[-1]
		_piece(run)
		run.pieces[-1].rows.append(last)
	run.far = fmod(float(run.far) + minf(gap, GAP * 2.0), 1000.0)
	run.last = at
	var row := [float(run.far), weight, 0, 0, drag]
	for i in 2:
		var p := at + right * (half if i else -half)
		row[2 + i] = (Vector3(p.x, Ragdoll.ground(p, true) + 0.022 if Relief.grid else 0.03, p.z))
	var piece: Dictionary = run.pieces[-1]
	piece.rows.append(row)
	count += 1
	if piece.rows.size() > 1:
		_draw(piece)


func _piece(run: Dictionary) -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = Terrain.shade("pneu")
		_mat.set_shader_parameter("noise_tex", Game.world.noise_tex)
	var n := MeshInstance3D.new()
	n.material_override = _mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 45.0
	add_child(n)
	run.pieces.append({"node": n, "rows": []})
	if run.pieces.size() > MOST:
		(run.pieces.pop_front().node as Node).queue_free()


func _draw(piece: Dictionary) -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var rows: Array = piece.rows
	for i in rows.size():
		var r: Array = rows[i]
		for k in 2:
			vs.append(r[2 + k])
			ns.append(Vector3.UP)
			uv.append(Vector2(k, r[0]))
			cs.append(Color(1.0 - r[4], 1, 1, r[1]))
		if i > 0:
			var a := i * 2 - 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	(piece.node as MeshInstance3D).mesh = m
