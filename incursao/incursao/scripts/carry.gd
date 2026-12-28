class_name Carry
extends RefCounted
## A outra arma no corpo e o gesto de trocar. A principal pende da bandoleira, na frente do
## peito; a pistola fica no coldre da coxa direita, e a escopeta, nas costas.
##
## Sacar a secundária: a mão esquerda leva a principal até ela pender, enquanto a direita já
## desce ao coldre; a arma sobe até o peito, as mãos se encontram e ela é empurrada para a frente.
## Voltar: a esquerda vai buscar a principal e a ergue enquanto a direita guarda a secundária.

const BACK := {"pesado": 0.06, "lider": 0.10, "batedora": 0.10} ## até onde vão as costas: a bandoleira passa por baixo da mochila e da trança

var rig: Rig
var on := false
var model := "" ## a arma que não está nas mãos
var side := false ## nas mãos está a secundária
var u := -1.0 ## andamento da troca, de 0 a 1; -1 = nada
var secs := 1.0
var mesh: MeshInstance3D
var _case: MeshInstance3D ## coldre e correia da coxa
var _strap: MeshInstance3D
var _hip := Transform3D.IDENTITY ## pistola no coldre, com o corpo em repouso
var _from := Transform3D.IDENTITY ## onde cada arma estava no começo da troca, no espaço do tronco
var _other_from := Transform3D.IDENTITY
var _wrist := Vector3.ZERO ## pulso e dedos da mão direita na arma que sai
var _point := Vector3.FORWARD
var _small := false ## a secundária é pistola
var _fingers := false
var gripped := 0.0 ## a esquerda já segurava a principal quando o saque começou: não larga
var grip_slide := 0.0


func _init(r: Rig) -> void:
	rig = r


## Duração do gesto; a secundária sai mais depressa, que é a razão de trocar em vez de recarregar.
static func time_to(to_side: bool, small: bool) -> float:
	if small:
		return 0.80 if to_side else 1.0
	return 1.0 if to_side else 1.15


## `hand` vai para as mãos e `other` para o corpo; `is_side` diz se `hand` é a secundária.
func set_pair(hand: String, other: String, is_side: bool, quick: bool) -> void:
	if not on:
		on = true
		_dress()
	var sidearm := hand if is_side else other
	var small := float(Rig.WEAPONS[sidearm].reach) > 0.4
	if small != _small or _case.mesh == null:
		_small = small
		_case.mesh = _holster() if small else null
	var inv := rig.torso.transform.affine_inverse()
	_from = inv * mesh.transform
	_other_from = inv * rig.gun.transform
	if not quick: # as malhas trocam de nó agora: os lugares também
		var was := mesh.transform
		mesh.transform = rig.gun.transform
		rig.gun.transform = was
	_wrist = rig._wrist_in_gun(rig.reach > 0.4)
	_point = Rig.grip_fingers(rig.reach > 0.4)
	model = other
	side = is_side
	mesh.mesh = Rig._merged(other, [[other, Vector3.ZERO, Vector3.ZERO]])
	gripped = rig.last_hold if rig.captured and is_side else 0.0
	grip_slide = rig.slide * gripped
	secs = time_to(is_side, small)
	u = -1.0 if quick else 0.0
	_fingers = false


## Cancela o gesto: cada arma já fica no lugar.
func finish() -> void:
	u = -1.0


func _s(a: float, b: float) -> float:
	return smoothstep(a, b, u)


## Onde a arma guardada descansa, no espaço do personagem. `lap`, de 0 a 1, a deita sobre as coxas; sem ele,
## vale o quanto o corpo está agachado.
func stowed(is_side: bool, lap := -1.0) -> Transform3D:
	if is_side and _small:
		return _thigh() * _hip
	var tt := rig.torso.transform
	var deep := float(Rig.FRONT[rig.kind])
	if is_side: # nas costas, cano para baixo e punho atrás do ombro direito
		return tt * Transform3D(_aim(Vector3(-0.10, -1.0, 0.10), Vector3(-0.3, 0.0, 1.0)), Vector3(0.31, 0.58, 0.17))
	# de través no peito, coronha perto do ombro direito e cano para a coxa esquerda
	var sway := rig._vel_local()
	var lie := lap if lap >= 0.0 else smoothstep(0.0, 1.0, rig.crouch_t) # agachado, a coxa sobe e deita a arma sobre ela
	var fwd := Vector3(-0.60 - sway.x * 0.01, -0.80, -0.12).lerp(Vector3(-0.95, -0.12, -0.28), lie)
	var top := Vector3(-0.80, 0.60, -0.25).lerp(Vector3(-0.12, 0.95, -0.20), lie)
	return tt * Transform3D(_aim(fwd, top), Vector3(0.03, 0.20, -deep + 0.035).lerp(Vector3(0.10, 0.25, -deep - 0.005), lie))


