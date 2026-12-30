extends Node
## Fotografa o acampamento inimigo de uma fase, do alto e à altura dos olhos, sem inimigos nem tela por cima.
## godot --path . res://tests/acampamentos.tscn -- <fase> [x z alvo_x alvo_z ...]
## `-- <fase> quebra` destrói cada objeto, um por um, e fotografa o que sobra (serve também com --headless).
## Salva res://shots/acamp_<fase>.jpg com seis vistas; com números no fim (em relação ao centro do acampamento), só essas.

const VIEWS := [[0.0, 27.0, 0.0, 0.0, 19.0], [0.0, 19.5, 0.5, 0.0, 1.7], [0.0, 3.0, -14.0, -6.0, 1.7], [0.0, 1.0, 14.0, -8.0, 1.7], [-1.0, -3.0, 0.0, -16.0, 1.7], [3.0, -4.0, -6.0, 14.0, 2.2]]

var cam := Camera3D.new()


func _ready() -> void:
	seed(5)
	var args := Array(OS.get_cmdline_user_args())
	Missions.file = "user://progresso_acampamentos.cfg"
	Themes.use(Themes.FIRST)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", int(args[0]) - 1)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().create_timer(0.8).timeout
	main.play()
	for e in Game.enemies:
		e.visible = false
		e.process_mode = Node.PROCESS_MODE_DISABLED
	for n in main.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	if "quebra" in args:
		args.erase("quebra")
		await _wreck()
	cam.fov = 62.0
	cam.far = 400.0
	add_child(cam)
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	var views := VIEWS
	if args.size() > 4:
		views = []
		for k in range(1, args.size() - 3, 4):
			views.append([float(args[k]), float(args[k + 1]), float(args[k + 2]), float(args[k + 3]), 1.7])
	var cols := 2 if views.size() > 1 else 1
	var sheet := Image.create(960 * cols, 540 * ceili(float(views.size()) / cols), false, Image.FORMAT_RGB8)
	for i in views.size():
		var v: Array = views[i]
		cam.position = World.in_camp(Vector2(v[0], v[1]), v[4])
		cam.look_at(World.in_camp(Vector2(v[2], v[3]), 1.2 if v[4] < 5.0 else 0.0))
		for f in 14:
			cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(i % cols * 960, i / cols * 540))
	sheet.save_jpg("res://shots/acamp_%s.jpg" % args[0], 0.88)
	get_tree().quit()


func _wreck() -> void:
	for o in Game.squad:
		o.global_position = World.START + Vector3.UP * 0.1
		o.process_mode = Node.PROCESS_MODE_DISABLED
	var broken := 0
	var bad := []
	for rec: Dictionary in Game.world.breaks.recs.duplicate():
		if not Campo.has(rec.get("model", "")) or rec.broken:
			continue
		for k in 3: # três tiros e o golpe final
			Game.world.breaks.hurt(rec, 60.0, Vector3.FORWARD, rec.pos + Vector3(0.1 * k, 0.6, 0))
		Game.world.breaks.hurt(rec, 99999.0, Vector3.FORWARD, rec.pos + Vector3.UP * 0.6)
		await get_tree().create_timer(0.15).timeout
		if not rec.broken:
			bad.append(rec.model)
		broken += 1
	await get_tree().create_timer(2.5).timeout
	print("destruídos: %d; inteiros que deviam ter quebrado: %s" % [broken, bad])
	print("RESULTADO: %d falha(s)" % bad.size())
