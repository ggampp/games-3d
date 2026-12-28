extends Node
## A arma pendurada na base: a equipe e a guarnição, de quatro lados, paradas, andando e sentadas, e o gesto
## de soltar e de pegar a arma quadro a quadro. Mede o salto das mãos e se a arma encosta no chão.
## godot --path . res://tests/avontade.tscn [-- foto] [batedora | lider | pesado]   Fotos em res://shots/avontade_*.jpg

const CELL := Vector2i(300, 400)
var fails := 0
var shoot := false
var cam: Camera3D


func _ready() -> void:
	shoot = "foto" in OS.get_cmdline_user_args()
	Missions.file = "user://progresso_teste.cfg"
	Arsenal.file = "user://arsenal_teste.cfg"
	Options.file = "user://opcoes_teste.cfg"
	seed(4)
	var script: GDScript = load("res://scripts/main.gd")
	script.set("skip_title", true)
	script.set("mode", "base")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.auto = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.hud.visible = false
	cam = Camera3D.new()
	cam.fov = 28.0
	add_child(cam)
	await wait(0.6)
	var guards := Game.world.get_children().filter(func(n: Node) -> bool: return n is Guard)
	check("toda a guarnição está sem a arma nas mãos", guards.all(func(g: Guard) -> bool: return g.rig._sling == 1.0))
	check("a equipe já começa à vontade", Game.squad.all(func(o: Operative) -> bool: return o.rig._sling == 1.0))
	var who := Game.squad.filter(func(o: Operative) -> bool: return o.id in OS.get_cmdline_user_args())
	if who.is_empty():
		who = Game.squad.duplicate()
	if Game.squad[1] in who:
		await sheet("sentados", [Game.squad[0], Game.squad[2], guards[-1]])
		await sheet("guarda", [guards[0], guards[1], guards[3]])
	for o in Game.squad: # de pé, e daqui em diante quem anda é o teste
		o.get_up()
		o.set_physics_process(false)
		o.global_position = Vector3(60.0 + 3.0 * Game.squad.find(o), 0.05, 0.0)
	for o: Operative in who:
		_stand(o, Vector3(1.5, 0.05, 13.0))
		for f in 60:
			await get_tree().physics_frame
			_step(o, true)
		check("%s: mãos longe do punho da arma" % o.id, _reach(o) > 0.12, "%.2f m" % _reach(o))
		check("%s: a arma não encosta no chão" % o.id, _low(o) > 0.10, "%.2f m" % _low(o))
		await sheet("parado_" + o.id, [o])
		await _hands(o)
		await _walk(o, 1.7, "andando_" + o.id)
		await _walk(o, o.info.run, "correndo_" + o.id)
		await _gesture(o)
		o.global_position.x += 60.0
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _stand(o: Operative, at: Vector3) -> void:
	Game.player = o
	o.global_position = at
	o.rotation.y = 0.0
	o.velocity = Vector3.ZERO
	o.crouching = false


## Anda reto no lugar limpo, com quatro instantes da passada.
func _walk(o: Operative, speed: float, id: String) -> void:
	_stand(o, Vector3(1.5, 0.05, 17.0))
	var im: Image = null
	if shoot:
		im = Image.create(CELL.x * 4, CELL.y * 2, false, Image.FORMAT_RGB8)
	for f in 80:
		await get_tree().physics_frame
		o._tick(1.0 / 60.0)
		o._move(Vector3.FORWARD, speed, 1.0 / 60.0)
		o._animate(1.0 / 60.0)
		if shoot and f >= 40 and (f - 40) % 8 == 0 and (f - 40) / 8 < 4:
			var n := (f - 40) / 8
			await photo(im, Vector2i(n, 0), o, 0.55)
			await photo(im, Vector2i(n, 1), o, -PI / 2)
	if shoot:
		im.save_jpg("res://shots/avontade_%s.jpg" % id, 0.9)


