extends Node3D
## Monta a missão e controla título, pausa e reinício.

enum Screen { TITLE, PLAY, PAUSE, END, ARSENAL }

static var skip_title := false

var screen := Screen.TITLE
var auto := false ## ligado pelos testes: não captura o mouse
var hud: Hud
var pick := 1 ## personagem mostrado no arsenal
var pick_slot := 0 ## 0 arma principal, 1 secundária
var _from := Screen.TITLE ## tela que abriu o arsenal


var _to_split: Array = Rig.WEAPONS.keys()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.reset()
	Arsenal.chosen = {}
	if not auto: # os testes usam sempre as armas de origem
		Arsenal.restore()
	var sim := Node3D.new()
	sim.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(sim)
	var world := World.new()
	Game.world = world
	sim.add_child(world)
	world.build()
	var i := 0
	for kind: String in ["batedora", "lider", "pesado"]:
		var o := Operative.new()
		o.init(kind)
		o.position = World.START + Vector3((i - 1) * 1.8, 0.05, 0.0 if i == 1 else 1.5)
		sim.add_child(o)
		Game.squad.append(o)
		i += 1
	Game.player = Game.squad[1]
	world.spawn_garrison()
	var cam := CameraRig.new()
	sim.add_child(cam)
	Game.camera = cam
	cam.snap()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	Game.ended.connect(_on_ended)
	if skip_title:
		play()
	else:
		get_tree().paused = true


func _process(_delta: float) -> void:
	if not _to_split.is_empty(): # separa carregador e ferrolho aos poucos, para a primeira recarga não engasgar
		Reload.split(_to_split.pop_back())


func _exit_tree() -> void:
	Game.player = null


func play() -> void:
	screen = Screen.PLAY
	get_tree().paused = false
	if not auto:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_ended(_won: bool, _reason: String) -> void:
	await get_tree().create_timer(1.5).timeout
	screen = Screen.END
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _pause() -> void:
	screen = Screen.PAUSE
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and screen == Screen.PLAY and not auto:
		_pause()


func _unhandled_input(event: InputEvent) -> void:
	var go := event.is_action_pressed("confirm") or event.is_action_pressed("fire")
	match screen:
		Screen.TITLE:
			if event.is_action_pressed("arsenal"):
				_open_arsenal()
			elif go:
				play()
		Screen.ARSENAL:
			_arsenal_input(event)
		Screen.PAUSE:
			if event.is_action_pressed("arsenal"):
				_open_arsenal()
			elif go or event.is_action_pressed("pause"):
				play()
			elif event.is_action_pressed("reload"):
				_restart()
			elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F10:
				get_tree().quit()
		Screen.END:
			if event.is_action_pressed("confirm"):
				_restart()
		Screen.PLAY:
			if event.is_action_pressed("pause"):
				_pause()
			if event.is_action_pressed("swap") and Game.player.active():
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
			hud.arsenal_click(event.position)
	if step != 0:
		choose(pick, step)
	if event.is_action_pressed("confirm") or event.is_action_pressed("pause") or event.is_action_pressed("arsenal"):
		screen = _from


## Passa para a próxima arma (ou anterior) de um personagem e já a coloca nas mãos dele.
func choose(who: int, step: int) -> void:
	var o := Game.squad[who]
	Arsenal.cycle(o.id, step, pick_slot)
	o.equip()
	Sfx.play("troca", 6.0)
	if not auto:
		Arsenal.save()


func _restart() -> void:
	skip_title = true
	get_tree().paused = false
	get_tree().reload_current_scene()
