class_name Toque
extends Control
## Os comandos na tela do celular e do tablet: à esquerda o direcional, que nasce onde o dedo pousa; à direita arrasta-se
## para olhar, e em volta do polegar ficam os botões. Nas telas (menu, mapa, arsenal), cada dica de tecla de menu_skin.gd
## vira um botão (`spot`), e o resto já respondia a clique. Só existe com Controls.touch ligado.
## As medidas são da tela do jogo, que tem sempre 1600 por 900 ou mais.

const REACH := 112.0 ## do meio do direcional até a borda dele
const TAP := 0.35 ## segundos que um toque no aviso dura, por mais curto que seja
const RUN := 1.45 ## passando disto para a frente, corre
const LOOK := 0.0042 ## radianos por ponto arrastado
## Teclas das dicas e a ação que o toque nelas solta. As de duas pontas viram um par de setas.
const CAPS := {"Enter": "confirm", "Esc": "pause", "M": "map", "N": "minimap", "C": "crouch", "R": "reload", "Btn. dir.": "aim"}
const PAIRS := {"A D": ["left", "right"], "Q E": ["ability", "interact"], "W S": ["back", "forward"]}

static var inset := Vector2.ZERO ## o que o recorte da câmera come da tela, à esquerda e à direita
static var spots: Array = [] ## [retângulo, ação ou Callable] desenhados neste quadro; o último fica por cima

var hud: Hud
var fingers := {} ## dedo -> {kind: "andar", "olhar" ou "botao", ...}
var push := Vector2.ZERO ## para onde o direcional está empurrado, de -1 a 1
var aiming := false ## o botão de mirar fica preso até o próximo toque
var _was := false ## estava em jogo no quadro passado
var _mouse: Variant = null ## o que o clique nas telas está segurando
var _auto := false
var _raw := {} ## os dedos encostados no vidro, em qualquer tela


func _init(owner_: Hud) -> void:
	hud = owner_


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## Um lugar da tela que responde ao toque: solta a ação enquanto o dedo está nele, ou chama a função.
static func spot(box: Rect2, does: Variant) -> void:
	if Controls.touching():
		spots.append([box, does])


static func _hit(at: Vector2) -> Variant:
	for i in range(spots.size() - 1, -1, -1):
		if (spots[i][0] as Rect2).has_point(at):
			return spots[i][1]
	return null


func playing() -> bool:
	return Controls.touching() and Controls.playing()


func _process(delta: float) -> void:
	for f: Dictionary in fingers.values(): # pelo tempo do jogo: num engasgo o relógio corre e o jogo não
		f.held = f.get("held", 0.0) + delta
	visible = Controls.touching()
	var now := playing()
	if now != _was: # trocou de tela com o dedo encostado: larga tudo
		drop()
		_was = now
	# em jogo, dedo é dedo; nas telas, faz as vezes do clique. Só desliga sem dedo encostado: no meio de um toque,
	# o Godot perderia o fim dele e ignoraria o primeiro toque da tela seguinte
	if not now:
		Input.emulate_mouse_from_touch = true
	elif _raw.is_empty():
		Input.emulate_mouse_from_touch = false
	_measure()
	if now:
		var p := Game.player
		if aiming and (not _fights(p) or Input.is_action_pressed("run")):
			_aim(false)
		var pull: bool = Options.now.auto == 1 and _fights(p) and Game.camera.aimed_enemy() != null
		if pull != _auto and not fingers.values().any(func(f: Dictionary) -> bool: return f.get("does", "") == "fire"):
			_auto = pull
			_press("fire", pull)
	queue_redraw()


## A faixa da câmera frontal e dos cantos redondos.
func _measure() -> void:
	inset = Vector2.ZERO
	if not OS.has_feature("mobile"):
		return
	var win := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if win.x > 0.0 and safe.size.x > 0:
		var k := size.x / win.x
		inset = Vector2(clampf(safe.position.x * k, 0.0, 140.0), clampf((win.x - safe.end.x) * k, 0.0, 140.0))


