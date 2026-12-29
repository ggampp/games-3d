extends Node
## Carta da região: confere os dados das fases que a têm e fotografa a escolha da missão e o fim do voo.
## godot --path . res://tests/regiao.tscn [-- regras]   Salva shots/regiao_*.jpg

var fails := 0


func _ready() -> void:
	Missions.file = "user://progresso_regiao.cfg"
	Themes.use(Themes.FIRST)
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "base")
	script.set("mission", 0)
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await wait(1.0)
	var with := Missions.LIST.filter(RegionMap.has)
	check("todas as fases têm carta", with.size() == Missions.LIST.size(), with.size())
	for m: Dictionary in with:
		check(m.name, ResourceLoader.exists("res://temas/%s/regioes/%s.webp" % [Themes.id, m.id]) and m.region.km > 0.0 and m.region.x > 0.0 and m.region.x < 1.0
			and m.region.names.all(func(n: Array) -> bool: return n.size() == 4 and n[1] > 0.0 and n[1] < 1.0 and n[2] > 0.0 and n[2] < 1.0), m.region.names.size())
	main.open_map()
	await key("crouch")
	check("C abre a carta", main.hud.region)
	await wait(0.6)
	await photo("escolha")
	await key("pause")
	check("Esc fecha só a carta", not main.hud.region and main.screen == main.Screen.MAP)
	await wait(0.3)
	await photo("fechada")
	main.pick_mission(2)
	await key("crouch")
	check("a carta acompanha a fase escolhida", main.hud.region and RegionMap.picture(Missions.LIST[2]).resource_path.ends_with("javari.webp"))
	await wait(0.6)
	await photo("outra")
	main.pick_mission(9)
	await wait(0.4)
	await photo("maues")
	main.hud.region = false
	main.pick_mission(0)
	main.play()
	for u: float in [0.45, 0.70, 0.76, 0.88, 1.0]:
		main.trip = u
		await wait(0.2)
		await photo("voo_%03d" % roundi(u * 100))
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func key(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame


func photo(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://shots/regiao_%s.jpg" % id, 0.9)


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
