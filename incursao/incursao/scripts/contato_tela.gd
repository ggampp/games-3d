extends Control
## As duas telas do contato: pôr o código de instalação e conversar com quem fez o jogo. Quem guarda e envia é contato.gd.

var first := false ## aberta sozinha, na primeira vez: depois do código, volta ao jogo
var _font: Font
var _bold: Font
var _body: VBoxContainer
var _status: Label
var _list: VBoxContainer
var _scroll: ScrollContainer
var _text: TextEdit
var _code: LineEdit
var _talk := false ## qual das duas está montada


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_font = MenuSkin.TEXT
	_bold = MenuSkin.FACE
	var look := Theme.new()
	look.default_font = _font
	look.default_font_size = 24
	for kind: String in ["Label", "LineEdit", "TextEdit", "Button"]:
		look.set_color("font_color", kind, Hud.BONE)
	for kind: String in ["LineEdit", "TextEdit"]:
		look.set_stylebox("normal", kind, _box(Color(Hud.BONE, 0.08), Color(Hud.BONE, 0.35)))
		look.set_stylebox("focus", kind, _box(Color(0, 0, 0, 0), Hud.AMBER))
		look.set_color("font_placeholder_color", kind, Color(Hud.BONE, 0.45))
		look.set_color("caret_color", kind, Hud.AMBER)
	theme = look
	var back := ColorRect.new()
	back.color = Hud.SHADE
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	back.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(back)
	var leaves := TextureRect.new()
	leaves.texture = MenuSkin.LEAVES
	leaves.modulate = Color(0.42, 0.42, 0.42)
	leaves.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	leaves.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	leaves.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(leaves)
	_body = VBoxContainer.new()
	_body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_body.offset_left = PauseMenu.LEFT
	_body.offset_right = -PauseMenu.LEFT
	_body.offset_top = 84
	_body.offset_bottom = -46
	_body.add_theme_constant_override("separation", 14)
	add_child(_body)
	Contato.changed.connect(_refresh)
	_build()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_leave()
	elif _talk and event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and event.ctrl_pressed:
		get_viewport().set_input_as_handled()
		_send()


func _leave() -> void:
	Sfx.play("click", -4.0)
	Contato.hide_screen()


func _box(fill: Color, line: Color) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = line
	b.set_border_width_all(2)
	b.set_content_margin_all(12)
	return b


## A chapa do menu, como fundo de botão.
func _plate(lit: bool, light: float) -> StyleBoxTexture:
	var b := StyleBoxTexture.new()
	b.texture = MenuSkin.SMALL_LIT if lit else MenuSkin.SMALL
	b.texture_margin_left = 52.0
	b.texture_margin_right = 52.0
	b.modulate_color = Color(light, light, light)
	b.set_content_margin_all(12)
	return b


func _label(text: String, px := 22, c := Hud.BONE, heavy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	if heavy:
		l.add_theme_font_override("font", _bold)
	return l


func _button(text: String, act: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", _bold)
	b.add_theme_font_size_override("font_size", 25)
	b.custom_minimum_size = Vector2(230, 52)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _plate(main, 1.25 if state == "hover" else (0.5 if state == "disabled" else 1.0)))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Hud.BONE))
	if main:
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(state, Color(0.08, 0.07, 0.03))
	b.pressed.connect(act)
	return b


