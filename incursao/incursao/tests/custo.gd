extends Node
## Compara o custo de cada parte do cenário na mesma cena, alternando ligado e desligado.
## godot --path . res://tests/custo.tscn

func _ready() -> void:
	Engine.max_fps = 0 # mede sem o limite de 60 do jogo
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var w := Game.world
	var trees := w.forest.get_children()
	var plants := w.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D and n not in trees)
	var parts := {
		"tudo": func(_on: bool) -> void: pass,
		"sem grama": func(on: bool) -> void: w.grass.visible = on,
		"grama leve": func(on: bool) -> void: Grass.level = 0 if on else 1; w.grass.apply(),
		"árvores sem sombra": func(on: bool) -> void: for n in trees: if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: n.visible = on,
		"sem árvores": func(on: bool) -> void: for n in trees: n.visible = on,
		"sem imagens de longe": func(on: bool) -> void: for k: Dictionary in w.forest.kinds.values(): k.far.visible_instance_count = -1 if on else 0,
		"sem copas médias": func(on: bool) -> void: for k: Dictionary in w.forest.kinds.values(): k.mid_leaf.visible_instance_count = k.mid if on else 0,
		"sem copas perto": func(on: bool) -> void: for k: Dictionary in w.forest.kinds.values(): k.near_leaf.visible_instance_count = k.near if on else 0,
		"sem outras plantas": func(on: bool) -> void: for n in plants: n.visible = on,
	}
	for v: Array in [["trilha", Vector3(0, 0, 96), 0.0], ["mata", Vector3(9, 0, 44), -0.4], ["perto do acampamento", Vector3(5, 0, -10), 0.12]]:
		Game.player.global_position = v[1]
		Game.camera.yaw = v[2]
		Game.camera.pitch = -0.12
		await get_tree().create_timer(1.0).timeout
		var ms := {}
		for round in 4:
			for k: String in parts:
				parts[k].call(false)
				for i in 4:
					await get_tree().process_frame
				var t := Time.get_ticks_usec()
				for i in 14:
					await get_tree().process_frame
				ms[k] = minf(ms.get(k, INF), (Time.get_ticks_usec() - t) / 14000.0)
				parts[k].call(true)
		for k: String in ms:
			print("%s, %s: %.1f ms" % [v[0], k, ms[k]])
	get_tree().quit()
