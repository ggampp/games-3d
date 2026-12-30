extends Node
## Filma o jogador no campo de tiro e grava a posição de cada junta, para medir a captura por vídeo.
## godot --fixed-fps 60 --write-movie saida.avi --path . res://tests/captura_video.tscn -- <saida.json> <lado|tresquartos>
const STEPS := [["parado", 1.0, []], ["andando", 3.0, ["forward"]], ["correndo", 3.0, ["forward", "run"]], ["para", 1.0, []], ["agacha", 1.2, ["crouch"]], ["agachado", 2.0, ["forward"]], ["levanta", 1.0, ["crouch"]]]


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
	main.hud.visible = false
	var p := Game.player
	p.rotation.y = 0.0
	for o in Game.squad:
		if o != p:
			o.global_position = p.global_position + Vector3(0, 0, 25)
			o.hold_pos = o.global_position
	Game.camera.yaw = 0.0
	var eye := Camera3D.new()
	eye.fov = 35.0
	add_child(eye)
	eye.make_current()
	var from := Vector3(4.6, 0.3, 0.0) if args[1] == "lado" else Vector3(3.2, 0.5, -3.2)
	var rows := []
	for step: Array in STEPS:
		for k: String in step[2]:
			Input.action_press(k)
		for t in int(step[1] * 60.0):
			await get_tree().physics_frame
			await RenderingServer.frame_pre_draw
			var mid := p.global_position + Vector3(0, 0.95, 0)
			eye.look_at_from_position(mid + from, mid)
			var j := p.rig.global_transform * p.rig._joints
			var flat := []
			for q in j:
				flat.append_array([snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001)])
			var b := eye.global_basis
			rows.append({"n": Engine.get_frames_drawn(), "fase": step[0], "j": flat, "cam": [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z], "chao": p.global_position.y, "raiz": [p.global_position.x, p.global_position.z]})
		for k: String in step[2]:
			Input.action_release(k)
	FileAccess.open(args[0], FileAccess.WRITE).store_string(JSON.stringify(rows))
	get_tree().quit()
