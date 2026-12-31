class_name FieldMap
extends Control
## Mapa do lugar da missão: o minimapa no canto da tela e a carta inteira na tecla M.
## O fundo (relevo, rio, árvores, rastros e ponte) é desenhado uma vez em uma textura, e refeito
## quando o acampamento é localizado; por cima vai o que se mexe. Só aparece o que a equipe sabe:
## o acampamento depois de achado, e inimigos marcados pela Batedora ou em combate.

const TALL := 320.0 ## quantos metros de norte a sul cabem na carta; mapa maior que isso é mostrado por trechos
const MINI_R := 112.0 ## raio do minimapa, em pixels
const MINI_M := 46.0 ## e quantos metros ele alcança
const DOUBT := 38.0 ## raio da área provável, enquanto o acampamento não é achado

static var show_mini := true
static var M := 5.0 ## pixels por metro na textura; menos no mapa comprido
static var LAND := Rect2(-90, -130, 180, 260) ## o que a textura cobre, em metros
static var PAGE := Rect2(-70, -110, 140, 220) ## o que a carta mostra
static var _vp: SubViewport
static var _for := "" ## de que mundo e com que saber a textura foi desenhada

var known := false


static func found() -> bool:
	return Game.phase != Game.Phase.LOCATE or not Game.allies.is_empty() # o posto amigo se sabe onde fica


## A textura do lugar; refaz se mudou o mundo ou o que se sabe dele.
static func picture() -> Texture2D:
	var key := "%d %s" % [Game.world.get_instance_id(), found()]
	if key != _for or _vp == null or not is_instance_valid(_vp):
		if _vp and is_instance_valid(_vp):
			_vp.queue_free()
		_for = key
		LAND = World.land()
		M = 5.0 if LAND.size.y <= 400.0 else 3.0
		_vp = SubViewport.new()
		_vp.size = Vector2i(LAND.size * M)
		_vp.disable_3d = true
		_vp.msaa_2d = Viewport.MSAA_4X
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var tone: Dictionary = Themes.now.map_colors
		var ground := ColorRect.new()
		ground.size = _vp.size
		var skin := ShaderMaterial.new()
		skin.shader = load("res://shaders/mapa.gdshader")
		for v: Array in [["altura", Relief.texture()], ["grade", Vector2(Relief.NX, Relief.NZ)], ["nivel", Relief.WATER], ["mata", (tone.land as Color).lightened(0.10)],
				["clara", Color(tone.light, 1.0).lightened(0.12)], ["agua", tone.river], ["margem", tone.bank], ["neve", float(World.CLIMAS[Game.world.clima].get("snow", 0.0))]]:
			skin.set_shader_parameter(v[0], v[1])
		ground.material = skin
		_vp.add_child(ground)
		var over := FieldMap.new()
		over.known = found()
		over.size = _vp.size
		_vp.add_child(over)
		Game.world.add_child(_vp)
	return _vp.get_texture()


## Centro da área provável: perto do acampamento, mas não nele.
static func guess() -> Vector3:
	var a := float(hash(World.mission.get("id", "")) % 628) * 0.01
	return World.CAMP + Vector3(cos(a), 0, sin(a)) * 12.0


static func _px(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - LAND.position) * M


# --- o fundo ------------------------------------------------------------------------------

