class_name Hud
extends Control
## Toda a interface, desenhada em código.

# cores do tema; ver _ready
static var BONE := Color(0.93, 0.90, 0.80)
static var AMBER := Color(0.94, 0.66, 0.13)
static var RED := Color(0.86, 0.24, 0.15)
static var INK := Color(0.055, 0.065, 0.04, 0.78)
static var DIM := Color(0.93, 0.90, 0.80, 0.82)
static var SHADE := Color(0.03, 0.04, 0.02) ## fundo escuro das telas
const FACES := {"batedora": Rect2(0, 0, 160, 160), "lider": Rect2(160, 0, 160, 160), "pesado": Rect2(320, 0, 160, 160)} ## em art/retratos.webp

var main: Node
var art: Texture2D
var logo: Texture2D ## a do tema; sem ela, a tela inicial escreve o nome
var faces: Texture2D
var backdrop: Texture2D ## mata desfocada atrás do personagem, no arsenal
var font: Font = MenuSkin.TEXT ## as mesmas letras do menu
var bold: Font = MenuSkin.FACE
var messages: Array[Dictionary] = []
var icons := {}
var _haze := ColorRect.new() ## a mata desfocada atrás da pausa
var seen := Rect2() ## onde está o mapa das missões, enquanto se aproxima de um estado
var region := false ## a carta da região aberta por cima do mapa das missões
const SHEET := 504.0 ## largura da ficha da missão, à direita do mapa


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # a logo e as chapas são guardadas maiores do que aparecem
	_haze.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_haze.mouse_filter = MOUSE_FILTER_IGNORE
	_haze.show_behind_parent = true
	_haze.visible = false
	_haze.material = ShaderMaterial.new()
	_haze.material.shader = preload("res://shaders/pausa.gdshader")
	add_child(_haze)
	add_child(Toque.new(self))
	BONE = Themes.color("bone")
	AMBER = Themes.color("amber")
	RED = Themes.color("red")
	INK = Themes.color("ink")
	DIM = Themes.color("dim")
	SHADE = Themes.color("shade")
	art = load(Themes.now.cover)
	logo = load(Themes.now.logo) if Themes.now.logo else null
	faces = load("res://art/retratos.webp")
	backdrop = load(Themes.now.backdrop)
	Game.message.connect(func(text: String, secs: float) -> void:
		messages.append({"text": text, "left": secs})
		if messages.size() > 3:
			messages.pop_front())


func _process(delta: float) -> void:
	if not get_tree().paused:
		for m in messages:
			m.left -= delta
		messages = messages.filter(func(m: Dictionary) -> bool: return m.left > 0.0)
	_haze.visible = main.screen == 2
	queue_redraw()


func _text(f: Font, pos: Vector2, s: String, px: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if width > 0.0:
		px = MenuSkin.fit(f, s, px, width)
	draw_string(f, pos + Vector2(1, 2), s, align, width, px, Color(0, 0, 0, 0.55 * c.a))
	draw_string(f, pos, s, align, width, px, c)


func _center(f: Font, y: float, s: String, px: int, c: Color) -> void:
	_text(f, Vector2(0, y), s, px, c, HORIZONTAL_ALIGNMENT_CENTER, size.x)


func _draw() -> void:
	Toque.spots.clear()
	match main.screen:
		0: _title()
		1: _play()
		2:
			main.menu.draw(self)
		3: _end()
		4: _arsenal()
		5: _map()
		6: _loading()
		7: FieldMap.full(self)


func _cover_art() -> void:
	var ts := art.get_size()
	var k := maxf(size.x / ts.x, size.y / ts.y)
	draw_texture_rect(art, Rect2(Vector2((size.x - ts.x * k) * 0.5, (size.y - ts.y * k) * 0.12), ts * k), false)


## A capa e a logo; a lista ao lado é de pause_menu.gd.
func _title() -> void:
	_cover_art()
	var w := size.x * 0.46
	var dark := Color(0.008, 0.04, 0.02, 0.88)
	var clear := Color(dark, 0)
	draw_polygon([Vector2.ZERO, Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y)], [dark, clear, clear, dark])
	if main.menu.page == "titulo":
		var y := PauseMenu.title_top(size.y)
		if logo:
			var s := logo.get_size() * (560.0 / logo.get_size().x)
			draw_texture_rect(logo, Rect2(Vector2(28, y - 34 - s.y), s), false)
		else: # tema sem logo: o nome escrito
			_text(MenuSkin.FACE, Vector2(73, y - 88), Themes.now.title, 124, BONE)
			_text(MenuSkin.TEXT, Vector2(81, y - 42), Themes.now.tagline, 26, BONE)
		if Themes.all().size() > 1 or Themes.now.bases.size() > 1:
			_theme_choice(Vector2(570.0 if Controls.touching() else 94.0, size.y - 40)) # no celular a lista desce até embaixo
		_text(MenuSkin.TEXT, Vector2(size.x - 280, size.y - 44), ("Demonstração %s" if Themes.demo else "Versão %s") % ProjectSettings.get_setting("application/config/version"), 20, BONE, HORIZONTAL_ALIGNMENT_RIGHT, 240)
	main.menu.draw(self)


## Os temas instalados, com o atual aceso; com um tema só, a base em que se entra.
func _theme_choice(at: Vector2) -> void:
	if Themes.all().size() < 2:
		var x := MenuSkin.key(self, at, Controls.hint("A D", "← →"), "Base:")
		_text(MenuSkin.FACE, Vector2(x - 20, at.y + 1), "%s, %s" % [Themes.home().trim_prefix("Base "), Themes.post.state], 25, AMBER)
		return
	_text(font, at, "A D  tema:", 24, DIM)
	at.x += 108
	for t: String in Themes.all():
		var label: String = Themes.title_of(t)
		_text(bold, at, label, 23, AMBER if t == Themes.id else Color(BONE, 0.45))
		at.x += bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 26


## O resultado: o nome grande à esquerda e, na prancheta, os números, a equipe e a experiência ganha.
func _end() -> void:
	_cover_art()
	draw_rect(Rect2(Vector2.ZERO, size), Color(SHADE, 0.72))
	MenuSkin.leaves(self)
	var won := Game.victory
	var y := size.y * 0.36
	_text(bold, Vector2(104, y - 116), String(World.mission.get("name", "")), 40, AMBER, HORIZONTAL_ALIGNMENT_LEFT, 500)
	_text(bold, Vector2(100, y), "Missão", 112, BONE)
	_text(bold, Vector2(100, y + 104), "cumprida" if won else "fracassada", 112, BONE if won else RED, HORIZONTAL_ALIGNMENT_LEFT, 500)
	draw_multiline_string(font, Vector2(104, y + 160), Game.end_text, HORIZONTAL_ALIGNMENT_LEFT, 480, 30, 3, BONE)
	_text(bold, Vector2(104, size.y - 184), "Voltando à base em %d" % ceili(maxf(0.0, main.end_left)), 34, AMBER)
	MenuSkin.rounds(self, Vector2(196, size.y - 150), ceili(clampf(main.end_left / main.END_SECS, 0.0, 1.0) * 10.0), false)
	MenuSkin.keys(self, Vector2(100, size.y - 60), [[Controls.hint("Enter", "A"), "Ir agora"], [Controls.hint("R", "X"), "Repetir a missão"]])
	var m: PauseMenu = main.menu
	var p := MenuSkin.paper(self)
	m._head(self, p, "Relatório", "%s.  %s" % [World.mission.get("place", ""), World.mission.get("when", "")])
	m._facts(self, p + Vector2(0, 324), [["Tempo", "%d:%02d" % [int(Game.elapsed) / 60, int(Game.elapsed) % 60]], ["Neutralizados", str(Game.kills)], ["Dificuldade", Missions.level().name]])
	m._crew(self, p + Vector2(0, 404))
	if won and not main.auto:
		var xp := Missions.experience()
		MenuSkin.ink(self, bold, p + Vector2(0, 536), Missions.RANKS[Missions.rank(xp)][0], 32)
		MenuSkin.ink(self, font, p + Vector2(0, 566), "%d de experiência. " % xp + ("+%d nesta missão" % Missions.gain if Missions.gain else "Repetir só rende mais em uma dificuldade maior"), 24, MenuSkin.STAMP if Missions.gain else MenuSkin.SOFT)
		if Missions.opened:
			draw_multiline_string(font, p + Vector2(0, 602), "Novas fases no mapa: " + ", ".join(Missions.opened.slice(0, 3)) + (" e mais %d" % (Missions.opened.size() - 3) if Missions.opened.size() > 3 else ""), HORIZONTAL_ALIGNMENT_LEFT, 560, 24, 2, MenuSkin.INK)
	MenuSkin.stamp(self, p + Vector2(566, 222), "Cumprida" if won else "Fracassada")
	MenuSkin.paper_end(self)


