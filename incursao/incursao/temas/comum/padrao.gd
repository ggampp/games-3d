extends RefCounted
## O que todo tema tem, se não disser outra coisa. Um tema (temas/<nome>/tema.gd) só escreve o que
## muda: os dicionários se completam, as listas e os textos se substituem.
## Obrigatórios em cada tema: name, tagline, base, trees, camp_trees, trail_tree, e os arquivos
## mapa.gd e fases/*.gd. Ver temas/LEIA-ME.md.

const PADRAO := {
	"title": "Incursão", # nome na tela de título
	"logo": "res://art/menu/logo.webp", # a marca na tela inicial; vazio escreve o nome
	"cover": "res://art/equipe.webp", # imagem do título
	"backdrop": "res://art/arsenal_fundo.webp", # fundo do arsenal
	"flag": "res://art/texturas/bandeira.webp", # no mastro da base; vazio tira a bandeira

	# --- interface
	"colors": {"bone": Color(0.93, 0.90, 0.80), "amber": Color(0.94, 0.66, 0.13), "red": Color(0.86, 0.24, 0.15), "ink": Color(0.055, 0.065, 0.04, 0.78), "dim": Color(0.93, 0.90, 0.80, 0.82), "shade": Color(0.03, 0.04, 0.02)},
	"map_colors": {"abroad": Color(0.085, 0.105, 0.065), "land": Color(0.125, 0.165, 0.085), "light": Color(0.24, 0.31, 0.13, 0.13), "dark": Color(0.02, 0.04, 0.02, 0.13),
		"sea": Color(0.045, 0.085, 0.105), "shore": Color(0.30, 0.42, 0.42), "bank": Color(0.03, 0.05, 0.035, 0.75), "stream": Color(0.27, 0.45, 0.47), "river": Color(0.40, 0.58, 0.57), "border": Color(0.94, 0.66, 0.13, 0.55)},
	"words": {
		"locate": "Localize o acampamento inimigo",
		"follow": "Siga o rastro no mato, para o norte. A Batedora descobre o acampamento de longe com Q.",
		"road": "O apoio deixou jipe e motos na clareira. Sigam a estrada de terra para o norte. O rastro começa onde ela acaba.",
		"river": "Subam o rio até o trapiche deles", "river_hint": "%d m pela água. 1, 2 e 3 trocam de posto a bordo.",
		"to_boat": "Corram para a lancha no trapiche", "flee": "Fujam pelo rio até a clareira de extração",
		"found": "Acampamento localizado. ",
	},
	"goals": {}, # troca textos de temas/comum/objetivos.gd: {"refem": {"hint": "..."}}

	# --- gente
	## Nome, função e corpo (um de Rig.HEIGHTS) de cada operador; armas e habilidades ficam em operative.gd.
	"squad": {"batedora": {}, "lider": {}, "pesado": {}},
	"foes": ["inimigo", "aventureiro", "barbudo", "camuflado", "colono", "jaqueta", "pistoleiro", "rua", "russo", "sobrevivente", "vanguarda", "veterano", "escolta", "digital"],
	"elite": ["escolta", "digital"], # tropa que guarda o acampamento nas fases difíceis
	"boss": {"look": "colono", "gun": "fal"},
	"hostage": {"name": "Davi", "look": "aventureiro"},
	"convoy": ["moto_velha", "moto_carga", "quadri_areia"], # em que os reforços chegam quando o alarme toca, na ordem; a fase pode trocar, e [] os faz vir a pé
	"staff": {"soldier": "guarnicao", "officer": "capitao"}, # quem trabalha na base

	# --- lugar
	"climas": {}, # muda ou acrescenta climas de temas/comum/climas.gd
	"ambience": "mata", # som de fundo: "mata" ou "vento"
	"hills": 1.0, # altura dos morros
	"mata": "terra_firme", # tipo de mata de quem não diz o seu: um de temas/comum/matas.gd
	"ridge": 0.0, # montanhas no horizonte: 0 não há; com 0.30 passam por cima das árvores
	"ground": {"leaf": "folhico_b", "moss": "musgo", "mud": "lama", "rock": "barranco", "gravel": "cascalho", "tone": Vector3(1, 1, 1), "moss_tone": Vector3(1, 1, 1)}, # texturas de art/mata e a cor delas
	"grass": {"low": Vector3(0.030, 0.050, 0.014), "high": Vector3(0.115, 0.185, 0.040), "dry": Vector3(0.215, 0.235, 0.065), "tall": 1.0},
	"plants": {"tone": Color(1, 1, 1), "fern": 1.0, "broad": 1.0}, # mato: cor por cima da de cada um e quanto há de samambaia e folha larga
	"fauna": [],
}
