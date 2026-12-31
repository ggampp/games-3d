extends Node3D
## Monta a missão e controla título, pausa e reinício.

enum Screen { TITLE, PLAY, PAUSE, END, ARSENAL, MAP, LOADING, FIELD }

static var skip_title := false
static var mode := "base" ## "base", "missao" ou "campo", o campo de tiro
static var air := false ## a missão começa com a chegada de helicóptero; os testes ligam se quiserem
static var mission := 0 ## qual de Missions.LIST

var screen := Screen.TITLE
var auto := false ## ligado pelos testes: não captura o mouse e abre direto na missão
var hud: Hud
var menu := PauseMenu.new(self) ## as telas da pausa
var pick := 1 ## personagem mostrado no arsenal
var pick_slot := 0 ## 0 arma principal, 1 secundária
var _from := Screen.TITLE ## tela que abriu o arsenal
var stage: Stage ## personagem em 3D do arsenal; criado na primeira vez
const END_SECS := 5.0 ## tempo da tela de resultado antes de voltar à base
var end_left := END_SECS
const TRIP_SECS := 7.0 ## o voo no mapa, da base à missão
var refused := 0.0 ## tentou partir para uma fase bloqueada: o motivo pisca
var trip := -1.0 ## andamento dele, de 0 a 1; negativo quando não há
var _spin := false ## arrastando o mouse para girar o personagem


var _to_split: Array = Rig.WEAPONS.keys()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.main = self
	if auto and mode == "base":
		mode = "missao"
	Game.reset()
	Missions.restore()
	if mode == "missao":
		Themes.post = Themes.base_of(Missions.LIST[mission])
	elif Themes.base_of(Missions.LIST[mission]) != Themes.post: # outra base: outras fases
		mission = Missions.suggest(Themes.post.id)
	World.plan(Missions.LIST[mission] if mode == "missao" else {})
	Arsenal.chosen = {}
	if not auto: # os testes usam sempre as armas de origem
		Arsenal.restore()
		Options.restore()
	var sim := Node3D.new()
	sim.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sim)
	var world: World
	match mode:
		"campo": world = ShootingRange.new()
		"base":
			world = Base.new()
			world.main = self
		_: world = World.new()
	Passada.warm()
	Game.world = world
	sim.add_child(world)
	world.build()
	var i := 0
	for kind: String in ["batedora", "lider", "pesado"]:
		var o := Operative.new()
		o.init(kind)
		o.position = world.start + Vector3((i - 1) * 1.8, 0.05, 0.0 if i == 1 else 1.5)
		sim.add_child(o)
		Game.squad.append(o)
		i += 1
	Game.player = Game.squad[1]
	if mode == "campo":
		Game.phase = Game.Phase.RANGE
	elif mode == "base":
		Game.phase = Game.Phase.BASE
		for k in 3:
			var at: Array = (world as Base).places()[k]
			Game.squad[k].position = at[0]
			Game.squad[k].rotation.y = at[1]
			if not Base.returning:
				Game.squad[k].rig.hang()
			if k != 1 and not Base.returning: # quem espera, espera sentado junto ao fogo
				(world as Base).settle(Game.squad[k], 0, k / 2, true)
	world.spawn_garrison()
	if world.rio:
		world.rio.settle_team()
	var cam := CameraRig.new()
	sim.add_child(cam)
	Game.camera = cam
	if mode == "base":
		cam.yaw = Game.player.rotation.y
	cam.snap()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	Game.ended.connect(_on_ended)
	if mode == "base" and Base.returning:
		(world as Base).come_home()
	Base.returning = false
	var leave_now := mode == "base" and Base.leaving # a fase escolhida parte daqui, e a equipe acabou de chegar para ela
	Base.leaving = false
	if mode == "missao" and air:
		world.insertion()
	if skip_title:
		play()
	else:
		menu.open("titulo")
		get_tree().paused = true
	if leave_now:
		launch()
	if not auto:
		Contato.place(mode, World.mission)
		if screen == Screen.TITLE:
			Contato.welcome()


func _process(delta: float) -> void:
	refused = maxf(0.0, refused - delta)
	if screen == Screen.END and not auto:
		end_left -= delta
		if end_left <= 0.0:
			home()
	if not _to_split.is_empty(): # separa carregador e ferrolho aos poucos, para a primeira recarga não engasgar
		Reload.split(_to_split.pop_back())
	_show_stage()


## O palco só é desenhado com o arsenal aberto; enquanto isso, a mata lá atrás descansa.
func _show_stage() -> void:
	var on := screen == Screen.ARSENAL
	if on and stage == null:
		stage = Stage.new()
		add_child(stage)
	if stage == null or (not on and stage.render_target_update_mode == SubViewport.UPDATE_DISABLED):
		return
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		stage.yaw += Controls.look(get_process_delta_time()).x
	get_viewport().disable_3d = on
	if on:
		stage.size = get_window().size
		var o := Game.squad[pick]
		stage.show_off(o.id, [o.guns[0].model, o.guns[1].model], pick_slot)


