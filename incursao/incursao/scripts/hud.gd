class_name Hud
extends Control
## Toda a interface, desenhada em código.

const BONE := Color(0.93, 0.90, 0.80)
const AMBER := Color(0.94, 0.66, 0.13)
const RED := Color(0.86, 0.24, 0.15)
const INK := Color(0.055, 0.065, 0.04, 0.78)
const DIM := Color(0.93, 0.90, 0.80, 0.82)
const FACES := {"batedora": Rect2(0, 0, 160, 160), "lider": Rect2(160, 0, 160, 160), "pesado": Rect2(320, 0, 160, 160)} ## em art/retratos.webp
const HELP := [
	["W A S D", "Mover"], ["Shift / C", "Correr / agachar"], ["Mouse", "Mirar e atirar"], ["R", "Recarregar"], ["X", "Trocar de arma"],
	["1  2  3", "Trocar de personagem"], ["Q", "Habilidade do personagem"], ["E", "Interagir (segure)"],
	["F", "Líder: mandar avançar ou atacar"], ["G", "Equipe: seguir ou esperar"], ["F2", "Gramado: cheio, leve ou sem"], ["Esc", "Pausar"],
]

var main: Node
var art: Texture2D
var faces: Texture2D
var font: SystemFont
var bold: SystemFont
var messages: Array[Dictionary] = []
var icons := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	art = load("res://art/equipe.webp")
	faces = load("res://art/retratos.webp")
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial"])
	bold = font.duplicate()
	bold.font_weight = 700
	bold.font_stretch = 75
	Game.message.connect(func(text: String, secs: float) -> void:
		messages.append({"text": text, "left": secs})
		if messages.size() > 3:
			messages.pop_front())


func _process(delta: float) -> void:
	if not get_tree().paused:
		for m in messages:
			m.left -= delta
		messages = messages.filter(func(m: Dictionary) -> bool: return m.left > 0.0)
	queue_redraw()


func _text(f: Font, pos: Vector2, s: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(f, pos + Vector2(1, 2), s, align, width, px, Color(0, 0, 0, 0.55 * c.a))
	draw_string(f, pos, s, align, width, px, c)


func _center(f: Font, y: float, s: String, px: int, c: Color) -> void:
	_text(f, Vector2(0, y), s, px, c, HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw() -> void:
	match main.screen:
		0: _title()
		1: _play()
		2:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.02, 0.8))
			_text(bold, Vector2(120, 190), "Pausa", 84, BONE)
			_help(Vector2(120, 270))
			if Game.phase == Game.Phase.RANGE:
				_text(font, Vector2(120, size.y - 90), "Enter: continuar      B: arsenal      R: recomeçar o campo      T: voltar ao título      F10: sair", 24, AMBER)
			else:
				_text(font, Vector2(120, size.y - 90), "Enter: continuar      B: arsenal      R: reiniciar a missão      T: campo de tiro      F10: sair", 24, AMBER)
		3: _end()
		4: _arsenal()


func _cover_art() -> void:
	var ts := art.get_size()
	var k := maxf(size.x / ts.x, size.y / ts.y)
	draw_texture_rect(art, Rect2(Vector2((size.x - ts.x * k) * 0.5, (size.y - ts.y * k) * 0.12), ts * k), false)


func _title() -> void:
	_cover_art()
	var h := size.y
	var clear := Color(0.03, 0.04, 0.02, 0.0)
	var solid := Color(0.03, 0.04, 0.02, 0.96)
	draw_polygon([Vector2(0, h * 0.42), Vector2(size.x, h * 0.42), Vector2(size.x, h * 0.78), Vector2(0, h * 0.78)], [clear, clear, solid, solid])
	draw_rect(Rect2(0, h * 0.78, size.x, h * 0.22), solid)
	_text(bold, Vector2(72, h * 0.78), "Incursão", 150, BONE)
	_text(font, Vector2(80, h * 0.78 + 48), "Três operadores. Um acampamento escondido na mata.", 23, DIM)
	_text(bold, Vector2(80, h * 0.78 + 122), "Enter para começar", 36, AMBER)
	_text(bold, Vector2(80, h * 0.78 + 160), "B para escolher as armas      T para o campo de tiro", 24, BONE)
	for i in HELP.size():
		var p := Vector2(size.x - 860 + (i / 4) * 275, h * 0.78 + 26 + (i % 4) * 44)
		_text(bold, p, HELP[i][0], 20, AMBER)
		_text(font, p + Vector2(0, 19), HELP[i][1], 18, BONE)


