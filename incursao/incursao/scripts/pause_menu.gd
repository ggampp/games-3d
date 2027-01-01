class_name PauseMenu
extends RefCounted
## O menu, na tela inicial e na pausa: a lista à esquerda e, à direita, o que a linha escolhida mostra. Cada subtela é uma página.
## Setas ou W S escolhem, Enter ou clique entra, A D muda o valor, Esc volta. main.gd entrega as teclas em
## `input` e hud.gd desenha com `draw`. As chapas, a prancheta e as letras são de menu_skin.gd.

const LEFT := 100.0
const WIDE := 440.0 ## largura da lista
const TITLES := {"inicio": "Pausa", "base": "Trocar de base", "salvar": "Salvar jogo", "carregar": "Carregar jogo", "nova": "Nova campanha", "opcoes": "Opções", "comandos": "Comandos"}
const SHORT := {"Arsenal": "B", "Campo de tiro": "T", "Comandos": "F1"} ## atalhos mostrados na tela inicial
const PAGES := ["Em missão", "Preparação", "Controle de videogame", "Na tela"]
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
	],
	[
		["Movimento", ["Esquerda", "Pousar o dedo e empurrar: andar"], ["Mais longe", "Passar da seta: correr"], ["Direita", "Arrastar: olhar e mirar"], ["Seta baixo", "Agachar ou levantar"], ["Seta cima", "Pular, passar por cima, escalar"], ["Aviso", "Segurar para interagir ou reanimar"]],
		["Combate", ["Cartucho", "Atirar; arrastando, leva a mira"], ["Luneta", "Mirar; outro toque solta"], ["Volta", "Recarregar"], ["Arma", "Tocar nela troca de arma"], ["Círculo", "Habilidade do operador, quando cheio"], ["Aviso", "Neutralizar por trás (segure)"]],
		["Equipe e telas", ["Retrato", "Comandar esse operador"], ["Flecha", "Líder envia equipe ao ponto ou alvo"], ["Mão", "Seguir ou esperar"], ["Minimapa", "Abrir o mapa da missão"], ["Pausa", "Pausar"], ["Controle", "Pode ligar um de videogame"]]
	]
]
const GROUPS := ["Vídeo", "Som", "Controle"] ## no celular, as opções aparecem um grupo por vez
const PAD_NOTES := [["Nas telas", "Direcional ou analógico escolhe. LB e RB mudam de estado no mapa."], ["Campo de tiro", "↑ objeto, ↓ distância, → arma, ← arsenal, View repõe."], ["Ajustes", "Mira e vibração ficam em Opções."]]
const TOUCH_NOTES := [["Veículos e barcos", "O aviso sobe e desce. O direcional dirige. No barco, os retratos trocam de posto."], ["Helicóptero", "Segure o aviso para embarcar. Pular adianta o voo."], ["Exibição", "Em Opções, Vídeo, dá para deixar o jogo mais leve ou mais bonito."]]
const NOTES := [["Veículos e barcos", "E para subir ou descer. WASD para dirigir. No barco, 1, 2 e 3 trocam de posto."], ["Helicóptero", "Segure E para embarcar. Enter pula o voo."], ["Exibição", "F2 alterna a densidade do gramado."]]

var main: Node
var root := "inicio" ## a lista principal: "inicio" na pausa, "titulo" na tela inicial
var page := "inicio"
var at := 0
var group := 0 ## o de GROUPS à mostra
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
	elif where == "comandos" and Controls.touching():
		at = 3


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
			var last := ""
			for r: Array in Options.shown():
				if Controls.touching() and r[1] != GROUPS[group]:
					continue
				out.append({"text": r[2], "value": Options.text(r[0]), "step": func(by: int) -> void: Options.step(r[0], by), "id": r[0], "head": r[1] if r[1] != last and not Controls.touching() else ""})
				last = r[1]
			return out + [{"text": "Voltar ao padrão", "act": Options.reset, "head": " "}]
		"comandos":
			return PAGES.slice(0, _sheets()).map(func(k: String) -> Dictionary: return {"text": k})
		"titulo":
			return [{"text": "Entrar na base", "act": main.play}, {"text": TITLES.nova, "act": enter.bind("nova")}, {"text": TITLES.carregar, "act": enter.bind("carregar")},
				{"text": "Arsenal", "act": main._open_arsenal}, {"text": "Campo de tiro", "act": main.go.bind("campo")},
				{"text": TITLES.opcoes, "act": enter.bind("opcoes")}, {"text": TITLES.comandos, "act": enter.bind("comandos")}] + _talk() + _exit()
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
	return out + _exit()


