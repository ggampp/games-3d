extends Node
## Partida filmada: joga pelas teclas do jogador, com a câmera suave de quem segura um mouse.
## Serve de marco: a mesma cena, gravada antes e depois de uma mudança grande, mostra a diferença.
## godot --write-movie saida.avi --fixed-fps 60 --resolution 1920x1080 --path . res://tests/filme.tscn -- cena [opções]
## cenas: base | missao. Opções: tema=amazonia fase=1 secs=60 nivel=1 semente=1 ar (chega de helicóptero)
##        quem=batedora (quem se controla) de=2 (começa no ponto 2 do rastro) mapa (abre o mapa no caminho) dirige (segue a estrada de jipe)
## Escreve no terminal o segundo do filme de cada acontecimento, para a montagem. O áudio vai para o
## arquivo, e nada sai nas caixas de som.

const PACE := 60.0 ## quadros por segundo do filme

var main: Node
var opt := {"tema": "amazonia", "fase": "1", "secs": "60", "nivel": "1", "semente": "1"}
var want := Vector2(0, -0.06) ## rumo e inclinação que a câmera procura
var ease := Vector2(0, -0.06)
var speed := 3.0 ## pressa da câmera
var drift := true
var hands := false ## a câmera é desta cena; dirigindo ou em voo, é do jogo
var _glance := Vector3.ZERO ## desvio do olhar (rumo, inclinação) e quanto ainda dura
var _seen := {}
var _burst := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var scene := "missao"
	for a: String in OS.get_cmdline_user_args():
		if "=" in a:
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
		elif a in ["base", "missao"]:
			scene = a
		else:
			opt[a] = "sim"
	seed(300 + int(opt.semente))
	Missions.file = "user://progresso_filme_%s_%s.cfg" % [opt.fase, opt.semente] # não mexe no progresso de quem joga
	DirAccess.remove_absolute(Missions.file)
	Themes.use(opt.tema)
	Missions.hard = int(opt.nivel)
	Missions.save()
	var script: GDScript = load("res://scripts/main.gd")
	script.set("mode", scene)
	script.set("mission", int(opt.fase) - 1)
	script.set("air", opt.has("ar"))
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = scene == "missao"
	add_child(main)
	main.auto = true
	if scene == "missao" and opt.has("de"):
		_drop(int(opt.de))
	for o in Game.squad:
		if o.id == opt.get("quem", "lider") and o != Game.player:
			Game.switch_to(o)
	main.play()
	mark("começa")
	if scene == "base":
		await _base()
	else:
		await _mission()
	for a in ["forward", "back", "left", "right", "fire", "aim", "interact", "run"]:
		Input.action_release(a)
	mark("fim")
	DirAccess.remove_absolute(Missions.file)
	get_tree().quit()


func mark(what: String) -> void:
	print("T %.1f %s" % [Engine.get_process_frames() / PACE, what])


func once(what: String) -> void:
	if not _seen.has(what):
		_seen[what] = true
		mark(what)


func spot(k: int) -> Vector3:
	return Vector3(World.PATHS[0][k].x, 0, World.PATHS[0][k].y)


## Põe a equipe em um ponto do rastro, virada para o seguinte.
func _drop(k: int) -> void:
	var d := spot(k + 1) - spot(k)
	var yaw := atan2(-d.x, -d.z)
	for i in 3:
		var o: Operative = Game.squad[i]
		o.global_position = Relief.on(spot(k) + Basis(Vector3.UP, yaw) * Vector3([-1.6, 0.0, 1.8][i], 0, [1.6, 0.0, 2.2][i]), 0.1)
		o.rotation.y = yaw
	Game.camera.yaw = yaw
	Game.camera.snap()


func secs(n: float) -> void:
	for i in int(n * 60.0):
		await get_tree().physics_frame


