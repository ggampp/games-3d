extends Node
## Estado global da missão: fase, alarme, equipe, inimigos, ruído e ordens.

signal message(text: String, secs: float)
signal ended(victory: bool, reason: String)
signal fired(from: Vector3, to: Vector3) ## tiro de quem o jogador controla

enum Phase { LOCATE, DATA, EXTRACT, ENDED, RANGE, BASE }

const L_WORLD := 1
const L_SQUAD := 2
const L_ENEMY := 4
const L_NAV := 16 ## só a navegação da IA enxerga
const L_ROOT := 256 ## raiz de árvore: só barra gente a pé (Raizes)
const L_BARRIER := 8 ## bloqueia corpos, mas não balas nem visão
const L_PROP := 32 ## bloqueia balas, mas não corpos nem visão: toras caídas, caixa de munição

const L_DEBRIS := 128 ## pedaço de coisa quebrada que ainda rola: só bate no cenário e nos outros pedaços
const L_VEHICLE := 64 ## moto ou quadriciclo parado: só barra quem o jogador controla

const EXTRACT_TIME := 25.0
const ESCAPE_FIRST := 4 ## missão cumprida: a primeira onda traz 4, e cada uma das seguintes, um a mais
const ESCAPE_CROWD := 16 ## perseguidores vivos ao mesmo tempo: a onda que passaria disso espera a equipe abrir espaço
const QUIET_SECS := 20.0 ## objetivo cumprido em silêncio: tempo até darem pela falta

var phase := Phase.LOCATE
var alarm := false
var squad: Array[Operative] = []
var allies: Array[Ally] = [] ## soldados do posto amigo, na defesa
var _far_fire := 0.0
var enemies: Array[Enemy] = []
var player: Operative
var world: World
var camera: CameraRig
var bushes: Array[Vector3] = [] ## x, raio, z
var covers: Array[Vector3] = [] ## x, raio, z
var interactables: Array[Dictionary] = []
var ammo_drops: Array[Node3D] = []
var vehicles: Array[Vehicle] = []
var heli: Heli ## o helicóptero em cena, se houver
var tatica := Tatica.new() ## o que os inimigos combinam: a vez de atirar e quem dá a volta
var boarding := false ## no chão, esperando a equipe embarcar
var skip := false ## Enter pula a cena de voo
var flying := false ## cena de voo: ninguém comanda nada
var left_behind := 0.0 ## há quanto tempo o jogador espera sentado
const BURN := ["combustivel", "maquinas", "laboratorio"] ## objetivos que são três coisas a queimar
var depots: Array[Dictionary] = [] ## tambores de combustível do garimpo
var tasks: Array[Dictionary] = [] ## cargas a marcar ou amostras a recolher
var stage := 0 ## qual dos objetivos da missão, quando há mais de um
var wave := 0 ## defesa do posto: onda em curso
var wave_t := 0.0 ## quanto falta para a próxima ou, durante a luta, há quanto tempo dura
var wave_on := false
var attackers: Array[Enemy] = []
var rush: Array = [] ## [lugar, aparência] de quem do ataque ainda vai surgir: um por quadro, para não engasgar
var boss: Enemy
var machine: Machine ## a escavadeira escondida, se a fase tem uma
var following := true
var extract_left := EXTRACT_TIME
var player_shot_ago := 99.0
var hit_flash := 0.0
var _waiting := false ## já avisou que falta o pesquisador
var hunt_t := 0.0 ## caçada: quanto falta para o próximo grupo
var hunts := 0 ## grupos que já vieram
var escape_waves := 0 ## ondas que vieram depois da missão cumprida
var _due := 0 ## quantos da onda não couberam nos veículos e ainda não acharam por onde entrar
var _coming: Array[Vector3] = [] ## de onde ainda falta sair gente do grupo: um de cada vez, para não engasgar
var _quiet := 0.0 ## há quanto tempo a equipe foge sem que ninguém tenha dado o alarme
var kills := 0
var elapsed := 0.0
var end_text := ""
var victory := false


