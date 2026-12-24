class_name Rig
extends Node3D
## Personagem com esqueleto (models/corpo_*.glb) e animação procedural.

## Altura em metros de cada corpo.
const HEIGHTS := {"batedora": 1.72, "lider": 1.80, "pesado": 1.88, "inimigo": 1.84}
const BONE := "mixamorig_"

static var _mat_cache := {}
static var _mesh_cache := {}

var kind := ""
var wide := 1.0
var torso: Node3D
var gun: Node3D
var muzzle := Vector3(0, 0.05, -0.6)
var foregrip := Vector3(0, -0.02, -0.26)
var gun_mesh: MeshInstance3D
var port := Vector3.ZERO
var shell := "rifle"
var reach := 0.29
var fire_size := 0.3
var swap_t := 0.0
var phase := 0.0
var crouch_t := 0.0
var aim_t := 0.0
var fall_t := 0.0
var recoil := 0.0
var _parts := {}
# medidas tiradas do esqueleto, em metros
var pivot := 0.93
var ankle_h := 0.11
var len_leg := [0.44, 0.44]
var len_arm := [0.30, 0.28]
var hips: Array[Vector3] = []
var shoulders: Array[Vector3] = []
# corpo com esqueleto
var sk: Skeleton3D
var body: Node3D
var head_gear: Node3D
var _rest := {}
var _pos := {} # posição de cada osso em repouso, no espaço do personagem
var _spin := Basis.IDENTITY
var _to_sk := Transform3D.IDENTITY


func setup(k: String) -> void:
	kind = k
	wide = {"pesado": 1.28, "batedora": 0.92}.get(k, 1.05)
	torso = Node3D.new()
	add_child(torso)
	gun = Node3D.new()
	add_child(gun)
	gun_mesh = MeshInstance3D.new()
	gun.add_child(gun_mesh)
	_build_body(k)