func _play() -> void:
	var p := Game.player
	if p == null:
		return
	if main.trip >= 0.0:
		_trip()
		return
	if Game.flying:
		_flight()
		return
	var shade := Color(SHADE, 0.72)
	var none := Color(shade, 0.0)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 150), Vector2(0, 150)], [shade, shade, none, none])
	draw_polygon([Vector2(0, size.y - 190), Vector2(size.x, size.y - 190), size, Vector2(0, size.y)], [none, none, shade, shade])
	_damage(p)
	if Game.phase == Game.Phase.RANGE:
		_range(Game.world as ShootingRange)
	elif Game.phase == Game.Phase.BASE:
		_base()
	else:
		_objective()
		_ammo(p)
		_fallen(p)
		FieldMap.mini(self)
	var touch := Controls.touching() # com os botões na tela, a equipe e a arma saem dos cantos de baixo
	if touch:
		Toque.squad(self)
	else:
		_squad()
	if p.mount is Boat and p.seat > 0: # quem não pilota vê a arma, e o barco em uma linha
		if touch:
			Toque.boat_line(self, p.mount)
		else:
			_boat_line(p.mount)
		if (p.mount as Boat).role(p.seat) == "arma":
			if touch:
				Toque.boat_gun(self, p.mount)
			else:
				_boat_gun(p.mount)
		elif touch:
			Toque.weapon(self, p)
		else:
			_weapon(p)
		if p.active():
			if (p.mount as Boat).role(p.seat) == "arma":
				_gun_sight(p.mount)
			else:
				_crosshair(p)
	elif p.mount is Vehicle:
		_dash(p.mount)
	elif Game.phase != Game.Phase.BASE:
		if touch:
			Toque.weapon(self, p)
		else:
			_weapon(p)
		if p.mount == null:
			_crosshair(p)
	_interaction(p)
	for i in messages.size():
		var m := messages[i]
		_center(font, size.y * 0.24 + i * 36, m.text, 31, Color(BONE, minf(1.0, m.left * 2.0)))


## Cena de voo: faixas de cinema e o nome do lugar.
func _flight() -> void:
	var h := size.y * 0.085
	draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
	draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	var m: Dictionary = World.mission if World.mission else Missions.LIST[main.mission]
	if Game.phase == Game.Phase.BASE and not Game.boarding and Game.heli and Game.heli.on_ground():
		_text(bold, Vector2(64, size.y - h - 58), Themes.home(), 46, BONE)
		_text(font, Vector2(66, size.y - h - 26), "Missão cumprida. De volta à base.", 25, DIM)
	elif Game.phase != Game.Phase.EXTRACT:
		_text(bold, Vector2(64, size.y - h - 58), m.name, 46, BONE)
		_text(font, Vector2(66, size.y - h - 26), "%s.  %s" % [m.place, m.when], 25, DIM)
	MenuSkin.key_right(self, Vector2(size.x - 64, size.y - h * 0.38), Controls.hint("Enter", "A"), "Pular")


## Painel do veículo: velocidade e quem vai junto.
func _dash(v: Vehicle) -> void:
	var right := size.x - 40 - Toque.inset.y
	var y := size.y - 112
	var boat := v as Boat
	_text(bold, Vector2(right - 300, y + 48), str(roundi(absf(v.speed) * (1.944 if boat else 3.6))), 72, BONE, HORIZONTAL_ALIGNMENT_RIGHT, 220)
	_text(font, Vector2(right - 66, y + 48), "nós" if boat else "km/h", 27, DIM)
	if boat:
		_hull(boat, Rect2(right - 270, y + 90, 270, 8))
	var bar := Rect2(right - 270, y + 66, 270, 8)
	draw_rect(bar, INK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(v._rpm, 0.0, 1.0), 8)), RED if v._rpm > 0.92 else AMBER)
	var on_foot := Game.crew().filter(func(s: Soldier) -> bool: return s.mount == null and s.active() and (s is Operative or (s as Hostage).free_)).size()
	if on_foot and Game.phase != Game.Phase.BASE:
		_text(font, Vector2(right - 400, y - 14), "%d a pé" % on_foot if on_foot > 1 else "1 a pé", 23, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 400)


## O quanto o casco ainda aguenta.
func _hull(boat: Boat, bar: Rect2) -> void:
	var k := clampf(boat.hull / boat.hull_max, 0.0, 1.0)
	draw_rect(bar, INK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), RED if k < 0.35 else Color(0.62, 0.70, 0.36))
	_text(font, bar.position + Vector2(-90, 9), "Casco", 21, RED if k < 0.35 else DIM, HORIZONTAL_ALIGNMENT_RIGHT, 80)


func _boat_line(boat: Boat) -> void:
	var right := size.x - 40
	_hull(boat, Rect2(right - 560, size.y - 46, 230, 7)) # ao lado da arma, sem encostar na habilidade
	var who := boat.driver()
	_text(font, Vector2(right - 730, size.y - 62), "%d nós%s" % [roundi(absf(boat.speed) * 1.944), "" if who else "   Sem piloto"], 23, DIM if who else RED, HORIZONTAL_ALIGNMENT_RIGHT, 400)


## A mira da metralhadora do barco: a cruz é para onde se olha; o aro, para onde o cano já aponta. Fora do alcance dela, o aviso.
func _gun_sight(boat: Boat) -> void:
	var c := size * 0.5
	var at := boat.muzzle() - boat._gun.global_basis.z * 60.0
	var cam := Game.camera.cam
	var col := RED if boat.jammed or Game.camera.aimed_enemy() else Color(BONE, 0.9)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * 7, c + d * 15, Color(0, 0, 0, 0.5), 4.0)
		draw_line(c + d * 7, c + d * 15, col, 2.0)
	if not cam.is_position_behind(at):
		draw_arc(cam.unproject_position(at), 13.0, 0.0, TAU, 28, AMBER, 2.5, true)
	if boat.blind():
		_center(font, c.y + 58, "A metralhadora não vira até aí." + ("" if Controls.touching() else " Peguem o fuzil: %s" % Controls.hint("1", "LB")), 24, AMBER)
	if Game.hit_flash > 0.0:
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 8, c + d * 15, Color(1, 1, 1, Game.hit_flash), 2.5)


func _boat_gun(boat: Boat) -> void:
	var right := size.x - 40
	var y := size.y - 124
	_text(bold, Vector2(right - 400, y + 28), "Esfriando" if boat.jammed else "Metralhadora", 34, RED if boat.jammed else BONE, HORIZONTAL_ALIGNMENT_RIGHT, 400)
	var bar := Rect2(right - 270, y + 42, 270, 8)
	draw_rect(bar, INK)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * boat.heat, 8)), RED if boat.jammed or boat.heat > 0.75 else AMBER)
	_gun_icon("metralhadora", Rect2(right - 270, y - 96, 270, 84), BONE)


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
	_text(bold, Vector2(40 + Toque.inset.x, 58), Game.objective_text(), 32, BONE)
	var sub := "%d m" % int(Game.flat_dist(Game.objective_pos(), Game.player.global_position))
	if Game.phase == Game.Phase.LOCATE:
		sub = Game.way_hint()
	elif Game.boarding:
		var in_ := Game.crew().filter(func(s: Soldier) -> bool: return s.aboard()).size()
		sub = "%d de %d a bordo" % [in_, Game.crew().size()]
	elif Game.phase == Game.Phase.EXTRACT and Game.extract_left < Game.EXTRACT_TIME:
		sub = "Helicóptero em %d s." % ceili(Game.extract_left)
	elif Game.phase == Game.Phase.EXTRACT and Game.in_extraction(Game.player):
		sub = "Helicóptero em %d s. Fique na clareira." % ceili(Game.extract_left)
	_text(font, Vector2(40 + Toque.inset.x, 88), sub, 24, DIM)
	if Game.alarm:
		_text(bold, Vector2(40 + Toque.inset.x, 124), "Alarme acionado. Eles não param de chegar" if Game.hunts > 0 and Game.extract_left == Game.EXTRACT_TIME else "Alarme acionado", 24, RED)
	if Game.allies: # quantos do posto ainda lutam
		var up := Game.allies_up()
		_text(font, Vector2(40 + Toque.inset.x, 156 if Game.alarm else 122), "Posto: %d de %d de pé" % [up, Game.allies.size()], 24, BONE if up * 2 > Game.allies.size() else RED)
	_compass()
	if Game.phase == Game.Phase.LOCATE and Game.allies.is_empty() or Game.phase == Game.Phase.ENDED:
		return
	var at := Game.objective_pos() + Vector3.UP * 2.6
	var cam := Game.camera.cam
	if not cam.is_position_behind(at):
		var s := cam.unproject_position(at)
		s = s.clamp(Vector2(50, 150), size - Vector2(50, 200))
		draw_colored_polygon([s + Vector2(0, -11), s + Vector2(9, 0), s + Vector2(0, 11), s + Vector2(-9, 0)], AMBER)
		_text(font, s + Vector2(-110, 32), "%d m" % int(Game.flat_dist(Game.objective_pos(), Game.player.global_position)) if Game.boarding or not Game.in_extraction(Game.player) else "", 21, BONE, HORIZONTAL_ALIGNMENT_CENTER, 220)


