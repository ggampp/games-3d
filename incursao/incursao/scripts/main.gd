extends Node3D
## Monta a missão e controla título, pausa e reinício.

enum Screen { TITLE, PLAY, PAUSE, END }

static var skip_title := false

var screen := Screen.TITLE
var auto := false ## ligado pelos testes: não captura o mouse
var hud: Hud


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.reset()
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
			if go:
				play()
		Screen.PAUSE:
			if go or event.is_action_pressed("pause"):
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


func _restart() -> void:
	skip_title = true
	get_tree().paused = false
	get_tree().reload_current_scene()
