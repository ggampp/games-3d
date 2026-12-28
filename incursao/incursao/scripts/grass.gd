class_name Grass
extends Node3D
## Gramado em volta da câmera, em duas faixas: perto denso, longe ralo com folhas largas.
## Tudo é posto no lugar pela placa de vídeo; ver shaders/grass.gdshader.

## Lado do quadrado (m), touceiras, folhas por touceira, largura e altura da folha.
const LAYER := 1 << 9 ## camada só do capim, para as lamparinas não o iluminarem (Terrain._lamp)
const LAYERS := [[24.0, 5200, 7, 0.016, 0.36], [52.0, 3900, 5, 0.052, 0.40]]
const NAMES := ["Gramado: cheio.", "Gramado: leve.", "Gramado: desligado."]

static var level := 0 ## 0 cheio, 1 leve, 2 desligado; F2 alterna

var _layers: Array[MultiMeshInstance3D] = []


func setup(mask: Texture2D, noise: Texture2D, land: Rect2, way: Texture2D = null) -> void:
	var relief: Texture2D = Relief.texture() if Relief.grid else null
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for l: Array in LAYERS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tuft(dice, l[2], l[3], l[4])
		mm.instance_count = l[1]
		for i: int in l[1]:
			var k := dice.randf_range(0.75, 1.25)
			var at := Vector3(dice.randf() * l[0], 0, dice.randf() * l[0])
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(1, k, 1)), at))
		var m := ShaderMaterial.new()
		m.shader = Terrain.shade("grass")
		m.set_shader_parameter("path_mask", mask)
		if way:
			m.set_shader_parameter("trilha", way)
		m.set_shader_parameter("noise_tex", noise)
		m.set_shader_parameter("map_min", land.position)
		m.set_shader_parameter("map_size", land.size)
		if Relief.grid:
			m.set_shader_parameter("relevo", relief)
		m.set_shader_parameter("tile", l[0])
		m.set_shader_parameter("cobre", Terrain.mata.grass)
		var hue: Dictionary = Themes.now.grass
		for k: Array in [["baixo", hue.low], ["alto", hue.high], ["seco", hue.dry], ["altura", hue.tall]]:
			m.set_shader_parameter(k[0], k[1])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.custom_aabb = AABB(Vector3(land.position.x - 110.0, -2, land.position.y - 70.0), Vector3(land.size.x + 220.0, 40, land.size.y + 140.0)) # a posição real só existe no shader
		n.layers = LAYER
		add_child(n)
		_layers.append(n)
	add_to_group("gramado")
	apply()


func apply() -> void:
	for i in _layers.size():
		_layers[i].visible = level < 2
		_layers[i].multimesh.visible_instance_count = -1 if level == 0 else int(LAYERS[i][1] * 0.45)


func _tuft(dice: RandomNumberGenerator, blades: int, width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		var a := dice.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * width * 0.5
		var root := out * dice.randf_range(0.0, 0.16)
		var h := height * dice.randf_range(0.6, 1.15)
		var bend := dice.randf_range(0.08, 0.5) * h
		var mid := root + out * bend * 0.3 + Vector3.UP * h * 0.55
		var tip := root + out * bend + Vector3.UP * h
		st.set_color(Color(dice.randf(), dice.randf(), 0))
		for v: Array in [[root - side, 0.0], [mid - side * 0.8, 0.55], [root + side, 0.0], [root + side, 0.0], [mid - side * 0.8, 0.55], [mid + side * 0.8, 0.55], [mid - side * 0.8, 0.55], [tip, 1.0], [mid + side * 0.8, 0.55]]:
			st.set_uv(Vector2(0.5, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	st.index()
	return st.commit()


func _process(_delta: float) -> void:
	if Game.camera == null or level == 2:
		return
	var eye := Game.camera.eye()
	var look := Game.camera.look_dir()
	var ahead := Vector2(look.x, look.z).normalized()
	for i in _layers.size():
		var m: ShaderMaterial = _layers[i].material_override
		# o quadrado fica quase todo à frente de quem olha
		m.set_shader_parameter("center", Vector2(eye.x, eye.z) + ahead * float(LAYERS[i][0]) * 0.36)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F2:
		level = (level + 1) % 3
		Options.now.grama = level
		Options.save()
		apply()
		Game.say(NAMES[level], 2.0)
