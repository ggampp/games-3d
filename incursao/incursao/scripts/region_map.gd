class_name RegionMap
## Carta da região de uma fase: uns 16 km em volta, com relevo real, entre o mapa do estado e o da missão (FieldMap).
## A fase a declara na chave `region`: `km` (largura), `x` (onde ela fica, de 0 a 1; na altura, no meio) e `names`
## ([texto, x, y, graus]). A imagem é temas/<tema>/regioes/<id>.webp, feita por versao/regiao.py.

static var _id := ""
static var _art: Texture2D


static func has(m: Dictionary) -> bool:
	return m.has("region")


static func picture(m: Dictionary) -> Texture2D:
	var id := "%s/regioes/%s" % [Themes.id, m.id]
	if id != _id:
		_id = id
		_art = load("res://temas/%s.webp" % id)
	return _art


## Onde a fase fica dentro da carta desenhada em `box`.
static func spot(m: Dictionary, box: Rect2) -> Vector2:
	return box.position + box.size * Vector2(m.region.x, 0.5)


## A carta em `box`, com nomes, a área da missão, o norte e a escala.
static func draw(hud: Hud, m: Dictionary, box: Rect2, a := 1.0) -> void:
	var k := box.size.x / 1600.0
	hud.draw_texture_rect(picture(m), box, false, Color(1, 1, 1, a))
	for n: Array in m.region.names:
		var px := maxi(17, roundi(30 * k))
		var wide := hud.font.get_string_size(n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		hud.draw_set_transform(box.position + box.size * Vector2(n[1], n[2]), deg_to_rad(n[3]))
		hud.draw_string_outline(hud.font, Vector2(-wide * 0.5, px * 0.35), n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0.03, 0.06, 0.04, 0.7 * a))
		hud.draw_string(hud.font, Vector2(-wide * 0.5, px * 0.35), n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.80, 0.88, 0.84, 0.95 * a))
	hud.draw_set_transform(Vector2.ZERO)
	var at := spot(m, box)
	hud.draw_arc(at, 34.0 + 5.0 * sin(Time.get_ticks_msec() * 0.004), 0, TAU, 40, Color(Hud.AMBER, 0.85 * a), 2.5, true)
	hud.draw_colored_polygon([at + Vector2(0, -15), at + Vector2(13, 0), at + Vector2(0, 15), at + Vector2(-13, 0)], Color(0, 0, 0, 0.8 * a))
	hud.draw_colored_polygon([at + Vector2(0, -11), at + Vector2(9, 0), at + Vector2(0, 11), at + Vector2(-9, 0)], Color(Hud.AMBER, a))
	hud._tag(at + Vector2(0, 62), "Área da missão", 22, Color(Hud.BONE, a))


## Escala e norte, no canto de baixo e no de cima.
static func rule(hud: Hud, m: Dictionary, box: Rect2, foot: Vector2) -> void:
	var two := box.size.x / float(m.region.km) * 2.0
	hud.draw_line(foot, foot + Vector2(two, 0), Color(0, 0, 0, 0.6), 7.0)
	hud.draw_line(foot, foot + Vector2(two, 0), Hud.BONE, 3.0)
	hud._text(hud.font, foot + Vector2(0, -10), "2 km", 19, Hud.BONE)
