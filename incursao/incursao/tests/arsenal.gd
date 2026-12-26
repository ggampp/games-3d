extends Node
## Tela do arsenal com cada personagem e arma. Salva res://shots/arsenal.png (e _grande.png).
## godot --path . res://tests/arsenal.tscn

func _ready() -> void:
	Arsenal.file = "user://arsenal_teste.cfg"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	main._open_arsenal()
	var sheet := Image.create(1600, 1350, false, Image.FORMAT_RGB8)
	var cases := [[1, 0, 9], [1, 1, 2], [0, 0, 0], [0, 1, 0], [2, 0, 0], [2, 1, 0]] # personagem, lado, quantas armas adiante
	for n in cases.size():
		main.pick = cases[n][0]
		main.pick_slot = cases[n][1]
		if cases[n][2]:
			main.choose(main.pick, cases[n][2])
		await get_tree().create_timer(1.6).timeout
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if n == 0:
			im.save_png("res://shots/arsenal_grande.png")
		im.resize(800, 450, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 800, 450), Vector2i(n % 2 * 800, n / 2 * 450))
	sheet.save_png("res://shots/arsenal.png")
	Engine.max_fps = 0
	await get_tree().create_timer(0.3).timeout
	var t := Time.get_ticks_usec()
	for i in 120:
		await get_tree().process_frame
	print("arsenal: %.1f ms por quadro" % ((Time.get_ticks_usec() - t) / 120e3))
	await _mouse(main)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


## Cliques de verdade nas miniaturas, abas e setas; arrastar gira; sair devolve a mata.
func _mouse(main: Node) -> void:
	main.pick = 1
	main.pick_slot = 0
	var o := Game.squad[1]
	await _click(main, main.hud._arsenal_thumb(0).get_center())
	check("clicar na primeira miniatura volta à arma de origem", o.guns[0].model == "fuzil", o.guns[0].model)
	await _click(main, main.hud._arsenal_thumb(4).get_center())
	check("clicar em outra miniatura escolhe aquela", o.guns[0].model == Arsenal.options("lider")[4], o.guns[0].model)
	check("o avatar segura a escolhida", main.stage.rigs.lider.model == o.guns[0].model, main.stage.rigs.lider.model)
	await _click(main, main.hud._arsenal_arrow(1).get_center())
	check("seta passa para a próxima", o.guns[0].model == Arsenal.options("lider")[5], o.guns[0].model)
	await _click(main, main.hud._arsenal_slot(1).get_center())
	check("aba da secundária põe a pistola nas mãos com o gesto", main.pick_slot == 1 and main.stage.rigs.lider.duo.u >= 0.0 and main.stage.rigs.lider.model == o.guns[1].model)
	await _click(main, main.hud._arsenal_tab(2).get_center())
	check("retrato troca o personagem", main.pick == 2 and main.stage.rigs.pesado.visible and not main.stage.rigs.lider.visible)
	_button(main, Vector2(450, 500), true)
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(100, 0)
	main._arsenal_input(m)
	_button(main, Vector2(550, 500), false)
	check("arrastar gira o personagem", main.stage.yaw > 0.9, main.stage.yaw)
	main._arsenal_input(m)
	check("solto, para de girar", main.stage.yaw < 1.1, main.stage.yaw)
	main.screen = main.Screen.TITLE
	await get_tree().process_frame
	await get_tree().process_frame
	check("ao sair, o palco para e a mata volta", not get_viewport().disable_3d and main.stage.render_target_update_mode == SubViewport.UPDATE_DISABLED)


var fails := 0


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func _button(main: Node, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = main.hud.get_global_transform_with_canvas() * at
	main._arsenal_input(e)


func _click(main: Node, at: Vector2) -> void:
	_button(main, at, true)
	_button(main, at, false)
	for i in 3:
		await get_tree().process_frame