## Companheiro caído: o sinal fica sempre na tela, a qualquer distância, com o tempo que resta. Fora do quadro,
## encosta na borda e uma seta mostra para onde virar.
func _fallen(p: Operative) -> void:
	var cam := Game.camera.cam
	for o in Game.squad:
		if o == p or not o.downed or o.dead:
			continue
		var at := o.global_position + Vector3.UP * 1.5
		var s := cam.unproject_position(at)
		var mid := size * 0.5
		var back := cam.is_position_behind(at)
		if back: # atrás da câmera a projeção sai espelhada
			s = mid + (mid - s).normalized() * size.x
		var room := Rect2(80, 180, size.x - 160, size.y - 420)
		var off := back or not room.has_point(s)
		var way := (s - room.get_center()).normalized()
		if off:
			var k := minf(room.size.x * 0.5 / maxf(absf(way.x), 0.001), room.size.y * 0.5 / maxf(absf(way.y), 0.001))
			s = room.get_center() + way * k
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * (0.012 if o.bleed < 20.0 else 0.006))
		var near := Game.flat_dist(o.global_position, p.global_position)
		draw_circle(s, 25.0 + 7.0 * beat, Color(RED, 0.30 * (1.0 - beat)), true, -1.0, true)
		draw_circle(s, 22.0, Color(0.10, 0.02, 0.02, 0.85), true, -1.0, true)
		draw_arc(s, 22.0, -PI * 0.5, -PI * 0.5 + TAU * o.bleed / Operative.BLEED_TIME, 32, FALLEN, 4.0, true)
		draw_rect(Rect2(s - Vector2(3.5, 11), Vector2(7, 22)), BONE)
		draw_rect(Rect2(s - Vector2(11, 3.5), Vector2(22, 7)), BONE)
		if off:
			var tip := s + way * 42.0
			var side := way.orthogonal() * 9.0
			draw_colored_polygon([tip, tip - way * 14.0 + side, tip - way * 14.0 - side], FALLEN)
		_tag(s + Vector2(0, 48), "%s caído" % o.info.name, 21, BONE)
		_tag(s + Vector2(0, 72), "%d m   %d s" % [roundi(near), ceili(o.bleed)], 19, Color(1.0, 0.62, 0.52))


const FALLEN := Color(1.0, 0.30, 0.18)
const AMMO_FAR := 40.0 ## de quão longe se vê o sinal da munição caída


## A munição que os inimigos largaram: um sinal sobre cada uma das seis mais próximas, com a distância. Fica fraco
## na mira, para não cobrir o inimigo, e quando a equipe não tem onde guardar mais.
func _ammo(p: Operative) -> void:
	if p.mount or not p.active():
		return
	var me := p.global_position
	var near: Array = Game.ammo_drops.filter(func(d: Node3D) -> bool: return Game.flat_dist(d.global_position, me) < AMMO_FAR)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return Game.flat_dist(a.global_position, me) < Game.flat_dist(b.global_position, me))
	var cam := Game.camera.cam
	var k := (0.35 if p.aiming else 1.0) * (1.0 if p.ammo_room() else 0.4)
	var used: Array[Vector2] = []
	for d: Node3D in near.slice(0, 6):
		var at := d.global_position + Vector3.UP * 1.1
		if cam.is_position_behind(at):
			continue
		var s := cam.unproject_position(at)
		if not Rect2(30, 130, size.x - 60, size.y - 330).has_point(s) or used.any(func(u: Vector2) -> bool: return u.distance_to(s) < 40.0):
			continue
		used.append(s)
		var far := Game.flat_dist(d.global_position, me)
		var a := k * clampf((AMMO_FAR - far) / 12.0, 0.25, 1.0)
		cartridges(s, 1.0, a)
		_text(bold, s + Vector2(-50, 36), "%d m" % roundi(far), 18, Color(BONE, a), HORIZONTAL_ALIGNMENT_CENTER, 100)


## Três cartuchos em um disco escuro: o sinal de munição, na tela e na legenda do mapa.
func cartridges(at: Vector2, k: float, a := 1.0) -> void:
	draw_circle(at, 17.0 * k, Color(0.03, 0.05, 0.03, 0.72 * a), true, -1.0, true)
	draw_arc(at, 17.0 * k, 0, TAU, 28, Color(AMBER, a), 2.0 * k, true)
	for i in 3:
		var x := at.x + (i - 1) * 7.0 * k
		draw_rect(Rect2(x - 2.4 * k, at.y - 2.0 * k, 4.8 * k, 10.0 * k), Color(AMBER, a))
		draw_colored_polygon([Vector2(x - 2.4 * k, at.y - 3.4 * k), Vector2(x, at.y - 10.0 * k), Vector2(x + 2.4 * k, at.y - 3.4 * k)], Color(BONE, a))


const RANGE_HELP := [["F", "Próximo objeto da mesa de testes"], ["G", "Distância da mesa de testes"], ["T", "Próxima arma (Shift volta)"], ["B", "Arsenal"], ["Espaço", "Pular ou escalar (pista à esquerda)"], ["Enter", "Repor tudo e zerar"], ["Esc", "Pausa e sair"]]


## Campo de tiro: precisão da arma, último tiro, o que cada arma quebrou e as teclas.
func _range(f: ShootingRange) -> void:
	var w: Dictionary = Game.player.weapon
	_text(bold, Vector2(40 + Toque.inset.x, 58), "Campo de tiro", 32, BONE)
	var acc := "Atire para medir a precisão" if f.shots == 0 else "%s: %d de %d tiros no alvo (%d%%)" % [w.name, f.hits, f.shots, roundi(100.0 * f.hits / f.shots)]
	_text(font, Vector2(40 + Toque.inset.x, 90), acc, 24, DIM)
	var chosen: Dictionary = ShootingRange.OBJECTS[f.pick]
	_text(font, Vector2(40 + Toque.inset.x, 118), "Mesa de testes: %s a %d m" % [chosen.title, ShootingRange.DISTANCES[f.far]], 24, AMBER)
	var x := size.x - 440.0
	if Controls.touching():
		Toque.shooting_range(self)
	else:
		MenuSkin.slab(self, Rect2(x - 12, 20, 424, 244))
	for i in (0 if Controls.touching() else RANGE_HELP.size()):
		MenuSkin.cap(self, Rect2(x, 32 + i * 32, 74, 27), RANGE_HELP[i][0], 18, AMBER)
		_text(font, Vector2(x + 86, 53 + i * 32), RANGE_HELP[i][1], 22, BONE)
	if not f.last.is_empty():
		_last_shot(f.last)
	if not f.log_.is_empty() and not Controls.touching(): # ali fica o direcional
		var y := 392.0
		MenuSkin.slab(self, Rect2(40, y - 34, 470, 46 + f.log_.size() * 30))
		_text(bold, Vector2(56, y - 6), "Tiros para quebrar", 22, AMBER)
		for i in f.log_.size():
			var e: Dictionary = f.log_[i]
			var at := Vector2(56, y + 24 + i * 30)
			_text(font, at, e.gun, 22, BONE, HORIZONTAL_ALIGNMENT_LEFT, 164)
			_text(font, at + Vector2(172, 0), e.title, 22, DIM, HORIZONTAL_ALIGNMENT_LEFT, 176)
			_text(bold, at + Vector2(350, 0), "%d em %s s" % [e.n, ("%.1f" % e.secs).replace(".", ",")], 19, BONE, HORIZONTAL_ALIGNMENT_RIGHT, 88)


