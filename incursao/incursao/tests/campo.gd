extends Node
## Fotos do campo de tiro jogado de verdade: alvos, mesa de testes e placar.
## godot --path . res://tests/campo.tscn   Salva res://shots/campo_*.png.

var main: Node
var f: ShootingRange


func _ready() -> void:
	DirAccess.make_dir_absolute("res://shots")
	seed(5)
	var m: Script = load("res://scripts/main.gd")
	m.set("mode", "campo")
	main = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await secs(0.6)
	main.play()
	f = Game.world
	await secs(1.0)
	await shot("1_linha")
	await fire_at(f.steels[0].pivot.global_position + Vector3(0, -0.6, 0), 0.5)
	await shot("2_aco")
	await fire_at(f.sheets[0].at, 1.6, true)
	await shot("3_papel")
	f.set_pad(0, -1)
	for i in [5, 0, 2, 8, 10]:
		f.set_pad(posmod(i - f.pick, f.OBJECTS.size()))
		await secs(0.5)
		var tries := 0
		while not f.pad.rec.broken and tries < 8:
			await fire_at(f.pad.rec.pos + Vector3.UP * (f.pad.what.size.y * 0.5 + 0.02), 0.6, true)
			tries += 1
		await secs(0.25)
		await shot("4_mesa_%d" % i)
	Game.camera.yaw = -0.62
	Game.camera.pitch = -0.06
	await secs(0.8)
	await shot("5_objetos")
	await fire_at(f.slots[7].pos + Vector3(0, 0.5, 0), 1.6, true)
	await secs(0.3)
	await shot("6_barril")
	m.set("mode", "missao")
	get_tree().quit()


func fire_at(at: Vector3, time: float, aim := false) -> void:
	if aim:
		Input.action_press("aim")
		await secs(0.4)
	var t := 0.0
	while t < time:
		var d := at - Game.camera.eye()
		Game.camera.yaw = atan2(-d.x, -d.z)
		Game.camera.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		if t > 0.1:
			Input.action_press("fire")
		await get_tree().process_frame
		t += get_process_delta_time()
	Input.action_release("fire")
	Input.action_release("aim")


func secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func shot(id: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/campo_%s.png" % id)
