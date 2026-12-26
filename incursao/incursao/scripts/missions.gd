class_name Missions
extends RefCounted
## Fichas das missões e o que já foi cumprido.
##
## `lay` muda o traçado do mapa (ver World.warp): `flip` -1 espelha leste e oeste; `start`,
## `river` e `camp` deslocam a partida, as pontes e o acampamento, em metros. `seed` troca
## morros, árvores e mato. `mix` multiplica a quantidade de cada espécie de árvore.
## `goal` é o que se faz no acampamento: dados, combustivel, refem ou chefe.

const LIST := [
	{
		"id": "rio_negro", "name": "Eco no Rio Negro", "place": "Alto Rio Negro, Amazonas", "at": Vector2(-67.4, 0.25), "tag": -1,
		"goal": "dados", "clima": "neblina", "when": "Amanhecer com neblina", "level": 1, "seed": 0,
		"lay": {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0}, "mix": {},
		"task": "Copiar os dados da tenda de comando",
		"brief": "Um grupo armado montou um posto de rádio na mata, perto da fronteira. Descubram onde fica, copiem os dados da tenda de comando e saiam pela clareira.",
	},
	{
		"id": "tapajos", "name": "Garimpo em Chamas", "place": "Médio Tapajós, Pará", "at": Vector2(-57.4, -6.0),
		"goal": "combustivel", "rides": ["quadri_areia"], "clima": "sol", "when": "Meio-dia, sol forte", "level": 2, "seed": 41,
		"lay": {"flip": -1.0, "start": 14.0, "river": 6.0, "camp": -4.0}, "mix": {"palmeira": 2.0, "embauba": 1.8, "antigo": 0.4},
		"task": "Destruir os três depósitos de combustível",
		"brief": "Um garimpo ilegal envenena o rio com mercúrio e se mantém com combustível escondido na mata. Destruam os três depósitos: com carga explosiva ou a tiros, mas de longe.",
	},
	{
		"id": "javari", "name": "Noite no Javari", "place": "Vale do Javari, Amazonas", "at": Vector2(-71.5, -5.35),
		"goal": "refem", "clima": "noite", "when": "Noite de lua", "level": 3, "seed": 87,
		"lay": {"flip": 1.0, "start": -18.0, "river": -9.0, "camp": 6.0}, "mix": {"antigo": 1.8, "canforeira": 1.4, "palmeira": 0.7},
		"task": "Libertar o pesquisador e levá-lo até a extração",
		"brief": "O biólogo Davi Arruda foi levado por caçadores ilegais e está preso na tenda de comando. No escuro eles enxergam menos. Tragam-no vivo até a clareira.",
	},
	{
		"id": "madeira", "name": "Tempestade no Madeira", "place": "Sul do Rio Madeira, Amazonas", "at": Vector2(-62.1, -7.1), "tag": -1,
		"goal": "chefe", "clima": "chuva", "when": "Tarde de chuva", "level": 3, "seed": 133,
		"lay": {"flip": -1.0, "start": -10.0, "river": -5.0, "camp": 3.0}, "mix": {"sentinela": 1.6, "carvalho": 1.4, "bambu": 2.0},
		"task": "Neutralizar o chefe da madeireira",
		"brief": "Uma madeireira clandestina derruba a mata sob escolta armada. O chefe está no acampamento hoje. Neutralizem-no e saiam. A chuva abafa os passos, os de vocês e os deles.",
	},
]
const BASE := Vector2(-60.35, -2.75) ## Base Harpia, na mata ao norte de Manaus

static var file := "user://progresso.cfg" ## os testes usam outro
static var best := {} ## id -> menor tempo, em segundos


static func distance(i: int) -> int:
	var a: Vector2 = LIST[i].at * PI / 180.0
	var b := BASE * PI / 180.0
	var h := pow(sin((a.y - b.y) * 0.5), 2.0) + cos(a.y) * cos(b.y) * pow(sin((a.x - b.x) * 0.5), 2.0)
	return int(roundf(12742.0 * asin(sqrt(h)) / 10.0) * 10.0)


static func restore() -> void:
	best = {}
	var f := ConfigFile.new()
	if f.load(file) != OK:
		return
	for m: Dictionary in LIST:
		var t: Variant = f.get_value("tempos", m.id, 0.0)
		if (t is float or t is int) and t > 0:
			best[m.id] = float(t)


static func done(i: int, secs: float) -> void:
	var id: String = LIST[i].id
	best[id] = minf(best.get(id, INF), secs)
	var f := ConfigFile.new()
	for k: String in best:
		f.set_value("tempos", k, best[k])
	f.save(file)


## Alinhado com os objetivos: o que a tela pede quando o acampamento já foi achado.
static func goal_text(goal: String, left := 0) -> String:
	match goal:
		"combustivel": return "Destrua os depósitos de combustível: %s" % ("falta 1" if left == 1 else "faltam %d" % left)
		"refem": return "Liberte o pesquisador na tenda de comando"
		"chefe": return "Neutralize o chefe da madeireira"
	return "Recupere os dados na tenda de comando"