## Corpo com esqueleto: mede os ossos, veste o equipamento e fecha as mãos.
func _build_body(k: String) -> void:
	body = (load("res://models/corpo_%s.glb" % k) as PackedScene).instantiate()
	add_child(body)
	sk = body.find_children("*", "Skeleton3D", true, false)[0]
	var mesh: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 1.0
	# pele e tecido são foscos: dispensa ler o mapa de metal e rugosidade
	var mat: StandardMaterial3D = mesh.mesh.surface_get_material(0)
	mat.metallic = 0.0
	mat.roughness = 0.85
	var fixed := "res://art/texturas/corpo_%s.png" % k # pele corrigida pelo tom da ficha
	if ResourceLoader.exists(fixed):
		mat.albedo_texture = load(fixed)
	mat.metallic_texture = null
	mat.roughness_texture = null
	# o modelo olha para +Z; o jogo, para -Z
	body.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * HEIGHTS[k] / mesh.mesh.get_aabb().size.y), Vector3.ZERO)
	for i in sk.get_bone_count():
		var id := sk.get_bone_name(i).trim_prefix(BONE)
		_rest[id] = [i, sk.get_bone_global_rest(i)]
		_pos[id] = body.transform * sk.get_bone_global_rest(i).origin
	_spin = body.transform.basis.orthonormalized()
	_to_sk = body.transform.affine_inverse()
	pivot = _at("LeftArm").y - 0.5
	ankle_h = _at("LeftFoot").y
	var base := Vector3(0, pivot, 0)
	hips = [_at("LeftUpLeg") - base, _at("RightUpLeg") - base]
	shoulders = [_at("LeftArm") - base, _at("RightArm") - base]
	len_leg = [_at("LeftUpLeg").distance_to(_at("LeftLeg")), _at("LeftLeg").distance_to(_at("LeftFoot"))]
	len_arm = [_at("LeftArm").distance_to(_at("LeftForeArm")), _at("LeftForeArm").distance_to(_at("LeftHand"))]
	head_gear = Node3D.new()
	add_child(head_gear)
	for part: Array in [[torso, "tronco"], [head_gear, "cabeca"]]:
		if GEAR.has(k) and GEAR[k].has(part[1]):
			var g := MeshInstance3D.new()
			g.mesh = _merged(k + part[1], GEAR[k][part[1]])
			part[0].add_child(g)
	if k in ["batedora", "pesado"]: # bolsa da Batedora ou faca do Pesado, presas à coxa direita
		var hold := BoneAttachment3D.new()
		sk.add_child(hold)
		hold.bone_name = BONE + "RightUpLeg"
		var item := MeshInstance3D.new()
		if k == "batedora":
			item.mesh = _merged("bolsa_perna", [["bolsa_perna", Vector3.ZERO, Vector3.ZERO]])
		else:
			_add(item, _box(0.03, 0.2, 0.05), _m(Color(0.16, 0.11, 0.08)), Vector3(0.118, -0.03, 0))
			_add(item, _box(0.026, 0.1, 0.032), _m(Color(0.05, 0.05, 0.05)), Vector3(0.118, 0.12, 0))
			_add(item, _cyl(0.113, 0.113, 0.03), _m(Color(0.09, 0.08, 0.07)), Vector3(0, -0.05, 0))
			_bake(item)
		hold.add_child(item)
		var mid := (_at("RightUpLeg") + _at("RightLeg")) * 0.5
		item.transform = (body.transform * _rest["RightUpLeg"][1]).affine_inverse() * Transform3D(Basis.IDENTITY, mid)
	for side: String in ["Left", "Right"]:
		var out: Vector3 = _rest[side + "HandMiddle1"][1].origin - _rest[side + "Hand"][1].origin
		var axis := out.cross(Vector3.DOWN).normalized()
		for f: String in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			var bend := [55.0, 60.0, 35.0] if side == "Left" else [70.0, 75.0, 40.0]
			if k == "inimigo": # luva de quatro dedos juntos, já meio fechada
				bend = [35.0, 40.0, 25.0]
			if f == "Index" and side == "Right":
				bend = [25.0, 45.0, 25.0] # no gatilho
			elif f == "Thumb":
				bend = [10.0, 25.0, 25.0]
			for j in 3:
				var bone := side + "Hand" + f + str(j + 1)
				if not _rest.has(bone):
					continue
				var b: Array = _rest[bone]
				var parent: Transform3D = sk.get_bone_global_rest(sk.get_bone_parent(b[0]))
				var q := Basis(axis, deg_to_rad(bend[j]))
				sk.set_bone_pose_rotation(b[0], (parent.basis.inverse() * q * b[1].basis).get_rotation_quaternion())


## Posição de um osso em repouso, no espaço do personagem.
func _at(bone: String) -> Vector3:
	return _pos[bone]


## Equipamento de cada personagem: modelo, posição e rotação no tronco (origem no quadril).
const GEAR := {
	"batedora": {
		"tronco": [["arnes", Vector3.ZERO, Vector3.ZERO], ["binoculo", Vector3(0, 0.33, -0.205), Vector3(0.06, 0, 0)]],
		"cabeca": [["bandana", Vector3(0, 0.76, 0.02), Vector3(0.12, 0, 0)]],
	},
	"lider": {
		"tronco": [["colete_lider", Vector3.ZERO, Vector3.ZERO], ["radio", Vector3(-0.138, 0.36, 0.20), Vector3(0, PI, 0)], ["lenco", Vector3.ZERO, Vector3.ZERO]],
		"cabeca": [["fone", Vector3(0, 0.74, 0.02), Vector3.ZERO], ["chapeu", Vector3(0, 0.80, 0.03), Vector3(0.05, 0, 0)]],
	},
	"pesado": {
		"tronco": [["colete_pesado", Vector3.ZERO, Vector3.ZERO], ["cinto_pesado", Vector3.ZERO, Vector3.ZERO], ["mochila", Vector3(0, 0, 0.012), Vector3.ZERO], ["corda", Vector3(0.222, 0.49, 0.312), Vector3.ZERO]],
	},
}
## Texturas tiradas das fichas: rugosidade, metal, repetições por metro e tom medido na arte.
const TEXTURES := {
	"metal": [0.50, 0.35, 6.0, Color(0.72, 0.72, 0.74)],
	"metal_marrom": [0.60, 0.25, 6.0, Color(1.00, 1.00, 1.00)],
	"borracha": [0.75, 0.00, 9.0, Color(0.85, 0.85, 0.85)],
	"lona": [0.95, 0.00, 8.0, Color(1.00, 1.00, 1.00)],
	"fita": [0.95, 0.00, 8.0, Color(0.64, 0.65, 0.70)],
	"camo_caqui": [0.95, 0.00, 3.5, Color(0.93, 0.95, 0.98)],
	"camo_marrom": [0.95, 0.00, 4.0, Color(0.92, 0.96, 1.00)],
	"camo_escuro": [0.95, 0.00, 3.5, Color(1.00, 1.00, 1.00)],
	"caqui": [0.95, 0.00, 8.0, Color(0.73, 0.76, 0.85)],
	"areia": [1.00, 0.00, 8.0, Color(0.72, 0.70, 0.67)],
	"bandana": [0.95, 0.00, 8.0, Color(1.00, 1.00, 1.00)],
	"corda": [1.00, 0.00, 9.0, Color(1.00, 1.00, 1.00)],
}


