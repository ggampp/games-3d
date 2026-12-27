class_name Chart
extends Control
## Mapa ilustrado da região do tema: rios, fronteiras e cidades de temas/<tema>/mapa.gd.
## É desenhado uma vez em uma textura, usada na tela de missões e na mesa da base.

const SIZE := Vector2(1600, 900)

static var _vp: SubViewport
var font: SystemFont


static func to_px(lonlat: Vector2) -> Vector2:
	var m: Dictionary = Themes.now.map
	return Vector2(lonlat.x - m.west, m.north - lonlat.y) * float(m.scale)


## A textura do mapa; a primeira chamada a desenha.
static func picture(owner_: Node) -> Texture2D:
	if _vp == null or not is_instance_valid(_vp):
		_vp = SubViewport.new()
		_vp.size = Vector2i(SIZE)
		_vp.disable_3d = true
		_vp.msaa_2d = Viewport.MSAA_4X
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var c := Chart.new()
		c.size = SIZE
		_vp.add_child(c)
		owner_.get_tree().root.add_child.call_deferred(_vp)
	return _vp.get_texture()


## Outro tema: o próximo pedido desenha o mapa dele.
static func forget() -> void:
	if _vp and is_instance_valid(_vp):
		_vp.queue_free()
	_vp = null


func _ready() -> void:
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial"])