func _draw() -> void:
	var tone: Dictionary = Themes.now.map_colors
	var bone := Themes.color("bone")
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var clear: Array = [[World.START, World.START_R], [World.EXTRACTION, World.EXTRACTION_R]]
	if known:
		clear.append([World.CAMP, World.CAMP_R])
	for c: Array in clear:
		draw_circle(_px(c[0]), float(c[1]) * M, Color(0.40, 0.36, 0.24, 0.45))
	for line: Array in World.ROADS: # estrada de terra: traço cheio
		var pts := PackedVector2Array(line.map(func(p: Vector2) -> Vector2: return _px(Vector3(p.x, 0, p.y))))
		draw_polyline(pts, Color(0.16, 0.12, 0.07, 0.8), 2.6 * M, true)
		draw_polyline(pts, Color(0.70, 0.58, 0.38), 1.7 * M, true)
	for i in World.PATHS.size(): # o rastro que sai do acampamento só se conhece depois
		if i < 2 or known:
			_trail(World.PATHS[i])
	# copas
	var spots: Array[Vector2] = []
	for r: Dictionary in Game.world.breaks.recs:
		if r.kind in ["arvore", "bambu"]:
			spots.append(_px(r.pos))
	if not known: # a clareira do acampamento não aparece vazia
		for i in 70:
			var a := dice.randf() * TAU
			spots.append(_px(World.CAMP + Vector3(cos(a), 0, sin(a)) * World.CAMP_R * sqrt(dice.randf())))
	var leaf := (tone.land as Color).lightened(0.05)
	for p in spots:
		draw_circle(p + Vector2(2, 3), dice.randf_range(7.0, 11.0), Color(0, 0, 0, 0.16))
	for p in spots:
		var r := dice.randf_range(6.0, 10.0)
		draw_circle(p, r, Color(leaf.darkened(dice.randf_range(0.0, 0.35)), 0.85))
		draw_circle(p - Vector2(r, r) * 0.25, r * 0.55, Color(Color(tone.light, 1.0), 0.35))
	# pontes
	var a := _px(Vector3(World.BRIDGE_X, 0, World.BANK_N - 1.0))
	var b := _px(Vector3(World.BRIDGE_X, 0, World.BANK_S + 1.0))
	draw_line(a, b, Color(0.10, 0.08, 0.05), 17.0)
	draw_line(a, b, Color(0.62, 0.50, 0.33), 12.0)
	for i in 14:
		var y := lerpf(a.y, b.y, i / 13.0)
		draw_line(Vector2(a.x - 6, y), Vector2(a.x + 6, y), Color(0.25, 0.19, 0.12), 1.0)
	if known:
		_camp()
	# quadrícula de 20 em 20 metros
	for x in range(int(LAND.position.x) + 10, int(LAND.end.x), 20):
		draw_line(_px(Vector3(x, 0, LAND.position.y)), _px(Vector3(x, 0, LAND.end.y)), Color(bone, 0.07), 1.0)
	for z in range(int(LAND.position.y) + 10, int(LAND.end.y), 20):
		draw_line(_px(Vector3(LAND.position.x, 0, z)), _px(Vector3(LAND.end.x, 0, z)), Color(bone, 0.07), 1.0)


func _trail(line: Array) -> void:
	var middle := guess()
	var run := 0.0
	for i in line.size() - 1:
		var from: Vector2 = line[i]
		var to: Vector2 = line[i + 1]
		var n := int(from.distance_to(to) / 0.5)
		for k in n:
			var p := from.lerp(to, float(k) / n)
			run += 0.5
			if fmod(run, 3.0) > 1.9 or not known and p.distance_to(Vector2(middle.x, middle.z)) < DOUBT:
				continue
			draw_line(_px(Vector3(p.x, 0, p.y)), _px(Vector3(p.x, 0, p.y) + Vector3(to.x - from.x, 0, to.y - from.y).normalized() * 0.6), Color(0.86, 0.74, 0.50, 0.75), 5.0)


## Cor do telhado de cada construção, na carta.
const ROOFS := {"barraco_lona": Color(0.22, 0.38, 0.62), "cantina": Color(0.72, 0.42, 0.20), "tenda_lab": Color(0.82, 0.82, 0.76), "barraco_tabua": Color(0.56, 0.48, 0.42), "serraria": Color(0.56, 0.48, 0.42),
	"rede_camuflada": Color(0.34, 0.42, 0.24), "secador": Color(0.34, 0.42, 0.24), "estrado": Color(0.34, 0.42, 0.24), "mudas": Color(0.34, 0.42, 0.24), "poca": Color(0.66, 0.50, 0.28), "monomotor": Color(0.86, 0.86, 0.82), "poco": Color(0.2, 0.2, 0.2)}


