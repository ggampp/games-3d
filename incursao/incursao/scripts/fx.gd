extends Node
## Efeitos rápidos: fogo do cano, impactos, explosões e avisos no chão.

var _flash_mesh: Array[ArrayMesh] = []
var _flashes := {} ## clarão aceso -> quadros que faltam
var _fire := StandardMaterial3D.new()
var _ball := SphereMesh.new()
var _puff := QuadMesh.new()
var _soft := GradientTexture2D.new()
var _hoop := GradientTexture2D.new() ## anel macio, para as ondas
var _drop := QuadMesh.new()
var _drop_mat: StandardMaterial3D

const MAX_SHELLS := 60
const SHELLS := {"rifle": [0.0062, 0.042], "pistola": [0.0062, 0.021], "cartucho": [0.0105, 0.062]} # raio e comprimento, um pouco maiores que o real para aparecerem
var _shells: Array[Dictionary] = []
var _shell_mesh := {}


func _ready() -> void:
	_fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fire.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_fire.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fire.vertex_color_use_as_albedo = true
	for i in 4:
		_flash_mesh.append(_make_flash())
	_ball.radial_segments = 12
	_ball.rings = 6
	_puff.size = Vector2(1.6, 1.6)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	_soft.gradient = g
	_soft.width = 64
	_soft.height = 64
	_soft.fill = GradientTexture2D.FILL_RADIAL
	_soft.fill_from = Vector2(0.5, 0.5)
	_soft.fill_to = Vector2(1.0, 0.5)
	var h := Gradient.new()
	h.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	h.offsets = PackedFloat32Array([0.0, 0.45, 0.62, 0.72, 0.86, 1.0])
	_hoop.gradient = h
	_hoop.fill = GradientTexture2D.FILL_RADIAL
	_hoop.fill_from = Vector2(0.5, 0.5)
	_hoop.fill_to = Vector2(1.0, 0.5)
	_drop.size = Vector2(0.05, 0.05)
	_drop_mat = _dust(Color(0.72, 0.74, 0.66, 0.75))
	for id: String in SHELLS:
		_shell_mesh[id] = _make_shell(id)


func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	return m


## Poeira ou fumaça: mancha macia sempre virada para a câmera.
func _dust(c: Color) -> StandardMaterial3D:
	var m := _glow(c)
	m.albedo_texture = _soft
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	return m


func _spawn(mesh: Mesh, mat: StandardMaterial3D, xf: Transform3D, life: float, grow := 1.0) -> void:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	n.global_transform = xf
	var tw := n.create_tween().set_parallel()
	tw.tween_property(mat, "albedo_color:a", 0.0, life)
	if grow != 1.0:
		tw.tween_property(n, "scale", n.scale * grow, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(n.queue_free)


## Fogo na boca do cano: aparece por três quadros, preso à arma. `size` é o tamanho em metros.
func flash(gun: Node3D, at: Vector3, size: float) -> void:
	if Game.camera and Game.camera.eye().distance_to(gun.global_position) > 90.0:
		return
	var n: MeshInstance3D = gun.get_node_or_null("clarao")
	if n == null:
		n = MeshInstance3D.new()
		n.name = "clarao"
		n.material_override = _fire
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.name = "luz"
		l.light_color = Color(1.0, 0.7, 0.38)
		l.omni_range = 4.5
		n.add_child(l)
		gun.add_child(n)
	n.mesh = _flash_mesh[randi() % _flash_mesh.size()]
	n.position = at
	n.rotation = Vector3(0, 0, randf() * TAU)
	n.scale = Vector3.ONE * size * randf_range(0.75, 1.2)
	n.visible = true
	var light: OmniLight3D = n.get_node("luz")
	light.visible = size > 0.1
	light.light_energy = size * 7.0
	_flashes[n] = 3


## Labareda irregular: estrela curta em volta do cano e língua para a frente (-Z).
func _make_flash() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hot := Color(1.0, 0.93, 0.7, 1.0)
	var warm := Color(1.0, 0.62, 0.2, 0.75)
	var out := Color(1.0, 0.35, 0.05, 0.0)
	var tri := func(a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color) -> void:
		for v: Array in [[a, ca], [b, cb], [c, cc]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	var spikes := randi_range(5, 7)
	for i in spikes:
		var a := TAU * (i + randf_range(-0.3, 0.3)) / spikes
		var tip := Vector3(cos(a), sin(a), randf_range(-0.7, -0.2)) * randf_range(0.3, 0.62)
		var side := Vector3(-sin(a), cos(a), 0) * randf_range(0.06, 0.11)
		var mid := tip * 0.35
		tri.call(Vector3.ZERO, hot, mid - side, warm, mid + side, warm)
		tri.call(mid - side, warm, tip, out, mid + side, warm)
	for i in 3:
		var side := Vector3(cos(i * PI / 3), sin(i * PI / 3), 0) * randf_range(0.10, 0.16)
		var mid := Vector3(0, 0, -randf_range(0.28, 0.4))
		var tip := Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), -randf_range(0.8, 1.15))
		tri.call(Vector3.ZERO, hot, mid - side, warm, mid + side, warm)
		tri.call(mid - side, warm, tip, out, mid + side, warm)
	return st.commit()