## Pontos em pixels, com curvas suaves e, nos rios, meandros.
func _line(flat: Array, meander := 0.0, seed_ := 0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		pts.append(to_px(Vector2(flat[i], flat[i + 1])))
	if meander < 0.0:
		return pts
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 0.028
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var a := pts[maxi(0, i - 1)]
		var d := pts[mini(pts.size() - 1, i + 2)]
		var n := maxi(2, int(pts[i].distance_to(pts[i + 1]) / 5.0))
		for k in n:
			var p := pts[i].cubic_interpolate(pts[i + 1], a, d, float(k) / n)
			out.append(p + Vector2(noise.get_noise_2d(p.x, p.y), noise.get_noise_2d(p.y + 500.0, p.x)) * meander)
	out.append(pts[-1])
	return out


func _draw() -> void:
	var m: Dictionary = Themes.now.map
	var tone: Dictionary = Themes.now.map_colors
	var bone := Themes.color("bone")
	draw_rect(Rect2(Vector2.ZERO, SIZE), tone.abroad)
	# o país, um pouco mais claro que os vizinhos
	var shore := _line(m.coast)
	var land := PackedVector2Array()
	for part: Variant in m.country:
		if part is Array:
			land.append(to_px(Vector2(part[0], part[1])))
		elif part == "border":
			land.append_array(_line(m.border))
		elif part == "corner":
			land.append(SIZE)
		else: # litoral, de volta até a fronteira
			for i in range(shore.size() - 1, -1, -1):
				if shore[i].y > land[0].y:
					land.append(shore[i])
	draw_colored_polygon(land, tone.land)
	# copa da mata: manchas que quebram o verde chapado
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	for i in 9000:
		var p := Vector2(dice.randf() * SIZE.x, dice.randf() * SIZE.y)
		var v := noise.get_noise_2d(p.x, p.y)
		draw_circle(p, dice.randf_range(1.5, 4.5), tone.light if v > dice.randf_range(-0.3, 0.3) else tone.dark)
	var sea := _line(m.coast, -1.0)
	for p: Array in m.sea:
		sea.append(to_px(Vector2(p[0], p[1])))
	draw_colored_polygon(sea, tone.sea)
	draw_polyline(shore, tone.shore, 2.0, true)
	# quadriculado de graus
	var grid: int = m.grid
	var east: float = m.west + SIZE.x / float(m.scale)
	var south: float = m.north - SIZE.y / float(m.scale)
	for lon in range(ceili(m.west / grid) * grid, ceili(east), grid):
		var x := to_px(Vector2(lon, 0)).x
		draw_line(Vector2(x, 0), Vector2(x, SIZE.y), Color(bone, 0.07), 1.0)
		draw_string(font, Vector2(x + 4, SIZE.y - 8), "%d° O" % -lon, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(bone, 0.35))
	for lat in range(ceili(south / grid) * grid, ceili(m.north), grid):
		var y := to_px(Vector2(0, lat)).y
		draw_line(Vector2(0, y), Vector2(SIZE.x, y), Color(bone, 0.16 if lat == 0 else 0.07), 1.0)
		draw_string(font, Vector2(6, y - 4), "Equador" if lat == 0 else "%d° %s" % [absi(lat), "N" if lat > 0 else "S"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(bone, 0.35))
	for s: Array in m.states:
		_dashed(_line(s, -1.0), Color(bone, 0.20), 1.2, 7.0)
	for l: Array in m.lands:
		var foreign: bool = l[0] in m.foreign
		draw_string(font, to_px(Vector2(l[1], l[2])) - Vector2(160, 0), l[0], HORIZONTAL_ALIGNMENT_CENTER, 320, 17 if foreign else 20, Color(bone, 0.20 if foreign else 0.26))
	for pass_ in 2: # margem escura por baixo, água por cima
		for i in m.rivers.size():
			var r: Array = m.rivers[i]
			var pts := _line(r[3], 9.0, i * 7 + 2)
			for k in pts.size() - 1:
				var w := lerpf(r[1], r[2], pow(float(k) / pts.size(), 1.4)) * 0.72
				var c: Color = tone.bank if pass_ == 0 else (tone.stream as Color).lerp(tone.river, clampf(w / 9.0, 0.0, 1.0))
				draw_line(pts[k], pts[k + 1], c, w + (3.0 if pass_ == 0 else 0.0), true)
				if pass_ == 1 and w > 2.5:
					draw_circle(pts[k + 1], w * 0.5, c)
	_dashed(_line(m.border), tone.border, 2.0, 10.0)
	for r: Array in m.rivers:
		var pts := _line(r[3], 9.0, m.rivers.find(r) * 7 + 2)
		if r[2] < 4.0:
			continue
		var k := int(pts.size() * 0.42)
		var d := pts[mini(k + 6, pts.size() - 1)] - pts[k]
		draw_set_transform(pts[k], wrapf(d.angle(), -PI / 2, PI / 2))
		draw_string(font, Vector2(-20, -8), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.62, 0.78, 0.78, 0.75))
		draw_set_transform(Vector2.ZERO)
	for t: Array in m.towns:
		var p := to_px(Vector2(t[1], t[2]))
		draw_circle(p, 3.6, Color(0.05, 0.06, 0.03))
		draw_circle(p, 2.4, Color(bone, 0.85))
		var at := p + Vector2(8, 13) if t[3] > 0 else p + Vector2(-158, 13)
		draw_string_outline(font, at, t[0], HORIZONTAL_ALIGNMENT_LEFT if t[3] > 0 else HORIZONTAL_ALIGNMENT_RIGHT, 150 if t[3] < 0 else -1, 14, 4, Color(0.05, 0.07, 0.03, 0.8))
		draw_string(font, at, t[0], HORIZONTAL_ALIGNMENT_LEFT if t[3] > 0 else HORIZONTAL_ALIGNMENT_RIGHT, 150 if t[3] < 0 else -1, 14, Color(bone, 0.70))


func _dashed(pts: PackedVector2Array, c: Color, w: float, dash: float) -> void:
	var run := 0.0
	for i in pts.size() - 1:
		var len_ := pts[i].distance_to(pts[i + 1])
		var at := 0.0
		while at < len_:
			var on := fmod(run, dash * 2.0) < dash
			var step := minf(dash - fmod(run, dash), len_ - at)
			if step < 0.01:
				step = 0.01
			if on:
				draw_line(pts[i].lerp(pts[i + 1], at / len_), pts[i].lerp(pts[i + 1], (at + step) / len_), c, w, true)
			at += step
			run += step