func _row(parts: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	for p: Control in parts:
		h.add_child(p)
	return h


func _build() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_talk = Contato.known()
	_body.add_child(_label("Falar com o autor" if _talk else "Seu código", 72, Hud.BONE, true))
	var bar := ColorRect.new()
	bar.color = Hud.AMBER
	bar.custom_minimum_size = Vector2(64, 4)
	bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_body.add_child(bar)
	_status = _label("", 21, Hud.AMBER)
	if _talk:
		_build_talk()
	else:
		_build_code()


func _build_code() -> void:
	_body.add_child(_label("Digite o código de instalação que você recebeu na página onde baixou o jogo.", 24))
	_code = LineEdit.new()
	_code.placeholder_text = "HARPIA-XXXX-XXXX"
	_code.max_length = 40
	_code.keep_editing_on_text_submit = true # senão, depois de um Enter errado, o campo não aceita mais letras
	_code.custom_minimum_size = Vector2(560, 68)
	_code.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_code.add_theme_font_override("font", _bold)
	_code.add_theme_font_size_override("font_size", 38)
	_code.text = Contato.me.get("codigo", "")
	_code.text_submitted.connect(func(_t: String) -> void: _enter())
	_body.add_child(_code)
	_body.add_child(_row([_button("Usar o código", _enter, true), _button("Jogar sem código" if first else "Voltar", _leave)]))
	_body.add_child(_status)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	_body.add_child(gap)
	_body.add_child(_label("O que o jogo envia com o código", 28, Hud.AMBER, true))
	for t: String in ["Do computador: versão do sistema, processador, memória, placa de vídeo e driver, tela e idioma.",
		"Das partidas: quando abriu e fechou, missões, resultados, quadros por segundo e se o jogo fechou sozinho.",
		"As mensagens que você escrever, com o lugar em que estava no jogo.",
		"Não vão nome do computador, arquivos nem senhas. Sem código, nada é enviado, e o jogo é o mesmo."]:
		_body.add_child(_label(t, 21, Hud.DIM))
	_code.grab_focus()


func _enter() -> void:
	if _code.text.strip_edges().is_empty():
		_status.text = "Digite o código."
		return
	Sfx.play("click", -4.0)
	_code.editable = false
	_status.text = "Conferindo…"
	var why: String = await Contato.enter(_code.text)
	if not is_inside_tree():
		return
	if why:
		_code.editable = true
		_code.grab_focus()
		_code.edit()
		_status.text = why
	elif first:
		_status.text = "Tudo certo, %s. Bom jogo!" % Contato.me.nome
		await get_tree().create_timer(1.2).timeout
		if is_inside_tree():
			Contato.hide_screen()
	else:
		_build()


func _build_talk() -> void:
	_body.add_child(_label("%s, conte o que achou, o que travou ou o que não deu para entender. A resposta aparece aqui." % Contato.me.get("nome", ""), 23, Hud.DIM))
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	_scroll.add_child(_list)
	_body.add_child(_scroll)
	_text = TextEdit.new()
	_text.placeholder_text = "Escreva aqui"
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.custom_minimum_size = Vector2(0, 118)
	_body.add_child(_text)
	_status.size_flags_vertical = SIZE_SHRINK_CENTER
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_child(_row([_button("Enviar", _send, true), _button("Voltar", _leave), _status]))
	_status.text = "Ctrl + Enter também envia"
	_text.grab_focus()
	_refresh()


func _send() -> void:
	var t := _text.text.strip_edges()
	if t.is_empty():
		_status.text = "Escreva alguma coisa antes de enviar."
		return
	Sfx.play("click", -4.0)
	_text.text = ""
	Contato.say(t)


func _refresh() -> void:
	if _talk != Contato.known():
		if not first: # na primeira vez, a tela diz que deu certo e fecha
			_build()
		return
	if not _talk:
		return
	var low := _scroll.scroll_vertical >= _scroll.get_v_scroll_bar().max_value - _scroll.size.y - 40.0
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for m: Dictionary in Contato.messages:
		_list.add_child(_bubble(m.texto, m.autor == "jogador", _when(int(m.quando))))
	for m: Dictionary in Contato.me.saida:
		_list.add_child(_bubble(m.texto, true, "enviando…" if Contato._busy else "vai quando houver internet"))
	if _list.get_child_count() == 0:
		_list.add_child(_label("Nenhuma mensagem ainda.", 21, Hud.DIM))
	if low:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_inside_tree() and is_instance_valid(_scroll):
			_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _when(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t + int(Time.get_time_zone_from_system().bias) * 60)
	return "%02d/%02d, %02d:%02d" % [d.day, d.month, d.hour, d.minute]


func _bubble(text: String, mine: bool, foot: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(Hud.AMBER, 0.14) if mine else Color(Hud.BONE, 0.10), Color(0, 0, 0, 0)))
	p.custom_minimum_size = Vector2(760, 0)
	p.size_flags_horizontal = SIZE_SHRINK_END if mine else SIZE_SHRINK_BEGIN
	var v := VBoxContainer.new()
	v.add_child(_label(text, 22))
	v.add_child(_label(("Você, " if mine else "Autor, ") + foot, 17, Hud.DIM))
	p.add_child(v)
	return p
