class_name Rig
extends Node3D
## Personagem com esqueleto (models/corpo_*.glb) e animação procedural.

## Altura em metros de cada corpo.
const HEIGHTS := {"batedora": 1.72, "lider": 1.86, "pesado": 1.92, "inimigo": 1.84,
	"aventureiro": 1.80, "barbudo": 1.84, "camuflado": 1.86, "colono": 1.78, "jaqueta": 1.84, "pistoleiro": 1.92,
	"rua": 1.80, "russo": 1.84, "sobrevivente": 1.82, "vanguarda": 1.90, "veterano": 1.86,
	"guarnicao": 1.78, "capitao": 1.86, "escolta": 1.88, "digital": 1.86}
## Todas as aparências de inimigo que existem; o tema escolhe as dele na chave "foes".
const FOES := ["inimigo", "aventureiro", "barbudo", "camuflado", "colono", "jaqueta", "pistoleiro", "rua", "russo", "sobrevivente", "vanguarda", "veterano", "escolta", "digital"]
## Altura dos olhos sobre a altura total, para quem usa chapéu ou é calvo; os outros, 0,932.
const EYES := {"pesado": 0.950, "pistoleiro": 0.900, "russo": 0.917, "capitao": 0.900, "escolta": 0.912, "digital": 0.900}
const BONE := "mixamorig_"
## Do eixo do corpo até a frente do colete, mais a grossura do braço: o pulso não passa daí.
## As medidas saem de models/fontes/personagens/preparar.py.
const FRONT := {"batedora": 0.24, "lider": 0.29, "pesado": 0.45, "inimigo": 0.275,
	"aventureiro": 0.18, "barbudo": 0.275, "camuflado": 0.28, "colono": 0.28, "jaqueta": 0.225, "pistoleiro": 0.20,
	"rua": 0.18, "russo": 0.30, "sobrevivente": 0.305, "vanguarda": 0.245, "veterano": 0.27,
	"guarnicao": 0.19, "capitao": 0.28, "escolta": 0.27, "digital": 0.32}
## Quanto os cotovelos abrem para os lados quando as mãos estão na arma.
const ELBOWS := {"batedora": 0.85, "lider": 1.05, "pesado": 1.80, "digital": 1.75} ## os outros, 1,05

static var _mat_cache := {}
static var _mesh_cache := {}

var kind := ""
var wide := 1.0
var torso: Node3D
var gun: Node3D
var muzzle := Vector3(0, 0.05, -0.6)
var foregrip := Vector3(0, -0.02, -0.26)
var slide := 0.0 ## quanto a mão esquerda recuou do lugar ideal, para quem tem braço curto
var gun_mesh: MeshInstance3D
var port := Vector3.ZERO
var shell := "rifle"
var reach := 0.29
var fire_size := 0.3
var duo: Carry ## a outra arma no corpo; só a equipe leva duas
var _short := 0.0 ## 1 com pistola na mão: muda a base e o pescoço
var phase := 0.0
var footfall := false ## um pé acabou de tocar o chão; quem toca o som apaga
var crouch_t := 0.0
var kneel_t := 0.0
var leg_yaw := 0.0
var hip_drop := 0.0
var eye := Vector3.ZERO ## olho direito, no espaço do personagem
var sight := 0.1 ## altura da mira acima do punho
var lift := 0.0 ## coronha mais baixa que o normal: a arma sobe até o rosto
var _clock := 0.0
var aim_t := 0.0
var rag: Ragdoll ## corpo caído; nulo de pé
var push := Vector3.ZERO ## empurrão do último tiro, no mundo
var limp := 0.0 ## 1 apaga na hora, 0 ainda resiste um instante
var carry := Vector3.ZERO ## velocidade que tinha ao cair
var hit_t := 0.0 ## reação ao tiro que não derruba
var hit_dir := Vector3.ZERO
var rise_t := 0.0 ## levantando depois de reanimado
var gaze := Vector2.ZERO ## para onde olha sem mirar: giro e inclinação da cabeça
var _gaze := Vector2.ZERO
var _joints := PackedVector3Array() ## articulações da última pose, no espaço do personagem
var _snap := {} ## pose guardada para passar de uma postura a outra
var _snap_t := 0.0
var _turns := {} ## giro de cada osso na última pose
var _limb := {} ## giro de cada parte em relação à anterior no instante da queda
var _vel := Vector3.ZERO
var _acc := Vector3.ZERO
var _plant: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## pés parados, no mundo
var _plant_yaw: Array[float] = [0.0, 0.0]
var _stepping := -1
var _step_t := 0.0
var _step_from := Vector3.ZERO
var _step_yaw := 0.0
var recoil := 0.0 ## quanto a arma está recuada agora, em metros
var _kick := 0.0 ## coice: uma mola que empurra arma, ombro e cabeça; 1 é o pico de um tiro de fuzil
var _kick_v := 0.0
var _kick_side := 0.0
var _load := 0.0 ## rajada: o corpo se joga à frente para segurar a arma
var _tuck := 0.0 ## arma colada ao peito, da corrida
var _brake := 0.0 ## freando: o quadril afunda
var raised := 0.0 ## arma erguida de través no peito, com as duas mãos: dentro d'água e no arsenal
var on_guard := false ## recarregando ou em alerta: duas mãos na arma, cano baixo
var ready_t := 0.0
var model := ""
var reload_u := -1.0 ## andamento da recarga, de 0 a 1; -1 = não está recarregando
var reload_dry := false ## acabou a última bala: precisa puxar o ferrolho
var reload_missing := 0
var reload: Reload
var _trigger := -1.0
var _fist := -1.0 ## mão esquerda: 0 na arma, 1 livre e fechada
var _parts := {}
var stoop := 0.0 ## curvado debaixo do rotor
var ride := {} ## sentado: onde vão quadril, pés e mãos (ver Vehicle.pose e Heli.pose)
var _snap_len := 0.9 ## segundos para passar de uma pose guardada à atual
# medidas tiradas do esqueleto, em metros
var pivot := 0.93
var ankle_h := 0.11
var len_leg := [0.44, 0.44]
var len_arm := [0.30, 0.28]
var hips: Array[Vector3] = []
var shoulders: Array[Vector3] = []
var square := 0.0 ## giro que deixa os dois ombros de frente: há modelo com um mais atrás que o outro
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
	reload = Reload.new(self)
	_build_body(k)
	duo = Carry.new(self)


## Corpo com esqueleto: mede os ossos e fecha as mãos.
func _build_body(k: String) -> void:
	body = (load("res://models/corpo_%s.glb" % k) as PackedScene).instantiate()
	add_child(body)
	sk = body.find_children("*", "Skeleton3D", true, false)[0]
	var mesh: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 1.0
	if mesh.mesh.surface_get_material(0) is StandardMaterial3D: # o arquivo é um só: troca na primeira vez
		var was: StandardMaterial3D = mesh.mesh.surface_get_material(0)
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/corpo.gdshader")
		mat.set_shader_parameter("skin", was.albedo_texture)
		if was.normal_texture:
			mat.set_shader_parameter("bump", was.normal_texture)
		mesh.mesh.surface_set_material(0, mat)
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
	square = clampf(atan2(shoulders[0].z - shoulders[1].z, shoulders[1].x - shoulders[0].x), -0.05, 0.35)
	len_leg = [_at("LeftUpLeg").distance_to(_at("LeftLeg")), _at("LeftLeg").distance_to(_at("LeftFoot"))]
	len_arm = [_at("LeftArm").distance_to(_at("LeftForeArm")), _at("LeftForeArm").distance_to(_at("LeftHand"))]
	head_gear = Node3D.new()
	add_child(head_gear)
	_close_hands(false)


## Fecha os dedos em volta da arma. Na pistola a mão esquerda abraça a direita, e os dois
## polegares apontam para o alvo.
func _close_hands(sidearm: bool) -> void:
	for side: String in ["Left", "Right"]:
		var out: Vector3 = _rest[side + "HandMiddle1"][1].origin - _rest[side + "Hand"][1].origin
		var axis := out.cross(Vector3.DOWN).normalized()
		for f: String in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			var bend := [55.0, 60.0, 35.0] if side == "Left" else [70.0, 75.0, 40.0]
			if sidearm and side == "Left":
				bend = [48.0, 58.0, 30.0]
			if not _rest.has(side + "HandIndex1"): # quatro dedos juntos, já meio fechados
				bend = [35.0, 40.0, 25.0]
			if f == "Thumb":
				bend = [6.0, 10.0, 8.0] if sidearm else [10.0, 25.0, 25.0]
			if f == "Index" and side == "Right":
				continue # esse muda o tempo todo: _trigger_finger
			var ahead := Basis.IDENTITY
			if f == "Thumb" and sidearm and _rest.has(side + "HandThumb3"): # estica o polegar para a frente
				var now: Vector3 = _rest[side + "HandThumb3"][1].origin - _rest[side + "HandThumb1"][1].origin
				ahead = Basis(Quaternion.IDENTITY.slerp(Quaternion(now.normalized(), out.normalized()), 0.6))
			for j in 3:
				_curl(side + "Hand" + f + str(j + 1), (ahead if j == 0 else Basis.IDENTITY) * Basis(axis, deg_to_rad(bend[j])))
	_trigger = -1.0
	_fist = -1.0
	_trigger_finger(aim_t)


func _curl(bone: String, turn: Basis) -> void:
	if not _rest.has(bone):
		return
	var b: Array = _rest[bone]
	var parent: Transform3D = sk.get_bone_global_rest(sk.get_bone_parent(b[0]))
	sk.set_bone_pose_rotation(b[0], (parent.basis.inverse() * turn * b[1].basis).get_rotation_quaternion())


