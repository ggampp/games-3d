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
const L_BARRIER := 8 ## bloqueia corpos, mas não balas nem visão
const L_PROP := 32 ## bloqueia balas, mas não corpos nem visão: toras caídas, caixa de munição

const L_VEHICLE := 64 ## moto ou quadriciclo parado: só barra quem o jogador controla

const EXTRACT_TIME := 25.0

var phase := Phase.LOCATE
var alarm := false
var squad: Array[Operative] = []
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
var boarding := false ## no chão, esperando a equipe embarcar
var skip := false ## Enter pula a cena de voo
var flying := false ## cena de voo: ninguém comanda nada
var left_behind := 0.0 ## há quanto tempo o jogador espera sentado
var depots: Array[Dictionary] = [] ## tambores de combustível do garimpo
var boss: Enemy
var following := true
var extract_left := EXTRACT_TIME
var player_shot_ago := 99.0
var hit_flash := 0.0
var _waiting := false ## já avisou que falta o pesquisador
var kills := 0
var elapsed := 0.0
var end_text := ""
var victory := false


func reset() -> void:
	phase = Phase.LOCATE
	alarm = false
	squad.clear()
	enemies.clear()
	bushes.clear()
	covers.clear()
	interactables.clear()
	ammo_drops.clear()
	depots.clear()
	vehicles.clear()
	heli = null
	boarding = false
	flying = false
	skip = false
	left_behind = 0.0
	boss = null
	Fx.clear_shells()
	player = null
	following = true
	extract_left = EXTRACT_TIME
	_waiting = false
	player_shot_ago = 99.0
	kills = 0
	elapsed = 0.0
	end_text = ""
	victory = false


func say(text: String, secs := 3.5) -> void:
	message.emit(text, secs)


func _physics_process(delta: float) -> void:
	if player == null or phase == Phase.ENDED or get_tree().paused:
		return
	if boarding:
		_board(delta)
	if phase == Phase.BASE or flying:
		return
	elapsed += delta
	player_shot_ago += delta
	hit_flash = maxf(0.0, hit_flash - delta * 5.0)
	_collect_ammo()
	if phase == Phase.LOCATE and flat_dist(player.global_position, World.CAMP) < World.THICKET_R + 3.0:
		locate_camp()
	if phase == Phase.EXTRACT:
		_update_extraction(delta)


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
		if not in_extraction(player):
			return
		if world.hostage and not in_extraction(world.hostage):
			if not _waiting:
				_waiting = true
				say("O helicóptero só vem com o pesquisador na clareira.", 4.0)
			return
		say("Helicóptero a caminho. Segurem a clareira!", 5.0)
	extract_left -= delta
	if heli == null and extract_left < 14.0:
		world.call_heli(maxf(1.0, extract_left))
	if extract_left <= 0.0:
		extract_left = 0.0
		boarding = true
		say("Helicóptero no chão. Embarquem pela porta lateral!", 5.0)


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
	finish(true, ("%d de 3 operadores extraídos " % saved) + {"dados": "com os dados.", "combustivel": "depois de queimar o combustível do garimpo.", "refem": "com o pesquisador vivo.", "chefe": "depois de neutralizar o chefe."}[goal()])


## Lugar em um veículo para quem está a pé, quando o jogador dirige: a garupa dele ou outro
## veículo por perto. Devolve [veículo, lugar] ou vazio.
func ride_for(who: Soldier) -> Array:
	var lead := player.mount as Vehicle
	if lead == null:
		return []
	var walkers: Array = crew().filter(func(s: Soldier) -> bool: return s != player and s.active() and s.mount == null and s._hop <= 0.0 and (s is Operative or (s as Hostage).free_))
	walkers.sort_custom(func(a: Soldier, b: Soldier) -> bool: # quem não dirige escolhe primeiro
		if (a is Hostage) != (b is Hostage):
			return a is Hostage
		return flat_dist(a.global_position, lead.global_position) < flat_dist(b.global_position, lead.global_position))
	var spots := []
	if lead.free_seat() > 0:
		spots.append([lead, lead.free_seat()])
	for v in vehicles:
		if v != lead and flat_dist(v.global_position, lead.global_position) < 30.0:
			if v.driver() == null:
				spots.append([v, 0])
			elif v.free_seat() > 0:
				spots.append([v, v.free_seat()])
	for s: Soldier in walkers:
		var mine := []
		for x: Array in spots:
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


func objective_text() -> String:
	match phase:
		Phase.LOCATE: return "Localize o acampamento inimigo"
		Phase.DATA: return Missions.goal_text(goal(), depots_left())
		Phase.EXTRACT: return "Embarque no helicóptero" if boarding else "Chegue à clareira de extração"
		Phase.RANGE: return "Campo de tiro"
		Phase.BASE: return "Base Harpia"
	return ""


func objective_pos() -> Vector3:
	match phase:
		Phase.DATA:
			match goal():
				"combustivel": # o mais perto que ainda está de pé
					var near := World.warp(0.0, -29.0)
					var gap := INF
					for d in depots:
						if not d.burnt and not d.armed and flat_dist(d.pos, player.global_position) < gap:
							gap = flat_dist(d.pos, player.global_position)
							near = d.pos
					return near
				"chefe": return boss.global_position if boss and (boss.marked > 0.0 or boss.state == Enemy.State.COMBAT) else World.CAMP
			return World.DATA_POS
		Phase.EXTRACT: return heli.door() if boarding else World.EXTRACTION
	return World.CAMP


func locate_camp() -> void:
	if phase != Phase.LOCATE:
		return
	phase = Phase.DATA
	say("Acampamento localizado. " + {"dados": "Os dados estão na tenda de comando.", "combustivel": "São três depósitos de tambores.", "refem": "O pesquisador deve estar na tenda de comando.", "chefe": "O chefe está lá dentro: a Batedora pode marcá-lo com Q."}[goal()], 5.0)
	if goal() == "chefe" and (boss == null or boss.dead) or goal() == "combustivel" and depots_left() == 0:
		leave("")


func goal() -> String:
	return World.mission.get("goal", "dados")


func depots_left() -> int:
	return depots.filter(func(d: Dictionary) -> bool: return not d.burnt).size()


## Tarefa cumprida: falta sair dali.
func leave(text: String) -> void:
	phase = Phase.EXTRACT
	if text:
		say(text, 5.0)


func take_data() -> void:
	leave("Dados recuperados! Sigam para a extração.")
	raise_alarm()


func depot_burnt() -> void:
	if phase == Phase.ENDED:
		return
	var left := depots_left()
	if left == 0:
		leave("Os três depósitos queimaram! Sigam para a extração.")
	else:
		say("Depósito destruído. %s." % ("Falta 1" if left == 1 else "Faltam %d" % left), 3.5)
	raise_alarm()


func rescued() -> void:
	leave("Davi está com vocês. Levem-no vivo até a clareira.")


func boss_down() -> void:
	if phase in [Phase.LOCATE, Phase.DATA]:
		leave("Chefe neutralizado! Sigam para a extração.")
		raise_alarm()


func raise_alarm() -> void:
	if alarm or phase == Phase.ENDED:
		return
	alarm = true
	Sfx.play("alarm", -8.0)
	say("ALARME! Reforços inimigos a caminho.", 5.0)
	for e in enemies:
		if not e.dead and flat_dist(e.global_position, World.CAMP) < 45.0:
			e.alert(player.global_position)
	world.spawn_reinforcements()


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
	if op.mount is Vehicle and op.seat != 0: # quem o jogador controla sempre dirige
		(op.mount as Vehicle).swap()
	op.on_control()


func operative_fell() -> void:
	for o in squad:
		if not o.downed and not o.dead:
			if player.downed or player.dead:
				switch_to(o)
			return
	finish(false, "Toda a equipe foi abatida.")


func explode(pos: Vector3, radius: float, damage: float) -> void:
	Fx.explosion(pos, radius)
	Sfx.play_at("explosao", pos)
	noise(pos, 70.0)
	for e in enemies:
		_blast(e, pos, radius, damage)
	for o in squad:
		_blast(o, pos, radius, damage * 0.4)
	world.breaks.blast(pos, radius, damage)


func _blast(s: Soldier, pos: Vector3, radius: float, damage: float) -> void:
	var d := s.global_position.distance_to(pos)
	if d < radius and not s.dead:
		s._jolt(damage, pos, true)
		s.hurt(damage * (1.0 - 0.6 * d / radius), pos)


static func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