func reset() -> void:
	Falas.clear()
	phase = Phase.LOCATE
	alarm = false
	squad.clear()
	allies.clear()
	enemies.clear()
	bushes.clear()
	covers.clear()
	interactables.clear()
	ammo_drops.clear()
	depots.clear()
	vehicles.clear()
	heli = null
	tatica = Tatica.new()
	boarding = false
	flying = false
	skip = false
	left_behind = 0.0
	tasks.clear()
	stage = 0
	wave = 0
	wave_on = false
	wave_t = 0.0
	attackers.clear()
	rush.clear()
	boss = null
	machine = null
	Fx.clear_shells()
	player = null
	following = true
	extract_left = EXTRACT_TIME
	_waiting = false
	player_shot_ago = 99.0
	kills = 0
	hunt_t = 0.0
	hunts = 0
	escape_waves = 0
	_due = 0
	_coming.clear()
	_quiet = 0.0
	elapsed = 0.0
	end_text = ""
	victory = false


func say(text: String, secs := 3.5) -> void:
	message.emit(Controls.word(text), secs)


func _physics_process(delta: float) -> void:
	if player == null or phase == Phase.ENDED or get_tree().paused:
		return
	if boarding:
		_board(delta)
	if phase == Phase.BASE or flying:
		return
	elapsed += delta
	player_shot_ago += delta
	tatica.passo(delta)
	hit_flash = maxf(0.0, hit_flash - delta * 5.0)
	_collect_ammo()
	if phase == Phase.LOCATE and flat_dist(player.global_position, World.CAMP) < World.THICKET_R + 3.0:
		locate_camp()
	if phase == Phase.LOCATE and allies:
		_siege(delta)
	if phase == Phase.DATA and goal() == "defesa":
		_defend(delta)
	if machine and phase != Phase.EXTRACT:
		machine.watch()
	if phase == Phase.EXTRACT:
		_update_extraction(delta)
	_hunt(delta)


## Dado o alarme, não param de chegar inimigos até a equipe entrar na clareira e o helicóptero ser chamado.
## Com a missão cumprida, vêm em ondas inteiras, cada uma com um inimigo a mais que a anterior.
## Quem sai com o objetivo cumprido sem fazer barulho ganha uns segundos: depois dão pela falta.
func _hunt(delta: float) -> void:
	if _coming:
		world.hunter(_coming.pop_back())
		return
	if world.mission.is_empty() or phase not in [Phase.LOCATE, Phase.DATA, Phase.EXTRACT] or extract_left < EXTRACT_TIME:
		return
	if phase == Phase.DATA and goal() == "defesa": # lá quem manda são as ondas
		return
	if not alarm:
		_quiet += delta if phase == Phase.EXTRACT else 0.0
		if _quiet > QUIET_SECS:
			raise_alarm()
		return
	hunt_t -= delta * (1.35 if phase == Phase.EXTRACT else 1.0)
	if hunt_t > 0.0:
		return
	var pace := Missions.pace(world.mission)
	world.tidy()
	if _due > 0: # o resto da onda, a pé
		_coming = world.hunt_spots(_due)
		_due -= _coming.size()
		hunt_t = 2.0 if _due > 0 else float(pace.every)
		return
	var after := enemies.filter(func(e: Enemy) -> bool: return e.hunter and not e.dead).size()
	var escape := phase == Phase.EXTRACT
	var n := ESCAPE_FIRST + escape_waves if escape else mini(pace.size, int(pace.most) - after)
	if n <= 0 or escape and after > 0 and after + n > ESCAPE_CROWD:
		hunt_t = 3.0 if escape else 5.0
		return
	var riders := world.chase(n, hunts)
	if player.mount is Boat: # na água, quem persegue vem de lancha
		if riders == 0: # já há o bastante, ou nenhuma curva as esconde
			hunt_t = 5.0
			return
	elif riders < n:
		_coming = world.hunt_spots(n - riders)
		if riders == 0 and _coming.is_empty(): # nenhum canto fora da vista: tenta de novo logo
			hunt_t = 2.0
			return
		_due = n - riders - _coming.size()
	hunts += 1
	hunt_t = 2.0 if _due > 0 else float(pace.every)
	if escape:
		escape_waves += 1
		say("Lanchas inimigas atrás de vocês!" if player.mount is Boat else "Onda %d: %d inimigos atrás de vocês%s" % [escape_waves, n, ", de motor!" if riders else "!"], 4.0)
		if riders:
			Falas.anyone("motor")
		elif escape_waves % 2 == 1:
			Falas.anyone("onda")
		else:
			Falas.radio("onda")
	elif hunts == 1:
		Falas.anyone("motor" if riders else "onda")
		say("Vem mais gente atrás de vocês, de motor!" if riders else "Mais inimigos na mata. Eles não vão parar de chegar!", 4.0)


