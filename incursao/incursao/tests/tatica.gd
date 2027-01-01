extends Node
## O quanto os inimigos são espertos em cada dificuldade (scripts/tatica.gd), sempre com os mesmos seis, no acampamento da missão 1.
## godot --headless --fixed-fps 60 --path . res://tests/tatica.tscn -- [0 a 3] [semente] [antes] [rastro]
## antes: o comportamento de quando não havia níveis, para comparar. rastro: guarda em shots/tatica_<nível>.json por onde cada um andou.
## Mede, com o jogador parado: quantos atiram juntos, quantos tiros e quanto dano, se alguém dá a volta e até que ângulo.
## Depois ele some de repente, e se conta quantos tiros vão para onde estava. E quanto tempo uma rajada perto segura cada um.

var fails := 0
var p: Operative
var nivel := 1


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	nivel = int(args[0]) if args else 1
	if "antes" in args:
		Tatica.prova = {"vez": 99, "memoria": 0.0, "flancos": 0, "folga": 99.0, "medo": 1.0, "calma": 0.35, "fora": 1.0, "muda": 0, "aviso": [1.2, 24.0]}
	seed(int(args[1]) if args.size() > 1 else 4)
	Arsenal.file = "user://arsenal_tatica_%d.cfg" % nivel
	Missions.file = "user://progresso_tatica_%d.cfg" % nivel
	Missions.hard = nivel
	(load("res://scripts/main.gd") as GDScript).set("mode", "missao")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	while not main._to_split.is_empty():
		await get_tree().process_frame
	main.play()
	p = Game.player
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()
	Game.hunt_t = 999.0
	Missions.hard = nivel
	for o in Game.squad:
		if o != p:
			o.global_position = Game.on_nav(World.CAMP + Vector3(0, 0, 90)) + Vector3.UP * 0.1
			o.hold_pos = o.global_position
	for i in 60:
		await get_tree().physics_frame
	await _luta()
	for f in [Missions.file, Arsenal.file]:
		DirAccess.remove_absolute(f)
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func check(what: String, ok: bool, info: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, info])
	fails += int(not ok)


func _luta() -> void:
	var t_ := Tatica.nivel()
	p.global_position = Game.on_nav(World.CAMP + Vector3(0, 0, 15)) + Vector3.UP * 0.1
	var at := p.global_position
	Game.camera.yaw = 0.0
	var all: Array[Enemy] = []
	for i in 6:
		var a := TAU * i / 6
		var onde := Game.on_nav(World.CAMP + Vector3(0, 0, -9) + Vector3(cos(a), 0, sin(a) * 0.6) * 8.0)
		var e: Enemy = Game.world.spawn_enemy(onde, [onde] as Array[Vector3])
		e.alert(at)
		all.append(e)
	# 1) quarenta segundos de luta
	var balas := {}
	var tiros := 0
	var dano := 0.0
	var rastro := []
	var soma := 0
	var juntos := 0 ## os que tinham a vez no mesmo instante, no pior caso
	var sem_vez := 0 ## tiros de quem não estava com ela
	var tinha := {}
	var ultimo := {}
	var vista := 0
	var voltas := 0
	var antes := 0
	var angulo := 0.0
	var eixo := Vector3(0, 0, -1)
	var ticks := 40 * 60
	p.hp = p.max_hp
	for t in ticks:
		for e in all:
			e.hp = e.max_hp
			e.suppressed = 0.0
		await get_tree().physics_frame
		p.global_position = Vector3(at.x, p.global_position.y, at.z)
		dano += p.max_hp - p.hp
		p.hp = p.max_hp
		var agora := 0
		for e in all:
			if balas.has(e) and e.ammo < balas[e]:
				tiros += 1
				ultimo[e] = t
				sem_vez += int(not tinha.get(e, false) and not Game.tatica._vez.has(e))
			balas[e] = e.ammo
			if t - int(ultimo.get(e, -999)) < 9: # a cadência deles é de uns 8 passos
				agora += 1
			vista += int(Game.can_see(at + Vector3.UP * 1.5, e.chest(), true))
			if e.target:
				var d := (e.global_position - at) * Vector3(1, 0, 1)
				angulo = maxf(angulo, rad_to_deg(eixo.angle_to(d.normalized())))
		for e in all:
			tinha[e] = Game.tatica._vez.has(e)
		juntos = maxi(juntos, Game.tatica.atirando(p))
		soma += agora
		if t % 15 == 0:
			rastro.append(all.map(func(e: Enemy) -> Array: return [snappedf(e.global_position.x - at.x, 0.1), snappedf(e.global_position.z - at.z, 0.1), int(e.cercando()), int(t - int(ultimo.get(e, -999)) < 15)]))
		var n := Game.tatica.cercando().size()
		voltas += maxi(0, n - antes)
		antes = n
	print("NIVEL %d %s: %.1f tiros por segundo, %.0f de dano por minuto, %.1f atirando juntos em média e até %d com a vez, à vista %d%% do tempo, %d voltas, ângulo até %.0f graus" % [nivel, Missions.LEVELS[nivel].name, tiros / (ticks / 60.0), dano / (ticks / 3600.0), float(soma) / ticks, juntos, 100 * vista / (ticks * 6), voltas, angulo])
	if "rastro" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute("res://shots")
		FileAccess.open("res://shots/tatica_%d.json" % nivel, FileAccess.WRITE).store_string(JSON.stringify(rastro))
	check("continuam atirando", tiros > 60, tiros)
	check("só atira quem tem a vez, e ela tem limite", sem_vez < 5 and juntos <= int(t_.vez) + 1, [juntos, sem_vez])
	check("dá a volta quem sabe", (voltas > 0) == (int(t_.flancos) > 0), voltas)
	if t_.flancos > 0:
		check("e chega de lado", angulo > 55.0, "%.0f graus" % angulo)
	# 2) o jogador some: para onde vão os tiros?
	for e in all:
		balas[e] = e.ammo
	p.global_position = Game.on_nav(World.CAMP + Vector3(0, 0, 80)) + Vector3.UP * 0.1
	var cegos := 0
	for t in 8 * 60:
		await get_tree().physics_frame
		for e in all:
			if e.ammo < balas[e] and e.target == null:
				cegos += 1
				if (e.aim_point - at).length() > 12.0 and not Game.enemies.any(func(o: Enemy) -> bool: return not o.dead and o.sem_ver < 1.5): # ninguém o reencontrou
					check("o tiro às cegas vai para onde ele estava", false, e.aim_point - at)
			balas[e] = e.ammo
	check("sem ver ninguém, atira onde o viu", cegos > 0 if t_.memoria > 0.0 else cegos == 0, "%d tiros" % cegos)
	# 3) uma rajada perto de cada um
	p.global_position = at
	for t in 3 * 60:
		await get_tree().physics_frame
	for e in all:
		e.suppressed = 0.0
		for i in 5:
			e.suppress(0.12)
	var preso := 0.0
	while all.any(func(e: Enemy) -> bool: return e.suppressed > 0.3) and preso < 8.0:
		await get_tree().physics_frame
		preso += 1.0 / 60.0
	print("       cinco balas perto seguram por %.1f s" % preso)
	for e in all:
		e.queue_free()
	Game.enemies.clear()
