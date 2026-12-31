class_name MenuSkin
extends RefCounted
## A roupa do menu: letras cortadas a facão, chapas de caixa de munição, a prancheta da missão e as folhas em volta.
## Só desenha; quem sabe das linhas e das teclas é pause_menu.gd. Imagens em art/menu, letras em fontes/.

const TEXT: Font = preload("res://fontes/texto.ttf")
const PLATES := [preload("res://art/menu/chapa_1.webp"), preload("res://art/menu/chapa_2.webp"), preload("res://art/menu/chapa_folha.webp")]
const LIT: Texture2D = preload("res://art/menu/chapa_acesa.webp")
const PANEL: Texture2D = preload("res://art/menu/painel.webp")
const PLAIN: Texture2D = preload("res://art/menu/painel_liso.webp") ## sem folhas nem garras; as duas metades se emendam em qualquer altura do espelho
const PAPER: Texture2D = preload("res://art/menu/prancheta.webp")
const TALL: Texture2D = preload("res://art/menu/prancheta_alta.webp")
const SMALL: Texture2D = preload("res://art/menu/botao.webp") ## para os botões de verdade (contato_tela.gd)
const SMALL_LIT: Texture2D = preload("res://art/menu/botao_aceso.webp")
const LEAVES: Texture2D = preload("res://art/menu/folhas.webp")
const DARK := Color(0.09, 0.07, 0.015) ## letra sobre a chapa amarela
const INK := Color(0.165, 0.141, 0.094) ## letra sobre o papel
const SOFT := Color(0.33, 0.28, 0.20)
const STAMP := Color(0.70, 0.24, 0.05)
const TILT := 0.021 ## a prancheta fica um pouco torta
const SHEET := Vector2(850, 740)

static var FACE: Font = _spaced(preload("res://fontes/incursao.ttf"))


static func _spaced(f: Font) -> Font:
	var v := FontVariation.new()
	v.base_font = f
	v.spacing_glyph = 1
	return v


## O maior tamanho, até `px`, em que o texto cabe na largura.
static func fit(f: Font, text: String, px: int, wide: float) -> int:
	while px > 12 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
		px -= 1
	return px


## Imagem esticada só no meio; `left` e `right`, em pontos da imagem, guardam a forma das pontas.
static func _strip(h: Hud, t: Texture2D, box: Rect2, left: float, right: float) -> void:
	var s := t.get_size()
	var k := box.size.y / s.y
	var a := left * k
	var b := right * k
	h.draw_texture_rect_region(t, Rect2(box.position, Vector2(a, box.size.y)), Rect2(0, 0, left, s.y))
	h.draw_texture_rect_region(t, Rect2(box.position.x + a, box.position.y, box.size.x - a - b, box.size.y), Rect2(left, 0, s.x - left - right, s.y))
	h.draw_texture_rect_region(t, Rect2(box.end.x - b, box.position.y, b, box.size.y), Rect2(s.x - right, 0, right, s.y))


## A chapa de uma linha. `i` varia os riscos; `leaf` deixa sair a que tem uma folha presa.
static func plate(h: Hud, box: Rect2, on: bool, i := 0, leaf := true) -> void:
	var out := box.grow_individual(0, 4, 0, 4)
	h.draw_texture_rect(_shade(), Rect2(out.position + Vector2(6, 8), out.size), false, Color(0, 0, 0, 0.45))
	_strip(h, LIT if on else PLATES[2 if leaf and i % 5 == 3 else i % 2], out, 150, 340)


## A chapa grande, com folhas e garras à direita; `plain` é a lisa, para textos de lado a lado.
static func panel(h: Hud, box: Rect2, plain := false) -> void:
	h.draw_texture_rect(_shade(), box.grow(26), false, Color(0, 0, 0, 0.7))
	if not plain:
		_strip(h, PANEL, box, 110, 340)
	elif box.size.x > box.size.y * 1.9:
		_strip(h, PLAIN, box, 110, 110)
	else: # mais estreita: só as duas metades de fora
		var half := Vector2(box.size.x * 0.5, box.size.y)
		h.draw_texture_rect_region(PLAIN, Rect2(box.position, half), Rect2(0, 0, 600, 740))
		h.draw_texture_rect_region(PLAIN, Rect2(box.position + Vector2(half.x, 0), half), Rect2(1540, 0, 600, 740))


## Sombra macia, a mesma para tudo.
static var _soft: GradientTexture2D
static func _shade() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_SQUARE
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 128
		_soft.height = 128
	return _soft


static func _sheet(h: Hud) -> Rect2:
	return Rect2(Vector2(640.0 + maxf(0.0, (h.size.x - 1600.0) * 0.5), 56), SHEET)


## Põe a prancheta e deixa o desenho torto com ela, até `paper_end`. Devolve o canto do papel onde o texto começa.
static func paper(h: Hud) -> Vector2:
	var box := _sheet(h)
	var c := box.get_center()
	h.draw_set_transform_matrix(Transform2D(TILT, c) * Transform2D(0.0, -c))
	h.draw_texture_rect(_shade(), box.grow(20), false, Color(0, 0, 0, 0.7))
	h.draw_texture_rect(PAPER, box, false)
	return box.position + Vector2(86, 0)


static func paper_end(h: Hud) -> void:
	h.draw_set_transform(Vector2.ZERO)


## Carimbo torto no papel, com o centro em `at`.
static func stamp(h: Hud, at: Vector2, text: String) -> void:
	var c := _sheet(h).get_center()
	h.draw_set_transform_matrix(Transform2D(TILT, c) * Transform2D(0.0, -c) * Transform2D(-0.12, at))
	var w := FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 34.0
	var red := Color(STAMP, 0.8)
	h.draw_rect(Rect2(-w * 0.5, -24, w, 48), red, false, 4.0, true)
	h.draw_string(FACE, Vector2(-w * 0.5, 10), text, HORIZONTAL_ALIGNMENT_CENTER, w, 27, red)
	h.draw_set_transform_matrix(Transform2D(TILT, c) * Transform2D(0.0, -c))