## Indicador direito: esticado ao longo da armação, e só entra no gatilho ao mirar.
func _trigger_finger(k: float) -> void:
	if absf(k - _trigger) < 0.02:
		return
	_trigger = k
	var out: Vector3 = _rest["RightHandMiddle1"][1].origin - _rest["RightHand"][1].origin
	var axis := out.cross(Vector3.DOWN).normalized()
	for j in 3:
		_curl("RightHandIndex" + str(j + 1), Basis(axis, deg_to_rad(lerpf([14.0, 18.0, 10.0][j], [25.0, 45.0, 25.0][j], k))))


## Punho fechado em volta de uma corda ou de um batente.
func _clench(side: String) -> void:
	var out: Vector3 = _rest[side + "HandMiddle1"][1].origin - _rest[side + "Hand"][1].origin
	var axis := out.cross(Vector3.DOWN).normalized()
	var bend := [72.0, 88.0, 52.0] if _rest.has(side + "HandIndex1") else [66.0, 84.0, 50.0]
	for f: String in ["Index", "Middle", "Ring", "Pinky"]:
		for j in 3:
			_curl(side + "Hand" + f + str(j + 1), Basis(axis, deg_to_rad(bend[j])))


## Mão esquerda solta: dedos dobrados, como quem corre, em vez da palma aberta de quem segura a arma.
func _free_hand(k: float) -> void:
	if absf(k - _fist) < 0.08:
		return
	_fist = k
	var out: Vector3 = _rest["LeftHandMiddle1"][1].origin - _rest["LeftHand"][1].origin
	var axis := out.cross(Vector3.DOWN).normalized()
	var whole := _rest.has("LeftHandIndex1")
	for f: String in ["Index", "Middle", "Ring", "Pinky"]:
		for j in 3:
			var held: float = ([55.0, 60.0, 35.0] if whole else [35.0, 40.0, 25.0])[j]
			_curl("LeftHand" + f + str(j + 1), Basis(axis, deg_to_rad(lerpf(held, ([68.0, 82.0, 45.0] if whole else [62.0, 78.0, 45.0])[j], k))))


## Posição de um osso em repouso, no espaço do personagem.
func _at(bone: String) -> Vector3:
	return _pos[bone]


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
	# madeiras dos fuzis: a mesma textura em três tons
	"madeira": [0.55, 0.00, 4.0, Color(0.66, 0.33, 0.17), "madeira"],
	"madeira_clara": [0.62, 0.00, 4.0, Color(0.74, 0.52, 0.31), "madeira"],
	"madeira_escura": [0.50, 0.00, 4.0, Color(0.36, 0.21, 0.16), "madeira"],
}


## Cada arma: ponta do cano, apoio da mão esquerda, saída da cápsula, tipo de
## cápsula, distância do corpo ao mirar, tamanho do clarão (mínimo com silenciador)
## e altura da mira acima do punho.
const WEAPONS := {
	"carabina": {"muzzle": Vector3(0, 0.044, -0.545), "foregrip": Vector3(0, 0.008, -0.19), "port": Vector3(0.022, 0.046, -0.06), "shell": "rifle", "reach": 0.29, "flash": 0.26, "sight": 0.105},
	"fuzil": {"muzzle": Vector3(0, 0.045, -0.69), "foregrip": Vector3(0, 0.012, -0.19), "port": Vector3(0.022, 0.047, -0.06), "shell": "rifle", "reach": 0.29, "flash": 0.3, "sight": 0.115},
	"metralhadora": {"muzzle": Vector3(0, 0.054, -0.6), "foregrip": Vector3(0, 0.008, -0.235), "port": Vector3(0.03, 0.04, -0.12), "shell": "rifle", "reach": 0.29, "flash": 0.36, "sight": 0.115},
	"carabina_furtiva": {"muzzle": Vector3(0, 0.05, -0.615), "foregrip": Vector3(0, 0.0, -0.17), "port": Vector3(0.026, 0.046, -0.105), "shell": "rifle", "reach": 0.29, "flash": 0.07, "sight": 0.155},
	"fuzil_inimigo": {"muzzle": Vector3(0, 0.05, -0.62), "foregrip": Vector3(0, 0.018, -0.18), "port": Vector3(0.024, 0.05, -0.054), "shell": "rifle", "reach": 0.29, "flash": 0.3, "sight": 0.115},
	"revolver": {"muzzle": Vector3(0, 0.036, -0.24), "foregrip": Vector3(-0.012, -0.05, -0.015), "port": Vector3(0.0, 0.03, -0.06), "shell": "", "reach": 0.42, "flash": 0.32, "sight": 0.06},
	"pistola": {"muzzle": Vector3(0, 0.052, -0.155), "foregrip": Vector3(-0.012, -0.05, -0.02), "port": Vector3(0.014, 0.056, -0.06), "shell": "pistola", "reach": 0.42, "flash": 0.18, "sight": 0.075},
	"pistola_silenciada": {"muzzle": Vector3(0, 0.052, -0.295), "foregrip": Vector3(-0.012, -0.05, -0.02), "port": Vector3(0.014, 0.056, -0.06), "shell": "pistola", "reach": 0.42, "flash": 0.05, "sight": 0.075},
	"ak47": {"muzzle": Vector3(0, 0.034, -0.582), "foregrip": Vector3(0, 0.004, -0.27), "port": Vector3(0.022, 0.052, -0.13), "shell": "rifle", "reach": 0.29, "flash": 0.33, "sight": 0.092},
	"akm": {"muzzle": Vector3(0, 0.034, -0.6), "foregrip": Vector3(0, 0.004, -0.27), "port": Vector3(0.022, 0.052, -0.13), "shell": "rifle", "reach": 0.29, "flash": 0.32, "sight": 0.092},
	"ak74": {"muzzle": Vector3(0, 0.034, -0.644), "foregrip": Vector3(0, 0.004, -0.27), "port": Vector3(0.022, 0.052, -0.13), "shell": "rifle", "reach": 0.29, "flash": 0.24, "sight": 0.092},
	"ak105": {"muzzle": Vector3(0, 0.034, -0.528), "foregrip": Vector3(0, 0.004, -0.27), "port": Vector3(0.022, 0.052, -0.13), "shell": "rifle", "reach": 0.29, "flash": 0.36, "sight": 0.092},
	"galil": {"muzzle": Vector3(0, 0.028, -0.657), "foregrip": Vector3(0, -0.008, -0.265), "port": Vector3(0.022, 0.052, -0.13), "shell": "rifle", "reach": 0.31, "flash": 0.27, "sight": 0.098},
	"hk33": {"muzzle": Vector3(0, 0.035, -0.612), "foregrip": Vector3(0, 0.006, -0.25), "port": Vector3(0.022, 0.058, -0.13), "shell": "rifle", "reach": 0.29, "flash": 0.28, "sight": 0.095},
	"sig550": {"muzzle": Vector3(0, 0.028, -0.698), "foregrip": Vector3(0, -0.004, -0.255), "port": Vector3(0.022, 0.056, -0.12), "shell": "rifle", "reach": 0.29, "flash": 0.25, "sight": 0.095},
	"type81": {"muzzle": Vector3(0, 0.048, -0.645), "foregrip": Vector3(0, 0.006, -0.285), "port": Vector3(0.022, 0.05, -0.143), "shell": "rifle", "reach": 0.29, "flash": 0.29, "sight": 0.098},
	"fal": {"muzzle": Vector3(0, 0.04, -0.747), "foregrip": Vector3(0, 0.012, -0.275), "port": Vector3(0.022, 0.054, -0.108), "shell": "rifle", "reach": 0.325, "flash": 0.36, "sight": 0.096},
	"g3": {"muzzle": Vector3(0, 0.04, -0.684), "foregrip": Vector3(0, 0.014, -0.275), "port": Vector3(0.022, 0.062, -0.134), "shell": "rifle", "reach": 0.32, "flash": 0.36, "sight": 0.098},
	"m14": {"muzzle": Vector3(0, 0.017, -0.835), "foregrip": Vector3(0, -0.032, -0.26), "port": Vector3(0.022, 0.03, -0.13), "shell": "rifle", "reach": 0.29, "flash": 0.36, "sight": 0.054, "lift": 0.042},
	"sks": {"muzzle": Vector3(0, 0.02, -0.743), "foregrip": Vector3(0, -0.03, -0.275), "port": Vector3(0.022, 0.032, -0.17), "shell": "rifle", "reach": 0.29, "flash": 0.33, "sight": 0.055, "lift": 0.042},
	"mp5": {"muzzle": Vector3(0, 0.05, -0.36), "foregrip": Vector3(0, 0.018, -0.23), "port": Vector3(0.022, 0.062, -0.09), "shell": "pistola", "reach": 0.31, "flash": 0.18, "sight": 0.1},
	"uzi": {"muzzle": Vector3(0, 0.032, -0.275), "foregrip": Vector3(0, -0.006, -0.12), "port": Vector3(0.024, 0.048, -0.028), "shell": "pistola", "reach": 0.355, "flash": 0.19, "sight": 0.08},
	"beretta92": {"muzzle": Vector3(0, 0.042, -0.162), "foregrip": Vector3(-0.012, -0.05, -0.012), "port": Vector3(0.012, 0.05, -0.05), "shell": "pistola", "reach": 0.42, "flash": 0.18, "sight": 0.055},
	"m1911": {"muzzle": Vector3(0, 0.046, -0.16), "foregrip": Vector3(-0.012, -0.05, -0.014), "port": Vector3(0.013, 0.05, -0.066), "shell": "pistola", "reach": 0.42, "flash": 0.24, "sight": 0.062},
	"glock": {"muzzle": Vector3(0, 0.037, -0.13), "foregrip": Vector3(-0.012, -0.05, -0.012), "port": Vector3(0.014, 0.042, -0.042), "shell": "pistola", "reach": 0.42, "flash": 0.18, "sight": 0.052},
	"tt33": {"muzzle": Vector3(0, 0.038, -0.139), "foregrip": Vector3(-0.012, -0.05, -0.008), "port": Vector3(0.013, 0.041, -0.044), "shell": "pistola", "reach": 0.42, "flash": 0.22, "sight": 0.052},
	# modelos do Meshy, postos em escala por models/fontes/cenario/objeto.py
	"mk18": {"muzzle": Vector3(0, 0.045, -0.495), "foregrip": Vector3(0, 0.004, -0.200), "port": Vector3(0.022, 0.046, -0.07), "shell": "rifle", "reach": 0.265, "flash": 0.36, "sight": 0.092},
	"m4": {"muzzle": Vector3(0, 0.045, -0.572), "foregrip": Vector3(0, 0.006, -0.235), "port": Vector3(0.022, 0.050, -0.08), "shell": "rifle", "reach": 0.265, "flash": 0.30, "sight": 0.100},
	"m16": {"muzzle": Vector3(0, 0.045, -0.728), "foregrip": Vector3(0, 0.004, -0.275), "port": Vector3(0.022, 0.048, -0.07), "shell": "rifle", "reach": 0.26, "flash": 0.30, "sight": 0.115},
	"spas12": {"muzzle": Vector3(0, 0.065, -0.728), "foregrip": Vector3(0, -0.006, -0.335), "port": Vector3(0.024, 0.070, -0.13), "shell": "cartucho", "reach": 0.23, "flash": 0.5, "sight": 0.092},
	"mossberg": {"muzzle": Vector3(0, 0.039, -0.600), "foregrip": Vector3(0, -0.020, -0.305), "port": Vector3(0.022, 0.034, -0.12), "shell": "cartucho", "reach": 0.285, "flash": 0.5, "sight": 0.066, "lift": 0.032},
	"remington": {"muzzle": Vector3(0, 0.043, -0.670), "foregrip": Vector3(0, -0.012, -0.325), "port": Vector3(0.022, 0.040, -0.12), "shell": "cartucho", "reach": 0.27, "flash": 0.5, "sight": 0.068, "lift": 0.032},
	"escopeta": {"muzzle": Vector3(0, 0.05, -0.565), "foregrip": Vector3(0, 0.0, -0.24), "port": Vector3(0.022, 0.046, -0.07), "shell": "cartucho", "reach": 0.29, "flash": 0.5, "sight": 0.085},
}


