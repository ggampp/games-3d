class_name Amazonia
extends Control
## Mapa ilustrado da Amazônia: rios, fronteiras e cidades em longitude e latitude aproximadas.
## É desenhado uma vez em uma textura, usada na tela de missões e na mesa da base.

const WEST := -75.5
const NORTH := 6.0
const SCALE := 47.4 ## pixels por grau
const SIZE := Vector2(1600, 900)

## nome, largura na nascente e na foz, pontos
const RIVERS := [
	["Solimões", 4.0, 13.0, [-75.5, -4.6, -73.3, -3.8, -71.7, -3.5, -69.95, -4.25, -68.9, -3.45, -67.95, -3.1, -66.8, -2.75, -66.1, -2.5, -64.75, -3.3, -63.15, -4.05, -62.05, -3.85, -60.65, -3.3, -59.9, -3.13, -58.45, -3.15, -56.75, -2.62, -55.5, -1.92, -54.7, -2.4, -54.05, -2.0, -52.6, -1.5, -51.6, -1.3, -50.9, 0.0, -50.0, 0.7]],
	["Negro", 3.0, 11.0, [-68.0, 2.4, -67.2, 1.8, -66.9, 1.2, -67.3, 0.5, -67.1, -0.13, -65.9, -0.35, -65.0, -0.42, -63.9, -0.65, -62.9, -0.97, -61.9, -1.6, -61.0, -2.55, -60.3, -3.0, -59.95, -3.13]],
	["Uaupés", 2.0, 4.0, [-71.4, 1.6, -70.1, 1.1, -69.2, 0.6, -68.2, 0.1, -67.3, 0.0]],
	["Branco", 2.0, 5.0, [-64.2, 3.7, -62.5, 3.45, -61.0, 3.2, -60.6, 2.8, -61.1, 1.8, -61.7, 0.7, -61.6, -0.4, -61.85, -1.4]],
	["Japurá", 3.0, 6.0, [-73.9, 0.3, -72.0, -0.8, -70.6, -1.2, -69.4, -1.4, -68.1, -1.75, -66.9, -1.9, -65.6, -1.85, -64.85, -3.1]],
	["Içá", 2.0, 4.5, [-74.6, -0.4, -73.0, -2.0, -71.4, -2.4, -70.0, -2.75, -68.9, -3.0, -67.95, -3.1]],
	["Javari", 2.0, 4.0, [-73.9, -7.2, -73.2, -6.1, -72.9, -5.15, -72.0, -4.9, -71.2, -4.45, -70.0, -4.35]],
	["Itaquaí", 1.5, 2.5, [-71.2, -6.9, -70.9, -5.9, -70.4, -5.0, -70.15, -4.4]],
	["Juruá", 2.0, 5.5, [-72.9, -9.2, -72.7, -7.65, -71.3, -6.8, -69.9, -6.65, -68.25, -6.45, -67.2, -5.4, -66.9, -4.88, -66.2, -3.7, -65.8, -2.65]],
	["Purus", 2.0, 6.0, [-71.0, -10.3, -69.3, -8.85, -67.4, -8.75, -67.0, -7.7, -64.85, -7.25, -64.4, -6.55, -63.2, -5.6, -62.2, -4.7, -61.4, -3.7]],
	["Madeira", 3.5, 8.0, [-65.4, -13.0, -65.0, -11.9, -65.35, -10.8, -65.35, -9.7, -63.9, -8.75, -63.05, -7.5, -61.3, -5.8, -60.4, -5.1, -59.6, -4.4, -58.8, -3.35]],
	["Aripuanã", 1.5, 3.0, [-59.9, -11.0, -60.6, -9.2, -60.4, -7.2, -60.4, -5.15]],
	["Tapajós", 3.0, 9.0, [-55.4, -13.0, -55.6, -11.7, -56.4, -9.7, -57.3, -8.6, -58.1, -7.35, -57.75, -6.2, -56.6, -5.0, -56.0, -4.25, -55.3, -3.5, -54.8, -2.45]],
	["Juruena", 1.5, 3.0, [-58.9, -13.0, -58.4, -10.8, -58.2, -8.9, -58.1, -7.35]],
	["Xingu", 2.5, 8.0, [-53.4, -13.0, -52.6, -11.0, -52.2, -9.4, -52.0, -6.65, -52.6, -4.9, -52.2, -3.2, -51.7, -2.9, -52.2, -1.8]],
	["Araguaia", 2.0, 4.0, [-51.0, -13.0, -50.6, -11.2, -50.0, -9.2, -49.3, -8.2, -48.7, -5.4]],
	["Tocantins", 2.5, 8.0, [-48.4, -13.0, -48.3, -10.2, -47.5, -7.4, -47.5, -5.5, -49.1, -5.35, -49.7, -3.8, -49.4, -2.2, -48.7, -1.4]],
	["Trombetas", 1.5, 3.5, [-57.3, 1.2, -56.9, 0.2, -56.5, -0.9, -55.9, -1.8]],
	["Jari", 1.2, 2.5, [-54.4, 1.8, -53.4, 0.4, -52.6, -0.7, -52.1, -1.3]],
]
const COAST := [-51.0, 6.0, -51.6, 4.35, -50.9, 2.7, -50.0, 1.8, -50.0, 0.8, -50.7, 0.0, -50.4, -0.3, -48.6, -0.25, -47.9, -0.65, -46.3, -1.0, -44.7, -1.75, -44.2, -2.6, -43.0, -2.4, -41.6, -2.85]
## Fronteira do Brasil, do Oiapoque ao Guaporé.
const BORDER := [-51.6, 4.35, -52.6, 2.4, -54.1, 2.15, -54.7, 2.35, -56.0, 1.9, -57.3, 1.95, -58.8, 1.25, -59.7, 1.7, -59.95, 2.9, -59.55, 3.9, -60.1, 4.6, -60.2, 5.2, -60.75, 5.2, -61.0, 4.55, -62.7, 4.0, -64.0, 4.2, -64.7, 4.2, -64.1, 3.4, -63.4, 2.4, -64.1, 1.7, -65.4, 0.8, -66.3, 0.75, -66.85, 1.2, -67.3, 2.1, -67.9, 1.75, -69.8, 1.7, -69.85, 1.05, -69.2, 0.95, -69.2, 0.6, -70.0, 0.55, -70.05, -0.2, -69.5, -0.6, -69.45, -1.2, -69.95, -4.25, -71.2, -4.45, -72.0, -4.9, -72.9, -5.15, -73.2, -6.1, -73.95, -7.4, -73.0, -9.2, -72.2, -10.0, -70.7, -9.6, -70.6, -11.0, -68.6, -11.1, -66.7, -9.9, -65.35, -9.7, -65.35, -10.8, -65.1, -11.8, -64.0, -12.5, -62.0, -13.3]
## Divisas dos estados, simplificadas.
const STATES := [
	[-73.9, -7.3, -70.0, -8.4, -66.7, -9.9], [-66.7, -9.4, -64.2, -8.9, -62.9, -7.98, -61.6, -8.8], [-61.6, -8.8, -61.5, -10.9, -60.0, -11.1, -60.0, -13.0],
	[-61.6, -8.8, -58.4, -8.8, -58.1, -7.35, -56.1, -2.1, -58.8, 0.2, -58.9, 1.2], [-58.9, 0.2, -60.0, -0.7, -61.5, -1.4, -62.5, -0.8, -62.6, 2.0, -64.0, 1.9],
	[-58.1, -7.35, -57.6, -8.8, -56.6, -9.4, -50.2, -9.85], [-54.7, 2.3, -53.1, 0.4, -52.0, -1.1], [-50.2, -9.85, -48.5, -5.3, -47.5, -5.4, -46.2, -1.0],
]
## nome, lon, lat, de que lado fica o nome
const TOWNS := [
	["Manaus", -60.02, -3.1, 1], ["Belém", -48.5, -1.45, -1], ["Santarém", -54.7, -2.44, 1], ["Tabatinga", -69.94, -4.24, 1], ["São Gabriel da Cachoeira", -67.08, -0.13, 1],
	["Porto Velho", -63.9, -8.76, 1], ["Boa Vista", -60.67, 2.82, 1], ["Rio Branco", -67.81, -9.97, 1], ["Tefé", -64.71, -3.36, 1], ["Humaitá", -63.02, -7.51, 1],
	["Itaituba", -55.98, -4.27, 1], ["Macapá", -51.06, 0.03, -1], ["Altamira", -52.2, -3.2, 1], ["Eirunepé", -69.87, -6.66, 1], ["Parintins", -56.74, -2.63, 1], ["Barcelos", -62.92, -0.97, -1],
]
const LANDS := [["COLÔMBIA", -72.0, 3.1], ["VENEZUELA", -65.6, 4.9], ["PERU", -74.4, -8.6], ["BOLÍVIA", -67.4, -12.0], ["AMAZONAS", -65.2, -5.3], ["PARÁ", -53.4, -5.6], ["RORAIMA", -61.9, 1.5], ["ACRE", -70.6, -8.95], ["RONDÔNIA", -62.8, -10.9], ["MATO GROSSO", -55.4, -11.1], ["AMAPÁ", -51.9, 1.6]]

