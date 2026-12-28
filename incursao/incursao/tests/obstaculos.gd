extends Node
## Pular, passar com a mão e escalar os objetos de verdade do jogo, parado, no trote, correndo e de viés.
## Mede o que se vê: mão no topo, corpo que atravessa, tranco e chegada do outro lado.
## Com `foto` e janela, em vez de medir fotografa cada gesto quadro a quadro em res://shots/obstaculo_*.jpg.
## `filme`, com --write-movie: corre a pista de obstáculos do campo de tiro.
## godot --headless --fixed-fps 60 --path . res://tests/obstaculos.tscn -- [mao|muro|pulo|nao] [lider|batedora|pesado]

const THINGS := {
	"mao": [["sacos", Vector3(3.9, 1.0, 0.8)], ["caixa", Vector3(1.08, 1.1, 1.08)], ["tronco", Vector3(4.0, 0.9, 1.0)], ["bau_municao", Vector3(1.45, 0.95, 0.80)]],
	"muro": [["paliçada", Vector3(3.3, 1.75, 0.28)], ["fardo", Vector3(3.2, 1.6, 0.95)], ["muro", Vector3(3.0, 1.4, 0.24)], ["muro", Vector3(3.0, 1.75, 0.24)], ["muro", Vector3(3.0, 2.1, 0.24)]],
	"pulo": [["tora", Vector3(3.0, 0.40, 0.40)], ["mureta", Vector3(3.0, 0.60, 0.20)], ["", Vector3.ZERO]],
	"nao": [["alto", Vector3(3.0, 2.5, 0.3)], ["largo", Vector3(3.0, 1.0, 2.4)], ["pilha", Vector3(1.08, 1.1, 1.08)]],
}
var fails := 0
var p: Operative
var home := Vector3.ZERO


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	seed(4)
	Arsenal.file = "user://arsenal_teste.cfg"
	Missions.file = "user://progresso_teste.cfg"
	(load("res://scripts/main.gd") as GDScript).set("mode", "campo")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().process_frame
	while not main._to_split.is_empty():
		await get_tree().process_frame
	main.play()
	for o in Game.squad:
		if o.id in args and o != Game.player:
			Game.switch_to(o)
	p = Game.player
	home = p.global_position + Vector3(0, 0, 0)
	for o in Game.squad:
		if o != p:
			o.global_position = home + Vector3(30, 0, 30)
	if "filme" in args:
		await _lane()
		get_tree().quit()
		return
	if "foto" in args:
		await _photos(args)
		get_tree().quit()
		return
	for part: String in THINGS:
		if part in args or not Array(args).any(func(a: String) -> bool: return THINGS.has(a)):
			for t: Array in THINGS[part]:
				for how: Array in [[0.0, 0.0], [1.0, 0.0], [2.0, 0.0], [1.0, 0.3]]:
					if part == "nao" and how[0] == 0.0 or t[0] == "" and how[1] > 0.0:
						continue
					await _try(part, t[0], t[1], how[0], how[1])
	print("RESULTADO: ", fails, " falha(s)")
	get_tree().quit(1 if fails else 0)


