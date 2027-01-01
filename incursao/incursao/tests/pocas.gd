extends Node
## Reflexo nas poças da trilha (scripts/espelho.gd), com o jipe.
## godot --path . res://tests/pocas.tscn -- [conferir | foto | medir] [fase] [gente]. Precisa de janela.
## conferir: o espelho só trabalha com poça à vista, o reflexo cai no lugar, a opção desliga, e não nasce planta na água.
## foto: res://shots/poca_<n>_sem.png e _com.png. medir: milissegundos com o jipe andando, sem e com o reflexo.
## gente: com os inimigos da fase vivos e atirando (a equipe não perde vida).

var args := []
var main: Node
var v: Vehicle
var espelho: Node
var cam := Camera3D.new()
var fails := 0
var at := 60


func _ready() -> void:
	seed(5)
	args = Array(OS.get_cmdline_user_args())
	var fase := 2
	for a: String in args.duplicate():
		if a.is_valid_int():
			fase = int(a)
			args.erase(a)
	Missions.file = "user://progresso_pocas_%d.cfg" % fase
	Arsenal.file = "user://arsenal_pocas_%d.cfg" % fase
	Options.now = Options.standard()
	Themes.use(Themes.FIRST)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", "missao")
	script.set("mission", fase - 1)
	script.set("air", false)
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	while not main._to_split.is_empty():
		await get_tree().process_frame
	main.play()
	if "gente" not in args:
		for e in Game.enemies:
			e.queue_free()
		Game.enemies.clear()
	v = Game.vehicles.filter(func(x: Vehicle) -> bool: return x.car)[0]
	for k in 3:
		v.mount(Game.squad[[1, 0, 2][k]], k, true)
	Game.switch_to(Game.squad[1])
	espelho = Game.world.espelho
	poe(60)
	await espera(1.0)
	for n in main.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	match args[0] if args else "conferir":
		"foto": await foto()
		"conferir": await conferir()
		"medir": await medir()
	for f in [Missions.file, Arsenal.file]:
		DirAccess.remove_absolute(f)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Jipe parado no ponto `i` da trilha, virado para a frente.
func poe(i: int) -> void:
	at = i
	var a := Road.line[i]
	var d := (Road.line[i + 4] - a).normalized()
	v.global_position = Vector3(a.x, Relief.at(a.x, a.y), a.y)
	v._yaw = atan2(-d.x, -d.y)
	v.speed = 0.0
	v._settle(true)
	if Game.camera:
		Game.camera.yaw = v._yaw
		Game.camera.pitch = -0.14
		Game.camera.snap()


## Um passo do piloto: segue o meio da trilha. `pisa` é o acelerador.
func guia(pisa := 1.0) -> void:
	while at < Road.line.size() - 1 and Vector2(v.global_position.x, v.global_position.z).distance_to(Road.line[at]) < 4.0:
		at += 1
	var to := Road.line[at] - Vector2(v.global_position.x, v.global_position.z)
	var off := wrapf(atan2(-to.x, -to.y) - v._yaw, -PI, PI)
	solta()
	if absf(off) > 0.04:
		Input.action_press("left" if off > 0.0 else "right", clampf(absf(off) * 2.4, 0.2, 1.0))
	if pisa > 0.0:
		Input.action_press("forward", pisa)


func solta() -> void:
	for a: String in ["forward", "left", "right", "back"]:
		Input.action_release(a)


## Poças com água, da maior para a menor, e o ponto da trilha junto de cada uma.
func pocas() -> Array:
	var out := Road.pits.filter(func(p: Dictionary) -> bool: return p.level > -90.0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.r * (0.3 + a.deep) > b.r * (0.3 + b.deep))
	return out


func ponto_de(p: Dictionary) -> int:
	var i := 0
	for k in Road.line.size():
		if Road.line[k].distance_to(p.at) < Road.line[i].distance_to(p.at):
			i = k
	return i


func imagem(n: String) -> void:
	for f in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % n)


func foto() -> void:
	DirAccess.make_dir_absolute("res://shots")
	cam.fov = 46.0
	cam.far = 260.0
	add_child(cam)
	var k := 0
	for p: Dictionary in pocas().slice(0, 3):
		var i := ponto_de(p)
		var d := (Road.line[mini(i + 5, Road.line.size() - 1)] - Road.line[maxi(i - 2, 0)]).normalized()
		poe(mini(i + 6, Road.line.size() - 6))
		await espera(1.0)
		var c: Vector2 = p.at - d * 4.2
		cam.make_current()
		cam.look_at_from_position(Vector3(c.x, p.level + 1.35, c.y), Vector3(v.global_position.x, p.level + 0.55, v.global_position.z))
		for liga: bool in [false, true]:
			Options.now.reflexo = int(liga)
			await espera(0.6)
			await imagem("poca_%d_%s" % [k, "com" if liga else "sem"])
		print("FOTO %d nivel %.2f vistas %d forca %.2f" % [k, p.level, espelho.vistas, espelho.forca])
		Game.camera.cam.make_current()
		k += 1


