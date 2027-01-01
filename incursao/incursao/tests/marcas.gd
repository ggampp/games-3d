extends Node
## Marca de tiro em cada material (scripts/marcas.gd), no campo de tiro e em fase de verdade.
## godot --path . res://tests/marcas.tscn -- [conferir | foto | medir | fase N]
## conferir: cada objeto recebe a marca dele, a lasca segue a fibra, e a marca some com o objeto. foto: res://shots/marcas.png, um quadro por objeto.
## medir: milissegundos com 220 marcas na tela e sem nenhuma. fase N: um tiro em cada tipo de objeto da fase, com foto em res://shots/marcas_fase_N.png.

const Marcas := preload("res://scripts/marcas.gd")
var args := []
var campo: ShootingRange ## nulo em fase
var main: Node
var falhas := 0
var cam := Camera3D.new()


func _ready() -> void:
	seed(5)
	args = Array(OS.get_cmdline_user_args())
	Missions.file = "user://progresso_marcas.cfg"
	Arsenal.file = "user://arsenal_marcas.cfg"
	Themes.use(Themes.FIRST)
	var script: GDScript = load("res://scripts/main.gd")
	var fase := int(args[1]) if args.size() > 1 and args[0] == "fase" else 0
	script.set("mode", "missao" if fase else "campo")
	if fase:
		script.set("mission", fase - 1)
		script.set("air", false)
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	while not main._to_split.is_empty():
		await get_tree().process_frame
	main.play()
	campo = Game.world as ShootingRange
	for n in main.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	cam.fov = 34.0
	cam.near = 0.03
	add_child(cam)
	cam.make_current()
	match args[0] if args else "conferir":
		"fase": await na_fase(fase)
		"foto": await foto()
		"conferir": await conferir()
		"medir": await medir()
	for f in [Missions.file, Arsenal.file]:
		DirAccess.remove_absolute(f)
	print("RESULTADO: %d falha(s)" % falhas)
	get_tree().quit(1 if falhas else 0)


func espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Põe o objeto `titulo` na mesa e acha o melhor lado dele: [corpo, lugar na superfície, normal, de onde vem o tiro].
func poe(titulo: String) -> Array:
	var i := ShootingRange.OBJECTS.find_custom(func(o: Dictionary) -> bool: return o.title == titulo)
	campo.set_pad(i - campo.pick, 0 - campo.far)
	await espera(0.35)
	var o: Dictionary = ShootingRange.OBJECTS[i]
	var alto: float = (o.size.y * 0.55) if o.has("size") else 1.35
	if o.get("stand", false):
		alto += 1.0
	for h: float in [alto, alto * 0.8, alto * 1.2, alto * 0.6]:
		for g: float in [0.35, 0.0, -0.35, 0.7, -0.7]:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, g)
			var alvo: Vector3 = campo.pad.pos + Vector3.UP * h
			var q := raio(alvo - dir * 5.0, alvo + dir * 1.0)
			if q and campo.breaks.by_body.has(q.collider):
				return [q.collider, q.position, q.normal, dir]
	return []


func raio(a: Vector3, b: Vector3) -> Dictionary:
	return get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Game.L_WORLD | Game.L_PROP))


func atira(l: Array, off: Vector2, dano := 0.0) -> void:
	var lado := (l[3] as Vector3).cross(Vector3.UP).normalized()
	var p: Vector3 = l[1] + lado * off.x + Vector3.UP * off.y
	var q := raio(p - l[3] * 1.6, p + l[3] * 1.2)
	if q:
		campo.breaks.hit(q.collider, q.position, q.normal, l[3], dano)


const FOTOS := ["Caixa de madeira", "Árvore comum", "Barril", "Muro de tijolos", "Sacos de areia", "Pedra", "Pilha de pneus", "Geladeira", "Vaso de barro", "Paliçada", "Tronco caído", "Jipe abandonado"]
const PONTOS := [Vector2(-0.17, 0.10), Vector2(0.06, -0.07), Vector2(0.24, 0.13)]