func _camp() -> void:
	var cloth := Color(0.70, 0.64, 0.46)
	var block := func(at: Vector3, size_: Vector2, yaw: float, c: Color) -> void:
		draw_set_transform(_px(at), -yaw)
		draw_rect(Rect2(-size_ * M * 0.5 + Vector2(3, 4), size_ * M), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(-size_ * M * 0.5, size_ * M), c)
		draw_line(Vector2(0, -size_.y * M * 0.5), Vector2(0, size_.y * M * 0.5), c.darkened(0.3), 1.5)
		draw_set_transform(Vector2.ZERO)
	var site: Dictionary = World.site
	for o: Array in site.get("objetos", []) + site.get("alvos", []): # só o que é grande o bastante para se ver do alto
		var half := Campo.reach(o[0]) if Campo.has(o[0]) else Vector3(2.2, 2, 2.4)
		if half.x * half.z > 1.6:
			var tint: Color = ROOFS.get(o[0], cloth.darkened(0.25))
			block.call(World.in_camp(Vector2(o[1], o[2])), Vector2(half.x, half.z) * 1.7, World.turned(o[3]), tint)
	for t: Array in site.get("tents", []):
		block.call(World.in_camp(Vector2(t[0], t[1])), Vector2(4.6, 5.2), World.turned(t[2]), cloth.darkened(0.15))
	if site.has("command"):
		block.call(World.in_camp(site.command), Vector2(6.6, 6.6), World.turned(0.0), cloth.lightened(0.15))
	for s: Array in site.get("sandbags", []):
		block.call(World.in_camp(Vector2(s[0], s[1])), Vector2(3.9, 0.9), World.turned(s[2]), Color(0.52, 0.47, 0.34))
	draw_circle(_px(World.in_camp(site.fire)), 5.0, Color(0.95, 0.55, 0.18))


# --- por cima: o que se mexe ----------------------------------------------------------------

## `to` leva um ponto do mundo à tela, `turn` é quanto o mapa está girado e `k`, o tamanho dos sinais.
static func _cross(hud: Hud, p: Vector2, k: float) -> void:
	hud.draw_circle(p, 9.0 * k, Color(0, 0, 0, 0.8))
	hud.draw_circle(p, 7.5 * k, Hud.FALLEN)
	hud.draw_rect(Rect2(p - Vector2(1.5, 5.0) * k, Vector2(3.0, 10.0) * k), Color.WHITE)
	hud.draw_rect(Rect2(p - Vector2(5.0, 1.5) * k, Vector2(10.0, 3.0) * k), Color.WHITE)