func _last_shot(s: Dictionary) -> void:
	var box := Rect2(40 + Toque.inset.x, 146, 470, 194)
	MenuSkin.slab(self, box)
	var missed: bool = s.get("miss", false)
	_text(bold, box.position + Vector2(16, 34), s.title, 26, DIM if missed else BONE)
	_text(font, box.position + Vector2(16, 64), "Distância: %d m" % roundi(s.dist), 23, DIM)
	if not missed:
		var big := "%d pontos" % s.points if s.has("points") else "Dano %d" % roundi(s.damage)
		_text(bold, box.position + Vector2(16, 104), big, 34, AMBER)
	if s.has("full"):
		var bar := Rect2(box.position + Vector2(16, 120), Vector2(438, 10))
		draw_rect(bar, Color(BONE, 0.14))
		var k: float = s.left / s.full
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, 10)), RED if k < 0.3 else Color(0.62, 0.70, 0.36))
		_text(font, box.position + Vector2(270, 102), "Resistência %d de %d" % [ceili(s.left), roundi(s.full)], 22, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 184)
	_text(font, box.position + Vector2(16, 164), s.get("note", ""), 23, BONE, HORIZONTAL_ALIGNMENT_LEFT, 440)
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
	_text(font, c + Vector2(-150, 172), "Agrupamento: %s cm" % ("%.1f" % (ShootingRange.spread_of(sheet.holes) * 100.0)).replace(".", ","), 23, BONE, HORIZONTAL_ALIGNMENT_CENTER, 300)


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
		MenuSkin.slab(self, r.grow(3), on)
		var side := r.size.y
		var tint := Color.WHITE if o.active() else Color(0.55, 0.3, 0.28)
		draw_texture_rect_region(faces, Rect2(r.position, Vector2(side, side)), FACES[o.id], tint)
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
			if o.mount:
				state = "A bordo" if o.aboard() else ({"piloto": "No leme", "arma": "Na metralhadora", "tiro": "No convés"}[(o.mount as Boat).role(o.seat)] if o.mount is Boat else ("Dirigindo" if o.seat == 0 else ("No jipe" if o.mount.car else "Na garupa")))
			elif o.hidden_in_bush and o.crouching:
				state = "Escondido"
			elif o._hidden():
				state = "Abrigado"
			elif on:
				state = "Agachado" if o.crouching else o.info.role
			elif o.order != Vector3.INF:
				state = "Em posição" if Game.flat_dist(o.order, o.global_position) < 2.0 else "Avançando"
			elif o.rest:
				state = "Descansando"
			else:
				state = "Esperando" if o.hold_pos != Vector3.INF else "Seguindo"
		_text(font, t + Vector2(0, 39), state, 19, AMBER if state in ["Escondido", "Abrigado"] else (RED if not o.active() else DIM))
		x += w + 12


func _weapon(p: Operative) -> void:
	var right := size.x - 40
	var y := size.y - 124
	var count := "Recarregando" if p.reload_left > 0.0 else str(p.ammo)
	_text(bold, Vector2(right - 400, y + 48), count, 34 if p.reload_left > 0.0 else 62, RED if p.ammo <= p.weapon.mag * 0.2 else BONE, HORIZONTAL_ALIGNMENT_RIGHT, 325)
	_text(font, Vector2(right - 66, y + 48), "/ %d" % p.reserve, 27, DIM)
	# desenho da arma em uso e, menor ao lado, a que está guardada
	_gun_icon(p.weapon.model, Rect2(right - 270, y - 92, 270, 84), BONE)
	var other: Dictionary = p.guns[1 - p.slot]
	var spare := Rect2(right - 420, y - 60, 122, 42)
	_gun_icon(other.model, spare, Color(BONE, 0.5))
	MenuSkin.cap(self, Rect2(spare.position.x + 50, spare.end.y + 4, 28, 27), Controls.hint("X", "Y"), 18, AMBER)
	_text(font, Vector2(spare.position.x + 84, spare.end.y + 24), str(p.bags[1 - p.slot][0] + p.bags[1 - p.slot][1]), 21, DIM)
	var bar := Rect2(right - 270, y + 66, 270, 38)
	MenuSkin.slab(self, bar.grow(2), p.suppress_left > 0.0)
	var charge: float = 1.0 - p.ability_wait / p.info.recharge
	if p.suppress_left > 0.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * p.suppress_left / 6.0, 38)), Color(AMBER, 0.55))
	elif charge < 1.0:
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * charge, 38)), Color(BONE, 0.14))
	MenuSkin.cap(self, Rect2(bar.position + Vector2(6, 5), Vector2(28, 28)), Controls.hint("Q", "LB"), 18, AMBER if charge >= 1.0 else DIM)
	_text(font, bar.position + Vector2(46, 27), p.info.ability, 23, BONE if charge >= 1.0 else DIM)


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


# --- base e mapa ------------------------------------------------------------------

## Na base: onde fica cada posto, com nome e distância.
func _base() -> void:
	_text(bold, Vector2(40 + Toque.inset.x, 58), Themes.home(), 32, BONE)
	if Game.boarding:
		_text(font, Vector2(40 + Toque.inset.x, 88), "%s: embarque no helicóptero. %d de 3 a bordo." % [Missions.LIST[main.mission].name, Game.crew().filter(func(s: Soldier) -> bool: return s.aboard()).size()], 24, AMBER)
	else:
		_text(font, Vector2(40 + Toque.inset.x, 88), "Escolha a missão na mesa do mapa, debaixo da lona.", 24, DIM)
	var cam := Game.camera.cam
	for i in Game.interactables:
		if Game.boarding and i.title != "Helicóptero":
			continue
		var at: Vector3 = i.pos + Vector3.UP * 3.9
		var far := Game.flat_dist(i.pos, Game.player.global_position)
		if cam.is_position_behind(at) or far < i.radius:
			continue
		var s := cam.unproject_position(at)
		if s.x < 60 or s.x > size.x - 60 or s.y < 110 or s.y > size.y - 200:
			continue
		draw_colored_polygon([s + Vector2(0, -8), s + Vector2(7, 0), s + Vector2(0, 8), s + Vector2(-7, 0)], AMBER)
		_text(font, s + Vector2(-110, 28), "%s  %d m" % [i.title, roundi(far)], 21, BONE, HORIZONTAL_ALIGNMENT_CENTER, 220)


## O mapa se aproxima do estado escolhido e desliza para nada dele ficar debaixo da ficha.
func _map_rect() -> Rect2:
	if main.screen == main.Screen.MAP and seen.size.x > 0.0:
		return seen
	var k := maxf(size.x / Chart.SIZE.x, size.y / Chart.SIZE.y)
	return Rect2(Vector2.ZERO, Chart.SIZE * k)


## Onde o mapa tem de estar para a base em uso e as fases dela ficarem à vista, com espaço para os nomes.
func _map_goal() -> Rect2:
	var k := maxf(size.x / Chart.SIZE.x, size.y / Chart.SIZE.y)
	var box := Rect2(Chart.to_px(Themes.post.at), Vector2.ZERO)
	for i: int in Missions.of_base(Themes.post.id):
		box = box.expand(Chart.to_px(Missions.LIST[i].at))
	var room := Vector2(size.x - SHEET - 260.0, size.y - 330.0)
	var zoom := clampf(minf(room.x / maxf(box.size.x, 1.0), room.y / maxf(box.size.y, 1.0)), k, k * 2.0)
	var at := Vector2((size.x - SHEET) * 0.5, size.y * 0.52) - box.get_center() * zoom
	var full := Chart.SIZE * zoom
	return Rect2(Vector2(clampf(at.x, size.x - SHEET - full.x, 0.0), clampf(at.y, size.y - full.y, 0.0)), full)


func _map_pin(lonlat: Vector2) -> Vector2:
	var r := _map_rect()
	return r.position + Chart.to_px(lonlat) * r.size.x / Chart.SIZE.x


