class_name PauseMenu
extends RefCounted
## O menu, na tela inicial e na pausa: a lista à esquerda e, à direita, o que a linha escolhida mostra. Cada subtela é uma página.
## Setas ou W S escolhem, Enter ou clique entra, A D muda o valor, Esc volta. main.gd entrega as teclas em
## `input` e hud.gd desenha com `draw`.

const LEFT := 100.0
const WIDE := 400.0 ## largura da lista
const TITLES := {"inicio": "Pausa", "base": "Trocar de base", "salvar": "Salvar jogo", "carregar": "Carregar jogo", "nova": "Nova campanha", "opcoes": "Opções", "comandos": "Comandos"}
const SHORT := {"Entrar na base": "ENTER", "Arsenal": "B", "Campo de tiro": "T", "Comandos": "F1"} ## atalhos mostrados na tela inicial
const PAGES := ["Em missão", "Preparação", "Controle de videogame"]
const GUIDE := [
	[
		["Movimento", ["W A S D", "Mover (também pelas setas)"], ["Shift", "Segurar para correr"], ["C / Ctrl", "Agachar ou levantar"], ["Mouse", "Olhar ao redor"], ["E", "Segurar para interagir ou reanimar"], ["Espaço", "Pular, passar por cima, escalar"]],
		["Combate", ["Btn. esq.", "Atirar"], ["Btn. dir.", "Mirar; abrigado, sai para atirar"], ["R", "Recarregar"], ["X / Roda", "Trocar de arma"], ["E", "Neutralizar por trás (segure)"], ["Q", "Usar habilidade do operador"]],
		["Equipe", ["1  2  3", "Escolher operador"], ["Tab", "Próximo operador disponível"], ["F", "Líder envia equipe ao ponto ou alvo"], ["G", "Seguir ou esperar"], ["M", "Abrir ou fechar mapa da missão"], ["N", "Exibir ou ocultar minimapa"]]
	],
	[
		["Base e mapa de missões", ["E", "Interagir na base"], ["Q / E", "Mudar de estado no mapa"], ["A / D", "Selecionar missão"], ["W / S", "Ajustar dificuldade"], ["Enter", "Partir para a missão"], ["Esc", "Fechar mapa"]],
		["Arsenal", ["B", "Abrir no início, pausa ou campo"], ["1  2  3", "Escolher operador"], ["W / S", "Arma principal ou secundária"], ["A / D", "Percorrer armas"], ["Arrastar", "Girar operador com botão esquerdo"], ["Btn. dir.", "Ver posição de mira"]],
		["Campo de tiro", ["F", "Mudar objeto de teste"], ["G", "Mudar distância"], ["T", "Próxima arma"], ["Shift + T", "Arma anterior"], ["Enter", "Repor alvos e zerar resultados"], ["Esc, T", "Pausar e voltar à base"]]
	],
	[
		["Movimento", ["Esquerdo", "Analógico: andar e dirigir"], ["L3", "Apertar para correr"], ["Direito", "Analógico: olhar e mirar"], ["A", "Pular, passar por cima, escalar"], ["B", "Agachar ou levantar"], ["X", "Segurar para interagir ou reanimar"]],
		["Combate", ["RT", "Atirar"], ["LT", "Mirar; abrigado, sai para atirar"], ["X", "Recarregar, longe de algo a usar"], ["Y", "Trocar de arma"], ["LB", "Usar habilidade do operador"], ["RB", "Próximo operador disponível"]],
		["Equipe e telas", ["↑", "Líder envia equipe ao ponto ou alvo"], ["↓", "Seguir ou esperar"], ["←", "Exibir ou ocultar minimapa"], ["View", "Mapa da missão; na base, este guia"], ["Start", "Pausar"], ["A  /  B", "Nos menus: escolher e voltar"]]
	]
]
const PAD_NOTES := [["Nas telas", "Direcional ou analógico escolhe. LB e RB mudam de estado no mapa."], ["Campo de tiro", "↑ objeto, ↓ distância, → arma, ← arsenal, View repõe."], ["Ajustes", "Mira e vibração ficam em Opções."]]
const NOTES := [["Veículos", "E para subir ou descer. WASD para dirigir."], ["Helicóptero", "Segure E para embarcar. Enter pula o voo."], ["Exibição", "F2 alterna a densidade do gramado."]]