## Põe uma arma nas mãos; `quick` pula o gesto da troca. `other` é a que fica no corpo, e
## `is_side` diz se a das mãos é a secundária.
func set_weapon(model: String, quick := false, other := "", is_side := false) -> void:
	reload.stop()
	if other != "":
		duo.set_pair(model, other, is_side, quick)
	self.model = model
	var w: Dictionary = WEAPONS[model]
	gun_mesh.mesh = _merged(model, [[model, Vector3.ZERO, Vector3.ZERO]])
	muzzle = w.muzzle
	foregrip = w.foregrip
	port = w.port
	shell = w.shell
	reach = w.reach
	fire_size = w.flash
	sight = w.sight
	lift = w.get("lift", 0.0)
	if duo.u < 0.0:
		_close_hands(reach > 0.4)
	if quick:
		_short = 1.0 if reach > 0.4 else 0.0


## Civil: sem arma e sem a braçadeira vermelha dos inimigos.
func unarm() -> void:
	gun.visible = false
	(body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).set_instance_shader_parameter("civil", 1.0)


## Molha a roupa até `high` metros acima dos pés.
func soak(high: float) -> void:
	(body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).set_instance_shader_parameter("soaked", high)


## Um tiro saiu. `power` é a força do coice; 1 é a de um fuzil comum.
func shot(power := 1.0) -> void:
	_kick_v += 42.0 * power
	_kick_side = randf_range(-1.0, 1.0)
	_load = minf(1.0, _load + 0.22)


## Mola amortecida, em passos curtos para não explodir quando o esqueleto é atualizado raramente.
func _spring(delta: float) -> void:
	var n := ceili(delta / 0.008)
	for i in n:
		var h := delta / n
		_kick_v += (-430.0 * _kick - 27.0 * _kick_v) * h
		_kick += _kick_v * h
	_kick = clampf(_kick, -0.5, 2.6)
	_load = move_toward(_load, 0.0, delta * 0.9)
	recoil = 0.034 * _kick


## Distância de um ciclo (dois passos) e parte dele com cada pé no chão. Correndo, a passada
## alonga em vez de acelerar, e entre um pé e outro o corpo fica no ar.
static func stride(speed: float) -> float:
	return 0.55 + 0.385 * speed + 0.045 * pow(maxf(0.0, speed - 2.4), 2.0)


static func duty_at(speed: float) -> float:
	return lerpf(0.6, 0.28, clampf((speed - 2.0) / 4.1, 0.0, 1.0))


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
## `keep` escolhe as peças pelo nome; `inside`, os triângulos pelo centro.
static func _merged(id: String, models: Array, keep := Callable(), inside := Callable()) -> ArrayMesh:
	if _mesh_cache.has(id):
		return _mesh_cache[id]
	var tools := {}
	var mats := {}
	for item: Array in models:
		var place := Transform3D(Basis.from_euler(item[2]), item[1])
		var root: Node = (load("res://models/%s.glb" % item[0]) as PackedScene).instantiate()
		for n: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if keep.is_valid() and not keep.call(String(n.name)):
				continue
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
				tools[key].append_from(_only(n.mesh, i, inside) if inside.is_valid() else n.mesh, 0 if inside.is_valid() else i, place * xf)
		root.free()
	if tools.is_empty():
		_mesh_cache[id] = null
		return null
	var im := ImporterMesh.new()
	for key: String in tools:
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, tools[key].commit_to_arrays(), [], {}, mats[key])
	if not keep.is_valid(): # versões mais leves para longe; peças soltas só aparecem na recarga
		im.generate_lods(25.0, 60.0, [])
	_mesh_cache[id] = im.get_mesh()
	return _mesh_cache[id]


## Parte de uma arma: só as peças que `keep` aceita; nulo se não sobrar nenhuma.
static func merged_part(id: String, part: String, keep: Callable, inside := Callable()) -> ArrayMesh:
	return _merged(id + "/" + part, [[id, Vector3.ZERO, Vector3.ZERO]], keep, inside)


## Os triângulos de uma superfície cujo centro `inside` aceita.
static func _only(mesh: Mesh, surface: int, inside: Callable) -> ArrayMesh:
	var a := mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if inside.call((v[ix[t]] + v[ix[t + 1]] + v[ix[t + 2]]) / 3.0):
			out.append_array([ix[t], ix[t + 1], ix[t + 2]])
	a[Mesh.ARRAY_INDEX] = out
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func _textured(id: String) -> StandardMaterial3D:
	var key := "tex_" + id
	if not _mat_cache.has(key):
		var t: Array = TEXTURES[id]
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/texturas/%s.png" % (t[4] if t.size() > 4 else id))
		m.albedo_color = t[3]
		m.roughness = t[0]
		m.metallic = t[1]
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * t[2]
		_mat_cache[key] = m
	return _mat_cache[key]


func muzzle_pos() -> Vector3:
	return gun.global_transform * muzzle


## Direção dos dedos e da palma direita no punho da arma.
const GRIP_F := Vector3(-0.12, -0.25, -0.96)
const GRIP_P := Vector3(-1, 0, 0.1)


## Na pistola a mão fica quase reta com o antebraço; no fuzil, cai um pouco.
static func grip_fingers(sidearm: bool) -> Vector3:
	return (Vector3(-0.12, -0.06, -0.99) if sidearm else GRIP_F).normalized()


## Pulso direito no espaço da arma. Na pistola a mão vai o mais alto possível no cabo.
func _wrist_in_gun(sidearm: bool) -> Vector3:
	return Vector3(0.018, -0.034 if sidearm else -0.06, 0.03) - grip_fingers(sidearm) * 0.085 - GRIP_P.normalized() * 0.028


func _vel_local() -> Vector3:
	return global_basis.inverse() * _vel