func _launch_button() -> Rect2:
	return Rect2(size.x - SHEET + 40, size.y - 100, 420, 56)


func _level_button(i: int) -> Rect2:
	return Rect2(size.x - SHEET + 40 + i * 106, size.y - 150, 102, 38)


## Clique no mapa: em um alfinete, escolhe; devolve se foi no botão de partir.
func map_click(at: Vector2) -> bool:
	at = get_global_transform_with_canvas().affine_inverse() * at
	if _launch_button().has_point(at):
		return true
	for i in Missions.LEVELS.size():
		if _level_button(i).has_point(at):
			main.set_level(i)
			return false
	var best := 46.0
	var pick := -1
	for i in Missions.LIST.size():
		var d := _map_pin(Missions.LIST[i].at).distance_to(at)
		if d < best:
			best = d
			pick = i
	if pick >= 0:
		main.pick_mission(pick)
		return false
	for b: Dictionary in Themes.now.bases:
		if b != Themes.post and _map_pin(b.at).distance_to(at) < 30.0:
			main.pick_mission(Missions.suggest(b.id))
			break
	return false


func _map() -> void:
	var to := _map_goal()
	var step := 1.0 if seen.size.x == 0.0 else 1.0 - exp(-get_process_delta_time() * 6.0)
	seen = Rect2(seen.position.lerp(to.position, step), seen.size.lerp(to.size, step))
	draw_rect(Rect2(Vector2.ZERO, size), Themes.now.map_colors.sea)
	draw_texture_rect(Chart.picture(self), _map_rect(), false)
	var shade := Color(SHADE, 0.82)
	var none := Color(shade, 0.0)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 120), Vector2(0, 120)], [shade, shade, none, none])
	var m: Dictionary = Missions.LIST[main.mission]
	var near := RegionMap.has(m)
	if not (near and region):
		_text(bold, Vector2(64, 78), "Escolha a missão", 52, BONE)
		_experience(Vector2(66, 112))
	var t := Time.get_ticks_msec() * 0.001
	# rota do helicóptero até a missão escolhida
	var home := _map_pin(Themes.post.at)
	var goal := _map_pin(m.at)
	var mine := Missions.of_base(Themes.post.id)
	for b: Dictionary in Themes.now.bases: # as outras bases: apagadas, à espera
		if b != Themes.post:
			var p := _map_pin(b.at)
			draw_circle(p, 9, Color(0.05, 0.06, 0.03, 0.8))
			draw_colored_polygon([p + Vector2(0, -7), p + Vector2(6, 5), p + Vector2(-6, 5)], Color(BONE, 0.55))
			_tag(p + Vector2(0, -14), b.name.trim_prefix("Base "), 15, Color(BONE, 0.55))
	for i in Missions.LIST.size(): # as fases dos outros estados são só pontos
		if i not in mine:
			var p := _map_pin(Missions.LIST[i].at)
			draw_circle(p, 6.0, Color(0.05, 0.06, 0.03, 0.8))
			draw_circle(p, 4.0, Color(0.42, 0.56, 0.22) if Missions.best.has(Missions.LIST[i].id) else (Color(0.62, 0.58, 0.46, 0.8) if Missions.is_open(i) else Color(0.30, 0.29, 0.25, 0.9)))
	var bow := (goal - home).orthogonal() * 0.10
	var last := home
	for i in 41:
		var k := i / 40.0
		var p := home.lerp(goal, k) + bow * sin(k * PI)
		if i % 2 == 0:
			draw_line(last, p, Color(AMBER, 0.85), 3.0, true)
		last = p
	var fly := fmod(t * 0.28, 1.0)
	draw_circle(home.lerp(goal, fly) + bow * sin(fly * PI), 5.0, BONE)
	draw_circle(home, 11, Color(0.05, 0.06, 0.03, 0.9))
	draw_colored_polygon([home + Vector2(0, -9), home + Vector2(8, 6), home + Vector2(-8, 6)], BONE)
	_tag(home + Vector2(0, -20), Themes.home(), 19, BONE)
	for i: int in mine:
		var x: Dictionary = Missions.LIST[i]
		var p := _map_pin(x.at)
		var on: bool = i == main.mission
		if on:
			draw_arc(p, 24.0 + 5.0 * sin(t * 4.0), 0, TAU, 40, Color(AMBER, 0.8), 2.5, true)
		draw_circle(p, 16.0, Color(0.05, 0.06, 0.03, 0.92))
		var shut := not Missions.is_open(i)
		draw_circle(p, 13.0, (AMBER if on else Color(0.62, 0.58, 0.46)) if not shut else Color(0.36, 0.33, 0.24) if on else Color(0.24, 0.23, 0.19))
		if shut:
			_padlock(p, 1.0, AMBER if on else Color(0.62, 0.58, 0.46))
		else:
			draw_string(bold, p + Vector2(-16, 8), str(mine.find(i) + 1), HORIZONTAL_ALIGNMENT_CENTER, 32, 22, Color(0.08, 0.07, 0.03))
		_tag(p + Vector2(0, 40 if x.get("tag", 1) > 0 else -30), x.name, 21, BONE if on else DIM)
		if Missions.best.has(x.id): # já cumprida
			draw_circle(p + Vector2(14, -13), 9.0, Color(0.42, 0.56, 0.22))
			draw_polyline([p + Vector2(10, -13), p + Vector2(13, -10), p + Vector2(19, -17)], BONE, 2.5, true)
	if near and region:
		_region(m)
	var list := [[Controls.hint("A D", "← →"), "Missão"]]
	if Themes.now.bases.size() > 1:
		list.append([Controls.hint("Q E", "LB RB"), "Estado"])
	if not Controls.touching(): # a ficha ao lado já tem os botões
		list.append([Controls.hint("W S", "↑ ↓"), "Dificuldade"])
	if near and not region:
		list.append([Controls.hint("C", "X"), "Carta da região"])
	if not Controls.touching():
		list.append([Controls.hint("Enter", "A"), "Partir"])
	list.append([Controls.hint("C", "X"), "Fechar a carta"] if near and region else [Controls.hint("Esc", "B"), "Voltar à base"])
	draw_polygon([Vector2(0, size.y - 100), Vector2(size.x - SHEET, size.y - 100), Vector2(size.x - SHEET, size.y), Vector2(0, size.y)], [none, none, shade, shade])
	MenuSkin.keys(self, Vector2(56, size.y - 28), list)
	_briefing(m, mine)