## Quem o jogador controla recolhe a munição ao passar por cima.
func _collect_ammo() -> void:
	if not player.active():
		return
	for d in ammo_drops:
		if flat_dist(d.global_position, player.global_position) < 1.5:
			var n := player.take_ammo()
			if n > 0:
				ammo_drops.erase(d)
				d.queue_free()
				Sfx.play("click")
				say("+%d munição" % n, 1.5)
				return


func _update_extraction(delta: float) -> void:
	if extract_left <= 0.0:
		return
	if extract_left == EXTRACT_TIME: # o helicóptero é chamado de dentro da clareira
		if not in_extraction(player) or player.mount is Boat:
			return
		if world.hostage and not in_extraction(world.hostage):
			if not _waiting:
				_waiting = true
				say(Missions.say("refem", "wait"), 4.0)
			return
		say("Helicóptero a caminho. Segurem a clareira!", 5.0)
		Falas.radio("vindo")
	extract_left -= delta
	if heli == null and extract_left < 14.0:
		world.call_heli(maxf(1.0, extract_left))
	if extract_left <= 0.0:
		extract_left = 0.0
		boarding = true
		say("Helicóptero no chão. Embarquem pela porta lateral!", 5.0)
		Falas.radio("chao")


## Quem precisa estar a bordo para decolar.
func crew() -> Array:
	var all := []
	all.append_array(squad.filter(func(o: Operative) -> bool: return not o.dead))
	if world.hostage and not world.hostage.dead and phase != Phase.BASE:
		all.append(world.hostage)
	return all


## Com o jogador a bordo, decola quando não falta ninguém. Quem demora demais, mas está perto,
## é puxado para dentro; quem caiu longe fica para trás.
func _board(delta: float) -> void:
	if not player.aboard():
		left_behind = 0.0
		return
	left_behind += delta
	var missing := crew().filter(func(s: Soldier) -> bool: return not s.aboard())
	if left_behind > 14.0:
		for s: Soldier in missing:
			if s.active() and flat_dist(s.global_position, heli.global_position) < 30.0:
				heli.take(s)
		missing = missing.filter(func(s: Soldier) -> bool: return s.active() and not s.aboard() and s is not Operative)
	if missing.is_empty() and crew().all(func(s: Soldier) -> bool: return s._hop <= 0.0 or not s.aboard()):
		boarding = false
		flying = true
		world.take_off()


## Fim do voo de volta.
func extracted() -> void:
	flying = false
	var saved := squad.filter(func(o: Operative) -> bool: return o.aboard()).size()
	var held := " Do posto, %d de %d soldados vivos." % [allies.filter(func(a: Ally) -> bool: return not a.dead).size(), allies.size()] if allies else ""
	finish(true, ("%d de 3 operadores extraídos " % saved) + Missions.say(goal(), "won") + held)


## No jipe, a mochila grande só cabe atrás: quem a leva escolhe primeiro o lugar de trás, e os outros, a frente.
func _by_pack(spots: Array, s: Soldier) -> Array:
	var first := spots.filter(func(x: Array) -> bool: return x[0].suits(x[1], s))
	return first + spots.filter(func(x: Array) -> bool: return x not in first)