static var _vp: SubViewport
var font: SystemFont


static func to_px(lonlat: Vector2) -> Vector2:
	return Vector2(lonlat.x - WEST, NORTH - lonlat.y) * SCALE


## A textura do mapa; a primeira chamada a desenha.
static func picture(owner_: Node) -> Texture2D:
	if _vp == null or not is_instance_valid(_vp):
		_vp = SubViewport.new()
		_vp.size = Vector2i(SIZE)
		_vp.disable_3d = true
		_vp.msaa_2d = Viewport.MSAA_4X
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var c := Amazonia.new()
		c.size = SIZE
		_vp.add_child(c)
		owner_.get_tree().root.add_child.call_deferred(_vp)
	return _vp.get_texture()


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
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.085, 0.105, 0.065))
	# Brasil, um pouco mais claro que os vizinhos
	var land := _line(BORDER)
	land.append_array([to_px(Vector2(-60.4, -13.6)), Vector2(SIZE.x, SIZE.y), Vector2(SIZE.x, to_px(Vector2(0, -2.85)).y)])
	var shore := _line(COAST)
	for i in range(shore.size() - 1, -1, -1):
		if shore[i].y > land[0].y:
			land.append(shore[i])
	draw_colored_polygon(land, Color(0.125, 0.165, 0.085))
	# copa da mata: manchas que quebram o verde chapado
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	for i in 9000:
		var p := Vector2(dice.randf() * SIZE.x, dice.randf() * SIZE.y)
		var v := noise.get_noise_2d(p.x, p.y)
		draw_circle(p, dice.randf_range(1.5, 4.5), Color(0.24, 0.31, 0.13, 0.13) if v > dice.randf_range(-0.3, 0.3) else Color(0.02, 0.04, 0.02, 0.13))
	var sea := _line(COAST, -1.0)
	sea.append_array([Vector2(SIZE.x, to_px(Vector2(0, -2.85)).y), Vector2(SIZE.x, 0)])
	draw_colored_polygon(sea, Color(0.045, 0.085, 0.105))
	draw_polyline(shore, Color(0.30, 0.42, 0.42), 2.0, true)
	# quadriculado de graus
	for lon in range(-75, -41, 5):
		var x := to_px(Vector2(lon, 0)).x
		draw_line(Vector2(x, 0), Vector2(x, SIZE.y), Color(0.93, 0.90, 0.80, 0.07), 1.0)
		draw_string(font, Vector2(x + 4, SIZE.y - 8), "%d° O" % -lon, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.93, 0.90, 0.80, 0.35))
	for lat in range(-10, 6, 5):
		var y := to_px(Vector2(0, lat)).y
		draw_line(Vector2(0, y), Vector2(SIZE.x, y), Color(0.93, 0.90, 0.80, 0.16 if lat == 0 else 0.07), 1.0)
		draw_string(font, Vector2(6, y - 4), "Equador" if lat == 0 else "%d° %s" % [absi(lat), "N" if lat > 0 else "S"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.93, 0.90, 0.80, 0.35))
	for s: Array in STATES:
		_dashed(_line(s, -1.0), Color(0.93, 0.90, 0.80, 0.20), 1.2, 7.0)
	for l: Array in LANDS:
		var foreign: bool = l[0] in ["COLÔMBIA", "VENEZUELA", "PERU", "BOLÍVIA"]
		draw_string(font, to_px(Vector2(l[1], l[2])) - Vector2(100, 0), l[0], HORIZONTAL_ALIGNMENT_CENTER, 200, 17 if foreign else 20, Color(0.93, 0.90, 0.80, 0.20 if foreign else 0.26))
	for pass_ in 2: # margem escura por baixo, água por cima
		for i in RIVERS.size():
			var r: Array = RIVERS[i]
			var pts := _line(r[3], 9.0, i * 7 + 2)
			for k in pts.size() - 1:
				var w := lerpf(r[1], r[2], pow(float(k) / pts.size(), 1.4)) * 0.72
				var c := Color(0.03, 0.05, 0.035, 0.75) if pass_ == 0 else Color(0.27, 0.45, 0.47).lerp(Color(0.40, 0.58, 0.57), clampf(w / 9.0, 0.0, 1.0))
				draw_line(pts[k], pts[k + 1], c, w + (3.0 if pass_ == 0 else 0.0), true)
				if pass_ == 1 and w > 2.5:
					draw_circle(pts[k + 1], w * 0.5, c)
	_dashed(_line(BORDER), Color(0.94, 0.66, 0.13, 0.55), 2.0, 10.0)
	for r: Array in RIVERS:
		var pts := _line(r[3], 9.0, RIVERS.find(r) * 7 + 2)
		if r[2] < 4.0:
			continue
		var k := int(pts.size() * 0.42)
		var d := pts[mini(k + 6, pts.size() - 1)] - pts[k]
		draw_set_transform(pts[k], wrapf(d.angle(), -PI / 2, PI / 2))
		draw_string(font, Vector2(-20, -8), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.62, 0.78, 0.78, 0.75))
		draw_set_transform(Vector2.ZERO)
	for t: Array in TOWNS:
		var p := to_px(Vector2(t[1], t[2]))
		draw_circle(p, 3.6, Color(0.05, 0.06, 0.03))
		draw_circle(p, 2.4, Color(0.93, 0.90, 0.80, 0.85))
		var at := p + Vector2(8, 13) if t[3] > 0 else p + Vector2(-158, 13)
		draw_string_outline(font, at, t[0], HORIZONTAL_ALIGNMENT_LEFT if t[3] > 0 else HORIZONTAL_ALIGNMENT_RIGHT, 150 if t[3] < 0 else -1, 14, 4, Color(0.05, 0.07, 0.03, 0.8))
		draw_string(font, at, t[0], HORIZONTAL_ALIGNMENT_LEFT if t[3] > 0 else HORIZONTAL_ALIGNMENT_RIGHT, 150 if t[3] < 0 else -1, 14, Color(0.93, 0.90, 0.80, 0.70))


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
