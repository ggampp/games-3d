extends Node3D
## Vitrine das plantas de scripts/folhagem.gd e dos modelos da mata, com uma pessoa de 1,75 m para dar a medida.
## godot --path . res://tests/folhagem.tscn [-- nome da foto]   Salva res://shots/folhagem_<n>.png e diz quantos triângulos tem cada uma.

const LISTA := [
	["arbusto", [13]], ["arbusto", [6]], ["arvoreta", [12]], ["mudinhas", [7, 0.8]], ["heliconia", [8, 2]], ["leques", [7]], ["palmeirinha", [9]], ["samambaia", [9]],
	["trepada", [7]], ["epifitas", []], ["cortina", [3, 5.0, 3.2]], ["cipos", [5, 7.0]], ["raizes", [3, 1.9, 1.2]], ["galhada", [5]], ["caidas", [7, 0.9]], ["paxiuba", []],
	["copa_alta", [7, 22, 4.6, ["ramo_d", "ramo_d", "ramo_c"]]], ["copa_alta", [6, 22, 4.2, ["ramo_c", "ramo_a"]]], ["copa_alta", [7, 22, 4.6, ["ramo_d", "ramo_d", "ramo_c"], true]], ["copa_de_beira", [110]], ["copa_de_beira", [110, true]],
]


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	get_window().size = Vector2i(1600, 900)
	var world := World.new()
	add_child(world)
	world._begin()
	world._light()
	world.env.fog_enabled = false
	RenderingServer.global_shader_parameter_set("nevoa", Vector3(0, 0, 2))
	Relief.clear()
	world._mesh(world._box_mesh(Vector3(300, 1, 300)), world.mat(Color(0.16, 0.12, 0.08)), Vector3(0, -0.5, 0))
	var m := Folhagem.material(Color(1, 1, 1), 0.08)
	var x := 0.0
	var lugar := {}
	for i in LISTA.size():
		var l: Array = LISTA[i]
		var malha := Folhagem.faz(i + 3, l[0], l[1])
		var n := MeshInstance3D.new()
		n.mesh = malha
		n.material_override = m
		var copa: bool = String(l[0]).begins_with("copa")
		n.position = Vector3(x, {"cortina": 5.2, "raizes": 1.3, "epifitas": 1.2, "copa_alta": 9.0, "copa_de_beira": 6.0}.get(l[0], 0.0), 0)
		if l[0] == "trepada":
			n.scale = Vector3(0.3, 4.5, 0.3)
		add_child(n)
		lugar[i] = n.position
		print("%-14s %5d triângulos" % [l[0], malha.get_faces().size() / 3])
		x += 10.0 if copa else 4.0
	for k: Array in [["matapau", 8.0], ["balseiro", 9.0], ["tombada", 9.0]]:
		var n: Node3D = (load("res://models/%s.glb" % k[0]) as PackedScene).instantiate()
		x += 5.0
		n.position = Vector3(x, 0, 0)
		add_child(n)
		lugar[k[0]] = n.position
		x += float(k[1]) - 2.0
	for p: Vector3 in lugar.values():
		world._mesh(world._cyl(0.2, 0.2, 1.75), world.mat(Color(0.5, 0.25, 0.15)), Vector3(p.x - 1.7, 0.875, 0.6))
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.make_current()
	var vistas := [[Vector3(14, 2.6, 14), Vector3(14, 1.0, 0)], [Vector3(46, 3.2, 15), Vector3(46, 2.2, 0)], [Vector3(74, 6.0, 26), Vector3(74, 7.0, 0)], [Vector3(100, 6.0, 26), Vector3(100, 6.0, 0)],
		[Vector3(lugar.matapau.x + 8.0, 4.0, 15), Vector3(lugar.matapau.x + 8.0, 1.6, 0)], [Vector3(5.5, 1.5, 4.5), Vector3(4.0, 0.9, 0)], [Vector3(17.5, 1.5, 5), Vector3(17.5, 1.0, 0)]]
	for i in vistas.size():
		cam.look_at_from_position(vistas[i][0], vistas[i][1])
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/folhagem_%d.png" % i)
	get_tree().quit()