## Lugar em um veículo para quem está a pé, quando o jogador dirige: a garupa dele ou outro
## veículo por perto. Devolve [veículo, lugar] ou vazio.
func ride_for(who: Soldier) -> Array:
	var lead := player.mount as Vehicle
	if lead == null:
		return []
	var walkers: Array = crew().filter(func(s: Soldier) -> bool: return s != player and s.active() and s.mount == null and s._pending == null and s._hop <= 0.0 and (s is Operative or (s as Hostage).free_))
	walkers.sort_custom(func(a: Soldier, b: Soldier) -> bool: # quem não dirige escolhe primeiro
		if (a is Hostage) != (b is Hostage):
			return a is Hostage
		return flat_dist(a.global_position, lead.global_position) < flat_dist(b.global_position, lead.global_position))
	var spots := []
	for i in range(1, lead.seats.size()): # no jipe cabem todos
		if lead.seats[i] == null:
			spots.append([lead, i])
	for v in vehicles:
		if v != lead and not v.hostile() and flat_dist(v.global_position, lead.global_position) < 30.0:
			if v.seats[0] == null:
				spots.append([v, 0])
			elif v.free_seat() > 0:
				spots.append([v, v.free_seat()])
	for s: Soldier in walkers:
		var mine := []
		for x: Array in _by_pack(spots, s):
			if x[1] == 0 and s is Hostage or flat_dist(x[0].global_position, s.global_position) > 22.0:
				continue
			mine = x
			break
		spots.erase(mine)
		if s == who:
			return mine
	return []


func in_extraction(o: Soldier) -> bool:
	return flat_dist(o.global_position, World.EXTRACTION) < World.EXTRACTION_R


func finish(won: bool, reason: String) -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	victory = won
	end_text = reason
	ended.emit(won, reason)


## Em que parte do caminho pelo rio a equipe está: "ida" (indo ao trapiche), "lancha" (correndo para ela),
## "rio" (fugindo a bordo) ou nada.
func river_leg() -> String:
	var mode: String = World.mission.get("barco", "")
	if mode == "" or player == null or world.rio == null:
		return ""
	if phase == Phase.LOCATE and mode != "fuga" and (player.mount is Boat or Rio.near(Vector2(player.global_position.x, player.global_position.z)).x < 32.0 and player.global_position.z > World.SWELL_FROM + 20.0):
		return "ida"
	if phase == Phase.EXTRACT and mode != "ida" and extract_left == EXTRACT_TIME and not boarding:
		if player.mount is Boat:
			return "rio"
		return "lancha" if flat_dist(player.global_position, World.EXTRACTION) > 55.0 else ""
	return ""


func objective_text() -> String:
	match river_leg():
		"ida": return Themes.word("river")
		"lancha": return Themes.word("to_boat")
		"rio": return Themes.word("flee")
	match phase:
		Phase.LOCATE: return Missions.say("defesa", "locate") if goal() == "defesa" else Themes.word("locate")
		Phase.DATA:
			if goal() == "defesa":
				return _wave_text()
			if goal() == "escavadeira" and machine and machine.found:
				return Missions.say("escavadeira", ["uncover", "charge", "away", "away"][machine.state])
			return Missions.goal_text(goal(), depots_left() if goal() in BURN else tasks_left())
		Phase.EXTRACT: return "Embarque no helicóptero" if boarding else ("Fuja para a clareira de extração" if World.mission.get("escape", false) else "Chegue à clareira de extração")
		Phase.RANGE: return "Campo de tiro"
		Phase.BASE: return Themes.home()
	return ""


func objective_pos() -> Vector3:
	match river_leg():
		"ida", "rio":
			var head: Vector2 = Rio.ports[Boat.harbor()].head
			return Vector3(head.x, Relief.WATER + 1.0, head.y)
		"lancha": return world.rio.ours.global_position
	match phase:
		Phase.DATA:
			match goal():
				"combustivel", "maquinas", "laboratorio": # o mais perto que ainda está de pé
					var near := World.CAMP
					var gap := INF
					for d in depots:
						if d.goal == goal() and not d.burnt and not d.armed and flat_dist(d.pos, player.global_position) < gap:
							gap = flat_dist(d.pos, player.global_position)
							near = d.pos
					return near
				"cargas", "amostras", "animais":
					var near_ := World.CAMP
					var gap_ := INF
					for k in tasks:
						if k.goal == goal() and not k.done and flat_dist(k.pos, player.global_position) < gap_:
							gap_ = flat_dist(k.pos, player.global_position)
							near_ = k.pos
					return near_
				"escavadeira": return machine.clue(player.global_position) if machine else World.CAMP
				"defesa": return World.CAMP
				"chefe": return boss.global_position if boss and (boss.marked > 0.0 or boss.state == Enemy.State.COMBAT) else World.CAMP
			return World.DATA_POS
		Phase.EXTRACT: return heli.door() if boarding else World.EXTRACTION
	return World.CAMP


