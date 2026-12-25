extends Node
## Testes automáticos das regras do jogo, mais uma partida inteira jogada por um robô.
## godot --headless --fixed-fps 60 --path . res://tests/playtest.tscn [-- bot 1 [ak47]]
## Com o nome de um fuzil do arsenal, o robô joga com a equipe toda armada dele.

var main: Node
var fails := 0


func _ready() -> void:
	seed(7)
	if "bot" in OS.get_cmdline_user_args():
		await _bot_run()
	else:
		await _rules()
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	if not ok:
		fails += 1


func start() -> void:
	if main:
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	main.play()
	await wait(0.3)


func wait(secs: float) -> void:
	for i in int(secs * 60.0):
		await get_tree().physics_frame


func op(id: String) -> Operative:
	for o in Game.squad:
		if o.id == id:
			return o
	return null


func remove_enemies() -> void:
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()


func look_at(p: Vector3) -> void:
	var c := Game.camera
	var d := p - c.eye()
	c.yaw = atan2(-d.x, -d.z)
	c.pitch = atan2(d.y, Vector2(d.x, d.z).length())


func path_len(a: Vector3, b: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(get_viewport().find_world_3d().navigation_map, a, b, true)
	if path.is_empty() or Game.flat_dist(path[-1], b) > 2.0:
		return INF
	var n := 0.0
	for i in path.size() - 1:
		n += path[i].distance_to(path[i + 1])
	return n


func hold(action: String, secs: float) -> void:
	Input.action_press(action)
	await wait(secs)
	Input.action_release(action)


func dummy(pos: Vector3, yaw: float) -> Enemy:
	var e := Game.world.spawn_enemy(pos, [pos] as Array[Vector3])
	e.rotation.y = yaw # já nasce virado: um quadro de atraso bastava para ele ver alguém
	e._base_yaw = yaw
	return e


func _rules() -> void:
	await start()
	check("cena montada", Game.squad.size() == 3 and Game.enemies.size() == 13, Game.enemies.size())
	check("caminho início-acampamento", path_len(World.START, World.DATA_POS) < 260.0, path_len(World.START, World.DATA_POS))
	check("caminho acampamento-extração", path_len(World.DATA_POS, World.EXTRACTION) < 120.0)
	var stuck := Game.enemies.filter(func(e: Enemy) -> bool:
		for r in e.route:
			if Game.flat_dist(Game.on_nav(r), r) > 1.0:
				return true
		return false)
	check("rotas de patrulha caminháveis", stuck.is_empty(), stuck.size())
	var held := Game.enemies.map(func(e: Enemy) -> String: return e.weapon.model)
	var pistols := held.filter(func(m: String) -> bool: return m in Arsenal.PISTOLS)
	var unique := {}
	for m: String in held:
		unique[m] = true
	check("cada inimigo com uma arma diferente", unique.size() == 13 and pistols.size() == 4, held)
	remove_enemies()

	# o pé de apoio fica parado no chão enquanto o corpo anda
	for v: Vector3 in [Vector3(0, 0, -2.2), Vector3(0, 0, -3.4), Vector3(2.2, 0, 0), Vector3(0, 0, 2.2)]:
		var r := Rig.new()
		add_child(r)
		r.setup("lider")
		r.set_weapon("fuzil", true)
		var walked := Vector3.ZERO
		var planted := Vector3.INF
		var slip := 0.0
		for i in 240:
			r.update(1.0 / 60.0, v, false, true, 0.0, false)
			walked += v / 60.0
			var duty := 0.6 if v.length() < 3.0 else 0.504
			if i < 90 or r.phase < duty * 0.3 or r.phase > duty * 0.5: # pé esquerdo assentado
				planted = Vector3.INF
				continue
			var foot := walked + r.body.transform * r.sk.get_bone_global_pose(r.sk.find_bone("mixamorig_LeftFoot")).origin
			if planted == Vector3.INF:
				planted = foot
			slip = maxf(slip, foot.distance_to(planted))
		check("pé firme no chão a %s" % v, slip < 0.03, slip)
		r.free()

	# sem atirar, uma mão na arma e o braço esquerdo livre, fora do corpo; mirando ou recarregando, as duas
	var wrong := []
	for who: String in ["batedora", "lider", "pesado", "inimigo"]:
		for m: String in ["fuzil", "m14", "uzi", "glock"]:
			for mode: String in ["parado", "andando", "correndo", "mirando", "recarregando"]:
				var r := Rig.new()
				add_child(r)
				r.setup(who)
				r.set_weapon(m, true)
				r.on_guard = mode == "recarregando"
				var v := Vector3(0, 0, {"andando": -3.4, "correndo": -6.0}.get(mode, 0.0))
				for i in 80:
					r.update(1.0 / 60.0, v, false, mode == "mirando", 0.0, false)
				var hand := func(side: String) -> Vector3: return r.body.transform * r.sk.get_bone_global_pose(r.sk.find_bone("mixamorig_%sHand" % side)).origin
				var left: Vector3 = hand.call("Left")
				var two: bool = left.distance_to(r.gun.transform * r.foregrip) < 0.16
				var right_ok: bool = (hand.call("Right") as Vector3).distance_to(r.gun.transform * Vector3(0.018, -0.07, 0.03)) < 0.14
				if two != (mode in ["mirando", "recarregando"]) or not right_ok or (not two and left.x > -0.2):
					wrong.append([who, m, mode, left])
				r.free()
	check("arma em uma mão no repouso e em duas ao mirar", wrong.is_empty(), wrong)

	# quedas: o corpo para deitado, sem afundar, sem esticar e com a arma no chão
	var odd := []
	for who: String in ["batedora", "lider", "pesado", "inimigo"]:
		for n in 6:
			var r := Rig.new()
			add_child(r)
			r.position = Vector3(300, 0, 300) # longe do mapa: só o chão plano
			r.setup(who)
			r.set_weapon(["ak47", "glock", "m14"][n % 3], true)
			var going := Vector3(0, 0, -4.0) if n % 2 else Vector3.ZERO
			for i in 30:
				r.update(1.0 / 60.0, going, n == 4, n == 2, 0.0, false)
			r.push = Vector3.FORWARD.rotated(Vector3.UP, n * 1.1) * 1.4 + (Vector3.UP * 2.5 if n == 5 else Vector3.ZERO)
			r.carry = going
			r.limp = n / 5.0
			for i in 480:
				r.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, true)
			var b := r.rag.p
			var top := 0.0
			var bottom := 9.0
			for i in b.size():
				top = maxf(top, b[i].y)
				bottom = minf(bottom, b[i].y)
			var leg := b[Ragdoll.HIP_L].distance_to(b[Ragdoll.KN_L]) - float(r.len_leg[0])
			var away := Vector2(b[Ragdoll.HIP_L].x - 300.0, b[Ragdoll.HIP_L].z - 300.0).length()
			if not r.rag.asleep or b[Ragdoll.HEAD].y > 0.55 or top > 0.75 or bottom < 0.0 or absf(leg) > 0.04 or b[Ragdoll.MUZZLE].y > 0.35 or away > 5.0:
				odd.append([who, n, "dorme %s cabeça %.2f topo %.2f baixo %.2f perna %.3f cano %.2f longe %.1f" % [r.rag.asleep, b[Ragdoll.HEAD].y, top, bottom, leg, b[Ragdoll.MUZZLE].y, away]])
			for i in 150: # reanimado: volta a ficar em pé com a arma na mão
				r.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, false)
			var hand := r.body.transform * r.sk.get_bone_global_pose(r.sk.find_bone("mixamorig_RightHand")).origin
			if r.head_gear.transform.origin.y < 0.5 or hand.distance_to(r.gun.transform * Vector3(0.018, -0.07, 0.03)) > 0.14:
				odd.append([who, n, "não levantou direito", r.head_gear.transform.origin, hand])
			r.free()
	check("corpos caem e param deitados, e quem é reanimado levanta", odd.is_empty(), odd)

	# equipe acompanha
	var lead := Game.player
	Game.camera.yaw = 0.0
	await hold("forward", 5.0)
	check("jogador anda", World.START.z - lead.global_position.z > 12.0, World.START.z - lead.global_position.z)
	await wait(1.5)
	for o in Game.squad:
		check("%s acompanha" % o.id, o.global_position.distance_to(lead.global_position) < 6.0, o.global_position.distance_to(lead.global_position))

	# companheiros têm vida própria: não copiam postura nem giram junto com o principal
	await wait(2.0)
	lead.crouching = true
	await wait(1.5)
	for o in Game.squad:
		if o != lead:
			check("%s não copia o agachar" % o.id, not o.crouching)
	var spots := Game.squad.map(func(o: Operative) -> Vector3: return o.global_position)
	lead.rotation.y += PI
	await wait(1.5)
	for i in 3:
		if Game.squad[i] != lead:
			check("%s não gira em volta do principal" % Game.squad[i].id, Game.squad[i].global_position.distance_to(spots[i]) < 0.6, Game.squad[i].global_position.distance_to(spots[i]))
	lead.crouching = false

	# ponte de corda
	var a := Vector3(World.ROPE_X, 0, 19)
	var b := Vector3(World.ROPE_X, 0, 1)
	var before := path_len(a, b)
	lead.global_position = Vector3(World.ROPE_X, 0.1, World.BANK_S + 2.0)
	await wait(0.2)
	check("corda negada ao líder", lead.interact.has("blocked"))
	Game.switch_to(op("pesado"))
	op("pesado").global_position = lead.global_position
	await hold("interact", 3.0)
	await wait(0.3)
	check("pesado lança a ponte", Game.world.rope_deployed)
	check("ponte encurta a rota", path_len(a, b) < 25.0 and before > 60.0, [before, path_len(a, b)])
	Game.camera.yaw = 0.0
	await hold("forward", 7.0)
	check("pesado atravessa", op("pesado").global_position.z < 4.0 and op("pesado").global_position.y > -0.5, op("pesado").global_position)
	await wait(4.0)
	for o in Game.squad:
		check("%s atravessa a corda" % o.id, o.global_position.z < 6.0 and o.global_position.y > -0.5, o.global_position)

	# ponte: entrar por qualquer ângulo, nos dois sentidos, sem ficar preso
	var stuck_at := []
	var walker := op("lider")
	Game.switch_to(walker)
	for start: Vector3 in [Vector3(12.0, 0, 16.0), Vector3(12.3, 0, 15.7), Vector3(11.2, 0, 15.7), Vector3(16.0, 0, 16.0), Vector3(15.7, 0, 15.7), Vector3(17.5, 0, 15.8), Vector3(12.1, 0, 4.2), Vector3(16.0, 0, 4.2), Vector3(10.5, 0, 4.3)]:
		var to := Vector3(14, 0, 1.0 if start.z > 10.0 else 19.0)
		walker.global_position = start + Vector3.UP * 0.05
		walker.velocity = Vector3.ZERO
		walker._path_to = Vector3.INF
		for i in 330:
			var dir := walker._nav_dir(to)
			if dir != Vector3.ZERO:
				Game.camera.yaw = atan2(-dir.x, -dir.z)
				Input.action_press("forward")
			await get_tree().physics_frame
			if Game.flat_dist(walker.global_position, to) < 1.5:
				break
		Input.action_release("forward")
		if Game.flat_dist(walker.global_position, to) > 2.0:
			stuck_at.append([start, walker.global_position.snappedf(0.01)])
	check("ponte sem travar em 9 entradas", stuck_at.is_empty(), stuck_at)

	# furtividade, em campo aberto na clareira
	var c := World.EXTRACTION
	for o in Game.squad:
		o.global_position = c + Vector3(0, 0.1, 6)
		o.hold_pos = o.global_position
	Game.following = false
	var lone := op("lider")
	Game.switch_to(lone)
	op("batedora").global_position = World.START
	op("pesado").global_position = World.START + Vector3(3, 0, 0)
	op("batedora").hold_pos = World.START
	op("pesado").hold_pos = World.START
	Game.bushes.append(Vector3(c.x, 2.5, c.z + 6))
	lone.crouching = true
	var e := dummy(c + Vector3(0, 0, -6), PI)
	await wait(4.0)
	check("agachado na moita a 12 m não é descoberto", e.state != Enemy.State.COMBAT, e.detect)
	check("está escondido", lone.hidden_in_bush)
	Game.bushes.pop_back()
	lone.crouching = false
	await wait(2.5)
	check("em pé e exposto é descoberto", e.state == Enemy.State.COMBAT, e.detect)
	await wait(3.0)
	check("inimigo acerta o jogador", lone.hp < lone.max_hp, lone.hp)
	e._die()
	lone.hp = lone.max_hp

	# golpe silencioso
	var e2 := dummy(c + Vector3(0, 0, 4.2), 0.0)
	lone.crouching = true
	lone.global_position = c + Vector3(0, 0.1, 5.4)
	await wait(0.2)
	await hold("interact", 0.8)
	check("neutraliza por trás", e2.dead)

	# tiro do jogador
	var e3 := dummy(c + Vector3(2, 0, -7), 0.0)
	lone.crouching = false
	await wait(0.4)
	Input.action_press("aim")
	for i in 60:
		look_at(e3.chest())
		if i == 20:
			Input.action_press("fire")
		await wait(0.034)
	Input.action_release("fire")
	Input.action_release("aim")
	check("jogador abate inimigo mirando", e3.dead, [e3.hp, lone.ammo])

	# troca de arma e cápsulas
	var main_ammo := lone.ammo
	var fire: MeshInstance3D = lone.rig.gun.get_node("clarao")
	check("fogo só na ponta do cano", fire.global_position.distance_to(lone.rig.muzzle_pos()) < 0.02 and fire.scale.z < 0.5, fire.scale.z)
	await wait(0.2)
	check("clarão apaga", not fire.visible)
	check("cápsulas no chão", Fx._shells.size() > 5, Fx._shells.size())
	lone.swap_weapon()
	check("troca para o revólver", lone.weapon.model == "revolver" and lone.ammo == 6 and lone.reserve == 36)
	var e5 := dummy(c + Vector3(-2, 0, -4), 0.0)
	await wait(0.5)
	Input.action_press("aim")
	for i in 40:
		look_at(e5.chest())
		if i % 8 == 4:
			Input.action_press("fire")
		await wait(0.034)
		Input.action_release("fire")
	Input.action_release("aim")
	check("revólver dá um tiro por clique e abate", e5.dead and lone.ammo <= 4 and lone.ammo >= 1, [e5.hp, lone.ammo])
	var on_floor := Fx._shells.size()
	lone.start_reload()
	check("tambor solta as cápsulas ao recarregar", Fx._shells.size() > on_floor or on_floor >= Fx.MAX_SHELLS, [on_floor, Fx._shells.size()])
	lone.swap_weapon()
	check("volta com a munição que tinha", lone.weapon.model == "fuzil" and lone.ammo == main_ammo, [lone.ammo, main_ammo])
	var big := op("pesado")
	Game.switch_to(big)
	big.swap_weapon()
	check("escopeta do pesado", big.weapon.model == "escopeta" and big.weapon.pellets == 8)
	Game.switch_to(lone)
	await wait(0.2)
	check("companheiro volta à arma principal", big.weapon.model == "metralhadora")

	# munição do inimigo abatido
	lone.reserve = 0
	var drop: Node3D = Game.ammo_drops[-1]
	for d in Game.ammo_drops:
		if d != drop:
			d.queue_free()
	Game.ammo_drops.assign([drop])
	var before_n := Game.ammo_drops.size()
	await wait(0.2)
	check("munição não vem de longe", lone.reserve == 0)
	lone.global_position = drop.global_position + Vector3(0, 0.1, 0)
	await wait(0.2)
	check("recolhe munição do inimigo", lone.reserve == 30 and Game.ammo_drops.size() == before_n - 1, lone.reserve)
	lone.reserve = lone.weapon.reserve
	lone.global_position = c + Vector3(0, 0.1, 5.4)

	# arsenal: cada fuzil equipa, atira e guarda a proporção de munição
	var bad := []
	for m: String in Arsenal.long_guns():
		lone.ammo = roundi(lone.weapon.mag * 0.5)
		Arsenal.chosen[["lider", 0]] = m
		lone.equip()
		var n := lone.ammo
		lone.cooldown = 0.0
		lone._shoot(lone.global_position + Vector3(0, 1, -20), 1.0)
		if lone.weapon.model != m or lone.ammo != n - 1 or n != roundi(lone.weapon.mag * 0.5) or lone.rig.muzzle.z > -0.25:
			bad.append([m, n, lone.ammo])
	check("as 14 armas longas equipam e atiram", bad.is_empty() and Arsenal.long_guns().size() == 14, bad)
	lone.swap_weapon()
	bad = []
	for m: String in Arsenal.PISTOLS:
		Arsenal.chosen[["lider", 1]] = m
		lone.equip()
		lone.ammo = lone.weapon.mag
		lone.cooldown = 0.0
		lone._shoot(lone.global_position + Vector3(0, 1, -20), 1.0)
		if lone.weapon.model != m or lone.ammo != lone.weapon.mag - 1 or lone.weapon.auto:
			bad.append(m)
	check("as quatro pistolas equipam e atiram", bad.is_empty(), bad)
	Arsenal.chosen.erase(["lider", 1])
	lone.equip()
	lone.swap_weapon()
	lone.swap_weapon()
	Arsenal.chosen[["lider", 0]] = "akm"
	lone.equip()
	check("troca no arsenal não tira o revólver da mão", lone.weapon.model == "revolver")
	lone.swap_weapon()
	check("o fuzil escolhido fica guardado", lone.weapon.model == "akm", lone.weapon.model)
	Arsenal.chosen = {}
	lone.equip()
	check("volta à arma de origem", lone.weapon.model == "fuzil")
	lone.ammo = 11
	for i in Arsenal.options("lider").size() * 10: # dez voltas completas
		Arsenal.cycle("lider", 1)
		lone.equip()
	check("ficar trocando não cria nem perde munição", absi(lone.ammo - 11) <= 1 and lone.weapon.model == "fuzil", lone.ammo)
	Arsenal.chosen = {}
	lone.ammo = lone.weapon.mag
	lone.reserve = lone.weapon.reserve
	await wait(0.5)

	# marcação
	var sc := op("batedora")
	sc.global_position = c + Vector3(0, 0.1, 6)
	Game.switch_to(sc)
	await wait(3.5) # os companheiros param de atirar 3 s depois do último tiro
	var e4 := dummy(c + Vector3(0, 0, -6), 0.0)
	await wait(0.6)
	look_at(e4.chest())
	await wait(0.1)
	sc.use_ability()
	check("batedora marca", e4.marked > 0.0)

	# morteiro
	Game.switch_to(lone)
	lone.global_position = c + Vector3(0, 0.1, 8)
	sc.global_position = World.START
	e4._die()
	await wait(4.0)
	e4 = dummy(c + Vector3(0, 0, -6), 0.0)
	await wait(0.7)
	look_at(c + Vector3(0, 0, -5.5))
	await wait(0.1)
	lone.use_ability()
	await wait(5.0)
	check("morteiro abate", e4.dead, e4.hp)

	# queda, troca automática e reanimação pela IA
	remove_enemies()
	Game.following = true
	for o in Game.squad:
		o.hold_pos = Vector3.INF
		o.global_position = c + Vector3(randf_range(-2, 2), 0.1, 5)
	lone.hurt(999, c)
	check("queda troca o personagem", lone.downed and Game.player != lone)
	await wait(9.0)
	check("companheiro reanima", not lone.downed, lone.hp)

	# dados, alarme, reforços e extração
	Game.locate_camp()
	Game.player.global_position = World.DATA_POS + Vector3(0, 0.1, 0.5)
	await wait(0.2)
	await hold("interact", 3.3)
	check("dados copiados e alarme", Game.phase == Game.Phase.EXTRACT and Game.alarm)
	await wait(0.3)
	check("reforços chegam", Game.enemies.size() == 5, Game.enemies.size())
	var from := Game.enemies[0].global_position
	await wait(6.0)
	check("reforços avançam", Game.enemies[0].global_position.distance_to(from) > 8.0, Game.enemies[0].global_position.distance_to(from))
	remove_enemies()
	for o in Game.squad:
		o.global_position = c + Vector3(randf_range(-2, 2), 0.1, 2)
	await wait(Game.EXTRACT_TIME + 1.0)
	check("vitória", Game.phase == Game.Phase.ENDED and Game.victory, Game.end_text)

	await start()
	check("reinício limpo", Game.phase == Game.Phase.LOCATE and not Game.alarm and Game.enemies.size() == 13 and Game.squad.size() == 3)
	for o in Game.squad:
		o.hurt(9999, Vector3.ZERO)
	check("derrota", Game.phase == Game.Phase.ENDED and not Game.victory, Game.end_text)