func _help(at: Vector2) -> void:
	for i in HELP.size():
		var p := at + Vector2(0, i * 40)
		_text(bold, p, HELP[i][0], 26, AMBER)
		_text(font, p + Vector2(150, 0), HELP[i][1], 24, BONE)


func _end() -> void:
	_cover_art()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.02, 0.84))
	var y := size.y * 0.42
	_text(bold, Vector2(120, y), "Missão cumprida" if Game.victory else "Missão fracassada", 110, BONE if Game.victory else RED)
	_text(font, Vector2(126, y + 56), Game.end_text, 30, BONE)
	_text(font, Vector2(126, y + 110), "Tempo %d:%02d      Inimigos neutralizados: %d" % [int(Game.elapsed) / 60, int(Game.elapsed) % 60, Game.kills], 24, DIM)
	_text(bold, Vector2(126, y + 190), "Enter para jogar de novo", 34, AMBER)


func _play() -> void:
	var p := Game.player
	if p == null:
		return
	var shade := Color(0.03, 0.04, 0.02, 0.72)
	var none := Color(shade, 0.0)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 150), Vector2(0, 150)], [shade, shade, none, none])
	draw_polygon([Vector2(0, size.y - 190), Vector2(size.x, size.y - 190), size, Vector2(0, size.y)], [none, none, shade, shade])
	_damage(p)
	if Game.phase == Game.Phase.RANGE:
		_range(Game.world as ShootingRange)
	else:
		_objective()
	_squad()
	_weapon(p)
	_crosshair(p)
	_interaction(p)
	for i in messages.size():
		var m := messages[i]
		_center(font, size.y * 0.24 + i * 36, m.text, 27, Color(BONE, minf(1.0, m.left * 2.0)))


func _damage(p: Operative) -> void:
	var low := clampf(1.0 - p.hp / (p.max_hp * 0.5), 0.0, 1.0) * 0.35
	var a := maxf(low, 0.5 - p.hurt_ago)
	if a > 0.01:
		var c := Color(0.55, 0.06, 0.03, a)
		var n := Color(c, 0.0)
		var w := size.x * 0.16
		draw_polygon([Vector2.ZERO, Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y)], [c, n, n, c])
		draw_polygon([Vector2(size.x, 0), Vector2(size.x - w, 0), Vector2(size.x - w, size.y), size], [c, n, n, c])
	if p.hurt_ago < 1.5 and p.hurt_from != Vector3.INF:
		_arc_to(p.hurt_from, 150.0, Color(RED, 1.0 - p.hurt_ago / 1.5), 0.3, 7.0)
	# quem está quase percebendo a equipe
	for e in Game.enemies:
		if not e.dead and e.state != Enemy.State.COMBAT and e.detect > 0.12:
			_arc_to(e.global_position, 118.0, Color(AMBER, 0.35 + e.detect * 0.6), 0.06 + 0.2 * e.detect, 5.0)


func _arc_to(world_pos: Vector3, r: float, c: Color, half: float, w: float) -> void:
	var d := world_pos - Game.player.global_position
	var ang := atan2(d.x, -d.z) + Game.camera.yaw - PI * 0.5
	draw_arc(size * 0.5, r, ang - half, ang + half, 16, c, w, true)