## Cada arma: ponta do cano, apoio da mão esquerda, saída da cápsula, tipo de
## cápsula, distância do corpo ao mirar e tamanho do clarão (mínimo com silenciador).
const WEAPONS := {
	"carabina": {"muzzle": Vector3(0, 0.044, -0.545), "foregrip": Vector3(0, 0.008, -0.19), "port": Vector3(0.022, 0.046, -0.06), "shell": "rifle", "reach": 0.29, "flash": 0.26},
	"fuzil": {"muzzle": Vector3(0, 0.045, -0.69), "foregrip": Vector3(0, 0.012, -0.19), "port": Vector3(0.022, 0.047, -0.06), "shell": "rifle", "reach": 0.29, "flash": 0.3},
	"metralhadora": {"muzzle": Vector3(0, 0.054, -0.6), "foregrip": Vector3(0, 0.008, -0.235), "port": Vector3(0.03, 0.04, -0.12), "shell": "rifle", "reach": 0.29, "flash": 0.36},
	"carabina_furtiva": {"muzzle": Vector3(0, 0.05, -0.615), "foregrip": Vector3(0, 0.0, -0.17), "port": Vector3(0.026, 0.046, -0.105), "shell": "rifle", "reach": 0.29, "flash": 0.07},
	"fuzil_inimigo": {"muzzle": Vector3(0, 0.05, -0.62), "foregrip": Vector3(0, 0.018, -0.18), "port": Vector3(0.024, 0.05, -0.054), "shell": "rifle", "reach": 0.29, "flash": 0.3},
	"revolver": {"muzzle": Vector3(0, 0.036, -0.24), "foregrip": Vector3(-0.012, -0.05, -0.015), "port": Vector3(0.0, 0.03, -0.06), "shell": "", "reach": 0.42, "flash": 0.32},
	"pistola": {"muzzle": Vector3(0, 0.052, -0.155), "foregrip": Vector3(-0.012, -0.05, -0.02), "port": Vector3(0.014, 0.056, -0.06), "shell": "pistola", "reach": 0.42, "flash": 0.18},
	"pistola_silenciada": {"muzzle": Vector3(0, 0.052, -0.295), "foregrip": Vector3(-0.012, -0.05, -0.02), "port": Vector3(0.014, 0.056, -0.06), "shell": "pistola", "reach": 0.42, "flash": 0.05},
	"escopeta": {"muzzle": Vector3(0, 0.05, -0.565), "foregrip": Vector3(0, 0.0, -0.24), "port": Vector3(0.022, 0.046, -0.07), "shell": "cartucho", "reach": 0.29, "flash": 0.5},
}


## Põe uma arma nas mãos; `quick` pula o movimento de baixar e levantar.
func set_weapon(model: String, quick := false) -> void:
	var w: Dictionary = WEAPONS[model]
	gun_mesh.mesh = _merged(model, [[model, Vector3.ZERO, Vector3.ZERO]])
	muzzle = w.muzzle
	foregrip = w.foregrip
	port = w.port
	shell = w.shell
	reach = w.reach
	fire_size = w.flash
	swap_t = 0.0 if quick else 1.0