## vel_local: velocidade no espaço do personagem; pitch: inclinação da mira.
func update(delta: float, vel_local: Vector3, crouch: bool, aiming: bool, pitch: float, fallen: bool) -> void:
	if fallen:
		reload.stop()
		duo.finish()
		_fall(delta)
		duo.settle()
		return
	if rag: # reanimado: passa pelo joelho no chão antes de ficar em pé
		_save_pose()
		_snap_t = 1.0
		_snap_len = 0.9
		rise_t = 1.0
		rag = null
		crouch_t = 1.0
		kneel_t = 1.0
	if ride:
		_sit(delta)
		return
	rise_t = move_toward(rise_t, 0.0, delta / 1.3)
	if rise_t > 0.35:
		crouch = true
		aiming = false
		vel_local = Vector3.ZERO
	if reload_u >= 0.0:
		if not reload.on:
			reload.start(model, reload_dry, reload_missing)
			ready_t = maxf(ready_t, aim_t) # quem estava mirando não larga a arma
		reload.advance(reload_u)
		aiming = aiming and reload_u > reload.done_at # a mão ainda volta e a arma já vai ao ombro
	elif reload.on:
		reload.stop()
	reload.weight = move_toward(reload.weight, 1.0 if reload.on and reload_u < reload.done_at else 0.0, delta * 5.0)
	var speed := Vector2(vel_local.x, vel_local.z).length()
	crouch_t = move_toward(lerpf(crouch_t, 1.0 if crouch else 0.0, 1.0 - exp(-delta * 6.5)), 1.0 if crouch else 0.0, delta * 0.4)
	# a arma sobe em um quarto de segundo, mais depressa se já está atirando, e desce sem pressa
	aim_t = move_toward(aim_t, 1.0 if aiming else 0.0, delta * ((9.0 if _load > 0.0 else 4.2) if aiming else 2.8))
	hit_t = move_toward(hit_t, 0.0, delta * 3.2)
	_spring(delta)
	_short = move_toward(_short, 1.0 if reach > 0.4 else 0.0, delta * 3.0)
	_clock += delta
	var moving := clampf(speed / 0.9, 0.0, 1.0)
	var a := smoothstep(0.0, 1.0, aim_t)
	# em etapas: a mão esquerda chega primeiro ao guarda-mão, a arma sobe e só então o rosto encosta
	var grab := smoothstep(0.15, 0.60, aim_t)
	var cheek := smoothstep(0.35, 1.0, aim_t)
	var run := clampf((speed - 2.6) / 2.4, 0.0, 1.0) * (1.0 - 0.7 * a) # acima do passo, já é trote
	ready_t = move_toward(ready_t, 1.0 if on_guard else 0.0, delta * 4.5)
	var b := smoothstep(0.0, 1.0, ready_t)
	kneel_t = move_toward(kneel_t, 1.0 if crouch and speed < 0.3 else 0.0, delta * 3.5)
	var kneel := smoothstep(0.0, 1.0, kneel_t)

	# o corpo se inclina para arrancar, pende para trás ao frear e para dentro da curva
	var vel := global_basis * vel_local
	if delta > 0.0:
		_acc = _acc.lerp(((vel - _vel) / delta).limit_length(26.0), 1.0 - exp(-delta * 9.0))
	_vel = vel
	var acc := global_basis.inverse() * _acc

	# pernas viradas para onde se anda, tronco para onde se mira; para trás, anda de ré
	var dir := Vector3(vel_local.x, 0, vel_local.z) / maxf(speed, 0.001)
	var heading := atan2(-dir.x, -dir.z) if speed > 0.3 else 0.0
	if absf(heading) > 1.9:
		heading = wrapf(heading + PI, -PI, PI)
	var slowing := clampf(-acc.dot(dir) / 13.0, 0.0, 1.0) if speed > 0.15 else 0.0
	_brake = lerpf(_brake, slowing, 1.0 - exp(-delta * (12.0 if slowing > _brake else 5.0)))
	leg_yaw = lerpf(leg_yaw, clampf(heading, -1.15, 1.15), 1.0 - exp(-delta * 9.0))

	# passada: distância de um ciclo (dois passos) e parte dele com o pé no chão
	var cycle := stride(speed) * lerpf(1.0, 0.86, a) * lerpf(1.0, 0.8, crouch_t)
	var duty := duty_at(speed)
	var half := phase < 0.5
	phase = fposmod(phase + speed * delta / cycle, 1.0)
	if half != (phase < 0.5) and speed > 0.5: # um pé toca o chão em 0, o outro em meio
		footfall = true
	var feet: Array[Dictionary] = []
	for i in 2:
		feet.append(_foot(i, fposmod(phase + i * 0.5, 1.0), dir, cycle, duty, moving, run, a, kneel, delta))
	if Relief.grid: # cada pé na altura do chão debaixo dele
		for f in feet:
			var spot := global_transform * (f.ankle as Vector3)
			f.ankle.y += clampf(Ragdoll.ground(spot, true) - global_position.y, -0.3, 0.3)
	if _step_t > 0.0:
		_step_t = maxf(0.0, _step_t - delta / lerpf(0.27, 0.17, a)) # mirando, a base abre depressa
		if _step_t == 0.0:
			_stepping = -1

	# quadril: base flexionada ao mirar; nunca mais alto do que a perna de apoio alcança
	var bend := 0.02 + 0.095 * a + 0.03 * moving + 0.045 * run + 0.10 * _brake * (1.0 - crouch_t)
	var hip_y := lerpf(pivot - bend, pivot * 0.64, crouch_t)
	hip_y = lerpf(hip_y, pivot * 0.545, kneel)
	var reach_leg: float = (len_leg[0] + len_leg[1]) * 0.985
	for f in feet:
		if f.down:
			var flat := Vector2(f.ankle.x - f.side * absf(hips[0].x), f.ankle.z).length()
			hip_y = minf(hip_y, f.ankle.y + sqrt(maxf(0.05, reach_leg * reach_leg - flat * flat)) - hips[0].y)
	hip_y -= run * 0.030 * cos((phase - duty * 0.5) * 2.0 * TAU) # mais baixo com o pé no chão, mais alto no ar
	hip_drop = hip_y if _clock < 0.1 else lerpf(hip_drop, hip_y, 1.0 - exp(-delta * 22.0))
	var step := sin(phase * TAU) * moving
	var breath := sin(_clock * 1.7) * 0.006 * (1.0 - moving)
	var pack: float = PACK.get(kind, 0.0) # peso nas costas puxa o tronco para a frente
	var lean := 0.03 + (0.21 + 0.06 * _load) * a * (1.0 - lerpf(0.4, 0.75, _short) * kneel) + 0.20 * run + 0.45 * pack * moving * (1.0 - a) + 0.22 * crouch_t * (1.0 - moving * 0.2) * (1.0 - 0.75 * kneel) + breath
	lean += 0.36 * stoop * (1.0 - a) * (1.0 - kneel)
	lean -= 0.05 * moving * a * maxf(0.0, dir.z) # recuando, não se joga para a frente
	var sidearm := reach > 0.4
	var blade := lerpf(0.32, 0.12 + square, smoothstep(0.0, 1.0, _short)) # quase de frente para o alvo
	# peso: o quadril vai para cima do pé de apoio e cai um pouco do lado da perna que avança
	var over := -cos((phase - duty * 0.5) * TAU) * moving
	var shift := over * lerpf(0.026, 0.012, run) * (1.0 - 0.5 * a) + sin(_clock * 0.55) * 0.012 * (1.0 - moving) * (1.0 - a)
	var ease_a := 1.0 - 0.65 * a
	lean += clampf(-acc.z * 0.011, -0.13, 0.17) * ease_a
	var tilt := clampf(-acc.x * 0.010, -0.12, 0.12) * ease_a
	var feet_yaw: float = (feet[0].yaw + feet[1].yaw + 0.22) * 0.5 * (1.0 - moving) * (1.0 - kneel)
	var hip_yaw := leg_yaw * 0.45 * moving + clampf(feet_yaw, -0.6, 0.6) * 0.55 - cos(phase * TAU) * moving * lerpf(0.09, 0.15, run) * (1.0 - 0.6 * a)
	torso.position = Vector3(shift, hip_drop, 0.05 * crouch_t - 0.03 * a)
	torso.rotation = Vector3(-lean, cos(phase * TAU) * moving * lerpf(0.07, 0.16, run) * (1.0 - a) - blade * maxf(a, b), tilt + over * 0.018)
	if absf(_kick) > 0.01: # coice: o ombro direito vai para trás e leva o tronco junto
		torso.rotation += Vector3(0.030, -0.050, 0.0) * _kick * (0.5 if sidearm else 1.0)
		torso.position.z += 0.010 * _kick
	if hit_t > 0.0: # tranco do tiro
		var jolt := hit_t * hit_t * sin(minf(1.0, (1.0 - hit_t) * 5.0 + 0.25) * PI * 0.5)
		torso.rotation += Vector3(hit_dir.z * 0.30, hit_dir.x * 0.28, -hit_dir.x * 0.20) * jolt
		torso.position += hit_dir * 0.05 * jolt
	var tt := torso.transform
	var pelvis := Transform3D(Basis(Vector3.UP, hip_yaw) * Basis(Vector3.RIGHT, -lean * 0.4) * Basis(Vector3.BACK, tilt * 0.5 - over * 0.05), torso.position)
	if reload.on and reload_u < 0.9:
		gaze = Vector2(0.12, -0.42) # olha para o que as mãos fazem
		if reload.style in ["pente", "pistola"]: # rosto no alvo; só um relance quando o carregador entra
			gaze = Vector2(0.06, -0.34 if absf(reload_u - reload._seat) < 0.11 else -0.10)
	_gaze = _gaze.lerp(gaze, 1.0 - exp(-delta * 5.5))
	_pose_trunk(pelvis, pitch * a + 0.012 * _kick, cheek, smoothstep(0.0, 1.0, _short))
	var legs := PackedVector3Array()
	for i in 2:
		var f: Dictionary = feet[i]
		var hip := pelvis * hips[i]
		var pole := Vector3(f.side * 0.16, 0.1, -1).rotated(Vector3.UP, f.yaw)
		if i == 1: # joelho direito no chão
			pole = pole.lerp(Vector3(0.12, -1, -0.25), kneel)
		var k := _joint(hip, f.ankle, len_leg[0], len_leg[1], pole)
		var ankle: Vector3 = k + (f.ankle - k).limit_length(len_leg[1])
		_pose_leg(i, hip, k, ankle, pole, Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, f.tilt))
		legs.append_array([hip, k, ankle])

	# arma ao mirar: coronha no ombro e luneta na altura do olho
	var sway := Vector3(step * 0.004, sin(phase * TAU * 2.0) * 0.003 * moving, 0)
	var high := Vector3(eye.x, eye.y - sight, torso.position.z - 0.045 - reach + recoil) + sway
	var wrist_at := _wrist_in_gun(sidearm)
	# com a pistola, os ombros sobem e avançam junto com os braços
	var shrug := Vector3(0.0, 0.046, -0.050) * a * smoothstep(0.0, 1.0, _short)
	var joint: Array[Vector3] = [tt * (shoulders[0] + shrug + Vector3(0.012, 0, 0) * a * _short), tt * (shoulders[1] + shrug - Vector3(0.012, 0, 0) * a * _short)]
	if sidearm: # braços quase esticados, em triângulo
		var arm_len: float = (len_arm[0] + len_arm[1]) * 0.978
		for i in 2:
			var d := high + wrist_at - joint[i]
			var z := joint[i].z - sqrt(maxf(0.01, arm_len * arm_len - d.x * d.x - d.y * d.y)) - wrist_at.z + recoil
			high.z = z if i == 0 else maxf(high.z, z)
	if not sidearm: # coronha na cavidade do ombro; a mira pode ficar um dedo abaixo do olho
		var pocket := tt * shoulders[1]
		high = Vector3(eye.x + 0.028, minf(high.y, pocket.y + 0.055 + lift), pocket.z - 0.075 - reach + recoil) + sway
	high += Vector3(0, sin(pitch) * 0.12, (1.0 - cos(pitch)) * 0.2) * a
	var rise := (0.085 if sidearm else 0.020) * _kick # o cano pula
	var aimed := Transform3D(Basis.from_euler(Vector3(pitch + rise, 0.006 * _kick * _kick_side, 0)), high)

	# sem atirar: arma na mão direita, ao lado do corpo, apontada para o chão;
	# os braços balançam ao contrário das pernas
	var swing := cos(phase * TAU) * moving
	var low := crouch_t * (1.0 - 0.25 * kneel)
	var out: float = shoulders[1].x + (0.085 if sidearm else 0.115)
	var side := Vector3(out, lerpf(lerpf(0.03, 0.13, run), 0.17, low), lerpf(lerpf(-0.03, -0.12, run), -0.17, low))
	side += Vector3(clampf(-acc.x * 0.003, -0.02, 0.04), 0, clampf(-acc.z * 0.004, -0.05, 0.05)) # a arma demora a acompanhar
	side += Vector3(0, absf(swing) * 0.012, -swing * lerpf(0.05, 0.12, run) * (1.0 - 0.6 * low))
	var drop := lerpf(lerpf(-1.0, -0.42, run), -0.42, low) # inclinação do cano
	if sidearm:
		drop = lerpf(lerpf(-1.25, -0.75, run), -0.8, low)
	var carried := tt * Transform3D(Basis.from_euler(Vector3(drop + lean - swing * 0.07 + breath, 0.07, 0)), side)

	# correndo: arma colada ao peito, coronha no ombro e cano para baixo, cruzando o corpo;
	# só a mão direita segura, e o braço esquerdo bombeia
	# ao parar, ela ainda fica um instante no peito, de onde sobe direto para o ombro
	var chest_high := smoothstep(0.12, 0.72, clampf((speed - 2.6) / 2.4, 0.0, 1.0))
	_tuck = move_toward(_tuck, chest_high, delta * (5.0 if chest_high > _tuck else (0.3 if aiming else 1.3)))
	var tuck := 0.0 if sidearm else smoothstep(0.0, 1.0, _tuck) * (1.0 - low)
	if tuck > 0.0:
		var slung := Basis.from_euler(Vector3(-0.60 + swing * 0.05, 0.42 + swing * 0.03, 0.0))
		carried = carried.interpolate_with(tt * Transform3D(slung, shoulders[1] + Vector3(0.03 if kind == "pesado" else 0.0, -0.075 + 0.012 * absf(swing), -0.095) - slung * Vector3(0, -0.02, maxf(reach, 0.28))), tuck) # arma sem coronha também fica à frente do peito

	# recarregando ou em alerta: coronha no ombro e cano baixo, com as duas mãos
	var chest := Transform3D(Basis(Vector3.RIGHT, -0.42), high + Vector3(0, -0.24 if sidearm else -0.12, 0.05))
	if not sidearm: # em guarda, a coronha continua no ombro e só o cano desce, cruzando o corpo
		var low_ready := Basis.from_euler(Vector3(-0.40, 0.16, 0))
		chest = Transform3D(low_ready, tt * (shoulders[1] + Vector3(-0.045, 0.0, -0.075)) - low_ready * Vector3(0, -0.02, reach))
	if raised > 0.0:
		var across := tt * Transform3D(Basis.from_euler(Vector3(0.52, 0.70, -0.12)), shoulders[1] + Vector3(-0.05, -0.17, -0.26))
		if sidearm:
			across = tt * Transform3D(Basis.from_euler(Vector3(0.95, 0.25, 0.0)), shoulders[1] + Vector3(-0.09, -0.06, -0.33))
		chest = chest.interpolate_with(across, raised)
	gun.transform = carried.interpolate_with(chest, b).interpolate_with(aimed, a)
	if reload.weight > 0.0:
		gun.transform = gun.transform.interpolate_with(reload.gun_pose(high), smoothstep(0.0, 1.0, reload.weight))
	# o pulso direito fica à frente do colete; mirando, a arma já passa por cima dele
	var over_vest := maxf(maxf(a, b), tuck)
	if over_vest > 0.0:
		var w := tt.affine_inverse() * (gun.transform * wrist_at)
		var round_ := sqrt(1.0 - pow(clampf(w.x / (shoulders[1].x + 0.08), -0.85, 0.85), 2.0)) # o colete é redondo
		var deep := (w.z + float(FRONT[kind]) * round_) * (1.0 - smoothstep(0.47, 0.54, w.y) * a)
		deep += 0.02 * reload.weight # recarregando, a arma sobe e o antebraço passa rente aos bolsos
		if deep > 0.0:
			gun.position += tt.basis * Vector3(0, 0, -deep * over_vest)

	# mão direita sempre no punho; a esquerda só segura a arma quando é preciso
	var hold := maxf(grab, b)
	gun.transform = duo.advance(delta, gun.transform, hold)
	var guide := duo.left() if duo.u >= 0.0 else 0.0 # na troca, a esquerda conduz a arma principal
	var g := gun.transform
	var fingers := g.basis * grip_fingers(sidearm)
	var palm := g.basis * GRIP_P.normalized()
	var open: float = ELBOWS.get(kind, 1.05) * (1.0 - 0.5 * a if sidearm else 1.0) # com a pistola estendida, cotovelos quase embaixo
	_trigger_finger(aim_t)
	if not sidearm or hold < 0.5 or duo.u >= 0.0:
		_free_hand(1.0 - maxf(hold, guide))
	elif _fist > 0.0: # volta a abraçar a pistola
		_close_hands(true)
	var bent := Vector3(0.25, -0.15, 1.0).lerp(Vector3(maxf(open, 1.0), -0.55, 0.35), tuck).lerp(Vector3(open, -0.85, 0.2), hold)
	var firm := [g * wrist_at, fingers, palm]
	if duo.u >= 0.0:
		firm = duo.right_hand(firm[0], fingers, palm)
		bent = bent.lerp(duo.elbow(), duo.low())
	var right := _pose_arm(1, joint[1], firm[0], firm[1], firm[2], bent)
	fingers = g.basis * Vector3(0.75, 0.15, -0.65).normalized()
	palm = g.basis * Vector3(0.1, 1, 0).normalized()
	# braço curto: a mão recua pelo guarda-mão até alcançar
	slide = 0.0
	if not sidearm:
		var reachable: float = len_arm[0] + len_arm[1] - 0.012
		while slide < 0.16 and (tt * shoulders[0]).distance_to(g * (foregrip + Vector3(0, 0, slide)) - fingers * 0.085 - palm * 0.028) > reachable:
			slide += 0.01
	var grip := [g * (foregrip + Vector3(0, 0, slide)), fingers, palm]
	if sidearm: # palma no lado livre do cabo, punho torcido para baixo, dedos por cima dos da direita
		fingers = g.basis * Vector3(0.42, -0.24, -0.87).normalized()
		palm = g.basis * Vector3(0.90, 0.10, 0.42).normalized()
		grip = [g * Vector3(-0.024, -0.046, -0.002), fingers, palm]
	if reload.on:
		reload.grip_now()
		grip = reload.hand(grip)
		fingers = grip[1]
		palm = (grip[2] - fingers * fingers.dot(grip[2])).normalized()
		reload.place(Reload.frame(grip))
	var elbow := Vector3(-0.75 * open, -0.95, 0.1)
	if reload.on: # cotovelo aberto, para o braço não entrar no peito
		elbow = Vector3(-0.9, -0.8, 0.0)
	var held: Vector3 = grip[0] - fingers * 0.085 - palm * 0.028
	var arm: float = len_arm[0] + len_arm[1]
	var loose := shoulders[0] + Vector3(-0.075, -arm * lerpf(0.965, 0.70, run), lerpf(-0.05, -0.17, run) + swing * lerpf(0.13, 0.24, run))
	loose.y += absf(swing) * 0.03 * (1.0 - run) + maxf(0.0, -swing) * 0.17 * run
	loose = tt * loose
	var loose_f := (Vector3(0.05, -1, -0.22).lerp(Vector3(0.1, -0.35, -1), run)).normalized()
	var loose_p := Vector3(1, 0, -0.15).normalized()
	if low > 0.0: # agachado, o antebraço descansa na coxa esquerda
		var knee := pelvis * hips[0] + Vector3(-0.03, 0.175, -len_leg[0] * 0.78)
		loose = loose.lerp(knee, low)
		loose_f = loose_f.lerp(Vector3(0.25, -0.45, -0.9), low).normalized()
		loose_p = loose_p.lerp(Vector3(0.25, -0.95, 0.3), low).normalized()
	loose = loose.lerp(held, hold)
	loose_f = loose_f.slerp(fingers, hold)
	loose_p = loose_p.lerp(palm, hold)
	if guide > 0.0:
		var m := duo.main_gun()
		fingers = (m.basis * Vector3(0.75, 0.15, -0.65)).normalized()
		palm = m.basis * Vector3(0.1, 1, 0).normalized()
		loose = loose.lerp(m * duo.main_grip() - fingers * 0.085 - palm * 0.028, guide)
		loose_f = loose_f.slerp(fingers, guide).normalized()
		loose_p = loose_p.lerp(palm, guide)
	var left := _pose_arm(0, joint[0], loose, loose_f, loose_p, Vector3(-0.25, -0.15, 1.0).lerp(elbow, maxf(hold, guide)))
	_joints = PackedVector3Array([tt * shoulders[0], tt * shoulders[1], legs[0], legs[3], head_gear.transform * _crown(), left[0], right[0], left[1], right[1], legs[1], legs[4], legs[2], legs[5]])
	if _snap_t > 0.0:
		_snap_t = maxf(0.0, _snap_t - delta / _snap_len)
		_mix_pose(smoothstep(0.0, 1.0, 1.0 - _snap_t))
	duo.settle()