func _objective() -> void:
	_text(bold, Vector2(40, 58), Game.objective_text(), 32, BONE)
	var sub := "%d m" % int(Game.flat_dist(Game.objective_pos(), Game.player.global_position))
	if Game.phase == Game.Phase.LOCATE:
		sub = "Siga o rastro no mato, para o norte. A Batedora descobre o acampamento de longe com Q."
	elif Game.phase == Game.Phase.EXTRACT and Game.in_extraction(Game.player):
		sub = "Helicóptero em %d s. Fique na clareira." % ceili(Game.extract_left)
	_text(font, Vector2(40, 88), sub, 21, DIM)
	if Game.alarm:
		_text(bold, Vector2(40, 124), "Alarme acionado", 24, RED)
	_compass()
	if Game.phase == Game.Phase.LOCATE or Game.phase == Game.Phase.ENDED:
		return
	var at := Game.objective_pos() + Vector3.UP * 2.6
	var cam := Game.camera.cam
	if not cam.is_position_behind(at):
		var s := cam.unproject_position(at)
		s = s.clamp(Vector2(50, 150), size - Vector2(50, 200))
		draw_colored_polygon([s + Vector2(0, -11), s + Vector2(9, 0), s + Vector2(0, 11), s + Vector2(-9, 0)], AMBER)
		_text(font, s + Vector2(-40, 32), sub if not Game.in_extraction(Game.player) else "", 18, BONE, HORIZONTAL_ALIGNMENT_CENTER, 80)


const RANGE_HELP := [["F", "Próximo objeto da mesa de testes"], ["G", "Distância da mesa de testes"], ["T", "Próxima arma (Shift volta)"], ["B", "Arsenal"], ["Enter", "Repor tudo e zerar"], ["Esc", "Pausa e sair"]]


## Campo de tiro: precisão da arma, último tiro, o que cada arma quebrou e as teclas.
func _range(f: ShootingRange) -> void:
	var w: Dictionary = Game.player.weapon
	_text(bold, Vector2(40, 58), "Campo de tiro", 32, BONE)
	var acc := "Atire para medir a precisão" if f.shots == 0 else "%s: %d de %d tiros no alvo (%d%%)" % [w.name, f.hits, f.shots, roundi(100.0 * f.hits / f.shots)]
	_text(font, Vector2(40, 90), acc, 21, DIM)
	var chosen: Dictionary = ShootingRange.OBJECTS[f.pick]
	_text(font, Vector2(40, 118), "Mesa de testes: %s a %d m" % [chosen.title, ShootingRange.DISTANCES[f.far]], 21, AMBER)
	var x := size.x - 440.0
	draw_rect(Rect2(x - 8, 24, 424, 184), INK)
	for i in RANGE_HELP.size():
		_text(bold, Vector2(x, 54 + i * 28), RANGE_HELP[i][0], 20, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, 60)
		_text(font, Vector2(x + 76, 54 + i * 28), RANGE_HELP[i][1], 20, BONE)
	if not f.last.is_empty():
		_last_shot(f.last)
	if not f.log_.is_empty():
		var y := 392.0
		draw_rect(Rect2(40, y - 34, 470, 46 + f.log_.size() * 30), INK)
		_text(bold, Vector2(56, y - 6), "Tiros para quebrar", 22, AMBER)
		for i in f.log_.size():
			var e: Dictionary = f.log_[i]
			var at := Vector2(56, y + 24 + i * 30)
			_text(font, at, e.gun, 19, BONE, HORIZONTAL_ALIGNMENT_LEFT, 164)
			_text(font, at + Vector2(172, 0), e.title, 19, DIM, HORIZONTAL_ALIGNMENT_LEFT, 176)
			_text(bold, at + Vector2(350, 0), "%d em %s s" % [e.n, ("%.1f" % e.secs).replace(".", ",")], 19, BONE, HORIZONTAL_ALIGNMENT_RIGHT, 88)