## Nuvenzinha de poeira na cor do que foi atingido.
func puff(pos: Vector3, c: Color, grow := 4.0, life := 0.35) -> void:
	_spawn(_puff, _dust(c), Transform3D(Basis.from_scale(Vector3.ONE * (0.1 if grow <= 4.0 else 0.22)), pos), life, grow)


## Onda que se abre na superfície do rio.
func ripple(pos: Vector3, size: float) -> void:
	if Game.camera == null or Game.camera.eye().distance_to(pos) > 40.0:
		return
	var m := _glow(Color(0.70, 0.73, 0.64, 0.22))
	m.albedo_texture = _hoop
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 1 # por cima da água, que também é transparente
	_spawn(_puff, m, Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * size * 0.3), Vector3(pos.x, Relief.WATER + 0.015, pos.z)), 1.5, 3.6)


## Barro espirrado pela roda.
func mud(pos: Vector3, power: float) -> void:
	if _mud_mat == null:
		_mud_mat = _drop_mat.duplicate()
		_mud_mat.albedo_color = Color(0.17, 0.11, 0.06, 0.95)
	splash(pos, power, _mud_mat)


var _mud_mat: StandardMaterial3D
var _sheet_mat: StandardMaterial3D


## A lâmina de água barrenta que o pneu joga para o lado ao cortar a poça.
func sheet(pos: Vector3, way: Vector3, power: float) -> void:
	if Game.camera == null or Game.camera.eye().distance_to(pos) > 40.0:
		return
	if _sheet_mat == null:
		_sheet_mat = _drop_mat.duplicate()
		_sheet_mat.albedo_color = Color(0.40, 0.31, 0.21, 0.42)
	var p := CPUParticles3D.new()
	p.mesh = _drop
	p.material_override = _sheet_mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = true
	p.explosiveness = 0.82
	p.amount = int(12 + 16 * power)
	p.lifetime = 0.6
	p.direction = (way.normalized() + Vector3.UP * 0.75).normalized()
	p.spread = 20.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 1.2 + 1.2 * power
	p.initial_velocity_max = 2.2 + 3.0 * power
	p.scale_amount_min = 1.6
	p.scale_amount_max = 4.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## Respingos: gotas que sobem e caem.
func splash(pos: Vector3, power: float, drops: Material = null) -> void:
	if Game.camera == null or Game.camera.eye().distance_to(pos) > 45.0:
		return
	var p := CPUParticles3D.new()
	p.mesh = _drop
	p.material_override = drops if drops else _drop_mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(10 + 22 * power)
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 48.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 1.0 + 1.0 * power
	p.initial_velocity_max = 1.8 + 3.2 * power
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.14
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