func drop() -> void:
	for i: int in fingers.keys():
		_lift(i)
	fingers.clear()
	_walk(Vector2.ZERO)
	_aim(false)
	if _auto:
		_auto = false
		_press("fire", false)


# --- dedos -----------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_raw[event.index] = true
		else:
			_raw.erase(event.index)
	if not Controls.touching() or Contato.screen:
		return
	if not playing():
		_click(event)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_down(event.index, event.position)
		else:
			_lift(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouse: # o clique que sobrou da tela anterior
		get_viewport().set_input_as_handled()


## Nas telas, o toque chega como clique; aqui só interessa o que cai em uma dica.
func _click(event: InputEvent) -> void:
	if event is not InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_mouse = _hit(event.position)
		if _mouse == null:
			return
		get_viewport().set_input_as_handled()
		if _mouse is Callable:
			(_mouse as Callable).call()
			_mouse = null
		else:
			_press(_mouse, true)
	elif _mouse != null:
		get_viewport().set_input_as_handled()
		_press(_mouse, false)
		_mouse = null


func _down(i: int, at: Vector2) -> void:
	_lift(i)
	var hit: Variant = _hit(at)
	if hit != null:
		if hit is Callable:
			(hit as Callable).call()
			fingers[i] = {"kind": "botao", "does": ""}
		else:
			fingers[i] = {"kind": "botao", "does": hit}
			_press(hit, true)
		return
	if Game.flying:
		return
	for b: Dictionary in buttons():
		if at.distance_to(b.at) < b.r * 1.18:
			if b.does == "aim":
				_aim(not aiming)
				fingers[i] = {"kind": "botao", "does": "", "id": b.id, "turns": true}
			else:
				fingers[i] = {"kind": "botao", "does": b.does, "id": b.id, "turns": b.does == "fire"}
				_press(b.does, true)
			return
	var left := at.x < size.x * 0.42
	if left and not _has("andar"):
		fingers[i] = {"kind": "andar", "from": _home(at)}
	elif not left:
		fingers[i] = {"kind": "olhar"}


## O meio do direcional: onde o dedo pousou, mas nunca tão perto da borda que falte curso.
func _home(at: Vector2) -> Vector2:
	return Vector2(clampf(at.x, inset.x + REACH, size.x * 0.42), clampf(at.y, size.y * 0.42, size.y - REACH * 0.8))


func _has(kind: String) -> bool:
	return fingers.values().any(func(f: Dictionary) -> bool: return f.kind == kind)


func _drag(i: int, at: Vector2, by: Vector2) -> void:
	var f: Dictionary = fingers.get(i, {})
	match f.get("kind", ""):
		"andar":
			var to: Vector2 = (at - f.from) / REACH
			_walk(to)
		"olhar":
			_look(by)
		"botao":
			if f.get("turns", false): # atirando ou mirando, o mesmo dedo ainda leva a mira
				_look(by)


func _look(by: Vector2) -> void:
	if Game.camera and not Game.flying:
		Game.camera.sweep(by * LOOK * (float(Options.now.toque) / 5.0))


func _lift(i: int) -> void:
	var f: Dictionary = fingers.get(i, {})
	fingers.erase(i)
	if f.get("kind", "") == "andar":
		_walk(Vector2.ZERO)
	elif f.get("does", "") and not fingers.values().any(func(o: Dictionary) -> bool: return o.get("does", "") == f.does):
		var held: float = f.get("held", 0.0)
		if f.does == "interact" and held < TAP: # subir e pegar pedem o botão apertado um instante: o toque curto também vale
			await get_tree().create_timer(TAP - held).timeout
			if fingers.values().any(func(o: Dictionary) -> bool: return o.get("does", "") == "interact"):
				return
		_press(f.does, false)


func _press(action: String, down: bool) -> void:
	Controls._send(action, down)


func _aim(on: bool) -> void:
	if on != aiming:
		aiming = on
		_press("aim", on)


func _walk(to: Vector2) -> void:
	var run := to.length() > RUN and to.y < -0.75 and Game.player != null and Game.player.mount == null
	push = to.limit_length(1.0)
	if push.length() < 0.16:
		push = Vector2.ZERO
	for a: Array in [["left", -push.x], ["right", push.x], ["forward", -push.y], ["back", push.y]]:
		if a[1] > 0.0:
			Input.action_press(a[0], a[1])
		elif Input.is_action_pressed(a[0]):
			Input.action_release(a[0])
	if run != Input.is_action_pressed("run"):
		if run:
			Input.action_press("run")
		else:
			Input.action_release("run")


# --- os botões de cada situação ----------------------------------------------------------------

## Quem se comanda pode atirar agora?
static func _fights(p: Operative) -> bool:
	return p != null and p.active() and Game.phase not in [Game.Phase.BASE, Game.Phase.ENDED] and (p.mount == null or p.mount is Boat and p.seat > 0 and p._hop <= 0.0)


## Cada botão: id, meio, raio, ação, se está aceso. As distâncias são contadas do canto de baixo, à direita.
func buttons() -> Array:
	var out := [{"id": "pausa", "at": Vector2(size.x - inset.y - (312.0 if Game.phase not in [Game.Phase.BASE, Game.Phase.RANGE] and FieldMap.show_mini else 66.0), 60), "r": 36.0, "does": "pause"}]
	var p := Game.player
	if p == null or not p.active():
		return out
	var c := Vector2(size.x - inset.y, size.y)
	if _fights(p):
		var boat := p.mount as Boat
		out.append({"id": "tiro", "at": c - Vector2(176, 226), "r": 82.0, "does": "fire"})
		if Game.phase != Game.Phase.RANGE: # ali ficam os retratos
			out.append({"id": "tiro2", "at": Vector2(inset.x + 96, size.y - 420), "r": 50.0, "does": "fire"})
		if boat == null or boat.role(p.seat) != "arma":
			out.append({"id": "mira", "at": c - Vector2(338, 146), "r": 56.0, "does": "aim", "on": aiming})
			out.append({"id": "recarga", "at": c - Vector2(78, 372), "r": 46.0, "does": "reload", "on": p.reload_left > 0.0})
		var full: float = 1.0 - p.ability_wait / p.info.recharge
		out.append({"id": "habilidade", "at": c - Vector2(330, 292), "r": 54.0, "does": "ability", "full": full, "on": p.suppress_left > 0.0})
	if p.mount == null:
		out.append({"id": "agacha", "at": c - Vector2(72, 82), "r": 46.0, "does": "crouch", "on": p.crouching})
		if Game.phase != Game.Phase.BASE:
			out.append({"id": "pula", "at": c - Vector2(206, 70), "r": 46.0, "does": "jump"})
		if Game.phase not in [Game.Phase.BASE, Game.Phase.RANGE, Game.Phase.ENDED]:
			out.append({"id": "ordem", "at": Vector2(inset.x + 300, 214), "r": 40.0, "does": "order"})
			out.append({"id": "espera", "at": Vector2(inset.x + 300, 310), "r": 40.0, "does": "hold"})
	return out


# --- desenho -------------------------------------------------------------------------------------

func _draw() -> void:
	if not playing() or Game.flying or Game.player == null or hud.main.trip >= 0.0:
		return
	var walk: Array = fingers.values().filter(func(f: Dictionary) -> bool: return f.kind == "andar")
	var c: Vector2 = walk[0].from if walk else Vector2(inset.x + 190, size.y - 190)
	var a := 1.0 if walk else 0.45
	draw_circle(c, REACH, Color(0.03, 0.05, 0.03, 0.30 * a), true, -1.0, true)
	draw_arc(c, REACH, 0, TAU, 64, Color(Hud.BONE, 0.42 * a), 3.0, true)
	if Game.player.mount == null: # passar daqui corre
		var fast := Input.is_action_pressed("run")
		var top := c + Vector2(0, -REACH * RUN)
		draw_polyline([top + Vector2(-16, 8), top + Vector2(0, -6), top + Vector2(16, 8)], Color(Hud.AMBER if fast else Hud.BONE, (0.95 if fast else 0.5) * a), 5.0, true)
	draw_circle(c + push * REACH * 0.72, 44.0, Color(Hud.BONE, 0.42 * a), true, -1.0, true)
	for b: Dictionary in buttons():
		_button(b)


func _button(b: Dictionary) -> void:
	var on: bool = b.get("on", false) or fingers.values().any(func(f: Dictionary) -> bool: return f.get("id", "") == b.id)
	var at: Vector2 = b.at
	var r: float = b.r
	draw_circle(at, r, Color(0.20, 0.15, 0.03, 0.72) if on else Color(0.03, 0.05, 0.03, 0.46), true, -1.0, true)
	draw_arc(at, r, 0, TAU, 56, Color(Hud.AMBER, 0.95) if on else Color(Hud.BONE, 0.42), 3.0, true)
	var c := Hud.AMBER if on else Color(Hud.BONE, 0.92)
	if b.has("full"):
		if b.full < 1.0:
			c = Color(Hud.BONE, 0.40)
			draw_arc(at, r - 5.0, -PI * 0.5, -PI * 0.5 + TAU * b.full, 40, Color(Hud.AMBER, 0.8), 5.0, true)
	_glyph(b.id, at, r / 50.0, c)


## Os desenhos dos botões, em um quadro de 50 pontos em volta de `at`.
func _glyph(id: String, at: Vector2, k: float, c: Color) -> void:
	var line := func(pts: Array, w := 4.0) -> void: draw_polyline(PackedVector2Array(pts.map(func(v: Vector2) -> Vector2: return at + v * k)), c, w * k, true)
	var fill := func(pts: Array) -> void: draw_colored_polygon(PackedVector2Array(pts.map(func(v: Vector2) -> Vector2: return at + v * k)), c)
	match id:
		"tiro", "tiro2": # um cartucho
			fill.call([Vector2(-8, -4), Vector2(-6, -15), Vector2(0, -24), Vector2(6, -15), Vector2(8, -4)])
			fill.call([Vector2(-8, 0), Vector2(8, 0), Vector2(8, 18), Vector2(-8, 18)])
			fill.call([Vector2(-10, 21), Vector2(10, 21), Vector2(10, 25), Vector2(-10, 25)])
		"mira":
			draw_arc(at, 17.0 * k, 0, TAU, 36, c, 3.5 * k, true)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				line.call([d * 11.0, d * 27.0])
			draw_circle(at, 2.6 * k, c)
		"recarga":
			draw_arc(at, 17.0 * k, -PI * 0.30, PI * 1.35, 32, c, 4.5 * k, true)
			fill.call([Vector2(0, -20), Vector2(17, -23), Vector2(13, -5)])
		"agacha":
			line.call([Vector2(-17, -12), Vector2(0, 4), Vector2(17, -12)], 6.0)
			line.call([Vector2(-17, 18), Vector2(17, 18)], 5.0)
		"pula":
			line.call([Vector2(-17, 6), Vector2(0, -12), Vector2(17, 6)], 6.0)
			line.call([Vector2(-17, 18), Vector2(17, 18)], 5.0)
		"pausa":
			fill.call([Vector2(-13, -16), Vector2(-4, -16), Vector2(-4, 16), Vector2(-13, 16)])
			fill.call([Vector2(4, -16), Vector2(13, -16), Vector2(13, 16), Vector2(4, 16)])
		"ordem": # ir até ali
			line.call([Vector2(-20, 14), Vector2(8, -10)], 5.0)
			fill.call([Vector2(20, -20), Vector2(-3, -16), Vector2(14, 3)])
		"espera": # mão aberta: parem ou sigam
			fill.call([Vector2(-12, 0), Vector2(14, 0), Vector2(12, 20), Vector2(-7, 20)])
			for i in 4:
				line.call([Vector2(-9.5 + i * 7.0, 2), Vector2(-9.5 + i * 7.0, [-15, -20, -19, -13][i])], 5.0)
			line.call([Vector2(-10, 10), Vector2(-20, 0)], 5.0)
		"habilidade":
			match Game.player.id:
				"batedora": # olho
					draw_arc(at + Vector2(0, 17) * k, 29.0 * k, PI * 1.20, PI * 1.80, 24, c, 4.0 * k, true)
					draw_arc(at + Vector2(0, -17) * k, 29.0 * k, PI * 0.20, PI * 0.80, 24, c, 4.0 * k, true)
					draw_circle(at, 7.0 * k, c)
				"lider": # morteiro: a granada que cai e o estouro
					fill.call([Vector2(-5, -9), Vector2(0, 2), Vector2(5, -9), Vector2(5, -18), Vector2(-5, -18)])
					line.call([Vector2(-8, -24), Vector2(8, -24)], 4.0)
					line.call([Vector2(0, -24), Vector2(0, -16)], 3.0)
					for d: Vector2 in [Vector2(-22, 6), Vector2(-14, -4), Vector2(14, -4), Vector2(22, 6)]:
						line.call([Vector2(0, 20) + (d - Vector2(0, 20)) * 0.45, d], 4.5)
					line.call([Vector2(-22, 21), Vector2(22, 21)], 4.5)
				_: # rajada
					for i in 3:
						fill.call([Vector2(-19 + i * 15, 16), Vector2(-19 + i * 15, -8), Vector2(-15 + i * 15, -18), Vector2(-11 + i * 15, -8), Vector2(-11 + i * 15, 16)])


# --- o que muda de lugar na tela de jogo -----------------------------------------------------------

## A equipe em coluna, à esquerda: tocar em um retrato passa a comandá-lo.
static func squad(h: Hud) -> void:
	var y := 400.0 if Game.phase == Game.Phase.RANGE else 176.0
	for i in 3:
		var o := Game.squad[i]
		var on := o == Game.player
		var r := Rect2(40 + inset.x, y + i * 66.0, 204, 58)
		MenuSkin.slab(h, r.grow(2), on)
		h.draw_texture_rect_region(h.faces, Rect2(r.position, Vector2(58, 58)), Hud.FACES[o.id], Color.WHITE if o.active() else Color(0.55, 0.3, 0.28))
		h._text(h.bold, r.position + Vector2(70, 26), o.info.name, 22, Hud.BONE if on else Hud.DIM)
		var bar := Rect2(r.position + Vector2(70, 38), Vector2(120, 8))
		h.draw_rect(bar, Color(0, 0, 0, 0.6))
		var k: float = 0.0 if o.dead else (o.bleed / Operative.BLEED_TIME if o.downed else o.hp / o.max_hp)
		h.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, 8)), Hud.RED if o.downed or k < 0.35 else Color(0.62, 0.70, 0.36))
		spot(r.grow(4), "char_%d" % (i + 1))


