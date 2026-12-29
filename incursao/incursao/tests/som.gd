extends Node
## A trilha e as falas: arquivos, faixa certa em cada momento, quem fala o quê e ninguém por cima de ninguém.
## godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/som.tscn

const TEAM := ["recarga", "abate", "ferido", "volta", "socorre", "certo", "alarme", "acampamento", "onda", "motor", "municao"]
const OWN := ["batedora_marca", "lider_morteiro", "lider_avancem", "lider_fogo", "lider_comigo", "lider_segurem", "pesado_supressao"]
const RADIO := ["pronto", "terra", "cumprido", "fuga", "onda", "vindo", "chao", "decola", "perda", "derrota", "posto", "defesa", "base"]

var fails := 0


func _ready() -> void:
	Missions.free = true
	Missions.file = "user://progresso_som.cfg"
	_files()
	(load("res://scripts/main.gd") as GDScript).set("skip_title", true) # na tela inicial o jogo está pausado
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.auto = true
	add_child(main)
	await wait(1.5)
	Game.set_physics_process(false) # as regras param: aqui só se ouve
	for e in Game.enemies:
		e.set_physics_process(false)
		e.state = Enemy.State.PATROL
	await wait(0.6)
	await _music()
	await _voices()
	await _moments()
	print("RESULTADO: %d falha(s)" % fails)
	get_tree().quit(1 if fails else 0)


func _files() -> void:
	var need: Array = OWN + RADIO.map(func(x: String) -> String: return "radio_" + x)
	for who: String in Operative.DATA:
		need += TEAM.map(func(x: String) -> String: return who + "_" + x)
	var gone := need.filter(func(x: String) -> bool: return not Falas.bank.has(x))
	check("todas as falas existem", gone.is_empty(), gone)
	var total := 0
	for id: String in Falas.bank:
		total += Falas.bank[id].size()
	check("124 gravações", total == 124, total)
	# cada fala é pedida em algum ponto do jogo
	var used := {}
	var call_ := RegEx.create_from_string("Falas\\.(?:team|mate|anyone|radio)\\(([^\\n]*)")
	var word := RegEx.create_from_string("\"([a-z]+)\"")
	for f: String in ResourceLoader.list_directory("res://scripts"):
		if f.ends_with(".gd"):
			for m in call_.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
				for w in word.search_all(m.get_string(1)):
					used[w.get_string(1)] = true
	var idle: Array = Falas.bank.keys().filter(func(id: String) -> bool: return not used.has(id.get_slice("_", 1)))
	check("toda gravação tem hora de tocar", idle.is_empty(), idle)


func _music() -> void:
	check("começa com a música da mata", Trilha.now == "mata", Trilha.now)
	Game.alarm = true
	await wait(0.5)
	check("no alarme, a do combate", Trilha.now == "combate", Trilha.now)
	check("sem ninguém atirando, mais baixa", Trilha.level() < 1.0)
	Game.enemies[0].state = Enemy.State.COMBAT
	Game.enemies[0].global_position = Game.player.global_position + Vector3(12, 0, 0)
	await wait(0.5)
	check("na luta, cheia", Trilha.level() == 1.0)
	await wait(2.5)
	check("a do combate entrou e a da mata saiu", Trilha._gain.combate > 0.9 and Trilha._gain.mata < 0.2, Trilha._gain)
	Game.phase = Game.Phase.EXTRACT
	await wait(0.5)
	check("cumprida a missão, a da fuga", Trilha.now == "fuga", Trilha.now)


func _voices() -> void:
	Falas.clear()
	var lead := Game.squad[1]
	Game.player = lead
	check("o Líder fala", Falas.team(lead, "recarga") and Falas.last == "lider_recarga", Falas.last)
	check("ninguém fala por cima", not Falas.team(Game.squad[0], "abate"))
	check("o urgente corta", Falas.team(Game.squad[2], "ferido") and Falas.last == "pesado_ferido", Falas.last)
	check("o urgente não corta outro urgente", not Falas.team(lead, "fogo"))
	await wait(3.0)
	check("a mesma fala não se repete logo", not Falas.team(Game.squad[0], "recarga"))
	check("outra fala, sim", Falas.team(Game.squad[0], "certo"))
	await wait(3.5)
	Game.squad[2].downed = true
	check("quem caiu não conversa", not Falas.team(Game.squad[2], "abate"))
	Game.squad[2].downed = false
	Falas.clear()
	Falas.radio("cumprido")
	Falas.radio("vindo")
	await wait(0.2)
	check("o rádio fala", Falas.last == "radio_cumprido", Falas.last)
	await wait(1.0)
	check("a segunda espera a primeira", Falas.last == "radio_cumprido", Falas.last)
	await wait(5.0)
	check("e depois entra", Falas.last == "radio_vindo", Falas.last)


func _moments() -> void:
	var lead := Game.squad[1]
	Falas.clear()
	lead.ammo = 3
	for i in 30: # sete em cada dez recargas são avisadas
		lead.reload_left = 0.0
		lead.start_reload()
		await get_tree().physics_frame
	check("recarregar na luta é avisado", Falas.last == "lider_recarga", Falas.last)
	Falas.clear()
	Game.phase = Game.Phase.DATA
	Game.alarm = false
	Game.raise_alarm()
	check("o alarme é gritado", Falas.last.ends_with("_alarme"), Falas.last)
	Falas.clear()
	Game.leave("Pronto!")
	await wait(1.6)
	check("o rádio manda sair", Falas.last in ["radio_cumprido", "radio_fuga"], Falas.last)
	Game.finish(false, "teste")
	await wait(0.4)
	check("no fim, o fecho", Trilha._end.stream.resource_path.ends_with("musica_derrota_1.ogg") and Trilha.now == "")
	for id: String in ["Música", "Vozes", "Ambiente"]:
		check("canal " + id, AudioServer.get_bus_index(id) > 0)
	Options.now.musica = 0
	Options.apply()
	check("música em 0 cala só a música", AudioServer.is_bus_mute(AudioServer.get_bus_index("Música")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Vozes")))


func check(what: String, ok: bool, extra: Variant = "") -> void:
	print("%s  %s %s" % ["ok   " if ok else "FALHA", what, extra])
	fails += 0 if ok else 1


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout
