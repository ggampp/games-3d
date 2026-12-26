class_name Arsenal
extends RefCounted
## Armas das fichas da Small Arms Survey (smallarmssurvey.org, Weapons Identification Sheets):
## quem da equipe leva qual, a escolha guardada e as armas dos inimigos.
## Calibre, comprimento e peso vêm das fichas. Galil, SG 550, Type 81 e Uzi não trazem
## cadência na ficha: o número é aproximado. O peso do Glock é o do modelo 17, dentro da faixa
## da ficha. M4A1, MK18, M16A1 e as três escopetas não estão nas fichas: são modelos do Meshy,
## com medidas aproximadas. Dano, precisão, alcance e ruído são do jogo. "semi" dá um tiro por clique.

const GUNS := {
	"ak47": {"name": "AK-47", "cal": "7,62 x 39 mm", "len": 880, "kg": 3.73, "rpm": 600, "damage": 35.0, "spread": 1.05, "range": 95.0, "noise": 41.0, "reload": 2.3, "kick": 0.46, "pitch": 0.90, "suppress": 0.3, "mag": 30, "reserve": 150},
	"akm": {"name": "AKM", "cal": "7,62 x 39 mm", "len": 896, "kg": 3.06, "rpm": 600, "damage": 34.0, "spread": 0.95, "range": 95.0, "noise": 41.0, "reload": 2.2, "kick": 0.43, "pitch": 0.92, "suppress": 0.3, "mag": 30, "reserve": 150},
	"ak74": {"name": "AK-74", "cal": "5,45 x 39 mm", "len": 945, "kg": 3.4, "rpm": 650, "damage": 28.0, "spread": 0.7, "range": 105.0, "noise": 39.0, "reload": 2.2, "kick": 0.24, "pitch": 1.06, "suppress": 0.25, "mag": 30, "reserve": 180},
	"ak105": {"name": "AK-105", "cal": "5,45 x 39 mm", "len": 824, "kg": 3.2, "rpm": 600, "damage": 27.0, "spread": 0.95, "range": 80.0, "noise": 40.0, "reload": 1.9, "kick": 0.28, "pitch": 1.1, "suppress": 0.25, "mag": 30, "reserve": 180},
	"galil": {"name": "Galil AR", "cal": "5,56 x 45 mm", "len": 987, "kg": 3.95, "rpm": 650, "damage": 29.0, "spread": 0.72, "range": 105.0, "noise": 38.0, "reload": 2.5, "kick": 0.28, "pitch": 1.0, "suppress": 0.27, "mag": 35, "reserve": 175},
	"hk33": {"name": "HK33", "cal": "5,56 x 45 mm", "len": 920, "kg": 3.9, "rpm": 750, "damage": 28.0, "spread": 0.82, "range": 100.0, "noise": 38.0, "reload": 2.4, "kick": 0.33, "pitch": 1.03, "suppress": 0.28, "mag": 30, "reserve": 180},
	"sig550": {"name": "SIG SG 550", "cal": "5,56 x 45 mm", "len": 998, "kg": 4.1, "rpm": 700, "damage": 29.0, "spread": 0.55, "range": 115.0, "noise": 38.0, "reload": 2.4, "kick": 0.26, "pitch": 0.97, "suppress": 0.26, "mag": 30, "reserve": 150},
	"type81": {"name": "Type 81", "cal": "7,62 x 39 mm", "len": 955, "kg": 3.5, "rpm": 650, "damage": 34.0, "spread": 0.8, "range": 100.0, "noise": 41.0, "reload": 2.4, "kick": 0.38, "pitch": 0.94, "suppress": 0.3, "mag": 30, "reserve": 150},
	"fal": {"name": "FN FAL", "cal": "7,62 x 51 mm", "len": 1090, "kg": 4.45, "rpm": 650, "damage": 46.0, "spread": 0.85, "range": 118.0, "noise": 45.0, "reload": 2.6, "kick": 0.62, "pitch": 0.80, "suppress": 0.38, "mag": 20, "reserve": 100},
	"g3": {"name": "H&K G3", "cal": "7,62 x 51 mm", "len": 1024, "kg": 4.58, "rpm": 550, "damage": 45.0, "spread": 0.78, "range": 115.0, "noise": 45.0, "reload": 2.7, "kick": 0.56, "pitch": 0.83, "suppress": 0.37, "mag": 20, "reserve": 100},
	"m14": {"name": "M14", "cal": "7,62 x 51 mm", "len": 1120, "kg": 5.1, "semi": 0.17, "damage": 54.0, "spread": 0.45, "range": 125.0, "noise": 45.0, "reload": 2.7, "kick": 0.72, "pitch": 0.78, "suppress": 0.4, "mag": 20, "reserve": 80},
	"sks": {"name": "SKS", "cal": "7,62 x 39 mm", "len": 1023, "kg": 3.8, "semi": 0.18, "damage": 41.0, "spread": 0.55, "range": 110.0, "noise": 41.0, "reload": 2.8, "kick": 0.5, "pitch": 0.88, "suppress": 0.32, "mag": 10, "reserve": 80},
	"mp5": {"name": "H&K MP5", "cal": "9 x 19 mm", "len": 680, "kg": 2.54, "rpm": 800, "damage": 20.0, "spread": 0.85, "range": 60.0, "noise": 27.0, "reload": 1.9, "kick": 0.15, "pitch": 1.0, "suppress": 0.2, "mag": 30, "reserve": 210, "sound": "pistola"},
	"uzi": {"name": "Uzi", "cal": "9 x 19 mm", "len": 650, "kg": 3.5, "rpm": 600, "damage": 21.0, "spread": 1.15, "range": 50.0, "noise": 28.0, "reload": 2.0, "kick": 0.17, "pitch": 0.93, "suppress": 0.2, "mag": 32, "reserve": 224, "sound": "pistola"},
	"m4": {"name": "M4A1", "cal": "5,56 x 45 mm", "len": 840, "kg": 3.1, "rpm": 800, "damage": 28.0, "spread": 0.75, "range": 95.0, "noise": 38.0, "reload": 2.1, "kick": 0.28, "pitch": 1.05, "suppress": 0.26, "mag": 30, "reserve": 180},
	"mk18": {"name": "MK18", "cal": "5,56 x 45 mm", "len": 760, "kg": 2.9, "rpm": 850, "damage": 26.0, "spread": 0.95, "range": 75.0, "noise": 41.0, "reload": 1.9, "kick": 0.30, "pitch": 1.12, "suppress": 0.27, "mag": 30, "reserve": 180},
	"m16": {"name": "M16A1", "cal": "5,56 x 45 mm", "len": 990, "kg": 3.0, "rpm": 700, "damage": 30.0, "spread": 0.60, "range": 112.0, "noise": 38.0, "reload": 2.3, "kick": 0.27, "pitch": 0.99, "suppress": 0.27, "mag": 30, "reserve": 150},
	"spas12": {"name": "SPAS-12", "cal": "12", "len": 800, "kg": 4.4, "semi": 0.36, "pellets": 8, "damage": 12.0, "spread": 3.7, "range": 30.0, "noise": 45.0, "reload": 3.2, "kick": 0.85, "pitch": 1.06, "suppress": 0.5, "mag": 8, "reserve": 40, "sound": "escopeta"},
	"mossberg": {"name": "Mossberg 590", "cal": "12", "len": 900, "kg": 3.2, "semi": 0.78, "pellets": 8, "damage": 15.0, "spread": 3.0, "range": 33.0, "noise": 45.0, "reload": 3.1, "kick": 0.95, "pitch": 0.95, "suppress": 0.5, "mag": 8, "reserve": 40, "sound": "escopeta"},
	"remington": {"name": "Remington 870", "cal": "12", "len": 950, "kg": 3.3, "semi": 0.74, "pellets": 8, "damage": 16.0, "spread": 2.7, "range": 36.0, "noise": 45.0, "reload": 3.0, "kick": 1.0, "pitch": 0.90, "suppress": 0.5, "mag": 7, "reserve": 35, "sound": "escopeta"},
	"beretta92": {"name": "Beretta 92FS", "cal": "9 x 19 mm", "len": 217, "kg": 0.95, "semi": 0.16, "damage": 28.0, "spread": 0.85, "range": 55.0, "noise": 27.0, "reload": 1.5, "kick": 0.3, "pitch": 1.0, "suppress": 0.15, "mag": 15, "reserve": 75, "sound": "pistola"},
	"m1911": {"name": "Colt M1911", "cal": ".45 ACP", "len": 219, "kg": 1.13, "semi": 0.2, "damage": 44.0, "spread": 0.8, "range": 50.0, "noise": 29.0, "reload": 1.5, "kick": 0.5, "pitch": 0.84, "suppress": 0.2, "mag": 7, "reserve": 49, "sound": "pistola"},
	"glock": {"name": "Glock 17", "cal": "9 x 19 mm", "len": 186, "kg": 0.63, "semi": 0.14, "damage": 27.0, "spread": 0.95, "range": 50.0, "noise": 27.0, "reload": 1.4, "kick": 0.28, "pitch": 1.06, "suppress": 0.15, "mag": 17, "reserve": 85, "sound": "pistola"},
	"tt33": {"name": "Tokarev TT-33", "cal": "7,62 x 25 mm", "len": 195, "kg": 0.87, "semi": 0.17, "damage": 32.0, "spread": 0.9, "range": 60.0, "noise": 30.0, "reload": 1.5, "kick": 0.36, "pitch": 1.12, "suppress": 0.17, "mag": 8, "reserve": 56, "sound": "pistola"},
}
const PISTOLS := ["beretta92", "m1911", "glock", "tt33"]
const SHOTGUNS := ["spas12", "mossberg", "remington"]