static func _marks(hud: Hud, to: Callable, turn: float, k: float, inside: Callable) -> void:
	var bone := Hud.BONE
	var amber := Hud.AMBER
	var sign_ := func(world_pos: Vector3, c: Color, r: float) -> void:
		var p: Vector2 = to.call(world_pos)
		if inside.call(p):
			hud.draw_circle(p, r + 1.5, Color(0, 0, 0, 0.7))
			hud.draw_circle(p, r, c)
	for v in Game.vehicles:
		if v.hostile() or v.seats.any(func(s: Soldier) -> bool: return s in Game.squad and s.mount == v) or not found() and Game.flat_dist(v.global_position, World.START) > 40.0:
			continue
		var p: Vector2 = to.call(v.global_position)
		if inside.call(p):
			var f := Vector2.UP.rotated(-v._yaw - turn) * 6.0 * k
			hud.draw_line(p - f * 1.25, p + f * 1.25, Color(0, 0, 0, 0.75), 8.5 * k)
			hud.draw_line(p - f, p + f, Color(0.56, 0.74, 0.78), 5.0 * k)
	for d in Game.depots:
		if found() and not d.burnt:
			sign_.call(d.pos, Color(0.92, 0.42, 0.16), 4.0 * k)
	for t in Game.tasks:
		if found() and not t.done:
			sign_.call(t.pos, amber, 4.0 * k)
	for d in Game.ammo_drops: # munição que os inimigos largaram
		var p: Vector2 = to.call(d.global_position)
		if inside.call(p):
			hud.draw_rect(Rect2(p - Vector2(3.5, 5.0) * k, Vector2(7.0, 10.0) * k), Color(0, 0, 0, 0.75))
			hud.draw_rect(Rect2(p - Vector2(2.0, 3.5) * k, Vector2(4.0, 7.0) * k), Color(1.0, 0.82, 0.32))
	for a in Game.allies:
		if not a.dead:
			_arrow(hud, to.call(a.global_position), -a.rotation.y - turn, 6.0 * k, Color(0.45, 0.82, 0.62) if a.active() else Color(1.0, 0.55, 0.25), inside)
	for e in Game.enemies: # só quem foi marcado ou já está atirando
		if not e.dead and (e.marked > 0.0 or e.state == Enemy.State.COMBAT and Game.flat_dist(e.global_position, Game.player.global_position) < 70.0):
			_arrow(hud, to.call(e.global_position), -e.rotation.y - turn, 6.5 * k, Hud.RED, inside)
	var ship := Game.heli
	if ship and is_instance_valid(ship):
		var p: Vector2 = to.call(ship.global_position)
		if inside.call(p):
			for i in 2:
				var arm := Vector2.RIGHT.rotated(ship._rotor.rotation.y + i * PI * 0.5) * 11.0 * k
				hud.draw_line(p - arm, p + arm, Color(bone, 0.8), 2.0)
			hud.draw_circle(p, 4.5 * k, bone)
	var kept := Game.world.hostage
	if kept and not kept.dead and found():
		sign_.call(kept.global_position, Color(0.45, 0.82, 0.62), 5.0 * k)
	for i in 3:
		var o := Game.squad[i]
		if o == Game.player or o.dead:
			continue
		var p: Vector2 = to.call(o.global_position)
		if o.downed: # cruz branca em disco vermelho; no minimapa, fica na borda se estiver longe
			var me: Vector2 = to.call(Game.player.global_position)
			for step in 40:
				if inside.call(p):
					break
				p = p.lerp(me, 0.06)
			_cross(hud, p, k)
			continue
		if inside.call(p):
			_arrow(hud, p, -o.global_rotation.y - turn, 7.5 * k, Color(0.72, 0.80, 0.42) if o.active() else Hud.RED, inside)
			if k > 1.1 and Game.squad.all(func(x: Operative) -> bool: return x == o or Game.flat_dist(x.global_position, o.global_position) > 7.0): # juntos, os nomes se cobririam
				hud._text(hud.bold, p + Vector2(11, -7), o.info.name, 19, bone)
	_arrow(hud, to.call(Game.player.global_position), -Game.camera.yaw - turn, 10.0 * k, amber, inside)


static func _arrow(hud: Hud, p: Vector2, a: float, r: float, c: Color, inside: Callable) -> void:
	if not inside.call(p):
		return
	var pts := PackedVector2Array()
	for v: Vector2 in [Vector2(0, -1), Vector2(0.72, 0.8), Vector2(0, 0.42), Vector2(-0.72, 0.8)]:
		pts.append(p + v.rotated(a) * r)
	hud.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0, 0, 0, 0.85), 4.0, true)
	hud.draw_colored_polygon(pts, c)


static func _diamond(hud: Hud, p: Vector2, r: float) -> void:
	for v: Array in [[r + 2.5, Color(0, 0, 0, 0.8)], [r, Hud.AMBER]]:
		hud.draw_colored_polygon([p + Vector2(0, -v[0]), p + Vector2(v[0] * 0.8, 0), p + Vector2(0, v[0]), p + Vector2(-v[0] * 0.8, 0)], v[1])


static func _dashes(hud: Hud, c: Vector2, r: float, color: Color, inside: Callable) -> void:
	for i in 36:
		var a := i * TAU / 36.0
		if inside.call(c + Vector2.from_angle(a) * r):
			hud.draw_arc(c, r, a, a + TAU / 72.0, 3, Color(0, 0, 0, 0.55 * color.a), 5.0, true)
			hud.draw_arc(c, r, a, a + TAU / 72.0, 3, color, 2.0, true)