func need(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("   FALHA ", what)


func _put(size: Vector3, at: Vector3, yaw: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Game.L_WORLD
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	cs.shape.size = size
	b.add_child(cs)
	add_child(b)
	b.global_position = at + Vector3.UP * size.y * 0.5
	b.rotation.y = yaw
	return b


func joints(r: Rig) -> PackedVector3Array:
	var out := PackedVector3Array()
	if r._snap_t > 0.0 and r.matched_pose: # nas emendas, quem sabe a pose final é o esqueleto
		for b: String in ["LeftArm", "RightArm", "LeftUpLeg", "RightUpLeg", "Head", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot"]:
			out.append(r.sk.global_transform * r.sk.get_bone_global_pose(r._rest[b][0]).origin)
		return out
	for k in 13:
		out.append(r.global_transform * r._joints[k])
	out[4] = r.sk.global_transform * r.sk.get_bone_global_pose(r._rest["Head"][0]).origin
	return out


## `gait`: 0 parado, 1 andando, 2 correndo.
func _try(part: String, id: String, size: Vector3, gait: float, tilt: float) -> void:
	for a: String in ["forward", "run", "jump", "aim"]:
		Input.action_release(a)
	p.leap.cancel()
	p.velocity = Vector3.ZERO
	p.crouching = false
	p.global_position = home
	p.rotation.y = 0.0
	p.ammo = 30
	Game.camera.yaw = 0.0
	for i in 25:
		await get_tree().physics_frame
	var from := p.global_position
	var far: float = [size.z * 0.5 + 0.55, 6.0, 9.0][int(gait)]
	var at := from + Vector3(0, 0, -far)
	at.y = from.y - 0.0
	var made: Array[Node] = []
	if size != Vector3.ZERO:
		made.append(_put(size, at, tilt))
		if id == "pilha":
			made.append(_put(size, at + Vector3.UP * size.y, tilt))
	if gait > 0.0:
		Input.action_press("forward")
	if gait > 1.0:
		Input.action_press("run")
	var early: float = 0.0 if gait == 0.0 else (2.6 if gait == 1.0 else 4.6)
	var asked := false
	var began := -1
	var ended := -1
	var last := PackedVector3Array()
	var vel := PackedVector3Array()
	var jerk := [0.0, ""]
	var pierce := [0.0, ""]
	var quick := [0.0, ""]
	var hold := 0.0
	var wrist := 0.0
	var peak := 0.0
	var clip := {}
	var box := Transform3D(Basis(Vector3.UP, tilt), at)
	for t in 330:
		if not asked and from.distance_to(Vector3(p.global_position.x, from.y, p.global_position.z)) >= far - early - size.z * 0.5 or gait == 0.0 and t == 2:
			asked = true
			Input.action_press("jump")
		await get_tree().physics_frame
		Input.action_release("jump")
		var on := p.leap.busy()
		if on and began < 0:
			began = t
		if not on and began >= 0 and ended < 0:
			ended = t
		var now := joints(p.rig)
		peak = maxf(peak, p.global_position.y - from.y)
		if last and began >= 0 and (ended < 0 or t < ended + 25):
			var v := PackedVector3Array()
			for k in 13:
				v.append(now[k] - last[k])
				var d := v[k].length() * 1000.0
				if d > quick[0]:
					quick = [d, "t%d p%d" % [t - began, k]]
				if vel:
					var dd := (v[k] - vel[k]).length() * 1000.0
					if dd > jerk[0]:
						jerk = [dd, "t%d p%d" % [t - began, k]]
				var local := box.affine_inverse() * now[k]
				if size != Vector3.ZERO and k not in [7, 8] and absf(local.x) < size.x * 0.5 and absf(local.z) < size.z * 0.5:
					var deep := minf(size.y - local.y, size.z * 0.5 - absf(local.z)) * 1000.0
					if deep > pierce[0]:
						pierce = [deep, "t%d p%d a %.2f m" % [t - began, k, local.y]]
			vel = v
		last = now
		var c = p.leap.cross
		if c and c.tick > 12:
			for i in 2:
				if c._grip[c.tick][i] > 0.99:
					var ahead := Vector3(-0.22 if i == 0 else 0.22, -0.06, -1.0).normalized()
					var goal: Vector3 = c.frame * (c._flip(c._at("hl" if i == 0 else "hr", c.tick)) + Vector3(0, 0.02, 0.075) + ahead * 0.10)
					var n: String = ["Left", "Right"][i]
					var out := ((p.rig._turns[n + "Hand"] as Basis) * (p.rig._at(n + "HandMiddle1") - p.rig._at(n + "Hand"))).normalized()
					hold = maxf(hold, (p.rig.global_transform * (p.rig._joints[7 + i] + out * 0.10)).distance_to(goal) * 1000.0)
					wrist = maxf(wrist, rad_to_deg(out.angle_to(p.rig._joints[7 + i] - p.rig._joints[5 + i])))
		if ended >= 0 and t > ended + 45:
			break
	var name_ := "%s %.2f m, %s%s" % [id if id else "livre", size.y, ["parado", "andando", "correndo"][int(gait)], ", de viés" if tilt else ""]
	var gone := (box.affine_inverse() * p.global_position).z < -size.z * 0.5
	print("%-34s %s em %.2f s | subiu %.2f | mão a %.0f mm, pulso %.0f° | atravessa %.0f (%s) | tranco %.0f (%s) | passo %.0f (%s)" % [name_, "passou" if gone else "ficou", (ended - began) / 60.0 if began >= 0 else 0.0, peak, hold, wrist, pierce[0], pierce[1], jerk[0], jerk[1], quick[0], quick[1]])
	if part == "nao":
		need(began < 0, "não devia passar")
	else:
		need(gone and began >= 0 and ended > 0, "passa")
		need(hold < 40.0 and wrist < 105.0, "mão no topo")
		need(pierce[0] < 35.0, "não atravessa")
		need(jerk[0] < (160.0 if part == "pulo" else 130.0) and quick[0] < (330.0 if p.id == "pesado" else 300.0), "contínuo")
		need(absf(p.global_position.y - from.y) < 0.06, "volta ao chão")
	for n in made:
		n.queue_free()
	await get_tree().physics_frame


# --- fotos -----------------------------------------------------------------------------------------

const CELL := Vector2i(300, 380)
const SHOTS := [ # nome, modelo, andamento, quadros, passos entre eles
	["sacos", "sacos", 1.0, 12, 6], ["caixa", "caixa", 0.0, 12, 7], ["tronco", "tronco", 2.0, 12, 6], ["palicada", "palicada", 1.0, 16, 10], ["pulo", "", 2.0, 10, 6], ["parado", "", 0.0, 10, 7]]


func _photos(args: PackedStringArray) -> void:
	DirAccess.make_dir_absolute("res://shots")
	var main := get_child(0)
	main.hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	cam.make_current()
	for s: Array in SHOTS:
		if args.size() > 1 and s[0] not in args and not Array(args).all(func(a: String) -> bool: return a in ["foto", "lider", "batedora", "pesado"]):
			continue
		var size := {"sacos": Vector3(3.9, 1.0, 0.8), "caixa": Vector3(1.08, 1.1, 1.08), "tronco": Vector3(4.0, 0.9, 1.0), "palicada": Vector3(3.3, 1.75, 0.28), "": Vector3(0, 0, 0)}[s[1]] as Vector3
		p.leap.cancel()
		p.velocity = Vector3.ZERO
		p.global_position = home
		p.rotation.y = 0.0
		Game.camera.yaw = 0.0
		for i in 40:
			await get_tree().physics_frame
		var far: float = [size.z * 0.5 + 0.55, 6.0, 9.0][int(s[2])]
		var at := p.global_position + Vector3(0, 0, -far)
		at.y = Vehicle.height(at)
		if s[1] in ["sacos", "caixa", "tronco", "palicada"]:
			Game.world._block(s[1], size, at, 0.0, false)
			if s[1] == "tronco":
				Game.world._last_prop.scale = Vector3(2.15, 1.0, 0.95)
		elif s[1]:
			Game.world._gear(s[1], at, 0.0)
		if s[2] > 0.0:
			Input.action_press("forward")
		if s[2] > 1.0:
			Input.action_press("run")
		var began := -1
		var sheet := Image.create(CELL.x * int(s[3]) / 2, CELL.y * 4, false, Image.FORMAT_RGB8)
		var n := 0
		var asked := -1
		for t in 400:
			if t == 2 and s[2] == 0.0 or s[2] > 0.0 and Game.flat_dist(p.global_position, at) < size.z * 0.5 + [0.0, 2.4, 4.4][int(s[2])]:
				if asked < 0:
					asked = t
					Input.action_press("jump")
			await get_tree().physics_frame
			if asked >= 0 and t == asked + 3:
				Input.action_release("jump")
			if p.leap.busy() and began < 0:
				began = t
			if began >= 0 and (t - began) % int(s[4]) == 0:
				for v in 2:
					var look: Vector3 = p.global_position + Vector3(0, 0.95, 0)
					look.y = maxf(look.y, 0.95)
					cam.look_at_from_position(look + [Vector3(-4.6, 0.6, -1.6), Vector3(2.8, 1.2, -3.6)][v], look)
					await RenderingServer.frame_post_draw
					var img := get_viewport().get_texture().get_image()
					img.convert(Image.FORMAT_RGB8)
					var h := img.get_height()
					var w := h * CELL.x / CELL.y
					img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, h))
					img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
					var col := n % (int(s[3]) / 2)
					sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, (n / (int(s[3]) / 2) * 2 + v) * CELL.y))
				n += 1
				if n >= int(s[3]):
					break
		sheet.save_jpg("res://shots/obstaculo_%s_%s.jpg" % [s[0], p.id], 0.9)
		print("foto ", s[0], " ", n, " quadros, olhou ", p.leap.thing, " de ", home, " a ", p.global_position)
		for a: String in ["forward", "run"]:
			Input.action_release(a)
		for i in 90:
			await get_tree().physics_frame
		for r: Dictionary in Game.world.breaks.recs.duplicate():
			if Game.flat_dist(r.pos, at) < 0.1:
				r.node.queue_free()
				Game.world.breaks._remove(r)