# --- sentado --------------------------------------------------------------------------

## Passa a ficar sentado como `how` descreve: `hip` (meio dos quadris), `feet` e `hands` (tornozelos
## e manoplas, esquerda e direita), `bend` (tronco para a frente) e `style`: guiao, garupa, banco, porta
## (uma mão no batente, `grip` diz quanto, e com `gun` a arma na direita) ou corda.
## `moved` leva do lugar antigo do personagem ao novo: a pose de partida continua onde estava no mundo.
func sit(how: Dictionary, moved := Transform3D.IDENTITY, secs := 0.45) -> void:
	if rag == null and _clock > 0.0:
		_carry_pose(moved, secs)
	reload.stop()
	duo.finish()
	ride = how
	_close_hands(false)
	if how.style in ["porta", "corda"]:
		_clench("Left")
		if not how.get("gun", false):
			_clench("Right")


func stand(moved := Transform3D.IDENTITY, secs := 0.45) -> void:
	if rag == null:
		_carry_pose(moved, secs)
	ride = {}
	_clock = 0.0 # os pés se plantam de novo onde ele descer
	aim_t = 0.0
	_close_hands(reach > 0.4)


func _carry_pose(moved: Transform3D, secs: float) -> void:
	_save_pose()
	_snap_t = 1.0
	_snap_len = secs
	for b: String in MAIN_BONES:
		_snap[b] = _to_sk * moved * body.transform * (_snap[b] as Transform3D)
	for k: String in ["torso", "cabeca", "arma"]:
		_snap[k] = moved * (_snap[k] as Transform3D)