## Pega a arma (como na chamada da missão) e a solta de novo, medindo o salto das mãos por passo.
func _gesture(o: Operative) -> void:
	_stand(o, Vector3(1.5, 0.05, 13.0))
	for part: Array in [["pega", false], ["solta", true]]:
		for f in 30:
			await get_tree().physics_frame
			_step(o, not part[1])
		var im: Image = null
		if shoot:
			im = Image.create(CELL.x * 8, CELL.y * 2, false, Image.FORMAT_RGB8)
		var last := []
		var worst := [0.0, 0.0, 0.0]
		for f in 72:
			await get_tree().physics_frame
			_step(o, part[1])
			var now := [o.rig.aims[0], o.rig.aims[1], o.rig.gun.position]
			if last:
				for i in 3:
					worst[i] = maxf(worst[i], (now[i] as Vector3).distance_to(last[i]) * 1000.0)
			last = now
			if shoot and f % 8 == 0 and f / 8 < 8:
				await photo(im, Vector2i(f / 8, 0), o, 0.5)
				await photo(im, Vector2i(f / 8, 1), o, -1.2)
		check("%s %s a arma sem salto" % [o.id, part[0]], worst.max() < 45.0, "esquerda %.0f, direita %.0f, arma %.0f mm por passo" % worst)
		if shoot:
			im.save_jpg("res://shots/avontade_%s_%s.jpg" % [part[0], o.id], 0.9)


func _step(o: Operative, ease_: bool) -> void:
	o.rig.sling = ease_
	o._want = Vector3.ZERO
	o._capture(1.0 / 60.0)
	o.rig.update(1.0 / 60.0, Vector3.ZERO, false, false, 0.0, false)


## Distância da mão mais próxima até o punho da arma.
func _reach(o: Operative) -> float:
	var g := o.rig.gun.transform
	return minf((g.origin).distance_to(o.rig.aims[0]), (g.origin).distance_to(o.rig.aims[1]))


func _low(o: Operative) -> float:
	return (o.rig.gun.global_transform * o.rig.muzzle).y - o.global_position.y


## As duas mãos de perto: por fora, pela frente e por trás.
func _hands(o: Operative) -> void:
	if not shoot:
		return
	var im := Image.create(CELL.x * 3, CELL.y * 2, false, Image.FORMAT_RGB8)
	for i in 2:
		for c in 3:
			await photo(im, Vector2i(c, i), o, [PI / 2 if i == 0 else -PI / 2, 0.2, PI][c], o.global_transform * (o.rig.aims[i] as Vector3) - Vector3.UP * 0.05, 1.3)
	im.save_jpg("res://shots/avontade_maos_%s.jpg" % o.id, 0.92)


## Cada um de quatro lados: frente, costas e os dois perfis.
func sheet(id: String, who: Array) -> void:
	if not shoot:
		return
	var im := Image.create(CELL.x * 4, CELL.y * who.size(), false, Image.FORMAT_RGB8)
	for r in who.size():
		for c in 4:
			await photo(im, Vector2i(c, r), who[r], [0.35, -PI / 2, PI - 0.3, PI / 2][c])
	im.save_jpg("res://shots/avontade_%s.jpg" % id, 0.9)


func photo(im: Image, cell: Vector2i, who: Soldier, turn: float, at := Vector3.INF, far := 4.6) -> void:
	if at == Vector3.INF:
		at = who.global_position + Vector3.UP * 0.95
	cam.look_at_from_position(at + Vector3(0, 0.076 * far, -far).rotated(Vector3.UP, who.rotation.y + turn), at)
	cam.make_current()
	get_tree().paused = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_tree().paused = false
	var shot := get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	var tall := shot.get_height()
	var wide := tall * CELL.x / CELL.y
	shot = shot.get_region(Rect2i((shot.get_width() - wide) / 2, 0, wide, tall))
	shot.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	im.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), cell * CELL)


func check(what: String, ok: bool, more: Variant = "") -> void:
	print("%s  %s  %s" % ["ok   " if ok else "FALHA", what, more])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