func explosion(pos: Vector3, radius: float) -> void:
	var up := pos + Vector3.UP * 0.5
	for i in 5: # bola de fogo: manchas macias que se somam
		var hot := _dust(Color(1.0, 0.55 + 0.08 * i, 0.18 + 0.05 * i, 0.9))
		hot.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var off := Vector3(randf_range(-1, 1), randf_range(-0.2, 0.9), randf_range(-1, 1)) * radius * 0.11
		_spawn(_puff, hot, Transform3D(Basis.from_scale(Vector3.ONE * 1.7), up + off * 1.8), 0.38 + i * 0.05, radius * 0.5)
	for i in 6:
		var o := Vector3(randf_range(-1, 1), randf_range(0.2, 1.4), randf_range(-1, 1)) * radius * 0.35
		_spawn(_puff, _dust(Color(0.24, 0.2, 0.15, 0.85)), Transform3D(Basis.IDENTITY, up + o), 1.6, radius * 0.7)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 9.0
	l.omni_range = radius * 3.5
	add_child(l)
	l.global_position = up + Vector3.UP
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func ring(pos: Vector3, radius: float, c: Color, life: float) -> void:
	var st := SurfaceTool.new() # fita que acompanha o relevo
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 65:
		var out := Vector3(cos(TAU * i / 64.0), 0, sin(TAU * i / 64.0))
		for r: float in [radius, radius - 0.14]:
			var p := out * r
			p.y = maxf(Ragdoll.ground(pos + p), Relief.WATER) + 0.12 - pos.y
			st.add_vertex(p)
	var m := _glow(c)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_spawn(st.commit(), m, Transform3D(Basis.IDENTITY, pos), life)


# --- cápsulas ejetadas ------------------------------------------------------------

func _make_shell(id: String) -> ArrayMesh:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.86, 0.62, 0.24)
	brass.metallic = 0.6
	brass.roughness = 0.3
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.62, 0.10, 0.07)
	red.roughness = 0.5
	var r: float = SHELLS[id][0]
	var l: float = SHELLS[id][1]
	var out := ArrayMesh.new()
	# corpo e culote; no cartucho de escopeta, o corpo é vermelho
	for part: Array in [[r, l, 0.0, red if id == "cartucho" else brass], [r * 1.12, l * (0.25 if id == "cartucho" else 0.08), l * 0.46, brass]]:
		var c := CylinderMesh.new()
		c.top_radius = part[0]
		c.bottom_radius = part[0]
		c.height = part[1]
		c.radial_segments = 8
		c.rings = 1
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(c, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, part[2])))
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, part[3])
	return out


func shell(id: String, pos: Vector3, vel: Vector3, basis: Basis) -> void:
	if Game.camera == null or Game.camera.eye().distance_to(pos) > 30.0:
		return
	var n: MeshInstance3D
	if _shells.size() >= MAX_SHELLS: # reaproveita a mais antiga
		n = _shells.pop_front().node
	else:
		n = MeshInstance3D.new()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	n.mesh = _shell_mesh[id]
	n.global_transform = Transform3D(basis.orthonormalized(), pos)
	_shells.append({"node": n, "vel": vel, "spin": Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-6, 6)), "left": 8.0, "rest": false, "r": SHELLS[id][0]})


func clear_shells() -> void:
	for s in _shells:
		s.node.queue_free()
	_shells.clear()


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	for n in _flashes.keys():
		if not is_instance_valid(n):
			_flashes.erase(n)
			continue
		_flashes[n] -= 1
		if _flashes[n] <= 0:
			n.visible = false
			_flashes.erase(n)
	for i in range(_shells.size() - 1, -1, -1):
		var s := _shells[i]
		var n: MeshInstance3D = s.node
		s.left -= delta
		if s.left <= 0.0:
			n.queue_free()
			_shells.remove_at(i)
			continue
		if s.rest:
			continue
		s.vel.y -= 9.8 * delta
		n.global_position += s.vel * delta
		n.global_basis = Basis.from_euler(s.spin * delta) * n.global_basis
		var floor_y: float = Ragdoll.ground(n.global_position) + s.r
		var over_river := floor_y < Relief.WATER
		if n.global_position.y < floor_y and s.vel.y < 0.0:
			if over_river: # some na água
				s.left = 0.0
				continue
			n.global_position.y = floor_y
			if s.vel.y < -1.2:
				Sfx.play_at("capsula", n.global_position)
			s.vel = Vector3(s.vel.x * 0.45, -s.vel.y * 0.32, s.vel.z * 0.45)
			s.spin *= 0.5
			if s.vel.length() < 0.5: # deita no chão
				s.rest = true
				n.global_basis = Basis(Vector3.UP, randf() * TAU)
