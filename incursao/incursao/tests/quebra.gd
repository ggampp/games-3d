extends Node
## Cenário quebrando, quadro a quadro, com tiros de verdade.
## godot --path . res://tests/quebra.tscn [-- arvore caixa ...]   Salva res://shots/quebra_<nome>.png.

const W := 400
const H := 300

var spy: Camera3D


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	seed(3)
	get_window().size = Vector2i(W * 2, H * 2)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	main.play()
	for e in Game.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	for n in main.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	for o in Game.squad:
		o.process_mode = Node.PROCESS_MODE_DISABLED
		o.global_position = World.START
	spy = Camera3D.new()
	spy.fov = 50
	add_child(spy)
	var b := Game.world.breaks
	var only := OS.get_cmdline_user_args()
	# nome, tipo, distância da câmera, altura do alvo, tempos
	for c: Array in [["arvore", "arvore", 13.0, 3.5, [0.0, 0.7, 1.3, 1.8, 2.3, 2.8, 3.5, 6.0]], ["bambu", "bambu", 11.0, 2.5, [0.0, 0.7, 1.3, 1.8, 2.3, 3.0, 4.0, 5.0]],
		["caixa", "caixa", 4.5, 0.6, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]], ["sacos", "sacos", 5.5, 0.5, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]],
		["pedra", "pedra", 5.0, 0.5, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]], ["tronco", "tronco", 6.0, 0.5, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]],
		["lona", "lona", 9.0, 1.2, [0.0, 0.15, 0.3, 0.45, 0.6, 0.8, 1.2, 3.0]], ["mastro", "mastro", 15.0, 4.0, [0.0, 0.8, 1.4, 1.9, 2.3, 2.8, 3.5, 5.0]],
		["fogueira", "fogueira", 4.2, 0.7, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]], ["mesa", "mesa", 3.6, 0.9, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]],
		["estante", "estante", 4.4, 0.9, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]], ["suprimentos", "suprimentos", 5.5, 0.8, [0.0, 0.08, 0.2, 0.35, 0.55, 0.8, 1.2, 3.0]],
		["tora", "tora", 9.0, 0.8, [0.0, 0.08, 0.2, 0.4, 0.7, 1.0, 1.6, 3.5]]]:
		if only.size() > 0 and c[0] not in only:
			continue
		var rec := {}
		for r in b.recs: # a coisa mais perto do acampamento ou da trilha
			if c[1] in [r.kind, r.get("model", "")] and (rec.is_empty() or _rank(r) < _rank(rec)):
				rec = r
		if rec.is_empty():
			print("%s: nada para quebrar" % c[0])
			continue
		var at: Vector3 = rec.pos
		var view := Vector3(0.75, 0, 0.66)
		if c[0] == "mesa":
			view = Vector3(0.1, 0, 1)
		var eye := at + view * float(c[2]) + Vector3.UP * (1.0 + float(c[2]) * 0.12)
		for k in 12: # um lado de onde nada tape a vista
			var way := view.rotated(Vector3.UP, k * TAU / 12)
			var try := at + way * float(c[2]) + Vector3.UP * (1.0 + float(c[2]) * 0.12)
			var wide := way.cross(Vector3.UP) * 0.5
			var clear := true
			for o: Vector3 in [Vector3.ZERO, wide, -wide, wide * 3.0, -wide * 3.0]:
				var seen := b.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(try, at + o + Vector3.UP * 0.6 - way * 0.2, Game.L_WORLD))
				clear = clear and (seen.is_empty() or b.by_body.get(seen.collider, {}) == rec)
			if clear and c[0] != "mesa":
				view = way
				eye = try
				break
		for key: Vector2i in b.plants.keys():
			for p: Dictionary in b.plants[key].duplicate():
				if Geometry3D.get_closest_point_to_segment(p.pos, Vector3(eye.x, 0, eye.z), at).distance_to(p.pos) < 1.6:
					b._mow(p, 99, false)
		spy.look_at_from_position(eye, at + Vector3.UP * float(c[3]))
		spy.make_current()
		await wait(0.6)
		var shots := 0
		var half := 0
		var sheet := Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
		var from := at + view.rotated(Vector3.UP, 0.7) * 5.0 + Vector3.UP * 1.2
		while not rec.broken and shots < 400: # atira de verdade, com espalhamento
			var to := at + Vector3(randf_range(-0.35, 0.35), randf_range(0.25, 0.8) if c[0] not in ["arvore", "mastro", "bambu"] else randf_range(0.9, 1.3), randf_range(-0.35, 0.35))
			var q := PhysicsRayQueryParameters3D.create(from, from + (to - from) * 2.0, Game.L_WORLD | Game.L_PROP)
			var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
			shots += 1
			if hit:
				if b.by_body.get(hit.collider, {}) != rec and shots < 60:
					continue
				b.hit(rec.body, hit.position, hit.normal, (to - from).normalized(), 29.0)
			if rec.has("parts"): # montado em pedaços: um quadro a cada dois tiros, enquanto ainda está de pé
				if shots % 2 == 0 and half < 4 and not rec.broken:
					await wait(0.3)
					await grab(sheet, half)
					half += 1
			elif rec.hp < 60.0 and not rec.has("seen"):
				rec.seen = true
				await wait(0.05)
				await grab(sheet, 0)
			if shots % 3 == 0:
				await get_tree().physics_frame
		var t := 0.0
		for i in range(maxi(1, half), 8):
			await wait(maxf(0.02, c[4][i] - t))
			t = c[4][i]
			await grab(sheet, i)
		sheet.save_png("res://shots/quebra_%s.png" % c[0])
		print("%s: %d tiros de fuzil%s" % [c[0], shots, ", %d de %d pedaços ainda no lugar quando desabou" % [rec.parts.filter(func(p: Dictionary) -> bool: return p.on).size(), rec.parts.size()] if rec.has("parts") else ""])
	if only.is_empty() or "morteiro" in only:
		var sheet := Image.create(W * 4, H * 2, false, Image.FORMAT_RGB8)
		spy.look_at_from_position(Vector3(17, 5, -28), Vector3(7, 0.5, -42))
		await wait(0.6)
		await grab(sheet, 0)
		for i in range(1, 8):
			if i < 5:
				Game.explode(Vector3(7, 0, -40.5) + Vector3([0, -3, 3, 5][i - 1], 0, [0, 2, -3, -5][i - 1]), 6.0, 130.0)
			await wait(0.45)
			await grab(sheet, i)
		sheet.save_png("res://shots/quebra_morteiro.png")
	get_tree().quit()


func _rank(r: Dictionary) -> float:
	return Game.flat_dist(r.pos, Vector3(2, 0, -30))


func wait(secs: float) -> void:
	for i in maxi(1, int(secs * 60.0)):
		await get_tree().physics_frame


func grab(sheet: Image, i: int) -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(W, H, Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(i % 4 * W, i / 4 * H))