func _last_shot(s: Dictionary) -> void:
	var box := Rect2(40, 146, 470, 194)
	draw_rect(box, INK)
	var missed: bool = s.get("miss", false)
	_text(bold, box.position + Vector2(16, 34), s.title, 26, DIM if missed else BONE)
	_text(font, box.position + Vector2(16, 64), "Distância: %d m" % roundi(s.dist), 20, DIM)
	if not missed:
		var big := "%d pontos" % s.points if s.has("points") else "Dano %d" % roundi(s.damage)
		_text(bold, box.position + Vector2(16, 104), big, 34, AMBER)
	if s.has("full"):
		var bar := Rect2(box.position + Vector2(16, 120), Vector2(438, 10))
		draw_rect(bar, Color(BONE, 0.14))
		var k: float = s.left / s.full
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, 10)), RED if k < 0.3 else Color(0.62, 0.70, 0.36))
		_text(font, box.position + Vector2(270, 102), "Resistência %d de %d" % [ceili(s.left), roundi(s.full)], 19, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 184)
	_text(font, box.position + Vector2(16, 164), s.get("note", ""), 20, BONE, HORIZONTAL_ALIGNMENT_LEFT, 440)
	if s.has("sheet"):
		_sheet(s.sheet)
	# o número sobe de onde a bala bateu
	var cam := Game.camera.cam
	if s.age < 0.9 and not missed and not cam.is_position_behind(s.at):
		var p := cam.unproject_position(s.at) + Vector2(14, -16 - s.age * 46.0)
		_text(bold, p, str(s.points) if s.has("points") else str(roundi(s.damage)), 30, Color(AMBER, 1.0 - s.age / 0.9))


## A folha de papel vista de perto, como pela luneta do instrutor.
func _sheet(sheet: Dictionary) -> void:
	var c := Vector2(size.x - 190, 390)
	var k := 230.0 / 1.0 # pixels por metro
	draw_rect(Rect2(c - Vector2(0.475, 0.63) * k, Vector2(0.95, 1.26) * k), Color(0.90, 0.87, 0.78))
	for r in range(10, 0, -1):
		draw_circle(c, r * ShootingRange.RING * k, Color(0.70, 0.17, 0.11) if r == 1 else (Color(0.13, 0.13, 0.12) if r <= 5 else Color(0.90, 0.87, 0.78)))
		draw_arc(c, r * ShootingRange.RING * k, 0, TAU, 48, Color(0.78, 0.75, 0.66) if r <= 5 else Color(0.32, 0.30, 0.26), 1.0, true)
	for i in sheet.holes.size():
		var p: Vector2 = c + Vector2(sheet.holes[i].x, -sheet.holes[i].y) * k
		var newest: bool = i == sheet.holes.size() - 1
		draw_circle(p, 4.5, AMBER if newest else Color(0.95, 0.95, 0.9))
		draw_circle(p, 2.8, Color(0.05, 0.05, 0.04))
	_text(font, c + Vector2(-150, 172), "Agrupamento: %s cm" % ("%.1f" % (ShootingRange.spread_of(sheet.holes) * 100.0)).replace(".", ","), 20, BONE, HORIZONTAL_ALIGNMENT_CENTER, 300)


func _compass() -> void:
	var c := Vector2(size.x * 0.5, 44)
	var names := {0.0: "N", 45.0: "NE", 90.0: "L", 135.0: "SE", 180.0: "S", 225.0: "SO", 270.0: "O", 315.0: "NO"}
	var head := rad_to_deg(-Game.camera.yaw)
	for i in 24:
		var deg := i * 15.0
		var off := wrapf(deg - head, -180.0, 180.0)
		if absf(off) > 62.0:
			continue
		var x := c.x + off * 4.6
		var a := 1.0 - pow(absf(off) / 66.0, 3.0)
		if names.has(deg):
			_text(bold, Vector2(x - 25, c.y + 6), names[deg], 21, Color(BONE, a), HORIZONTAL_ALIGNMENT_CENTER, 50)
		else:
			draw_line(Vector2(x, c.y - 6), Vector2(x, c.y + 3), Color(BONE, a * 0.6), 2.0)
	if Game.phase != Game.Phase.LOCATE:
		var d := Game.objective_pos() - Game.player.global_position
		var off := clampf(wrapf(rad_to_deg(atan2(d.x, -d.z)) - head, -180.0, 180.0), -62.0, 62.0)
		var x := c.x + off * 4.6
		draw_colored_polygon([Vector2(x - 7, c.y + 14), Vector2(x + 7, c.y + 14), Vector2(x, c.y + 24)], AMBER)