## Minimapa: redondo, com a frente da câmera para cima. Fora dele, o objetivo fica na borda.
static func mini(hud: Hud) -> void:
	if not show_mini or Game.world == null or Relief.grid.is_empty():
		return
	var c := Vector2(hud.size.x - MINI_R - 34.0 - Toque.inset.y, MINI_R + 30.0)
	var k := MINI_R / MINI_M
	var turn := -Game.camera.yaw
	var me := Game.player.global_position
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var v := Vector2.from_angle(i * TAU / 48.0)
		pts.append(c + v * MINI_R)
		uvs.append((Vector2(me.x, me.z) + v.rotated(turn) * MINI_M - LAND.position) / LAND.size)
	hud.draw_circle(c, MINI_R + 4.0, Color(Hud.SHADE, 0.85))
	hud.draw_colored_polygon(pts, Color.WHITE, uvs, picture())
	var to := func(p: Vector3) -> Vector2: return c + Vector2(p.x - me.x, p.z - me.z).rotated(-turn) * k
	var inside := func(p: Vector2) -> bool: return p.distance_to(c) < MINI_R - 4.0
	if found():
		_goal_ring(hud, to, k, inside)
	else:
		_dashes(hud, to.call(guess()), DOUBT * k, Hud.AMBER, inside)
	_marks(hud, to, turn, 1.0, inside)
	hud.draw_arc(c, MINI_R + 2.5, 0, TAU, 64, Color(0.05, 0.07, 0.045), 7.0, true) # aro de aço, com o fio gasto
	hud.draw_arc(c, MINI_R + 5.5, 0, TAU, 64, Color(Hud.AMBER, 0.55), 1.5, true)
	var north := c + Vector2.UP.rotated(-turn) * (MINI_R + 2.0)
	hud.draw_circle(north, 11.0, Color(Hud.SHADE, 0.95))
	hud._text(hud.bold, north + Vector2(-20, 7), "N", 19, Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, 40)
	var goal: Vector2 = to.call(Game.objective_pos() if found() else guess())
	if found() or goal.distance_to(c) > MINI_R:
		_diamond(hud, c + (goal - c).limit_length(MINI_R), 8.0)
	if Controls.touching(): # tocar nele abre a carta
		Toque.spot(Rect2(c - Vector2.ONE * MINI_R, Vector2.ONE * MINI_R * 2.0), "map")
		return
	MenuSkin.key(hud, c + Vector2(-46 if not Controls.pad else -58, MINI_R + 34), Controls.hint("M", "View"), "Mapa")


static func _goal_ring(hud: Hud, to: Callable, k: float, inside: Callable) -> void:
	if Game.phase == Game.Phase.EXTRACT:
		_dashes(hud, to.call(World.EXTRACTION), World.EXTRACTION_R * k, Hud.AMBER, inside)


