extends RefCounted
## Porte do corpo: o mesmo modelo, o mesmo esqueleto e a mesma pintura, com outras proporções. Só os inimigos
## comuns o usam; a equipe, os chefes, a elite e os reféns ficam como são.
## As razões de SHAPES foram medidas no GNM Body (Google, Apache-2.0): cada uma é a medida de uma pessoa
## gerada sobre a do homem mediano (`_c` comprimento, `_g` grossura, `_l` lados, `_f` frente, `_t` costas).
## Mudam os ossos em repouso e a malha; o Rig mede os ossos do modelo, então andar, mirar e recarregar
## se ajustam sozinhos. Cada par de aparência e porte leva uns 90 ms, uma vez por fase, no carregamento.

const SHAPES := {
	"magro": {"arm_c": 1.082, "arm_g": 0.921, "elbow_c": 1.074, "elbow_g": 0.895, "leg_c": 1.076, "leg_g": 0.963, "knee_c": 1.085, "knee_g": 0.928, "coluna": 0.998, "pescoco": 0.931, "quadril": 1.018, "ombros": 1.026, "hips_l": 0.947, "hips_f": 0.867, "hips_t": 0.900, "spine_1_l": 0.880, "spine_1_f": 0.798, "spine_1_t": 0.855, "spine_2_l": 0.955, "spine_2_f": 0.860, "spine_2_t": 0.868, "spine_3_l": 0.950, "spine_3_f": 0.825, "spine_3_t": 0.931, "neck_l": 1.003, "neck_f": 0.969, "neck_t": 0.787},
	"baixo": {"arm_c": 0.876, "arm_g": 0.986, "elbow_c": 0.958, "elbow_g": 0.996, "leg_c": 0.951, "leg_g": 0.993, "knee_c": 0.957, "knee_g": 1.035, "coluna": 0.934, "pescoco": 0.793, "quadril": 0.979, "ombros": 1.000, "hips_l": 0.997, "hips_f": 1.000, "hips_t": 0.982, "spine_1_l": 1.055, "spine_1_f": 1.052, "spine_1_t": 1.068, "spine_2_l": 1.116, "spine_2_f": 1.025, "spine_2_t": 1.009, "spine_3_l": 1.070, "spine_3_f": 1.026, "spine_3_t": 0.984, "neck_l": 1.016, "neck_f": 1.054, "neck_t": 1.031},
	"forte": {"arm_c": 1.012, "arm_g": 1.028, "elbow_c": 1.016, "elbow_g": 1.058, "leg_c": 1.049, "leg_g": 0.953, "knee_c": 1.060, "knee_g": 0.967, "coluna": 1.003, "pescoco": 0.985, "quadril": 1.113, "ombros": 1.126, "hips_l": 0.998, "hips_f": 0.929, "hips_t": 0.952, "spine_1_l": 1.038, "spine_1_f": 1.003, "spine_1_t": 1.003, "spine_2_l": 1.058, "spine_2_f": 1.008, "spine_2_t": 0.987, "spine_3_l": 1.082, "spine_3_f": 0.892, "spine_3_t": 1.066, "neck_l": 1.082, "neck_f": 1.140, "neck_t": 1.019},
	"barrigudo": {"arm_c": 0.944, "arm_g": 1.171, "elbow_c": 0.961, "elbow_g": 1.079, "leg_c": 0.949, "leg_g": 1.071, "knee_c": 0.956, "knee_g": 1.055, "coluna": 0.981, "pescoco": 1.011, "quadril": 0.909, "ombros": 0.892, "hips_l": 1.051, "hips_f": 1.158, "hips_t": 1.188, "spine_1_l": 1.155, "spine_1_f": 1.320, "spine_1_t": 1.288, "spine_2_l": 1.098, "spine_2_f": 1.309, "spine_2_t": 1.218, "spine_3_l": 1.039, "spine_3_f": 1.207, "spine_3_t": 1.113, "neck_l": 0.936, "neck_f": 1.094, "neck_t": 1.114},
	"grande": {"arm_c": 1.063, "arm_g": 1.137, "elbow_c": 1.067, "elbow_g": 1.031, "leg_c": 1.053, "leg_g": 1.222, "knee_c": 1.067, "knee_g": 1.186, "coluna": 1.069, "pescoco": 1.060, "quadril": 1.051, "ombros": 1.077, "hips_l": 1.133, "hips_f": 1.243, "hips_t": 1.258, "spine_1_l": 1.120, "spine_1_f": 1.263, "spine_1_t": 1.232, "spine_2_l": 1.091, "spine_2_f": 1.170, "spine_2_t": 1.114, "spine_3_l": 1.083, "spine_3_f": 1.137, "spine_3_t": 1.049, "neck_l": 1.043, "neck_f": 1.007, "neck_t": 0.984},
}
## Os portes de cada aparência, na ordem em que aparecem; "padrao" é o modelo como ele é.
const CAST := {
	"inimigo": ["magro", "padrao", "forte"], "aventureiro": ["grande", "padrao", "magro"], "barbudo": ["barrigudo", "padrao", "grande"],
	"camuflado": ["forte", "padrao", "magro"], "colono": ["barrigudo", "padrao", "baixo"], "jaqueta": ["grande", "padrao", "baixo"],
	"pistoleiro": ["barrigudo", "padrao", "baixo"], "rua": ["magro", "padrao", "baixo"], "russo": ["baixo", "padrao", "forte"],
	"sobrevivente": ["magro", "padrao", "barrigudo"], "vanguarda": ["forte", "padrao", "barrigudo"], "veterano": ["barrigudo", "padrao", "grande"]}
