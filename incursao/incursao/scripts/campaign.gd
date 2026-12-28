class_name Campaign
extends RefCounted
## Salvar, carregar e recomeçar a campanha. O jogo guarda sozinho o progresso (Missions.file) e as armas
## (Arsenal.file) em uso; cada vaga é uma cópia dos dois em um arquivo só. A vaga 0 é a cópia que se faz
## antes de carregar ou recomeçar, para nada se perder.

const SLOTS := 3
const PROGRESS := ["opcoes", "tempos", "dificuldades"]
const GUNS := ["armas", "secundarias"]

static var folder := "user://" ## os testes usam outra


static func path(slot: int) -> String:
	return folder + ("campanha_automatica.cfg" if slot == 0 else "campanha_%d.cfg" % slot)


static func write(slot: int) -> bool:
	Missions.save()
	var out := ConfigFile.new()
	_copy(Missions.file, out, PROGRESS)
	_copy(Arsenal.file, out, GUNS)
	out.set_value("resumo", "quando", Time.get_unix_time_from_system())
	return out.save(path(slot)) == OK


## Troca a campanha em uso pela da vaga. Quem chama monta a base de novo em seguida.
static func read(slot: int) -> bool:
	var from := ConfigFile.new()
	if from.load(path(slot)) != OK:
		return false
	if slot != 0:
		write(0)
	_put(from, Missions.file, PROGRESS)
	_put(from, Arsenal.file, GUNS)
	Missions.restore()
	Arsenal.restore()
	return true


## Do zero: nenhuma fase cumprida, a primeira base e as armas de origem.
static func fresh(level: int) -> void:
	write(0)
	for f: String in [Missions.file, Arsenal.file]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	Arsenal.chosen = {}
	Missions.best = {}
	Missions.peak = {}
	Missions.hard = level
	Themes.move_to("")
	Missions.save()


## O que há em uma vaga, para mostrar: vazio, se não há nada. Só conta as fases do tema em uso.
static func summary(slot: int) -> Dictionary:
	var f := ConfigFile.new()
	if f.load(path(slot)) != OK:
		return {}
	var done := 0
	var xp := 0
	for m: Dictionary in Missions.LIST:
		if f.has_section_key("tempos", m.id):
			done += 1
			xp += Missions.worth(m, clampi(int(f.get_value("dificuldades", m.id, 1)), 0, Missions.LEVELS.size() - 1))
	var d := Time.get_datetime_dict_from_unix_time(int(f.get_value("resumo", "quando", 0.0)) + int(Time.get_time_zone_from_system().bias) * 60)
	return {"done": done, "xp": xp, "level": clampi(int(f.get_value("opcoes", "dificuldade", 1)), 0, Missions.LEVELS.size() - 1),
		"base": Themes.base_of({"base": f.get_value("opcoes", "base", "")}), "when": "%02d/%02d/%d, %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]}


## A campanha em uso, no mesmo formato.
static func current() -> Dictionary:
	return {"done": Missions.LIST.filter(func(m: Dictionary) -> bool: return Missions.best.has(m.id)).size(), "xp": Missions.experience(),
		"level": Missions.hard, "base": Themes.post, "when": "Agora"}


static func _copy(from: String, out: ConfigFile, parts: Array) -> void:
	var f := ConfigFile.new()
	if f.load(from) != OK:
		return
	for part: String in parts:
		if f.has_section(part):
			for k in f.get_section_keys(part):
				out.set_value(part, k, f.get_value(part, k))


static func _put(from: ConfigFile, to: String, parts: Array) -> void:
	var f := ConfigFile.new()
	for part: String in parts:
		if from.has_section(part):
			for k in from.get_section_keys(part):
				f.set_value(part, k, from.get_value(part, k))
	f.save(to)