func flash() -> void:
	Fx.flash(gun, muzzle, fire_size)


## Esvazia o tambor do revólver no chão.
func drop_shells(count: int) -> void:
	for i in count:
		Fx.shell("pistola", gun.global_transform * (port + Vector3(randf_range(-0.02, 0.02), -0.03, 0)), Vector3(randf_range(-0.5, 0.5), -0.3, randf_range(-0.5, 0.5)), gun.global_basis)


## Joga a cápsula vazia para a direita da arma.
func eject(carry: Vector3) -> void:
	if shell == "": # revólver guarda as cápsulas no tambor
		return
	var g := gun.global_transform
	var v := g.basis.x * randf_range(1.6, 2.4) + Vector3.UP * randf_range(1.2, 2.0) + g.basis.z * randf_range(0.1, 0.6)
	Fx.shell(shell, g * port, v + carry, g.basis)


## Junta as peças de um ou mais .glb em uma malha só, uma superfície por material.
static func _merged(id: String, models: Array) -> ArrayMesh:
	if _mesh_cache.has(id):
		return _mesh_cache[id]
	var tools := {}
	var mats := {}
	for item: Array in models:
		var place := Transform3D(Basis.from_euler(item[2]), item[1])
		var root: Node = (load("res://models/%s.glb" % item[0]) as PackedScene).instantiate()
		for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var xf := n.transform
			var up := n.get_parent()
			while up is Node3D:
				xf = (up as Node3D).transform * xf
				up = up.get_parent()
			for i in n.mesh.get_surface_count():
				var m := n.mesh.surface_get_material(i)
				var key := m.resource_name
				if not tools.has(key):
					tools[key] = SurfaceTool.new()
					tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
					mats[key] = _textured(key) if TEXTURES.has(key) else m
				tools[key].append_from(n.mesh, i, place * xf)
		root.free()
	var im := ImporterMesh.new()
	for key: String in tools:
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, tools[key].commit_to_arrays(), [], {}, mats[key])
	im.generate_lods(25.0, 60.0, []) # versões mais leves para longe
	_mesh_cache[id] = im.get_mesh()
	return _mesh_cache[id]


static func _textured(id: String) -> StandardMaterial3D:
	var key := "tex_" + id
	if not _mat_cache.has(key):
		var t: Array = TEXTURES[id]
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/texturas/%s.png" % id)
		m.albedo_color = t[3]
		m.roughness = t[0]
		m.metallic = t[1]
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * t[2]
		_mat_cache[key] = m
	return _mat_cache[key]


func muzzle_pos() -> Vector3:
	return gun.global_transform * muzzle