## Altura dos quadris de quem está em pé.
func hip_height() -> float:
	return pivot + (hips[0].y + hips[1].y) * 0.5


## Arma comprida atravessada nas costas, por fora da mochila.
func _slung() -> Transform3D:
	return torso.transform * Transform3D(Carry._aim(Vector3(-0.55, -0.83, 0.05), Vector3(-0.4, 0.2, 1.0)), Vector3(0.10, 0.44, 0.17 + 1.15 * float(PACK.get(kind, 0.0))))


func _sit(delta: float) -> void:
	_clock += delta
	_spring(delta)
	var bank: bool = ride.style == "banco"
	var seat := (ride.hip as Vector3) - (hips[0] + hips[1]) * 0.5
	var breath := sin(_clock * 1.7) * 0.006
	torso.transform = Transform3D(Basis.from_euler(Vector3(-float(ride.bend) - breath, 0, 0)), seat)
	var tt := torso.transform
	_gaze = _gaze.lerp(gaze, 1.0 - exp(-delta * 5.5))
	var pelvis := Transform3D(Basis(Vector3.RIGHT, 0.10), seat)
	_pose_trunk(pelvis, 0.02, 0.0, 0.0)
	var legs := PackedVector3Array()
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var hip := pelvis * hips[i]
		var pole := Vector3(s * (0.30 if bank else 0.55), 0.7, -1.0)
		if ride.get("swing", -1) == i:
			pole = Vector3(s * 1.0, -0.25, -0.5)
		var toe := float(ride.get("toe", 0.0))
		var out_ := -s * 0.16
		if ride.has("toes"): # a pé: o joelho segue a ponta do pé, e o pé fica virado como pisou
			toe = ride.toes[i]
			out_ = float(ride.turns[i]) - s * 0.12
			pole = Basis(Vector3.UP, float(ride.turns[i]) * 0.6) * Vector3(s * 0.13, 0.15, -1.0)
		var k := _joint(hip, ride.feet[i], len_leg[0], len_leg[1], pole)
		var ankle: Vector3 = k + ((ride.feet[i] as Vector3) - k).limit_length(len_leg[1])
		_pose_leg(i, hip, k, ankle, pole, Basis(Vector3.UP, out_) * Basis(Vector3.RIGHT, toe))
		legs.append_array([hip, k, ankle])
	var joint := [tt * shoulders[0], tt * shoulders[1]]
	var arms := []
	var longer := gun.visible and not duo.side if duo.on else gun.visible # a principal está nas mãos
	if bank and longer and reach < 0.4: # arma em pé entre os joelhos, cano para baixo
		var g := Transform3D(Basis.from_euler(Vector3(-1.12, 0.30, 0.0)), (ride.hip as Vector3) + Vector3(0.10, 0.27, -0.30))
		gun.transform = g
		arms.append(_pose_arm(0, joint[0], g * foregrip - g.basis * Vector3(0.75, 0.15, -0.65).normalized() * 0.085 - g.basis * Vector3(0.1, 1, 0).normalized() * 0.028, g.basis * Vector3(0.75, 0.15, -0.65).normalized(), g.basis * Vector3(0.1, 1, 0).normalized(), Vector3(-0.8, -0.7, 0.3)))
		arms.append(_pose_arm(1, joint[1], g * _wrist_in_gun(false), g.basis * grip_fingers(false), g.basis * GRIP_P.normalized(), Vector3(0.8, -0.6, 0.6)))
	else:
		var armed: bool = ride.get("gun", false) and longer and reach < 0.4
		if armed: # em uma mão, ao lado do corpo, cano para o chão
			gun.transform = tt * Transform3D(Basis.from_euler(Vector3(float(ride.bend) - 1.0, 0.07, 0)), Vector3(shoulders[1].x + 0.115, 0.05, -0.05))
		elif ride.has("rack") and longer:
			gun.transform = ride.rack
		elif ride.has("chest") and longer:
			gun.transform = duo.stowed(false)
		elif duo.on:
			gun.transform = _slung() if not duo.side else duo.stowed(true)
		else:
			gun.transform = _slung()
		for i in 2:
			var s := -1.0 if i == 0 else 1.0
			var hand: Vector3
			var fingers := Vector3(0, -0.42, -0.91)
			var palm := Vector3(0, -0.91, 0.42)
			var out := Vector3(s * 1.0, -0.25, 0.55)
			if armed and i == 1:
				var g := gun.transform
				arms.append(_pose_arm(1, joint[1], g * _wrist_in_gun(false), g.basis * grip_fingers(false), g.basis * GRIP_P.normalized(), Vector3(0.25, -0.15, 1.0)))
				continue
			match ride.style:
				"corda": # as duas mãos fechadas na corda, uma acima da outra
					hand = ride.hands[i]
					fingers = Vector3(-s * 0.55, 0.10, -0.82).normalized()
					palm = Vector3(-s * 0.82, 0.0, -0.55).normalized()
					out = Vector3(s * 0.8, -1.0, 0.2)
				"porta": # uma no batente; a outra solta, um pouco à frente
					var hold := smoothstep(0.0, 1.0, float(ride.grip)) if ride.hand == i else 0.0
					var arm: float = len_arm[0] + len_arm[1]
					var free := (joint[i] as Vector3) + Vector3(s * 0.10, -arm * 0.84, -0.12)
					free.z += clampf(((ride.feet[1 - i] as Vector3).z - (ride.feet[i] as Vector3).z) * 0.45, -0.18, 0.18) # balança ao contrário da perna
					hand = free.lerp(ride.hands[i], hold)
					fingers = Vector3(0.0, -1.0, -0.25).normalized().slerp(Vector3(s * 0.35, 0.45, -0.82).normalized(), hold)
					palm = Vector3(-s, 0.0, 0.0).slerp(Vector3(s * 0.55, -0.35, -0.60).normalized(), hold * 0.98 + 0.01)
					palm = (palm - fingers * fingers.dot(palm)).normalized()
				"guiao": hand = ride.hands[i]
				"preso": # braços para trás do encosto, pulsos cruzados
					hand = (ride.hands[i] as Vector3)
					fingers = Vector3(-s * 0.35, -0.80, 0.45).normalized()
					palm = Vector3(-s * 0.2, 0.3, 0.9).normalized()
					out = Vector3(s * 1.2, 0.05, 0.9)
				"garupa":
					hand = ride.hands[i]
					fingers = Vector3(-s * 0.45, -0.15, -0.88).normalized()
					palm = Vector3(-s, 0.0, 0.0)
				_: # mãos nas coxas
					hand = (legs[i * 3] as Vector3).lerp(legs[i * 3 + 1], 0.72) + Vector3(0, 0.10, 0)
					fingers = Vector3(-s * 0.35, -0.12, -0.93).normalized()
					palm = Vector3(0, -1, 0)
			arms.append(_pose_arm(i, joint[i], hand - fingers * 0.085 - palm * 0.028, fingers, palm, out))
		if ride.style not in ["porta", "corda"]:
			_trigger_finger(1.0)
			_free_hand(0.0)
	_joints = PackedVector3Array([joint[0], joint[1], legs[0], legs[3], head_gear.transform * _crown(), arms[0][0], arms[1][0], arms[0][1], arms[1][1], legs[1], legs[4], legs[2], legs[5]])
	if _snap_t > 0.0:
		_snap_t = maxf(0.0, _snap_t - delta / _snap_len)
		_mix_pose(smoothstep(0.0, 1.0, 1.0 - _snap_t))
	duo.settle()
	if duo.on and duo.side: # a principal, que pende do peito, vai para as costas
		duo.mesh.transform = _slung()


