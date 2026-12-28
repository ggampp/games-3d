extends Node
## Mapa de teclas do jogo. Mude aqui para trocar qualquer comando.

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
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for button: MouseButton in BUTTONS[action]:
			var ev := InputEventMouseButton.new()
			ev.button_index = button
			InputMap.action_add_event(action, ev)