## A pista do campo de tiro, de ponta a ponta: tora, sacos, caixa e paliçada, com a câmera do jogo.
func _lane() -> void:
	p.global_position = Vector3(-13.0, 0.05, ShootingRange.LINE + 1.0)
	p.rotation.y = 0.0
	Game.camera.yaw = 0.35
	Game.camera.pitch = -0.12
	Game.camera.snap()
	for i in 30:
		await get_tree().physics_frame
	var done := {}
	for t in 15 * 60:
		var next := {}
		for r: Dictionary in Game.world.breaks.recs:
			if absf(r.pos.x + 13.0) < 1.0 and r.pos.z < p.global_position.z - 0.2 and r.pos.z > -36.0 and (next.is_empty() or r.pos.z > next.pos.z):
				next = r
		Input.action_press("forward")
		if next and next.kind in ["tronco", "sacos"]:
			Input.action_press("run")
		else:
			Input.action_release("run")
		Game.camera.yaw = 0.35 + 0.55 * sin(t * 0.007)
		# a câmera gira, mas ele segue reto
		var iv := Vector3.FORWARD.rotated(Vector3.UP, -Game.camera.yaw)
		for a: Array in [["forward", -iv.z], ["back", iv.z], ["right", iv.x], ["left", -iv.x]]:
			if a[1] > 0.02:
				Input.action_press(a[0], a[1])
			else:
				Input.action_release(a[0])
		if next and not done.has(next.pos) and p.global_position.z - next.pos.z < 3.2:
			done[next.pos] = t
			Input.action_press("jump")
		await get_tree().physics_frame
		if done.values().any(func(k: int) -> bool: return t == k + 3):
			Input.action_release("jump")
		if p.global_position.z < -40.0:
			break
	print("pista: ", done.size(), " obstáculos, terminou em ", p.global_position)