static var file := "user://arsenal.cfg" ## os testes usam outro, para não mexer na sua escolha
static var chosen := {} ## [personagem, 0 principal ou 1 secundária] -> modelo; sem entrada, a arma de origem


static func original(who: String, slot := 0) -> Dictionary:
	return Operative.DATA[who].weapon if slot == 0 else Operative.DATA[who].second


static func long_guns() -> Array:
	return GUNS.keys().filter(func(id: String) -> bool: return id not in PISTOLS)


## Modelos que o personagem pode levar: o de origem e os do arsenal.
static func options(who: String, slot := 0) -> Array:
	return [original(who, slot).model] + (long_guns() if slot == 0 else (SHOTGUNS + PISTOLS if who == "pesado" else PISTOLS)) # só o Pesado leva uma segunda arma longa


static func model(who: String, slot := 0) -> String:
	return chosen.get([who, slot], original(who, slot).model)


static func weapon(who: String, slot := 0) -> Dictionary:
	var id := model(who, slot)
	return _build(id) if GUNS.has(id) else original(who, slot)


## Dados da arma no formato usado pelo jogo.
static func _build(id: String) -> Dictionary:
	var w: Dictionary = GUNS[id].duplicate()
	w.model = id
	w.auto = not w.has("semi")
	w.rate = 69.0 / w.rpm if w.auto else w.semi # um pouco abaixo da cadência real, como as outras armas do jogo
	if not w.has("sound"):
		w.sound = "fuzil"
	return w


