extends RefCounted
## Tipos de mata da Amazônia. A fase escolhe com a chave "mata"; a base, em `bases` do tema. Sem ela, terra firme.
## Cada uma só escreve o que muda de "terra_firme". O que o vídeo e a bacia dizem de cada tipo está em
## incursao/referencia/floresta/COMO-A-FLORESTA-FUNCIONA.md.
## `trees`: quantas árvores grandes, em relação ao normal; `giants`: sumaúmas de raiz em tábua, no mapa original.
## `poles`: troncos finos e retos que fecham a vista, quantos de cada espécie no mapa original.
## `mix`: multiplica cada espécie do tema; a fase ainda multiplica por cima.
## `shrub` moita de folha miúda, `sapling` muda da altura de uma pessoa ou mais, `palmlet` palmeira sem tronco, `fern`,
## `broad` folha larga, `vines` cipós, `litter` palha seca no chão: quantos no mapa original.
## `grass`: quanto do chão tem capim, de 0 a 1; `leaves`: quanto é folhiço em vez de musgo.
## `soil`: cor por cima da terra batida; `bare`: metros a mais de terra nua em volta do acampamento.
## `rock`: textura que aflora nas rampas fortes: barro na Amazônia quase toda, rocha só no escudo.
## `beach`: metros de areia ou barro nu em cada margem. `water`: um de AGUAS; `wet`: poças a mais; `sight`: quanto se enxerga nela, vezes o do clima.

const MATAS := {
	# copa fechada, tronco alto, chão de folha, sub-bosque de muda e palmeirinha
	"terra_firme": {"rock": "barranco", "trees": 0.78, "giants": 9, "poles": {"linheira": 620, "acai": 14}, "mix": {},
		"shrub": 3000, "sapling": 1300, "palmlet": 620, "fern": 1300, "broad": 260, "vines": 150, "litter": 700,
		"grass": 0.10, "leaves": 0.85, "soil": Vector3(1, 1, 1), "bare": 0.0, "beach": 0.0, "water": "branca", "wet": 0.0, "sight": 0.9},
	# beira de rio de água branca: palmeira, embaúba, lama e folha larga
	"varzea": {"trees": 0.66, "giants": 7, "poles": {"linheira": 380, "acai": 120}, "mix": {"embauba": 1.7, "palmeira": 1.5, "antigo": 0.7},
		"shrub": 1900, "sapling": 800, "palmlet": 900, "fern": 1000, "broad": 850, "vines": 130, "litter": 850,
		"grass": 0.22, "leaves": 0.62, "soil": Vector3(0.90, 0.86, 0.80), "wet": 0.8, "sight": 0.92},
	# alagada por meses, água preta: mata mais baixa e fina, raiz à mostra, chão escuro e quase sem mato
	"igapo": {"trees": 0.62, "giants": 4, "poles": {"linheira": 820, "acai": 70}, "mix": {"antigo": 1.4, "canforeira": 1.3, "embauba": 0.4},
		"shrub": 1900, "sapling": 1050, "palmlet": 380, "fern": 700, "broad": 160, "vines": 190, "litter": 420,
		"grass": 0.04, "leaves": 0.95, "soil": Vector3(0.62, 0.58, 0.56), "water": "preta", "wet": 1.0, "sight": 0.95},
	# bambu com espinho: fecha na altura dos olhos
	"tabocal": {"trees": 0.55, "giants": 4, "poles": {"linheira": 360, "bambu": 190, "acai": 20}, "mix": {"palmeira": 1.3, "antigo": 0.8},
		"shrub": 2100, "sapling": 1100, "palmlet": 750, "fern": 900, "broad": 300, "vines": 170, "litter": 900,
		"grass": 0.10, "leaves": 0.80, "sight": 0.78},
	# terra remexida: embaúba na borda, capim, terra ocre e água leitosa
	"garimpo": {"trees": 0.62, "giants": 4, "poles": {"linheira": 330, "embauba": 80}, "mix": {"embauba": 2.4, "antigo": 0.4},
		"shrub": 1700, "sapling": 700, "palmlet": 420, "fern": 600, "broad": 420, "vines": 60, "litter": 520,
		"grass": 0.45, "leaves": 0.55, "soil": Vector3(1.55, 1.18, 0.86), "bare": 9.0, "beach": 3.0, "water": "garimpo", "wet": 0.5, "sight": 1.0},
	# mata de cocais do Maranhão: babaçu, sombra baixa, chão de palha
	"cocais": {"trees": 0.42, "giants": 1, "poles": {"linheira": 160, "babacu": 210}, "mix": {"embauba": 1.4, "palmeira": 1.8, "antigo": 0.3},
		"shrub": 1500, "sapling": 420, "palmlet": 1500, "fern": 350, "broad": 160, "vines": 40, "litter": 1500,
		"grass": 0.40, "leaves": 0.60, "soil": Vector3(1.12, 0.98, 0.86), "water": "branca", "sight": 1.0},
	# faixa de mata no contato com o campo: mais luz, mais capim, tronco fino
	"galeria": {"trees": 0.58, "giants": 2, "poles": {"linheira": 520, "acai": 90}, "mix": {"embauba": 1.4, "palmeira": 1.6, "antigo": 0.5},
		"shrub": 1900, "sapling": 850, "palmlet": 700, "fern": 800, "broad": 220, "vines": 80, "litter": 600,
		"grass": 0.42, "leaves": 0.60, "water": "clara", "sight": 1.0},
	# mata alta de escudo, sobre pedra e água clara
	"escudo": {"trees": 0.84, "giants": 12, "poles": {"linheira": 600, "acai": 40}, "mix": {"antigo": 1.4, "canforeira": 1.2, "embauba": 0.7},
		"shrub": 1900, "sapling": 1050, "palmlet": 520, "fern": 1500, "broad": 200, "vines": 170, "litter": 560,
		"grass": 0.08, "leaves": 0.80, "water": "clara", "rock": "rocha"},
	# praia de rio na seca: areia, vista longa, mata rala na borda
	"praia": {"trees": 0.56, "giants": 4, "poles": {"linheira": 330, "acai": 50}, "mix": {"embauba": 1.8, "palmeira": 1.5, "antigo": 0.6},
		"shrub": 1600, "sapling": 620, "palmlet": 560, "fern": 500, "broad": 420, "vines": 70, "litter": 560,
		"grass": 0.35, "leaves": 0.55, "soil": Vector3(2.35, 2.20, 1.85), "bare": 6.0, "beach": 7.0, "sight": 1.05},
}

## As águas de Sioli: branca (barrenta), preta (chá) e clara; e a do garimpo, leitosa. Cor na beira e no fundo,
## quanto esconde o leito e quanto o tinge.
const AGUAS := {
	"branca": {"shallow": Vector3(0.190, 0.132, 0.068), "deep": Vector3(0.112, 0.076, 0.038), "murk": 6.5, "bed": Vector3(1.0, 0.95, 0.88)},
	"preta": {"shallow": Vector3(0.050, 0.022, 0.007), "deep": Vector3(0.006, 0.004, 0.003), "murk": 2.2, "bed": Vector3(0.80, 0.62, 0.46)},
	"clara": {"shallow": Vector3(0.045, 0.072, 0.045), "deep": Vector3(0.012, 0.046, 0.036), "murk": 1.0, "bed": Vector3(1.55, 1.50, 1.30)},
	"garimpo": {"shallow": Vector3(0.205, 0.120, 0.055), "deep": Vector3(0.165, 0.092, 0.040), "murk": 9.0, "bed": Vector3(1.5, 1.15, 0.85)},
}