## No celular quem fecha o jogo é o aparelho (e a Apple não aceita esse botão).
func _exit() -> Array:
	return [] if Controls.touch else [{"text": "Sair do jogo", "act": _quit}]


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
			at = posmod(at + (-1 if event.is_action_pressed("left") or event.is_action_pressed("forward") else 1), _sheets())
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


## Quantas folhas o guia tem aqui: a da tela só existe no celular.
func _sheets() -> int:
	return PAGES.size() if Controls.touch else PAGES.size() - 1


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
	if Controls.touching(): # linha de dedo, não de mouse
		return {"opcoes": 66.0, "titulo": 58.0 if Contato.active else 64.0}.get(page, 52.0 if Contato.active else 57.0)
	match page:
		"opcoes": return 34.0
		"titulo": return 44.0 if Contato.active else 49.0
	return 46.0 if Contato.active else 50.0


## Onde começa a lista da tela inicial.
static func title_top(high: float) -> float:
	return high * 0.5 - 22.0


## Retângulos das linhas, com um respiro (ou o título do grupo) onde há `head`.
func boxes(list: Array) -> Array:
	var out := []
	if page == "titulo":
		return range(list.size()).map(func(i: int) -> Rect2: return Rect2(66, title_top(main.hud.size.y) + i * _tall(), 462, _tall() - 6.0))
	var y := (196.0 if Controls.touching() else 104.0) if page == "opcoes" else 172.0
	for i in list.size():
		var head: String = list[i].get("head", "")
		if head == " ":
			y += 13.0
		elif head:
			y += 40.0 if i else 34.0
		out.append(Rect2(LEFT + 14, y, 762, _tall() - 6.0) if page == "opcoes" else Rect2(LEFT - 6, y, WIDE, _tall() - 6.0))
		y += _tall()
	return out


func _over(list: Array, spot: Vector2) -> int:
	var all := boxes(list)
	for i in all.size():
		if (all[i] as Rect2).has_point(spot):
			return i
	return -1


func _value_x(_hud: Hud) -> float:
	return LEFT + 562.0


func back_box(h: Hud) -> Rect2:
	return Rect2(1100.0 if page == "opcoes" else LEFT - 6, h.size.y - 92, 168, 46)


func next_box(h: Hud) -> Rect2:
	return Rect2(h.size.x - LEFT - 340, h.size.y - 94, 340, 46)


func ask_box(h: Hud, i: int) -> Rect2:
	var c := h.size * 0.5
	return Rect2(c.x - 306 + i * 304, c.y + 52, 290, 48)


func draw(h: Hud) -> void:
	if page == "titulo":
		_cover(h)
		if ask:
			_question(h)
		return
	if root == "titulo":
		h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(Hud.SHADE, 0.80))
	MenuSkin.leaves(h)
	var list := rows()
	at = clampi(at, 0, list.size() - 1)
	match page:
		"comandos": _guide(h)
		"opcoes": _options(h, list)
		_:
			h._text(MenuSkin.FACE, Vector2(LEFT + 4, 138), TITLES[page], MenuSkin.fit(MenuSkin.FACE, TITLES[page], 88, 465), Hud.BONE)
			var all := boxes(list)
			for i in list.size():
				if i != at:
					_row(h, list[i], all[i], false, i)
			_row(h, list[at], all[at], true, at)
			match page:
				"base": _base(h, Themes.now.bases[at])
				"nova": _level(h, Missions.LEVELS[at])
				"salvar": _slot(h, Campaign.summary(at + 1), "O jogo guarda sozinho cada missão cumprida. Uma vaga guarda a campanha inteira neste ponto, para voltar a ela depois.")
				"carregar": _slot(h, Campaign.summary(0 if at == Campaign.SLOTS else at + 1), "Feita sozinha antes de carregar outra campanha ou começar uma nova." if at == Campaign.SLOTS else "")
				_: _status(h)
	_foot(h)
	if ask:
		_question(h)