## A arma em uso e a munição, embaixo no meio; tocar troca pela outra.
static func weapon(h: Hud, p: Operative) -> void:
	var c := Vector2(h.size.x * 0.5, h.size.y - 62)
	var box := Rect2(c - Vector2(190, 46), Vector2(380, 92))
	MenuSkin.slab(h, box)
	h._gun_icon(p.weapon.model, Rect2(box.position + Vector2(14, 12), Vector2(190, 58)), Hud.BONE)
	h._gun_icon(p.guns[1 - p.slot].model, Rect2(box.position + Vector2(14, 66), Vector2(70, 22)), Color(Hud.BONE, 0.5))
	if p.reload_left > 0.0:
		h._text(h.bold, box.position + Vector2(214, 56), "Recarregando", 22, Hud.AMBER, HORIZONTAL_ALIGNMENT_CENTER, 156)
	else:
		h._text(h.bold, box.position + Vector2(206, 60), str(p.ammo), 46, Hud.RED if p.ammo <= p.weapon.mag * 0.2 else Hud.BONE, HORIZONTAL_ALIGNMENT_RIGHT, 82)
		h._text(h.font, box.position + Vector2(296, 60), "/ %d" % p.reserve, 24, Hud.DIM)
	spot(box, "swap")


static func boat_gun(h: Hud, boat: Boat) -> void:
	var box := Rect2(h.size.x * 0.5 - 170, h.size.y - 96, 340, 76)
	MenuSkin.slab(h, box)
	h._text(h.bold, box.position + Vector2(0, 38), "Esfriando" if boat.jammed else "Metralhadora", 28, Hud.RED if boat.jammed else Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, 340)
	var bar := Rect2(box.position + Vector2(24, 52), Vector2(292, 9))
	h.draw_rect(bar, Hud.INK)
	h.draw_rect(Rect2(bar.position, Vector2(bar.size.x * boat.heat, 9)), Hud.RED if boat.jammed or boat.heat > 0.75 else Hud.AMBER)