var main: Node
var root := "inicio" ## a lista principal: "inicio" na pausa, "titulo" na tela inicial
var page := "inicio"
var at := 0
var ask := {} ## pergunta aberta: text, note, yes (o texto do botão), act; `sure` diz qual botão está aceso
var said := "" ## aviso no rodapé: "Jogo salvo na vaga 2."
var _was := 0 ## linha da pausa de onde se entrou na subtela


func _init(owner_: Node) -> void:
	main = owner_


func open(where := "inicio") -> void:
	root = where
	page = where
	at = 0
	_was = 0
	ask = {}
	said = ""


func enter(where: String) -> void:
	if page == root:
		_was = at
	page = where
	at = 0
	said = ""
	if where == "base":
		at = Themes.now.bases.find(Themes.post)
	elif where == "nova":
		at = Missions.hard
	elif where == "comandos" and Controls.pad:
		at = 2


func back() -> void:
	if page == root:
		if root == "inicio":
			main.play()
		return
	page = root
	at = _was
	said = ""


# --- as linhas de cada página --------------------------------------------------------------

## Cada linha: text; act (Enter); step (A D); value (à direita); head (título do grupo, acima dela).
func rows() -> Array:
	match page:
		"base":
			return Themes.now.bases.map(func(b: Dictionary) -> Dictionary: return {"text": b.name, "value": b.state, "act": _move_to.bind(b)})
		"salvar":
			return range(1, Campaign.SLOTS + 1).map(func(i: int) -> Dictionary: return {"text": "Vaga %d" % i, "value": _stamp(i), "act": _save.bind(i)})
		"carregar":
			return range(1, Campaign.SLOTS + 1).map(func(i: int) -> Dictionary: return {"text": "Vaga %d" % i, "value": _stamp(i), "act": _load.bind(i)}) + [{"text": "Cópia automática", "value": _stamp(0), "act": _load.bind(0)}]
		"nova":
			return range(Missions.LEVELS.size()).map(func(i: int) -> Dictionary: return {"text": Missions.LEVELS[i].name, "act": _fresh.bind(i)})
		"opcoes":
			var out := []
			var group := ""
			for r: Array in Options.ROWS:
				out.append({"text": r[2], "value": Options.text(r[0]), "step": func(by: int) -> void: Options.step(r[0], by), "id": r[0], "head": r[1] if r[1] != group else ""})
				group = r[1]
			return out + [{"text": "Voltar ao padrão", "act": Options.reset, "head": " "}]
		"comandos":
			return PAGES.map(func(k: String) -> Dictionary: return {"text": k})
		"titulo":
			return [{"text": "Entrar na base", "act": main.play}, {"text": TITLES.nova, "act": enter.bind("nova")}, {"text": TITLES.carregar, "act": enter.bind("carregar")},
				{"text": "Arsenal", "act": main._open_arsenal}, {"text": "Campo de tiro", "act": main.go.bind("campo")},
				{"text": TITLES.opcoes, "act": enter.bind("opcoes")}, {"text": TITLES.comandos, "act": enter.bind("comandos")}] + _talk() + [{"text": "Sair do jogo", "act": _quit}]
	var out := [{"text": "Continuar", "act": main.play}]
	match main.mode:
		"missao":
			out.append({"text": "Reiniciar missão", "act": _confirm.bind("Reiniciar a missão?", "Ela recomeça do início, com a chegada da equipe." if main.air else "Ela recomeça do início.", "Reiniciar", main._restart)})
			out.append({"text": "Voltar à base", "act": _leave})
		"campo":
			out.append({"text": "Recomeçar o campo", "act": main._restart})
			out.append({"text": "Voltar à base", "act": _leave})
		"base":
			out.append({"text": "Campo de tiro", "act": main.go.bind("campo")})
			if Themes.now.bases.size() > 1:
				out.append({"text": "Trocar de base", "act": enter.bind("base")})
	out.append({"text": "Arsenal", "act": main._open_arsenal})
	for id: String in ["salvar", "carregar", "nova", "opcoes", "comandos"]:
		var line := {"text": TITLES[id], "act": enter.bind(id)}
		if id == "salvar":
			line.head = " "
		elif id == "opcoes":
			line.head = " "
		out.append(line)
	out += _talk()
	out.append({"text": "Tela inicial", "act": _to_title, "head": " "})
	out.append({"text": "Sair do jogo", "act": _quit})
	return out


