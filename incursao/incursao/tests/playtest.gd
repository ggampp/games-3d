extends Node
## Testes automáticos das regras do jogo, mais uma partida inteira jogada por um robô.
## godot --headless --fixed-fps 60 --path . res://tests/playtest.tscn [-- bot 1 [ak47]]
## Com o nome de um fuzil do arsenal, o robô joga com a equipe toda armada dele.

const FULL := ["batedora", "lider", "pesado", "inimigo"] ## estes passam por todas as armas
var CAST: Array = ["batedora", "lider", "pesado"] + Rig.FOES
var main: Node
var fails := 0


func _ready() -> void:
	seed(7)
	Missions.file = "user://progresso_teste.cfg" # não mexe no progresso nem na dificuldade de quem joga
	DirAccess.remove_absolute(Missions.file)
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


var mission := 0 ## qual de Missions.LIST


func start(where := "missao") -> void:
	if main:
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", where)
	script.set("mission", mission)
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


## Contorno do tronco vestido: para cada altura e direção, até onde vai a superfície.
func _trunk_shape(r: Rig) -> Dictionary:
	var out := {}
	var put := func(p: Vector3) -> void:
		var key := Vector2i(floori(p.y / 0.05), floori(atan2(p.x, -p.z) / 0.2618))
		out[key] = maxf(out.get(key, 0.0), Vector2(p.x, p.z).length())
	for g: MeshInstance3D in r.torso.find_children("*", "MeshInstance3D", true, false):
		for v in g.mesh.get_faces():
			put.call(v)
	var body: MeshInstance3D = r.body.find_children("*", "MeshInstance3D", true, false)[0]
	var a := body.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var n := bones.size() / vs.size()
	for i in vs.size():
		var w := 0.0
		for j in n:
			var bone := bones[i * n + j]
			var id := String(body.skin.get_bind_name(bone)) if body.skin else r.sk.get_bone_name(bone)
			if id == "" and body.skin:
				id = r.sk.get_bone_name(body.skin.get_bind_bone(bone))
			if id.trim_prefix(Rig.BONE) in ["Hips", "Spine", "Spine1", "Spine2"]:
				w += weights[i * n + j]
		if w > 0.8:
			put.call(r.body.transform * vs[i] - Vector3(0, r.pivot, 0))
	return out


## Distância de um ponto até a superfície do tronco; negativa = por dentro.
func _outside(shape: Dictionary, p: Vector3) -> float:
	var key := Vector2i(floori(p.y / 0.05), floori(atan2(p.x, -p.z) / 0.2618))
	return Vector2(p.x, p.z).length() - float(shape.get(key, 0.0))


## Regras em partes, para rodar ao mesmo tempo: `-- corpos`, `-- jogo` e `-- quebra`. Sem nada, todas.
var _part := ""


func _rules() -> void:
	for a in OS.get_cmdline_user_args():
		if a in ["corpos", "jogo", "quebra"]:
			_part = a
	await start()
	check("cena montada", Game.squad.size() == 3 and Game.enemies.size() == Missions.LIST[0].foes, Game.enemies.size())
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
	check("cada inimigo com uma arma diferente", unique.size() == Missions.LIST[0].foes and pistols.size() in [3, 4], held)
	remove_enemies()

	if _part in ["", "corpos"]:
		_bodies()
	if _part in ["corpos", "quebra"]:
		if _part == "quebra":
			await _breaking()
			await _range()
		return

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

	# relevo: ninguém nasce enterrado, o leito não é caminho e os pés acompanham a rampa
	var buried := []
	for x in range(-64, 65, 4):
		var wet := NavigationServer3D.map_get_closest_point(get_viewport().find_world_3d().navigation_map, Vector3(x, -1.95, 10.0))
		if (absf(wet.x - x) > 2.4 or wet.y > -1.1) and absf(x - World.BRIDGE_X) > 3.0: # pedras desviam um pouco
			buried.append(["leito sem passagem", x, wet])
	var hill := Vector3.ZERO
	for x in range(-60, 61, 3):
		for z in range(-90, 91, 3):
			var p := Vector3(x, 0, z)
			if Relief.normal(x, z).y < 0.93 and absf(z - 10) > 8 and Game.flat_dist(Game.on_nav(p), p) < 0.1:
				hill = Relief.on(p)
	var climber := dummy(hill, 0.0)
	await wait(1.0)
	for f: String in ["LeftFoot", "RightFoot"]:
		var foot: Vector3 = climber.rig.sk.global_transform * climber.rig.sk.get_bone_global_pose(climber.rig.sk.find_bone(Rig.BONE + f)).origin
		if absf(foot.y - Relief.at(foot.x, foot.z) - climber.rig.ankle_h) > 0.09:
			buried.append([f, "longe do chão", foot.y - Relief.at(foot.x, foot.z), climber.rig.ankle_h])
	if absf(climber.global_position.y - Relief.at(climber.global_position.x, climber.global_position.z)) > 0.08:
		buried.append(["corpo fora do chão", climber.global_position, hill])
	Game.enemies.erase(climber)
	climber.queue_free()
	check("relevo: leito sem caminho, corpo e pés no chão da rampa", hill != Vector3.ZERO and buried.is_empty(), buried)

	# árvores: modelo só perto e à frente; atrás, só sombra; derrubada, some de todos os níveis
	var f := Game.world.forest
	f.set_process(false)
	var eye := Vector3(0, 1.7, 60)
	f.refresh(eye, Vector3.FORWARD, 1.2)
	var odd_trees := []
	var seen := [0, 0, 0]
	for i in f._x.size():
		var gap := Vector3(f._x[i], f._y[i], f._z[i]).distance_to(eye)
		var level := f._state[i] & 3
		seen[level] += 1
		if level == 1 and gap > Forest.NEAR + 12.0 or level > 0 and gap > Forest.FAR + 1.6:
			odd_trees.append(["modelo longe demais", gap])
		if level > 0 and f._z[i] > eye.z + f._r[i] * 3.0 + 6.0:
			odd_trees.append(["modelo atrás da câmera", f._z[i]])
		if level == 0 and gap < Forest.FAR and f._z[i] < eye.z - 4.0 and absf(f._x[i]) < (eye.z - f._z[i]) * 1.1:
			odd_trees.append(["sumiu na frente", f._x[i], f._z[i]])
	check("árvores: modelo perto e à frente, imagem ao longe", odd_trees.is_empty() and seen[1] > 0 and seen[2] > seen[1] and f.count[2] == f._x.size(), [seen, odd_trees.slice(0, 4)])
	f.set_process(true)
	check("o cinturão esconde o acampamento dos dois lados, menos de perto", Game.thicket(Vector3(5, 1, -8), World.CAMP) and Game.thicket(World.CAMP, Vector3(5, 1, -8)) and not Game.thicket(Vector3(2, 1, -16), Vector3(1, 1, -21)) and not Game.thicket(Vector3(1, 1, -30), World.CAMP))

	# animais: todos vivos, no chão e fora dos troncos; fogem de gente e de tiro
	var fauna := Game.world.fauna
	var born := 0
	for p: Array in Themes.now.fauna:
		born += int(p[1]) * (p[2] as Array).size()
	var lost := []
	for b in fauna.all:
		var y := b.position.y - Relief.at(b.position.x, b.position.z)
		var low: bool = b.me.brain in ["bando", "tatu", "paca", "cacador"]
		if b.state == "" and b.kind != "sapo" or low and (absf(y) > 0.12 or not fauna.open_at(b.position, -0.05)) or y < -0.9:
			lost.append([b.kind, b.state, b.position.snappedf(0.1), y])
	check("%d animais no mapa, cada um no seu lugar" % born, fauna.all.size() == born and lost.is_empty(), lost)
	var birds := fauna.all.filter(func(b: Bicho) -> bool: return b.kind == "saira" and b.state == "galho" and b.position.y - Relief.at(b.position.x, b.position.z) < 3.0) # as de galho alto não ligam para quem está parado embaixo
	birds.sort_custom(func(x: Bicho, y: Bicho) -> bool: return x.position.distance_to(fauna.eye) > y.position.distance_to(fauna.eye))
	var bird: Bicho = birds[0] # a mais longe da câmera: também tem de perceber
	bird.alarm = 0.0
	var intruder := dummy(Relief.on(bird.position + Vector3(1.5, 0, 0)), 0.0) # inimigo também espanta: o voo entrega onde ele está
	intruder.process_mode = Node.PROCESS_MODE_DISABLED
	var perched := bird.position
	await wait(3.0)
	check("ave levanta voo quando um inimigo chega", bird.position.distance_to(perched) > 3.0, [bird.state, bird.position.distance_to(perched), perched, bird.alarm, bird.wait, fauna.eye.distance_to(perched)])
	Game.enemies.erase(intruder)
	intruder.queue_free()
	var paca: Bicho = fauna.all.filter(func(b: Bicho) -> bool: return b.kind == "paca")[0]
	var before_shot := paca.position
	Game.noise(before_shot + Vector3(6, 0, 0), 41.0)
	await wait(2.0)
	check("tiro cala a mata e a paca corre para longe", fauna.hush > 3.0 and paca.position.distance_to(before_shot + Vector3(6, 0, 0)) > 9.0, [fauna.hush, paca.position.distance_to(before_shot)])
	var climber_ := fauna.all.filter(func(b: Bicho) -> bool: return b.kind == "esquilo")[0] as Bicho
	climber_.scare(climber_.position + Vector3(2, 0, 0), 6.0)
	await wait(6.0)
	check("esquilo assustado sobe na árvore", climber_.state in ["sobe", "desce"] and climber_.position.y - Relief.at(climber_.position.x, climber_.position.z) > 1.0, [climber_.state, climber_.position])

	# rio a pé: devagar, sem agachar, com a arma erguida; a equipe vem junto e ninguém fica preso
	Game.switch_to(lead)
	for i in 3:
		Game.squad[i].global_position = Relief.on(Vector3(-22.0 + i * 1.6, 0, 17.0), 0.1)
		Game.squad[i].hold_pos = Vector3.INF
		Game.squad[i].order = Vector3.INF
	Game.camera.yaw = 0.0
	await wait(0.2)
	Input.action_press("forward")
	Input.action_press("run")
	var deep := 0.0
	var quick := 0.0
	var since := 0
	var gun_low := 9.0
	for i in 540:
		await get_tree().physics_frame
		deep = maxf(deep, lead.wade)
		if lead.wade > 0.9:
			since += 1
			if since > 40: # o embalo da margem já passou
				quick = maxf(quick, lead.velocity.length())
			gun_low = minf(gun_low, lead.rig.muzzle_pos().y - Relief.WATER)
		if lead.global_position.z < 2.0:
			break
	Input.action_release("forward")
	Input.action_release("run")
	check("o líder atravessa o rio a pé", lead.global_position.z < 3.0 and lead.global_position.y > -0.3 and deep > 0.9, [lead.global_position, deep])
	check("na água ninguém corre, e a arma fica fora dela", quick < 3.2 and gun_low > 0.1, [quick, gun_low])
	check("fora do rio a roupa ainda está molhada", lead._soak > 0.8, lead._soak)
	await wait(7.0)
	for o in Game.squad:
		check("%s chega à outra margem" % o.id, o.global_position.z < 6.5 and o.wade < 0.1, o.global_position)
	var by_water := NavigationServer3D.map_get_path(get_viewport().find_world_3d().navigation_map, Relief.on(Vector3(-22, 0, 18)), Relief.on(Vector3(-22, 0, 2)), true)
	var by_bridge := NavigationServer3D.map_get_path(get_viewport().find_world_3d().navigation_map, Relief.on(Vector3(9, 0, 18)), Relief.on(Vector3(9, 0, 2)), true)
	check("a IA atravessa pela água longe da ponte e usa a ponte quando está perto", Array(by_water).any(func(q: Vector3) -> bool: return q.y < -1.0) and Array(by_bridge).all(func(q: Vector3) -> bool: return q.y > -0.6), [by_water.size(), by_bridge.size()])

	# ponte de corda
	var a := Vector3(World.ROPE_X, 0, 19)
	var b := Vector3(World.ROPE_X, 0, 1)
	var before := NavigationServer3D.map_get_path(get_viewport().find_world_3d().navigation_map, a, b, true)
	lead.global_position = Vector3(World.ROPE_X, 0.1, World.BANK_S + 2.0)
	await wait(0.2)
	check("corda negada ao líder", lead.interact.has("blocked"))
	Game.switch_to(op("pesado"))
	op("pesado").global_position = lead.global_position
	await hold("interact", 3.0)
	await wait(0.3)
	check("pesado lança a ponte", Game.world.rope_deployed)
	var after := NavigationServer3D.map_get_path(get_viewport().find_world_3d().navigation_map, a, b, true)
	check("com a ponte de corda, o caminho deixa de passar pela água", path_len(a, b) < 25.0 and Array(before).any(func(q: Vector3) -> bool: return q.y < -1.0) and Array(after).all(func(q: Vector3) -> bool: return q.y > -0.6), [before.size(), after.size()])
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
	check("durante a troca não se atira", not lone.can_fire() and lone.rig.duo.u >= 0.0)
	var e5 := dummy(c + Vector3(-2, 0, -4), 0.0)
	await wait(0.8)
	Input.action_press("aim")
	for i in 40:
		look_at(e5.chest())
		if i % 8 == 4:
			Input.action_press("fire")
		await wait(0.034)
		Input.action_release("fire")
	Input.action_release("aim")
	check("revólver dá um tiro por clique e abate", e5.dead and lone.ammo <= 4 and lone.ammo >= 1, [e5.hp, lone.ammo])
	lone.start_reload()
	await wait(0.8)
	var fresh := Fx._shells.filter(func(s: Dictionary) -> bool: return s.left > 7.0).size()
	check("tambor solta as cápsulas ao recarregar", fresh == lone.weapon.mag - lone.ammo, [fresh, lone.ammo])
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
	check("as 20 armas longas equipam e atiram", bad.is_empty() and Arsenal.long_guns().size() == 20, bad)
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
	check("o helicóptero espera no chão", Game.boarding and Game.phase == Game.Phase.EXTRACT, Game.phase)
	await wait(8.0)
	Game.player.global_position = Game.heli.door() + Vector3(0, 0.1, 0)
	await wait(0.2)
	await hold("interact", 0.5)
	await wait(14.0)
	check("vitória", Game.phase == Game.Phase.ENDED and Game.victory, Game.end_text)

	if _part == "":
		await _breaking()
		await _range()

	await start()
	check("reinício limpo", Game.phase == Game.Phase.LOCATE and not Game.alarm and Game.enemies.size() == Missions.LIST[0].foes and Game.squad.size() == 3 and Game.world.breaks.felled == 0 and Game.world.breaks.chunks.is_empty())
	for o in Game.squad:
		o.hurt(9999, Vector3.ZERO)
	check("derrota", Game.phase == Game.Phase.ENDED and not Game.victory, Game.end_text)