static func boat_line(h: Hud, boat: Boat) -> void:
	h._hull(boat, Rect2(h.size.x * 0.5 - 90, 98, 230, 8))
	var who := boat.driver()
	h._center(h.font, 134, "%d nós%s" % [roundi(absf(boat.speed) * 1.944), "" if who else "   Sem piloto"], 23, Hud.DIM if who else Hud.RED)


## O aviso do que dá para fazer ali, que é também o botão: perto do polegar direito, sem cobrir a mira.
static func prompt(h: Hud, does: String, what: String, k := 0.0) -> void:
	var wide := maxf(230.0, h.font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 56.0)
	var right := h.size.x - inset.y - 150.0
	var box := Rect2(right - wide, h.size.y - 462, wide, 74)
	MenuSkin.slab(h, box, true)
	if k > 0.0:
		h.draw_rect(Rect2(box.position + Vector2(12, 62), Vector2((wide - 24.0) * k, 6)), Hud.AMBER)
	h._text(h.font, box.position + Vector2(0, 46), what, 28, Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, wide)
	spot(box.grow(8), does)


## O que o campo de tiro oferece, em uma fileira no alto.
static func shooting_range(h: Hud) -> void:
	var list := [["Objeto", "order"], ["Distância", "hold"], ["Arma", "range"], ["Arsenal", "arsenal"], ["Repor", "confirm"]]
	var x := h.size.x - inset.y - 124.0 - list.size() * 160.0
	for i in list.size():
		var box := Rect2(x + i * 160.0, 28, 150, 62)
		MenuSkin.chip(h, box, list[i][0], false, 23)
		spot(box.grow(4), list[i][1])


