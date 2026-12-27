extends Node
## Mapa da missão. Regras e fotos: godot --path . res://tests/mapa.tscn -- 3 [tema=serra]   Salva res://shots/mapa_<tema>_3.png:
## minimapa no começo, carta antes e depois de achar o acampamento, minimapa em combate; e o tempo que ele leva.

var fails := 0
var main: Node


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func wait(secs: float) -> void:
	for i in int(secs * 60.0):
		await get_tree().process_frame


func snap(sheet: Image, n: int) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im, Rect2i(0, 0, 1280, 720), Vector2i(n % 2 * 1280, n / 2 * 720))


func ms() -> float:
	Engine.max_fps = 0
	await wait(0.3)
	var t := Time.get_ticks_usec()
	for i in 90:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 90e3


func _ready() -> void:
	seed(3)
	Missions.file = "user://progresso_teste.cfg"
	Arsenal.file = "user://arsenal_teste.cfg"
	var n := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("tema="):
			Missions.file = "user://progresso_teste_%s.cfg" % a.trim_prefix("tema=")
			Themes.use(a.trim_prefix("tema="))
			Missions.save() # senão o jogo volta ao tema guardado
		else:
			n = int(a)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", n - 1)
	script.set("skip_title", true)
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	var sheet := Image.create(2560, 1440, false, Image.FORMAT_RGB8)
	await wait(1.0)
	var with := await ms()
	await press(KEY_N)
	check("N esconde o minimapa", not FieldMap.show_mini)
	var without := await ms()
	await press(KEY_N)
	print("minimapa: %.2f ms por quadro (%.1f com, %.1f sem)" % [with - without, with, without])
	Engine.max_fps = 60
	await snap(sheet, 0)
	await press(KEY_M)
	check("M abre o mapa e para o jogo", main.screen == main.Screen.FIELD and get_tree().paused)
	check("o acampamento está na área provável", Game.phase != Game.Phase.LOCATE or Game.flat_dist(FieldMap.guess(), World.CAMP) + World.CAMP_R < FieldMap.DOUBT + 1.0)
	await wait(0.2)
	await snap(sheet, 1)
	await press(KEY_M)
	check("M fecha e o jogo continua", main.screen == main.Screen.PLAY and not get_tree().paused)
	Game.locate_camp()
	Game.player.global_position = Relief.on(World.CAMP + Vector3(3, 0, 34), 0.1)
	for i in 5:
		Game.enemies[i].marked = 30.0
	await wait(1.2)
	await snap(sheet, 2)
	await press(KEY_M)
	await wait(0.2)
	await snap(sheet, 3)
	await press(KEY_ESCAPE)
	check("Esc também fecha, sem abrir a pausa", main.screen == main.Screen.PLAY)
	sheet.save_png("res://shots/mapa_%s_%d.png" % [Themes.id, n])
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)