## Base com o cano (-Z) em `fwd` e o alto da arma perto de `top`.
static func _aim(fwd: Vector3, top: Vector3) -> Basis:
	return Rig._aligned(-fwd.normalized(), top)


## Do corpo em repouso até a coxa direita como está agora.
func _thigh() -> Transform3D:
	var b: Array = rig._rest["RightUpLeg"]
	return rig.body.transform * rig.sk.get_bone_global_pose(b[0]) * (b[1] as Transform3D).affine_inverse() * rig._to_sk


## Meio do caminho: pistola junto do peito, com o cano para a frente; ou fuzil erguido pela mão esquerda.
func _middle(sidearm: bool) -> Transform3D:
	var deep := float(Rig.FRONT[rig.kind])
	if sidearm:
		return rig.torso.transform * Transform3D(Basis.from_euler(Vector3(0.0, 0.12, 0.0)), Vector3(0.04, 0.33, -deep - 0.10))
	return rig.torso.transform * Transform3D(Basis.from_euler(Vector3(0.42, 0.22, -0.15)), Vector3(0.12, 0.33, -deep - 0.05))


## Leva as duas armas pelo gesto. `goal` é a pose que a arma das mãos teria sem a troca;
## `hold`, quanto as duas mãos a seguram. Devolve a pose dela agora.
func advance(delta: float, goal: Transform3D, hold: float) -> Transform3D:
	if u < 0.0:
		return goal
	u += delta / secs
	if u >= 1.0:
		u = -1.0
		rig._close_hands(rig.reach > 0.4)
		return goal
	if u > 0.45 and not _fingers: # os dedos se arrumam no caminho entre uma arma e outra
		_fingers = true
		rig._close_hands(rig.reach > 0.4)
	var tt := rig.torso.transform
	var old := tt * _other_from
	var gun := tt * _from
	var home := stowed(side)
	var rest := stowed(not side)
	if side: # a principal cai na bandoleira; a secundária sai
		mesh.transform = _blend(old, rest, _s(0.02, 0.36), Vector3(0, 0, -0.06))
		gun = _blend(gun, home, _s(0.0, 0.25), Vector3.ZERO)
		var mid := goal.interpolate_with(_middle(_small), 0.35 + 0.65 * hold)
		if _small: # primeiro para cima, saindo do coldre; só depois aponta para a frente
			var up := Transform3D(gun.basis, gun.origin + Vector3(0.03, 0.17, 0.0))
			gun = _blend(gun, up, _s(0.40, 0.52), Vector3.ZERO)
			gun = _blend(gun, mid, _s(0.47, 0.70), Vector3(0.03, 0, -0.03))
		else: # por cima do ombro
			gun = _blend(gun, mid, _s(0.40, 0.72), Vector3(0.10, 0.10, 0.0))
		return _blend(gun, goal, _s(0.66, 1.0), Vector3.ZERO)
	# a secundária volta para o corpo; a principal é erguida pela esquerda
	var held := _blend(old, _middle(_small), _s(0.04, 0.26) * (1.0 if _small else 0.5), Vector3.ZERO)
	if _small:
		var over := Transform3D(rest.basis, rest.origin + Vector3(0.03, 0.15, 0.0))
		held = _blend(held, over, _s(0.20, 0.42), Vector3(0.06, 0, 0))
		mesh.transform = _blend(held, rest, _s(0.40, 0.52), Vector3.ZERO)
	else:
		mesh.transform = _blend(held, rest, _s(0.12, 0.50), Vector3(0.10, 0.10, 0.0))
	gun = _blend(gun, home, _s(0.0, 0.2), Vector3.ZERO)
	gun = _blend(gun, _middle(false), _s(0.24, 0.64), Vector3(0, 0, -0.07))
	return _blend(gun, goal, _s(0.66, 1.0), Vector3.ZERO)


