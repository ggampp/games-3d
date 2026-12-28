extends Node
## Troca de fase com teclas de verdade, no jogo de verdade: título, campo de tiro, arsenal,
## pausa e volta ao título. Também mede o FPS do campo.
## godot --path . res://tests/troca.tscn

var fails := 0


func _ready() -> void:
	Missions.free = true # aqui se entra em qualquer fase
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
	await tap(KEY_D)
	await wait(2.5)
	check("D no título troca de base e continua no título", main().screen == 0 and Themes.post.id == "arara" and Game.world is Base and Game.world.clima == "neblina", [main().screen, Themes.post.id])
	await tap(KEY_A)
	await wait(2.5)
	check("A volta à primeira base", main().screen == 0 and Themes.post.id == "harpia" and Missions.of_base("harpia").size() == 7)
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
	var mine := Missions.of_base("harpia")
	check("D passa para a próxima missão da mesma base", main().mission == mine[1], main().mission)
	await tap(KEY_E)
	check("E muda de estado no mapa", Themes.post.id == "arara" and main().mission in Missions.of_base("arara"), [Themes.post.id, main().mission])
	await tap(KEY_Q)
	check("Q volta ao estado anterior", Themes.post.id == "harpia" and main().mission == mine[0])
	var pin: Vector2 = main().hud._map_pin(Missions.LIST[3].at)
	check("clique no alfinete escolhe", not main().hud.map_click(main().hud.get_global_transform_with_canvas() * pin) and main().mission == 3)
	await tap(KEY_W)
	check("W aumenta a dificuldade", Missions.hard == 2)
	await tap(KEY_S)
	check("S volta ao Normal, e a escolha fica guardada", Missions.hard == 1 and FileAccess.file_exists(Missions.file))
	await tap(KEY_ENTER)
	main().auto = true # daqui à decolagem, perder o foco da janela não pausa
	await wait(0.4)
	check("Enter chama a equipe para o helicóptero, sem sair da base", main().screen == 1 and Game.world is Base and Game.boarding and Game.heli.power == 1.0)
	await wait(9.0)
	check("os companheiros embarcam", Game.squad.filter(func(o: Operative) -> bool: return o.aboard()).size() == 2, Game.squad.map(func(o: Operative) -> Vector3: return o.global_position))
	Game.player.global_position = Game.heli.door() + Vector3(0, 0.05, 0)
	await wait(0.3)
	await shot("partida_1")
	await tap(KEY_E, 0.4)
	await wait(5.6)
	check("com os três a bordo, decola da base", Game.flying and Game.world is Base)
	await shot("partida_2")
	await wait(3.0)
	await shot("partida_3")
	for i in 400:
		if main().trip > 0.3:
			break
		await wait(0.02)
	check("depois da vista de fora, o helicóptero cruza o mapa até a missão", main().trip > 0.3 and main().trip < 0.6 and Game.world is Base, main().trip)
	await shot("partida_4")
	for i in 600:
		if Game.world is not Base and Game.flying:
			break
		await wait(0.02)
	await wait(0.4)
	check("a missão escolhida começa pelo ar", main().screen == 1 and Game.goal() == "chefe" and Game.flying and Game.heli.mode == Heli.Mode.ARRIVE and Game.squad.all(func(o: Operative) -> bool: return o.aboard()))
	await tap(KEY_ENTER)
	await wait(1.0)
	check("Enter pula o voo e a equipe já está no chão", not Game.flying and Game.phase == Game.Phase.LOCATE and Game.enemies.size() == Missions.foes(World.mission) and Game.boss != null and Game.squad.all(func(o: Operative) -> bool: return o.mount == null))
	Game.finish(true, "3 de 3 operadores extraídos depois de neutralizar o chefe.")
	await wait(0.6)
	check("a tela de resultado aparece", main().screen == 3)
	await shot("resultado")
	await wait(3.4)
	check("e fica cinco segundos", main().screen == 3, main().end_left)
	await wait(3.6)
	check("a equipe chega sentada e desce pela porta", Game.flying and Game.heli.on_ground())
	await wait(8.0)
	check("sem tocar em nada, volta à base, com a missão cumprida", not Game.flying and Game.world is Base and main().screen == 1 and Missions.best.has("madeira") and Game.player.weapon.model == "fuzil")
	check("a equipe já desceu, o comando está no pátio e o helicóptero desliga", Game.squad.all(func(o: Operative) -> bool: return o.mount == null) and Game.flat_dist(Game.player.global_position, Base.PAD) < 9.0 and Game.heli.power == 0.0 and Game.heli.spin < 1.0, [Game.heli.power, Game.heli.spin])
	await shot("volta")
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % id)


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
