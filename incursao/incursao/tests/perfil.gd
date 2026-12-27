extends Node
## Quanto demora cada etapa da montagem do mapa de uma fase.
## godot --headless --audio-driver Dummy --path . res://tests/perfil.tscn -- 3 [tracado=estrada]

func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var theme := Themes.FIRST
	var n := 0
	for a: String in args:
		if a.begins_with("tema="):
			theme = a.trim_prefix("tema=")
		elif a.is_valid_int():
			n = int(a) - 1
	Missions.file = "user://progresso_perfil.cfg"
	Themes.use(theme)
	Missions.save()
	seed(3)
	Game.reset()
	var m: Dictionary = Missions.LIST[n].duplicate(true)
	for a: String in args:
		if a.begins_with("tracado="):
			m.tracado = a.trim_prefix("tracado=")
	Terrain.plan(m)
	var w := World.new()
	Game.world = w
	add_child(w)
	w.start = Terrain.START
	var total := 0
	for step: String in ["_begin", "_light", "_ground", "_river", "_camp", "_trees", "_landmarks", "_boulders", "_undergrowth", "_riverside", "_backdrop", "_hiding_spots", "_sun_shafts", "_extraction", "_vehicles", "_bake_navigation"]:
		var t := Time.get_ticks_msec()
		w.call(step)
		t = Time.get_ticks_msec() - t
		total += t
		print("%-18s %5d ms" % [step, t])
	print("%-18s %5d ms" % ["total", total])
	print("malha de navegação: %d vértices, de 65 mil" % (w.nav.navigation_mesh.get_vertices().size()))
	print("árvores %d, coberturas %d, moitas %d, quebráveis %d, nós %d" % [w.forest._x.size(), Game.covers.size(), Game.bushes.size(), w.breaks.recs.size(), w.get_child_count() + w.nav.get_child_count()])
	var line: Array = Terrain.PATHS[0]
	var us := 0
	for k in 120: # andando pelo rastro: o que a conferência das árvores custa por quadro
		var p: Vector2 = (line[3] as Vector2).lerp(line[4], k / 120.0)
		var t2 := Time.get_ticks_usec()
		w.forest.refresh(Vector3(p.x, 1.7, p.y), Vector3(sin(k * 0.02), 0, -cos(k * 0.02)), 1.2)
		us += Time.get_ticks_usec() - t2
	print("conferir as árvores: %.2f ms" % (us / 120e3))
	DirAccess.remove_absolute(Missions.file)
	get_tree().quit()