## Campo de tiro: alvos, mesa de testes, placar e volta à missão.
func _range() -> void:
	await start("campo")
	var f := Game.world as ShootingRange
	check("campo de tiro abre", f != null and Game.phase == Game.Phase.RANGE and Game.enemies.is_empty() and f.steels.size() == 6 and f.sheets.size() == 2)
	await wait(0.5)
	var me := Game.player
	var shoot := func(at: Vector3) -> void:
		me.ammo = me.weapon.mag
		me.cooldown = 0.0
		me.reload_left = 0.0
		me._shoot(at, 0.0)
	var bad := []
	# aço: soa, conta dano e não quebra; cabeça vale mais
	for i in 5:
		for part: Array in [[Vector3(0, -0.70, 0), "corpo"], [Vector3(0, -0.17, 0), "cabeça"]]:
			var st: Dictionary = f.steels[i]
			st.ang = 0.0
			st.vel = 0.0
			st.pivot.rotation.x = 0.0
			await wait(0.05)
			f.last = {}
			shoot.call(st.pivot.to_global(part[0]))
			if not String(f.last.get("title", "")).ends_with(part[1]):
				bad.append([i, part[1], f.last.get("title", "")])
			await wait(0.1)
	check("alvos de aço de 10 a 90 m respondem, corpo e cabeça", bad.is_empty() and absf(f.steels[4].ang) + absf(f.steels[4].vel) > 0.01, bad)
	check("placar conta tiros e acertos", f.shots == 10 and f.hits == 10, [f.shots, f.hits])
	shoot.call(f.sheets[0].at)
	check("centro do papel vale 10", f.last.get("points", 0) == 10 and f.sheets[0].holes.size() == 1, f.last)
	shoot.call(f.sheets[0].at + Vector3(0.30, 0, 0))
	check("longe do centro vale menos, e o agrupamento é medido", f.last.points < 5 and absf(ShootingRange.spread_of(f.sheets[0].holes) - 0.30) < 0.03, f.last.points)
	shoot.call(Vector3(0, 60, -40))
	await wait(3.2)
	shoot.call(Vector3(0, 60, -40))
	check("tiro para o céu conta como erro", f.last.has("miss") and f.shots == 14 and f.hits == 12, [f.last.get("title", ""), f.shots, f.hits])

	# cada objeto da mesa, nas cinco distâncias: aparece, quebra e volta
	bad = []
	for i in ShootingRange.OBJECTS.size():
		f.set_pad(1, 1 if i % 3 == 0 else 0)
		await wait(0.1)
		var rec: Dictionary = f.pad.rec
		var where := Vector3(ShootingRange.PAD_X, 0, ShootingRange.LINE - ShootingRange.DISTANCES[f.far])
		if rec.is_empty() or rec.broken or Game.flat_dist(rec.pos, where) > 0.1:
			bad.append([f.pad.what.title, "não apareceu"])
			continue
		rec.hp = 1.0 # o último tiro é de verdade
		var aim: Vector3 = rec.pos + Vector3.UP * (f.pad.what.size.y * 0.5 if f.pad.what.has("size") else 1.3)
		me.global_position = Vector3(where.x, 0.05, where.z + 8.0)
		await wait(0.05)
		shoot.call(aim)
		if not rec.broken or f.log_.is_empty() or f.log_[0].title != f.pad.what.title:
			bad.append([f.pad.what.title, "não quebrou ou não entrou no placar", f.last.get("title", "")])
		await wait(ShootingRange.BACK_IN + 0.6)
		if f.pad.rec.is_empty() or f.pad.rec.broken:
			bad.append([f.pad.what.title, "não voltou"])
	check("os %d objetos da mesa aparecem, quebram e voltam" % ShootingRange.OBJECTS.size(), bad.is_empty(), bad)
	me.global_position = f.start + Vector3.UP * 0.05
	f.reset_all()
	check("repor tudo zera o placar", f.shots == 0 and f.log_.is_empty() and f.slots.all(func(s: Dictionary) -> bool: return not s.rec.is_empty() and not s.rec.broken))

	# trocar de personagem põe o novo na linha e tira os outros da frente
	Game.switch_to(op("pesado"))
	await wait(0.3)
	check("quem assume vai para a linha", Game.flat_dist(Game.player.global_position, f.start) < 0.6 and Game.squad.all(func(o: Operative) -> bool: return o == Game.player or o.global_position.z > ShootingRange.LINE + 3.0))
	var kept := Arsenal.chosen.duplicate()
	main._range_input(_key(KEY_T))
	check("T troca a arma na hora", Game.player.weapon.model != "metralhadora", Game.player.weapon.model)
	Arsenal.chosen = kept
	(load("res://scripts/main.gd") as Script).set("mode", "missao")


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	return ev