func ve(nome: String, bom: bool, valor: Variant) -> void:
	print("%s %s: %s" % ["ok   " if bom else "FALHA", nome, valor])
	fails += 0 if bom else 1


func conferir() -> void:
	# planta em pé dentro da água
	var molhadas := 0
	var todas := 0
	for lugar: Array in Game.world.breaks.plants.values():
		for p: Dictionary in lugar:
			todas += 1
			molhadas += 1 if Road.water(p.pos.x, p.pos.z) > 0.012 else 0
	ve("nenhuma planta dentro de poça", molhadas == 0, "%d de %d" % [molhadas, todas])
	# andando: o espelho liga perto das poças, fotografa um quadro sim, outro não, e o reflexo cai no lugar
	poe(60)
	await espera(0.5)
	var quadros := 0
	var ligados := 0
	var erro := 0.0
	var antes: int = espelho.fotos
	var onde := v.global_position
	var bandas := {}
	var t := 0.0
	while t < 16.0:
		guia()
		await get_tree().process_frame
		t += get_process_delta_time()
		quadros += 1
		if espelho.forca > 0.0:
			ligados += 1
		bandas[snappedf(espelho.forca, 0.25)] = true
		if espelho.vistas > 0 and espelho.forca > 0.0:
			erro = maxf(erro, _desvio())
	solta()
	var tiradas: int = espelho.fotos - antes
	ve("o jipe andou", v.global_position.distance_to(onde) > 60.0, "%.0f m" % v.global_position.distance_to(onde))
	ve("o reflexo cai no lugar certo", erro < 0.002, "pior desvio %.5f da foto" % erro)
	ve("fotografa um quadro sim, outro não", tiradas > ligados * 0.42 and tiradas < ligados * 0.62, "%d fotos em %d quadros com reflexo, de %d" % [tiradas, ligados, quadros])
	# olhando para cima não há poça: o espelho desliga
	v.speed = 0.0
	var ceu := Camera3D.new()
	add_child(ceu)
	ceu.look_at_from_position(v.global_position + Vector3.UP * 4.0, v.global_position + Vector3(0.5, 30, 0), Vector3.BACK)
	ceu.make_current()
	await espera(0.8)
	var n: int = espelho.fotos
	await espera(0.8)
	ve("sem poça à vista, desliga", espelho.forca == 0.0 and espelho.fotos == n, "força %.2f, %d fotos novas" % [espelho.forca, espelho.fotos - n])
	Game.camera.cam.make_current()
	poe(ponto_de(pocas()[0]) - 10)
	await espera(1.0)
	ve("volta quando a poça aparece", espelho.forca == 1.0, "%.2f" % espelho.forca)
	Options.now.reflexo = 0
	await espera(0.8)
	ve("a opção desliga", espelho.forca == 0.0 and espelho.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "%.2f" % espelho.forca)


## Um ponto X acima da água se vê refletido no ponto W dela. Na foto, W e X têm de cair no mesmo lugar.
func _desvio() -> float:
	var nivel: float = espelho._nivel
	var de := Game.camera.cam.global_position
	if espelho.vp.render_target_update_mode != SubViewport.UPDATE_ONCE: # foto do quadro anterior: a câmera já andou
		return 0.0
	var x := v.global_position + Vector3.UP * 1.0
	var x2 := Vector3(x.x, 2.0 * nivel - x.y, x.z)
	var w := de.lerp(x2, (de.y - nivel) / (de.y - x2.y))
	var m: Projection = espelho._chao.get_shader_parameter("espelho_de")
	var a := m * Vector4(w.x, w.y, w.z, 1.0)
	var b := m * Vector4(x.x, x.y, x.z, 1.0)
	return (Vector2(a.x, a.y) / a.w - Vector2(b.x, b.y) / b.w).length()


func medir() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var soma := {}
	for volta in 3: # a primeira só derruba o mato do caminho
		for modo: String in (["aquece"] if volta == 0 else ["sem reflexo", "com reflexo"] if volta % 2 else ["com reflexo", "sem reflexo"]):
			Options.now.reflexo = int(modo != "sem reflexo")
			poe(60)
			await espera(0.4)
			var q := PackedFloat32Array()
			var ativo := 0
			var t0 := Time.get_ticks_usec()
			var ult := t0
			while ult - t0 < 9000000:
				guia()
				for o in Game.squad:
					o.hp = o.max_hp
				await get_tree().process_frame
				var agora := Time.get_ticks_usec()
				q.append((agora - ult) / 1000.0)
				ult = agora
				ativo += 1 if espelho.forca > 0.0 else 0
			solta()
			var media := (ult - t0) / 1000.0 / q.size()
			q.sort()
			if volta > 0:
				soma[modo] = soma.get(modo, []) + ["%.2f (95%% em %.1f; reflexo em %d%% dos quadros)" % [media, q[int(q.size() * 0.95)], ativo * 100 / q.size()]]
	for modo: String in soma:
		print("MEDIDA jipe andando, %-12s %s ms" % [modo, soma[modo]])