## vel_local: velocidade no espaço do personagem; pitch: inclinação da mira.
func update(delta: float, vel_local: Vector3, crouch: bool, aiming: bool, pitch: float, fallen: bool) -> void:
	var speed := Vector2(vel_local.x, vel_local.z).length()
	crouch_t = move_toward(crouch_t, 1.0 if crouch else 0.0, delta * 5.0)
	aim_t = move_toward(aim_t, 1.0 if aiming else 0.0, delta * 6.0)
	fall_t = move_toward(fall_t, 1.0 if fallen else 0.0, delta * 3.5)
	recoil = move_toward(recoil, 0.0, delta * 0.6)
	swap_t = move_toward(swap_t, 0.0, delta * 2.6)
	var stride := lerpf(0.75, 1.45, clampf((speed - 2.0) / 4.5, 0.0, 1.0))
	phase = fmod(phase + speed * delta * PI / stride, TAU)
	var moving := clampf(speed / 1.2, 0.0, 1.0)
	var run := clampf((speed - 3.8) / 2.5, 0.0, 1.0)
	rotation.x = fall_t * PI * 0.5
	position.y = fall_t * 0.17
	var hip_y := lerpf(pivot - 0.012, pivot * 0.62, crouch_t) + absf(sin(phase)) * 0.035 * moving - 0.05 * run - 0.02 * moving
	var lean := 0.03 + 0.22 * run + 0.28 * crouch_t - 0.12 * aim_t * crouch_t
	var blade := 0.42 # mirando, o tronco gira de lado
	torso.position = Vector3(0, hip_y, 0.05 * crouch_t)
	torso.rotation = Vector3(-lean, sin(phase) * 0.09 * moving * (1.0 - aim_t) - blade * aim_t, 0)
	var tt := torso.transform
	var dir := Vector3(vel_local.x, 0, vel_local.z) / maxf(speed, 0.001)
	var amp := minf(speed * 0.13, 0.46) * moving
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var ph := phase + i * PI
		var hip := tt * hips[i]
		var rest := Vector3(sx * lerpf(0.12, 0.16, crouch_t) * wide, ankle_h, (-0.2 if i == 0 else 0.24) * crouch_t * (1.0 - moving))
		var ankle := rest + dir * sin(ph) * amp + Vector3.UP * maxf(0.0, cos(ph)) * lerpf(0.10, 0.30, run) * moving
		var pole := Vector3(sx * 0.2, 0.1, -1)
		var k := _joint(hip, ankle, len_leg[0], len_leg[1], pole)
		ankle = k + (ankle - k).limit_length(len_leg[1])
		var tilt := -maxf(0.0, -sin(ph)) * 0.6 * moving
		_pose_leg(i, hip, k, ankle, pole, tilt)
	# arma: no ombro ao mirar, cruzada no peito em repouso
	var straight := Transform3D(Basis(Vector3.RIGHT, -lean), torso.position)
	var high := straight * Vector3(0.10 + 0.05 * wide, 0.485, -reach + recoil)
	var low := tt * Vector3(0.14, 0.24, -0.27)
	var qa := Quaternion(Basis.from_euler(Vector3(pitch, 0, 0)))
	var ql := Quaternion(Basis.from_euler(Vector3(-0.45, 0.75, 0)))
	var a := smoothstep(0.0, 1.0, aim_t)
	gun.transform = Transform3D(Basis(ql.slerp(qa, a)), low.lerp(high, a))
	if swap_t > 0.0: # troca de arma: sobe da altura do cinto
		var dip := swap_t * swap_t
		gun.transform = gun.transform * Transform3D(Basis(Vector3.RIGHT, -0.9 * dip), Vector3.ZERO)
		gun.position += Vector3(0.02, -0.30 * dip, 0.08 * dip)
	_pose_trunk(pitch * a)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		_pose_arm(i, tt * shoulders[i], Vector3(sx * 0.6, -1.0, 0.25))


# --- pose do esqueleto -------------------------------------------------------------

## Rotação que leva o par de direções (a0, b0) ao par (a, b).
static func _turn(a0: Vector3, b0: Vector3, a: Vector3, b: Vector3) -> Basis:
	return _frame(a, b) * _frame(a0, b0).transposed()


static func _frame(a: Vector3, b: Vector3) -> Basis:
	var x := a.normalized()
	var z := x.cross(b).normalized()
	return Basis(x, z.cross(x), z)


## Aplica a um osso uma rotação dada no espaço do personagem, a partir do repouso.
func _set_bone(bone: String, turn: Basis, at: Vector3) -> void:
	var rest: Array = _rest[bone]
	sk.set_bone_global_pose(rest[0], Transform3D(_spin.transposed() * turn * _spin * rest[1].basis, _to_sk * at))


func _pose_trunk(look_pitch: float) -> void:
	var base := Vector3(0, pivot, 0)
	_set_bone("Hips", torso.transform.basis, torso.transform * (_at("Hips") - base))
	# a cabeça compensa a inclinação do tronco e olha para onde se mira
	var neck: Vector3 = torso.transform * (_at("Head") - base)
	var look := Basis.from_euler(Vector3(look_pitch * 0.8 - 0.04, 0, -0.10 * aim_t))
	_set_bone("Head", look, neck)
	head_gear.transform = Transform3D(look, neck) * Transform3D(Basis.IDENTITY, _at("Head") - base).affine_inverse()


