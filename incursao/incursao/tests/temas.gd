extends Node
## Confere cada tema de res://temas/: chaves obrigatórias, nomes que existem, fases completas e mapa.
## Diz o que falta e onde. godot --headless --path . res://tests/temas.tscn [-- amazonia]
## Com janela, salva também res://shots/tema_<id>.png: título, mapa, base e a primeira fase.
## `-- capa amazonia 3` refaz a imagem de título do tema com a equipe na fase 3.

const NEED := ["name", "tagline", "bases", "trees", "camp_trees", "trail_tree"]
const BASE_NEED := ["id", "name", "state", "region", "at", "clima", "mata", "captain", "medic"]
const MAP_NEED := ["west", "north", "scale", "grid", "rivers", "coast", "border", "country", "sea", "states", "towns", "lands", "foreign"]
const PHASE_NEED := ["id", "name", "place", "at", "goal", "clima", "when", "level", "foes", "seed", "task", "brief"]
const PHASE_MAY := ["tents", "tag", "gear", "rides", "lay", "mix", "posts", "waves", "say", "hostage", "boss", "tracado", "acampamento", "convoy", "base", "mata", "water", "treads", "after", "escape", "friends", "region", "flood", "tanks", "barcos", "barco", "lancha", "patrulhas", "barreira"]
const PLOT_NEED := ["start", "camp", "extraction", "bridge", "rope", "camp_id", "turn", "trails", "parked", "cargoes", "ammo", "sandbags", "routes", "extra", "thin", "elite", "defense", "hiding", "backup", "gates"]

var fails := 0


func _ready() -> void:
	Missions.file = "user://progresso_temas.cfg"
	Arsenal.file = "user://arsenal_temas.cfg"
	DirAccess.remove_absolute(Missions.file)
	var only := Array(OS.get_cmdline_user_args())
	var ids := {}
	for t: String in Themes.all():
		_theme(t, ids)
	_choice()
	_ladder()
	_demo()
	DirAccess.remove_absolute(Missions.file)
	if only.size() > 1 and only[0] == "capa": # -- capa amazonia 3: fotografa a equipe na fase 3 para a tela de título
		await _cover(only[1], int(only[2]) - 1 if only.size() > 2 else 0)
	elif DisplayServer.get_name() != "headless":
		for t: String in Themes.all():
			if only.is_empty() or t in only:
				await _photos(t)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func check(what: String, bad: Variant) -> void:
	var ok: bool = bad.is_empty() if bad is Array else bad
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, "" if ok or bad is bool else bad])
	fails += 0 if ok else 1


func _theme(t: String, ids: Dictionary) -> void:
	Themes.use(t)
	var raw: Dictionary = Themes.sheet(Themes.FOLDER + t + "/tema.gd", "TEMA")
	var norm: Dictionary = Themes.sheet(Themes.COMMON + "padrao.gd", "PADRAO")
	check(t + ": chaves obrigatórias", NEED.filter(func(k: String) -> bool: return not raw.has(k)))
	var kinds: Dictionary = Themes.sheet(Themes.COMMON + "matas.gd", "MATAS")
	var posts: Array = raw.bases.map(func(b: Dictionary) -> String: return b.id)
	for b: Dictionary in raw.bases:
		var lack: Array = BASE_NEED.filter(func(k: String) -> bool: return not b.has(k))
		if posts.count(b.id) > 1:
			lack.append("id repetido")
		if not World.CLIMAS.has(b.clima) or not kinds.has(b.mata):
			lack.append("clima ou mata que não existe")
		check("%s: base %s, com %d fases" % [t, b.name, Missions.of_base(b.id).size()], lack + (["menos de quatro fases"] if Missions.of_base(b.id).size() < 4 else []))
	var waters: Dictionary = Themes.sheet(Themes.COMMON + "matas.gd", "AGUAS")
	for k: String in kinds:
		var full := Themes.join(kinds.terra_firme, kinds[k])
		var odd: Array = kinds[k].keys().filter(func(x: String) -> bool: return not kinds.terra_firme.has(x)) + (full.poles.keys() + full.mix.keys()).filter(func(x: String) -> bool: return not World.TREES.has(x))
		if odd or not waters.has(full.water):
			check("mata " + k, odd + [full.water])
	check(t + ": nenhuma chave desconhecida", raw.keys().filter(func(k: String) -> bool: return k not in NEED and not norm.has(k)))
	check(t + ": espécies de árvore existem", (raw.trees.keys() + Themes.now.camp_trees + [Themes.now.trail_tree]).filter(func(k: String) -> bool: return not World.TREES.has(k)))
	check(t + ": corpos existem", (Themes.now.foes + Themes.now.elite + Themes.now.staff.values() + [Themes.now.boss.look, Themes.now.hostage.look] + Themes.now.squad.values().map(func(s: Dictionary) -> String: return s.get("body", "lider"))).filter(func(k: String) -> bool: return not Rig.HEIGHTS.has(k)))
	check(t + ": arma do chefe existe", Arsenal.GUNS.has(Themes.now.boss.gun))
	check(t + ": bichos existem", Themes.now.fauna.filter(func(p: Array) -> bool: return not Bicho.SPECIES.has(p[0])).map(func(p: Array) -> String: return p[0]))
	check(t + ": imagens e texturas existem", ([Themes.now.cover, Themes.now.backdrop] + ([Themes.now.flag] if Themes.now.flag else []) + [Themes.now.ground.leaf, Themes.now.ground.moss, Themes.now.ground.mud].map(func(k: String) -> String: return "res://art/mata/%s_n.png" % k)).filter(func(p: String) -> bool: return not ResourceLoader.exists(p)))
	var model: Dictionary = Themes.sheet(Themes.COMMON + "climas.gd", "CLIMAS").neblina
	for c: String in World.CLIMAS:
		var lack: Array = model.keys().filter(func(k: String) -> bool: return not World.CLIMAS[c].has(k))
		if lack:
			check("%s: clima %s completo" % [t, c], lack)
	check(t + ": o mapa tem tudo", MAP_NEED.filter(func(k: String) -> bool: return not Themes.now.map.has(k)))
	var frame := Rect2(Vector2(40, 60), Chart.SIZE - Vector2(100, 70)) # o mapa desliza para tirar o leste de baixo da ficha
	check(t + ": base e fases à vista no mapa", (raw.bases.map(func(b: Dictionary) -> Vector2: return b.at) + Missions.LIST.map(func(m: Dictionary) -> Vector2: return m.at)).filter(func(p: Vector2) -> bool: return not frame.has_point(Chart.to_px(p))))
	check(t + ": tem fases", Missions.LIST.size() > 0)
	var close := []
	for a: Dictionary in Missions.LIST:
		for b: Dictionary in Missions.LIST:
			if a.id < b.id and Chart.to_px(a.at).distance_to(Chart.to_px(b.at)) < 54.0:
				close.append([a.id, b.id])
	check(t + ": alfinetes separados o bastante para clicar", close)
	var seeds: Array = Missions.LIST.map(func(m: Dictionary) -> int: return m.seed)
	check(t + ": cada fase com a sua semente", seeds.filter(func(s: int) -> bool: return seeds.count(s) > 1))
	for m: Dictionary in Missions.LIST:
		var who := "%s/%s" % [t, m.get("id", "?")]
		var bad: Array = PHASE_NEED.filter(func(k: String) -> bool: return not m.has(k)).map(func(k: String) -> String: return "falta " + k)
		bad += m.keys().filter(func(k: String) -> bool: return k not in PHASE_NEED + PHASE_MAY).map(func(k: String) -> String: return "desconhecida " + k)
		if ids.has(m.id):
			bad.append("id repetido")
		ids[m.id] = true
		if m.get("base", posts[0]) not in posts:
			bad.append("base " + m.base)
		if not kinds.has(m.get("mata", Themes.now.mata)) or not waters.has(m.get("water", "branca")):
			bad.append("mata ou água que não existe")
		if not World.CLIMAS.has(m.clima):
			bad.append("clima " + m.clima)
		for k: String in Missions.after(m):
			var before := Missions.LIST.filter(func(x: Dictionary) -> bool: return x.id == k)
			if before.is_empty() or int(before[0].level) > int(m.level):
				bad.append("requisito que não existe ou é mais difícil: " + k)
		if ("escavadeira" in Missions.goals(m)) != (m.get("treads", []).size() > 2):
			bad.append("marca da esteira sem escavadeira, ou o contrário")
		for g: String in Missions.goals(m):
			if not Missions._texts.has(g):
				bad.append("objetivo " + g)
			for k: String in ["task", "won"]:
				if Missions.say(g, k, m) == "":
					bad.append("texto %s de %s" % [k, g])
		var camp: Dictionary = Themes.part("acampamentos", m.get("acampamento", "comando"), "ACAMPAMENTO")
		for need: Array in [["maquinas", "alvos"], ["laboratorio", "alvos"], ["animais", "gaiolas"], ["defesa", "posts"], ["dados", "data"], ["refem", "data"], ["combustivel", "depots"], ["amostras", "samples"]]:
			if need[0] in Missions.goals(m) and not camp.has(need[1]):
				bad.append("a planta não serve para " + need[0])
		for o: Array in camp.get("objetos", []) + camp.get("alvos", []) + camp.get("gaiolas", []) + m.get("barcos", []):
			if not Campo.has(o[0]) and not ResourceLoader.exists("res://models/%s.glb" % o[0]):
				bad.append("objeto " + o[0])
		for c: Array in camp.get("gaiolas", []):
			if not Campo.CAGES.has(c[0]) or not Bicho.SPECIES.has(c[4]):
				bad.append("gaiola %s com %s" % [c[0], c[4]])
		if camp.has("objetos") and (m.has("tents") or m.has("gear")):
			bad.append("tents e gear só valem na planta comando")
		if "defesa" in Missions.goals(m) and not m.has("waves"):
			bad.append("defesa sem waves")
		for k: String in m.get("tents", []):
			if not World.TENTS.has(k):
				bad.append("barraca " + k)
		for g: Array in m.get("gear", []):
			if not ResourceLoader.exists("res://models/%s.glb" % g[0]):
				bad.append("objeto " + g[0])
		for k: String in m.get("rides", []) + m.get("convoy", Themes.now.convoy):
			if not Vehicle.SPEC.has(k):
				bad.append("veículo " + k)
		for k: String in m.get("mix", {}):
			if float(World.TREES.get(k, {}).get("share", 0.0)) == 0.0:
				bad.append("mix com árvore fora do tema: " + k)
		World.plan(m)
		bad += PLOT_NEED.filter(func(k: String) -> bool: return not World.plot.has(k)).map(func(k: String) -> String: return "traçado sem " + k)
		if m.get("escape", false) != (Game.flat_dist(World.CAMP, World.EXTRACTION) > 110.0):
			bad.append("extração a %d m do acampamento" % Game.flat_dist(World.CAMP, World.EXTRACTION))
		if World.PARKED and World.ROADS.is_empty(): # perto do alvo, veículo pronto não faz sentido
			bad.append("veículo parado em mapa sem estrada")
		if World.plot.routes.size() + World.site.guards.size() + World.plot.extra.size() < Missions.MAX_FOES:
			bad.append("traçado com menos de %d rondas" % Missions.MAX_FOES)
		check("fase " + who, bad)


## Joga a campanha no papel: em qualquer dificuldade, sempre há fase aberta, até a última; e as difíceis demoram.
func _ladder() -> void:
	for t: String in Themes.all():
		Themes.use(t)
		for hard in Missions.LEVELS.size():
			Missions.hard = hard
			Missions.best = {}
			Missions.peak = {}
			var order := []
			var first := [0, 0, 0, 0, 0]
			while true:
				var open := range(Missions.LIST.size()).filter(func(i: int) -> bool: return Missions.is_open(i) and not Missions.best.has(Missions.LIST[i].id))
				if open.is_empty():
					break
				if order.is_empty():
					check("%s, %s: no começo só há fases de perigo 1" % [t, Missions.level().name], open.size() <= 3 and open.all(func(i: int) -> bool: return int(Missions.LIST[i].level) == 1))
				var i: int = open[0]
				for k: int in open: # a mais fácil primeiro: o pior caso para juntar experiência
					if int(Missions.LIST[k].level) < int(Missions.LIST[i].level):
						i = k
				order.append(i)
				var lv := int(Missions.LIST[i].level)
				if first[lv] == 0:
					first[lv] = order.size()
				Missions.best[Missions.LIST[i].id] = 1.0
				Missions.peak[Missions.LIST[i].id] = hard
			check("%s, %s: a campanha chega ao fim" % [t, Missions.level().name], range(Missions.LIST.size()).filter(func(i: int) -> bool: return i not in order).map(func(i: int) -> String: return Missions.LIST[i].id + ": " + Missions.why(i)))
			print("      a primeira de cada perigo: %s de %d; no fim, %d de experiência" % [first.slice(1), order.size(), Missions.experience()])
	Themes.use(Themes.FIRST)
	Missions.hard = 1
	Missions.best = {}
	Missions.peak = {}
	Missions.save()
	var last := range(Missions.LIST.size()).filter(func(i: int) -> bool: return int(Missions.LIST[i].level) == 4)[0] as int
	check("fase difícil bloqueada, com o motivo", not Missions.is_open(last) and "experiência" in Missions.why(last) and "antes" in Missions.why(last))
	Missions.done(0, 50.0)
	check("cumprir a primeira rende experiência e abre outras", Missions.gain == 100 and Missions.opened.size() >= 2)
	Missions.done(0, 60.0)
	check("repetir na mesma dificuldade não rende de novo", Missions.gain == 0)
	Missions.hard = 2
	Missions.done(0, 60.0)
	check("numa dificuldade maior, rende a diferença", Missions.gain == 30)
	Missions.hard = 1


## A demonstração: uma base só, com as fases dela abertas em ordem até a última, em qualquer dificuldade.
func _demo() -> void:
	Themes.demo = true
	Themes.id = ""
	Themes.use(Themes.FIRST)
	check("demonstração: só a base dela", Themes.now.bases.size() == 1 and Themes.post.id == Themes.DEMO and Missions.LIST.size() == Missions.of_base(Themes.DEMO).size() and Missions.LIST.size() == 8)
	for hard in Missions.LEVELS.size():
		Missions.hard = hard
		Missions.best = {}
		Missions.peak = {}
		var n := 0
		while n < Missions.LIST.size() and Missions.is_open(Missions.suggest(Themes.DEMO)) and not Missions.best.has(Missions.LIST[Missions.suggest(Themes.DEMO)].id):
			var i := Missions.suggest(Themes.DEMO)
			Missions.best[Missions.LIST[i].id] = 1.0
			Missions.peak[Missions.LIST[i].id] = hard
			n += 1
		check("demonstração, %s: chega à última fase" % Missions.level().name, n == Missions.LIST.size())
	Missions.best = {}
	Missions.peak = {}
	Missions.hard = 1
	check("demonstração: começa por uma fase só", range(Missions.LIST.size()).filter(func(i: int) -> bool: return Missions.is_open(i)).size() == 1)
	Themes.demo = OS.has_feature("demo")
	Themes.id = ""
	Themes.use(Themes.FIRST)


## Trocar de base (e de tema, quando há mais de um) guarda a escolha e não apaga os tempos.
func _choice() -> void:
	Themes.use(Themes.FIRST)
	Missions.restore()
	Missions.done(0, 100.0)
	var was: String = Missions.LIST[0].id
	Themes.move_to(Themes.now.bases[-1].id)
	Missions.save()
	Themes.use(Themes.all()[-1])
	Missions.save()
	Themes.id = ""
	Missions.restore()
	check("a base escolhida fica guardada", Themes.id == Themes.all()[-1] and (Themes.all().size() > 1 or Themes.post == Themes.now.bases[-1]))
	Themes.use(Themes.FIRST)
	Missions.save()
	Missions.restore()
	check("os tempos continuam lá", Missions.best.get(was, 0.0) == 100.0)


func _photos(t: String) -> void:
	Themes.use(t)
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	script.set("mode", "base")
	script.set("mission", 0)
	script.set("skip_title", false)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.2).timeout
	await _put(sheet, 0)
	main.auto = true
	main.screen = main.Screen.MAP
	await get_tree().create_timer(0.6).timeout
	await _put(sheet, 1)
	main.play()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(0.8).timeout
	await _put(sheet, 2)
	main.queue_free()
	await get_tree().process_frame
	script.set("mode", "missao")
	script.set("skip_title", true)
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().create_timer(1.5).timeout
	await _put(sheet, 3)
	main.queue_free()
	await get_tree().process_frame
	sheet.save_png("res://shots/tema_%s.png" % t)


## A equipe de frente, na clareira da partida: art/capas/<tema>.webp, e o mesmo lugar desfocado, sem ninguém.
func _cover(t: String, n: int) -> void:
	Themes.use(t)
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", n)
	script.set("skip_title", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	main.hud.visible = false
	for v in Game.vehicles:
		v.visible = false
	var at := World.START + Vector3(0, 0, -1.0)
	for i in 3:
		var o := Game.squad[i]
		o.global_position = Relief.on(at + Vector3([1.35, 0.0, -1.55][i], 0, [0.25, 0.0, 0.35][i]), 0.05)
		o.rotation.y = PI + [0.25, 0.0, -0.22][i]
		o.hold_pos = o.global_position
		o.order = Vector3.INF
	var cam := Camera3D.new()
	cam.fov = 36.0
	add_child(cam)
	cam.look_at_from_position(at + Vector3(-0.35, 1.25, 4.6), at + Vector3(-0.35, 1.02, 0))
	for i in 150:
		for k in 3:
			Game.squad[k].rotation.y = PI + [0.25, 0.0, -0.22][k]
		cam.make_current()
		await get_tree().physics_frame
	DirAccess.make_dir_absolute("res://art/capas")
	await _shot("res://art/capas/%s.webp" % t, 1)
	for o in Game.squad:
		o.visible = false
	await get_tree().create_timer(0.2).timeout
	await _shot("res://art/capas/%s_fundo.webp" % t, 14)
	main.queue_free()
	await get_tree().process_frame


func _shot(path: String, blur: int) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(1920, 1080, Image.INTERPOLATE_LANCZOS)
	if blur > 1: # encolher e esticar desfoca
		im.resize(1920 / blur, 1080 / blur, Image.INTERPOLATE_LANCZOS)
		im.resize(1280, 720, Image.INTERPOLATE_CUBIC)
	im.save_webp(path, true, 0.9)


func _put(sheet: Image, n: int) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im, Rect2i(0, 0, 960, 540), Vector2i(n % 2 * 960, n / 2 * 540))