## O registro quebrável de um tipo mais perto de um ponto.
func thing(kind: String, near: Vector3) -> Dictionary:
	var best := {}
	for r in Game.world.breaks.recs:
		if r.kind == kind and (best.is_empty() or Game.flat_dist(r.pos, near) < Game.flat_dist(best.pos, near)):
			best = r
	return best


func _breaking() -> void:
	await start()
	remove_enemies()
	var b := Game.world.breaks
	var lone := op("lider")
	Game.switch_to(lone)
	Game.following = false
	for o in Game.squad:
		o.hold_pos = o.global_position
	var trees := b.recs.filter(func(r: Dictionary) -> bool: return r.kind == "arvore").size()

	# tiros de verdade derrubam a árvore, e quem está atrás dela se machuca
	var tree := {}
	for r in b.recs:
		if r.kind == "arvore" and r.r < 0.35 and Game.flat_dist(r.pos, World.START) < 60.0:
			for k in 8: # um lado com a linha livre
				var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8)
				var from: Vector3 = Game.on_nav(r.pos - way * 6.0)
				if Game.flat_dist(from, r.pos - way * 6.0) < 0.3 and Game.can_see(from + Vector3.UP * 1.35, r.pos + Vector3.UP * 1.2 - way * (r.r + 0.1)) and tree.is_empty():
					tree = r
					tree.way = way
					lone.global_position = from + Vector3.UP * 0.05
	await wait(0.3)
	var way: Vector3 = tree.way
	var victim := dummy(tree.pos + way * 4.0, 0.0)
	victim.process_mode = Node.PROCESS_MODE_DISABLED
	var covers := Game.covers.size()
	var tall: float = (tree.xf_trunk as Transform3D).basis.y.length()
	var shots := 0
	while not tree.broken and shots < 80:
		lone.ammo = 30
		lone._shoot(tree.pos + Vector3.UP * 1.2, 0.3)
		shots += 1
		await wait(0.05)
	check("tiros derrubam a árvore", tree.broken and shots > 6 and shots < 45, shots)
	check("ela deixa de ser cobertura", Game.covers.size() == covers - 1)
	await wait(6.0)
	check("cai deitada para o lado oposto ao tiro", b.falling.is_empty() and b.fallen.size() == 1 and (b.fallen[0].pivot.global_basis.y as Vector3).dot(way) > 0.9, b.fallen.size())
	var tip: Vector3 = b.fallen[0].pivot.global_transform * Vector3(0, tall - tree.cut, 0) if b.fallen else Vector3.INF
	check("a ponta fica no chão", absf(tip.y - Ragdoll.ground(tip)) < 0.6, tip.y - Ragdoll.ground(tip))
	check("fere quem estava embaixo", victim.hp < victim.max_hp, victim.hp)
	var stump := thing("toco", tree.pos)
	check("sobra o toco, que ainda segura quem passa", not stump.is_empty() and stump.pos.is_equal_approx(tree.pos))
	check("a vista abre por cima do toco", Game.can_see(tree.pos - way * 1.0 + Vector3.UP * 2.2, tree.pos + way * 1.0 + Vector3.UP * 2.2))
	b.hurt(stump, 9999.0, way, tree.pos)
	b.hurt(b.fallen[0].rec, 9999.0, way, tree.pos)
	check("toco e tora também se quebram", b.fallen.is_empty() and thing("toco", tree.pos).get("pos", Vector3.INF) != tree.pos)

	# montado em pedaços: o tiro abre um buraco só onde pega, e o resto fica de pé
	var crate := thing("caixa", World.CAMP)
	var where: Vector3 = crate.pos
	var full := b._pieces(crate.model, b._mesh_of(crate.node).get_active_material(0), Color.WHITE).size()
	var front := where + Vector3(0, 0.75, 0)
	var ray := func(up: float) -> Dictionary:
		return b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(where + Vector3(0, up, 3.0), where + Vector3(0, up, 0.3), Game.L_WORLD))
	var worst := 0
	var hits := 0
	b.hit(thing("tronco", World.CAMP).body, World.START, Vector3.UP, Vector3.DOWN, 1.0) # carrega sons e partículas, que o jogo já usou a esta altura
	b._sound("lasca", World.START)
	while hits < 6 and (not crate.has("parts") or crate.parts.all(func(p: Dictionary) -> bool: return p.on)):
		var h: Dictionary = ray.call(0.75)
		var t := Time.get_ticks_usec()
		b.hit(crate.body, h.position if h else front, Vector3.BACK, Vector3.FORWARD, 29.0)
		worst = maxi(worst, Time.get_ticks_usec() - t)
		hits += 1
		await wait(0.1)
	var left: int = crate.parts.filter(func(p: Dictionary) -> bool: return p.on).size()
	check("o tiro solta só os pedaços da área atingida", not crate.broken and left < full and left > full / 2, "%d tiros, %d de %d no lugar" % [hits, left, full])
	check("a bala seguinte entra pelo buraco", (ray.call(0.75) as Dictionary).is_empty() or absf(ray.call(0.75).position.z - where.z) < 0.45, ray.call(0.75).get("position", Vector3.INF) - where)
	check("a caixa furada ainda é cobertura", Game.covers.has(crate.cover))
	for part in crate.parts: # sem a base, o que está em cima não fica no ar
		part.hp = 9999.0
	for i in full:
		if b._broken_up[crate.model][i].base:
			crate.parts[i].hp = 1.0
	b.hurt(crate, 40.0, Vector3.FORWARD, where, 1.01)
	check("sem apoio até o chão, desaba", crate.broken)
	for id: String in ["sacos", "mesa_radio"]:
		var r := {}
		for x in b.recs:
			if x.get("model", "") == id:
				r = x
		var t := Time.get_ticks_usec()
		b.hurt(r, 29.0, Vector3.FORWARD, r.pos + Vector3(0, 0.6, 0.3))
		worst = maxi(worst, Time.get_ticks_usec() - t)
	check("montar os pedaços no impacto não engasga", worst < 12000, "%.1f ms no pior" % (worst / 1000.0))

	# cada tipo de coisa some, perde a colisão e vira pedaços menores que ela
	var bad := []
	for k: Array in [["caixa", "caixa"], ["sacos", "sacos"], ["pedra", "pedra"], ["tronco", "tronco"], ["fogueira", "fogueira"], ["mesa", "mesa_radio"], ["municao", "caixa_municao"], ["lona", ""], ["mastro", ""], ["bambu", ""]]:
		var r := thing(k[0], World.CAMP)
		var box: Vector3 = b._mesh_of(r.node).mesh.get_aabb().size if k[1] else Vector3.ZERO
		b.chunks.clear()
		b.hurt(r, 99999.0, Vector3.FORWARD, r.pos + Vector3.UP)
		if not r.broken or b.by_body.has(r.body):
			bad.append([k[0], "não quebrou"])
		if k[1]:
			if b.chunks.size() < 5:
				bad.append([k[0], "poucos pedaços", b.chunks.size()])
			for c in b.chunks:
				var s: Vector3 = (c.box as AABB).size
				if s.x > box.x * 0.8 and s.z > box.z * 0.8 and s.y > box.y * 0.8:
					bad.append([k[0], "pedaço grande demais", s, box])
		await wait(0.1)
	await wait(5.0)
	for c in b.chunks:
		if not c.has("litter") and (not c.has("done") or c.pos.y > 1.0 or c.pos.y < -0.3):
			bad.append(["pedaço não assentou", c.pos])
	check("tudo quebra em pedaços menores que assentam no chão", bad.is_empty(), bad)
	check("caixa de munição destruída deixa um pouco no chão", Game.ammo_drops.size() >= 1 and Game.interactables.filter(func(i: Dictionary) -> bool: return i.label == "Pegar munição").size() == 2)

	# a ponte aguenta: sem ela a missão poderia ficar sem saída
	for i in 30:
		Game.explode(Vector3(World.BRIDGE_X, 0, 10), 6.0, 130.0)
	await wait(0.2)
	check("a ponte não quebra e o caminho continua", path_len(World.START, World.DATA_POS) < 260.0 and path_len(World.DATA_POS, World.EXTRACTION) < 120.0)

	# morteiro: derruba o que estiver perto e poupa o que está longe
	var target := thing("caixa", Vector3(6, 0, -40))
	var far_n := b.recs.filter(func(r: Dictionary) -> bool: return Game.flat_dist(r.pos, target.pos) > 12.0).size()
	Game.explode(target.pos + Vector3(2, 0, 0), 6.0, 130.0)
	check("morteiro quebra o que está perto e só isso", target.broken and b.recs.filter(func(r: Dictionary) -> bool: return Game.flat_dist(r.pos, target.pos) > 12.0).size() == far_n)

	# moita ceifada deixa de esconder
	var bush: Vector3 = Game.bushes[4]
	var spot := Vector3(bush.x, 0, bush.z)
	for i in 60:
		var side := Vector3.RIGHT.rotated(Vector3.UP, i * 0.7) * 5.0
		var off := side.cross(Vector3.UP).normalized() * randf_range(-bush.y, bush.y)
		b.mow(spot + side + off + Vector3.UP, spot - side + off + Vector3.UP * 0.8)
	check("moita ceifada a tiros deixa de esconder", not Game.bushes.has(bush))
	check("outras árvores continuam em pé", b.recs.filter(func(r: Dictionary) -> bool: return r.kind == "arvore").size() > trees - 8, trees)