## Uma linha em sua chapa; a escolhida é amarela e avança um pouco.
func _row(h: Hud, line: Dictionary, box: Rect2, on: bool, i: int) -> void:
	if on:
		box.position.x += 14.0
	MenuSkin.plate(h, box, on, i, not line.has("value") and not line.has("key"))
	var ink := MenuSkin.DARK if on else Hud.BONE
	var base := box.get_center().y + 10.0
	var more: String = line.get("key", line.get("value", ""))
	var room := box.size.x - (122.0 if on else 54.0) ## as garras da chapa acesa ficam livres
	if more:
		h.draw_string(MenuSkin.TEXT, Vector2(box.position.x, base - 1), more, HORIZONTAL_ALIGNMENT_RIGHT, room, 22, ink if on else Hud.DIM)
		room -= MenuSkin.TEXT.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 14.0
	_ink(h, MenuSkin.FACE, Vector2(box.position.x + 66, base), line.text, MenuSkin.fit(MenuSkin.FACE, line.text, 28, room - 66.0), ink, on)


## Letra clara com sombra; a escura, da chapa acesa, sem.
func _ink(h: Hud, f: Font, p: Vector2, text: String, px: int, c: Color, flat: bool) -> void:
	if flat:
		h.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	else:
		h._text(f, p, text, px, c)


func _wrap(h: Hud, at_: Vector2, text: String, wide: float, c: Color, px := 24) -> void:
	h.draw_multiline_string(MenuSkin.TEXT, at_, text, HORIZONTAL_ALIGNMENT_LEFT, wide, px, -1, c)


## As opções, na chapa grande; o nome da página e a explicação ficam à direita.
func _options(h: Hud, list: Array) -> void:
	MenuSkin.panel(h, Rect2(38, 60, 994, 778))
	var all := boxes(list)
	if Controls.touching():
		for i in GROUPS.size():
			var tab := Rect2(LEFT + 14 + i * 256.0, 96, 244, 66)
			MenuSkin.chip(h, tab, GROUPS[i], i == group, 28)
			Toque.spot(tab, func() -> void:
				group = i
				at = 0
				Sfx.play("click", -4.0))
	MenuSkin.plate(h, (all[at] as Rect2).grow_individual(0, 1, 0, 1), true)
	for i in list.size():
		var line: Dictionary = list[i]
		var box: Rect2 = all[i]
		var on := i == at
		var ink := MenuSkin.DARK if on else Hud.BONE
		var base := box.get_center().y + 9.0
		if String(line.get("head", "")).strip_edges():
			h._text(MenuSkin.FACE, Vector2(box.position.x + 22, box.position.y - 9), line.head, 27, Hud.AMBER)
		_ink(h, MenuSkin.TEXT, Vector2(box.position.x + (56 if on else 38), base), line.text, 25, ink, on)
		if not line.has("step"):
			continue
		var mid := Vector2(_value_x(h), box.get_center().y)
		if Options.row(line.id)[3]:
			h.draw_string(MenuSkin.TEXT, Vector2(mid.x - 110, base), line.value, HORIZONTAL_ALIGNMENT_CENTER, 220, 25, ink)
		else:
			MenuSkin.rounds(h, mid, int(Options.now[line.id]), on)
		if on:
			for s: float in [-1.0, 1.0]:
				var p := mid + Vector2(s * 116.0, 0)
				h.draw_colored_polygon([p + Vector2(s * 6.0, 0), p + Vector2(-s * 5.0, -8), p + Vector2(-s * 5.0, 8)], ink)
	h._text(MenuSkin.FACE, Vector2(1102, 372), TITLES[page], 96, Hud.BONE)
	if list[at].has("id"):
		h._text(MenuSkin.FACE, Vector2(1106, 448), list[at].text, MenuSkin.fit(MenuSkin.FACE, list[at].text, 38, h.size.x - 1106 - 60), Hud.AMBER)
		_wrap(h, Vector2(1106, 490), Options.row(list[at].id)[5], minf(430.0, h.size.x - 1106 - 60), Hud.BONE, 26)


