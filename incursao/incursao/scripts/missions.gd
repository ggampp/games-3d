class_name Missions
extends RefCounted
## As fases do tema em uso, os objetivos e o que já foi cumprido. Cada fase é um arquivo em
## temas/<tema>/fases/; o que cada chave quer dizer está em temas/LEIA-ME.md.

static var LIST := [] ## fichas das fases, na ordem
static var _texts := {} ## temas/comum/objetivos.gd


## Escolhida no mapa: quantos inimigos, quanto machucam, quanto enxergam, quantos vêm no alarme e
## quanto vale a experiência.
const LEVELS := [
	{"name": "Fácil", "note": "Poucos, e sem tática", "plan": "Os inimigos se abrigam, mas só dois atiram em você por vez. Assustam-se com bala perto, perdem você de vista logo e nunca dão a volta.", "foes": 0.75, "damage": 0.6, "sight": 0.85, "backup": 3, "gain": 0.7},
	{"name": "Normal", "note": "Às vezes, um dá a volta", "plan": "Três atiram por vez e, de vez em quando, um dá a volta enquanto os outros seguram você. Quem some de vista ainda leva uns tiros onde estava.", "foes": 1.0, "damage": 1.0, "sight": 1.0, "backup": 5, "gain": 1.0},
	{"name": "Difícil", "note": "Trocam de abrigo e cercam", "plan": "Mais inimigos, e quatro atiram por vez. Não aparecem sempre no mesmo lugar, respondem para onde veio o tiro e sempre mandam alguém pelo lado.", "foes": 1.3, "damage": 1.3, "sight": 1.12, "backup": 7, "gain": 1.3},
	{"name": "Veterano", "note": "Cercam pelos dois lados", "plan": "Muitos inimigos, e cada tiro pesa. Cinco atiram por vez, quase não se assustam, mudam de abrigo o tempo todo e cercam pelos dois lados.", "foes": 1.6, "damage": 1.7, "sight": 1.25, "backup": 9, "gain": 1.6},
]
const MAX_FOES := 34
## Depois do alarme, conforme o perigo da fase (1 a 4): quantos vêm por grupo, de quantos em quantos segundos,
## e quantos no máximo perseguem a equipe ao mesmo tempo. A dificuldade aumenta os três.
const PACE := [[2, 40.0, 4], [2, 34.0, 6], [3, 30.0, 8], [4, 26.0, 10]]

## Experiência da equipe: cada fase cumprida vale o perigo dela vezes 100, mais nas dificuldades altas. Com a
## de cada degrau, a equipe entra nas fases desse perigo.
const RANKS := [["Equipe novata", 0], ["Equipe de campo", 200], ["Equipe experiente", 1000], ["Equipe de elite", 3000]]

static var free := false ## os testes entram em qualquer fase
static var gain := 0 ## experiência ganha na última missão
static var opened := [] ## nomes das fases que ela liberou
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


## O ritmo da caçada na dificuldade escolhida.
static func pace(m: Dictionary) -> Dictionary:
	var p: Array = PACE[clampi(m.get("level", 1), 1, PACE.size()) - 1]
	var k := float(level().foes)
	return {"size": maxi(1, roundi(p[0] * k)), "every": p[1] / sqrt(k), "most": maxi(3, roundi(p[2] * k))}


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
	var was := experience()
	var shut := range(LIST.size()).filter(func(k: int) -> bool: return not is_open(k))
	peak[id] = maxi(peak.get(id, 0), hard) if best.has(id) else hard
	best[id] = minf(best.get(id, INF), secs)
	gain = experience() - was
	opened = shut.filter(func(k: int) -> bool: return k != i and is_open(k)).map(func(k: int) -> String: return LIST[k].name)
	save()


# --- experiência e requisitos -----------------------------------------------------------

## Quanto a fase vale na dificuldade `at`.
static func worth(m: Dictionary, at: int) -> int:
	return roundi(100.0 * int(m.level) * float(LEVELS[at].gain))


