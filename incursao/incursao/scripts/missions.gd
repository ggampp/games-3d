class_name Missions
extends RefCounted
## As fases do tema em uso, os objetivos e o que já foi cumprido. Cada fase é um arquivo em
## temas/<tema>/fases/; o que cada chave quer dizer está em temas/LEIA-ME.md.

static var LIST := [] ## fichas das fases, na ordem
static var _texts := {} ## temas/comum/objetivos.gd


## Escolhida no mapa: quantos inimigos, quanto machucam, quanto enxergam e quantos vêm no alarme.
const LEVELS := [
	{"name": "Fácil", "note": "Menos inimigos, que acertam menos", "foes": 0.75, "damage": 0.6, "sight": 0.85, "backup": 3},
	{"name": "Normal", "note": "Como a missão foi planejada", "foes": 1.0, "damage": 1.0, "sight": 1.0, "backup": 5},
	{"name": "Difícil", "note": "Mais inimigos, mais atentos", "foes": 1.3, "damage": 1.3, "sight": 1.12, "backup": 7},
	{"name": "Veterano", "note": "Muitos inimigos, e cada tiro pesa", "foes": 1.6, "damage": 1.7, "sight": 1.25, "backup": 9},
]
const MAX_FOES := 34

static var hard := 1 ## qual de LEVELS
static var peak := {} ## id -> maior dificuldade em que foi cumprida
static var file := "user://progresso.cfg" ## os testes usam outro
static var best := {} ## id -> menor tempo, em segundos


static func fill(sheets: Array) -> void:
	LIST = sheets
	_texts = Themes.sheet(Themes.COMMON + "objetivos.gd", "OBJETIVOS")


static func distance(i: int) -> int:
	var a: Vector2 = LIST[i].at * PI / 180.0
	var b: Vector2 = Themes.base_of(LIST[i]).at * PI / 180.0
	var h := pow(sin((a.y - b.y) * 0.5), 2.0) + cos(a.y) * cos(b.y) * pow(sin((a.x - b.x) * 0.5), 2.0)
	return int(roundf(12742.0 * asin(sqrt(h)) / 10.0) * 10.0)


## As fases de uma base, na ordem do mapa: posições em LIST.
static func of_base(base_id: String) -> Array:
	return range(LIST.size()).filter(func(i: int) -> bool: return Themes.base_of(LIST[i]).id == base_id)


static func level() -> Dictionary:
	return LEVELS[hard]


## Quantos inimigos a missão tem na dificuldade escolhida.
static func foes(m: Dictionary) -> int:
	return clampi(roundi(m.get("foes", 13) * float(level().foes)), 6, MAX_FOES)


static func goals(m: Dictionary) -> Array:
	var g: Variant = m.get("goal", "dados")
	return g if g is Array else [g]


## Lê a dificuldade, o tema e os tempos guardados.
static func restore() -> void:
	best = {}
	peak = {}
	var f := ConfigFile.new()
	var ok := f.load(file) == OK
	var t_: Variant = f.get_value("opcoes", "tema", Themes.FIRST) if ok else Themes.FIRST
	Themes.use(t_ if t_ is String else Themes.FIRST)
	var b_: Variant = f.get_value("opcoes", "base", "") if ok else ""
	Themes.move_to(b_ if b_ is String else "")
	if not ok:
		return
	var h: Variant = f.get_value("opcoes", "dificuldade", 1)
	hard = clampi(h, 0, LEVELS.size() - 1) if h is int else 1
	for m: Dictionary in LIST:
		var p: Variant = f.get_value("dificuldades", m.id, 1)
		peak[m.id] = clampi(p, 0, LEVELS.size() - 1) if p is int else 1
		var t: Variant = f.get_value("tempos", m.id, 0.0)
		if (t is float or t is int) and t > 0:
			best[m.id] = float(t)


static func done(i: int, secs: float) -> void:
	var id: String = LIST[i].id
	peak[id] = maxi(peak.get(id, 0), hard) if best.has(id) else hard
	best[id] = minf(best.get(id, INF), secs)
	save()


static func save() -> void:
	var f := ConfigFile.new()
	f.load(file) # os tempos das fases dos outros temas continuam lá
	f.set_value("opcoes", "dificuldade", hard)
	f.set_value("opcoes", "tema", Themes.id)
	f.set_value("opcoes", "base", Themes.post.id)
	for k: String in best:
		f.set_value("tempos", k, best[k])
		f.set_value("dificuldades", k, peak.get(k, 1))
	f.save(file)


## Texto de um objetivo: o da fase, senão o do tema, senão o comum (temas/comum/objetivos.gd).
static func say(goal: String, key: String, m: Dictionary = World.mission) -> String:
	var text: Variant = m.get("say", {}).get(goal, {}).get(key, Themes.now.goals.get(goal, {}).get(key, _texts[goal].get(key, "")))
	return String(text).replace("{nome}", hostage(m).name)


## "Falta 1" ou "faltam 3", do jeito do objetivo.
static func left(goal: String, n: int) -> String:
	var two: Array = World.mission.get("say", {}).get(goal, {}).get("left", Themes.now.goals.get(goal, {}).get("left", _texts[goal].left))
	return two[0] if n == 1 else two[1] % n


static func goal_text(goal: String, n := 0) -> String:
	var text := say(goal, "task")
	return text % left(goal, n) if "%s" in text else text


static func hostage(m: Dictionary) -> Dictionary:
	return Themes.join(Themes.now.hostage, m.get("hostage", {}))
