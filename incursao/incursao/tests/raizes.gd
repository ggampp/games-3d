extends Node
## Raízes das árvores grandes: o jogador corre contra o pé de cada uma, de oito lados, e o teste mede até onde ele entra
## na madeira que se vê, se fica preso e se a malha de navegação continua ligada.
## godot --headless --fixed-fps 60 --path . res://tests/raizes.tscn -- [fase] [antigo]
## `antigo` mede sem as raízes, para comparar. Com janela e `foto`, fotografa em res://shots/raizes_*.png.

var fails := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Arsenal.file = "user://arsenal_teste.cfg"
	Missions.file = "user://progresso_teste.cfg"
	Raizes.on = "antigo" not in args
	seed(4)
	var script := load("res://scripts/main.gd") as GDScript
	script.set("mode", "missao")
	script.set("mission", int(args[0]) - 1 if args and args[0].is_valid_int() else 0)
	var start := Time.get_ticks_msec()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	var nm: NavigationMesh = Game.world.nav.navigation_mesh
	print("carga %d ms, malha %d pontos e %d polígonos" % [Time.get_ticks_msec() - start, nm.get_vertices().size(), nm.get_polygon_count()])
	check("a malha não passa do limite", nm.get_vertices().size() < 60000)
	main.play()
	for e in Game.enemies:
		e.queue_free()
	Game.enemies.clear()
	var p := Game.player
	for o in Game.squad:
		o.set_physics_process(false)
		o.set_process(false)
		if o != p:
			o.global_position = Vector3(0, -40, 0)
	var seen := {}
	var w: World = Game.world
	for rec: Dictionary in w.breaks.recs:
		if rec.kind != "arvore" or not Flora.TREES[rec.species].get("model", false):
			continue
		var n: int = seen.get(rec.species, 0)
		if "foto" in args and (rec.species not in ["antigo", "canforeira"] or Game.flat_dist(rec.pos, World.CAMP) < 30.0):
			continue
		if n >= 3 or absf(rec.pos.x) > World.HALF_X - 12.0 or absf(rec.pos.z - 10.0) < 14.0:
			continue
		seen[rec.species] = n + 1
		await _tree(p, rec, "foto" in args and n == 0)
	for kind: String in _deep:
		var d: Array = _deep[kind]
		print("%-11s entrou na raiz até %.2f m de altura; parou a %.1f m do centro" % [kind, d[0], d[1] / maxi(1, d[2])])
		if "antigo" not in args:
			check("não atravessa a raiz alta: " + kind, d[0] < Raizes.WALL + 0.06, d[0])
			check("não fica preso nem é jogado: " + kind, d[3] == 0, d[3])
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


var _deep := {} ## espécie -> [altura da raiz no centro do corpo, soma das distâncias, quantas, presos]

func _tree(p: Operative, rec: Dictionary, photo: bool) -> void:
	var d: Array = _deep.get_or_add(rec.species, [0.0, 0.0, 0, 0])
	for k in 8:
		var out := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0)
		var from := Vector3(rec.pos.x, 0, rec.pos.z) + out * 7.5
		if Raizes.tight(from):
			continue
		from.y = Ragdoll.ground(from, true) + 0.05
		p.global_position = from
		p.velocity = Vector3.ZERO
		p.rotation.y = atan2(out.x, out.z)
		if p.pace:
			p.pace.restart()
		for t in 100: # corre para o tronco
			await get_tree().physics_frame
			p._move(-out, 6.1, 1.0 / 60.0)
			var at := p.global_position
			d[0] = maxf(d[0], _wood(at))
			if absf(at.y - Ragdoll.ground(at, true)) > 1.1:
				d[3] += 1
				print("  jogado para o alto: ", rec.species, " ", at)
				break
		d[1] += Game.flat_dist(p.global_position, rec.pos)
		d[2] += 1
		if photo and k % 2 == 0:
			await _photo(p, "%s_%d" % [rec.species, k])
		var stop := p.global_position
		for t in 60: # e consegue voltar
			await get_tree().physics_frame
			p._move(out, 6.1, 1.0 / 60.0)
		if p.global_position.distance_to(stop) < 2.0 and Game.flat_dist(p.global_position, from) > 1.0 and _wood(p.global_position) > 0.05: # longe da raiz, é outra coisa: uma lona, uma caixa
			d[3] += 1
			print("  preso: ", rec.species, " ", p.global_position, " raiz ", _wood(p.global_position))


func _wood(at: Vector3) -> float:
	return Raizes._read(at, "h")


func _photo(p: Operative, id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	p._animate(1.0 / 60.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	var side := p.global_basis.x * 3.6 + p.global_basis.z * 1.6 + Vector3.UP * 1.9
	cam.look_at_from_position(p.global_position + side, p.global_position + Vector3.UP * 0.6)
	cam.make_current()
	for i in 20:
		p._move(Vector3.ZERO, 0.0, 1.0 / 60.0)
		p._animate(1.0 / 60.0)
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/raizes_%s.png" % id)
	cam.free()


func check(what: String, ok: bool, more: Variant = "") -> void:
	print("%s  %s%s" % ["ok   " if ok else "FALHA", what, "" if ok else "  " + str(more)])
	fails += 0 if ok else 1