## Mensagens para quem fez o jogo; só nas versões de teste (contato.gd).
func _talk() -> Array:
	return [{"text": Contato.title(), "act": Contato.show_screen}] if Contato.active else []


func _stamp(slot: int) -> String:
	var s := Campaign.summary(slot)
	return s.when.get_slice(",", 0) if s else "Vazia"


# --- o que cada linha faz ------------------------------------------------------------------

func _confirm(text: String, note: String, yes: String, act: Callable) -> void:
	ask = {"text": text, "note": note, "yes": yes, "act": act, "sure": false}


func _in_mission() -> bool:
	return main.mode == "missao"


func _leave() -> void:
	if _in_mission():
		_confirm("Abandonar a missão?", "A equipe volta à base, e a missão não conta como cumprida.", "Abandonar", main.go.bind("base"))
	else:
		main.go("base")


func _to_title() -> void:
	_confirm("Voltar à tela inicial?", "A missão em andamento se perde. As já cumpridas estão guardadas." if _in_mission() else "O progresso está guardado.", "Voltar", main.go.bind("base", true))


func _quit() -> void:
	_confirm("Sair do jogo?", "A missão em andamento se perde. As já cumpridas estão guardadas." if _in_mission() else "O progresso está guardado.", "Sair", main.get_tree().quit)


func _move_to(b: Dictionary) -> void:
	if b == Themes.post:
		said = "A equipe já está aqui."
		return
	Themes.move_to(b.id)
	main.mission = Missions.suggest(b.id)
	Missions.save()
	main.go("base")


func _save(slot: int) -> void:
	if Campaign.summary(slot):
		_confirm("Salvar por cima da vaga %d?" % slot, "O que está nela se perde.", "Salvar", _save_now.bind(slot))
	else:
		_save_now(slot)


func _save_now(slot: int) -> void:
	said = "Jogo salvo na vaga %d." % slot if Campaign.write(slot) else "Não foi possível gravar o arquivo."


func _load(slot: int) -> void:
	if Campaign.summary(slot).is_empty():
		said = "Esta vaga está vazia."
		return
	var note := "A campanha atual vai para a cópia automática." if slot else "A campanha atual se perde. Salve antes em uma vaga, se quiser ficar com ela."
	_confirm("Carregar a vaga %d?" % slot if slot else "Carregar a cópia automática?", ("A missão em andamento se perde. " if _in_mission() else "") + note, "Carregar", _load_now.bind(slot))


func _load_now(slot: int) -> void:
	if Campaign.read(slot):
		main.mission = Missions.suggest(Themes.post.id)
		main.go("base")
	else:
		said = "Não foi possível ler o arquivo."


func _fresh(level: int) -> void:
	_confirm("Começar do zero, no nível %s?" % Missions.LEVELS[level].name, "Nenhuma fase cumprida e as armas de origem. A campanha atual vai para a cópia automática, em Carregar jogo.", "Começar", _fresh_now.bind(level))


func _fresh_now(level: int) -> void:
	Campaign.fresh(level)
	main.mission = Missions.suggest(Themes.post.id)
	main.go("base")


# --- teclas e mouse --------------------------------------------------------------------------

func input(event: InputEvent, hud: Hud) -> void:
	var spot := Vector2.INF
	if event is InputEventMouse:
		spot = hud.get_global_transform_with_canvas().affine_inverse() * (event as InputEventMouse).position
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if ask:
		_answer(event, hud, spot, click)
		return
	if event.is_action_pressed("guide"):
		if page == "comandos":
			back()
		else:
			enter("comandos")
		return
	if page == "comandos":
		var flip := event.is_action_pressed("left") or event.is_action_pressed("right") or event.is_action_pressed("confirm") or event.is_action_pressed("forward") or event.is_action_pressed("back")
		if event.is_action_pressed("pause") or click and back_box(hud).has_point(spot):
			back()
		elif flip or click and next_box(hud).has_point(spot):
			at = posmod(at + (-1 if event.is_action_pressed("left") or event.is_action_pressed("forward") else 1), PAGES.size())
			Sfx.play("click", -10.0)
		return
	var list := rows()
	if event is InputEventMouseMotion:
		var over := _over(list, spot)
		if over >= 0 and over != at:
			at = over
			said = ""
		return
	if click:
		if page != "titulo" and back_box(hud).has_point(spot):
			back()
			return
		var over := _over(list, spot)
		if over < 0:
			return
		at = over
		if list[at].has("step"): # à esquerda do valor diminui; à direita, aumenta
			_change(list[at], -1 if spot.x < _value_x(hud) else 1)
		elif list[at].has("act"):
			_press(list[at])
		return
	var move := int(event.is_action_pressed("back", true)) - int(event.is_action_pressed("forward", true))
	if move:
		at = posmod(at + move, list.size())
		said = ""
		Sfx.play("click", -10.0)
		return
	var turn := int(event.is_action_pressed("right", true)) - int(event.is_action_pressed("left", true))
	if turn and list[at].has("step"):
		_change(list[at], turn)
	elif event.is_action_pressed("confirm"):
		if list[at].has("act"):
			_press(list[at])
		elif list[at].has("step"):
			_change(list[at], 1)
	elif event.is_action_pressed("pause"):
		back()
	elif turn and page == "titulo": # na tela inicial, A e D trocam a base em que se entra
		main._next_place(turn)
	elif page == root: # atalhos de antes
		if event.is_action_pressed("arsenal"):
			main._open_arsenal()
		elif event.is_action_pressed("range"):
			if main.mode == "base":
				main.go("campo")
			else:
				_leave()


func _press(line: Dictionary) -> void:
	Sfx.play("click", -4.0)
	(line.act as Callable).call()


func _change(line: Dictionary, by: int) -> void:
	(line.step as Callable).call(by)
	Sfx.play("click", -4.0)


func _answer(event: InputEvent, hud: Hud, spot: Vector2, click: bool) -> void:
	if event is InputEventMouseMotion:
		for i in 2:
			if ask_box(hud, i).has_point(spot):
				ask.sure = i == 1
		return
	if click:
		if ask_box(hud, 1).has_point(spot):
			_yes()
		elif ask_box(hud, 0).has_point(spot):
			ask = {}
	elif event.is_action_pressed("left") or event.is_action_pressed("right"):
		ask.sure = not ask.sure
	elif event.is_action_pressed("pause"):
		ask = {}
	elif event.is_action_pressed("confirm"):
		if ask.sure:
			_yes()
		else:
			ask = {}


func _yes() -> void:
	var act: Callable = ask.act
	ask = {}
	Sfx.play("click", -4.0)
	act.call()


# --- desenho -----------------------------------------------------------------------------------

func _tall() -> float:
	return 31.0 if page == "opcoes" else ((44.0 if Contato.active else 49.0) if page == "titulo" else (43.0 if Contato.active else 46.0))


## Onde começa a lista da tela inicial.
static func title_top(high: float) -> float:
	return high * 0.5 - 22.0


## Retângulos das linhas, com um respiro (ou o título do grupo) onde há `head`.
func boxes(list: Array) -> Array:
	var out := []
	var y := 212.0
	if page == "titulo":
		return range(list.size()).map(func(i: int) -> Rect2: return Rect2(80, title_top(main.hud.size.y) + i * _tall(), 414, _tall() - 6.0))
	for i in list.size():
		var head: String = list[i].get("head", "")
		if head == " ":
			y += 14.0
		elif head:
			y += (38.0 if i else 24.0) if page == "opcoes" else (46.0 if i else 30.0)
		out.append(Rect2(LEFT, y, WIDE if page != "opcoes" else 640.0, _tall() - 4.0))
		y += _tall()
	return out


func _over(list: Array, spot: Vector2) -> int:
	var all := boxes(list)
	for i in all.size():
		if (all[i] as Rect2).has_point(spot):
			return i
	return -1


func _value_x(_hud: Hud) -> float:
	return LEFT + 520.0


func back_box(h: Hud) -> Rect2:
	return Rect2(LEFT, h.size.y - 92, 168, 46)


func next_box(h: Hud) -> Rect2:
	return Rect2(h.size.x - LEFT - 300, h.size.y - 92, 300, 46)


func ask_box(h: Hud, i: int) -> Rect2:
	var c := h.size * 0.5
	return Rect2(c.x - 250 + i * 256, c.y + 58, 244, 54)


