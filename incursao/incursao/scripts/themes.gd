class_name Themes
extends RefCounted
## O tema em uso: nomes, cores, árvores, bichos, inimigos, mapa e fases. Cada tema é uma pasta em
## res://temas/ com tema.gd, mapa.gd e fases/*.gd; o que ele não diz vem de temas/comum/padrao.gd.
## Para criar um tema ou uma fase, ver temas/LEIA-ME.md. `res://tests/temas.tscn` confere todos.

const FOLDER := "res://temas/"
const COMMON := "res://temas/comum/"
const FIRST := "amazonia" ## o que abre quando ninguém escolheu
const DEMO := "harpia" ## a única base da demonstração
const WHOLE := ["trees"] ## dicionários que o tema troca por inteiro, em vez de completar

static var demo := OS.has_feature("demo") ## só a base DEMO e as fases dela, liberadas pela ordem; vem da exportação "Demo"
static var id := ""
static var _all := []
static var now := {} ## padrao.gd completado pelo tema
static var post := {} ## a base em uso: uma de now.bases


## A constante de um arquivo de dados.
static func sheet(path: String, key: String) -> Variant:
	return (load(path) as GDScript).get_script_constant_map()[key]


## Pastas de tema instaladas, com o original na frente.
static func all() -> Array:
	if _all:
		return _all
	var out := [FIRST]
	for f in ResourceLoader.list_directory(FOLDER):
		var name_ := f.trim_suffix("/")
		if f.ends_with("/") and name_ not in ["comum", FIRST] and ResourceLoader.exists("%s%s/tema.gd" % [FOLDER, name_]):
			out.append(name_)
	_all = out
	return out


static func use(which: String) -> void:
	if which not in all():
		which = FIRST
	if which == id:
		return
	id = which
	now = join(sheet(COMMON + "padrao.gd", "PADRAO"), sheet(FOLDER + id + "/tema.gd", "TEMA"))
	if demo:
		now.bases = now.bases.filter(func(b: Dictionary) -> bool: return b.id == DEMO)
	post = now.bases[0]
	now.map = sheet(FOLDER + id + "/mapa.gd", "MAPA")
	World.CLIMAS = join(sheet(COMMON + "climas.gd", "CLIMAS"), now.climas)
	World.TREES = {}
	var kinds: Dictionary = sheet(COMMON + "arvores.gd", "TREES")
	for k: String in kinds: # todas as espécies, na ordem da lista comum; fora do tema, a parte é zero
		var mine: Variant = now.trees.get(k, 0.0)
		World.TREES[k] = join(kinds[k], mine if mine is Dictionary else {"share": float(mine)})
	Missions.fill(phases(id))
	Chart.forget()


## As fases de um tema, na ordem do nome dos arquivos.
static func phases(which: String) -> Array:
	var out := []
	var folder := FOLDER + which + "/fases/"
	var files := Array(ResourceLoader.list_directory(folder)).filter(func(f: String) -> bool: return f.ends_with(".gd"))
	files.sort()
	for f: String in files:
		var m: Dictionary = sheet(folder + f, "FASE")
		if not demo or m.get("base", "") == DEMO:
			out.append(m)
	return out


## `over` por cima de `base`: dicionários se completam; o resto se substitui.
static func join(base: Dictionary, over: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for k: Variant in over:
		if out.get(k) is Dictionary and over[k] is Dictionary and k not in WHOLE:
			out[k] = join(out[k], over[k])
		else:
			out[k] = over[k]
	return out


static func color(key: String) -> Color:
	return now.colors[key]


static func word(key: String) -> String:
	return now.words[key]


## Nome de um tema instalado.
static func title_of(which: String) -> String:
	return sheet(FOLDER + which + "/tema.gd", "TEMA").name


## Nome da base em uso.
static func home() -> String:
	return post.name


## A base de onde uma fase parte: a que ela diz na chave "base", senão a primeira do tema.
static func base_of(m: Dictionary) -> Dictionary:
	for b: Dictionary in now.bases:
		if b.id == m.get("base", ""):
			return b
	return now.bases[0]


## A planta de uma base: a dela, em temas/<tema>/plantas.gd, completada pela comum.
static func layout(base_id: String) -> Dictionary:
	var plain: Dictionary = sheet(COMMON + "planta.gd", "PLANTA")
	var own := FOLDER + id + "/plantas.gd"
	return join(plain, (sheet(own, "PLANTAS") as Dictionary).get(base_id, {}) if ResourceLoader.exists(own) else {})


## Passa a usar outra base do tema.
static func move_to(base_id: String) -> void:
	post = base_of({"base": base_id})


## Som, traçado ou acampamento da biblioteca comum; o tema pode ter os seus, em pastas de mesmo nome.
static func part(folder: String, name_: String, key: String) -> Dictionary:
	var own := "%s%s/%s/%s.gd" % [FOLDER, id, folder, name_]
	return sheet(own if ResourceLoader.exists(own) else "%s%s/%s.gd" % [COMMON, folder, name_], key)
