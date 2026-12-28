extends Node
## As bases da Amazônia: monta cada uma, muda de estado no mapa e parte para uma fase de outro estado.
## godot --headless --fixed-fps 60 --path . res://tests/bases.tscn   Com janela, salva res://shots/bases.jpg.

var fails := 0


func _ready() -> void:
	Missions.free = true # aqui se entra em qualquer fase
	if get_parent() == get_tree().root and get_tree().current_scene == self: # sobrevive à troca de cena
		var d := Node.new()
		d.set_script(get_script())
		d.name = "teste"
		get_tree().root.add_child.call_deferred(d)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	Missions.file = "user://progresso_bases.cfg"
	Arsenal.file = "user://arsenal_bases.cfg"
	DirAccess.remove_absolute(Missions.file)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("skip_title", true)
	await wait(0.2)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await ready_base()
	var sheet := Image.create(640 * 3, 360 * 3, false, Image.FORMAT_RGB8)
	var ids: Array = Themes.now.bases.map(func(b: Dictionary) -> String: return b.id)
	for n in ids.size():
		if n > 0:
			main().open_map()
			main().pick_base(1)
			main().go("base")
			await ready_base()
		var b: Dictionary = Themes.now.bases[n]
		var land := NavigationServer3D.map_get_closest_point(get_viewport().find_world_3d().navigation_map, Game.heli.door())
		check("%s, com a mata e a hora dela" % b.name, Game.world.here == b and Game.world.clima == b.clima and Themes.home() == b.name and main().mission in Missions.of_base(b.id), [Themes.home(), main().mission])
		check("   da mesa se chega ao helicóptero", Game.flat_dist(land, Game.heli.door()) < 1.5, land)
		if DisplayServer.get_name() != "headless":
			await wait(1.0)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(n % 3 * 640, n / 3 * 360))
	if DisplayServer.get_name() != "headless":
		sheet.save_jpg("res://shots/bases.jpg", 0.92)
	# da última base, uma fase do Acre
	main().open_map()
	var goal: int = Missions.of_base("envira")[1]
	main().pick_mission(goal)
	check("escolher uma fase de outro estado troca a base no mapa, não o pátio", Themes.post.id == "envira" and Game.world.here.id == ids[-1])
	main().launch()
	await ready_base()
	await wait(0.6)
	check("partir leva para a base de lá, com o helicóptero já ligado", Game.world.here.id == "envira" and Game.boarding and Game.heli.power == 1.0 and main().mission == goal, [Themes.home(), Game.boarding, main().mission])
	main().open_map()
	main().pick_base(1)
	var far := Missions.distance(Missions.of_base("envira")[0])
	check("a distância sai da base da fase", far > 200 and far < 700, far)
	Themes.id = ""
	Missions.restore()
	check("a base escolhida fica guardada", Themes.post.id == "mutum", Themes.post.id)
	DirAccess.remove_absolute(Missions.file)
	DirAccess.remove_absolute(Arsenal.file)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func main() -> Node:
	return get_tree().current_scene


func ready_base() -> void:
	await wait(0.3)
	for i in 600:
		if main() and main().get("screen") == 1 and Game.world is Base and Game.heli:
			break
		await wait(0.02)
	main().auto = true # perder o foco da janela não pausa
	await wait(0.4)


func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1
