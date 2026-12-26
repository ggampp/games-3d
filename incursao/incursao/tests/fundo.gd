extends Node
## Fotografa a mata vazia para o fundo do arsenal, com a mesma câmera que mostra o avatar.
## godot --path . res://tests/fundo.tscn   Salva res://shots/fundo_<n>.png; a escolhida vai, desfocada, para art/arsenal_fundo.webp.

const SPOTS := [[Vector3(0, 0, 90), 0.5], [Vector3(-4, 0, 56), -0.7], [Vector3(6, 0, 38), 2.4], [Vector3(-22, 0, -8), 1.2], [Vector3(8, 0, 73), 3.6], [Vector3(-26, 0, 43), 0.2]]


func _ready() -> void:
	seed(3)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await get_tree().create_timer(0.6).timeout
	main.play()
	main.hud.visible = false
	for s: Soldier in Game.squad + Game.enemies:
		s.visible = false
		s.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	add_child(cam)
	Stage.frame(cam)
	for n in SPOTS.size():
		var at := Relief.on(SPOTS[n][0])
		Game.squad[1].global_position = at # a mata de perto segue o jogador
		cam.global_transform = Transform3D(Basis(Vector3.UP, SPOTS[n][1]), at) * Stage.VIEW
		cam.make_current()
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/fundo_%d.png" % n)
	get_tree().quit()
