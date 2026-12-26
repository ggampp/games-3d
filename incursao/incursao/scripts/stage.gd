class_name Stage
extends SubViewport
## Palco do arsenal: o personagem em 3D com a arma escolhida nas mãos, sobre um fundo
## transparente. A foto da mata atrás dele é art/arsenal_fundo.webp (tests/fundo.tscn), tirada
## com esta mesma câmera, para o chão dos dois combinar.

const VIEW := Transform3D(Basis(Vector3.RIGHT, -0.035), Vector3(0, 1.17, 5.6)) ## câmera em relação aos pés
const FOV := 30.0
const SHIFT := 1.12 ## joga o personagem para a esquerda da tela, em metros

var rigs := {} ## personagem -> Rig
var who := ""
var yaw := 0.0 ## giro dado pelo mouse
var aiming := false
var _turn := 0.0
var _held := {} ## o que cada um mostra agora: [principal, secundária, qual está nas mãos]
var _cam: Camera3D
var _foot: MeshInstance3D
var _set := Node3D.new() ## fica no ponto de partida da missão, onde o relevo é plano: os pés seguem o relevo


static func frame(cam: Camera3D) -> void:
	cam.fov = FOV
	cam.h_offset = SHIFT


func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_set.position = World.START
	add_child(_set)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0, 0, 0, 0)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.72, 0.78, 0.66)
	we.environment.ambient_light_energy = 0.55
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment.tonemap_exposure = 1.25
	add_child(we)
	for l: Array in [[Vector3(-34, 38, 0), Color(1.0, 0.90, 0.74), 3.6, true], [Vector3(-22, 205, 0), Color(0.80, 0.92, 0.78), 2.6, false], [Vector3(-10, -60, 0), Color(0.75, 0.85, 0.80), 0.8, false]]:
		var sun := DirectionalLight3D.new() # sol pela frente, contraluz da clareira e um respiro na sombra
		sun.rotation_degrees = l[0]
		sun.light_color = l[1]
		sun.light_energy = l[2]
		sun.shadow_enabled = l[3]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 12.0
		add_child(sun)
	_cam = Camera3D.new()
	_cam.transform = VIEW
	frame(_cam)
	_set.add_child(_cam)
	_foot = MeshInstance3D.new() # sombra no chão da foto
	var disc := PlaneMesh.new()
	disc.size = Vector2(1.5, 1.2)
	disc.material = ShaderMaterial.new()
	disc.material.shader = load("res://shaders/contact.gdshader")
	_foot.mesh = disc
	_foot.position = Vector3(0.05, 0.01, 0)
	_set.add_child(_foot)


## Mostra o personagem com as armas dele; `slot` diz qual está nas mãos. Trocar entre principal
## e secundária faz o gesto inteiro; escolher outro modelo só o põe nas mãos.
func show_off(id: String, pair: Array, slot: int) -> void:
	if not rigs.has(id):
		var g := Rig.new()
		_set.add_child(g)
		g.setup(id)
		rigs[id] = g
	var g: Rig = rigs[id]
	var now := [pair[0], pair[1], slot]
	if _held.get(id) != now:
		var old: Array = _held.get(id, [])
		var gesture: bool = not old.is_empty() and old[0] == now[0] and old[1] == now[1] and who == id
		g.set_weapon(pair[slot], not gesture, pair[1 - slot], slot == 1)
		_held[id] = now
	if who != id:
		who = id
		_turn = 0.9
		yaw = 0.0
		for k: String in rigs:
			rigs[k].visible = k == id


func _process(delta: float) -> void:
	if render_target_update_mode == UPDATE_DISABLED or not rigs.has(who):
		return
	delta = minf(delta, 0.05)
	var g: Rig = rigs[who]
	_turn = lerpf(_turn, 0.0, 1.0 - exp(-delta * 5.0))
	var t := Time.get_ticks_msec() * 0.001
	g.rotation.y = PI + 0.42 + yaw + _turn + sin(t * 0.35) * 0.05
	g.raised = 0.75
	g.on_guard = true
	g.gaze = Vector2(clampf(-(0.42 + yaw), -0.9, 0.9) * 0.8 + sin(t * 0.5) * 0.10, sin(t * 0.37) * 0.04)
	g.update(delta, Vector3.ZERO, false, aiming, 0.0, false)
