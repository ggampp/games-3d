extends Node
## O controle de videogame, com botões e analógicos simulados: andar, mirar, atirar, menus, mapa, dicas e vibração.
## godot --path . res://tests/controle.tscn       Sem janela, só as regras; com ela, salva shots/controle_*.png

var fails := 0


func _ready() -> void:
	if get_tree().current_scene == self: # sobrevive à troca de cena
		var d := Node.new()
		d.set_script(get_script())
		get_tree().root.add_child.call_deferred(d)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	Missions.file = "user://progresso_controle.cfg"
	Arsenal.file = "user://arsenal_controle.cfg"
	Options.file = "user://opcoes_controle.cfg"
	Missions.free = true
	await wait(0.1)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await wait(1.5)
	Contato.active = false
	await _menus()
	await _base()
	await _mission()
	for f in [Missions.file, Arsenal.file, Options.file]:
		DirAccess.remove_absolute(f)
	print("RESULTADO: %d falha(s)" % fails)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit(1 if fails else 0)


func _menus() -> void:
	var m: PauseMenu = main().menu
	check("na tela inicial as dicas são do teclado", not Controls.pad and Controls.hint("E", "X") == "E")
	await tap(JOY_BUTTON_DPAD_DOWN)
	check("o direcional desce a lista e troca as dicas", m.at == 1 and Controls.pad and Controls.hint("E", "X") == "X", m.at)
	axis(JOY_AXIS_LEFT_Y, 1.0)
	await wait(0.1)
	check("o analógico desce um só por toque", m.at == 2, m.at)
	await wait(0.6)
	check("segurado, continua descendo", m.at > 3, m.at)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await tap(JOY_BUTTON_BACK)
	check("View abre o guia na folha do controle", m.page == "comandos" and m.at == 2)
	await snap("guia")
	await tap(JOY_BUTTON_B)
	check("B volta", m.page == "titulo")
	m.enter("opcoes")
	m.at = m.rows().find_custom(func(r: Dictionary) -> bool: return r.get("id", "") == "mira")
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check("a mira do controle muda em Opções", Options.now.mira == 6, Options.now.mira)
	await tap(JOY_BUTTON_DPAD_LEFT)
	var boxes := m.boxes(m.rows())
	check("as opções cabem na tela", (boxes[-1] as Rect2).end.y < m.back_box(main().hud).position.y, "%d de %d" % [(boxes[-1] as Rect2).end.y, m.back_box(main().hud).position.y])
	await snap("opcoes")
	await tap(JOY_BUTTON_B)
	m.at = 0
	await tap(JOY_BUTTON_A)
	check("A entra na base", main().screen == 1 and main().mode == "base")


func _base() -> void:
	var o := Game.player
	var from := o.global_position
	axis(JOY_AXIS_LEFT_Y, -1.0)
	await wait(0.8)
	var walked := Game.flat_dist(o.global_position, from)
	check("o analógico anda", walked > 1.0, "%.1f m" % walked)
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await wait(0.2)
	var yaw := Game.camera.yaw
	axis(JOY_AXIS_RIGHT_X, 1.0)
	await wait(0.5)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	check("o da direita gira a câmera", yaw - Game.camera.yaw > 0.8, "%.2f rad" % (yaw - Game.camera.yaw))
	yaw = Game.camera.yaw
	axis(JOY_AXIS_RIGHT_X, 0.12)
	await wait(0.3)
	axis(JOY_AXIS_RIGHT_X, 0.0)
	check("a folga do analógico não gira nada", is_equal_approx(yaw, Game.camera.yaw))
	await tap(JOY_BUTTON_START)
	check("Start pausa", main().screen == 2 and get_tree().paused)
	await tap(JOY_BUTTON_START)
	check("e volta", main().screen == 1 and not get_tree().paused)
	main().open_map()
	var was: int = main().mission
	await tap(JOY_BUTTON_DPAD_RIGHT)
	check("no mapa, o direcional troca a missão", main().mission != was)
	await tap(JOY_BUTTON_X)
	check("X abre a carta", main().hud.region)
	await snap("mapa")
	await tap(JOY_BUTTON_B)
	await tap(JOY_BUTTON_B)
	check("B fecha a carta e depois o mapa", main().screen == 1 and not main().hud.region)
	main().open_arsenal()
	await wait(0.2)
	var who: int = main().pick
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check("no arsenal, RB troca o personagem", main().pick != who)
	await tap(JOY_BUTTON_A)


func _mission() -> void:
	main().mission = 1
	main().go("missao")
	await wait(3.0)
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var o := Game.player
	check("em missão, sem voo", main().screen == 1 and not Game.flying, main().screen)
	axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await wait(0.3)
	check("LT mira", o.aiming and Game.camera.cam.fov < 62.0, "%.0f" % Game.camera.cam.fov)
	var had := o.ammo
	axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await wait(0.5)
	axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	check("RT atira", o.ammo < had, had - o.ammo)
	await wait(0.6)
	await tap(JOY_BUTTON_X)
	check("X recarrega, longe de tudo", o.reload_left > 0.0)
	await wait(3.0)
	await tap(JOY_BUTTON_B)
	check("B agacha", o.crouching)
	await tap(JOY_BUTTON_B)
	var slot := o.slot
	await tap(JOY_BUTTON_Y)
	check("Y troca de arma", o.slot != slot)
	await wait(1.2)
	button(JOY_BUTTON_LEFT_STICK, true)
	axis(JOY_AXIS_LEFT_Y, -1.0)
	button(JOY_BUTTON_LEFT_STICK, false)
	await wait(0.7)
	check("L3 corre", Input.is_action_pressed("run") and o.velocity.length() > 4.0, "%.1f m/s" % o.velocity.length())
	axis(JOY_AXIS_LEFT_Y, 0.0)
	await wait(0.3)
	check("soltar o analógico para a corrida", not Input.is_action_pressed("run"))
	var offer := {"pos": o.global_position, "radius": 6.0, "time": 0.6, "only": "", "label": "Testar", "action": func() -> void: set_meta("feito", true)}
	Game.interactables.append(offer)
	await wait(0.2)
	await snap("missao")
	button(JOY_BUTTON_X, true)
	await wait(1.0)
	button(JOY_BUTTON_X, false)
	check("X segurado interage", has_meta("feito"))
	await tap(JOY_BUTTON_RIGHT_SHOULDER)
	check("RB passa ao próximo operador", Game.player != o, Game.player.id)
	await tap(JOY_BUTTON_BACK)
	check("View abre o mapa da missão", main().screen == 7)
	await tap(JOY_BUTTON_B)
	check("B fecha", main().screen == 1)
	check("os textos citam os botões", Controls.word("a Batedora pode marcá-lo com Q.") == "a Batedora pode marcá-lo com LB.")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_P
	k.pressed = true
	Input.parse_input_event(k)
	await wait(0.1)
	check("tocou no teclado, as dicas voltam", not Controls.pad and Controls.hint("E", "X") == "E")


func main() -> Node:
	return get_tree().current_scene


func button(b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func tap(b: JoyButton) -> void:
	button(b, true)
	await wait(0.06)
	button(b, false)
	await wait(0.12)


## Sem controle ligado, Input.get_joy_axis não vê o simulado: o teste diz o valor também a Controls.
func axis(a: JoyAxis, v: float) -> void:
	Controls.fake[a] = v
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func snap(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await wait(0.3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/controle_%s.png" % id)


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
