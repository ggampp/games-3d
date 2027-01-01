extends RefCounted
## Tema original: mata fechada na Amazônia. O que não está aqui vem de temas/comum/padrao.gd.

const TEMA := {
	"name": "Amazônia",
	"cover": "res://art/capa_amazonia.webp",
	"tagline": "Três operadores. A maior floresta do mundo.",
	## Uma base por estado da Amazônia Legal. Cada fase diz a sua na chave "base"; `seed` e `mata` mudam a mata em volta do pátio.
	"bases": [
		{"id": "harpia", "name": "Base Harpia", "state": "AM", "region": "AMAZONAS", "at": Vector2(-60.35, -2.75), "clima": "tarde", "mata": "terra_firme", "seed": 0, "captain": "Capitão Moura", "medic": "Tenente Prado"},
		{"id": "arara", "name": "Base Arara", "state": "PA", "region": "PARÁ", "at": Vector2(-57.00, -1.30), "clima": "neblina", "mata": "escudo", "seed": 31, "captain": "Capitão Lemos", "medic": "Tenente Farias"},
		{"id": "envira", "name": "Base Envira", "state": "AC", "region": "ACRE", "at": Vector2(-68.60, -10.15), "clima": "sol", "mata": "tabocal", "seed": 62, "captain": "Capitão Queiroz", "medic": "Tenente Braga"},
		{"id": "mutum", "name": "Base Mutum", "state": "RO", "region": "RONDÔNIA", "at": Vector2(-62.80, -10.50), "clima": "tarde", "mata": "galeria", "seed": 93, "captain": "Capitão Vale", "medic": "Tenente Dias"},
		{"id": "jacamim", "name": "Base Jacamim", "state": "RR", "region": "RORAIMA", "at": Vector2(-59.55, 1.80), "clima": "sol", "mata": "galeria", "seed": 124, "captain": "Capitão Reis", "medic": "Tenente Paiva"},
		{"id": "anhuma", "name": "Base Anhuma", "state": "MT", "region": "MATO GROSSO", "at": Vector2(-57.10, -10.30), "clima": "tarde", "mata": "terra_firme", "seed": 155, "captain": "Capitão Bento", "medic": "Tenente Cruz"},
		{"id": "ararajuba", "name": "Base Ararajuba", "state": "AP", "region": "AMAPÁ", "at": Vector2(-50.75, 1.45), "clima": "sol", "mata": "escudo", "seed": 186, "captain": "Capitão Pires", "medic": "Tenente Nunes"},
		{"id": "babacu", "name": "Base Babaçu", "state": "MA", "region": "MARANHÃO", "at": Vector2(-45.60, -2.10), "clima": "tarde", "mata": "cocais", "seed": 217, "captain": "Capitão Serra", "medic": "Tenente Lago"},
		{"id": "curio", "name": "Base Curió", "state": "TO", "region": "TOCANTINS", "at": Vector2(-47.95, -8.85), "clima": "neblina", "mata": "galeria", "seed": 248, "captain": "Capitão Ramos", "medic": "Tenente Melo"},
	],
	## Quanto há de cada espécie de temas/comum/arvores.gd, em porcentagem. As fases mudam isso com `mix`.
	"trees": {"angelim": 30.0, "macaranduba": 20.0, "realista": 9.0, "canforeira": 5.0, "frondosa": 3.0, "sentinela": 2.0, "antigo": 2.0, "palmeira": 7.0, "paxiuba": 7.0, "embauba": 9.0, "bambu": 4.0},
	"camp_trees": ["angelim", "canforeira", "macaranduba"], # copas largas, que se fecham por cima das barracas
	"trail_tree": "macaranduba", # no lugar das de tronco largo, à beira do rastro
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
		["queixada", 6, [Vector2(-30, 56), Vector2(32, 38)]],
		["aranha", 3, [Vector2(14, 72), Vector2(-18, 30)]],
		["veado", 1, [Vector2(22, 80), Vector2(-26, 6), Vector2(34, -36)]],
		["onca", 1, [Vector2(-40, 74)]],
	],
}