const LIMBS := {"Arm": "arm", "ForeArm": "elbow", "UpLeg": "leg", "Leg": "knee"}
const NEXT := {"Arm": "ForeArm", "ForeArm": "Hand", "UpLeg": "Leg", "Leg": "Foot"}
const TRUNK := {"Hips": "hips", "Spine": "spine_1", "Spine1": "spine_2", "Spine2": "spine_3", "Neck": "neck"}

static var _made := {} ## malhas prontas, por aparência e porte


## Já dá para usar sem parar o jogo?
static func ready(kind: String, name: String) -> bool:
	return name == "padrao" or _made.has(kind + "/" + name)


## Solta as malhas da fase anterior.
static func clear() -> void:
	_made.clear()


## Refaz os ossos de `sk` e a malha de `mi`.
static func apply(name: String, kind: String, sk: Skeleton3D, mi: MeshInstance3D, mark: String) -> void:
	var d: Dictionary = SHAPES[name]
	var n := sk.get_bone_count()
	var was: Array[Transform3D] = []
	var id := {}
	for i in n:
		was.append(sk.get_bone_global_rest(i))
		id[sk.get_bone_name(i).trim_prefix(mark)] = i
	# eixos do corpo no espaço do esqueleto
	var up := (was[id.Neck].origin - was[id.Hips].origin).normalized()
	var side := was[id.LeftArm].origin - was[id.RightArm].origin
	side = (side - up * side.dot(up)).normalized()
	var axes := Basis(side, up, side.cross(up)) # x para a esquerda do corpo, y para cima, z para a frente
	var flat := axes.inverse()
	var rows := [] # de cada osso: [tipo, eixo, comprimento, grossura] ou [tipo, lados, coluna, frente, costas]
	var now: Array[Vector3] = []
	for i in n:
		var b := sk.get_bone_name(i).trim_prefix(mark)
		var s := "Left" if b.begins_with("Left") else ("Right" if b.begins_with("Right") else "")
		var part := b.trim_prefix(s)
		if s != "" and LIMBS.has(part):
			var k: String = LIMBS[part]
			rows.append([1, (was[id[s + NEXT[part]]].origin - was[i].origin).normalized(), float(d[k + "_c"]), float(d[k + "_g"])])
		elif TRUNK.has(b):
			var k: String = TRUNK[b]
			rows.append([2, float(d[k + "_l"]), float(d.pescoco if b == "Neck" else d.coluna), float(d[k + "_f"]), float(d[k + "_t"])])
		elif part == "Shoulder":
			rows.append([2, float(d.ombros), float(d.coluna), float(d.spine_3_f), float(d.spine_3_t)])
		else: # cabeça, mãos e pés ficam como são: a arma e o capacete têm de servir
			rows.append([0])
		var up_id := sk.get_bone_parent(i)
		if up_id < 0:
			now.append(was[i].origin)
			continue
		var off := was[i].origin - was[up_id].origin
		var r: Array = rows[up_id]
		if r[0] == 1:
			off *= float(r[2])
		elif r[0] == 2:
			var f := flat * off
			var wide: float = d.quadril if part == "UpLeg" else (d.ombros if s != "" else 1.0)
			off = axes * Vector3(f.x * wide, f.y * float(r[2]), f.z)
		now.append(now[up_id] + off)
	var lift := up * (was[id.LeftFoot].origin - now[id.LeftFoot]).dot(up) # a sola não sai do chão
	for i in n:
		now[i] += lift
	var fresh: Array[Transform3D] = []
	for i in n:
		fresh.append(Transform3D(was[i].basis, now[i]))
	var key := kind + "/" + name
	if not _made.has(key):
		_made[key] = _remake(mi, sk, was, now, fresh, rows, axes, flat)
	mi.mesh = _made[key][0]
	mi.skin = _made[key][1]
	for i in n:
		var p := sk.get_bone_parent(i)
		sk.set_bone_rest(i, fresh[i] if p < 0 else fresh[p].affine_inverse() * fresh[i])
	sk.reset_bone_poses()