func _exit_tree() -> void:
	Game.player = null
	get_viewport().disable_3d = false


func play() -> void:
	screen = Screen.PLAY
	get_tree().paused = false
	if not auto and not Controls.touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_ended(won: bool, _reason: String) -> void:
	if won and not auto:
		Missions.done(mission, Game.elapsed)
	if not auto:
		Contato.mission_over("vitória" if won else "derrota")
	if not won: # a queda ainda se vê por um instante; na vitória, o voo já foi a despedida
		await get_tree().create_timer(1.5).timeout
	screen = Screen.END
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _pause() -> void:
	screen = Screen.PAUSE
	menu.open()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not Contato.screen: # o "voltar" do Android
		if screen == Screen.TITLE and menu.page == menu.root and not menu.ask:
			menu._quit()
		else:
			Controls._tap("pause")
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and screen == Screen.PLAY and not auto:
		_pause()


func _unhandled_input(event: InputEvent) -> void:
	if Contato.screen: # a tela do código e das mensagens está por cima
		return
	match screen:
		Screen.TITLE, Screen.PAUSE:
			menu.input(event, hud)
		Screen.ARSENAL:
			_arsenal_input(event)
		Screen.END:
			if event.is_action_pressed("confirm"):
				home()
			elif event.is_action_pressed("reload"):
				_restart()
		Screen.MAP:
			_map_input(event)
		Screen.FIELD:
			if event.is_action_pressed("map") or event.is_action_pressed("pause"):
				play()
			elif event.is_action_pressed("minimap"):
				FieldMap.show_mini = not FieldMap.show_mini
		Screen.PLAY:
			if event.is_action_pressed("pause"):
				_pause()
			elif event.is_action_pressed("guide"):
				_pause()
				menu.enter("comandos")
			if Game.flying:
				Game.skip = Game.skip or event.is_action_pressed("confirm")
				return
			if mode == "missao" and event.is_action_pressed("map"):
				open_field_map()
				return
			if mode == "missao" and event.is_action_pressed("minimap"):
				FieldMap.show_mini = not FieldMap.show_mini
			if mode == "campo":
				_range_input(event)
			if event.is_action_pressed("swap") and Game.player.active() and mode != "base":
				Game.player.swap_weapon()
			for i in 3:
				if event.is_action_pressed("char_%d" % (i + 1)):
					Game.switch_to(Game.squad[i])
			if event.is_action_pressed("char_next"):
				var at := Game.squad.find(Game.player)
				for k in [1, 2]:
					var o := Game.squad[(at + k) % 3]
					if o.active():
						Game.switch_to(o)
						break


## Teclas que só existem no campo de tiro.
func _range_input(event: InputEvent) -> void:
	var field := Game.world as ShootingRange
	if event.is_action_pressed("arsenal"):
		open_arsenal()
	elif event.is_action_pressed("order"):
		field.set_pad(1)
	elif event.is_action_pressed("hold"):
		field.set_pad(0, 1)
	elif event.is_action_pressed("confirm") and not event.is_action_pressed("jump"): # espaço pula
		field.reset_all()
	elif event.is_action_pressed("range"):
		pick_slot = Game.player.slot
		choose(Game.squad.find(Game.player), -1 if Input.is_action_pressed("run") else 1)


## A viagem: o helicóptero cruza o mapa da Amazônia até a missão, e só então o lugar é montado.
func fly_map() -> void:
	trip = 0.0
	if Game.heli:
		Game.heli.hum = true
	get_viewport().disable_3d = true
	while trip < 1.0 and not Game.skip:
		await get_tree().process_frame
		if not get_tree().paused:
			trip = minf(1.0, trip + get_process_delta_time() / TRIP_SECS)
	trip = 1.0
	Game.skip = false
	go("missao")


## Título e pausa da base: A e D trocam de base; com mais de um tema instalado, trocam de tema.
func _next_place(step: int) -> void:
	if Themes.all().size() > 1:
		set_theme(step)
	elif Themes.now.bases.size() > 1 and screen != Screen.LOADING:
		var title := screen == Screen.TITLE
		pick_base(step)
		go("base", title)


## Próxima base do mapa, com a primeira fase dela que está aberta e ainda não foi cumprida.
func pick_base(step: int) -> void:
	var ids: Array = Themes.now.bases.map(func(b: Dictionary) -> String: return b.id)
	Themes.move_to(ids[posmod(ids.find(Themes.post.id) + step, ids.size())])
	mission = Missions.suggest(Themes.post.id)
	Missions.save()
	Sfx.play("click", -4.0)


## Escolhe uma fase, e com ela a base de onde se parte.
func pick_mission(i: int) -> void:
	mission = i
	if Themes.base_of(Missions.LIST[i]) != Themes.post:
		Themes.post = Themes.base_of(Missions.LIST[i])
		Missions.save()
	Sfx.play("click", -4.0)


