extends Node
## Compara o chão do jogo em blocos com o Terrain3D, no mesmo relevo e com a luz de uma fase.
## O addon não fica no projeto: para medir de novo, baixe o Terrain3D e ponha em res://addons/terrain_3d.
## Medido em 2026-12-27, na UHD 770, a pé, guiando e do alto, em ms da placa: nosso 6,1 / 4,8 / 8,0;
## Terrain3D 15,3 / 15,6 / 22,7; com o shader leve dele 9,8 / 8,7 / 11,8; malha dele e pintura nossa 6,2 / 6,2 / 9,2.
## godot --path . res://tests/terreno3d.tscn -- nosso|t3d|t3d_leve|t3d_nosso [lado=1024] [corte=0]
## nosso: malha em blocos com shaders/ground.gdshader. t3d: Terrain3D com o shader dele.
## t3d_leve: Terrain3D com o shader leve dele. t3d_nosso: malha do Terrain3D com a pintura do nosso chão. corte: até onde os blocos aparecem.
## Mede a placa de vídeo e o quadro inteiro, a pé e do alto, e salva shots/terreno3d_<modo>.jpg.

const TILE := 32

var side := 1024
var grid := PackedFloat32Array()
var cam: Camera3D


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var mode: String = args.pop_front() if args else "nosso"
	if mode != "nosso" and not ClassDB.class_exists("Terrain3D"):
		print("Falta o Terrain3D: ponha o addon em res://addons/terrain_3d e abra o projeto no editor uma vez.")
		get_tree().quit(1)
		return
	var cut := 0.0
	for a: String in args:
		if a.begins_with("lado="):
			side = int(a.trim_prefix("lado="))
		elif a.begins_with("corte="):
			cut = float(a.trim_prefix("corte="))
	Missions.file = "user://progresso_terreno3d.cfg"
	Themes.use(Themes.FIRST)
	Missions.save()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", 0)
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	main.hud.visible = false
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	# da fase ficam só a luz e o céu
	var w := Game.world
	var gm: ShaderMaterial
	for n in w.get_children():
		if n is MeshInstance3D and gm == null and n.material_override is ShaderMaterial and n.material_override.shader == Terrain.shade("ground"):
			gm = n.material_override
		if n is Light3D or n is WorldEnvironment:
			continue
		if n is Node3D:
			n.visible = false
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for o in Game.squad:
		o.visible = false
		o.process_mode = Node.PROCESS_MODE_DISABLED
	var t0 := Time.get_ticks_msec()
	_heights()
	var made := Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	var holder := Node3D.new()
	add_child(holder)
	match mode:
		"nosso":
			_ours(holder, gm, cut)
		"t3d":
			_theirs(holder, null)
		"t3d_nosso":
			_theirs(holder, gm)
		"t3d_leve":
			_theirs(holder, gm, true)
	print("%s, lado %d: alturas em %d ms, chão montado em %d ms" % [mode, side, made, Time.get_ticks_msec() - t0])
	cam = Camera3D.new()
	cam.fov = 68.0
	cam.far = 260.0
	add_child(cam)
	cam.make_current()
	var t3d := holder.get_child(0) if mode != "nosso" else null
	if t3d:
		t3d.call("set_camera", cam)
	var sheet := Image.create(960 * 3, 540, false, Image.FORMAT_RGB8)
	var views := [["a pé", Vector3(40, 1.7, 60), -0.06, 0.6], ["guiando", Vector3(-120, 2.4, -200), -0.12, 2.4], ["do alto", Vector3(200, 32.0, 150), -0.45, 4.0]]
	for i in views.size():
		var v: Array = views[i]
		cam.position = Vector3(v[1].x, at(v[1].x, v[1].z) + v[1].y, v[1].z)
		cam.rotation = Vector3(v[2], v[3], 0)
		await get_tree().create_timer(1.0).timeout
		var gpu := await _gpu(120)
		var t := Time.get_ticks_usec()
		for f in 60:
			await get_tree().process_frame
		var whole := (Time.get_ticks_usec() - t) / 60000.0
		# o mesmo, andando: é quando a malha que acompanha a câmera trabalha
		var from := cam.position
		var worst := 0.0
		t = Time.get_ticks_usec()
		for f in 90:
			var t1 := Time.get_ticks_usec()
			var p := from + Vector3(sin(v[3]), 0, cos(v[3])) * -0.25 * f
			cam.position = Vector3(p.x, at(p.x, p.z) + v[1].y, p.z)
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t1) / 1000.0)
		var moving := (Time.get_ticks_usec() - t) / 90000.0
		cam.position = from
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(i * 960, 0))
		print("%s, %s: placa %.2f ms, quadro %.2f ms, andando %.2f ms (pior %.1f), triângulos %d, chamadas %d" % [mode, v[0], gpu, whole, moving, worst,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	sheet.save_jpg("res://shots/terreno3d_%s.jpg" % mode, 0.92)
	print("memória de vídeo: %.0f MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0))
	DirAccess.remove_absolute(Missions.file)
	get_tree().quit()


func _gpu(frames: int) -> float:
	var ms := []
	for f in frames:
		await get_tree().process_frame
		ms.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
	ms.sort()
	return ms[ms.size() / 2]


## Morros como os da mata, com um vale de rio no meio.
func _heights() -> void:
	var hill := FastNoiseLite.new()
	hill.seed = 11
	hill.frequency = 0.022
	hill.fractal_octaves = 3
	var n := side + 1
	grid.resize(n * n)
	for j in n:
		for i in n:
			var x := i - side * 0.5
			var z := j - side * 0.5
			var h := 0.5 + 3.0 * maxf(0.0, hill.get_noise_2d(x, z) + 0.10) + 0.30 * hill.get_noise_2d(x * 5.0, z * 5.0) + 6.0 * hill.get_noise_2d(x * 0.2, z * 0.2 + 500.0)
			grid[j * n + i] = h - 1.95 * smoothstep(6.0, 2.0, absf(z - 10.0))


func at(x: float, z: float) -> float:
	var n := side + 1
	var i := clampi(int(x + side * 0.5), 0, side)
	var j := clampi(int(z + side * 0.5), 0, side)
	return grid[j * n + i]


func _normal(i: int, j: int) -> Vector3:
	var n := side + 1
	var a := clampi(i, 1, side - 1)
	var b := clampi(j, 1, side - 1)
	return Vector3(grid[b * n + a - 1] - grid[b * n + a + 1], 2.0, grid[(b - 1) * n + a] - grid[(b + 1) * n + a]).normalized()


## O chão do jogo: blocos de 32 m, um vértice por metro.
func _ours(holder: Node3D, gm: ShaderMaterial, cut: float) -> void:
	var n := side + 1
	var half := side * 0.5
	var idx := PackedInt32Array()
	for j in TILE:
		for i in TILE:
			var k := j * (TILE + 1) + i
			idx.append_array([k, k + 1, k + TILE + 1, k + 1, k + TILE + 2, k + TILE + 1])
	for tz in range(0, side, TILE):
		for tx in range(0, side, TILE):
			var vs := PackedVector3Array()
			var ns := PackedVector3Array()
			for j in range(tz, tz + TILE + 1):
				for i in range(tx, tx + TILE + 1):
					vs.append(Vector3(i - half, grid[j * n + i], j - half))
					ns.append(_normal(i, j))
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = vs
			a[Mesh.ARRAY_NORMAL] = ns
			a[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var node := MeshInstance3D.new()
			node.mesh = m
			node.material_override = gm
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if cut > 0.0:
				node.visibility_range_end = cut
			holder.add_child(node)


## O mesmo relevo no Terrain3D. Com `gm`, a malha é dele e a pintura é a do nosso chão.
func _theirs(holder: Node3D, gm: ShaderMaterial, light := false) -> void:
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	holder.add_child(t)
	var img := Image.create_from_data(side + 1, side + 1, false, Image.FORMAT_RF, grid.to_byte_array())
	img.crop(side, side)
	t.set("region_size", 256)
	t.get("material").set("world_background", 0)
	t.set("cast_shadows", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	t.get("data").call("import_images", [img, null, null], Vector3(-side * 0.5, 0, -side * 0.5), 0.0, 1.0)
	var soil: Dictionary = Themes.now.ground
	var i := 0
	for id: String in [soil.leaf, soil.moss, soil.mud]:
		var ta: Resource = ClassDB.instantiate("Terrain3DTextureAsset")
		var pair := _pack(id)
		ta.set("name", id)
		ta.set("albedo_texture", pair[0])
		ta.set("normal_texture", pair[1])
		ta.set("uv_scale", 0.36)
		t.get("assets").call("set_texture_asset", i, ta)
		i += 1
	if gm == null or light:
		t.get("material").set("auto_shader_enabled", true)
		if light:
			t.get("material").set("shader_override_enabled", true)
			t.get("material").set("shader_override", load("res://addons/terrain_3d/extras/shaders/lightweight.gdshader"))
		return
	# a parte de vértice e as normais são as do Terrain3D; a pintura é a de shaders/ground.gdshader
	var theirs := FileAccess.get_file_as_string("res://addons/terrain_3d/extras/shaders/minimum.gdshader")
	var ours := FileAccess.get_file_as_string("res://shaders/ground.gdshader")
	var uniforms := ours.substr(ours.find("#include"), ours.find("varying vec3 wpos") - ours.find("#include"))
	var paint := ours.substr(ours.find("void fragment() {") + 17)
	paint = paint.substr(0, paint.rfind("}"))
	var code := theirs.substr(0, theirs.find("// Apply PBR"))
	code = code.replace("// Varyings & Types", uniforms + "\n// Varyings & Types")
	code += "\tvec3 wpos = v_vertex;\n\tvec3 wn = w_normal;\n" + paint + "}\n"
	var sh := Shader.new()
	sh.code = code
	var mat: Resource = t.get("material")
	mat.set("shader_override_enabled", true)
	mat.set("shader_override", sh)
	for u: Dictionary in gm.shader.get_shader_uniform_list():
		mat.call("set_shader_param", u.name, gm.get_shader_parameter(u.name))


## Texturas no formato do Terrain3D: cor com altura no alfa, e relevo com aspereza no alfa.
func _pack(id: String) -> Array:
	var col := (load("res://art/mata/%s.png" % id) as Texture2D).get_image()
	var nor := (load("res://art/mata/%s_n.png" % id) as Texture2D).get_image()
	for im: Image in [col, nor]:
		if im.is_compressed():
			im.decompress()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGBA8)
	for y in col.get_height():
		for x in col.get_width():
			var n := nor.get_pixel(x, y)
			var c := col.get_pixel(x, y)
			c.a = n.b
			col.set_pixel(x, y, c)
			var nx := n.r * 2.0 - 1.0
			var ny := n.g * 2.0 - 1.0
			nor.set_pixel(x, y, Color(n.r, n.g, sqrt(maxf(0.0, 1.0 - nx * nx - ny * ny)) * 0.5 + 0.5, 0.9))
	col.generate_mipmaps()
	nor.generate_mipmaps()
	return [ImageTexture.create_from_image(col), ImageTexture.create_from_image(nor)]