func foto() -> void:
	DirAccess.make_dir_absolute("res://shots")
	for o in Game.squad:
		o.visible = false
	var folha := Image.create(4 * 420, 4 * 420, false, Image.FORMAT_RGB8)
	for i in FOTOS.size() + 2:
		campo.breaks.wipe_marks()
		var l: Array
		if i < FOTOS.size():
			l = await poe(FOTOS[i])
		else: # chão de terra e de mata
			var p := Vector3(-3.0 if i == FOTOS.size() else 17.2, 1.0, -9.0)
			var q := raio(p, p - Vector3.UP * 3.0)
			l = [q.collider, q.position, q.normal, Vector3(0.0, -0.8, -0.6).normalized()] if q else []
		if l.is_empty():
			print("SEM ", i)
			continue
		if i < FOTOS.size():
			for p: Vector2 in PONTOS:
				atira(l, p * (0.45 if FOTOS[i] == "Vaso de barro" else 1.0))
		else:
			for p: Vector2 in PONTOS:
				var q := raio(l[1] + Vector3(p.x, 1, p.y) , l[1] + Vector3(p.x, -1, p.y))
				if q:
					campo.breaks.hit(q.collider, q.position, q.normal, l[3], 0.0)
		await espera(1.6)
		var n: Vector3 = l[2]
		var de: Vector3 = l[1] + (n * 0.9 + (l[3] as Vector3).cross(Vector3.UP).normalized() * 0.28 + Vector3.UP * (0.16 if i < FOTOS.size() else 0.2)).normalized() * 1.05
		cam.look_at_from_position(de, l[1], Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD)
		for f in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im = im.get_region(Rect2i((im.get_width() - im.get_height()) / 2, 0, im.get_height(), im.get_height()))
		im.resize(420, 420, Image.INTERPOLATE_LANCZOS)
		folha.blit_rect(im, Rect2i(0, 0, 420, 420), Vector2i(i % 4, i / 4) * 420)
	folha.save_png("res://shots/marcas.png")


const ESPERADO := {"Garrafa de vidro": "vidro", "Lata": "lata", "Vaso de barro": "barro", "Boneco de palha": "saco", "Caixa de madeira": "madeira", "Barril": "lata", "Botijão de gás": "lata",
	"Geladeira": "esmalte", "Pilha de pneus": "borracha", "Muro de tijolos": "tijolo", "Sacos de areia": "saco", "Pedra": "pedra", "Tronco caído": "casca", "Árvore comum": "casca", "Árvore gigante": "casca",
	"Paliçada": "casca", "Tora": "casca", "Jipe abandonado": "lata"}


func conferir() -> void:
	var b := campo.breaks
	for titulo: String in ESPERADO:
		b.wipe_marks()
		var l := await poe(titulo)
		if l.is_empty():
			print("FALHA sem alvo: ", titulo)
			falhas += 1
			continue
		var i := b._mark_i
		atira(l, Vector2.ZERO)
		if b._mark_i == i:
			print("FALHA sem marca: ", titulo)
			falhas += 1
			continue
		var t := b._marks.get_instance_transform(i)
		var nome: String = Marcas.NOMES[int(b._marks.get_instance_custom_data(i).r)]
		var lado := t.basis.x.length()
		var certo: bool = nome == ESPERADO[titulo] and lado > 0.04 and lado <= Marcas.JEITO[nome][1] * 1.01
		var veio := ""
		if Marcas.JEITO[nome][3] == "veio":
			veio = "veio a %d graus do chão" % roundi(rad_to_deg(asin(absf(t.basis.x.normalized().y))))
			certo = certo and absf(t.basis.x.normalized().y) < 0.3
		var desvio := absf((t.origin - l[1]).dot(l[2]))
		print("%s %-18s %-9s %3d cm  a %4.1f cm do colisor  %s" % ["ok   " if certo else "FALHA", titulo, nome, roundi(lado * 100), desvio * 100, veio])
		falhas += 0 if certo else 1
	for p: Array in [[Vector3(-3, 1, -9), "terra"], [Vector3(17.2, 1, -9), "capim"]]:
		var q := raio(p[0], p[0] - Vector3.UP * 3.0)
		var i := b._mark_i
		b.hit(q.collider, q.position, q.normal, Vector3.DOWN, 0.0)
		var nome: String = Marcas.NOMES[int(b._marks.get_instance_custom_data(i).r)]
		print("%s chão %-13s %s" % ["ok   " if nome == p[1] else "FALHA", p[1], nome])
		falhas += 0 if nome == p[1] else 1
	# o objeto quebrado leva as marcas; o próximo tiro pega o lugar livre sem erro
	b.wipe_marks()
	var l := await poe("Vaso de barro")
	var i := b._mark_i
	atira(l, Vector2.ZERO)
	var antes := b._marks.get_instance_transform(i).basis.x.length()
	atira(l, Vector2(0.02, 0), 9999.0)
	await espera(0.5)
	var depois := b._marks.get_instance_transform(i).basis.x.length()
	var some := antes > 0.05 and depois < 0.01
	print("%s quebrou, a marca some: %.3f -> %.3f m" % ["ok   " if some else "FALHA", antes, depois])
	falhas += 0 if some else 1
	# tiro de verdade: rajada de fuzil do soldado, com espalhamento, mais do que cabe na lista
	l = await poe("Muro de tijolos")
	b.wipe_marks()
	var arma: Dictionary = (Game.squad[0].weapon as Dictionary).duplicate()
	arma.damage = 0.0
	for k in 260:
		Game.squad[0].volley(l[1] - l[3] * 4.0 + Vector3.UP * 0.2, l[1], 3.0, arma)
	var vivas := {}
	for k in Breakables.MAX_MARKS:
		if b._marks.get_instance_transform(k).basis.x.length() > 0.02:
			var n: String = Marcas.NOMES[int(b._marks.get_instance_custom_data(k).r)]
			vivas[n] = vivas.get(n, 0) + 1
	var total := 0
	for n: String in vivas:
		total += vivas[n]
	var bom: bool = total == Breakables.MAX_MARKS and vivas.get("tijolo", 0) > 60
	print("%s 260 tiros de fuzil: %d marcas guardadas %s" % ["ok   " if bom else "FALHA", total, vivas])
	falhas += 0 if bom else 1


