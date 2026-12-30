extends RefCounted
## Garimpo de balsa: o apoio em terra das dragas. Diesel, mangote e peça por toda parte, barco puxado para consertar
## e as moradas de lona em fila. A draga fica no rio, pela chave `barcos` da fase.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(10.6, 5.8), "fire": Vector2(-4.0, 4.2), "palisades": false,
	"objetos": [
		["rancho_palha", 0.4, -9.0, 0.0], ["barraco_tabua", 10.6, 5.6, -1.57], ["barraco_lona", -8.4, 12.8, 0.6], ["barraco_lona", -14.6, 6.6, 1.1], ["barraco_lona", -16.6, -4.4, 1.6], ["barraco_lona", -11.6, -12.6, 2.4], ["cantina", 8.4, 15.4, -0.45],
		["voadeira", 11.6, -13.0, 0.5], ["voadeira", 5.4, -16.2, 1.2], ["mangotes", 14.2, -2.4, 0.3], ["mangotes", -4.8, -15.4, 1.5], ["carotes", 4.8, 9.2, 0.4], ["carotes", -8.8, 4.4, 1.2], ["varal", -13.0, 1.6, 0.1], ["motobomba", -8.4, -4.8, 0.7],
	],
	"lamps": [[10.4, 5.6, 1.9, 6.0], [0.4, -9.0, 2.1, 7.0]],
	"alvos": [["motobomba", 6.8, -3.6, 0.4], ["motobomba", -8.2, -8.6, 1.0], ["motobomba", 16.4, 11.4, -0.8]],
	"ammo": [Vector2(4.4, 0.4), Vector2(-5.4, -3.6)],
	"depots": [Vector2(17.0, 6.6), Vector2(-15.8, -9.6), Vector2(3.6, -13.0)],
	"samples": [[14.6, 14.0, 0.5], [-7.0, -18.0, 1.9]],
	"crates": [[6.4, -7.0, 0.2], [7.5, -7.6, 0.5], [-5.6, 9.0, 0.9]], "sandbags": [[-6, 19, 0.1], [4.0, 20.4, -0.1]],
	"guards": [
		[Vector2(-3, 16), Vector2(3.6, 14.4), Vector2(-4, 9.4)], [Vector2(-1.4, 3.4)], [Vector2(-5.6, 1.4)], [Vector2(6.6, 5.2)],
		[Vector2(13, 1), Vector2(18, 1.6), Vector2(13, -7)], [Vector2(-10.6, -1.4), Vector2(-18.4, 2.4), Vector2(-7, -12.4)], [Vector2(1, -18), Vector2(8.6, -10.6)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(2.6, 3.0), Vector2(1.4, -4.0)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