## A carta inteira, com o norte para cima, e ao lado o que fazer e a legenda. O jogo fica parado.
static func full(hud: Hud) -> void:
	var size_ := hud.size
	hud.draw_rect(Rect2(Vector2.ZERO, size_), Color(Hud.SHADE, 0.88))
	MenuSkin.leaves(hud)
	var whole := Rect2(-World.HALF_X, World.NORTH, World.HALF_X * 2.0, World.SOUTH - World.NORTH)
	PAGE = whole
	if whole.size.y > TALL: # mapa comprido: o trecho em volta de quem joga
		PAGE.size.y = TALL
		PAGE.position.y = clampf(Game.player.global_position.z - TALL * 0.5, whole.position.y, whole.end.y - TALL)
	var k := (size_.y - 96.0) / PAGE.size.y
	var page := Rect2(Vector2(size_.x - PAGE.size.x * k - 150.0, 48.0), PAGE.size * k)
	MenuSkin.panel(hud, page.grow_individual(60, 38, 88, 38), true) # a carta presa em uma chapa
	hud.draw_texture_rect_region(picture(), page, Rect2((PAGE.position - LAND.position) * M, PAGE.size * M))
	var to := func(p: Vector3) -> Vector2: return page.position + (Vector2(p.x, p.z) - PAGE.position) * k
	var inside := func(p: Vector2) -> bool: return page.has_point(p)
	var note := func(at: Vector3, text: String, down: float) -> void:
		var p: Vector2 = to.call(at)
		var x := clampf(p.x - 110.0, page.position.x + 4.0, page.end.x - 224.0)
		hud.draw_string_outline(hud.font, Vector2(x, p.y + down), text, HORIZONTAL_ALIGNMENT_CENTER, 220, 21, 5, Color(0, 0, 0, 0.7))
		hud.draw_string(hud.font, Vector2(x, p.y + down), text, HORIZONTAL_ALIGNMENT_CENTER, 220, 21, Hud.BONE)
	note.call(World.START, "Chegada", World.START_R * k + 4.0)
	note.call(Vector3(World.BRIDGE_X, 0, 10), "Ponte", 36.0)
	_dashes(hud, to.call(World.EXTRACTION), World.EXTRACTION_R * k, Hud.AMBER if Game.phase == Game.Phase.EXTRACT else Color(Hud.BONE, 0.7), inside)
	note.call(World.EXTRACTION, "Extração", World.EXTRACTION_R * k + 20.0)
	if found():
		note.call(World.CAMP, "Acampamento", World.CAMP_R * k + 16.0)
	else:
		_dashes(hud, to.call(guess()), DOUBT * k, Hud.AMBER, inside)
		note.call(guess(), "Área provável", 0.0)
		note.call(guess(), "do acampamento", 22.0)
	_marks(hud, to, 0.0, 1.35, inside)
	if found():
		_diamond(hud, to.call(Game.objective_pos()), 11.0)
	hud.draw_rect(page, Color(Hud.AMBER, 0.55), false, 3.0)
	for i in int(PAGE.size.x / 20.0): # quadrícula: letras de oeste a leste, números de norte a sul
		hud._text(hud.font, Vector2(page.position.x + (i * 20.0 + 10.0) * k - 20.0, page.position.y - 12.0), "ABCDEFGHIJKLMNOP"[i], 18, Hud.DIM, HORIZONTAL_ALIGNMENT_CENTER, 40)
	for i in int(whole.size.y / 20.0):
		var y := page.position.y + (whole.position.y - PAGE.position.y + i * 20.0 + 10.0) * k
		if y > page.position.y + 4.0 and y < page.end.y - 4.0:
			hud._text(hud.font, Vector2(page.position.x - 46.0, y + 6.0), str(i + 1), 18, Hud.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 36)
	if whole.size.y > TALL:
		_strip(hud, whole, Rect2(page.position.x - 60.0 - (size_.y - 96.0) * whole.size.x / whole.size.y, 48.0, (size_.y - 96.0) * whole.size.x / whole.size.y, size_.y - 96.0))
	var foot := Vector2(page.end.x + 24.0, page.end.y - 4.0)
	hud.draw_line(foot + Vector2(0, -20.0 * k), foot, Hud.BONE, 3.0)
	hud._text(hud.font, foot + Vector2(12, -10.0 * k + 6.0), "20 m", 18, Hud.DIM)
	hud._text(hud.bold, Vector2(page.end.x + 22.0, page.position.y + 62.0), "N", 30, Hud.BONE)
	hud.draw_colored_polygon([Vector2(page.end.x + 30, page.position.y), Vector2(page.end.x + 39, page.position.y + 30), Vector2(page.end.x + 30, page.position.y + 23), Vector2(page.end.x + 21, page.position.y + 30)], Hud.BONE)
	_side(hud, page.position.x - 150.0)


## O mapa comprido inteiro, em uma tira ao lado da carta, com o trecho que ela mostra.
static func _strip(hud: Hud, whole: Rect2, at: Rect2) -> void:
	hud.draw_texture_rect_region(picture(), at, Rect2((whole.position - LAND.position) * M, whole.size * M))
	hud.draw_rect(at, Color(Hud.SHADE, 0.35))
	var k := at.size.y / whole.size.y
	var to := func(p: Vector3) -> Vector2: return at.position + (Vector2(p.x, p.z) - whole.position) * k
	hud.draw_rect(Rect2(at.position + (PAGE.position - whole.position) * k, PAGE.size * k), Hud.AMBER, false, 2.0)
	hud.draw_rect(at, Color(Hud.BONE, 0.45), false, 2.0)
	for o in Game.squad:
		if not o.dead:
			hud.draw_circle(to.call(o.global_position), 4.0 if o == Game.player else 3.0, Hud.BONE if o == Game.player else Color(Hud.BONE, 0.6))
	hud.draw_arc(to.call(World.START), World.START_R * k + 3.0, 0, TAU, 16, Color(Hud.BONE, 0.7), 1.5, true)
	hud.draw_arc(to.call(World.EXTRACTION), World.EXTRACTION_R * k + 3.0, 0, TAU, 16, Hud.AMBER, 1.5, true)


