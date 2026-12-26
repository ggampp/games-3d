extends Node
## Tira fotos de pontos do mapa e mede o desempenho. Salva em res://shots/.
## godot --path . res://tests/shots.tscn [-- 3_ponte 6b_dentro ...]   (sem nomes: todas)

var main: Node


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	for x in OS.get_cmdline_user_args(): # grama=0 cheia, 1 leve, 2 desligada
		if x.begins_with("grama="):
			Grass.level = int(x.trim_prefix("grama="))
	Engine.max_fps = 0 # mede sem o limite de 60 do jogo
	seed(3)
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await frames(20)
	await shot("0_titulo")
	for v: Array in [["0b_arsenal_origem", 1, 0, 0], ["0c_arsenal_fal", 1, 9, 0], ["0d_arsenal_mp5", 0, 13, 0], ["0e_arsenal_m1911", 1, 2, 1]]:
		if wanted(v[0]):
			main.screen = main.Screen.ARSENAL
			main.pick = v[1]
			main.pick_slot = v[3]
			for i: int in v[2]:
				main.choose(v[1], 1)
			await shot(v[0])
	if Arsenal.chosen.size() > 0: # as outras fotos usam as armas de origem
		Arsenal.chosen = {}
		for o in Game.squad:
			o.equip()
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await secs(1.0)
	# equipe de frente
	Game.camera.yaw = PI
	Game.camera.pitch = -0.05
	var c := World.START
	place(0, c + Vector3(-1.3, 0, 3.2), 0.15)
	place(1, c + Vector3(-1.0, 0, 0.0), PI)
	place(2, c + Vector3(1.1, 0, 3.2), -0.15)
	await secs(0.8)
	await shot("1_equipe")
	Game.camera.yaw = 0.0
	Game.camera.pitch = -0.1
	place(0, c + Vector3(-2.2, 0, -2.0), 0.0)
	place(2, c + Vector3(2.4, 0, -2.0), 0.0)
	await secs(0.8)
	await shot("2_trilha")
	await view("2b_mata", Vector3(-8, 0, 58), 0.6, 0.05)
	await view("2c_grama", Vector3(9, 0, 44), -0.4, -0.3)
	await view("3_ponte", Vector3(14, 0, 21), 0.0, -0.1)
	await view("3b_rio", Vector3(14, 0, 10), 1.35, -0.16)
	await view("3c_margem", Vector3(-20, 0, 16.2), 0.75, -0.22)
	await view("3d_barranco", Vector3(-36, 0, -24), 0.4, -0.05)
	await view("4_corda", Vector3(-46.5, 0, 17.5), 0.15, -0.15)
	Game.world.deploy_rope()
	await view("4b_corda_pronta", Vector3(-48, 0, 18.5), 0.0, -0.2)
	for id: String in ["pedra", "tronco", "samambaia"]:
		for n in Game.world.get_children():
			if n.scene_file_path.ends_with("/%s.glb" % id):
				await view("4c_" + id, (n as Node3D).position + Vector3(0.8, 0, 4.0), 0.0, -0.15)
				break
	await view("5b_fogueira", Vector3(2.6, 0, -39.0), 0.15, -0.25)
	await view("5a_escondido", Vector3(5, 0, -10), 0.12, -0.04)
	Game.locate_camp()
	await view("5_acampamento", Vector3(1, 0, -27), 0.0, -0.06)
	await view("6_tenda", Vector3(-3, 0, -47), 0.0, -0.05)
	await view("6b_dentro", Vector3(-3, 0, -52), 0.0, -0.1)
	await view("6c_mesa", Vector3(-4.3, 0, -53.6), -0.45, -0.2)
	# combate
	for i in 3:
		var e := Game.world.spawn_enemy(Vector3(-2 + i * 3, 0, 57 - i), [Vector3(-2 + i * 3, 0, 57 - i)] as Array[Vector3])
		e.marked = 20.0
	Game.switch_to(Game.squad[2])
	place(2, Vector3(3, 0, 70), 0.0)
	place(0, Vector3(1, 0, 69), 0.0)
	place(1, Vector3(5.5, 0, 69.5), 0.0)
	Game.camera.yaw = 0.15
	Game.camera.pitch = -0.02
	Input.action_press("fire")
	await secs(0.9)
	await shot("7_combate")
	Input.action_release("fire")
	if wanted("7b_clarao"): # o clarão dura três quadros; aqui fica aceso para a foto
		for e in Game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		Game.switch_to(Game.squad[1])
		place(2, Vector3(20, 0, 92), 0.0)
		place(1, Vector3(3, 0, 70), 0.0)
		Input.action_press("aim")
		Game.camera.yaw = 0.0
		await secs(0.8)
		Game.camera.yaw = 0.8
		await frames(4)
		Game.player.process_mode = Node.PROCESS_MODE_DISABLED
		Game.player.rig.flash()
		for n in Fx._flashes:
			Fx._flashes[n] = 200
		await shot("7b_clarao")
		Game.player.process_mode = Node.PROCESS_MODE_INHERIT
		Input.action_release("aim")
	# andando e atirando, de verdade: para a frente, de lado e de ré
	for m: Array in [["7c_avanca", "forward"], ["7d_lado", "right"], ["7e_recua", "back"]]:
		if not wanted(m[0]):
			continue
		for e in Game.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		Game.switch_to(Game.squad[1])
		place(0, Vector3(20, 0, 90), 0.0)
		place(2, Vector3(20, 0, 92), 0.0)
		place(1, Vector3(3.5, 0, -30.5), 0.0)
		Game.player.crouching = false
		Game.camera.yaw = 0.0
		Input.action_press("aim")
		Input.action_press("fire")
		Input.action_press(m[1])
		await secs(1.0)
		var spy := Camera3D.new() # câmera de lado, só para a foto
		spy.fov = 40
		add_child(spy)
		var at := Game.player.global_position + Vector3(0, 0.95, 0)
		spy.look_at_from_position(at + Vector3(4.2, 0.4, -1.6), at)
		spy.make_current()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % m[0])
		for x: String in ["aim", "fire", m[1]]:
			Input.action_release(x)
		spy.queue_free()
		Game.camera.cam.make_current()
	# armas secundárias em ação, vistas de lado
	var n := 0
	for i: int in [0, 1, 2]:
		Game.switch_to(Game.squad[i])
		place(i, Vector3(3, 0, 70), 0.0)
		for j in 3:
			if j != i:
				place(j, Vector3(20, 0, 90 + j), 0.0)
		Game.player.swap_weapon()
		await secs(0.7)
		Game.camera.yaw = 0.9
		Input.action_press("aim")
		await secs(0.5)
		Input.action_press("fire")
		await secs(0.12)
		Input.action_release("fire")
		await shot("9_secundaria_%d" % n)
		Input.action_release("aim")
		n += 1
	Game.phase = Game.Phase.EXTRACT
	await view("8_extracao", Vector3(42, 0, -82), -0.5, -0.08)
	Game.extract_left = 14.0
	await view("8b_helicoptero_chegando", Vector3(44, 0, -99), -2.55, 0.16)
	Game.extract_left = 5.0
	await secs(2.0)
	await view("8c_helicoptero", Vector3(42, 0, -98), -2.4, 0.02)
	get_tree().quit()


func place(i: int, p: Vector3, yaw: float) -> void:
	var o := Game.squad[i]
	o.global_position = Vector3(p.x, Ragdoll.ground(p) + 0.05, p.z)
	o.rotation.y = yaw
	o.velocity = Vector3.ZERO
	o.hold_pos = p


func view(id: String, p: Vector3, yaw: float, pitch: float) -> void:
	if not wanted(id):
		return
	place(Game.squad.find(Game.player), p, yaw)
	Game.camera.yaw = yaw
	Game.camera.pitch = pitch
	await secs(1.2)
	await shot(id)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func wanted(id: String) -> bool:
	var only := Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool: return not x.begins_with("grama="))
	return only.is_empty() or id in only


func shot(id: String) -> void:
	if not wanted(id):
		return
	var t := Time.get_ticks_usec()
	await frames(30)
	var ms := (Time.get_ticks_usec() - t) / 30000.0
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % id)
	print("%s: %.1f ms por quadro (%d FPS), %d chamadas, %dk triângulos" % [id, ms, 1000.0 / ms,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