func medir() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for o in Game.squad:
		o.process_mode = Node.PROCESS_MODE_DISABLED
		o.visible = false
	var b := campo.breaks
	var l := await poe("Muro de tijolos")
	var de: Vector3 = l[1] + (l[2] as Vector3) * 1.5 + Vector3.UP * 0.15
	cam.fov = 50.0
	cam.look_at_from_position(de, l[1], Vector3.UP)
	var soma := {}
	for volta in 3:
		for modo: String in ["com 220 marcas", "sem marca"]:
			b.wipe_marks()
			if modo != "sem marca":
				for k in Breakables.MAX_MARKS:
					atira(l, Vector2(randf_range(-0.6, 0.6), randf_range(-0.45, 0.4)))
			await espera(2.2) # a poeira baixa
			var t := Time.get_ticks_usec()
			var n := 0
			while Time.get_ticks_usec() - t < 2500000:
				await get_tree().process_frame
				n += 1
			soma[modo] = soma.get(modo, []) + [(Time.get_ticks_usec() - t) / 1000.0 / n]
	for modo: String in soma:
		print("MEDIDA 220 tiros num muro a 1,5 m, %-15s %s ms" % [modo, soma[modo].map(func(x: float) -> String: return "%.2f" % x)])


## Um tiro em cada tipo de objeto da fase, e a foto de cada um.
func na_fase(n: int) -> void:
	DirAccess.make_dir_absolute("res://shots")
	for o in Game.squad + Game.enemies:
		o.visible = false
		o.process_mode = Node.PROCESS_MODE_DISABLED
	var b := Game.world.breaks
	var vistos := {}
	for rec: Dictionary in b.recs:
		var k: String = "%s %s" % [rec.kind, rec.get("model", "")]
		if rec.has("nomark") or rec.kind == "bambu" or vistos.has(k):
			continue
		for g in 8:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, g * TAU / 8.0)
			for h: float in [0.5, 0.25, 1.1, 1.7]:
				var alvo: Vector3 = Vector3(rec.pos.x, Ragdoll.ground(rec.pos) + h, rec.pos.z)
				var q := raio(alvo - dir * (float(rec.get("r", 1.0)) + 2.2), alvo)
				if q and is_same(b.by_body.get(q.collider, {}), rec) and not vistos.has(k):
					var i := b._mark_i
					b.hit(q.collider, q.position, q.normal, dir, 0.0)
					if b._mark_i != i:
						vistos[k] = [Marcas.NOMES[int(b._marks.get_instance_custom_data(i).r)], b._marks.get_instance_transform(i)]
	var lado := 300
	var col := 6
	var folha := Image.create(col * lado, ceili(vistos.size() / float(col)) * lado, false, Image.FORMAT_RGB8)
	await espera(2.5)
	var luz := OmniLight3D.new() # há fases de noite
	luz.omni_range = 4.0
	luz.light_energy = 0.7
	cam.add_child(luz)
	var j := 0
	for k: String in vistos:
		var t: Transform3D = vistos[k][1]
		var nz := t.basis.z.normalized()
		cam.look_at_from_position(t.origin + (nz + Vector3.UP * 0.15).normalized() * 0.95, t.origin, Vector3.UP if absf(nz.y) < 0.9 else Vector3.FORWARD)
		for f in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im = im.get_region(Rect2i((im.get_width() - im.get_height()) / 2, 0, im.get_height(), im.get_height()))
		im.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
		folha.blit_rect(im, Rect2i(0, 0, lado, lado), Vector2i(j % col, j / col) * lado)
		print("FASE %d %2d %-28s %s" % [n, j + 1, k, vistos[k][0]])
		j += 1
	folha.save_png("res://shots/marcas_fase_%d.png" % n)
