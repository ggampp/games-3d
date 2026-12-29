class_name Options
extends RefCounted
## Vídeo, som e controle: o que se escolhe em Pausa > Opções. Fica em user://opcoes.cfg, fora da campanha:
## carregar um jogo ou começar outro não mexe aqui.

## id, grupo, nome, valores, padrão e explicação. Volumes, mouse e mira são números de 0 (ou 1) a 10.
const ROWS := [
	["janela", "Vídeo", "Tela", ["Janela", "Cheia"], 0, "Tela cheia usa a resolução do monitor."],
	["escala", "Vídeo", "Resolução interna", ["100%", "85%", "77%", "67%"], 0, "Desenha a mata menor e amplia. 77% rende uns 15 quadros por segundo a mais, com a imagem um pouco mais macia. Os textos não mudam."],
	["quadros", "Vídeo", "Limite de quadros", ["30", "60", "120", "Sem limite"], 1, "30 deixa o computador mais frio e silencioso."],
	["sombra", "Vídeo", "Sombras", ["Baixas", "Médias", "Altas"], 1, "Nitidez da sombra do sol."],
	["borda", "Vídeo", "Suavização de bordas", ["Desligada", "2x", "4x"], 1, "Tira o serrilhado de folhas, cercas e armas."],
	["grama", "Vídeo", "Gramado", ["Cheio", "Leve", "Desligado"], 0, "F2 também muda isto durante o jogo."],
	["geral", "Som", "Volume geral", [], 10, "Todos os sons do jogo."],
	["musica", "Som", "Música", [], 7, "A trilha, que muda conforme a missão esquenta. Em 0, fica só a mata."],
	["vozes", "Som", "Vozes", [], 10, "As falas da equipe e do rádio. O que importa também aparece escrito."],
	["ambiente", "Som", "Mata e chuva", [], 10, "Só o som de fundo: insetos, aves ao longe, vento e chuva."],
	["mouse", "Controle", "Velocidade do mouse", [], 5, "5 é a velocidade de sempre."],
	["mira", "Controle", "Mira no controle", [], 5, "Velocidade da câmera no analógico direito do controle de videogame."],
	["vibra", "Controle", "Vibração", ["Não", "Sim"], 1, "O controle treme com os tiros e com o que acerta quem você comanda."],
	["inverte", "Controle", "Inverter mira vertical", ["Não", "Sim"], 0, "Mouse ou analógico para a frente olha para baixo."],
]
const SCALES := [1.0, 0.85, 0.77, 0.67]
const LIMITS := [30, 60, 120, 0]

static var file := "user://opcoes.cfg" ## os testes usam outro
static var now := standard()


static func standard() -> Dictionary:
	var out := {}
	for r: Array in ROWS:
		out[r[0]] = r[4]
	return out


static func row(id: String) -> Array:
	return ROWS.filter(func(r: Array) -> bool: return r[0] == id)[0]


## O menor e o maior valor de uma linha.
static func span(id: String) -> Vector2i:
	var names: Array = row(id)[3]
	return Vector2i(0, names.size() - 1) if names else Vector2i(1 if id in ["mouse", "mira"] else 0, 10)


static func text(id: String) -> String:
	var names: Array = row(id)[3]
	return names[now[id]] if names else str(now[id])


static func restore() -> void:
	now = standard()
	var f := ConfigFile.new()
	if f.load(file) == OK:
		for r: Array in ROWS:
			var v: Variant = f.get_value("opcoes", r[0], r[4])
			var s := span(r[0])
			now[r[0]] = clampi(v, s.x, s.y) if v is int else r[4]
	apply()


static func save() -> void:
	var f := ConfigFile.new()
	for id: String in now:
		f.set_value("opcoes", id, now[id])
	f.save(file)


static func step(id: String, by: int) -> void:
	var s := span(id)
	var to: int = now[id] + by
	now[id] = posmod(to, s.y + 1) if row(id)[3] else clampi(to, s.x, s.y) # nomes dão a volta; números param na ponta
	apply()
	save()


static func reset() -> void:
	now = standard()
	apply()
	save()


static func apply() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != (now.janela == 1): # só quando muda: mexer sem precisar tira a janela do lugar
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if now.janela == 1 else DisplayServer.WINDOW_MODE_WINDOWED)
	root.scaling_3d_scale = SCALES[now.escala]
	Engine.max_fps = LIMITS[now.quadros]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][now.sombra], true)
	root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][now.borda]
	Grass.level = now.grama
	(Engine.get_main_loop() as SceneTree).call_group("gramado", "apply")
	_loud(0, now.geral)
	_loud(AudioServer.get_bus_index("Ambiente"), now.ambiente)
	_loud(AudioServer.get_bus_index("Música"), now.musica)
	_loud(AudioServer.get_bus_index("Vozes"), now.vozes)


static func _loud(bus: int, v: int) -> void:
	if bus >= 0:
		AudioServer.set_bus_mute(bus, v == 0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.1) / 10.0))


## Quanto a câmera gira para cada ponto do mouse, sobre o normal.
static func turn() -> Vector2:
	var k: float = now.mouse / 5.0
	return Vector2(k, -k if now.inverte == 1 else k)