## O que fazer até achar o acampamento: no mapa comprido, primeiro a estrada.
func way_hint() -> String:
	if allies:
		return "%s A %d m." % [Missions.say("defesa", "hint"), roundi(flat_dist(player.global_position, World.CAMP))]
	if river_leg() == "ida":
		return Controls.word(Themes.word("river_hint")) % roundi(flat_dist(player.global_position, objective_pos()))
	if World.ROADS and player and player.global_position.z > (World.ROADS[0][-1] as Vector2).y + 20.0:
		return Themes.word("road")
	return Controls.word(Themes.word("follow"))


func locate_camp() -> void:
	if phase != Phase.LOCATE:
		return
	phase = Phase.DATA
	if goal() == "defesa":
		alarm = true
		hunt_t = 12.0
		wave_t = 14.0
		say(Missions.say("defesa", "taken"), 6.0)
		return
	say(Themes.word("found") + Missions.say(goal(), "hint"), 5.0)
	if not alarm:
		Falas.team(player, "acampamento")
	if _settled():
		leave("")


## O objetivo desta etapa já foi cumprido antes da hora?
func _settled() -> bool:
	match goal():
		"chefe": return boss == null or boss.dead
		"combustivel", "maquinas", "laboratorio": return depots_left() == 0
		"cargas", "amostras", "animais": return tasks_left() == 0
		"escavadeira": return machine == null or machine.state == Machine.State.BURNT
	return false


func goal() -> String:
	var all := Missions.goals(World.mission)
	return all[mini(stage, all.size() - 1)]


func depots_left() -> int:
	return depots.filter(func(d: Dictionary) -> bool: return not d.burnt and d.goal == goal()).size()


func tasks_left() -> int:
	return tasks.filter(func(t: Dictionary) -> bool: return not t.done and t.goal == goal()).size()


## Etapa cumprida: vem a próxima ou, se era a última, falta sair dali.
func leave(text: String) -> void:
	while stage + 1 < Missions.goals(World.mission).size():
		stage += 1
		if not _settled():
			say(text.get_slice("!", 0) + "! " + Missions.say(goal(), "hint") if text else Missions.say(goal(), "hint"), 6.0)
			return
	phase = Phase.EXTRACT
	Falas.radio("fuga" if World.mission.get("escape", false) else "cumprido", 1.2)
	if text and world.rio and World.mission.get("barco", "") != "ida":
		say(text.replace(" Sigam para a extração.", "") + " Corram para a lancha, no trapiche: a extração é rio abaixo!", 6.0)
	elif text and World.mission.get("escape", false):
		say(text.replace(" Sigam para a extração.", "") + " A extração fica longe, a %d m: fujam!" % roundi(flat_dist(player.global_position, World.EXTRACTION)), 6.0)
	elif text:
		say(text, 5.0)


## Uma carga marcada ou um lote de amostras recolhido.
func task_done(t: Dictionary) -> void:
	if t.done or phase == Phase.ENDED:
		return
	t.done = true
	Sfx.play("radio", -6.0)
	if t.has("on_done"):
		t.on_done.call()
	if t.goal != goal(): # de uma etapa que ainda não chegou: fica adiantado
		return
	if phase == Phase.LOCATE:
		phase = Phase.DATA
	if tasks_left() == 0:
		leave(Missions.say(goal(), "done"))
		raise_alarm()
	else:
		say("%s. %s." % [Missions.say(goal(), "step"), "Falta 1" if tasks_left() == 1 else "Faltam %d" % tasks_left()], 3.5)


# --- defesa do posto -------------------------------------------------------------------

func _wave_text() -> String:
	var all: Array = World.mission.waves
	if not wave_on:
		return Missions.say("defesa", "ready") % [mini(wave + 1, all.size()), all.size(), ceili(maxf(0.0, wave_t))]
	return Missions.say("defesa", "hold") % [wave, all.size(), Missions.left("defesa", attackers.size() + rush.size())]