static func leaves(h: Hud) -> void:
	h.draw_texture_rect(LEAVES, Rect2(Vector2.ZERO, h.size), false, Color(0.70, 0.70, 0.70))


## Uma tecla com o que ela faz ao lado; devolve onde a próxima começa.
static func key(h: Hud, at: Vector2, name: String, what: String) -> float:
	if Controls.touching(): # no celular, a dica é o próprio botão
		return Toque.cap(h, at, name, what)
	var w := maxf(28.0, FACE.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 18.0)
	cap(h, Rect2(at.x, at.y - 21, w, 28), name, 19)
	h._text(TEXT, at + Vector2(w + 9, 1), what, 23, Hud.BONE)
	return at.x + w + 9.0 + TEXT.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 30.0


static var _cap: StyleBoxFlat
static func cap(h: Hud, box: Rect2, name: String, px := 20, c := Color(0, 0, 0, 0)) -> void:
	if _cap == null:
		_cap = StyleBoxFlat.new()
		_cap.bg_color = Color(0.02, 0.03, 0.015, 0.72)
		_cap.set_border_width_all(2)
		_cap.set_corner_radius_all(5)
	if c.a == 0.0:
		c = Hud.BONE
	_cap.border_color = Color(c, 0.75)
	h.draw_style_box(_cap, box)
	h.draw_string(FACE, Vector2(box.position.x, box.get_center().y + px * 0.36), name, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, fit(FACE, name, px, box.size.x - 10.0), c)


## Dez cartuchos, cheios até o valor.
static func rounds(h: Hud, mid: Vector2, value: int, on: bool) -> void:
	for i in 10:
		var a := 1.0 if i < value else 0.2
		var x := mid.x - 91.0 + i * 19.0
		var y := mid.y
		var brass := Color(DARK if on else Color(0.85, 0.64, 0.25), a)
		h.draw_colored_polygon([Vector2(x + 1, y - 4), Vector2(x + 2.5, y - 9), Vector2(x + 5.5, y - 13), Vector2(x + 8.5, y - 9), Vector2(x + 10, y - 4)], Color(Color(0.36, 0.11, 0.01) if on else Color(0.72, 0.38, 0.18), a))
		h.draw_rect(Rect2(x, y - 3, 11, 12), brass)
		h.draw_rect(Rect2(x - 1, y + 10, 13, 2), brass)


# --- dentro do jogo -------------------------------------------------------------------------

## Plaqueta de aço com os cantos cortados, para o que fica por cima da mata: leve e fácil de ler. `on`: a escolhida.
static func slab(h: Hud, box: Rect2, on := false, a := 1.0) -> void:
	var c := minf(11.0, box.size.y * 0.24)
	var p := box.position
	var e := box.end
	var pts := PackedVector2Array([p + Vector2(c, 0), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c), Vector2(e.x, e.y - c), Vector2(e.x - c, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c), p + Vector2(0, c)])
	h.draw_colored_polygon(pts, Color(0.16, 0.125, 0.03, 0.90 * a) if on else Color(0.045, 0.065, 0.04, 0.80 * a))
	pts.append(pts[0])
	h.draw_polyline(pts, Color(Hud.AMBER, (0.95 if on else 0.32) * a), 2.0, true)


## Botão pequeno: plaqueta, ou amarelo cheio quando é o escolhido.
static func chip(h: Hud, box: Rect2, text: String, on: bool, px := 21) -> void:
	slab(h, box, on)
	if on: # o miolo da chapa acesa, sem as pontas
		h.draw_texture_rect_region(LIT, box.grow_individual(-4, -4, -4, -4), Rect2(220, 24, 560, 130))
	h.draw_string(FACE, Vector2(box.position.x, box.get_center().y + px * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, fit(FACE, text, px, box.size.x - 24.0), DARK if on else Hud.BONE)


## Uma fileira de teclas com o que fazem. `at` é o começo da linha; com `middle`, o meio dela.
static func keys(h: Hud, at: Vector2, list: Array, middle := false) -> void:
	if middle and Controls.touching():
		at.x += 8.0
		for k: Array in list:
			at.x -= (Toque.cap_width(k[0], k[1]) + 16.0) * 0.5
	elif middle:
		var w := -30.0
		for k: Array in list:
			w += maxf(28.0, FACE.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 18.0) + 39.0 + TEXT.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		at.x -= w * 0.5
	for k: Array in list:
		at.x = key(h, at, k[0], k[1])


## A tecla encostada à direita, em `right`.
static func key_right(h: Hud, right: Vector2, name: String, what: String) -> void:
	if Controls.touching():
		key(h, right - Vector2(Toque.cap_width(name, what), 0), name, what)
		return
	var w := maxf(28.0, FACE.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 18.0) + 9.0 + TEXT.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	key(h, right - Vector2(w, 0), name, what)


## A prancheta em pé, da ficha da missão no mapa.
static func sheet(h: Hud, box: Rect2) -> void:
	h.draw_texture_rect(_shade(), box.grow_individual(44, 10, 10, 10), false, Color(0, 0, 0, 0.75))
	h.draw_texture_rect(TALL, box, false)


## Texto no papel: sem sombra.
static func ink(h: Hud, f: Font, at: Vector2, text: String, px: int, c := INK, align := HORIZONTAL_ALIGNMENT_LEFT, wide := -1.0) -> void:
	h.draw_string(f, at, text, align, wide, px, c)