## Passa ao próximo tema instalado (ou ao anterior) e monta a base dele. A escolha fica guardada.
func set_theme(step: int) -> void:
	var all := Themes.all()
	if all.size() < 2 or screen == Screen.LOADING:
		return
	var title := screen == Screen.TITLE
	Sfx.play("click", -4.0)
	Themes.use(all[posmod(all.find(Themes.id) + step, all.size())])
	Missions.save()
	mission = 0
	go("base", title)


## Troca de fase. A tela de viagem fica parada enquanto o mapa novo é montado.
func go(where: String, title := false) -> void:
	mode = where
	skip_title = not title
	if where != "missao":
		air = false
	screen = Screen.LOADING
	for i in 3: # dá tempo de a tela aparecer
		await get_tree().process_frame
	get_tree().paused = false
	get_tree().reload_current_scene()


func open_arsenal() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_arsenal()


## Mapa da Amazônia: escolher a missão e partir.
func open_map() -> void:
	hud.region = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	screen = Screen.MAP


## Durante a missão: a carta do lugar, com o jogo parado.
func open_field_map() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("click", -4.0)
	screen = Screen.FIELD


func _map_input(event: InputEvent) -> void:
	var step := int(event.is_action_pressed("right")) - int(event.is_action_pressed("left"))
	var state := int(event.is_action_pressed("interact") or event.is_action_pressed("char_next")) - int(event.is_action_pressed("ability"))
	if state != 0:
		pick_base(state)
	var tougher := int(event.is_action_pressed("forward")) - int(event.is_action_pressed("back"))
	if tougher != 0:
		set_level(Missions.hard + tougher)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if hud.map_click(event.position):
				launch()
			return
		step = int(event.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(event.button_index == MOUSE_BUTTON_WHEEL_UP)
	if event.is_action_pressed("crouch") and RegionMap.has(Missions.LIST[mission]):
		hud.region = not hud.region
		Sfx.play("click", -4.0)
	elif hud.region and event.is_action_pressed("pause"):
		hud.region = false
	elif step != 0:
		var here := Missions.of_base(Themes.post.id)
		pick_mission(here[posmod(here.find(mission) + step, here.size())])
	elif event.is_action_pressed("confirm"):
		launch()
	elif event.is_action_pressed("pause"):
		if (Game.world as Base).here != Themes.post: # outro estado: a equipe se muda para a base dele
			go("base")
		else:
			play()


## Dificuldade: vale para a próxima missão e fica guardada.
func set_level(to: int) -> void:
	to = clampi(to, 0, Missions.LEVELS.size() - 1)
	if to == Missions.hard:
		return
	Missions.hard = to
	Missions.save()
	Sfx.play("click", -4.0)


func launch() -> void:
	if not Missions.is_open(mission): # vê-se a fase, mas ainda não se entra
		refused = 1.0
		Sfx.play("click", -2.0)
		return
	if (Game.world as Base).here != Themes.post: # a fase é de outro estado: parte-se da base de lá
		Base.leaving = true
		go("base")
		return
	Sfx.play("radio", -4.0)
	air = true
	play()
	(Game.world as Base).call_up()


## Da tela de resultado direto para a base, ao lado do helicóptero.
func home() -> void:
	if screen == Screen.LOADING:
		return
	Base.returning = Game.victory
	go("base")


func _open_arsenal() -> void:
	_from = screen
	pick = Game.squad.find(Game.player)
	pick_slot = 0
	screen = Screen.ARSENAL


func _arsenal_input(event: InputEvent) -> void:
	for i in 3:
		if event.is_action_pressed("char_%d" % (i + 1)):
			pick = i
	if event.is_action_pressed("char_next"):
		pick = (pick + 1) % 3
	if event.is_action_pressed("forward") or event.is_action_pressed("back") or event is InputEventKey and event.is_action_pressed("swap"):
		pick_slot = 1 - pick_slot
	var step := int(event.is_action_pressed("right")) - int(event.is_action_pressed("left"))
	if event is InputEventMouseButton and event.pressed:
		step = int(event.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(event.button_index == MOUSE_BUTTON_WHEEL_UP)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_spin = not hud.arsenal_click(event.position)
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_spin = false
	if stage:
		if event is InputEventMouseMotion and _spin:
			stage.yaw += event.relative.x * 0.010
		if event.is_action("aim"):
			stage.aiming = event.is_pressed()
	if step != 0:
		choose(pick, step)
	if event.is_action_pressed("confirm") or event.is_action_pressed("pause") or event.is_action_pressed("arsenal"):
		screen = _from
		if _from == Screen.PLAY:
			play()


## Passa para a próxima arma (ou anterior) de um personagem e já a coloca nas mãos dele.
func choose(who: int, step: int) -> void:
	var o := Game.squad[who]
	Arsenal.cycle(o.id, step, pick_slot)
	o.equip()
	Sfx.play("troca", 6.0)
	if not auto and mode != "campo": # no campo é só teste: não muda o que se leva para a missão
		Arsenal.save()


func _restart() -> void:
	skip_title = true
	get_tree().paused = false
	get_tree().reload_current_scene()