## Olha para um lado por um tempo, sem parar de andar.
func glance(yaw: float, pitch: float, time: float) -> void:
	_glance = Vector3(yaw, pitch, time)


func _process(delta: float) -> void:
	if not hands or Game.camera == null or Game.player == null or get_tree().paused:
		return
	var c := Game.camera
	var t := Engine.get_process_frames() / PACE
	var to := want
	if drift:
		to += Vector2(0.10 * sin(t * 0.43) + 0.04 * sin(t * 1.1), 0.03 * sin(t * 0.6))
		if _glance.z > 0.0:
			_glance.z -= delta
			to += Vector2(_glance.x, _glance.y)
	ease.x = lerp_angle(ease.x, to.x, 1.0 - exp(-delta * speed * 1.6))
	ease.y = lerpf(ease.y, to.y, 1.0 - exp(-delta * speed * 1.6))
	c.yaw = lerp_angle(c.yaw, ease.x, 1.0 - exp(-delta * speed * 2.0))
	c.pitch = lerpf(c.pitch, ease.y, 1.0 - exp(-delta * speed * 2.0))


func grab() -> void:
	hands = true
	want = Vector2(Game.camera.yaw, Game.camera.pitch)
	ease = want


## Anda para um lado do mundo, qualquer que seja o da câmera.
func walk(dir: Vector3, run := false) -> void:
	var v := Basis(Vector3.UP, -Game.camera.yaw) * dir
	for a: Array in [["left", -v.x], ["right", v.x], ["forward", -v.z], ["back", v.z]]:
		if a[1] > 0.03:
			Input.action_press(a[0], minf(1.0, a[1]))
		else:
			Input.action_release(a[0])
	if run and dir != Vector3.ZERO:
		Input.action_press("run")
	else:
		Input.action_release("run")


func face(p: Vector3) -> void:
	var d := p - Game.camera.eye()
	want = Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


# --- base -------------------------------------------------------------------------

func _base() -> void:
	grab()
	speed = 1.3
	want.x += 0.7
	await secs(3.0)
	want.x -= 1.5
	await secs(3.5)
	var h := Game.heli
	mark("chama o helicóptero")
	(Game.world as Base).call_up()
	var t := 0.0
	while not Game.flying and t < 26.0:
		t += 1.0 / 60.0
		await get_tree().physics_frame
		var p := Game.player
		if p.aboard() or p.mount:
			walk(Vector3.ZERO)
			hands = false
			continue
		var d := Game.flat_dist(h.door(), p.global_position)
		if d < Heli.REACH - 0.4:
			walk(Vector3.ZERO)
			Input.action_press("interact")
			continue
		var dir := p._nav_dir(h.door())
		if Game.flat_dist(h.global_position, p.global_position) < 9.6:
			dir = ((h.round_to_door(p.global_position) - p.global_position) * Vector3(1, 0, 1)).normalized()
		face(h.global_position + Vector3.UP * 1.6)
		walk(dir, d > 5.0)
	mark("decola")
	hands = false
	await secs(6.6) # antes de a tela virar o mapa da região


# --- missão -----------------------------------------------------------------------