## De `a` até `b` com um arco para o lado de `bow`.
func _blend(a: Transform3D, b: Transform3D, k: float, bow: Vector3) -> Transform3D:
	var out := a.interpolate_with(b, k)
	out.origin += rig.torso.transform.basis * bow * sin(k * PI)
	return out


## Quanto a mão direita já largou a arma que sai e pegou a que entra.
func right() -> float:
	return _s(0.05, 0.36) if side else _s(0.52, 0.76)


## Quanto a mão esquerda está na principal: leva ela até pender ou a ergue do peito.
func left() -> float:
	return maxf(_s(0.0, 0.08), gripped) * (1.0 - _s(0.34, 0.60)) if side else _s(0.02, 0.24) * (1.0 - _s(0.80, 1.0))


## Quanto a mão direita está no coldre: o cotovelo vai para trás.
func low() -> float:
	return _s(0.12, 0.32) * (1.0 - _s(0.46, 0.64)) if side else _s(0.24, 0.42) * (1.0 - _s(0.54, 0.74))


## Até onde a mão solta precisa se afastar para não atravessar o coldre; zero sem coldre.
func beside_holster() -> float:
	return _hip.origin.x + 0.085 if on and _small else 0.0


func elbow() -> Vector3:
	return Vector3(0.7, 0.0, 1.0) if _small else Vector3(1.0, 0.35, -0.1)


## A arma que está na bandoleira ou a caminho dela.
func main_gun() -> Transform3D:
	return mesh.transform if side else rig.gun.transform


func main_grip() -> Vector3:
	return Rig.WEAPONS[model].foregrip + Vector3(0, 0, grip_slide) if side else rig.foregrip


## Pulso, dedos e palma da mão direita entre as duas armas.
func right_hand(at: Vector3, fingers: Vector3, palm: Vector3) -> Array:
	var k := right()
	var g := mesh.transform
	var out := [(g * _wrist).lerp(at, k), (g.basis * _point).slerp(fingers, k).normalized(), (g.basis * Rig.GRIP_P.normalized()).slerp(palm, k).normalized()]
	out[0] += rig.torso.transform.basis * Vector3(0.09 if _small else 0.12, 0.0 if _small else 0.06, 0.0) * sin(k * PI) # contorna o corpo
	return out


## Põe no lugar o que está guardado; chamado no fim de cada pose.
func settle() -> void:
	if not on:
		return
	if u < 0.0:
		mesh.transform = stowed(not side)
	if _case.mesh:
		_case.transform = _thigh()


# --- equipamento medido no corpo ----------------------------------------------------------

## Acha onde passam bandoleira e coldre neste corpo e faz as correias.
func _dress() -> void:
	mesh = MeshInstance3D.new()
	rig.add_child(mesh)
	_case = MeshInstance3D.new()
	rig.add_child(_case)
	strap()


static var _straps := {} ## corpo -> correia pronta


## A bandoleira. Quem leva uma arma só, como a guarnição da base, usa apenas isto.
func strap() -> void:
	_strap = MeshInstance3D.new()
	rig.torso.add_child(_strap)
	_strap.position = -Vector3(0, rig.pivot, 0)
	if _straps.has(rig.kind):
		_strap.mesh = _straps[rig.kind]
		return
	var trunk := _skin(["Hips", "Spine", "Spine1", "Spine2", "LeftShoulder", "RightShoulder"])
	if BACK.has(rig.kind):
		var flat := PackedVector3Array()
		for v in trunk:
			if v.z < BACK[rig.kind]:
				flat.append(v)
		trunk = flat
	var base := Vector3(0, rig.pivot, 0)
	var a := base + Vector3(rig.shoulders[0].x * 0.52, 0.55, 0.0)
	var b := base + Vector3(rig.shoulders[1].x * 1.05, 0.13, 0.0)
	var web := Rig._m(Color(0.070, 0.063, 0.042), 0.95)
	_strap.mesh = _band(trunk, (a + b) * 0.5, (b - a).cross(Vector3.BACK).normalized(), 0.038, web)
	_straps[rig.kind] = _strap.mesh