func _pose_leg(i: int, hip: Vector3, knee: Vector3, ankle: Vector3, pole: Vector3, tilt: float) -> void:
	var n: String = ["Left", "Right"][i]
	var u := (knee - hip).normalized()
	var v := (ankle - knee).normalized()
	var axis := u.cross(-pole).normalized()
	var u0 := _at(n + "Leg") - _at(n + "UpLeg")
	var v0 := _at(n + "Foot") - _at(n + "Leg")
	_set_bone(n + "UpLeg", _turn(u0, u0.cross(Vector3.BACK), u, axis), hip)
	_set_bone(n + "Leg", _turn(v0, v0.cross(Vector3.BACK), v, axis), knee)
	_set_bone(n + "Foot", Basis(Vector3.RIGHT, tilt), ankle)


func _pose_arm(i: int, sh: Vector3, pole: Vector3) -> void:
	var n: String = ["Left", "Right"][i]
	# palma e dedos: a direita fecha no punho, a esquerda apoia o guarda-mão por baixo
	var g := gun.transform
	var fingers := g.basis * (Vector3(0.75, 0.15, -0.65) if i == 0 else Vector3(-0.12, -0.25, -0.96)).normalized()
	var palm := g.basis * (Vector3(0.1, 1, 0) if i == 0 else Vector3(-1, 0, 0.1)).normalized()
	var grip: Vector3 = g * (foregrip if i == 0 else Vector3(0.018, -0.07, 0.03))
	var target := grip - fingers * 0.085 - palm * 0.028
	var e := _joint(sh, target, len_arm[0], len_arm[1], pole)
	var wrist := e + (target - e).limit_length(len_arm[1])
	var u := (e - sh).normalized()
	var v := (wrist - e).normalized()
	var axis := u.cross(-pole).normalized()
	if u.cross(v).length() > 0.08:
		axis = u.cross(v).normalized()
	var u0 := _at(n + "ForeArm") - _at(n + "Arm")
	var v0 := _at(n + "Hand") - _at(n + "ForeArm")
	var f0 := _at(n + "HandMiddle1") - _at(n + "Hand")
	_set_bone(n + "Arm", _turn(u0, u0.cross(Vector3.FORWARD), u, axis), sh)
	# o antebraço acompanha metade do giro da mão, para o pulso não torcer
	var fore := _turn(v0, v0.cross(Vector3.FORWARD), v, axis)
	var hand := _turn(f0, Vector3.DOWN, fingers, palm)
	var p0 := fore * Vector3.DOWN
	var p1 := hand * Vector3.DOWN
	p0 = (p0 - v * p0.dot(v)).normalized()
	p1 = (p1 - v * p1.dot(v)).normalized()
	_set_bone(n + "ForeArm", Basis(v, p0.signed_angle_to(p1, v) * 0.55) * fore, e)
	_set_bone(n + "Hand", hand, wrist)


## Articulação de dois ossos: devolve a posição do joelho ou cotovelo.
static func _joint(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a
	var dist := clampf(d.length(), 0.05, l1 + l2 - 0.001)
	var n := d.normalized()
	var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	return a + n * x + (pole - n * pole.dot(n)).normalized() * sqrt(maxf(0.0, l1 * l1 - x * x))


# --- construção das malhas -------------------------------------------------------

func _add(n: MeshInstance3D, mesh: PrimitiveMesh, m: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> void:
	if not _parts.has(n):
		_parts[n] = {}
	if not _parts[n].has(m):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_parts[n][m] = st
	_parts[n][m].append_from(mesh, 0, Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos))


## Junta as peças em uma malha só, com uma superfície por material.
func _bake(n: MeshInstance3D) -> void:
	var out := ArrayMesh.new()
	for m: Material in _parts[n]:
		var st: SurfaceTool = _parts[n][m]
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, m)
	n.mesh = out
	_parts.erase(n)


static func _m(c: Color, rough := 0.85) -> StandardMaterial3D:
	var key := c.to_html() + str(rough)
	if not _mat_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mat_cache[key] = m
	return _mat_cache[key]


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float, sides := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c