func _mission() -> void:
	var limit := float(opt.secs)
	if opt.has("ar"):
		mark("chegada")
		while Game.flying:
			await get_tree().physics_frame
		mark("em terra")
	if opt.has("dirige"):
		await _drive(limit)
		return
	grab()
	drift = true
	var goals := [spot(2), spot(4), Vector3(World.BRIDGE_X, 0, 18), Vector3(World.BRIDGE_X, 0, 1), spot(-2), World.DATA_POS, Vector3(World.PATHS[2][1].x, 0, World.PATHS[2][1].y), World.EXTRACTION]
	var at := 0
	if opt.has("de"):
		while at < 4 and Game.flat_dist(goals[at], Game.player.global_position) + 2.0 > Game.flat_dist(goals[at], goals[at + 1]) + Game.flat_dist(goals[at + 1], Game.player.global_position) - 2.0:
			at += 1
	var t := 0.0
	var next_look := 3.0
	var looks := [Vector3(0.5, 0.42, 2.6), Vector3(-0.75, 0.05, 2.2), Vector3(0.65, -0.12, 2.0), Vector3(-0.4, 0.5, 2.6), Vector3(0.9, 0.02, 2.0)]
	var n := 0
	var kills := 0
	var foe: Enemy = null
	var lost := 9.0
	while Game.phase != Game.Phase.ENDED and t < limit:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var p := Game.player
		if Game.alarm:
			once("alarme")
		if Game.kills > kills:
			kills = Game.kills
			mark("abate %d" % kills)
		once("objetivo %d" % Game.phase)
		if p.downed or not p.active(): # assume outro
			for o in Game.squad:
				if o.active():
					Game.switch_to(o)
					mark("assume " + o.id)
					break
			continue
		if Game.flying or p.aboard():
			hands = false
			walk(Vector3.ZERO)
			once("embarcou")
			continue
		if opt.has("mapa") and at == 1 and not _seen.has("mapa"):
			once("mapa")
			walk(Vector3.ZERO)
			main.open_field_map()
			for i in 210:
				await get_tree().process_frame
			main.play()
			mark("fecha o mapa")
		# quem está à vista
		var best := 40.0 if Game.alarm else 27.0 # antes do alarme, deixa chegar perto
		var new: Enemy = null
		for e: Enemy in Game.enemies:
			var d := e.global_position.distance_to(p.global_position)
			if e == foe:
				d -= 6.0 # não fica pulando de um para outro
			if not e.dead and d < best and Game.can_see(p.head(), e.chest()):
				new = e
				best = d
		if new:
			foe = new
			lost = 0.0
		else:
			lost += 1.0 / 60.0
		if foe and (foe.dead or lost > 0.7):
			foe = null
		if foe:
			drift = false
			speed = 5.5
			face(foe.chest())
			Input.action_press("aim")
			Input.action_release("interact")
			_burst -= 1.0 / 60.0
			if best > 15.0 and p.ability_wait <= 0.0 and Game.alarm and lost == 0.0 and Game.camera.aim_point().distance_to(foe.chest()) < 3.0:
				mark("habilidade de " + p.id)
				p.use_ability()
			var hit := Game.camera.aim_point()
			var on := hit.distance_to(foe.chest()) < 1.5
			var side := Basis(Vector3.UP, Game.camera.yaw) * Vector3(1.0 if int(t / 1.7) % 2 == 0 else -1.0, 0, 0)
			walk(side * (1.0 if not on and lost == 0.0 else 0.35))
			if on and _burst < -0.22:
				_burst = randf_range(0.3, 0.6)
			if on and _burst > 0.0 and (p.weapon.auto or not Input.is_action_pressed("fire")):
				Input.action_press("fire")
				once("primeiro tiro")
			else:
				Input.action_release("fire")
			if p.ammo + p.reserve == 0:
				p.swap_weapon()
			continue
		drift = true
		speed = 1.9
		Input.action_release("fire")
		Input.action_release("aim")
		if p.ammo < p.weapon.mag * 0.5 and p.reload_left <= 0.0:
			p.start_reload()
		var fallen: Operative = null
		for o in Game.squad:
			if o.downed and not o.dead:
				fallen = o
		if fallen and Game.flat_dist(fallen.global_position, p.global_position) < 1.7:
			walk(Vector3.ZERO)
			face(fallen.global_position)
			Input.action_press("interact")
			continue
		if fallen == null and p.hp < p.max_hp * 0.5 and at < 6:
			walk(Vector3.ZERO)
			continue
		if at == 5 and Game.phase != Game.Phase.EXTRACT:
			goals[5] = Game.objective_pos()
			if Game.machine and Game.machine.state == Machine.State.ARMED: # longe da carga
				goals[5] = Vector3(World.TREADS[-14].x, 0, World.TREADS[-14].y)
		if Game.world.hostage and Game.phase == Game.Phase.EXTRACT and at >= 6 and Game.flat_dist(Game.world.hostage.global_position, p.global_position) > 12.0:
			walk(Vector3.ZERO)
			continue
		if Game.boarding:
			goals[-1] = Game.heli.door()
			at = goals.size() - 1
			if Game.flat_dist(goals[-1], p.global_position) < Heli.REACH - 0.4:
				walk(Vector3.ZERO)
				Input.action_press("interact")
				continue
		if Game.phase == Game.Phase.DATA and at == 5 and p.interact.get("label", "") in Missions.goals(World.mission).map(func(g: String) -> String: return Missions.say(g, "label")) + [Missions.say("escavadeira", "arm")]:
			walk(Vector3.ZERO)
			once("cumpre o objetivo")
			Input.action_press("interact")
			continue
		Input.action_release("interact")
		if Game.phase == Game.Phase.EXTRACT and at == 5:
			at = 6
		var goal: Vector3 = fallen.global_position if fallen else goals[at]
		if fallen == null and Game.flat_dist(goal, p.global_position) < 1.6:
			if at < goals.size() - 1 and at != 5:
				at += 1
				mark("chega ao ponto %d" % at)
			else:
				walk(Vector3.ZERO)
			continue
		var dir := p._nav_dir(goal)
		if Game.boarding and Game.flat_dist(Game.heli.global_position, p.global_position) < 9.6:
			dir = ((Game.heli.round_to_door(p.global_position) - p.global_position) * Vector3(1, 0, 1)).normalized()
		if dir != Vector3.ZERO:
			want = Vector2(atan2(-dir.x, -dir.z), -0.05)
		if t > next_look and Game.phase != Game.Phase.EXTRACT:
			var l: Vector3 = looks[n % looks.size()]
			glance(l.x, l.y, l.z)
			n += 1
			next_look = t + 6.5
		walk(dir, fallen != null or Game.phase == Game.Phase.EXTRACT)