static func _side(hud: Hud, right: float) -> void:
	var x := 80.0
	var m: Dictionary = World.mission
	hud.draw_multiline_string(hud.bold, Vector2(x, 112), m.get("name", ""), HORIZONTAL_ALIGNMENT_LEFT, right - x, 62, 2, Hud.BONE)
	var y := 112.0 + hud.bold.get_multiline_string_size(m.get("name", ""), HORIZONTAL_ALIGNMENT_LEFT, right - x, 62, 2).y - 14.0
	hud._text(hud.font, Vector2(x, y), "%s.  %s" % [m.get("place", ""), m.get("when", "")], 25, Hud.DIM)
	y += 66.0
	hud._text(hud.bold, Vector2(x, y), Game.objective_text(), 34, Hud.AMBER, HORIZONTAL_ALIGNMENT_LEFT, right - x)
	var hint: String = Game.way_hint() if not found() else "A %d m de você." % roundi(Game.flat_dist(Game.objective_pos(), Game.player.global_position))
	hud.draw_multiline_string(hud.font, Vector2(x, y + 36), hint, HORIZONTAL_ALIGNMENT_LEFT, right - x, 25, 4, Hud.BONE)
	y += 170.0
	var all := func(_p: Vector2) -> bool: return true
	var rows := ["Você", "Equipe", "Inimigo marcado ou em combate", "Objetivo", "Veículo", "Helicóptero", "Rastro", "Curva de nível, a cada metro", "Munição caída", "Companheiro caído"]
	if World.ROADS:
		rows.append("Estrada de terra")
	for i in rows.size():
		var p := Vector2(x + 14, y + i * 38)
		match i:
			0: _arrow(hud, p, 0.0, 13.0, Hud.AMBER, all)
			1: _arrow(hud, p, 0.0, 10.0, Color(0.72, 0.80, 0.42), all)
			2: _arrow(hud, p, 0.0, 9.0, Hud.RED, all)
			3: _diamond(hud, p, 11.0)
			4: hud.draw_line(p - Vector2(0, 9), p + Vector2(0, 9), Color(0.56, 0.74, 0.78), 7.0)
			5:
				for a: float in [0.4, 0.4 + PI * 0.5]:
					hud.draw_line(p - Vector2.from_angle(a) * 13.0, p + Vector2.from_angle(a) * 13.0, Hud.BONE, 2.0)
				hud.draw_circle(p, 5.0, Hud.BONE)
			6: hud.draw_dashed_line(p - Vector2(14, 0), p + Vector2(14, 0), Color(0.86, 0.74, 0.50), 4.0, 7.0)
			7: hud.draw_arc(p + Vector2(0, 12), 16.0, PI * 1.15, PI * 1.85, 12, Color(0.55, 0.62, 0.38), 2.0, true)
			8:
				hud.draw_rect(Rect2(p - Vector2(5, 7), Vector2(10, 14)), Color(0, 0, 0, 0.75))
				hud.draw_rect(Rect2(p - Vector2(3, 5), Vector2(6, 10)), Color(1.0, 0.82, 0.32))
			9: _cross(hud, p, 1.3)
			10:
				hud.draw_line(p - Vector2(14, 0), p + Vector2(14, 0), Color(0.16, 0.12, 0.07), 9.0)
				hud.draw_line(p - Vector2(14, 0), p + Vector2(14, 0), Color(0.70, 0.58, 0.38), 6.0)
		hud._text(hud.font, p + Vector2(32, 7), rows[i], 24, Hud.BONE)
	MenuSkin.keys(hud, Vector2(x, hud.size.y - 50), [[Controls.hint("M", "B"), "Fechar"]] if Controls.pad else [["M", "Fechar"], ["N", "Esconder ou mostrar o minimapa"]])
