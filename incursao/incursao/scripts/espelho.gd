extends Node
## Reflexo nas poças da trilha. Uma segunda câmera, de cabeça para baixo em relação à água, fotografa a mata e o
## jipe; o chão da trilha (shaders/trilha.gdshader) cola essa foto na água. Para sair barato:
## só trabalha com poça à vista, a menos de LONGE metros; enquadra só o retângulo das poças, e não a tela;
## fotografa um quadro sim, outro não (a foto é recolocada pela posição, então não escorrega); e não faz sombra.

const LONGE := 24.0
const TAMANHO := Vector2i(320, 180)
const CADA := 2 ## fotografa a cada tantos quadros
const TROCA := 0.25 ## segundos para o reflexo aparecer ou sumir
const SO_ESPELHO := 1 << 20 ## fora do alcance da câmera do jogo, que vê 20 camadas
const SO_JOGO := 1 << 18 ## o que não aparece no espelho: a própria trilha e o sol com sombra (o capim já tem a camada dele)

var fotos := 0
var forca := 0.0
var vistas := 0 ## poças à vista
var vp := SubViewport.new()
var olho := Camera3D.new()
var _chao: ShaderMaterial
var _quadro := 0
var _nivel := 0.0


## Nada a fazer em fase sem trilha de veículo, com a trilha seca ou sem janela.
static func poe(mundo: World) -> Node:
	if mundo._pools == null or not Road.pits.any(func(p: Dictionary) -> bool: return p.level > -90.0) or DisplayServer.get_name() == "headless":
		return null
	var e: Node = (load("res://scripts/espelho.gd") as GDScript).new()
	mundo.add_child(e)
	e.prepara(mundo)
	return e


func prepara(mundo: World) -> void:
	process_priority = 1000 # depois da câmera do jogo
	_chao = mundo._pools
	vp.size = TAMANHO
	vp.use_hdr_2d = true
	vp.mesh_lod_threshold = 8.0
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.gui_disable_input = true
	add_child(vp)
	var env: Environment = mundo.env.duplicate()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.adjustment_enabled = false
	env.glow_enabled = false
	olho.environment = env
	olho.near = 0.1
	olho.far = 110.0
	olho.cull_mask = (0xFFFFF & ~SO_JOGO & ~Grass.LAYER) | SO_ESPELHO
	vp.add_child(olho)
	olho.make_current()
	for n: Node in mundo.get_children():
		if n.has_meta("trilha"):
			(n as VisualInstance3D).layers = SO_JOGO
		if n is DirectionalLight3D: # a mesma luz, sem o mapa de sombra, que custaria outra passada pela mata
			var sol := n.duplicate(0) as DirectionalLight3D
			sol.shadow_enabled = false
			sol.layers = SO_ESPELHO
			mundo.add_child(sol)
			(n as DirectionalLight3D).layers = SO_JOGO
	_chao.set_shader_parameter("espelho", vp.get_texture())


func _process(delta: float) -> void:
	_quadro += 1
	var cam := get_viewport().get_camera_3d()
	var vai: bool = Options.now.reflexo == 1 and cam != null and _enquadra(cam)
	forca = move_toward(forca, 1.0 if vai and fotos > 0 else 0.0, delta / TROCA)
	_chao.set_shader_parameter("reflete", forca)
	if not vai and vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Acha as poças à vista e aponta a câmera do espelho para elas. Falso se não há nenhuma.
func _enquadra(cam: Camera3D) -> bool:
	var de := cam.global_position
	var b := cam.global_basis.orthonormalized()
	var volta := cam.global_transform.affine_inverse()
	var alto := tan(deg_to_rad(cam.fov) * 0.5)
	var tela := get_viewport().get_visible_rect().size
	var largo := alto * tela.x / tela.y
	var lado := Rect2()
	var melhor := INF
	vistas = 0
	for p: Dictionary in Road.pits:
		if p.level < -90.0:
			continue
		var at := Vector3(p.at.x, p.level, p.at.y)
		var d := at.distance_to(de)
		if d > LONGE:
			continue
		var raio: float = p.r * p.long
		var onde := Rect2()
		var primeiro := true
		for k in 8: # o contorno da poça, em tangentes do ângulo
			var q := volta * (at + Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0)) * raio)
			if q.z > -0.35:
				q.z = -0.35
			var t := Vector2(q.x, q.y) / -q.z
			if primeiro:
				onde = Rect2(t, Vector2.ZERO)
				primeiro = false
			else:
				onde = onde.expand(t)
		onde = onde.intersection(Rect2(-largo, -alto, largo * 2.0, alto * 2.0))
		if not onde.has_area() or (volta * at).z > raio:
			continue
		vistas += 1
		lado = onde if lado.size == Vector2.ZERO else lado.merge(onde)
		if d < melhor: # a água da mais perto manda; nas outras, um palmo de diferença não se percebe
			melhor = d
			_nivel = p.level
	if vistas == 0:
		return false
	if _quadro % CADA != 0 and fotos > 0 and forca > 0.0:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return true
	lado = lado.grow(0.05) # a onda desvia o olhar um pouco para fora
	var forma := float(vp.size.x) / vp.size.y
	var meio := lado.get_center()
	var h := maxf(lado.size.y, lado.size.x / forma)
	# espelha a câmera: o que estava para cima fica para baixo, e a imagem sai invertida na vertical
	var x := Vector3(b.x.x, -b.x.y, b.x.z)
	var y := Vector3(-b.y.x, b.y.y, -b.y.z)
	var z := Vector3(b.z.x, -b.z.y, b.z.z)
	olho.global_transform = Transform3D(Basis(x, y, z), Vector3(de.x, 2.0 * _nivel - de.y, de.z))
	olho.set_frustum(h * olho.near, Vector2(meio.x, -meio.y) * olho.near, olho.near, olho.far)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	fotos += 1
	_chao.set_shader_parameter("espelho_de", olho.get_camera_projection() * Projection(olho.global_transform.affine_inverse()))
	_chao.set_shader_parameter("espelho_nivel", _nivel)
	return true