## Tudo sai dos tempos guardados: cada fase conta uma vez, pela maior dificuldade em que foi cumprida.
static func experience() -> int:
	var sum := 0
	for m: Dictionary in LIST:
		if best.has(m.id):
			sum += worth(m, peak.get(m.id, 1))
	return sum


## O degrau da equipe em RANKS; ela entra nas fases de perigo até ele mais um.
static func rank(xp: int) -> int:
	var at := 0
	for i in RANKS.size():
		if xp >= int(RANKS[i][1]):
			at = i
	return at


static func after(m: Dictionary) -> Array:
	var a: Variant = m.get("after", [])
	return a if a is Array else [a]


## O que falta para entrar em uma fase: os nomes das que vêm antes e a experiência. Vazio, está liberada; e a que
## já foi cumprida continua aberta.
static func lacks(i: int) -> Dictionary:
	var m: Dictionary = LIST[i]
	var out := {}
	if free or best.has(m.id):
		return out
	var before := LIST.filter(func(x: Dictionary) -> bool: return x.id in after(m) and not best.has(x.id)).map(func(x: Dictionary) -> String: return x.name)
	if before:
		out.before = before
	var need: int = RANKS[clampi(m.level, 1, RANKS.size()) - 1][1]
	if experience() < need and not Themes.demo: # uma base só não junta experiência para as fases difíceis
		out.xp = need
	return out


static func is_open(i: int) -> bool:
	return lacks(i).is_empty()


## O que falta, por extenso.
static func why(i: int) -> String:
	var l := lacks(i)
	var parts := []
	if l.has("before"):
		parts.append("cumpram antes “%s”" % "” e “".join(l.before))
	if l.has("xp"):
		parts.append("cheguem a %d de experiência" % l.xp)
	var text := " e ".join(parts)
	return text.left(1).to_upper() + text.substr(1)


## A fase que o mapa sugere em uma base: a primeira aberta e ainda não cumprida.
static func suggest(base_id: String) -> int:
	var here := of_base(base_id)
	for i: int in here:
		if is_open(i) and not best.has(LIST[i].id):
			return i
	return here[0]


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
	return String(text).replace("{nome}", hostage(m).name).replace("{casa}", house(m))


## Onde ficam os dados ou o refém, pela planta do acampamento: "no barraco de tábua".
static func house(m: Dictionary) -> String:
	return Themes.part("acampamentos", m.get("acampamento", "comando"), "ACAMPAMENTO").get("casa", "no acampamento")


## "Falta 1" ou "faltam 3", do jeito do objetivo.
static func left(goal: String, n: int) -> String:
	var two: Array = World.mission.get("say", {}).get(goal, {}).get("left", Themes.now.goals.get(goal, {}).get("left", _texts[goal].left))
	return two[0] if n == 1 else two[1] % n


static func goal_text(goal: String, n := 0) -> String:
	var text := say(goal, "task")
	return text % left(goal, n) if "%s" in text else text


static func hostage(m: Dictionary) -> Dictionary:
	return Themes.join(Themes.now.hostage, m.get("hostage", {}))


## A que distância do acampamento fica a extração, para a ficha.
static func way_out(m: Dictionary) -> String:
	var p := Themes.part("tracados", m.get("tracado", "ribeira"), "TRACADO")
	if p.has("base"):
		p = Themes.join(Themes.part("tracados", p.base, "TRACADO"), p)
	var ride: String = {"patrulha": "lancha", "inimiga": "lancha", "voadeira": "voadeira"}.get(m.get("lancha", ""), "")
	if m.get("barco", "") in ["fuga", "ida_volta"]:
		return "Rio abaixo, de %s: %d m" % [ride, roundi((p.far.extraction as Vector2).distance_to(p.camp) / 10.0) * 10]
	if not m.get("escape", false):
		return "Perto, a %d m do acampamento" % (roundi((p.extraction as Vector2).distance_to(p.camp) / 10.0) * 10)
	return "Longe, a %d m do acampamento, %s" % [roundi((p.far.extraction as Vector2).distance_to(p.camp) / 10.0) * 10, "pela estrada" if p.has("roads") else "do outro lado do rio"]