func draw(h: Hud) -> void:
	if page == "titulo":
		_cover(h)
		if ask:
			_question(h)
		return
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(Hud.SHADE, 0.93 if page == "comandos" else (0.90 if root == "titulo" else 0.84)))
	h._text(h.bold, Vector2(LEFT, 152), TITLES[page], 72, Hud.BONE)
	h.draw_rect(Rect2(LEFT, 176, 64, 4), Hud.AMBER)
	if page == "comandos":
		_guide(h)
		return
	var list := rows()
	at = clampi(at, 0, list.size() - 1)
	var all := boxes(list)
	for i in list.size():
		_row(h, list[i], all[i], i == at)
	var side := Rect2(LEFT + WIDE + 100, 212, h.size.x - LEFT * 2 - WIDE - 100, h.size.y - 212 - 130)
	match page:
		"inicio": _status(h, side)
		"base": _base(h, side, Themes.now.bases[at])
		"salvar": _slot(h, side, Campaign.summary(at + 1), "O jogo guarda sozinho cada missão cumprida. Uma vaga guarda a campanha inteira neste ponto, para voltar a ela depois.")
		"carregar": _slot(h, side, Campaign.summary(0 if at == Campaign.SLOTS else at + 1), "Feita sozinha antes de carregar outra campanha ou começar uma nova." if at == Campaign.SLOTS else "")
		"nova":
			h._text(h.bold, side.position + Vector2(0, 30), Missions.LEVELS[at].name, 40, Hud.BONE)
			h._text(h.font, side.position + Vector2(0, 68), Missions.LEVELS[at].note + ".", 24, Hud.BONE)
			_wrap(h, side.position + Vector2(0, 116), "A campanha recomeça sem nenhuma fase cumprida. A dificuldade pode ser mudada depois, no mapa das missões.", side.size.x, Hud.DIM)
		"opcoes":
			if list[at].has("id"):
				_wrap(h, Vector2(LEFT + 720, all[at].position.y + 27), Options.row(list[at].id)[5], h.size.x - LEFT - 720 - 80, Hud.BONE)
	_foot(h)
	if ask:
		_question(h)


func _row(h: Hud, line: Dictionary, box: Rect2, on: bool) -> void:
	var head: String = line.get("head", "")
	if head.strip_edges():
		h._text(h.bold, Vector2(box.position.x, box.position.y - 9), head, 22, Hud.AMBER)
	if on:
		h.draw_rect(box, Hud.AMBER)
	var ink := Color(0.08, 0.07, 0.03) if on else Hud.BONE
	var slim := box.size.y < 32.0
	var base := box.position.y + box.size.y * 0.5 + (8.0 if slim else 9.0)
	h.draw_string(h.bold, Vector2(box.position.x + 14, base), line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22 if slim else 26, ink)
	if not line.has("value"):
		return
	if not line.has("step"):
		h.draw_string(h.font, Vector2(box.position.x, base), line.value, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 14, 21, ink if on else Hud.DIM)
		return
	var mid := _value_x(h)
	var id: String = line.id
	if Options.row(id)[3]:
		h.draw_string(h.font, Vector2(mid - 110, base), line.value, HORIZONTAL_ALIGNMENT_CENTER, 220, 20 if slim else 23, ink)
	else: # dez traços, cheios até o valor
		for k in 10:
			h.draw_rect(Rect2(mid - 88 + k * 18, box.get_center().y - 7, 13, 14), Color(ink, 1.0 if k < int(Options.now[id]) else 0.22))
	if on:
		for s: float in [-1.0, 1.0]:
			var p := Vector2(mid + s * 112.0, box.get_center().y)
			h.draw_colored_polygon([p + Vector2(s * 5.0, 0), p + Vector2(-s * 4.0, -7), p + Vector2(-s * 4.0, 7)], ink)


func _wrap(h: Hud, at_: Vector2, text: String, wide: float, c: Color, px := 22) -> void:
	h.draw_multiline_string(h.font, at_, text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, c)


## Como está a campanha e, na missão, o que falta fazer.
func _status(h: Hud, side: Rect2) -> void:
	var p := side.position + Vector2(0, 30)
	if _in_mission():
		var m: Dictionary = World.mission
		h._text(h.bold, p, m.name, 40, Hud.BONE)
		h._text(h.font, p + Vector2(0, 34), "%s.  %s" % [m.place, m.when], 22, Hud.DIM)
		h._text(h.bold, p + Vector2(0, 84), Game.objective_text(), 28, Hud.AMBER)
		h._text(h.font, p + Vector2(0, 118), "Tempo %d:%02d      Inimigos neutralizados: %d      Dificuldade: %s" % [int(Game.elapsed) / 60, int(Game.elapsed) % 60, Game.kills, Missions.level().name], 21, Hud.BONE)
		p.y += 186
	else:
		h._text(h.bold, p, "Campo de tiro" if main.mode == "campo" else "%s, %s" % [Themes.home(), Themes.post.state], 40, Hud.BONE)
		p.y += 60
	h._experience(p)
	h._text(h.font, p + Vector2(0, 84), "%d de %d missões cumpridas" % [Campaign.current().done, Missions.LIST.size()], 22, Hud.BONE)


