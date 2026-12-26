class_name Missions
extends RefCounted
## Fichas das missões e o que já foi cumprido.
##
## `lay` muda o traçado do mapa (ver World.warp): `flip` -1 espelha leste e oeste; `start`,
## `river` e `camp` deslocam a partida, as pontes e o acampamento, em metros. `seed` troca
## morros, árvores e mato. `mix` multiplica a quantidade de cada espécie de árvore.
## `goal` é o que se faz lá: dados, combustivel, refem, chefe, cargas (espalhadas pela mata),
## amostras ou defesa (segurar o posto contra ondas). Uma lista é cumprida em ordem.
## `foes` é quantos inimigos há na dificuldade Normal; `posts`, rondas próprias da missão;
## `tents` e `gear`, as barracas e os objetos do acampamento (ver World._camp).

const LIST := [
	{
		"id": "rio_negro", "name": "Eco no Rio Negro", "place": "Alto Rio Negro, Amazonas", "at": Vector2(-67.4, 0.25), "tag": -1,
		"gear": [["toldo", -13.5, -32.0, 0.3], ["suprimentos", -13.4, -32.2, 0.35], ["cama_velha", 16.2, -49.4, 1.3], ["kit_trilha", 1.9, -41.2, 0.4]],
		"goal": "dados", "clima": "neblina", "when": "Amanhecer com neblina", "level": 1, "foes": 16, "seed": 0,
		"lay": {"flip": 1.0, "start": 0.0, "river": 0.0, "camp": 0.0}, "mix": {},
		"task": "Copiar os dados da tenda de comando",
		"brief": "Um grupo armado montou um posto de rádio na mata, perto da fronteira. Descubram onde fica, copiem os dados da tenda de comando e saiam pela clareira.",
	},
	{
		"id": "tapajos", "name": "Garimpo em Chamas", "place": "Médio Tapajós, Pará", "at": Vector2(-57.4, -6.0),
		"tents": ["barraca_domo", "barraca_remendada", "barraca", "barraca_pau"], "gear": [["toldo", -13.5, -32.0, 0.3], ["cama_velha", -13.0, -32.4, 0.4], ["suprimentos", 15.6, -49.2, 1.2], ["beliche_velho", -17.6, -45.6, 1.5]],
		"goal": "combustivel", "rides": ["quadri_areia"], "clima": "sol", "when": "Meio-dia, sol forte", "level": 2, "foes": 18, "seed": 41,
		"lay": {"flip": -1.0, "start": 14.0, "river": 6.0, "camp": -4.0}, "mix": {"palmeira": 2.0, "embauba": 1.8, "antigo": 0.4},
		"task": "Destruir os três depósitos de combustível",
		"brief": "Um garimpo ilegal envenena o rio com mercúrio e se mantém com combustível escondido na mata. Destruam os três depósitos: com carga explosiva ou a tiros, mas de longe.",
	},
	{
		"id": "javari", "name": "Noite no Javari", "place": "Vale do Javari, Amazonas", "at": Vector2(-71.5, -5.35),
		"tents": ["barraca_pau", "barraca", "barraca_remendada", "barraca"], "gear": [["cama_rede", -13.6, -32.2, 0.7], ["cama_rustica", 16.4, -49.4, 1.2], ["kit_trilha", 1.9, -41.2, 0.4], ["bau_municao", -8.2, -51.4, 2.2]],
		"goal": "refem", "clima": "noite", "when": "Noite de lua", "level": 3, "foes": 20, "seed": 87,
		"lay": {"flip": 1.0, "start": -18.0, "river": -9.0, "camp": 6.0}, "mix": {"antigo": 1.8, "canforeira": 1.4, "palmeira": 0.7},
		"task": "Libertar o pesquisador e levá-lo até a extração",
		"brief": "O biólogo Davi Arruda foi levado por caçadores ilegais e está preso na tenda de comando. No escuro eles enxergam menos. Tragam-no vivo até a clareira.",
	},
	{
		"id": "madeira", "name": "Tempestade no Madeira", "place": "Sul do Rio Madeira, Amazonas", "at": Vector2(-62.1, -7.1), "tag": -1,
		"tents": ["barraca", "tenda_lona", "barraca_domo", "barraca"], "gear": [["toldo", -13.5, -32.0, 0.3], ["caixa_reforcada", -14.0, -31.6, 0.5], ["estante", 16.4, -49.3, -1.4], ["bau_municao", 8.4, -36.6, 0.3]],
		"goal": "chefe", "clima": "chuva", "when": "Tarde de chuva", "level": 3, "foes": 21, "seed": 133,
		"lay": {"flip": -1.0, "start": -10.0, "river": -5.0, "camp": 3.0}, "mix": {"sentinela": 1.6, "carvalho": 1.4, "bambu": 2.0},
		"task": "Neutralizar o chefe da madeireira",
		"brief": "Uma madeireira clandestina derruba a mata sob escolta armada. O chefe está no acampamento hoje. Neutralizem-no e saiam. A chuva abafa os passos, os de vocês e os deles.",
	},
	{
		"id": "branco", "name": "Rota do Contrabando", "place": "Vale do Rio Branco, Roraima", "at": Vector2(-60.9, 1.35),
		"goal": "cargas", "rides": ["quadri_areia"], "clima": "sol", "when": "Manhã de sol", "level": 2, "foes": 21, "seed": 211,
		"lay": {"flip": 1.0, "start": 8.0, "river": -4.0, "camp": -5.0}, "mix": {"palmeira": 1.6, "bambu": 1.8, "antigo": 0.6},
		"tents": ["barraca_pau", "barraca_remendada", "barraca_domo", "barraca_remendada"], "gear": [["toldo", -13.5, -32.0, 0.3], ["carga", 15.8, -49.4, 1.2], ["caixa_reforcada", -14.0, -32.4, 0.9], ["cama_rustica", -18.2, -45.4, 1.5]],
		"posts": [[Vector2(-23, 46), Vector2(-30, 50)], [Vector2(-43, -5), Vector2(-38, -11)], [Vector2(-28, 40)], [Vector2(-44, -12)]],
		"task": "Marcar três cargas para apreensão",
		"brief": "Contrabandistas usam a mata como depósito. Há três cargas: duas escondidas perto da trilha do oeste e uma no acampamento. Coloquem um rastreador em cada uma e saiam. De moto se chega antes, mas eles ouvem.",
	},
	{
		"id": "jurua", "name": "Laboratório no Juruá", "place": "Médio Juruá, Amazonas", "at": Vector2(-66.3, -5.6),
		"goal": "amostras", "clima": "neblina", "when": "Madrugada com neblina", "level": 3, "foes": 23, "seed": 307,
		"lay": {"flip": -1.0, "start": 6.0, "river": 10.0, "camp": 5.0}, "mix": {"canforeira": 1.8, "antigo": 1.4, "palmeira": 0.6},
		"tents": ["tenda_lona", "barraca", "barraca_domo", "tenda_lona"], "gear": [["toldo", -13.5, -32.0, 0.3], ["estante_lab", -13.6, -32.6, 0.3], ["caixa_metal", 16.0, -49.6, 0.4], ["caixa_metal", 15.0, -49.0, 1.1]],
		"task": "Recuperar três lotes de amostras roubadas",
		"brief": "Biopiratas montaram um laboratório de campanha e guardam veneno de sapo, sementes e sangue colhidos sem permissão. Peguem os três lotes de amostras antes que sigam para fora do país.",
	},
	{
		"id": "trombetas", "name": "Cerco no Trombetas", "place": "Rio Trombetas, Pará", "at": Vector2(-56.9, 0.35),
		"goal": "defesa", "clima": "chuva", "when": "Fim de tarde, chuva", "level": 3, "foes": 9, "waves": [6, 8, 10], "seed": 419,
		"lay": {"flip": 1.0, "start": -8.0, "river": 7.0, "camp": 0.0}, "mix": {"carvalho": 1.5, "sentinela": 1.4},
		"tents": ["alojamento", "barraca", "barraca", "tenda_lona"], "gear": [["toldo", -13.5, -32.0, 0.3], ["suprimentos", -13.4, -32.2, 0.35], ["estante", 16.4, -49.3, -1.4], ["bau_municao", 1.9, -48.6, 0.2], ["bau_municao", 8.4, -36.6, 0.3]],
		"task": "Chegar ao posto e resistir a três ondas",
		"brief": "O posto de vigilância foi evacuado, mas o rádio ainda transmite as provas contra os madeireiros, que vêm calá-lo. Cheguem lá, ocupem as barricadas e segurem três ondas de ataque.",
	},
	{
		"id": "juruena", "name": "Operação Harpia", "place": "Alto Juruena, Mato Grosso", "at": Vector2(-58.7, -9.7), "tag": -1,
		"goal": ["dados", "combustivel", "chefe"], "clima": "tempestade", "when": "Noite de tempestade", "level": 4, "foes": 27, "seed": 523,
		"lay": {"flip": -1.0, "start": 12.0, "river": -8.0, "camp": 4.0}, "mix": {"antigo": 1.2, "palmeira": 1.3, "bambu": 1.8},
		"tents": ["tenda_lona", "barraca_domo", "barraca", "barraca_domo"], "gear": [["toldo", -13.5, -32.0, 0.3], ["bau_municao", -14.0, -32.2, 0.9], ["carga", 15.8, -49.4, 1.2], ["beliche_velho", -17.6, -45.6, 1.5], ["caixa_reforcada", 8.4, -36.8, 0.3]],
		"task": "Copiar os dados, queimar o combustível e neutralizar o chefe",
		"brief": "Tudo levava até aqui: o quartel de quem paga pelos garimpos, pelas madeireiras e pelo contrabando. Copiem os registros, queimem o combustível e neutralizem o chefe. Será a noite mais longa.",
	},
]
const BASE := Vector2(-60.35, -2.75) ## Base Harpia, na mata ao norte de Manaus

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