# --- queda e reanimação --------------------------------------------------------------

const MAIN_BONES := ["Hips", "Spine", "Neck", "Head", "LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand"]
const PACK := {"pesado": 0.20, "lider": 0.10, "sobrevivente": 0.10, "digital": 0.06} ## volume nas costas


## Centro da cabeça em relação à base do pescoço do equipamento.
func _crown() -> Vector3:
	return _at("Head") - Vector3(0, pivot, 0) + Vector3(0, 0.10, -0.02)


func _gun_points() -> PackedVector3Array:
	var small := reach > 0.4
	return PackedVector3Array([muzzle, Vector3(0, 0.0 if small else -0.02, 0.03 if small else 0.22), Vector3(0, -0.09 if small else -0.13, 0.0 if small else -0.06)])


func _fall(delta: float) -> void:
	if rag == null:
		_save_pose()
		_snap_t = 1.0
		var world := global_transform
		var now := PackedVector3Array()
		for j in _joints:
			now.append(world * j)
		var rest := PackedVector3Array([shoulders[0], shoulders[1], hips[0], hips[1], _crown()])
		for i in 2:
			rest.append(shoulders[i] + Vector3.DOWN * len_arm[0])
		for i in 2:
			rest.append(shoulders[i] + Vector3.DOWN * (len_arm[0] + len_arm[1]))
		for i in 2:
			rest.append(hips[i] + Vector3.DOWN * len_leg[0])
		for i in 2:
			rest.append(hips[i] + Vector3.DOWN * (len_leg[0] + len_leg[1]))
		for g in _gun_points():
			now.append(gun.global_transform * g)
			rest.append(g)
		for n: String in ["Left", "Right"]:
			for pair: Array in [["Hips", "UpLeg"], ["UpLeg", "Leg"], ["Leg", "Foot"], ["Spine", "Arm"], ["Arm", "ForeArm"], ["ForeArm", "Hand"]]:
				var from: String = pair[0] if pair[0] in ["Hips", "Spine"] else n + pair[0]
				_limb[n + pair[1]] = (_turns[from] as Basis).orthonormalized().transposed() * (_turns[n + pair[1]] as Basis).orthonormalized()
		rag = Ragdoll.new()
		rag.start(now, rest, carry, push, limp, PACK.get(kind, 0.05 if kind in FOES else 0.0), get_world_3d().direct_space_state)
		push = Vector3.ZERO
	elif rag.asleep and _snap_t <= 0.0:
		return
	rag.advance(delta)
	var inv := global_transform.affine_inverse()
	var q := PackedVector3Array()
	for v in rag.p:
		q.append(inv * v)
	_pose_fallen(q)
	if _snap_t > 0.0: # sai da pose de pé sem pulo
		_snap_t = maxf(0.0, _snap_t - delta / 0.16)
		_mix_pose(1.0 - _snap_t, false)


## Monta o esqueleto a partir dos pontos do corpo caído.
func _pose_fallen(q: PackedVector3Array) -> void:
	var base := Vector3(0, pivot, 0)
	var chest := (q[0] + q[1]) * 0.5
	var belly := (q[2] + q[3]) * 0.5
	var up := (chest - belly).normalized()
	var bt := _upright(q[1] - q[0], up)
	var bp := _upright(q[3] - q[2], up)
	torso.transform = Transform3D(bt, chest - bt * (shoulders[0] + shoulders[1]) * 0.5)
	var pelvis := Transform3D(bp, belly - bp * (hips[0] + hips[1]) * 0.5)
	_set_bone("Hips", bp, pelvis * (_at("Hips") - base))
	_set_bone("Spine", bt, torso.transform * (_at("Spine") - base))
	# daqui em diante cada osso gira o mínimo a partir do anterior: nada se torce
	var root := torso.transform * (_at("Neck") - base)
	var nod := _arc(bt, _crown() + base - _at("Neck"), q[4] - root)
	var bend := Basis(Quaternion(bt.orthonormalized()).slerp(Quaternion(nod.orthonormalized()), 0.6))
	_set_bone("Neck", bend, root)
	var neck := root + bend * (_at("Head") - _at("Neck"))
	_set_bone("Head", nod, neck)
	head_gear.transform = Transform3D(nod, neck) * Transform3D(Basis.IDENTITY, _at("Head") - base).affine_inverse()
	for i in 2:
		var n: String = ["Left", "Right"][i]
		var thigh := _arc(bp * _limb[n + "UpLeg"], _at(n + "Leg") - _at(n + "UpLeg"), q[9 + i] - q[2 + i])
		var shin := _arc(thigh * _limb[n + "Leg"], _at(n + "Foot") - _at(n + "Leg"), q[11 + i] - q[9 + i])
		_set_bone(n + "UpLeg", thigh, q[2 + i])
		_set_bone(n + "Leg", shin, q[9 + i])
		# pé mole: ponta estendida e caída para fora
		var lax := Basis(Vector3.UP, 0.4 if i == 0 else -0.4) * Basis(Vector3.RIGHT, -0.5)
		_set_bone(n + "Foot", shin * _soften(n + "Foot", lax), q[11 + i])
		var arm := _arc(bt * _limb[n + "Arm"], _at(n + "ForeArm") - _at(n + "Arm"), q[5 + i] - q[i])
		var fore := _arc(arm * _limb[n + "ForeArm"], _at(n + "Hand") - _at(n + "ForeArm"), q[7 + i] - q[5 + i])
		_set_bone(n + "Arm", arm, q[i])
		_set_bone(n + "ForeArm", fore, q[5 + i])
		_set_bone(n + "Hand", fore * _soften(n + "Hand", Basis(Vector3.BACK, 0.25 if i == 0 else -0.25)), q[7 + i])
	# arma solta: pontos do cano, da coronha e de baixo
	var g := _gun_points()
	var back := (q[14] - q[13]).normalized()
	var top := (q[14] + q[13]) * 0.5 - q[15]
	var gb := _aligned(back, top)
	var g0 := _aligned((g[1] - g[0]).normalized(), (g[1] + g[0]) * 0.5 - g[2])
	gb = gb * g0.transposed()
	gun.transform = Transform3D(gb, q[13] - gb * g[0])


## Mãos e pés saem do ângulo que tinham e amolecem em meio segundo.
func _soften(bone: String, lax: Basis) -> Basis:
	var k := smoothstep(0.0, 0.5, rag.age)
	return Basis(Quaternion((_limb[bone] as Basis).orthonormalized()).slerp(Quaternion(lax.orthonormalized()), k))


## Gira `base` o mínimo para que a direção `from` (em repouso) aponte para `to`.
static func _arc(base: Basis, from: Vector3, to: Vector3) -> Basis:
	var a := (base * from).normalized()
	var b := to.normalized()
	if a.dot(b) < -0.9999:
		return Basis(base.x.normalized(), PI) * base
	return Basis(Quaternion(a, b)) * base


## Base com X perto de `right` e Y em `up`.
static func _upright(right: Vector3, up: Vector3) -> Basis:
	var x := (right - up * right.dot(up)).normalized()
	return Basis(x, up, x.cross(up))


## Base com Z em `back` e Y perto de `top`.
static func _aligned(back: Vector3, top: Vector3) -> Basis:
	var x := top.cross(back).normalized()
	return Basis(x, back.cross(x), back)


func _save_pose() -> void:
	_snap = {"torso": torso.transform, "cabeca": head_gear.transform, "arma": gun.transform}
	for b: String in MAIN_BONES:
		_snap[b] = sk.get_bone_global_pose(_rest[b][0])