func _defend(delta: float) -> void:
	attackers.assign(attackers.filter(func(e: Enemy) -> bool: return is_instance_valid(e) and not e.dead))
	if rush:
		var r: Array = rush.pop_back()
		attackers.append(world.attacker(r[0], r[1]))
	if wave_on:
		wave_t += delta
		if attackers.is_empty() and rush.is_empty() or wave_t > 110.0: # quem se perde na mata não segura a missão
			wave_on = false
			wave_t = 16.0
			attackers.clear()
			rush.clear()
			if wave == World.mission.waves.size():
				leave(Missions.say("defesa", "done"))
				return
			world.restock()
			say("Onda %d vencida. Há munição nova nas caixas." % wave, 4.0)
		return
	wave_t -= delta
	if wave_t <= 0.0:
		wave += 1
		wave_on = true
		wave_t = 0.0
		attackers.assign(world.send_wave(roundi(World.mission.waves[wave - 1] * float(Missions.level().foes)), wave))
		Sfx.play("alarm", -10.0)
		Falas.radio("defesa")
		say("Onda %d de %d!%s" % [wave, World.mission.waves.size(), " Parte deles vem dirigindo." if attackers.any(func(e: Enemy) -> bool: return e.mount != null) else ""], 3.0)


## Quem o inimigo pode ver e atacar.
func targets() -> Array:
	return squad + allies if allies and post_awake() else squad


## O posto e quem o cerca só lutam a sério com a equipe por perto; de longe, só se ouvem os tiros.
func post_awake() -> bool:
	return phase != Phase.LOCATE or flat_dist(player.global_position, World.CAMP) < 48.0


func _siege(delta: float) -> void:
	_far_fire -= delta
	if _far_fire > 0.0 or post_awake():
		return
	_far_fire = randf_range(1.6, 5.5)
	var at := World.CAMP + Vector3(randf_range(-22.0, 22.0), 1.4, randf_range(-22.0, 22.0))
	var sound: String = ["fuzil", "inimigo", "inimigo"].pick_random()
	for i in randi_range(2, 5):
		Sfx.play_at(sound, at, 3.0, 0.0, i * randf_range(0.11, 0.16))


func allies_up() -> int:
	return allies.filter(func(a: Ally) -> bool: return a.active()).size()


func ally_lost(who: Ally) -> void:
	var left := allies.filter(func(a: Ally) -> bool: return not a.dead).size()
	if left == 0 and phase in [Phase.LOCATE, Phase.DATA]:
		finish(false, Missions.say("defesa", "lost"))
	elif phase != Phase.ENDED:
		say("Perdemos: %s do posto. %s." % [who.title.to_lower(), "Resta 1" if left == 1 else "Restam %d" % left], 4.0)


func take_data() -> void:
	leave(Missions.say("dados", "done"))
	raise_alarm()


func depot_burnt(what: String) -> void:
	if phase == Phase.ENDED:
		return
	var left := depots_left()
	if goal() != what:
		pass # em missão de várias etapas, já fica adiantado
	elif left == 0:
		leave(Missions.say(what, "done"))
	else:
		say(Missions.say(what, "step") + ". %s." % ("Falta 1" if left == 1 else "Faltam %d" % left), 3.5)
	raise_alarm()


func machine_burnt() -> void:
	if phase in [Phase.LOCATE, Phase.DATA] and goal() == "escavadeira":
		leave(Missions.say("escavadeira", "done"))
	if phase != Phase.ENDED:
		raise_alarm()


func rescued() -> void:
	leave(Missions.say("refem", "done"))


func boss_down() -> void:
	if phase in [Phase.LOCATE, Phase.DATA] and goal() == "chefe":
		leave(Missions.say("chefe", "done"))
		raise_alarm()


func raise_alarm() -> void:
	if alarm or phase == Phase.ENDED:
		return
	alarm = true
	hunt_t = Missions.pace(world.mission).every
	Sfx.play("alarm", -8.0)
	for e in enemies:
		if not e.dead and flat_dist(e.global_position, World.CAMP) < 45.0:
			e.alert(player.global_position)
	var motors: bool = world.spawn_reinforcements()
	say("ALARME! Motores se aproximam: são reforços inimigos." if motors else "ALARME! Reforços inimigos a caminho.", 5.0)
	Falas.anyone("alarme")
	if motors:
		Falas.mate("motor", 1.0, 4.0)


## Um som se espalha: quem estiver dentro do raio vai investigar.
func noise(pos: Vector3, radius: float) -> void:
	radius *= world.hearing if world else 1.0
	if radius > 19.0 and world and world.fauna:
		world.fauna.startle(pos, radius)
	for e in enemies:
		if not e.dead and e.global_position.distance_to(pos) < radius:
			e.hear(pos)


## Tiros da equipe fazem barulho e suprimem inimigos perto da trajetória.
func squad_shot(shooter: Operative, from: Vector3, to: Vector3) -> void:
	if shooter == player:
		player_shot_ago = 0.0
		fired.emit(from, to)
	noise(from, shooter.weapon.noise)
	var radius := shooter.suppress_radius()
	for e in enemies:
		if e.dead:
			continue
		var c := e.global_position + Vector3.UP
		if Geometry3D.get_closest_point_to_segment(c, from, to).distance_to(c) < radius:
			e.suppress(shooter.weapon.suppress)


## A equipe só abre fogo por conta própria depois que o combate começou.
func weapons_free() -> bool:
	if alarm or player_shot_ago < 3.0:
		return true
	for e in enemies:
		if not e.dead and e.state == Enemy.State.COMBAT:
			return true
	return false


func in_bush(pos: Vector3) -> bool:
	for b in bushes:
		if Vector2(b.x - pos.x, b.z - pos.z).length_squared() < b.y * b.y:
			return true
	return false


## O cinturão de mato alto do acampamento barra a visão dos dois lados, a não ser de perto.
func thicket(from: Vector3, to: Vector3) -> bool:
	if phase in [Phase.RANGE, Phase.BASE] or from.distance_to(to) < 9.0:
		return false
	var a := flat_dist(from, World.CAMP) < World.THICKET_R
	var b := flat_dist(to, World.CAMP) < World.THICKET_R
	if a or b:
		return a != b
	var c := Vector2(World.CAMP.x, World.CAMP.z)
	return Geometry2D.get_closest_point_to_segment(c, Vector2(from.x, from.z), Vector2(to.x, to.z)).distance_to(c) < World.THICKET_R


func can_see(from: Vector3, to: Vector3, through_leaves := false) -> bool:
	if not through_leaves and thicket(from, to):
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to, L_WORLD)
	return get_viewport().find_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Ponto caminhável mais próximo.
func on_nav(pos: Vector3) -> Vector3:
	var map := get_viewport().find_world_3d().navigation_map
	pos.y = Ragdoll.ground(pos, true)
	return NavigationServer3D.map_get_closest_point(map, pos) if NavigationServer3D.map_get_iteration_id(map) > 0 else pos


func switch_to(op: Operative) -> void:
	if op == player or op.downed or op.dead or flying:
		return
	player = op
	for o in squad: # a ordem de avançar era de quem estava no comando: os outros voltam a seguir
		o.order = Vector3.INF
	if op.mount is Boat: # no barco cada um fica no seu posto, e o leme segue com quem está nele
		Boat.teach((op.mount as Boat).role(op.seat))
	elif op.mount is Vehicle and op.seat != 0: # quem o jogador controla sempre dirige
		(op.mount as Vehicle).swap(op.seat)
	op.on_control()


func operative_fell() -> void:
	for o in squad:
		if not o.downed and not o.dead:
			if player.downed or player.dead:
				switch_to(o)
			return
	Falas.radio("derrota", 1.5)
	finish(false, "Toda a equipe foi abatida.")


func explode(pos: Vector3, radius: float, damage: float) -> void:
	Fx.explosion(pos, radius)
	Sfx.play_at("explosao", pos)
	noise(pos, 70.0)
	for e in enemies:
		_blast(e, pos, radius, damage)
	for o: Soldier in squad + allies:
		_blast(o, pos, radius, damage * 0.4)
	world.breaks.blast(pos, radius, damage)


func _blast(s: Soldier, pos: Vector3, radius: float, damage: float) -> void:
	var d := s.global_position.distance_to(pos)
	if d < radius and not s.dead:
		s._jolt(damage, pos, true)
		s.hurt(damage * (1.0 - 0.6 * d / radius), pos)


static func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
