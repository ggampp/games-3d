extends Node3D
## Vitrine das árvores convertidas: de perto, na versão média e em imagem. Salva res://shots/arvore_<nome>.png.
## godot --path . res://tests/arvores.tscn [-- carvalho antigo ...]

const NAMES := ["antigo", "canforeira", "carvalho", "frondosa", "realista", "sentinela", "vermelha", "pinheiro"]


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	get_window().size = Vector2i(1500, 700)
	var world := World.new()
	add_child(world)
	world._begin()
	world._light()
	world.env.fog_enabled = false
	RenderingServer.global_shader_parameter_set("nevoa", Vector3(0, 0, 2))
	Relief.clear()
	world._mesh(world._box_mesh(Vector3(200, 1, 200)), world.mat(Color(0.12, 0.09, 0.05)), Vector3(0, -0.5, 0))
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	var only := Array(OS.get_cmdline_user_args())
	for id: String in NAMES:
		if not only.is_empty() and id not in only:
			continue
		var h := 12.0
		var all := Node3D.new()
		add_child(all)
		var parts: Dictionary = world.tree_parts(id, Color(0.60, 0.68, 0.70))
		for i in 2:
			for p: Array in [[["casca", "casca_leve"][i], parts.bark], [["folhas", "folhas_leve"][i], parts.leaf]]:
				var n := MeshInstance3D.new()
				n.mesh = parts[p[0]]
				n.material_override = p[1]
				n.scale = Vector3.ONE * h
				n.position = Vector3(-7.5 + i * 15, 0, 0)
				all.add_child(n)
		cam.look_at_from_position(Vector3(0, 3, -24), Vector3(0, 6.2, 0))
		await _shot("arvore_%s" % id)
		cam.look_at_from_position(Vector3(-5.2, 1.7, -5.5), Vector3(-7.5, 4.2, 0))
		await _shot("arvore_%s_perto" % id)
		all.queue_free()
	get_tree().quit()


func _shot(id: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % id)