## O mapa da região com as bases, a escolhida acesa.
func _base(h: Hud, side: Rect2, b: Dictionary) -> void:
	var k := minf(side.size.x / Chart.SIZE.x, (side.size.y - 110) / Chart.SIZE.y)
	h.draw_texture_rect(Chart.picture(h), Rect2(side.position, Chart.SIZE * k), false)
	h.draw_rect(Rect2(side.position, Chart.SIZE * k), Color(Hud.BONE, 0.35), false, 2.0)
	for o: Dictionary in Themes.now.bases:
		var p: Vector2 = side.position + Chart.to_px(o.at) * k
		h.draw_circle(p, 11 if o == b else 7, Color(0.05, 0.06, 0.03, 0.92))
		h.draw_circle(p, 8 if o == b else 4.5, Hud.AMBER if o == b else Hud.BONE)
		if o == b:
			h.draw_arc(p, 19, 0, TAU, 32, Hud.AMBER, 2.5, true)
	var y := side.position.y + Chart.SIZE.y * k
	var here := Missions.of_base(b.id)
	var done := here.filter(func(i: int) -> bool: return Missions.best.has(Missions.LIST[i].id)).size()
	var open_ := here.filter(func(i: int) -> bool: return Missions.is_open(i) and not Missions.best.has(Missions.LIST[i].id)).size()
	h._text(h.bold, Vector2(side.position.x, y + 44), "%s, %s" % [b.name, String(b.region).capitalize()], 32, Hud.BONE)
	h._text(h.font, Vector2(side.position.x, y + 78), "%d de %d missões cumpridas.  %s" % [done, here.size(), "A equipe está aqui." if b == Themes.post else ("Nenhuma liberada agora." if open_ == 0 else ("1 liberada." if open_ == 1 else "%d liberadas." % open_))], 22, Hud.DIM)


func _slot(h: Hud, side: Rect2, s: Dictionary, note: String) -> void:
	var p := side.position + Vector2(0, 30)
	if s.is_empty():
		h._text(h.bold, p, "Vazia", 40, Hud.DIM)
	else:
		h._text(h.bold, p, Missions.RANKS[Missions.rank(s.xp)][0], 40, Hud.BONE)
		h._text(h.font, p + Vector2(0, 38), s.when, 22, Hud.AMBER)
		var facts := [["Missões cumpridas", "%d de %d" % [s.done, Missions.LIST.size()]], ["Experiência", str(s.xp)], ["Base", "%s, %s" % [s.base.name, s.base.state]], ["Dificuldade", Missions.LEVELS[s.level].name]]
		for i in facts.size():
			h._text(h.font, p + Vector2(0, 88 + i * 36), facts[i][0], 22, Hud.DIM)
			h._text(h.font, p + Vector2(220, 88 + i * 36), facts[i][1], 22, Hud.BONE)
	if page == "salvar":
		var c := Campaign.current()
		h._text(h.bold, p + Vector2(0, 270), "Campanha atual", 24, Hud.AMBER)
		h._text(h.font, p + Vector2(0, 304), "%s, %d de experiência, %d de %d missões" % [Missions.RANKS[Missions.rank(c.xp)][0], c.xp, c.done, Missions.LIST.size()], 22, Hud.BONE)
		if _in_mission():
			note += " A missão em andamento não entra."
	_wrap(h, p + Vector2(0, 354 if page == "salvar" else 270), note, side.size.x, Hud.DIM)


## A lista sobre a capa, com o atalho de cada linha à direita.
func _cover(h: Hud) -> void:
	var list := rows()
	at = clampi(at, 0, list.size() - 1)
	var all := boxes(list)
	for i in list.size():
		var box: Rect2 = all[i]
		var on := i == at
		h.draw_rect(box, Hud.AMBER if on else Color(0.04, 0.09, 0.07, 0.86))
		h.draw_rect(box, Color(Hud.BONE, 0.9 if on else 0.20), false, 1.5)
		h.draw_string(h.bold, box.position + Vector2(20, 30), list[i].text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Hud.SHADE if on else Hud.BONE)
		if SHORT.has(list[i].text) and not Controls.pad:
			_chip(h, Rect2(box.end.x - 88, box.position.y + 7, 78, box.size.y - 14), SHORT[list[i].text], on)