# --- robô que joga a missão inteira ---------------------------------------------------

func _bot_run() -> void:
	# uma partida por processo: passe "bot 1", "bot 2"... e rode em paralelo
	var won := 0
	var args := Array(OS.get_cmdline_user_args())
	for a: String in args.duplicate(): # "bot 1 missao=3 nivel=2"
		if a.begins_with("nivel="):
			Missions.hard = int(a.trim_prefix("nivel="))
			Missions.save()
			args.erase(a)
		if a.begins_with("tema="):
			Missions.file = "user://progresso_teste_%s.cfg" % a.trim_prefix("tema=")
			Themes.use(a.trim_prefix("tema="))
			Missions.save()
			args.erase(a)
		if a.begins_with("missao="):
			mission = int(a.trim_prefix("missao=")) - 1
			args.erase(a)
	var only := int(args[1]) if args.size() > 1 else 1
	for run: int in [only - 1]:
		seed(100 + run)
		await start()
		if args.size() > 2:
			for o in Game.squad:
				Arsenal.chosen[[o.id, 1 if args[2] in Arsenal.PISTOLS else 0]] = args[2]
				o.equip()
		await _bot()
		print("%s: " % Missions.LIST[mission].name, "partida %d %s: %s, %s, tempo %ds, abates %d, vida %s" % [run + 1, args[2] if args.size() > 2 else "", "vitória" if Game.victory else "derrota ou tempo esgotado", Game.end_text, Game.elapsed, Game.kills, Game.squad.map(func(o: Operative) -> int: return int(o.hp))])
		for o in Game.squad:
			if not o.aboard():
				print("   trajeto: %s, malha a %.2f m, velocidade %.1f, preso há %.1f s, alvo %s, ordem %s" % [Array(o._path).slice(o._path_i, o._path_i + 3).map(func(q: Vector3) -> Vector3: return q.snappedf(0.1)), Game.flat_dist(Game.on_nav(o.global_position), o.global_position), o.velocity.length(), o._stuck, o._target, o.order])
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = o._shape
				q.transform = Transform3D(Basis.IDENTITY, o.global_position + Vector3.UP * 0.95)
				q.margin = 0.12
				q.collision_mask = Game.L_WORLD | Game.L_BARRIER
				for h in o.get_world_3d().direct_space_state.intersect_shape(q):
					print("   encosta em ", Game.world.breaks.by_body.get(h.collider, {}).get("kind", h.collider), " em ", (h.collider as Node3D).global_position.snappedf(0.1))
				print("   ficou para trás: %s em %s, água %.1f, caído %s, indo a %s" % [o.id, o.global_position.snappedf(0.1), o.wade, o.downed, o._post.snappedf(0.1)])
		won += 1 if Game.victory else 0
	check("o robô vence a partida", won > 0)


