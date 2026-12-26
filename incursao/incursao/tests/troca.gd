extends Node
## Troca de fase com teclas de verdade, no jogo de verdade: título, campo de tiro, arsenal,
## pausa e volta ao título. Também mede o FPS do campo.
## godot --path . res://tests/troca.tscn

var fails := 0


func _ready() -> void:
	if get_parent() == get_tree().root and get_tree().current_scene == self: # sobrevive à troca de cena
		var d := Node.new()
		d.set_script(get_script())
		d.name = "teste"
		get_tree().root.add_child.call_deferred(d)
		return
	Arsenal.file = "user://arsenal_teste.cfg" # não mexe na escolha de quem joga
	DirAccess.remove_absolute(Arsenal.file)
	Missions.file = "user://progresso_teste.cfg"
	DirAccess.remove_absolute(Missions.file)
	process_mode = Node.PROCESS_MODE_ALWAYS
	await wait(0.2)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await wait(2.0)
	check("abre no título, com a base atrás", main().screen == 0 and Game.world is Base)
	get_viewport().get_texture().get_image().save_png("res://shots/campo_0_titulo.png")
	await tap(KEY_T)
	await wait(2.5)
	check("T no título abre o campo", main().screen == 1 and Game.world is ShootingRange and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var f := Game.world as ShootingRange
	var was := f.pick
	await tap(KEY_F)
	check("F troca o objeto", f.pick == was + 1)
	await tap(KEY_G)
	check("G troca a distância", f.far == 2)
	var gun: String = Game.player.weapon.model
	await tap(KEY_T)
	check("T troca a arma", Game.player.weapon.model != gun, Game.player.weapon.model)
	await tap(KEY_B)
	check("B abre o arsenal e pausa", main().screen == 4 and get_tree().paused)
	await tap(KEY_D)
	await tap(KEY_ENTER)
	check("Enter volta a atirar", main().screen == 1 and not get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	check("o campo não muda a escolha da missão", not FileAccess.file_exists(Arsenal.file))
	Engine.max_fps = 0
	await wait(0.5)
	var t := Time.get_ticks_usec()
	Input.action_press("fire")
	for i in 150:
		await get_tree().process_frame
	Input.action_release("fire")
	print("       FPS no campo, atirando: %d" % (150e6 / (Time.get_ticks_usec() - t)))
	Engine.max_fps = 60
	await tap(KEY_ESCAPE)
	check("Esc pausa", main().screen == 2)
	await tap(KEY_T)
	await wait(2.5)
	check("T na pausa volta para a base", main().screen == 1 and Game.world is Base and Game.phase == Game.Phase.BASE)
	# na base: anda até a mesa, abre o mapa com E, escolhe e parte
	var p := Game.player
	Input.action_press("fire")
	await wait(0.4)
	Input.action_release("fire")
	check("na base ninguém atira", p.ammo == p.weapon.mag and not p.aiming)
	p.global_position = Base.ARMORY + Vector3(2.0, 0.05, 0)
	await wait(0.3)
	await tap(KEY_E, 0.4)
	check("E na bancada abre o arsenal", main().screen == 4 and get_tree().paused)
	await tap(KEY_ENTER)
	check("sair do arsenal volta à base", main().screen == 1 and not get_tree().paused)
	p.global_position = Base.TABLE + Vector3(0, 0.05, 2.0)
	await wait(0.3)
	await tap(KEY_E, 0.4)
	check("E na mesa abre o mapa", main().screen == 5 and get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, main().screen)
	await tap(KEY_ESCAPE)
	check("Esc fecha o mapa", main().screen == 1 and not get_tree().paused)
	await tap(KEY_E, 0.4)
	check("a mesa continua lá para abrir de novo", main().screen == 5)
	main().mission = 0
	await tap(KEY_D)
	check("D passa para a próxima missão", main().mission == 1)
	var pin: Vector2 = main().hud._map_pin(Missions.LIST[3].at)
	check("clique no alfinete escolhe", not main().hud.map_click(main().hud.get_global_transform_with_canvas() * pin) and main().mission == 3)
	await tap(KEY_ENTER)
	await wait(4.0)
	check("Enter parte para a missão escolhida", main().screen == 1 and Game.goal() == "chefe" and Game.phase == Game.Phase.LOCATE and Game.enemies.size() == 13 and Game.boss != null)
	Game.finish(true, "teste")
	await wait(2.0)
	check("a tela final aparece", main().screen == 3)
	await tap(KEY_ENTER)
	await wait(3.0)
	check("Enter volta à base, com a missão marcada como cumprida", Game.world is Base and Missions.best.has("madeira") and Game.player.weapon.model == "fuzil")
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func main() -> Node:
	return get_tree().current_scene


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func tap(code: Key, hold := 0.12) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await wait(hold if down else 0.12)


func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout
