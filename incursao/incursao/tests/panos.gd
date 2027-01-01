extends Node
## Panos ao vento: a roupa dos varais, as redes camufladas e a lona dos barracos dos acampamentos.
## godot --path . res://tests/panos.tscn -- [fase] [conferir | foto | medir | quebra | troca]
## conferir: nos três ventos, estica? entra em gente ou pau? afunda no chão? E com o jogo a 30 quadros. Precisa de janela: a conta é na placa.
## Depois do modo, o nome de um modelo (varal, rede_camuflada, barraco_lona) fica só com ele.
## foto: res://shots/pano_<fase>_*.jpg, com quadros seguidos da ventania. medir: milissegundos com e sem os panos. quebra: o pano se solta e cai.
## troca: sai da fase, entra em outra e volta, e os panos novos funcionam.
## Sem janela (--headless), só confere que o acampamento fica com o tecido fixo do modelo, como no celular.

const VENTOS := [["brisa", 0.55], ["vento", 1.1], ["ventania", 1.7]]
var fails := 0
var fase := 42
var cam: Camera3D


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	if "troca" in args and get_tree().current_scene == self: # quem troca a cena é main.go: este teste tem de sobreviver ao lado
		var d := Node.new()
		d.set_script(get_script())
		get_tree().root.add_child.call_deferred(d)
		return
	if args and str(args[0]).is_valid_int():
		fase = int(args.pop_front())
	seed(5)
	Missions.file = "user://progresso_panos_%d.cfg" % fase
	Arsenal.file = "user://arsenal_panos_%d.cfg" % fase
	Themes.use(Themes.FIRST)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", fase - 1)
	script.set("air", false)
	if "troca" in args:
		await _troca()
		_end()
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await wait(0.5)
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	var p: Panos = Game.world.panos
	var recs := Game.world.breaks.recs.filter(func(r: Dictionary) -> bool: return r.get("model", "") in Panos.MODELOS)
	for m: String in Panos.MODELOS: # só um tipo de objeto
		if m in args:
			recs = recs.filter(func(r: Dictionary) -> bool: return r.model == m)
	check("a fase %d tem varal, rede ou barraco" % fase, not recs.is_empty())
	if DisplayServer.get_name() == "headless":
		check("sem placa, fica o tecido do modelo", p == null and recs.all(func(r: Dictionary) -> bool: return (r.node.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh is ArrayMesh and Panos._nus.is_empty()))
		_end()
		return
	check("os panos foram pendurados", p != null and p.lista.size() >= recs.size(), p.lista.map(func(o: Dictionary) -> String: return o.nome) if p else "nenhum")
	if p == null:
		_end()
		return
	while not p.visible:
		await get_tree().process_frame
	for n in main.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 400.0
	add_child(cam)
	match args[0] if args else "conferir":
		"conferir": await _conferir(p, recs)
		"foto": await _foto(p, recs)
		"medir": await _medir(p, recs)
		"quebra": await _quebra(p, recs)
	_end()


func _end() -> void:
	for f in [Missions.file, Arsenal.file]:
		DirAccess.remove_absolute(f)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


## De frente para o objeto, a `far` metros; `side` anda de lado.
func _view(r: Dictionary, far: float, high := 1.5, side := 0.0) -> void:
	var n: Node3D = r.node
	var at := n.global_position + n.global_basis.z * far + n.global_basis.x * side
	at.y = Relief.at(at.x, at.z) + high
	cam.look_at_from_position(at, n.global_position + Vector3.UP * (1.3 if r.model == "varal" else 1.9))
	cam.make_current()


func _conferir(p: Panos, recs: Array) -> void:
	p.insone = true
	Engine.max_fps = 60
	for k in VENTOS.size() + 1:
		var lento := k == VENTOS.size()
		Engine.max_fps = 30 if lento else 60
		Game.world.vento.strength = VENTOS[mini(k, 2)][1]
		var nome: String = "ventania a 30 quadros" if lento else VENTOS[k][0]
		var pior := {"estica": 0.0, "muito": 0, "conta": 0, "gente": 9.0, "pau": 9.0, "chao": 9.0, "nan": 0, "fora": 0, "anda": 0.0, "quem": ""}
		var vai := {}
		for r: Dictionary in recs:
			_view(r, 6.0)
			_cruza(r)
			var before := []
			var then := 0
			for q in 40:
				await wait(0.05 if q % 2 else 0.12)
				var now := Time.get_ticks_usec()
				var all := p.pontos()
				for i: int in r.panos:
					var n: Vector2i = p.lista[i].n
					var k_: Vector2i = {"rede": Vector2i(n.x / 4, n.y / 4), "teto": Vector2i(n.x / 4, n.y / 4), "parede": Vector2i(n.x / 4, n.y / 2)}.get(p.lista[i].nome, Vector2i(n.x / 2, n.y - 1)) # o meio do vão entre os paus, ou o da barra
					var at: Vector3 = all[i][k_.y * n.x + k_.x]
					var box: AABB = vai.get(i, AABB(at, Vector3.ZERO))
					vai[i] = box.expand(at)
					_olha(p, i, all[i], pior)
					if q % 2: # dois retratos seguidos
						for z in all[i].size():
							var ms: float = all[i][z].distance_to(before[i][z]) / ((now - then) / 1000000.0)
							if ms > pior.anda:
								pior.anda = ms
								pior.quem = p.lista[i].nome
				before = all
				then = now
			Input.action_release("forward")
		check("%s: nada vira número inválido" % nome, pior.nan == 0)
		check("%s: o pano não estica" % nome, pior.muito < pior.conta * 0.004, "%.0f%% no pior ponto, %.2f%% das malhas passam de 15%%" % [(pior.estica - 1.0) * 100.0, 100.0 * pior.muito / pior.conta])
		check("%s: não entra em gente" % nome, pior.gente < 9.0 and pior.gente > (-0.045 if lento else -0.03), "%.0f mm" % (pior.gente * 1000.0))
		check("%s: não entra nos paus" % nome, (pior.pau < 9.0) == recs.any(func(r: Dictionary) -> bool: return r.model != "varal") and pior.pau > -0.01, "%.0f mm" % (pior.pau * 1000.0))
		check("%s: nem no chão" % nome, pior.chao > -0.03, "%.0f mm" % (pior.chao * 1000.0))
		check("%s: não sai da caixa em que é desenhado" % nome, pior.fora == 0, pior.fora)
		check("%s: todos se mexem" % nome, vai.values().all(func(b: AABB) -> bool: return b.size.length() > [0.01, 0.03, 0.06][mini(k, 2)]), vai.keys().map(func(i: int) -> String: return "%s %.0f cm" % [p.lista[i].nome, (vai[i] as AABB).size.length() * 100.0]))
		print("       ponto mais rápido: %.1f m/s, %s" % [pior.anda, pior.quem])


## O jogador atravessa o pano correndo.
func _cruza(r: Dictionary) -> void:
	var n: Node3D = r.node
	var o := Game.player
	var side := 0.0 if r.model == "varal" else 0.9
	o.global_position = Relief.on(n.global_position - n.global_basis.z * 3.0 - n.global_basis.x * side)
	o.velocity = Vector3.ZERO
	o.rotation.y = atan2(-n.global_basis.z.x, -n.global_basis.z.z)
	Game.camera.yaw = o.rotation.y
	Game.camera.snap()
	cam.make_current()
	Input.action_press("forward")


func _olha(p: Panos, i: int, l: PackedVector3Array, pior: Dictionary) -> void:
	var o: Dictionary = p.lista[i]
	var n: Vector2i = o.n
	var perto := p.ultimas.filter(func(c: Array) -> bool: return (o.caixa as AABB).grow(0.5).has_point(c[0]))
	for y in n.y:
		for x in n.x:
			var at := l[y * n.x + x]
			if not at.is_finite():
				pior.nan += 1
				continue
			for w: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				if x + w.x < n.x and y + w.y < n.y:
					var e: float = at.distance_to(l[(y + w.y) * n.x + x + w.x]) / (o.passo.x if w.x else o.passo.y)
					pior.estica = maxf(pior.estica, e)
					pior.muito += int(e > 1.15)
					pior.conta += 1
			pior.fora += int(not (o.caixa as AABB).grow(0.05).has_point(at))
			pior.chao = minf(pior.chao, at.y - o.chao)
			for c: Array in perto:
				pior.gente = minf(pior.gente, at.distance_to(Geometry3D.get_closest_point_to_segment(at, c[0], c[1])) - c[2])
			if not o.amarras.any(func(t: Array) -> bool: return t[0] == x and t[1] == y):
				for c: Array in o.corpos: # os paus
					if c[2] is Quaternion: # cama, caixote
						var d: Vector3 = ((c[2] as Quaternion).inverse() * (at - c[0])).abs() - (c[1] as Vector3)
						pior.pau = minf(pior.pau, maxf(d.x, maxf(d.y, d.z)))
						continue
					var e := Geometry3D.get_closest_point_to_segment(at, c[0], c[1])
					if c.size() == 5: # caibro: o pano só pode estar por cima
						var high: float = (at - e).dot(c[4])
						if (at - e - c[4] * high).length() < 0.05 and high > -0.6:
							pior.pau = minf(pior.pau, high - c[2])
					else:
						pior.pau = minf(pior.pau, at.distance_to(e) - c[2])


func _foto(p: Panos, recs: Array) -> void:
	p.insone = true
	for o in Game.squad:
		o.global_position = Relief.on(o.global_position)
	for i in recs.size():
		if recs[i].model == "barraco_lona":
			await _foto_barraco(recs[i], i)
			continue
		for k in VENTOS.size():
			Game.world.vento.strength = VENTOS[k][1]
			_view(recs[i], 4.4 if recs[i].model == "varal" else 9.0)
			await wait(2.5)
			for q in 6 if k == 2 else 1:
				await _shot("%s%d_%s_%d" % [recs[i].model, i, VENTOS[k][0], q])
				await wait(0.15)
		_cruza(recs[i])
		await wait(0.55)
		for q in 6:
			await _shot("%s%d_gente_%d" % [recs[i].model, i, q])
			await wait(0.12)
		Input.action_release("forward")


## De frente, de lado e de dentro, e levando tiro na parede.
func _foto_barraco(r: Dictionary, i: int) -> void:
	for k in VENTOS.size():
		Game.world.vento.strength = VENTOS[k][1]
		_view(r, 6.4, 1.6, 3.2)
		await wait(2.0)
		for q in 4 if k == 2 else 1:
			await _shot("barraco%d_%s_%d" % [i, VENTOS[k][0], q])
			await wait(0.15)
	var n: Node3D = r.node
	cam.look_at_from_position(n.to_global(Vector3(0.9, 1.55, 1.5)), n.to_global(Vector3(-0.6, 1.3, -1.6)))
	await wait(0.4)
	await _shot("barraco%d_dentro" % i)
	cam.look_at_from_position(n.to_global(Vector3(5.6, 1.6, 2.6)), n.to_global(Vector3(2.0, 1.1, 0.0)))
	Game.world.vento.strength = 0.55
	await wait(1.5)
	await _shot("barraco%d_lado" % i)
	var from := n.to_global(Vector3(6.0, 1.4, 0.3))
	var to := n.to_global(Vector3(0.0, 1.1, 0.0))
	var got: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Game.L_WORLD | Game.L_PROP))
	check("a parede de lona ainda segura a bala", got and Game.world.breaks.by_body.get(got.collider, {}).get("model", "") == "barraco_lona")
	if got:
		Game.world.breaks.hit(got.collider, got.position, got.normal, (to - from).normalized(), 0.0)
	for q in 3:
		await get_tree().process_frame
		await get_tree().process_frame
		await _shot("barraco%d_tiro_%d" % [i, q])


func _shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute("res://shots")
	im.save_jpg("res://shots/pano_%d_%s.jpg" % [fase, id], 0.86)


func _medir(p: Panos, recs: Array) -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for o in Game.squad:
		o.process_mode = Node.PROCESS_MODE_DISABLED
	await wait(Panos.AQUECE + 0.5) # depois de a lona assentar
	for near: bool in [false, true]:
		if near: # de dentro do acampamento, com os barracos em volta
			var b: Array = recs.filter(func(r: Dictionary) -> bool: return r.model == "barraco_lona")
			if b.is_empty():
				return
			var n: Node3D = b[0].node
			var at := n.to_global(Vector3(2.0, 0, 7.0))
			at.y = Relief.at(at.x, at.z) + 1.7
			cam.look_at_from_position(at, n.global_position.lerp(World.in_camp(Vector2.ZERO), 0.3) + Vector3.UP)
		else:
			cam.look_at_from_position(World.in_camp(Vector2(-1.0, 19.0), 2.2), World.in_camp(Vector2(-1.5, 0.0), 1.2))
		cam.make_current()
		await wait(1.0)
		var ms := {"com": [], "parados": [], "sem": []}
		var awake := 0
		for turn in 3:
			for how: String in ms:
				p.visible = how != "sem"
				p.process_mode = Node.PROCESS_MODE_INHERIT if how == "com" else Node.PROCESS_MODE_DISABLED
				await wait(0.25)
				var t := Time.get_ticks_usec()
				var n := 0
				while Time.get_ticks_usec() - t < 1600000:
					await get_tree().process_frame
					n += 1
				ms[how].append((Time.get_ticks_usec() - t) / 1000.0 / n)
				if how == "com":
					awake = p.despertos
		for how: String in ms:
			ms[how].sort()
		print("MEDIDA fase %d %s, %d panos, %d acordados: com %.2f ms, parados %.2f ms, sem %.2f ms" % [fase, "de perto" if near else "geral", p.lista.size(), awake, ms.com[1], ms.parados[1], ms.sem[1]])


