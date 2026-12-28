extends Node
## Confere teclado e mouse de verdade, passando pelo mapa de teclas.

func _ready() -> void:
	Arsenal.file = "user://arsenal_teste.cfg" # não mexe na escolha de quem joga
	DirAccess.remove_absolute(Arsenal.file)
	(load("res://scripts/main.gd") as GDScript).set("mode", "missao") # sem passar pela base
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	var fails := 0
	tap(KEY_B)
	await wait(0.2)
	fails += check("B abre o arsenal", main.screen == main.Screen.ARSENAL and main.pick == 1)
	tap(KEY_D)
	await wait(0.2)
	fails += check("D passa para o AK-47", Game.player.weapon.model == "ak47")
	tap(KEY_1)
	tap(KEY_A)
	await wait(0.2)
	fails += check("1 e A dão à Batedora a última arma da lista", Game.squad[0].weapon.model == Arsenal.options("batedora")[-1])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = main.hud.get_global_transform_with_canvas() * main.hud._arsenal_arrow(1).get_center()
	Input.parse_input_event(click)
	await wait(0.2)
	fails += check("clique na seta troca a arma", Game.squad[0].weapon.model == "carabina_furtiva")
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	tap(KEY_2)
	tap(KEY_S)
	tap(KEY_D)
	await wait(0.2)
	fails += check("S passa para a secundária e D escolhe a Beretta", main.pick_slot == 1 and Game.player.guns[1].model == "beretta92" and Game.player.weapon.model == "ak47")
	Arsenal.chosen = {}
	Arsenal.restore()
	fails += check("a escolha fica guardada", Arsenal.model("lider") == "ak47" and Arsenal.model("lider", 1) == "beretta92")
	tap(KEY_A)
	tap(KEY_W)
	tap(KEY_A)
	tap(KEY_ENTER)
	await wait(0.2)
	fails += check("Enter volta ao título com a arma de origem", main.screen == main.Screen.TITLE and Game.player.weapon.model == "fuzil")
	tap(KEY_ENTER)
	await wait(0.4)
	fails += check("Enter começa e captura o mouse", main.screen == 1 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var yaw: float = Game.camera.yaw
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(200, 0)
	Input.parse_input_event(m)
	await wait(0.2)
	fails += check("mouse gira a câmera", Game.camera.yaw < yaw - 0.2)
	var at := Game.player.global_position
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await wait(1.0)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	print("      andou %.1f m a %d FPS" % [Game.player.global_position.distance_to(at), Engine.get_frames_per_second()])
	fails += check("W e Shift correm", Game.player.global_position.distance_to(at) > 3.5)
	tap(KEY_SPACE)
	await wait(0.35)
	fails += check("Espaço pula", Game.player.leap.busy())
	await wait(1.0)
	tap(KEY_1)
	await wait(0.2)
	fails += check("tecla 1 assume a Batedora", Game.player.id == "batedora")
	tap(KEY_TAB)
	await wait(0.2)
	fails += check("Tab passa ao próximo", Game.player.id == "lider")
	tap(KEY_C)
	await wait(0.2)
	fails += check("C agacha", Game.player.crouching)
	var ammo := Game.player.ammo
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	Input.parse_input_event(b)
	await wait(0.4)
	b = b.duplicate()
	b.pressed = false
	Input.parse_input_event(b)
	fails += check("clique atira", Game.player.ammo < ammo)
	tap(KEY_X)
	await wait(0.2)
	fails += check("X troca de arma", Game.player.weapon.model == "revolver")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await wait(0.2)
	fails += check("roda do mouse troca de arma", Game.player.weapon.model == "fuzil")
	tap(KEY_ESCAPE)
	await wait(0.2)
	fails += check("Esc pausa e solta o mouse", main.screen == 2 and get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/9_pausa.png")
	tap(KEY_ESCAPE)
	await wait(0.2)
	fails += check("Esc volta ao jogo", main.screen == 1 and not get_tree().paused)
	print("RESULTADO: %d falha(s)" % fails)
	DirAccess.remove_absolute(Arsenal.file)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().quit()


func check(what: String, ok: bool) -> int:
	print("%s  %s" % ["ok   " if ok else "FALHA", what])
	return 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: Key) -> void:
	key(code, true)
	key(code, false)