## Mapa comprido: o robô sobe no jipe com a equipe, segue a estrada e para 60 m antes do fim, para
## o motor não acordar o acampamento.
func _bot_drive() -> void:
	var p := Game.player
	while Game.flying or p.aboard():
		await get_tree().physics_frame
	var jeep: Vehicle = Game.vehicles.filter(func(v: Vehicle) -> bool: return v.car)[0]
	p.global_position = jeep.global_transform * Vector3(-1.7, 0.1, 0.3)
	for i in 24:
		await get_tree().physics_frame
	Input.action_press("interact")
	for i in 24:
		await get_tree().physics_frame
	Input.action_release("interact")
	for i in 720:
		await get_tree().physics_frame
		if Game.squad.all(func(o: Operative) -> bool: return o.mount == jeep and o._hop <= 0.0):
			break
	check("a equipe sobe no jipe", jeep.driver() == p and Game.squad.all(func(o: Operative) -> bool: return o.mount == jeep))
	var road: Array = World.ROADS[0]
	var left := 0.0
	var to: Array[Vector3] = []
	for i in range(road.size() - 1, 1, -1): # de trás para a frente, até sobrar 60 m
		left += road[i].distance_to(road[i - 1])
		if left > 60.0:
			to.push_front(Vector3(road[i - 1].x, 0, road[i - 1].y))
	var i := 0
	var t := 0.0
	while i < to.size() and t < 200.0 and jeep.driver() == p:
		var d: Vector3 = to[i] - jeep.global_position
		if Vector2(d.x, d.z).length() < 2.6:
			i += 1
			continue
		var off := wrapf(atan2(-d.x, -d.z) - jeep._yaw, -PI, PI)
		Input.action_release("left")
		Input.action_release("right")
		if absf(off) > 0.05:
			Input.action_press("left" if off > 0.0 else "right", clampf(absf(off) * 2.2, 0.2, 1.0))
		var want := lerpf(jeep.spec.top, 2.5, smoothstep(0.15, 0.9, absf(off)))
		if jeep.speed < want:
			Input.action_release("back")
			Input.action_press("forward")
		else:
			Input.action_release("forward")
		t += 1.0 / 60.0
		await get_tree().physics_frame
	for a: String in ["forward", "left", "right"]:
		Input.action_release(a)
	Input.action_press("back")
	while jeep.speed > 0.3:
		await get_tree().physics_frame
	Input.action_release("back")
	check("o jipe leva a equipe pela estrada", i == to.size(), "%d de %d pontos em %d s" % [i, to.size(), t])
	Input.action_press("interact")
	for k in 6:
		await get_tree().physics_frame
	Input.action_release("interact")
	for k in 420:
		await get_tree().physics_frame
		if Game.squad.all(func(o: Operative) -> bool: return o.mount == null):
			break
	check("todos descem no fim da estrada", Game.squad.all(func(o: Operative) -> bool: return o.mount == null))