## Passa da pose guardada para a atual; k vai de 0 a 1.
func _mix_pose(k: float, with_gun := true) -> void:
	var now := {}
	for b: String in MAIN_BONES:
		now[b] = sk.get_bone_global_pose(_rest[b][0])
	for b: String in MAIN_BONES:
		sk.set_bone_global_pose(_rest[b][0], (_snap[b] as Transform3D).interpolate_with(now[b], k))
	torso.transform = (_snap.torso as Transform3D).interpolate_with(torso.transform, k)
	# o equipamento da cabeça gira em torno do pescoço, não da própria origem
	var at := Transform3D(Basis.IDENTITY, _at("Head") - Vector3(0, pivot, 0))
	head_gear.transform = ((_snap.cabeca as Transform3D) * at).interpolate_with(head_gear.transform * at, k) * at.affine_inverse()
	if with_gun:
		gun.transform = (_snap.arma as Transform3D).interpolate_with(gun.transform, k)


## Um pé em um instante da passada. No apoio ele fica parado no chão enquanto o corpo passa:
## bate o calcanhar, assenta e rola até a ponta. `t` vai de 0 a 1 no ciclo.
func _foot(i: int, t: float, dir: Vector3, cycle: float, duty: float, moving: float, run: float, a: float, kneel: float, delta: float) -> Dictionary:
	var side := -1.0 if i == 0 else 1.0
	var facing := leg_yaw * moving
	# parado: base na largura dos ombros; mirando, pé esquerdo à frente e direito atrás
	var width := lerpf(lerpf(0.115, 0.165, a), 0.15, crouch_t) * wide
	var ahead := lerpf(-0.04 if i == 0 else 0.05, -0.27 if i == 0 else 0.25, a)
	ahead = lerpf(ahead, -0.2 if i == 0 else 0.22, crouch_t)
	var still := Vector3(side * width, ankle_h, ahead)
	var still_yaw := (0.10 if i == 0 else -0.32) * lerpf(0.6, 1.0, a)
	still = still.lerp(Vector3(side * (0.19 if i == 0 else 0.16) * wide, ankle_h + (0.0 if i == 0 else 0.03), -0.39 if i == 0 else 0.44), kneel)
	var place := _planted(i, still, still_yaw, kneel, moving, delta)
	still = place[0]
	still_yaw = place[1]
	var down := t < duty
	var half := duty * cycle * 0.5
	var along := 0.0
	var lift := 0.0
	var tilt := 0.0
	var back := dir.z > 0.35
	if down:
		var k := t / duty
		along = lerpf(half, -half, k)
		if back: # de ré, apoia a ponta e rola até o calcanhar
			tilt = -0.35 * (1.0 - smoothstep(0.0, 0.35, k)) + 0.22 * smoothstep(0.75, 1.0, k)
		else:
			tilt = 0.30 * (1.0 - smoothstep(0.0, 0.22, k)) * (1.0 - 0.6 * run) - 0.62 * smoothstep(0.55, 1.0, k)
	else:
		var k := (t - duty) / (1.0 - duty)
		var e := k * k * (3.0 - 2.0 * k)
		along = lerpf(-half, half, e)
		# correndo, o calcanhar sobe cedo, quase até o joelho, e a perna passa dobrada
		lift = sin(PI * pow(minf(1.0, k * 1.08), lerpf(1.0, 0.62, run))) * lerpf(lerpf(0.10, 0.07, a), 0.36, run)
		tilt = lerpf(0.22, -0.35, k) if back else lerpf(-0.62 - 0.4 * run, 0.30 * (1.0 - 0.6 * run), smoothstep(0.0, 0.85, k))
	# ao rolar na ponta ou no calcanhar, o tornozelo sobe e avança
	var ball := 0.13 if tilt < 0.0 else -0.05
	var roll := Vector2(ball * (1.0 - cos(tilt)) , absf(sin(tilt) * ball))
	var fwd := Vector3.FORWARD.rotated(Vector3.UP, facing)
	var lane := Vector3(-dir.z, 0, dir.x) if not back else Vector3(dir.z, 0, -dir.x) # à direita do movimento
	if absf(dir.x) > 0.8: # de lado, cada pé guarda parte do seu lado
		lane = Vector3.RIGHT.rotated(Vector3.UP, facing)
	var walk := lane * side * lerpf(0.085, 0.05, run) * wide + dir * along + fwd * roll.x + Vector3.UP * (ankle_h + lift + roll.y)
	walk.z += 0.02
	var yaw := facing + side * -0.08
	if moving > 0.35: # ao parar, o pé fica onde pisou e depois se ajeita
		var spot := global_transform * walk
		_plant[i] = Vector3(spot.x, 0, spot.z)
		_plant_yaw[i] = global_rotation.y + yaw
	return {"side": side, "ankle": still.lerp(walk, moving), "tilt": lerpf(-0.95 * kneel if i == 1 else place[2], tilt, moving), "yaw": lerpf(still_yaw * (1.0 - kneel), yaw, moving), "down": down or moving < 0.5}


## Pé de quem está parado: fica preso no chão enquanto o corpo gira ou muda de base e,
## quando a diferença incomoda, dá um passo curto. Devolve posição, giro e inclinação.
func _planted(i: int, home: Vector3, yaw: float, kneel: float, moving: float, delta: float) -> Array:
	var turn := global_rotation.y
	var spot := global_transform * home
	var far := Vector2(_plant[i].x - spot.x, _plant[i].z - spot.z).length()
	if kneel > 0.05 or far > 0.9 or _clock <= delta or delta <= 0.0:
		_plant[i] = Vector3(spot.x, 0, spot.z)
		_plant_yaw[i] = turn + yaw
		return [home, yaw, 0.0]
	var off := absf(wrapf(_plant_yaw[i] - turn - yaw, -PI, PI))
	if _stepping < 0 and moving < (0.65 if aim_t > 0.3 else 0.35) and (far > 0.10 or off > 0.42):
		_stepping = i
		_step_t = 1.0
		_step_from = _plant[i]
		_step_yaw = _plant_yaw[i]
	var lift := 0.0
	var tilt := 0.0
	if _stepping == i:
		var k := smoothstep(0.0, 1.0, 1.0 - _step_t)
		_plant[i] = _step_from.lerp(Vector3(spot.x, 0, spot.z), k)
		_plant_yaw[i] = lerp_angle(_step_yaw, turn + yaw, k)
		lift = sin(k * PI) * 0.055
		tilt = -sin(k * PI) * 0.25
	var here := global_transform.affine_inverse() * Vector3(_plant[i].x, global_position.y, _plant[i].z)
	return [Vector3(here.x, home.y + lift, here.z), clampf(wrapf(_plant_yaw[i] - turn, -PI, PI), -1.3, 1.3), tilt]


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
	_turns[bone] = turn


func _pose_trunk(pelvis: Transform3D, look_pitch: float, a: float, short: float) -> void:
	var base := Vector3(0, pivot, 0)
	var tt := torso.transform
	_set_bone("Hips", pelvis.basis, pelvis * (_at("Hips") - base))
	_set_bone("Spine", tt.basis, tt * (_at("Spine") - base))
	# pescoço: ao mirar, a cabeça desce e avança até a coronha, em vez de a arma vir até ela
	var flex := lerpf(0.62, 0.42, short) * a
	var root := tt * (_at("Neck") - base) + Vector3(0.012, -0.018, -0.01).lerp(Vector3(0.006, -0.034, -0.020), short) * a
	var turn := _gaze * (1.0 - a)
	var bend := tt.basis * Basis(Vector3.UP, turn.x * 0.35) * Basis(Vector3.RIGHT, -flex) * Basis(Vector3.BACK, -0.16 * (1.0 - short) * a)
	_set_bone("Neck", bend, root)
	var neck := root + bend * (_at("Head") - _at("Neck"))
	var look := Basis.from_euler(Vector3(look_pitch * 0.9 - 0.05 + turn.y * 0.7, turn.x, -0.17 * (1.0 - short) * a))
	_set_bone("Head", look, neck)
	head_gear.transform = Transform3D(look, neck) * Transform3D(Basis.IDENTITY, _at("Head") - base).affine_inverse()
	eye = neck + look * Vector3(0.032, HEIGHTS[kind] * EYES.get(kind, 0.932) - _at("Head").y, -0.10)


func _pose_leg(i: int, hip: Vector3, knee: Vector3, ankle: Vector3, pole: Vector3, foot: Basis) -> void:
	var n: String = ["Left", "Right"][i]
	var u := (knee - hip).normalized()
	var v := (ankle - knee).normalized()
	var axis := u.cross(-pole).normalized()
	if u.cross(v).length() > 0.08: # joelho dobrado: o próprio plano da perna, que não inverte
		axis = u.cross(v).normalized()
	var u0 := _at(n + "Leg") - _at(n + "UpLeg")
	var v0 := _at(n + "Foot") - _at(n + "Leg")
	_set_bone(n + "UpLeg", _turn(u0, u0.cross(Vector3.BACK), u, axis), hip)
	_set_bone(n + "Leg", _turn(v0, v0.cross(Vector3.BACK), v, axis), knee)
	_set_bone(n + "Foot", foot, ankle)


## Braço com a mão em `target`: `fingers` é para onde os dedos apontam, `palm` a face da palma.
## Devolve cotovelo e pulso.
func _pose_arm(i: int, sh: Vector3, target: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3) -> PackedVector3Array:
	var e := _joint(sh, target, len_arm[0], len_arm[1], pole)
	var wrist := e + (target - e).limit_length(len_arm[1])
	_bend_arm(i, sh, e, wrist, fingers, (palm - fingers * palm.dot(fingers)).normalized(), pole)
	return PackedVector3Array([e, wrist])


func _bend_arm(i: int, sh: Vector3, e: Vector3, wrist: Vector3, fingers: Vector3, palm: Vector3, pole: Vector3) -> void:
	var n: String = ["Left", "Right"][i]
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
