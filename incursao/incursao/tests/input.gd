extends Node
## Confere teclado e mouse de verdade, passando pelo mapa de teclas.

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await wait(0.3)
	tap(KEY_ENTER)
	await wait(0.4)
	var fails := 0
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
	fails += check("W e Shift correm", Game.player.global_position.distance_to(at) > 3.5)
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