static func _remake(mi: MeshInstance3D, sk: Skeleton3D, was: Array[Transform3D], now: Array[Vector3], fresh: Array[Transform3D], rows: Array, axes: Basis, flat: Basis) -> Array:
	var skin: Skin = mi.skin.duplicate()
	var bone_of := PackedInt32Array()
	var place := Transform3D.IDENTITY # da malha para o esqueleto; igual em todos os ossos
	for b in skin.get_bind_count():
		var i := sk.find_bone(skin.get_bind_name(b)) if skin.get_bind_name(b) != &"" else skin.get_bind_bone(b)
		bone_of.append(i)
		place = was[i] * skin.get_bind_pose(b)
		skin.set_bind_pose(b, fresh[i].affine_inverse() * place)
	var back := place.affine_inverse()
	var out := ImporterMesh.new()
	for s in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var per := bo.size() / v.size()
		for i in v.size():
			var p := place * v[i]
			var sum := Vector3.ZERO
			var bend := Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
			var whole := 0.0
			for k in per:
				var w := we[i * per + k]
				if w <= 0.0:
					continue
				whole += w
				var j := bone_of[bo[i * per + k]]
				var r: Array = rows[j]
				var o := p - was[j].origin
				if r[0] == 0:
					sum += (now[j] + o) * w
					bend = _add(bend, Basis.IDENTITY, w)
				elif r[0] == 1:
					var along: Vector3 = r[1]
					sum += (now[j] + o * float(r[3]) + along * (o.dot(along) * (float(r[2]) - float(r[3])))) * w
					bend = _add(bend, _stretch(along, r[2], r[3]), w)
				else:
					var f := flat * o
					var grow := Vector3(r[1], r[2], r[3] if f.z > 0.0 else r[4])
					sum += (now[j] + axes * (f * grow)) * w
					bend = _add(bend, axes * Basis.from_scale(grow) * flat, w)
			if whole > 0.0:
				v[i] = back * (sum / whole)
				no[i] = (back.basis * (bend.inverse().transposed() * (place.basis * no[i]))).normalized()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = no
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mi.mesh.surface_get_material(s), "", mi.mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	out.generate_lods(25.0, 60.0, [])
	return [out.get_mesh(), skin]


static func _stretch(d: Vector3, long: float, round_: float) -> Basis:
	var k := long - round_
	return Basis(Vector3(round_, 0, 0) + d * d.x * k, Vector3(0, round_, 0) + d * d.y * k, Vector3(0, 0, round_) + d * d.z * k)


static func _add(a: Basis, b: Basis, w: float) -> Basis:
	return Basis(a.x + b.x * w, a.y + b.y * w, a.z + b.z * w)