## A ficha da missão, na prancheta em pé à direita do mapa.
func _briefing(m: Dictionary, mine: Array) -> void:
	var left := size.x - SHEET
	MenuSkin.sheet(self, Rect2(left - 14, -46, SHEET + 26, size.y + 60))
	var pen := MenuSkin.INK
	var soft := MenuSkin.SOFT
	var red := MenuSkin.STAMP
	var done := mine.filter(func(i: int) -> bool: return Missions.best.has(Missions.LIST[i].id)).size()
	MenuSkin.ink(self, bold, Vector2(left + 40, 66), Themes.post.region, 25, pen)
	MenuSkin.ink(self, font, Vector2(left + 40, 66), "%s   %d de %d" % [Themes.home(), done, mine.size()], 21, soft, HORIZONTAL_ALIGNMENT_RIGHT, 376)
	draw_rect(Rect2(left + 40, 76, 376, 2), Color(pen, 0.35))
	var at := Vector2(left + 40, 104)
	MenuSkin.ink(self, font, at, m.place, 24, red)
	MenuSkin.ink(self, bold, at + Vector2(0, 45), m.name, MenuSkin.fit(bold, m.name, 46, 420), pen)
	var y := at.y + 80
	var px := 23 if String(m.brief).length() < 235 else 21
	draw_multiline_string(font, Vector2(at.x, y), m.brief, HORIZONTAL_ALIGNMENT_LEFT, 420, px, -1, pen)
	y += font.get_multiline_string_size(m.brief, HORIZONTAL_ALIGNMENT_LEFT, 420, px).y + 16
	var shut := not Missions.is_open(main.mission)
	var clock := "Bloqueada. %s." % Missions.why(main.mission) if shut else "Ainda não cumprida. Vale %d de experiência" % Missions.worth(m, Missions.hard)
	if Missions.best.has(m.id):
		clock = "Cumprida em %d:%02d, no %s" % [int(Missions.best[m.id]) / 60, int(Missions.best[m.id]) % 60, Missions.LEVELS[Missions.peak.get(m.id, 1)].name]
	for f: Array in [["Objetivo", m.task], ["Condições", m.when], ["Distância", "%d km da base" % Missions.distance(main.mission)], ["Extração", Missions.way_out(m)], ["Situação", clock]]:
		MenuSkin.ink(self, font, Vector2(at.x, y), f[0], 21, soft)
		draw_multiline_string(font, Vector2(at.x + 100, y), f[1], HORIZONTAL_ALIGNMENT_LEFT, 320, 23, -1, pen if f[0] != "Situação" or not shut else red.lerp(RED, main.refused))
		y += maxf(31.0, font.get_multiline_string_size(f[1], HORIZONTAL_ALIGNMENT_LEFT, 320, 23).y + 4.0)
	MenuSkin.ink(self, font, Vector2(at.x, y), "Perigo", 21, soft)
	for i in 4:
		draw_rect(Rect2(at.x + 100 + i * 32, y - 13, 26, 12), red if i < m.level else Color(pen, 0.18))
	var n := Missions.foes(m)
	if m.has("waves"):
		for w: int in m.waves:
			n += roundi(w * float(Missions.level().foes))
	MenuSkin.ink(self, font, Vector2(at.x + 242, y), "%d inimigos" % n, 22, pen)
	y += 18
	sheet_end = y
	var room := _level_button(0).position.y - 58.0 - y
	if room > 134.0:
		for i in 3: # quem vai e com o quê
			var o := Game.squad[i]
			draw_texture_rect_region(faces, Rect2(at.x, y, 42, 42), FACES[o.id])
			MenuSkin.ink(self, bold, Vector2(at.x + 54, y + 18), o.info.name, 22, pen)
			MenuSkin.ink(self, font, Vector2(at.x + 54, y + 39), "%s  /  %s" % [o.guns[0].name, o.guns[1].name], 20, soft)
			y += 46
	elif room > 40.0: # texto comprido: só os rostos e os nomes
		for i in 3:
			var o := Game.squad[i]
			draw_texture_rect_region(faces, Rect2(at.x + i * 142, y, 38, 38), FACES[o.id])
			MenuSkin.ink(self, bold, Vector2(at.x + i * 142 + 46, y + 26), o.info.name, 21, pen)
	# dificuldade: quatro botões
	MenuSkin.ink(self, bold, Vector2(at.x, _level_button(0).position.y - 12), "Dificuldade", 22, red)
	MenuSkin.ink(self, font, Vector2(at.x + 112, _level_button(0).position.y - 12), Missions.level().note, 21, pen)
	for i in Missions.LEVELS.size():
		MenuSkin.chip(self, _level_button(i), Missions.LEVELS[i].name, i == Missions.hard)
	var b := _launch_button()
	if shut:
		b.position.x += sin(main.refused * 40.0) * 7.0 * main.refused
	MenuSkin.plate(self, b, not shut, 0, false)
	if shut:
		_padlock(b.position + Vector2(b.size.x * 0.5 - 84, 31), 1.3, DIM)
	draw_string(bold, b.position + Vector2(18 if shut else -30, 42), "Bloqueada" if shut else "Partir", HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 36, DIM if shut else MenuSkin.DARK)


## A carta da região, no lugar do mapa do estado.
func _region(m: Dictionary) -> void:
	var room := Rect2(0, 0, size.x - SHEET, size.y)
	draw_rect(room, Color(SHADE, 0.86))
	var wide := minf(room.size.x - 128.0, (room.size.y - 260.0) * 16.0 / 9.0)
	var box := Rect2(Vector2((room.size.x - wide) * 0.5, 150.0), Vector2(wide, wide * 9.0 / 16.0))
	_text(bold, Vector2(box.position.x, 78), m.name, 52, BONE)
	_text(font, Vector2(box.position.x, 118), "%s.  Carta da região, %d × %d km" % [m.place, roundi(m.region.km), roundi(m.region.km * 9.0 / 16.0)], 25, AMBER)
	RegionMap.draw(self, m, box)
	RegionMap.rule(self, m, box, Vector2(box.position.x + 22, box.end.y - 22))
	draw_rect(box, Color(BONE, 0.45), false, 2.0)
	_text(bold, Vector2(box.end.x - 40, box.position.y + 36), "N", 26, BONE)
	draw_colored_polygon([Vector2(box.end.x - 32, box.position.y + 44), Vector2(box.end.x - 24, box.position.y + 68), Vector2(box.end.x - 32, box.position.y + 62), Vector2(box.end.x - 40, box.position.y + 68)], BONE)


var sheet_end := 0.0 ## até onde o texto da ficha desceu


## Um cadeado, para as fases em que ainda não se entra.
func _padlock(p: Vector2, k: float, c: Color) -> void:
	draw_arc(p + Vector2(0, -2) * k, 4.2 * k, PI, TAU, 12, c, 2.2 * k, true)
	draw_rect(Rect2(p + Vector2(-6, -2) * k, Vector2(12, 9) * k), c)


## O degrau da equipe e quanto falta para o próximo.
func _experience(at: Vector2) -> void:
	var xp := Missions.experience()
	var r := Missions.rank(xp)
	var top := r == Missions.RANKS.size() - 1
	var from: int = Missions.RANKS[r][1]
	var to: int = xp if top else Missions.RANKS[r + 1][1]
	_text(bold, at, Missions.RANKS[r][0], 24, AMBER)
	_text(font, at + Vector2(0, 30), "%d de experiência" % xp if top else "%d de %d para %s" % [xp, to, String(Missions.RANKS[r + 1][0]).to_lower()], 22, BONE)
	draw_rect(Rect2(at + Vector2(0, 42), Vector2(330, 6)), Color(BONE, 0.18))
	draw_rect(Rect2(at + Vector2(0, 42), Vector2(330.0 * (1.0 if top else clampf(float(xp - from) / (to - from), 0.0, 1.0)), 6)), AMBER)