# --- robô que joga a missão inteira ---------------------------------------------------

func _bot_run() -> void:
	# uma partida por processo: passe "bot 1", "bot 2"... e rode em paralelo
	var won := 0
	var args := OS.get_cmdline_user_args()
	var only := int(args[1]) if args.size() > 1 else 1
	for run: int in [only - 1]:
		seed(100 + run)
		await start()
		if args.size() > 2:
			for o in Game.squad:
				Arsenal.chosen[[o.id, 1 if args[2] in Arsenal.PISTOLS else 0]] = args[2]
				o.equip()
		await _bot()
		print("partida %d %s: %s, %s, tempo %ds, abates %d, vida %s" % [run + 1, args[2] if args.size() > 2 else "", "vitória" if Game.victory else "derrota ou tempo esgotado", Game.end_text, Game.elapsed, Game.kills, Game.squad.map(func(o: Operative) -> int: return int(o.hp))])
		won += 1 if Game.victory else 0
	check("o robô vence a partida", won > 0)


func _bot() -> void:
	var goals := [Vector3(8, 0, 72), Vector3(6, 0, 36), Vector3(14, 0, 18), Vector3(14, 0, 1), Vector3(2, 0, -26), World.DATA_POS, Vector3(28, 0, -62), World.EXTRACTION]
	var at := 0
	var last_log := 0.0
	var seen := "ninguém"
	while Game.phase != Game.Phase.ENDED and Game.elapsed < 420.0:
		await get_tree().physics_frame
		var p := Game.player
		if Game.elapsed - last_log > 30.0:
			last_log = Game.elapsed
			print("   t=%ds etapa %d pos %s fase %d abates %d alarme %s | %s vida %d munição %d+%d mirando %s, caídos %s" % [Game.elapsed, at, p.global_position.round(), Game.phase, Game.kills, Game.alarm,
				p.id, p.hp, p.ammo, p.reserve, seen, Game.squad.filter(func(o: Operative) -> bool: return not o.active()).map(func(o: Operative) -> String: return o.id)])
		var foe: Enemy = null
		var best := 44.0
		for e in Game.enemies:
			var d := e.global_position.distance_to(p.global_position)
			if not e.dead and d < best and Game.can_see(p.head(), e.chest()):
				foe = e
				best = d
		if p.ammo + p.reserve == 0: # sem munição: usa a outra arma
			p.swap_weapon()
		seen = "ninguém"
		if foe:
			var q := PhysicsRayQueryParameters3D.create(p.chest(), foe.chest(), Game.L_WORLD)
			var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
			seen = "inimigo a %d m em %s, estado %d, tiro %s" % [best, foe.global_position.round(), foe.state, "bloqueado" if hit else "livre"]
			look_at(foe.chest() + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)))
			Input.action_release("forward")
			Input.action_press("aim")
			# algo na frente da mira (poste, árvore): dá passos para o lado até limpar
			var blocked := Game.camera.aim_point().distance_to(foe.chest()) > 4.0
			Input.action_release("left")
			Input.action_release("right")
			if blocked:
				Input.action_press("right" if int(Game.elapsed / 2.5) % 2 == 0 else "left")
			if not p.weapon.auto and Input.is_action_pressed("fire"): # um tiro por clique
				Input.action_release("fire")
			elif p.global_position.distance_to(foe.global_position) < 45.0 and (p.weapon.auto or p.cooldown <= 0.0):
				Input.action_press("fire")
			continue
		for x: String in ["fire", "aim", "left", "right"]:
			Input.action_release(x)
		var fallen: Operative = null
		for o in Game.squad:
			if o.downed and not o.dead:
				fallen = o
		if fallen and Game.flat_dist(fallen.global_position, p.global_position) < 1.7:
			Input.action_release("forward")
			Input.action_press("interact")
			continue
		if fallen == null and p.hp < p.max_hp * 0.55 and at < 6:
			Input.action_release("forward")
			continue
		if Game.phase == Game.Phase.DATA and at == 5 and Game.flat_dist(p.global_position, World.DATA_POS) < 1.6:
			Input.action_release("forward")
			Input.action_press("interact")
			continue
		Input.action_release("interact")
		if Game.phase == Game.Phase.EXTRACT and at == 5:
			at = 6
		var goal: Vector3 = fallen.global_position if fallen else goals[at]
		if fallen == null and Game.flat_dist(goal, p.global_position) < 1.5:
			if at < goals.size() - 1 and at != 5:
				at += 1
			else:
				Input.action_release("forward")
			continue
		var dir := p._nav_dir(goal)
		if dir != Vector3.ZERO:
			Game.camera.yaw = atan2(-dir.x, -dir.z)
			Game.camera.pitch = -0.08
			Input.action_press("forward")
	for a in ["forward", "left", "right", "fire", "aim", "interact"]:
		Input.action_release(a)