## A mesma arma na mão de um inimigo: mais fraca e menos precisa, mas com o jeito dela.
static func enemy(id: String) -> Dictionary:
	var w := _build(id)
	w.damage = 8.0 * pow(w.damage / 29.0, 0.55)
	w.spread = 2.0 * pow(w.spread / 0.8, 0.4)
	w.range = 80.0
	w.rate = maxf(w.rate, 0.12) if w.auto else w.semi + 0.12
	w.burst = 4 if w.auto else 3
	w.reserve = 9999
	if w.has("pellets"): # de perto ainda assusta, mas não mata de uma vez
		w.damage = 2.6
		w.spread = 5.0
		w.range = 30.0
		w.rate = w.semi + 0.45
		w.burst = 2
	w.sound = {"fuzil": "inimigo", "escopeta": "escopeta"}.get(w.sound, "pistola")
	return w


static func cycle(who: String, step: int, slot := 0) -> void:
	var list := options(who, slot)
	chosen[[who, slot]] = list[posmod(list.find(model(who, slot)) + step, list.size())]


static func save() -> void:
	var f := ConfigFile.new()
	for k: Array in chosen:
		f.set_value(["armas", "secundarias"][k[1]], k[0], chosen[k])
	f.save(file)


static func restore() -> void:
	chosen = {}
	var f := ConfigFile.new()
	if f.load(file) != OK:
		return
	for who: String in Operative.DATA:
		for slot in 2:
			var id: Variant = f.get_value(["armas", "secundarias"][slot], who, "")
			if id is String and id in options(who, slot):
				chosen[[who, slot]] = id