func _chip(h: Hud, box: Rect2, key: String, on := false) -> void:
	h.draw_rect(box, Color(Hud.SHADE, 0.92) if on else Color(Hud.AMBER, 0.14))
	h.draw_string(h.bold, Vector2(box.position.x, box.get_center().y + 7), key, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 20, Hud.AMBER)


## O guia de comandos: duas folhas de três colunas.
func _guide(h: Hud) -> void:
	h._text(h.bold, Vector2(LEFT + 300, 152), PAGES[at], 34, Hud.AMBER)
	var wide := (h.size.x - LEFT * 2.0 + 32.0) / 3.0
	for i in 3:
		var part: Array = GUIDE[at][i]
		var x := LEFT + i * wide
		h._text(h.bold, Vector2(x, 236), part[0], 30, Hud.BONE)
		h.draw_rect(Rect2(x, 250, wide - 32.0, 2), Color(Hud.AMBER, 0.6))
		for j in range(1, part.size()):
			var p := Vector2(x, 270 + (j - 1) * 53)
			_chip(h, Rect2(p, Vector2(108, 38)), part[j][0])
			h._text(h.font, p + Vector2(122, 27), part[j][1], 20, Hud.BONE)
		var q := Vector2(x, 622)
		if at == 0:
			var id: String = ["batedora", "lider", "pesado"][i]
			h.draw_texture_rect_region(h.faces, Rect2(q, Vector2(90, 90)), Hud.FACES[id])
			h._text(h.bold, q + Vector2(108, 36), "%d   %s" % [i + 1, Operative.DATA[id].name], 26, Hud.BONE)
			h._text(h.font, q + Vector2(108, 70), "Q   " + Operative.DATA[id].ability, 22, Hud.AMBER)
		else:
			var note: Array = (NOTES if at == 1 else PAD_NOTES)[i]
			h._text(h.bold, q + Vector2(0, 30), note[0], 26, Hud.AMBER)
			_wrap(h, q + Vector2(0, 66), note[1], wide - 40.0, Hud.BONE, 21)
	_foot(h)
	var box := next_box(h)
	h.draw_rect(box, Color(Hud.BONE, 0.10))
	h._text(h.bold, box.position + Vector2(0, 31), Controls.hint("A D", "← →") + "   " + PAGES[(at + 1) % PAGES.size()], 20, Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


func _foot(h: Hud) -> void:
	var box := back_box(h)
	h.draw_rect(box, Color(Hud.BONE, 0.10))
	h._text(h.bold, box.position + Vector2(0, 31), Controls.hint("Esc", "B") + ("  Continuar" if page == "inicio" else "  Voltar"), 22, Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	var tip: String = {"opcoes": Controls.hint("A D: mudar", "← →: mudar"), "comandos": Controls.hint("F1 abre este guia durante o jogo", "")}.get(page, Controls.hint("Enter: escolher", "A: escolher"))
	h._text(h.bold if said else h.font, box.position + Vector2(196, 31), said if said else tip, 22, Hud.AMBER if said else Hud.DIM)


func _question(h: Hud) -> void:
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(0, 0, 0, 0.55))
	var c := h.size * 0.5
	var box := Rect2(c.x - 300, c.y - 130, 600, 272)
	h.draw_rect(box, Color(Hud.SHADE, 0.98))
	h.draw_rect(box, Color(Hud.AMBER, 0.7), false, 2.0)
	h._text(h.bold, box.position + Vector2(50, 62), ask.text, 32, Hud.BONE)
	_wrap(h, box.position + Vector2(50, 102), ask.note, 500, Hud.BONE, 21)
	for i in 2:
		var b := ask_box(h, i)
		var on: bool = ask.sure == (i == 1)
		h.draw_rect(b, Hud.AMBER if on else Color(Hud.BONE, 0.12))
		h.draw_string(h.bold, b.position + Vector2(0, 36), ask.yes if i else "Cancelar", HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 26, Color(0.08, 0.07, 0.03) if on else Hud.BONE)