## Sobe no jipe com a equipe e segue a estrada.
func _drive(limit: float) -> void:
	var p := Game.player
	var jeep: Vehicle = Game.vehicles.filter(func(v: Vehicle) -> bool: return v.car)[0]
	p.global_position = jeep.global_transform * Vector3(-2.6, 0.1, 1.8)
	Game.camera.yaw = jeep._yaw
	Game.camera.snap()
	await secs(0.5)
	p.global_position = jeep.global_transform * Vector3(-1.7, 0.1, 0.3)
	await secs(0.4)
	Input.action_press("interact")
	await secs(0.4)
	Input.action_release("interact")
	for i in 720:
		await get_tree().physics_frame
		if Game.squad.all(func(o: Operative) -> bool: return o.mount == jeep and o._hop <= 0.0):
			break
	mark("todos no jipe")
	var road: Array = World.ROADS[0]
	var i := 1
	var t := 0.0
	while i < road.size() and t < limit and jeep.driver() == p:
		t += 1.0 / 60.0
		await get_tree().physics_frame
		var d := Vector3(road[i].x, 0, road[i].y) - jeep.global_position
		if Vector2(d.x, d.z).length() < 3.0:
			i += 1
			continue
		var off := wrapf(atan2(-d.x, -d.z) - jeep._yaw, -PI, PI)
		Input.action_release("left")
		Input.action_release("right")
		if absf(off) > 0.05:
			Input.action_press("left" if off > 0.0 else "right", clampf(absf(off) * 2.0, 0.15, 1.0))
		if jeep.speed < lerpf(jeep.spec.top, 2.5, smoothstep(0.15, 0.9, absf(off))):
			Input.action_press("forward")
		else:
			Input.action_release("forward")
	mark("estrada: ponto %d de %d" % [i, road.size()])
