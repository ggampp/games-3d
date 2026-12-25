class_name Arsenal
extends RefCounted
## Fuzis que cada personagem pode levar no lugar da arma principal, e a escolha guardada.
## Calibre, comprimento e peso vêm das fichas da Small Arms Survey (smallarmssurvey.org,
## Weapons Identification Sheets). Galil, SG 550 e Type 81 não trazem cadência na ficha:
## o número é aproximado. Dano, precisão, alcance e ruído são do jogo.

const RIFLES := {
	"ak47": {"name": "AK-47", "cal": "7,62 x 39 mm", "len": 880, "kg": 3.73, "rpm": 600, "damage": 35.0, "spread": 1.05, "range": 95.0, "noise": 41.0, "reload": 2.3, "kick": 0.46, "pitch": 0.90, "suppress": 0.3, "mag": 30, "reserve": 150},
	"akm": {"name": "AKM", "cal": "7,62 x 39 mm", "len": 896, "kg": 3.06, "rpm": 600, "damage": 34.0, "spread": 0.95, "range": 95.0, "noise": 41.0, "reload": 2.2, "kick": 0.43, "pitch": 0.92, "suppress": 0.3, "mag": 30, "reserve": 150},
	"ak74": {"name": "AK-74", "cal": "5,45 x 39 mm", "len": 945, "kg": 3.4, "rpm": 650, "damage": 28.0, "spread": 0.7, "range": 105.0, "noise": 39.0, "reload": 2.2, "kick": 0.24, "pitch": 1.06, "suppress": 0.25, "mag": 30, "reserve": 180},
	"ak105": {"name": "AK-105", "cal": "5,45 x 39 mm", "len": 824, "kg": 3.2, "rpm": 600, "damage": 27.0, "spread": 0.95, "range": 80.0, "noise": 40.0, "reload": 1.9, "kick": 0.28, "pitch": 1.1, "suppress": 0.25, "mag": 30, "reserve": 180},
	"galil": {"name": "Galil AR", "cal": "5,56 x 45 mm", "len": 987, "kg": 3.95, "rpm": 650, "damage": 29.0, "spread": 0.72, "range": 105.0, "noise": 38.0, "reload": 2.5, "kick": 0.28, "pitch": 1.0, "suppress": 0.27, "mag": 35, "reserve": 175},
	"hk33": {"name": "HK33", "cal": "5,56 x 45 mm", "len": 920, "kg": 3.9, "rpm": 750, "damage": 28.0, "spread": 0.82, "range": 100.0, "noise": 38.0, "reload": 2.4, "kick": 0.33, "pitch": 1.03, "suppress": 0.28, "mag": 30, "reserve": 180},
	"sig550": {"name": "SIG SG 550", "cal": "5,56 x 45 mm", "len": 998, "kg": 4.1, "rpm": 700, "damage": 29.0, "spread": 0.55, "range": 115.0, "noise": 38.0, "reload": 2.4, "kick": 0.26, "pitch": 0.97, "suppress": 0.26, "mag": 30, "reserve": 150},
	"type81": {"name": "Type 81", "cal": "7,62 x 39 mm", "len": 955, "kg": 3.5, "rpm": 650, "damage": 34.0, "spread": 0.8, "range": 100.0, "noise": 41.0, "reload": 2.4, "kick": 0.38, "pitch": 0.94, "suppress": 0.3, "mag": 30, "reserve": 150},
}

static var file := "user://arsenal.cfg" ## os testes usam outro, para não mexer na sua escolha
static var chosen := {} ## personagem -> modelo; sem entrada, usa a arma de origem


## Modelos que o personagem pode levar: o de origem e os oito fuzis.
static func options(who: String) -> Array:
	return [Operative.DATA[who].weapon.model] + RIFLES.keys()


static func model(who: String) -> String:
	return chosen.get(who, Operative.DATA[who].weapon.model)


## Dados da arma no formato usado pelo jogo.
static func weapon(who: String, id := "") -> Dictionary:
	id = model(who) if id == "" else id
	if not RIFLES.has(id):
		return Operative.DATA[who].weapon
	var w: Dictionary = RIFLES[id].duplicate()
	w.model = id
	w.auto = true
	w.rate = 69.0 / w.rpm # um pouco abaixo da cadência real, como as outras armas do jogo
	w.sound = "fuzil"
	return w


static func cycle(who: String, step: int) -> void:
	var list := options(who)
	chosen[who] = list[posmod(list.find(model(who)) + step, list.size())]


static func save() -> void:
	var f := ConfigFile.new()
	for who: String in chosen:
		f.set_value("armas", who, chosen[who])
	f.save(file)


static func restore() -> void:
	chosen = {}
	var f := ConfigFile.new()
	if f.load(file) != OK:
		return
	for who: String in Operative.DATA:
		var id: Variant = f.get_value("armas", who, "")
		if id is String and id in options(who):
			chosen[who] = id