static func distance(i: int) -> int:
	var a: Vector2 = LIST[i].at * PI / 180.0
	var b := BASE * PI / 180.0
	var h := pow(sin((a.y - b.y) * 0.5), 2.0) + cos(a.y) * cos(b.y) * pow(sin((a.x - b.x) * 0.5), 2.0)
	return int(roundf(12742.0 * asin(sqrt(h)) / 10.0) * 10.0)


static func level() -> Dictionary:
	return LEVELS[hard]


## Quantos inimigos a missão tem na dificuldade escolhida.
static func foes(m: Dictionary) -> int:
	return clampi(roundi(m.get("foes", 13) * float(level().foes)), 6, MAX_FOES)


static func goals(m: Dictionary) -> Array:
	var g: Variant = m.get("goal", "dados")
	return g if g is Array else [g]


static func restore() -> void:
	best = {}
	peak = {}
	var f := ConfigFile.new()
	if f.load(file) != OK:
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
	f.set_value("opcoes", "dificuldade", hard)
	for k: String in best:
		f.set_value("tempos", k, best[k])
		f.set_value("dificuldades", k, peak.get(k, 1))
	f.save(file)


## Alinhado com os objetivos: o que a tela pede quando o acampamento já foi achado.
static func goal_text(goal: String, left := 0) -> String:
	match goal:
		"combustivel": return "Destrua os depósitos de combustível: %s" % ("falta 1" if left == 1 else "faltam %d" % left)
		"refem": return "Liberte o pesquisador na tenda de comando"
		"chefe": return "Neutralize o chefe"
		"cargas": return "Marque as cargas de contrabando: %s" % ("falta 1" if left == 1 else "faltam %d" % left)
		"amostras": return "Recupere as amostras: %s" % ("falta 1 lote" if left == 1 else "faltam %d lotes" % left)
	return "Recupere os dados na tenda de comando"