## Três colunas de números no papel, com o nome de cada um em cima.
func _facts(h: Hud, p: Vector2, facts: Array) -> void:
	for i in facts.size():
		var q := p + Vector2(i * 192, 0)
		h.draw_string(MenuSkin.TEXT, q, facts[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, MenuSkin.SOFT)
		h.draw_string(MenuSkin.FACE, q + Vector2(0, 41), facts[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, MenuSkin.fit(MenuSkin.FACE, facts[i][1], 40, 180), MenuSkin.INK)


func _head(h: Hud, p: Vector2, text: String, note: String) -> void:
	h.draw_string(MenuSkin.FACE, p + Vector2(0, 236), text, HORIZONTAL_ALIGNMENT_LEFT, -1, MenuSkin.fit(MenuSkin.FACE, text, 52, 600), MenuSkin.INK)
	h.draw_string(MenuSkin.TEXT, p + Vector2(0, 272), note, HORIZONTAL_ALIGNMENT_LEFT, -1, MenuSkin.fit(MenuSkin.TEXT, note, 24, 620), MenuSkin.SOFT)


## Os três da equipe, com a vida de cada um.
func _crew(h: Hud, p: Vector2) -> void:
	for i in mini(3, Game.squad.size()):
		var o := Game.squad[i]
		var q := p + Vector2(i * 192, 0)
		var mine := o == Game.player
		h.draw_texture_rect_region(h.faces, Rect2(q, Vector2(78, 78)), Hud.FACES[o.id], Color.WHITE if o.active() else Color(0.55, 0.3, 0.28))
		h.draw_rect(Rect2(q, Vector2(78, 78)), MenuSkin.STAMP if mine else MenuSkin.SOFT, false, 3.0, true)
		h.draw_string(MenuSkin.TEXT, q + Vector2(88, 26), o.info.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, MenuSkin.INK)
		if o.active():
			var k := clampf(o.hp / o.max_hp, 0.0, 1.0)
			var from := q + Vector2(88, 42)
			h.draw_line(from, from + Vector2(80, 0), Color(MenuSkin.INK, 0.25), 9.0, true) # linha, e não retângulo: torto, só ela sai lisa
			h.draw_line(from, from + Vector2(80 * k, 0), MenuSkin.STAMP if k < 0.35 else MenuSkin.SOFT, 9.0, true)
		else:
			h.draw_string(MenuSkin.TEXT, q + Vector2(88, 52), "Perdido" if o.dead else "Caído", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, MenuSkin.STAMP)


## A prancheta: na missão, o que falta fazer e como está a equipe; na base, como está a campanha.
func _status(h: Hud) -> void:
	var p := MenuSkin.paper(h)
	var xp := Missions.experience()
	var r := Missions.rank(xp)
	var next: Array = [] if r == Missions.RANKS.size() - 1 else Missions.RANKS[r + 1]
	var label := "Objetivo"
	var goal := Game.objective_text()
	if _in_mission():
		var m: Dictionary = World.mission
		_head(h, p, m.name, "%s.  %s" % [m.place, m.when])
		_facts(h, p + Vector2(0, 398), [["Tempo", "%d:%02d" % [int(Game.elapsed) / 60, int(Game.elapsed) % 60]], ["Neutralizados", str(Game.kills)], ["Dificuldade", Missions.level().name]])
	else:
		_head(h, p, "Campo de tiro" if main.mode == "campo" else Themes.home(), "%s, %s" % [Themes.home(), Themes.post.state] if main.mode == "campo" else String(Themes.post.region).capitalize())
		label = "Próxima missão"
		goal = Missions.LIST[main.mission].name
		_facts(h, p + Vector2(0, 398), [["Experiência", str(xp)], ["Próximo posto", str(next[1]) if next else "Nenhum"], ["Dificuldade", Missions.level().name]])
	h.draw_string(MenuSkin.TEXT, p + Vector2(0, 320), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, MenuSkin.SOFT)
	h.draw_string(MenuSkin.FACE, p + Vector2(0, 355), goal, HORIZONTAL_ALIGNMENT_LEFT, -1, MenuSkin.fit(MenuSkin.FACE, goal, 34, 660), MenuSkin.STAMP)
	_crew(h, p + Vector2(0, 474))
	h.draw_string(MenuSkin.FACE, p + Vector2(0, 598), Missions.RANKS[r][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, MenuSkin.INK)
	h.draw_string(MenuSkin.TEXT, p + Vector2(0, 626), "%d de %d para %s" % [xp, next[1], String(next[0]).to_lower()] if next else "%d de experiência" % xp, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, MenuSkin.SOFT)
	MenuSkin.stamp(h, p + Vector2(484, 600), "%d de %d missões" % [Campaign.current().done, Missions.LIST.size()])
	MenuSkin.paper_end(h)


## O mapa da região com as bases, a escolhida acesa.
func _base(h: Hud, b: Dictionary) -> void:
	var plate := Rect2(604, 84, h.size.x - 604 - 60, 706)
	MenuSkin.panel(h, plate, true)
	var side := plate.grow_individual(-52, -46, -52, -40)
	var k := minf(side.size.x / Chart.SIZE.x, (side.size.y - 96) / Chart.SIZE.y)
	side.position.x += (side.size.x - Chart.SIZE.x * k) * 0.5
	h.draw_texture_rect(Chart.picture(h), Rect2(side.position, Chart.SIZE * k), false)
	h.draw_rect(Rect2(side.position, Chart.SIZE * k), Color(Hud.AMBER, 0.55), false, 3.0)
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
	h._text(MenuSkin.FACE, Vector2(side.position.x, y + 52), "%s, %s" % [b.name, String(b.region).capitalize()], 40, Hud.BONE)
	h._text(MenuSkin.TEXT, Vector2(side.position.x, y + 86), "%d de %d missões cumpridas.  %s" % [done, here.size(), "A equipe está aqui." if b == Themes.post else ("Nenhuma liberada agora." if open_ == 0 else ("1 liberada." if open_ == 1 else "%d liberadas." % open_))], 24, Hud.DIM)


func _level(h: Hud, l: Dictionary) -> void:
	var p := MenuSkin.paper(h)
	_head(h, p, l.name, l.note + ".")
	_wrap(h, p + Vector2(0, 336), l.plan, 600, MenuSkin.INK, 26)
	_wrap(h, p + Vector2(0, 520), "A campanha recomeça sem nenhuma fase cumprida. A dificuldade pode ser mudada depois, no mapa das missões.", 600, MenuSkin.INK, 26)
	MenuSkin.paper_end(h)


func _slot(h: Hud, s: Dictionary, note: String) -> void:
	var p := MenuSkin.paper(h)
	if s.is_empty():
		_head(h, p, "Vazia", "Nenhuma campanha guardada aqui.")
	else:
		_head(h, p, Missions.RANKS[Missions.rank(s.xp)][0], s.when)
		var facts := [["Missões cumpridas", "%d de %d" % [s.done, Missions.LIST.size()]], ["Experiência", str(s.xp)], ["Base", "%s, %s" % [s.base.name, s.base.state]], ["Dificuldade", Missions.LEVELS[s.level].name]]
		for i in facts.size():
			h.draw_string(MenuSkin.TEXT, p + Vector2(0, 326 + i * 38), facts[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, MenuSkin.SOFT)
			h.draw_string(MenuSkin.FACE, p + Vector2(220, 327 + i * 38), facts[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, MenuSkin.INK)
	if page == "salvar":
		var c := Campaign.current()
		h.draw_string(MenuSkin.FACE, p + Vector2(0, 500), "Campanha atual", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, MenuSkin.STAMP)
		h.draw_string(MenuSkin.TEXT, p + Vector2(0, 530), "%s, %d de experiência, %d de %d missões" % [Missions.RANKS[Missions.rank(c.xp)][0], c.xp, c.done, Missions.LIST.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, MenuSkin.INK)
		if _in_mission():
			note += " A missão em andamento não entra."
	_wrap(h, p + Vector2(0, 572 if page == "salvar" else 500), note, 570, MenuSkin.SOFT, 23)
	MenuSkin.paper_end(h)


## A lista sobre a capa, com o atalho de cada linha à direita.
func _cover(h: Hud) -> void:
	var list := rows()
	at = clampi(at, 0, list.size() - 1)
	var all := boxes(list)
	for i in list.size():
		var line: Dictionary = list[i]
		if SHORT.has(line.text) and not Controls.pad and not Controls.touching() and i != at:
			line.key = SHORT[line.text]
		if i != at:
			_row(h, line, all[i], false, i)
	_row(h, list[at], all[at], true, at)


## O guia de comandos: folhas de três colunas.
func _guide(h: Hud) -> void:
	h._text(MenuSkin.FACE, Vector2(LEFT + 4, 138), TITLES[page], 88, Hud.BONE)
	h._text(MenuSkin.FACE, Vector2(LEFT + 30 + MenuSkin.FACE.get_string_size(TITLES[page], HORIZONTAL_ALIGNMENT_LEFT, -1, 88).x, 138), PAGES[at], 38, Hud.AMBER)
	MenuSkin.panel(h, Rect2(12, 164, h.size.x - 24, 624), true)
	var wide := (h.size.x - LEFT * 2.0 + 32.0) / 3.0
	for i in 3:
		var part: Array = GUIDE[at][i]
		var x := LEFT + i * wide
		h._text(MenuSkin.FACE, Vector2(x, 234), part[0], 34, Hud.AMBER)
		h.draw_rect(Rect2(x, 247, wide - 32.0, 2), Color(Hud.AMBER, 0.5))
		for j in range(1, part.size()):
			var p := Vector2(x, 264 + (j - 1) * 53)
			MenuSkin.cap(h, Rect2(p, Vector2(108, 38)), part[j][0], 21)
			h._text(MenuSkin.TEXT, p + Vector2(122, 28), part[j][1], 24, Hud.BONE)
		var q := Vector2(x, 606)
		if at == 0 or at == 3:
			var id: String = ["batedora", "lider", "pesado"][i]
			h.draw_texture_rect_region(h.faces, Rect2(q, Vector2(90, 90)), Hud.FACES[id])
			h.draw_rect(Rect2(q, Vector2(90, 90)), Color(Hud.AMBER, 0.6), false, 3.0)
			h._text(MenuSkin.FACE, q + Vector2(108, 38), ("" if at == 3 else "%d   " % (i + 1)) + Operative.DATA[id].name, 30, Hud.BONE)
			h._text(MenuSkin.TEXT, q + Vector2(108, 72), ("" if at == 3 else "Q   ") + Operative.DATA[id].ability, 25, Hud.AMBER)
		else:
			var note: Array = ((TOUCH_NOTES if Controls.touching() else NOTES) if at == 1 else PAD_NOTES)[i]
			h._text(MenuSkin.FACE, q + Vector2(0, 30), note[0], 28, Hud.AMBER)
			_wrap(h, q + Vector2(0, 64), note[1], wide - 40.0, Hud.BONE)
	var box := next_box(h)
	MenuSkin.plate(h, box, false, 0, false)
	var turn: String = Controls.hint("A D", "← →") + "   " + PAGES[(at + 1) % _sheets()]
	if Controls.touching():
		turn = "›   " + PAGES[(at + 1) % _sheets()]
	h._text(MenuSkin.FACE, box.position + Vector2(0, 33), turn, MenuSkin.fit(MenuSkin.FACE, turn, 24, box.size.x - 100.0), Hud.BONE, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


func _foot(h: Hud) -> void:
	var p := back_box(h).position + Vector2(6, 32)
	p.x = MenuSkin.key(h, p, Controls.hint("Esc", "B"), "Continuar" if page == "inicio" else "Voltar")
	if said:
		h._text(MenuSkin.TEXT, p, said, 24, Hud.AMBER)
	elif page == "comandos":
		if not Controls.pad:
			MenuSkin.key(h, p, "F1", "Abre este guia durante o jogo")
	elif Controls.touching():
		pass
	elif page == "opcoes":
		MenuSkin.key(h, p, Controls.hint("A D", "← →"), "Mudar")
	else:
		MenuSkin.key(h, p, Controls.hint("Enter", "A"), "Escolher")


func _question(h: Hud) -> void:
	h.draw_rect(Rect2(Vector2.ZERO, h.size), Color(0, 0, 0, 0.62))
	var c := h.size * 0.5
	MenuSkin.panel(h, Rect2(c.x - 370, c.y - 215, 740, 400))
	h._text(MenuSkin.FACE, c + Vector2(-300, -132), ask.text, MenuSkin.fit(MenuSkin.FACE, ask.text, 44, 480), Hud.BONE)
	_wrap(h, c + Vector2(-300, -88), ask.note, 480, Hud.BONE, 25)
	for i in 2:
		var b := ask_box(h, i)
		var on: bool = ask.sure == (i == 1)
		MenuSkin.plate(h, b, on, i, false)
		_ink(h, MenuSkin.FACE, b.position + Vector2(58, 34), ask.yes if i else "Cancelar", 28, MenuSkin.DARK if on else Hud.BONE, on)