func _tag(at: Vector2, text: String, px: int, c: Color) -> void:
	draw_string_outline(bold, at + Vector2(-150, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 300, px, 7, Color(0.04, 0.05, 0.02, 0.85))
	draw_string(bold, at + Vector2(-150, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 300, px, c)


const NEAR_FROM := 0.66 ## em que ponto do voo a carta da região entra


## O voo até a missão: o mapa acompanha o helicóptero, visto de cima, com a rota e a distância.
func _trip() -> void:
	var m: Dictionary = Missions.LIST[main.mission]
	var u: float = main.trip
	var near := 0.0 ## com carta da região: 0 no mapa do estado, 1 já nela, onde o voo termina
	var close := 0.0
	if RegionMap.has(m):
		near = smoothstep(NEAR_FROM, NEAR_FROM + 0.12, u)
		close = smoothstep(NEAR_FROM, 1.0, u)
		u = minf(1.0, u / (NEAR_FROM + 0.06))
	var k := smoothstep(0.0, 1.0, u)
	var a := Chart.to_px(Themes.post.at)
	var b := Chart.to_px(m.at)
	var bow := (b - a).orthogonal() * 0.10
	var on := func(x: float) -> Vector2: return a.lerp(b, x) + bow * sin(x * PI)
	var here: Vector2 = on.call(k)
	# perto da base, afasta para mostrar a rota inteira e fecha de novo na chegada
	var fit := maxf(size.x / Chart.SIZE.x, size.y / Chart.SIZE.y)
	var wide := clampf(minf(size.x * 0.62 / maxf(absf(b.x - a.x), 1.0), size.y * 0.52 / maxf(absf(b.y - a.y), 1.0)), fit, fit * 1.75)
	var zoom := lerpf(fit * 1.95, wide, smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.72, 1.0, u)))
	var look := here.lerp((a + b) * 0.5, 0.75 * smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.72, 1.0, u)))
	var half := size * 0.5 / zoom
	look = look.clamp(half, Chart.SIZE - half)
	var pin := func(p: Vector2) -> Vector2: return (p - look) * zoom + size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), SHADE)
	draw_texture_rect(Chart.picture(self), Rect2(pin.call(Vector2.ZERO), Chart.SIZE * zoom), false)
	var last: Vector2 = pin.call(a)
	for i in range(1, 121): # o que já voou, cheio; o que falta, tracejado
		var x := i / 120.0
		var p: Vector2 = pin.call(on.call(x))
		if x <= k:
			draw_line(last, p, AMBER, 5.0, true)
		elif i % 4 < 2:
			draw_line(last, p, Color(BONE, 0.55), 3.0, true)
		last = p
	var t := Time.get_ticks_msec() * 0.001
	var home: Vector2 = pin.call(a)
	var goal: Vector2 = pin.call(b)
	draw_circle(home, 13, Color(0.05, 0.06, 0.03, 0.9))
	draw_colored_polygon([home + Vector2(0, -10), home + Vector2(9, 7), home + Vector2(-9, 7)], BONE)
	_tag(home + Vector2(0, -24), Themes.home(), 24, BONE)
	draw_arc(goal, 24.0 + 6.0 * sin(t * 4.0), 0, TAU, 40, Color(AMBER, 0.9), 3.0, true)
	draw_circle(goal, 15, Color(0.05, 0.06, 0.03, 0.92))
	draw_circle(goal, 11, AMBER)
	_tag(goal + Vector2(0, 78 if goal.y > home.y else -62), m.name, 26, BONE)
	var at: Vector2 = pin.call(here)
	var course: Vector2 = on.call(minf(1.0, k + 0.01)) - on.call(maxf(0.0, k - 0.01))
	if near > 0.0:
		var span := maxf(size.x, size.y * 16.0 / 9.0) * lerpf(1.0, 1.12, close)
		var box := Rect2(Vector2.ZERO, Vector2(span, span * 9.0 / 16.0))
		box.position = (size * 0.5 - RegionMap.spot(m, box)).clamp(size - box.size, Vector2.ZERO)
		RegionMap.draw(self, m, box, near)
		var end := RegionMap.spot(m, box)
		var from := end - (b - a).normalized() * size.x * 0.42
		var now := from.lerp(end, close)
		draw_line(from, now, Color(AMBER, near), 5.0, true)
		draw_dashed_line(now, end, Color(BONE, 0.55 * near), 3.0, 12.0)
		at = at.lerp(now, near)
		course = course.normalized().lerp((b - a).normalized(), near)
	var ship := _heli_top()
	var wide_ := 190.0
	for pass_ in 2: # sombra na mata, depois o helicóptero
		draw_set_transform(at + (Vector2(20, 30) if pass_ == 0 else Vector2(sin(t * 1.3), cos(t * 1.7)) * 2.0), course.angle() + PI * 0.5, Vector2.ONE * (0.9 if pass_ == 0 else 1.0))
		draw_texture_rect(ship, Rect2(Vector2.ONE * -wide_ * 0.5, Vector2.ONE * wide_), false, Color(0, 0, 0, 0.38) if pass_ == 0 else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	var h := size.y * 0.085
	draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
	draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	var shade := Color(SHADE, 0.88)
	draw_polygon([Vector2(0, size.y - h - 210), Vector2(size.x, size.y - h - 210), Vector2(size.x, size.y - h), Vector2(0, size.y - h)], [Color(shade, 0.0), Color(shade, 0.0), shade, shade])
	_text(font, Vector2(66, size.y - h - 112), "%s.  %s" % [m.place, m.when], 27, AMBER)
	_text(bold, Vector2(64, size.y - h - 54), m.name, 58, BONE)
	_text(font, Vector2(66, size.y - h - 20), m.task, 26, BONE)
	var far := Missions.distance(main.mission) * (1.0 - k)
	if near > 0.0:
		far = maxf(far, 0.42 * float(m.region.km) * (1.0 - close))
		u = main.trip
	_text(bold, Vector2(size.x - 364, size.y - h - 54), "%d km" % ceili(far) if u < 1.0 else "Chegando", 46, BONE, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	_text(font, Vector2(size.x - 364, size.y - h - 20), "até a área da missão" if u < 1.0 else "Preparando as cordas", 24, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	if u < 1.0:
		MenuSkin.key_right(self, Vector2(size.x - 64, size.y - h * 0.38), Controls.hint("Enter", "A"), "Pular")


## O helicóptero do jogo visto de cima, com as hélices girando, para a viagem no mapa.
var _top: SubViewport
func _heli_top() -> Texture2D:
	if _top == null:
		_top = SubViewport.new()
		_top.size = Vector2i(512, 512)
		_top.own_world_3d = true
		_top.transparent_bg = true
		_top.msaa_3d = Viewport.MSAA_4X
		_top.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_top)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_COLOR
		we.environment.background_color = Color(0, 0, 0, 0)
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color(0.80, 0.86, 0.90)
		we.environment.ambient_light_energy = 0.55
		_top.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-1.0, 0.7, 0)
		sun.light_energy = 1.0
		_top.add_child(sun)
		var body: Node3D = (load("res://models/helicoptero.glb") as PackedScene).instantiate()
		body.name = "corpo"
		_top.add_child(body)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 17.0
		cam.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 20, 0.0))
		_top.add_child(cam)
		cam.make_current()
	(_top.get_node("corpo/rotor") as Node3D).rotation.y = Time.get_ticks_msec() * 0.021
	return _top.get_texture()


## Parada na tela enquanto o próximo mapa é montado.
func _loading() -> void:
	if main.trip >= 0.0:
		_trip()
		return
	draw_rect(Rect2(Vector2.ZERO, size), SHADE)
	if main.mode == "missao":
		var m: Dictionary = Missions.LIST[main.mission]
		draw_texture_rect(Chart.picture(self), _map_rect(), false, Color(0.45, 0.45, 0.45))
		draw_rect(Rect2(0, size.y * 0.52, size.x, size.y * 0.48), Color(SHADE, 0.86))
		_text(font, Vector2(120, size.y * 0.62), m.place, 30, AMBER)
		_text(bold, Vector2(116, size.y * 0.62 + 84), m.name, 92, BONE)
		_text(font, Vector2(120, size.y * 0.62 + 136), m.task, 32, BONE)
		_text(font, Vector2(120, size.y * 0.62 + 190), "Voando para a área da missão...", 25, DIM)
	else:
		MenuSkin.leaves(self)
		_text(bold, Vector2(120, size.y * 0.55), Themes.home() if main.mode == "base" else "Campo de tiro", 84, BONE)
		_text(font, Vector2(124, size.y * 0.55 + 50), "Preparando...", 25, DIM)


# --- arsenal ----------------------------------------------------------------------