# --- as dicas de tecla, nas telas ----------------------------------------------------------------------

const TALL := 58.0

## A largura do botão que substitui a dica, sem o espaço até o próximo; zero quando ela não serve para o toque.
static func cap_width(name_: String, what: String) -> float:
	var w := MenuSkin.TEXT.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	return w + 44.0 if CAPS.has(name_) else (w + TALL * 2.0 + 28.0 if PAIRS.has(name_) else 0.0)


## Desenha a dica como botão. `at` é a linha de base do texto, como em MenuSkin.key; devolve onde a próxima começa.
static func cap(h: Hud, at: Vector2, name_: String, what: String) -> float:
	var w := cap_width(name_, what)
	if w == 0.0:
		return at.x
	var y := minf(at.y - 7.0, h.size.y - TALL * 0.5 - 10.0) - TALL * 0.5
	if CAPS.has(name_):
		var box := Rect2(at.x, y, w, TALL)
		MenuSkin.slab(h, box, name_ == "Enter")
		h._text(MenuSkin.TEXT, Vector2(at.x, y + 37), what, 24, Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, w)
		spot(box.grow(5), CAPS[name_])
	else:
		for i in 2:
			var box := Rect2(at.x + i * (w - TALL), y, TALL, TALL)
			MenuSkin.slab(h, box)
			var c := box.get_center()
			var s := i * 2.0 - 1.0
			h.draw_colored_polygon([c + Vector2(s * 11, 0), c + Vector2(-s * 7, -14), c + Vector2(-s * 7, 14)], Hud.AMBER)
			spot(box.grow(5), PAIRS[name_][i])
		h._text(MenuSkin.TEXT, Vector2(at.x + TALL, y + 37), what, 24, Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, w - TALL * 2.0)
	return at.x + w + 16.0