func _bot() -> void:
	var on := func(line: int, k: int) -> Vector3: return Vector3(World.PATHS[line][k].x, 0, World.PATHS[line][k].y) # pontos do rastro
	var goals := [on.call(0, 2), on.call(0, 4), Vector3(World.BRIDGE_X, 0, 18), Vector3(World.BRIDGE_X, 0, 1), on.call(0, -2), World.DATA_POS, on.call(2, 1), World.EXTRACTION]
	var at := 0
	var last_log := 0.0
	var seen := "ninguém"
	var jam := 0
	var limit := 420.0
	if World.ROADS: # mapa comprido: primeiro a estrada, de jipe
		await _bot_drive()
		limit += Game.elapsed
		if World.mission.get("escape", false): # a fuga é pela estrada, de ponto em ponto: a busca de caminho não alcança tão longe
			var back := []
			var i := Road.line.size() - 1
			while i > 0 and Road.line[i].y < World.EXTRACTION.z:
				back.append(Vector3(Road.line[i].x, 0, Road.line[i].y))
				i -= 100
			goals = goals.slice(0, 6) + back + goals.slice(6)
			limit += 150.0
	var river: String = World.mission.get("barco", "")
	limit += 260.0 if river else 0.0
	while Game.phase != Game.Phase.ENDED and Game.elapsed < limit:
		await get_tree().physics_frame
		var p := Game.player
		if p.mount is Boat: # no rio: o companheiro pilota e o robô atira
			for x: String in ["forward", "fire", "aim", "left", "right"]:
				Input.action_release(x)
			Marujo.act(p.mount)
			continue
		if p._pending:
			continue
		if river and Game.river_leg() == "lancha" and Game.flat_dist(Game.world.rio.ours.global_position, p.global_position) < Vehicle.REACH + 0.6:
			Game.world.rio.ours.mount(p, 0)
			continue
		if Game.elapsed - last_log > 30.0:
			last_log = Game.elapsed
			if Game.world.hostage:
				print("   refém em %s, solto %s, a %.0f m" % [Game.world.hostage.global_position.round(), Game.world.hostage.free_, Game.flat_dist(Game.world.hostage.global_position, p.global_position)])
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
		if fallen == null and p.hp < p.max_hp * 0.54 and at < 6:
			Input.action_release("forward")
			continue
		if at == 5 and Game.phase != Game.Phase.EXTRACT:
			goals[5] = Game.objective_pos() # depósito, tenda ou chefe, conforme a missão
			if Game.machine and Game.machine.state == Machine.State.ARMED: # longe da carga
				goals[5] = Vector3(World.TREADS[-14].x, 0, World.TREADS[-14].y)
		if Game.world.hostage and Game.phase == Game.Phase.EXTRACT and at >= 6 and Game.flat_dist(Game.world.hostage.global_position, p.global_position) > 12.0:
			Input.action_release("forward") # espera o pesquisador alcançar
			continue
		if Game.flying or p.aboard():
			continue
		if Game.boarding:
			goals[-1] = Game.heli.door()
			at = goals.size() - 1
			if Game.flat_dist(goals[-1], p.global_position) < Heli.REACH - 0.4:
				Input.action_release("forward")
				Input.action_press("interact")
				continue
		if Game.phase == Game.Phase.DATA and at == 5 and p.interact.get("label", "") in _asks():
			Input.action_release("forward")
			Input.action_press("interact")
			continue
		Input.action_release("interact")
		if Game.phase == Game.Phase.EXTRACT and at == 5:
			at = 6
		if river in ["fuga", "ida_volta"] and Game.phase == Game.Phase.EXTRACT and at >= 6 and at < goals.size() - 1: # de volta pelo rastro até a lancha; depois do rio, só falta a clareira
			at = goals.size() - 1
		var goal: Vector3 = fallen.global_position if fallen else (Game.objective_pos() if Game.river_leg() == "lancha" else goals[at])
		if fallen == null and Game.flat_dist(goal, p.global_position) < 1.5:
			if at < goals.size() - 1 and at != 5:
				at += 1
			else:
				Input.action_release("forward")
			continue
		var dir := p._nav_dir(goal)
		if Game.boarding and Game.flat_dist(Game.heli.global_position, p.global_position) < 9.6: # a malha não sabe do helicóptero
			dir = ((Game.heli.round_to_door(p.global_position) - p.global_position) * Vector3(1, 0, 1)).normalized()
		if dir != Vector3.ZERO:
			Game.camera.yaw = atan2(-dir.x, -dir.z)
			Game.camera.pitch = -0.08
			Input.action_press("forward")
			jam = jam + 1 if p.velocity.length() < 0.4 else maxi(0, jam - 2)
			Input.action_release("jump")
			if jam % 60 == 30: # tronco ou mureta no caminho: passa por cima, como uma pessoa faria
				Input.action_press("jump")
			if jam > 60: # preso atrás de algo que a malha não conhece, como uma moto largada na trilha: contorna
				Input.action_press("right" if (jam / 90) % 2 == 0 else "left")
				Game.camera.yaw += 0.9 if (jam / 90) % 2 == 1 else -0.9
	for a in ["forward", "left", "right", "fire", "aim", "interact", "jump"]:
		Input.action_release(a)


## Os rótulos do que se faz para cumprir a missão.
func _asks() -> Array:
	return Missions.goals(World.mission).map(func(g: String) -> String: return Missions.say(g, "label")).filter(func(l: String) -> bool: return l != "") + [Missions.say("escavadeira", "arm")]


