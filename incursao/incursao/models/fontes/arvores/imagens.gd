extends Node
## Fotografa cada árvore de 8 lados, em cor e em direção das folhas, para o nível distante de forest.gd.
## godot --path . res://models/fontes/arvores/imagens.tscn [-- carvalho palmeira ...]
## Rode de novo depois de mudar TREES ou a malha de uma árvore, e reimporte.

const TILE := 256


func _ready() -> void:
	var world := World.new()
	add_child(world)
	world._begin()
	var all := world.tree_species(true)
	var vp := SubViewport.new()
	vp.size = Vector2i(TILE * 2, TILE * 2)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.far = 200.0
	vp.add_child(cam)
	var only := Array(OS.get_cmdline_user_args())
	for kind: String in all:
		if not only.is_empty() and kind not in only:
			continue
		var s: Dictionary = all[kind]
		var size := Forest.frame(s)
		var tree := Node3D.new()
		vp.add_child(tree)
		# a moldura não é quadrada: a árvore é esticada até caber no quadrado e o jogo desfaz
		var fit := Basis.from_scale(Vector3(size.y / size.x, 1, size.y / size.x))
		var mats: Array[ShaderMaterial] = []
		for p: Array in [[s.get("casca"), s.trunk0, s.get("bark"), false], [s.crown, s.crown0, s.leaf, true]]:
			if p[0] == null:
				continue
			var n := MeshInstance3D.new()
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/tree_bake.gdshader")
			m.set_shader_parameter("skin", p[2].get_shader_parameter("skin"))
			var tone: Variant = p[2].get_shader_parameter("tone")
			m.set_shader_parameter("tone", tone if tone != null else Vector3.ONE)
			m.set_shader_parameter("leaf", p[3])
			mats.append(m)
			n.mesh = p[0]
			n.material_override = m
			n.transform = Transform3D(fit, Vector3.ZERO) * p[1]
			tree.add_child(n)
		cam.size = size.y
		for mode in 2:
			for m in mats:
				m.set_shader_parameter("mode", mode)
			var sheet := Image.create(TILE * 4, TILE * 2, false, Image.FORMAT_RGBA8)
			for i in VIEWS:
				var a := TAU * i / VIEWS
				cam.position = Vector3(sin(a) * size.y * 4.0, size.y * 0.5, cos(a) * size.y * 4.0)
				cam.rotation = Vector3(0, a, 0)
				for f in 2:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				img.fix_alpha_edges()
				img.resize(TILE, TILE, Image.INTERPOLATE_BILINEAR)
				sheet.blit_rect(img, Rect2i(0, 0, TILE, TILE), Vector2i((i % 4) * TILE, (i / 4) * TILE))
			sheet.fix_alpha_edges()
			if mode == 1:
				sheet.convert(Image.FORMAT_RGB8)
			sheet.save_png("res://art/arvores/%s_longe%s.png" % [kind, "_n" if mode else ""])
		print("%s: %.1f x %.1f" % [kind, size.x, size.y])
		tree.queue_free()
	get_tree().quit()


const VIEWS := Forest.VIEWS
