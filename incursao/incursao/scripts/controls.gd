extends Node
## Teclas, mouse e controle de videogame. Mude aqui para trocar qualquer comando.

const KEYS := {
	"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN],
	"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"run": [KEY_SHIFT], "crouch": [KEY_C, KEY_CTRL], "jump": [KEY_SPACE],
	"swap": [KEY_X], "reload": [KEY_R], "ability": [KEY_Q], "interact": [KEY_E],
	"order": [KEY_F], "hold": [KEY_G],
	"char_1": [KEY_1], "char_2": [KEY_2], "char_3": [KEY_3], "char_next": [KEY_TAB],
	"arsenal": [KEY_B], "range": [KEY_T],
	"map": [KEY_M], "minimap": [KEY_N],
	"guide": [KEY_F1], "pause": [KEY_ESCAPE], "confirm": [KEY_ENTER, KEY_SPACE],
}
const BUTTONS := {"fire": [MOUSE_BUTTON_LEFT], "aim": [MOUSE_BUTTON_RIGHT], "swap": [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]}


# --- controle de videogame --------------------------------------------------------------------
# Os nomes são os do Xbox; nos outros vale o lugar do botão. O mesmo botão faz uma coisa em jogo e outra nas telas, por
# isso ele não entra no mapa de ações: _input o recebe, vê onde se está e solta a ação certa, como se fosse uma tecla.
const PLAY := {JOY_BUTTON_B: "crouch", JOY_BUTTON_Y: "swap", JOY_BUTTON_LEFT_SHOULDER: "ability", JOY_BUTTON_RIGHT_SHOULDER: "char_next",
	JOY_BUTTON_DPAD_UP: "order", JOY_BUTTON_DPAD_DOWN: "hold", JOY_BUTTON_DPAD_LEFT: "minimap", JOY_BUTTON_START: "pause", JOY_BUTTON_BACK: "map"}
const RANGE := {JOY_BUTTON_DPAD_LEFT: "arsenal", JOY_BUTTON_DPAD_RIGHT: "range", JOY_BUTTON_BACK: "confirm"} ## o que muda no campo de tiro
const MENU := {JOY_BUTTON_A: "confirm", JOY_BUTTON_B: "pause", JOY_BUTTON_START: "pause", JOY_BUTTON_X: "crouch", JOY_BUTTON_Y: "arsenal", JOY_BUTTON_BACK: "guide",
	JOY_BUTTON_LEFT_SHOULDER: "ability", JOY_BUTTON_RIGHT_SHOULDER: "char_next",
	JOY_BUTTON_DPAD_UP: "forward", JOY_BUTTON_DPAD_DOWN: "back", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right"}
const STICK := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0]}
const TRIGGERS := {"aim": JOY_AXIS_TRIGGER_LEFT, "fire": JOY_AXIS_TRIGGER_RIGHT}
const STEPS := ["forward", "back", "left", "right"] ## segurar repete, nas telas
const DEAD := 0.18
const TURN := Vector2(3.1, 1.9) ## giro da câmera com o analógico no fim, em radianos por segundo

var touch: bool: ## celular e tablet: os comandos ficam na tela (toque.gd); os testes ligam à mão
	get: return Options.touch
	set(on): Options.touch = on
var pad := false ## a última coisa usada foi o controle: as dicas na tela mostram os botões dele
var main: Node ## quem diz em que tela se está (main.gd)
var fake := {} ## analógicos simulados pelos testes: eixo -> valor
var _held := {} ## botão -> a ação que ele soltou, para largar a mesma
var _flick := "" ## direção do analógico nas telas
var _repeat := 0.0
var _sprint := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Em jogo, com alguém para comandar? Senão, é tela: menu, mapa, arsenal ou resultado.
func playing() -> bool:
	return is_instance_valid(main) and main.screen == 1 and not Contato.screen


## Os comandos estão na tela agora? Com um controle de videogame na mão, somem até o próximo toque.
func touching() -> bool:
	return touch and not pad


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventMouseMotion and event.relative.length() > 3.0:
		pad = false
	elif event is InputEventJoypadButton:
		pad = true
		get_viewport().set_input_as_handled()
		_button(event.button_index, event.pressed)
	elif event is InputEventJoypadMotion:
		pad = pad or absf(event.axis_value) > 0.5
		get_viewport().set_input_as_handled() # o que está no mapa de ações já contou; as telas ouvem só _flick


func _button(b: JoyButton, down: bool) -> void:
	if not down:
		if _held.has(b):
			_send(_held[b], false)
			_held.erase(b)
		return
	var action := ""
	if not playing():
		action = MENU.get(b, "")
		if main and main.screen == 3 and b == JOY_BUTTON_X: # resultado: X repete a missão, como o R
			action = "reload"
		elif main and main.screen == 5 and b == JOY_BUTTON_Y:
			action = ""
		_repeat = 0.38
	elif Game.flying:
		action = {JOY_BUTTON_A: "confirm", JOY_BUTTON_START: "pause"}.get(b, "")
	elif b == JOY_BUTTON_A:
		action = "jump"
	elif b == JOY_BUTTON_X: # perto de algo, interage (segurando); longe, recarrega
		var p := Game.player
		action = "interact" if p and (p.mount or not p.interact.is_empty()) else "reload"
	elif b == JOY_BUTTON_LEFT_STICK:
		_sprint = true
		Input.action_press("run")
	else:
		action = PLAY.get(b, "")
		if main.mode == "campo":
			action = RANGE.get(b, action)
		elif main.mode == "base" and b == JOY_BUTTON_BACK:
			action = "guide"
	if action:
		_held[b] = action
		_send(action, true)


func _send(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)


func _process(delta: float) -> void:
	var stick := Vector2(_axis(JOY_AXIS_LEFT_X), _axis(JOY_AXIS_LEFT_Y))
	if _sprint and (stick.length() < 0.4 or not playing()): # um toque no analógico corre até ele voltar ao meio
		_sprint = false
		Input.action_release("run")
	if playing():
		_flick = ""
		return
	var to := ""
	if stick.length() > (0.35 if _flick else 0.6):
		to = ("right" if stick.x > 0.0 else "left") if absf(stick.x) > absf(stick.y) else ("back" if stick.y > 0.0 else "forward")
	if to != _flick:
		_flick = to
		_repeat = 0.38
		if to:
			_tap(to)
		return
	_repeat -= delta
	if _repeat <= 0.0:
		_repeat = 0.12
		if to:
			_tap(to)
		for b: JoyButton in _held:
			if _held[b] in STEPS:
				_tap(_held[b])


func _tap(action: String) -> void:
	_send(action, true)
	_send(action, false)


func _axis(a: JoyAxis) -> float:
	var most: float = fake.get(a, 0.0)
	for d in Input.get_connected_joypads():
		var v := Input.get_joy_axis(d, a)
		most = v if absf(v) > absf(most) else most
	return most


## Quanto a câmera gira neste quadro, em radianos: devagar no começo do curso, para a mira fina.
func look(delta: float) -> Vector2:
	var s := Vector2(_axis(JOY_AXIS_RIGHT_X), _axis(JOY_AXIS_RIGHT_Y))
	var far := s.length()
	if far < DEAD:
		return Vector2.ZERO
	var k := pow(clampf((far - DEAD) / (0.97 - DEAD), 0.0, 1.0), 1.8)
	return s / far * k * TURN * delta * (float(Options.now.mira) / 5.0) * Vector2(1.0, -1.0 if Options.now.inverte == 1 else 1.0)


## Treme o controle; `weak` é o motor agudo e `strong`, o grave.
func rumble(weak: float, strong: float, secs: float) -> void:
	if touching() and Options.now.vibra == 1 and strong >= 0.6: # o celular só treme com o que é forte
		Input.vibrate_handheld(roundi(secs * 300.0))
	if pad and Options.now.vibra == 1:
		for d in Input.get_connected_joypads():
			Input.start_joy_vibration(d, weak, strong, secs)


## A dica do teclado ou a do controle, conforme o que está em uso.
func hint(keys: String, buttons: String) -> String:
	return buttons if pad else keys


## Textos das missões citam as teclas E e Q; com o controle, os botões delas.
func word(text: String) -> String:
	if touching():
		return text.replace("com Q", "com o botão do olho").replace("com E.", "tocando no aviso.").replace("(tecla 2 para assumir)", "(toque no retrato dele)") \
			.replace("W acelera, S freia e dá ré, A e D viram.", "O direcional acelera, dá ré e vira.").replace("1, 2 e 3 trocam", "Os retratos trocam")
	return text.replace("com Q", "com LB").replace("com E.", "com X.").replace("(tecla 2 para assumir)", "(RB para assumir)") if pad else text


func _init() -> void:
	for action: String in KEYS:
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			if key == KEY_CTRL and OS.get_name() == "macOS": # lá, Control com clique vira botão direito
				continue
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	for action: String in BUTTONS:
		if OS.has_feature("mobile"): # lá, o dedo faz as vezes do mouse nas telas: não pode disparar a arma
			if not InputMap.has_action(action):
				InputMap.add_action(action)
			continue
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for button: MouseButton in BUTTONS[action]:
			var ev := InputEventMouseButton.new()
			ev.button_index = button
			InputMap.action_add_event(action, ev)
	for action: String in STICK: # andar e dirigir, com a força que se der
		var ev := InputEventJoypadMotion.new()
		ev.axis = STICK[action][0]
		ev.axis_value = STICK[action][1]
		InputMap.action_add_event(action, ev)
		InputMap.action_set_deadzone(action, 0.22)
	for action: String in TRIGGERS:
		var ev := InputEventJoypadMotion.new()
		ev.axis = TRIGGERS[action]
		ev.axis_value = 1.0
		InputMap.action_add_event(action, ev)
		InputMap.action_set_deadzone(action, 0.35)