## O personagem em 3D à esquerda, com a arma nas mãos (stage.gd); à direita, os dados dela e
## todas as opções de uma vez.
func _arsenal() -> void:
	var ts := backdrop.get_size()
	var k := maxf(size.x / ts.x, size.y / ts.y)
	draw_texture_rect(backdrop, Rect2((size - ts * k) * 0.5, ts * k), false)
	MenuSkin.leaves(self) # atrás de quem está no palco
	if main.stage:
		draw_texture_rect(main.stage.get_texture(), Rect2(Vector2.ZERO, size), false)
	var shade := Color(SHADE, 0.85)
	var none := Color(shade, 0.0)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 130), Vector2(0, 130)], [shade, shade, none, none])
	draw_polygon([Vector2(0, size.y - 170), Vector2(size.x, size.y - 170), size, Vector2(0, size.y)], [none, none, shade, shade])
	_text(bold, Vector2(64, 92), "Arsenal", 64, BONE)
	var who: Operative = Game.squad[main.pick]
	var slot: int = main.pick_slot
	var w: Dictionary = who.guns[slot]
	for i in 3:
		var o: Operative = Game.squad[i]
		var r := _arsenal_tab(i)
		var on: bool = i == main.pick
		MenuSkin.slab(self, r, on)
		draw_texture_rect_region(faces, Rect2(r.position + Vector2(12, 8), Vector2(60, 60)), FACES[o.id], Color.WHITE if on else Color(0.7, 0.7, 0.7))
		_text(bold, r.position + Vector2(84, 46), "%d  %s" % [i + 1, o.info.name], 25, BONE if on else DIM)
	_text(bold, Vector2(64, size.y - 112), who.info.name, 58, BONE)
	_text(font, Vector2(66, size.y - 80), who.info.ability, 25, AMBER)

	var x := size.x - 784
	MenuSkin.panel(self, Rect2(x - 40, 54, 800, 792), true)
	for i in 2:
		var r := _arsenal_slot(i)
		var on := i == slot
		MenuSkin.slab(self, r, on)
		_text(font, r.position + Vector2(14, 26), ["Principal", "Secundária"][i], 21, AMBER if on else DIM)
		_text(bold, r.position + Vector2(14, 58), who.guns[i].name, 27, BONE if on else DIM)
	# a arma de perfil, sobre um claro que destaca o metal escuro
	var box := Rect2(x, 182, 720, 208)
	draw_texture_rect_region(MenuSkin.PAPER, box, Rect2(130, 300, 760, 219)) # a folha com o desenho da arma
	draw_rect(box, Color(0.10, 0.08, 0.04, 0.8), false, 3.0)
	var key := "cor_" + String(w.model)
	if not icons.has(key):
		icons[key] = load("res://art/arsenal/%s.png" % w.model)
	var t: Texture2D = icons[key]
	var room := box.grow_individual(-64, -18, -64, -18)
	# mesma escala para todas, pelo comprimento real; pistolas são ampliadas para caber
	var fit := minf(room.size.x / t.get_width(), room.size.y / t.get_height()) * (0.92 if slot == 1 else clampf(w.get("len", 950) / 1090.0, 0.6, 1.0))
	draw_texture_rect(t, Rect2(box.get_center() - t.get_size() * fit * 0.5, t.get_size() * fit), false)
	for sx: int in [-1, 1]:
		var c := _arsenal_arrow(sx).get_center()
		draw_colored_polygon(PackedVector2Array([c + Vector2(sx * 11, 0), c + Vector2(-sx * 8, -17), c + Vector2(-sx * 8, 17)]), MenuSkin.STAMP)
	var list := Arsenal.options(who.id, slot)
	var at := list.find(w.model)
	_text(bold, Vector2(x, 440), w.name, 44, BONE)
	_text(font, Vector2(x, 438), "Arma de origem" if at == 0 else "%d de %d" % [at + 1, list.size()], 23, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 720)
	# barras; o risco claro é a arma de origem, para comparar
	var base := _gun_bars(Arsenal.original(who.id, slot))
	var bars := _gun_bars(w)
	for i in bars.size():
		var p := Vector2(x, 484 + i * 33)
		_text(font, p, bars[i][0], 24, DIM)
		draw_rect(Rect2(p + Vector2(100, -13), Vector2(250, 11)), Color(BONE, 0.15))
		draw_rect(Rect2(p + Vector2(100, -13), Vector2(250 * bars[i][1], 11)), AMBER)
		if at != 0:
			draw_rect(Rect2(p + Vector2(99 + 250 * base[i][1], -17), Vector2(3, 19)), BONE)
	var facts := [["Carregador", "%d tiros" % w.mag]]
	if w.has("cal"):
		facts = [["Calibre", w.cal], ["Comprimento", "%d mm" % w.len], ["Peso", ("%.2f kg" % w.kg).replace(".", ",")], ["Disparo", "%d tiros/min" % w.rpm if w.has("rpm") else "um por clique"]] + facts
	for i in facts.size():
		var p := Vector2(x + 400, 484 + i * 33)
		_text(font, p, facts[i][0], 24, DIM)
		_text(font, p + Vector2(140, 0), facts[i][1], 24, BONE)
	for i in list.size():
		var r := _arsenal_thumb(i)
		var on := i == at
		MenuSkin.slab(self, r, on)
		_gun_thumb(list[i], r.grow(-7), BONE if on else Color(BONE, 0.62))
	if Controls.touching(): # nomes, setas e miniaturas já respondem ao toque
		MenuSkin.keys(self, Vector2(size.x * 0.32, size.y - 20), [["Btn. dir.", "Mirar"], ["Enter", "Pronto"]], true)
		return
	MenuSkin.keys(self, Vector2(size.x * 0.5, size.y - 20), [["1 2 3", "Personagem"], ["W S", "Principal ou secundária"], ["A D", "Trocar"], ["Arrastar", "Girar"], ["Btn. dir.", "Mirar"], ["Enter", "Pronto"]] if not Controls.pad
		else [["RB", "Personagem"], ["↑ ↓", "Principal ou secundária"], ["← →", "Trocar"], ["Direito", "Girar"], ["LT", "Mirar"], ["A", "Pronto"]], true)


## Dados de uma arma de 0 a 1, para as barras.
func _gun_bars(w: Dictionary) -> Array:
	var out := [["Dano", w.damage * w.get("pellets", 1) / 60.0], ["Cadência", 0.075 / w.rate], ["Precisão", clampf(1.15 - w.spread * 0.6, 0.08, 1.0)], ["Alcance", w.range / 120.0], ["Discrição", clampf(1.0 - w.noise / 45.0, 0.04, 1.0)]]
	for b: Array in out:
		b[1] = clampf(b[1], 0.0, 1.0)
	return out


## Silhueta centrada em uma caixa pequena.
func _gun_thumb(model: String, box: Rect2, c: Color) -> void:
	if not icons.has(model):
		icons[model] = load("res://art/armas/%s.png" % model)
	var t: Texture2D = icons[model]
	var s := t.get_size() * minf(box.size.x / t.get_width(), box.size.y / t.get_height())
	draw_texture_rect(t, Rect2(box.get_center() - s * 0.5, s), false, c)


func _arsenal_tab(i: int) -> Rect2:
	return Rect2(64, 128 + i * 84, 210, 76)


func _arsenal_slot(i: int) -> Rect2:
	return Rect2(size.x - 784 + i * 364, 90, 356, 76)


func _arsenal_arrow(side: int) -> Rect2:
	return Rect2(size.x - 424 + side * 330 - 28, 250, 56, 72)


## Miniaturas de todas as opções, oito por linha, em até três linhas.
func _arsenal_thumb(i: int) -> Rect2:
	return Rect2(size.x - 784 + (i % 8) * 90.6, 652 + (i / 8) * 58, 85, 53)


## Devolve se o clique acertou algum botão; fora deles, arrastar gira o personagem.
func arsenal_click(at: Vector2) -> bool:
	at = get_global_transform_with_canvas().affine_inverse() * at
	for i in 3:
		if _arsenal_tab(i).has_point(at):
			main.pick = i
			return true
	for i in 2:
		if _arsenal_slot(i).has_point(at):
			main.pick_slot = i
			return true
	for side: int in [-1, 1]:
		if _arsenal_arrow(side).has_point(at):
			main.choose(main.pick, side)
			return true
	var who: Operative = Game.squad[main.pick]
	var list := Arsenal.options(who.id, main.pick_slot)
	for i in list.size():
		if _arsenal_thumb(i).has_point(at):
			var step := i - list.find(who.guns[main.pick_slot].model)
			if step != 0:
				main.choose(main.pick, step)
			return true
	return false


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
	var y := size.y * 0.64
	if p.interact.is_empty():
		var o := p.can_pass # encostado em algo que dá para passar
		if o.has("top") and not o.has("no") and not p.aiming and not p.leap.busy() and float(o.gap) < float(o.half) + 1.1:
			_prompt(y, Controls.hint("Espaço", "A"), "Pular" if o.top <= Travessia.HOP else ("Passar por cima" if o.top <= 1.2 else "Escalar"))
		return
	if p.interact.has("blocked") and Controls.touching() and p.mount:
		Toque.prompt(self, "interact", p.interact.label)
		return
	if p.interact.has("blocked"):
		_center(font, y, p.interact.label, 28, BONE)
		return
	_prompt(y, Controls.hint("E", "X"), p.interact.label, clampf(p.interact_t / p.interact.time, 0, 1))


## A tecla e o que ela faz, no meio da tela, sobre uma plaqueta que se enche enquanto se segura.
func _prompt(y: float, key: String, what: String, k := 0.0) -> void:
	if Controls.touching():
		Toque.prompt(self, "jump" if key == "Espaço" else "interact", what, k)
		return
	var cap := maxf(34.0, bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 20.0)
	var wide := font.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	var box := Rect2(size.x * 0.5 - (cap + wide + 46.0) * 0.5, y - 32, cap + wide + 46.0, 48)
	MenuSkin.slab(self, box)
	if k > 0.0:
		draw_rect(Rect2(box.position + Vector2(12, box.size.y - 7), Vector2((box.size.x - 24.0) * k, 4)), AMBER)
	MenuSkin.cap(self, Rect2(box.position + Vector2(14, 8), Vector2(cap, 32)), key, 21, AMBER)
	_text(font, Vector2(box.position.x + cap + 28.0, y + 1), what, 28, BONE)
