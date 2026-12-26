extends Node3D
## Fotografa um GLB qualquer do disco, em quatro lados, e diz tamanho e número de faces.
## godot --path . res://tests/olhar.tscn -- caminho1.glb caminho2.glb   Salva res://shots/olhar.png.

var W := 420 ## `lado=900` nos argumentos aumenta
var H := 420
var inside := false ## `dentro`: a câmera fica no meio do modelo, para tendas
var out := "olhar" ## `saida=nome` muda o arquivo, para rodar vários ao mesmo tempo


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	for a in OS.get_cmdline_user_args():
		inside = inside or a == "dentro"
		if a.begins_with("saida="):
			out = a.trim_prefix("saida=")
		if a.begins_with("lado="):
			W = int(a.trim_prefix("lado="))
			H = W
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.62, 0.60, 0.56)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	vp.add_child(we)
	for a: float in [30.0, 200.0]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-35, a, 0)
		sun.light_energy = 1.4
		vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var files := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("lado=") and not a.begins_with("saida=") and a != "dentro")
	var sheet := Image.create(W * 4, H * files.size(), false, Image.FORMAT_RGB8)
	for row in files.size():
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(files[row], state) != OK:
			print("não abriu ", files[row])
			continue
		var n: Node3D = doc.generate_scene(state)
		vp.add_child(n)
		var box := AABB()
		var faces := 0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b := m.global_transform * m.mesh.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
			for s in m.mesh.get_surface_count():
				var ix: Variant = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
				faces += (ix.size() if ix else m.mesh.surface_get_array_len(s)) / 3
		print("%d. %s: %s m, %dk faces, esqueleto %s" % [row + 1, files[row].get_file(), box.size.snappedf(0.01), faces / 1000, not n.find_children("*", "Skeleton3D", true, false).is_empty()])
		var c := box.get_center()
		cam.size = maxf(box.size.y, maxf(box.size.x, box.size.z)) * 1.08
		for v in 4: # frente (+Z), lado direito, costas, três quartos
			cam.look_at_from_position(c + [Vector3(0, 0, 5), Vector3(5, 0, 0), Vector3(0, 0, -5), Vector3(3.2, 1.4, 3.6)][v], c)
			for f in 2:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(v * W, row * H))
		if inside: # de dentro: porta, fundo, um lado e o chão
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = 85
			cam.near = 0.05
			for v in 4:
				var e := Vector3(c.x, 1.6, c.z)
				cam.look_at_from_position(e, e + [Vector3(0, -0.15, 1), Vector3(0, -0.15, -1), Vector3(1, -0.3, 0), Vector3(-1, -0.3, 0)][v])
				for f in 2:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(v * W, row * H))
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		n.free()
	sheet.save_png("res://shots/%s.png" % out)
	get_tree().quit()
