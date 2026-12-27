extends RefCounted
## Tema original: mata fechada na Amazônia. O que não está aqui vem de temas/comum/padrao.gd.

const TEMA := {
	"name": "Amazônia",
	"tagline": "Três operadores. A maior floresta do mundo.",
	"base": {"name": "Base Harpia", "at": Vector2(-60.35, -2.75), "clima": "tarde", "captain": "Capitão Moura", "medic": "Tenente Prado"},
	## Quanto há de cada espécie de temas/comum/arvores.gd, em porcentagem. As fases mudam isso com `mix`.
	"trees": {"realista": 15.0, "canforeira": 13.0, "frondosa": 12.0, "carvalho": 12.0, "sentinela": 9.0, "antigo": 5.0, "vermelha": 2.0, "palmeira": 15.0, "embauba": 9.0, "bambu": 8.0},
	"camp_trees": ["frondosa", "canforeira", "carvalho"], # copas largas, que se fecham por cima das barracas
	"trail_tree": "canforeira", # no lugar das de tronco largo, à beira do rastro
	## Animais: espécie, quantos por grupo, onde ficam os grupos (no traçado original).
	"fauna": [
		["sapo", 3, [Vector2(6, 15), Vector2(-40, 5)]],
		["esquilo", 1, [Vector2(-9, 84), Vector2(15, 60), Vector2(-14, 36), Vector2(24, -8), Vector2(-30, -26)]],
		["saira", 3, [Vector2(7, 80), Vector2(-9, 50), Vector2(6, -10)]],
		["sagui", 3, [Vector2(16, 48)]],
		["jaguatirica", 1, [Vector2(-34, 62)]],
		["quati", 4, [Vector2(14, 82), Vector2(-28, -8)]],
		["tatu", 1, [Vector2(-8, 70), Vector2(22, 28), Vector2(30, -52)]],
		["paca", 1, [Vector2(-16, 58), Vector2(20, 40), Vector2(-24, 22), Vector2(26, -20)]],
		["arara", 2, [Vector2(-10, 94), Vector2(20, 0)]],
		["tucano", 2, [Vector2(5, 62), Vector2(-20, -16)]],
		["galo", 2, [Vector2(-17, 78)]],
		["harpia", 1, [Vector2(5, 60)]],
		["mico", 3, [Vector2(-6, 88)]],
		["prego", 3, [Vector2(-14, 46)]],
		["cheiro", 5, [Vector2(20, 26)]],
		["bugio", 2, [Vector2(-32, 34)]],
	],
}
