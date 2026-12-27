extends Node
## Retrato de cada mundo em texto: tudo que é montado, linha a linha. Serve para provar que uma
## mudança de estrutura não mexeu no jogo: grave antes, mude, grave de novo e compare as pastas.
## godot --headless --audio-driver Dummy --path . res://tests/retrato.tscn -- pasta_de_saida [primeiro] [último]
## Mundos: -2 base, -1 campo de tiro, 0 a 7 missões.

var out := PackedStringArray()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	Missions.file = "user://progresso_retrato%s.cfg" % (args[1] if args.size() > 1 else "")
	Arsenal.file = "user://arsenal_retrato.cfg"
	DirAccess.remove_absolute(Missions.file)
	DirAccess.make_dir_recursive_absolute(args[0])
	var script: GDScript = load("res://scripts/main.gd")
	for i in range(int(args[1]) if args.size() > 1 else -2, (int(args[2]) if args.size() > 2 else 7) + 1):
		seed(3)
		script.set("mode", "base" if i == -2 else ("campo" if i == -1 else "missao"))
		script.set("mission", maxi(i, 0))
		script.set("skip_title", true)
		var main: Node = load("res://scenes/main.tscn").instantiate()
		main.auto = i >= -1
		add_child(main)
		main.auto = true
		out = PackedStringArray()
		_write(i)
		var f := FileAccess.open("%s/%s.txt" % [args[0], "base" if i == -2 else ("campo" if i == -1 else "missao_%d" % (i + 1))], FileAccess.WRITE)
		f.store_string("\n".join(out) + "\n")
		f.close()
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	print("RETRATOS em ", args[0])
	get_tree().quit()


func line(name_: String, v: Variant) -> void:
	out.append("%s %s" % [name_, _flat(v)])


func _flat(v: Variant) -> String:
	if v is float:
		return "%.3f" % v
	if v is Vector3:
		return "(%.3f %.3f %.3f)" % [v.x, v.y, v.z]
	if v is Vector2:
		return "(%.3f %.3f)" % [v.x, v.y]
	if v is Transform3D:
		return "%s%s%s%s" % [_flat(v.basis.x), _flat(v.basis.y), _flat(v.basis.z), _flat(v.origin)]
	if v is Array:
		return "[" + ", ".join(v.map(_flat)) + "]"
	return str(v)


func _write(i: int) -> void:
	var w := Game.world
	line("lugares", [World.START, World.CAMP, World.DATA_POS, World.EXTRACTION, World.BRIDGE_X, World.ROPE_X, w.start])
	line("rastros", World.PATHS)
	line("clima", [w.clima, w.sight, w.hearing, w.wet])
	line("luz", [w.env.fog_light_color, w.env.fog_density, w.env.tonemap_exposure, w.env.ambient_light_energy])
	for r: Dictionary in w.breaks.recs:
		line("obra", [r.kind, r.pos, r.get("hp", 0)])
	for c in Game.covers:
		line("cobertura", c)
	for b in Game.bushes:
		line("moita", b)
	for x in Game.interactables:
		line("uso", [x.label, x.pos, x.radius, x.time, x.get("title", "")])
	for e in Game.enemies:
		line("inimigo", [e.look, e.gun, e.position, e.hp, e.boss, e.route])
	for v in Game.vehicles:
		line("veiculo", [v.kind, v.position, v._yaw])
	for t: Dictionary in Game.tasks + Game.depots:
		line("tarefa", t.pos)
	if w.fauna:
		for b in w.fauna.all:
			line("bicho", [b.kind, b.home])
	if w.forest:
		for k in w.forest._kind.size():
			line("arvore", [w.forest._kind[k], w.forest._trunk[k], w.forest._crown[k]])
	for n in w.get_children():
		if n is Guard:
			line("guarda", [n.look, n.gun, n.title, n.position, n.facing])
		elif n is Label3D:
			line("placa", [n.text, n.position])
		elif n is Node3D and n.scene_file_path:
			line("modelo", [n.scene_file_path, n.transform])
		elif n is MeshInstance3D:
			line("malha", [n.mesh.get_aabb().size, n.transform])
	for s: Array in w._lods:
		line("mato", [(s[0] as MultiMesh).instance_count, s[3]])
	if i >= 0:
		line("ficha", World.mission)
		var n := Missions.goals(World.mission).size()
		line("distancia", Missions.distance(i))
		for k in n:
			Game.stage = k
			for p: int in [Game.Phase.LOCATE, Game.Phase.DATA, Game.Phase.EXTRACT]:
				Game.phase = p as Game.Phase
				line("texto", [Game.objective_text(), Game.objective_pos()])
			line("dica", Missions.say(Game.goal(), "hint"))
	else:
		line("texto", Game.objective_text())