func _quebra(p: Panos, recs: Array) -> void:
	p.insone = true
	Game.world.vento.strength = 1.1
	for i in recs.size():
		var r: Dictionary = recs[i]
		_view(r, 5.0 if r.model == "varal" else 9.0, 1.7)
		await wait(1.0)
		var mine: Array = r.panos
		Game.world.breaks.hurt(r, 5000.0, Vector3.FORWARD, r.node.global_position + Vector3.UP)
		for q in 5:
			await _shot("quebra_%s%d_%d" % [r.model, i, q])
			await wait(0.35)
		await wait(4.0)
		await _shot("quebra_%s%d_fim" % [r.model, i])
		var all := p.pontos()
		var high := 0.0
		for k: int in mine:
			for at in all[k]:
				high = maxf(high, at.y - p.lista[k].chao)
		check("%s destruído: o pano cai, no chão ou sobre a carga" % r.model, high < 1.5, "%.2f m" % high)
	await wait(Panos.CAIDO)
	var left: int = p.lista.size() - recs.map(func(r: Dictionary) -> int: return r.panos.size()).reduce(func(a: int, b: int) -> int: return a + b, 0)
	check("e deixa de ser calculado", p.despertos == left, [p.despertos, left])


func _troca() -> void:
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	for n: int in [fase, 42, fase]:
		await wait(0.5)
		while get_tree().current_scene == null or Game.world == null:
			await wait(0.2)
		await wait(1.0)
		get_tree().current_scene.play() # passa da tela inicial
		await wait(1.0)
		check("está na fase %d" % n, get_tree().current_scene.mission == n - 1)
		var p: Panos = Game.world.panos
		var l: PackedVector3Array = p.pontos()[0] if p and p.visible else PackedVector3Array()
		check("e os panos dela funcionam", not l.is_empty() and Array(l).all(func(v: Vector3) -> bool: return v.is_finite()) and l[0].distance_to(p.lista[0].base.get_center()) < 8.0, p.lista.size() if p else 0)
		get_tree().current_scene.mission = (42 if n == fase and p else fase) - 1
		get_tree().current_scene.go("missao")


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, info: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, info])
	if not ok:
		fails += 1