## Coldre de lona no lado de fora da coxa direita, preso por uma correia, feito em volta da arma.
func _holster() -> ArrayMesh:
	var leg := _skin(["RightUpLeg", "Hips"])
	var root := rig._at("RightUpLeg")
	var wide := 0.0
	for v in leg:
		if v.x > 0.0 and absf(v.y - root.y + 0.06) < 0.09 and absf(v.z - root.z) < 0.07:
			wide = maxf(wide, v.x)
	_hip = Transform3D(_aim(Vector3(0.0, -1.0, -0.06), Vector3(-0.15, 0.0, -1.0)), Vector3(wide + 0.028, root.y + 0.035, root.z - 0.02))
	var cloth := Rig._m(Color(0.080, 0.072, 0.045), 0.95)
	var out := ArrayMesh.new()
	var put := func(box: BoxMesh, at: Transform3D) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(box, 0, at)
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, cloth)
	put.call(Rig._box(0.046, 0.062, 0.150), _hip * Transform3D(Basis.IDENTITY, Vector3(0, 0.036, -0.085)))
	put.call(Rig._box(0.040, 0.044, 0.040), _hip * Transform3D(Basis.IDENTITY, Vector3(0, 0.038, -0.170)))
	put.call(Rig._box(0.010, 0.17, 0.045), Transform3D(Basis(Vector3.BACK, 0.10), Vector3(wide + 0.004, root.y + 0.03, root.z)))
	var thigh := PackedVector3Array()
	for v in leg:
		if v.x > 0.012:
			thigh.append(v)
	_band(thigh, root + Vector3(0, -0.14, 0), Vector3(0.12, 1.0, 0.0).normalized(), 0.030, cloth, out)
	return out


## Vértices do corpo, em repouso, presos a algum destes ossos.
func _skin(bones: Array) -> PackedVector3Array:
	var node: MeshInstance3D = rig.body.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := node.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := ids.size() / vs.size()
	var wanted := {}
	for i in node.skin.get_bind_count():
		var n := String(node.skin.get_bind_name(i))
		if n == "":
			n = rig.sk.get_bone_name(node.skin.get_bind_bone(i))
		if n.trim_prefix(Rig.BONE) in bones:
			wanted[i] = true
	var out := PackedVector3Array()
	for i in vs.size():
		var w := 0.0
		for k in per:
			if wanted.has(ids[i * per + k]):
				w += ws[i * per + k]
		if w > 0.6:
			out.append(rig.body.transform * vs[i])
	return out


## Correia esticada em volta do corpo: o contorno convexo do corte no plano dado.
func _band(pts: PackedVector3Array, centre: Vector3, normal: Vector3, width: float, m: Material, out := ArrayMesh.new()) -> ArrayMesh:
	var x := normal.cross(Vector3.BACK).normalized()
	var y := normal.cross(x)
	var cut := PackedVector2Array()
	for p in pts:
		var d := p - centre
		if absf(d.dot(normal)) < width * 0.5:
			cut.append(Vector2(d.dot(x), d.dot(y)))
	if cut.size() < 3:
		return out
	var hull := Geometry2D.convex_hull(cut)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector2.ZERO
	for h in hull:
		mid += h / hull.size()
	for i in hull.size() - 1:
		var p := hull[i] + (hull[i] - mid).normalized() * 0.007
		var q := hull[i + 1] + (hull[i + 1] - mid).normalized() * 0.007
		var a := centre + x * p.x + y * p.y
		var b := centre + x * q.x + y * q.y
		var face := (x * (p.x + q.x) * 0.5 + y * (p.y + q.y) * 0.5 - x * mid.x - y * mid.y).normalized()
		var h := normal * width * 0.5
		var quad := [a - h, a + h, b + h, a - h, b + h, b - h]
		if (quad[1] - quad[0]).cross(quad[2] - quad[0]).dot(face) > 0.0: # a frente do triângulo gira no sentido do relógio
			quad = [a - h, b + h, a + h, a - h, b - h, b + h]
		for v: Vector3 in quad:
			st.set_normal(face)
			st.add_vertex(v)
	st.commit(out)
	out.surface_set_material(out.get_surface_count() - 1, m)
	return out