func _squad() -> void:
	var y := size.y - 112
	var x := 40.0
	for i in 3:
		var o := Game.squad[i]
		var on := o == Game.player
		var w := 250.0 if on else 200.0
		var r := Rect2(x, y - (12 if on else 0), w, 84 if on else 72)
		draw_rect(r, INK)
		var side := r.size.y
		var tint := Color.WHITE if o.active() else Color(0.55, 0.3, 0.28)
		draw_texture_rect_region(faces, Rect2(r.position, Vector2(side, side)), FACES[o.id], tint)
		if on:
			draw_rect(Rect2(r.position + Vector2(0, side), Vector2(w, 4)), AMBER)
		var t := r.position + Vector2(side + 12, 26)
		_text(bold, t, "%d  %s" % [i + 1, o.info.name], 23, BONE if on else DIM)
		var bar := Rect2(t + Vector2(0, 11), Vector2(w - side - 26, 7))
		draw_rect(bar, Color(0, 0, 0, 0.6))
		var state := ""
		if o.dead:
			state = "Perdido"
		elif o.downed:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * o.bleed / Operative.BLEED_TIME, 7)), RED)
			state = "Caído: %d s" % ceili(o.bleed)
		else:
			var k := o.hp / o.max_hp
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, 7)), RED if k < 0.35 else Color(0.62, 0.70, 0.36))
			if o.hidden_in_bush and o.crouching:
				state = "Escondido"
			elif on:
				state = "Agachado" if o.crouching else o.info.role
			elif o.order != Vector3.INF:
				state = "Em posição" if Game.flat_dist(o.order, o.global_position) < 2.0 else "Avançando"
			else:
				state = "Esperando" if o.hold_pos != Vector3.INF else "Seguindo"
		_text(font, t + Vector2(0, 39), state, 17, AMBER if state == "Escondido" else (RED if not o.active() else DIM))
		x += w + 12


func _weapon(p: Operative) -> void:
	var right := size.x - 40
	var y := size.y - 124
	var count := "Recarregando" if p.reload_left > 0.0 else str(p.ammo)
	_text(bold, Vector2(right - 400, y + 48), count, 34 if p.reload_left > 0.0 else 62, RED if p.ammo <= p.weapon.mag * 0.2 else BONE, HORIZONTAL_ALIGNMENT_RIGHT, 325)
	_text(font, Vector2(right - 66, y + 48), "/ %d" % p.reserve, 24, DIM)
	# desenho da arma em uso e, menor ao lado, a que está guardada
	_gun_icon(p.weapon.model, Rect2(right - 270, y - 92, 270, 84), BONE)
	var other: Dictionary = p.guns[1 - p.slot]
	var spare := Rect2(right - 420, y - 60, 122, 42)
	_gun_icon(other.model, spare, Color(BONE, 0.5))
	_text(bold, Vector2(spare.position.x, spare.end.y + 24), "X", 20, AMBER, HORIZONTAL_ALIGNMENT_RIGHT, 78)
	_text(font, Vector2(spare.position.x + 84, spare.end.y + 24), str(p.bags[1 - p.slot][0] + p.bags[1 - p.slot][1]), 18, DIM)
	var bar := Rect2(right - 270, y + 66, 270, 38)
	draw_rect(bar, INK)
	var charge: float = 1.0 - p.ability_wait / p.info.recharge
	if p.suppress_left > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * p.suppress_left / 6.0, 38)), Color(AMBER, 0.55))
	elif charge < 1.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * charge, 38)), Color(BONE, 0.14))
	_text(bold, bar.position + Vector2(12, 27), "Q", 23, AMBER if charge >= 1.0 else DIM)
	_text(font, bar.position + Vector2(40, 26), p.info.ability, 20, BONE if charge >= 1.0 else DIM)