## Poses, recarga, troca e quedas de todo o elenco: não depende do mapa.
func _bodies() -> void:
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
			var duty := Rig.duty_at(v.length())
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
	for who: String in CAST:
		for m: String in (["fuzil", "m14", "uzi", "glock"] if who in FULL else ["ak47", "glock"]):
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
				var two: bool = left.distance_to(r.gun.transform * (r.foregrip + Vector3(0, 0, r.slide))) < 0.16
				var right_ok: bool = (hand.call("Right") as Vector3).distance_to(r.gun.transform * Vector3(0.018, -0.07, 0.03)) < 0.14
				if two != (mode in ["mirando", "recarregando"]) or not right_ok or (not two and left.x > -0.2):
					wrong.append([who, m, mode, left])
				r.free()
	check("arma em uma mão no repouso e em duas ao mirar", wrong.is_empty(), wrong)

	# recarga: a mão esquerda vai ao carregador e ao cinto, sem saltos, e a arma volta inteira
	var clumsy := []
	var slowest := 0
	var total := 0
	for m: String in Rig.WEAPONS:
		for dry: bool in [true, false]:
			var r := Rig.new()
			add_child(r)
			r.setup("lider")
			r.set_weapon(m, true)
			for i in 40:
				r.update(1.0 / 60.0, Vector3.ZERO, false, true, 0.0, false)
			var whole := r.gun_mesh.mesh
			var t0 := Time.get_ticks_usec()
			Reload.split(m)
			slowest = maxi(slowest, Time.get_ticks_usec() - t0)
			total += Time.get_ticks_usec() - t0
			r.reload_dry = dry
			r.reload_missing = 5
			var last := Vector3.INF
			var jump := 0.0
			var lowest := 9.0
			var near := 9.0
			var shown := false
			for i in 132:
				r.reload_u = i / 132.0
				r.on_guard = true
				r.update(1.0 / 60.0, Vector3.ZERO, false, true, 0.0, false)
				var at := r.body.transform * r.sk.get_bone_global_pose(r.sk.find_bone("mixamorig_LeftHand")).origin
				if last != Vector3.INF:
					jump = maxf(jump, at.distance_to(last))
				last = at
				lowest = minf(lowest, at.y)
				if i > 60:
					near = minf(near, at.distance_to(r.gun.position))
				shown = shown or r.reload._mag.visible
			var changed := r.gun_mesh.mesh != whole
			r.reload_u = -1.0
			r.update(1.0 / 60.0, Vector3.ZERO, false, true, 0.0, false)
			if jump > 0.09 or lowest > 1.12 or near > 0.26 or not shown or not changed or r.gun_mesh.mesh != whole or r.reload._mag.visible:
				clumsy.append([m, dry, "salto %.3f mais baixa %.2f perto %.2f" % [jump, lowest, near], shown, changed])
			r.reload_u = 0.3 # interrompida no meio: troca de arma e queda
			r.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, false)
			r.reload_u = -1.0
			r.set_weapon("glock", true)
			if r.reload.on or r.reload._mag.visible or r.gun_mesh.mesh != Rig._mesh_cache["glock"]:
				clumsy.append([m, "sobrou peça ao trocar de arma"])
			r.free()
	check("as %d armas recarregam com gesto completo" % Rig.WEAPONS.size(), clumsy.is_empty(), clumsy)
	print("       separar as peças de uma arma: até %.1f ms, todas %.0f ms" % [slowest / 1000.0, total / 1000.0])

	# troca: a mão direita larga uma arma e pega a outra no corpo, sem nada saltar
	var fumbled := []
	for who: String in Operative.DATA:
		var pair := [Operative.DATA[who].weapon.model, Operative.DATA[who].second.model]
		for aim: bool in [true, false]:
			var r := Rig.new()
			add_child(r)
			r.setup(who)
			r.set_weapon(pair[0], true, pair[1])
			for i in 60:
				r.update(1.0 / 60.0, Vector3.ZERO, false, aim, 0.0, false)
			for to: int in [1, 0, 1, 0]:
				var gone := r.gun.position
				var kept := r.duo.mesh.position
				r.set_weapon(pair[to], false, pair[1 - to], to == 1)
				var hand := Vector3.INF
				var leap := 0.0
				var fly := 0.0
				if r.gun.position.distance_to(kept) > 0.01 or r.duo.mesh.position.distance_to(gone) > 0.01:
					fumbled.append([who, pair[to], "as armas trocaram de lugar antes do gesto"])
				var frames := 0
				var reach := 9.0
				while r.duo.u >= 0.0 and frames < 200:
					var was := [r.gun.position, r.duo.mesh.position]
					r.update(1.0 / 60.0, Vector3.ZERO, false, aim, 0.0, false)
					frames += 1
					var at := r.body.transform * r.sk.get_bone_global_pose(r.sk.find_bone("mixamorig_RightHand")).origin
					if hand != Vector3.INF:
						leap = maxf(leap, at.distance_to(hand))
					hand = at
					fly = maxf(fly, maxf(r.gun.position.distance_to(was[0]), r.duo.mesh.position.distance_to(was[1])))
					reach = minf(reach, at.distance_to(r.duo.stowed(true) * r._wrist_in_gun(r.reach > 0.4)))
				if leap > 0.12 or fly > 0.14 or reach > 0.12 or frames > 80 or r.duo.mesh.position.distance_to(r.duo.stowed(to == 0).origin) > 0.01:
					fumbled.append("%s para %s: mão %.3f arma %.3f coldre %.2f quadros %d" % [who, pair[to], leap, fly, reach, frames])
				if to == 1: # interrompida no meio: volta sem saltar
					r.set_weapon(pair[0], false, pair[1], false)
					for i in 25:
						r.update(1.0 / 60.0, Vector3.ZERO, false, aim, 0.0, false)
					r.set_weapon(pair[1], false, pair[0], true)
					for i in 90:
						r.update(1.0 / 60.0, Vector3.ZERO, false, aim, 0.0, false)
					if r.duo.u >= 0.0 or r.model != pair[1] or r.duo.model != pair[0]:
						fumbled.append([who, "troca interrompida não terminou"])
			r.update(1.0 / 60.0, Vector3.ZERO, false, aim, 0.0, true)
			r.free()
	check("a troca passa pelo coldre e nada salta", fumbled.is_empty(), fumbled)

	# pistola de joelho no chão: braços quase retos, joelho direito no chão, base aberta
	var bent := []
	for who: String in CAST:
		var r := Rig.new()
		add_child(r)
		r.setup(who)
		r.set_weapon("glock", true)
		for i in 90:
			r.update(1.0 / 60.0, Vector3.ZERO, true, true, 0.0, false)
		var j := r._joints # ombros, quadris, cabeça, cotovelos, pulsos, joelhos, tornozelos
		var right := rad_to_deg((j[6] - j[1]).angle_to(j[8] - j[6]))
		var left := rad_to_deg((j[5] - j[0]).angle_to(j[7] - j[5]))
		var gap := j[12].x - j[11].x
		if right > 55.0 or left > 50.0 or j[10].y > 0.2 or j[9].y < 0.35 or gap < 0.2:
			bent.append("%s: cotovelos %d e %d graus, joelhos %.2f e %.2f, base %.2f" % [who, right, left, j[10].y, j[9].y, gap])
		r.free()
	check("de joelho com pistola: braços esticados e base firme", bent.is_empty(), bent)

	# braços fora do corpo: o eixo do braço nunca entra no colete, com qualquer arma
	var inside := []
	for who: String in CAST:
		var r := Rig.new()
		add_child(r)
		r.setup(who)
		var shape := _trunk_shape(r)
		for m: String in (Rig.WEAPONS.keys() if who in FULL else ["ak47", "g3", "glock"]):
			for mode: String in ["mirando", "guarda", "recarregando", "correndo"]:
				r.set_weapon(m, true)
				r.on_guard = mode in ["guarda", "recarregando"]
				r.reload_dry = true
				r.reload_missing = 5
				var worst := 1.0
				var elbow_in := 1.0
				var from := 40 if mode != "recarregando" else 20
				for i in 40 + from * (6 if mode == "recarregando" else 1):
					r.reload_u = clampf((i - 20) / 120.0, 0.0, 0.99) if mode == "recarregando" and i >= 20 else -1.0
					r.update(1.0 / 60.0, Vector3(0, 0, -6.0) if mode == "correndo" else Vector3.ZERO, false, mode == "mirando", 0.0, false)
					if i < 40 or i % 4:
						continue
					var inv := r.torso.transform.affine_inverse()
					var elbow := inv * r._joints[6]
					var wrist := inv * r._joints[8]
					elbow_in = minf(elbow_in, elbow.x - r.shoulders[1].x)
					for k in 6:
						worst = minf(worst, _outside(shape, elbow.lerp(wrist, k / 5.0)))
				r.reload_u = -1.0
				r.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, false)
				if worst < -0.006 or (mode not in ["recarregando", "correndo"] and elbow_in < -0.03 and worst < 0.12):
					inside.append("%s %s %s: braço %.3f, cotovelo %.3f" % [who, m, mode, worst, elbow_in])
		r.free()
	check("nenhum braço direito entra no corpo ou no colete", inside.is_empty(), inside)

	# quedas: o corpo para deitado, sem afundar, sem esticar e com a arma no chão
	var odd := []
	for who: String in CAST:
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