## Desenha a arma encostada à direita e centrada na altura da caixa.
func _gun_icon(model: String, box: Rect2, c: Color) -> void:
	if not icons.has(model):
		icons[model] = load("res://art/armas/%s.png" % model)
	var t: Texture2D = icons[model]
	# pistolas ficam menores que as armas longas
	var k := minf(box.size.x / t.get_width(), box.size.y / t.get_height()) * (0.8 if (model.begins_with("pistola") or model == "revolver" or model in Arsenal.PISTOLS) else 1.0)
	var s := t.get_size() * k
	var at := Vector2(box.end.x - s.x, box.position.y + (box.size.y - s.y) * 0.5)
	draw_texture_rect(t, Rect2(at + Vector2(2, 3), s), false, Color(0, 0, 0, 0.55 * c.a))
	draw_texture_rect(t, Rect2(at, s), false, c)


# --- arsenal ----------------------------------------------------------------------

## Uma coluna por personagem em cima; embaixo, a arma escolhida e os dados dela.
func _arsenal() -> void:
	_cover_art()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.04, 0.02, 0.9))
	_text(bold, Vector2(100, 112), "Arsenal", 72, BONE)
	var who: Operative = Game.squad[main.pick]
	for i in 3:
		var o: Operative = Game.squad[i]
		var r := _arsenal_tab(i)
		var on: bool = i == main.pick
		draw_rect(r, Color(AMBER, 0.18) if on else INK)
		if on:
			draw_rect(Rect2(r.position + Vector2(0, r.size.y - 4), Vector2(r.size.x, 4)), AMBER)
		draw_texture_rect_region(faces, Rect2(r.position + Vector2(10, 10), Vector2(76, 76)), FACES[o.id])
		_text(bold, r.position + Vector2(100, 42), "%d  %s" % [i + 1, o.info.name], 28, BONE if on else DIM)
		_text(font, r.position + Vector2(100, 72), "%s  /  %s" % [o.guns[0].name, o.guns[1].name], 19, AMBER if on else DIM)
	var slot: int = main.pick_slot
	var w: Dictionary = who.guns[slot]
	var list := Arsenal.options(who.id, slot)
	for i in 2:
		var r := _arsenal_slot(i)
		draw_rect(r, Color(AMBER, 0.85) if i == slot else INK)
		draw_string(bold, r.position + Vector2(0, 30), ["Principal", "Secundária"][i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, Color(0.08, 0.08, 0.05) if i == slot else DIM)
	var at := list.find(w.model)
	var box := Rect2(size.x * 0.5 - 380, 330, 760, 200)
	var key := "cor_" + String(w.model)
	if not icons.has(key):
		icons[key] = load("res://art/arsenal/%s.png" % w.model)
	var t: Texture2D = icons[key]
	draw_rect(box.grow(18), Color(0.62, 0.60, 0.50, 0.92))
	# mesma escala para todas, pelo comprimento real; pistolas são ampliadas para caber
	var k := minf(box.size.x / t.get_width(), box.size.y / t.get_height()) * (0.92 if slot == 1 else clampf(w.get("len", 950) / 1090.0, 0.6, 1.0))
	draw_texture_rect(t, Rect2(box.get_center() - t.get_size() * k * 0.5, t.get_size() * k), false)
	for sx: int in [-1, 1]:
		var c := _arsenal_arrow(sx).get_center()
		draw_colored_polygon(PackedVector2Array([c + Vector2(sx * 18, 0), c + Vector2(-sx * 12, -24), c + Vector2(-sx * 12, 24)]), AMBER)
	_center(bold, 592, w.name, 42, BONE)
	_center(font, 620, "%d de %d%s" % [at + 1, list.size(), "  (arma de origem)" if at == 0 else ""], 20, DIM)
	var x := size.x * 0.5 - 380
	var bars := [["Dano", w.damage * w.get("pellets", 1) / 60.0], ["Cadência", 0.075 / w.rate], ["Precisão", clampf(1.15 - w.spread * 0.6, 0.08, 1.0)], ["Alcance", w.range / 120.0], ["Discrição", clampf(1.0 - w.noise / 45.0, 0.04, 1.0)]]
	for i in bars.size():
		var p := Vector2(x, 668 + i * 32)
		_text(font, p, bars[i][0], 21, DIM)
		draw_rect(Rect2(p + Vector2(110, -14), Vector2(260, 12)), Color(BONE, 0.14))
		draw_rect(Rect2(p + Vector2(110, -14), Vector2(260 * clampf(bars[i][1], 0.0, 1.0), 12)), AMBER)
	var facts := [["Carregador", "%d tiros" % w.mag]]
	if w.has("cal"):
		facts = [["Calibre", w.cal], ["Comprimento", "%d mm" % w.len], ["Peso", ("%.2f kg" % w.kg).replace(".", ",")], ["Disparo", "%d tiros/min" % w.rpm if w.has("rpm") else "um por clique"]] + facts
	for i in facts.size():
		var p := Vector2(x + 430, 668 + i * 32)
		_text(font, p, facts[i][0], 21, DIM)
		_text(font, p + Vector2(150, 0), facts[i][1], 21, BONE)
	_center(font, size.y - 42, "1 2 3: personagem      W e S: principal ou secundária      A e D ou roda do mouse: trocar a arma      Enter: pronto", 22, AMBER)


func _arsenal_tab(i: int) -> Rect2:
	return Rect2(100 + i * ((size.x - 200) / 3.0), 150, (size.x - 200) / 3.0 - 16, 96)


func _arsenal_slot(i: int) -> Rect2:
	return Rect2(size.x * 0.5 - 182 + i * 184, 262, 180, 42)


func _arsenal_arrow(side: int) -> Rect2:
	return Rect2(size.x * 0.5 + side * 470 - 35, 395, 70, 70)


func arsenal_click(at: Vector2) -> void:
	at = get_global_transform_with_canvas().affine_inverse() * at
	for i in 3:
		if _arsenal_tab(i).has_point(at):
			main.pick = i
	for i in 2:
		if _arsenal_slot(i).has_point(at):
			main.pick_slot = i
	for side: int in [-1, 1]:
		if _arsenal_arrow(side).has_point(at):
			main.choose(main.pick, side)


func _crosshair(p: Operative) -> void:
	if not p.active():
		return
	var c := size * 0.5
	var aim := Input.is_action_pressed("aim")
	var gap: float = 5.0 + (p.weapon.spread * (1.0 if aim else 2.2) + p.bloom) * 5.0
	var col := RED if Game.camera.aimed_enemy() else Color(BONE, 0.9)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * gap, c + d * (gap + 9), Color(0, 0, 0, 0.5), 4.0)
		draw_line(c + d * gap, c + d * (gap + 9), col, 2.0)
	draw_circle(c, 1.6, col)
	if Game.hit_flash > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 8, c + d * 15, Color(1, 1, 1, Game.hit_flash), 2.5)


func _interaction(p: Operative) -> void:
	if p.interact.is_empty():
		return
	var y := size.y * 0.64
	if p.interact.has("blocked"):
		_center(font, y, p.interact.label, 25, BONE)
		return
	_center(font, y, "E   " + p.interact.label, 27, BONE)
	var w := 220.0
	var r := Rect2(size.x * 0.5 - w * 0.5, y + 14, w, 6)
	draw_rect(r, INK)
	draw_rect(Rect2(r.position, Vector2(w * clampf(p.interact_t / p.interact.time, 0, 1), 6)), AMBER)
