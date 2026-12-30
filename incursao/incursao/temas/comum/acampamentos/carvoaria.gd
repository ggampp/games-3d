extends RefCounted
## Carvoaria: uma fileira de fornos de barro soltando fumaça, sacaria preta e as moradas de quem trabalha sem receber.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(9.4, -9.2), "fire": Vector2(-3.8, 9.8), "palisades": false,
	"objetos": [
		["forno_carvao", -14.0, -7.4, 0.9], ["forno_carvao", -9.8, -11.6, 0.6], ["forno_carvao", -4.6, -13.8, 0.25], ["forno_carvao", 1.2, -14.6, 0.0], ["forno_carvao", -15.4, 3.8, 1.5],
		["sacos_carvao", -6.4, -7.0, 0.4], ["sacos_carvao", -3.2, -7.8, 0.1], ["sacos_carvao", -9.6, -3.4, 1.0], ["sacos_carvao", 5.0, 1.8, 0.2], ["barraco_tabua", 9.6, -9.6, -0.5], ["toras", 13.8, -14.0, 0.8], ["toras", 13.0, 2.6, 1.4],
		["rancho_palha", 9.8, 9.0, -0.9], ["barraco_lona", -9.6, 13.4, 0.5], ["barraco_lona", 4.6, 16.4, -0.2], ["barraco_lona", 16.4, 12.0, -1.0], ["varal", -14.6, 9.6, 0.9], ["tabuas", 6.2, -3.4, 0.4], ["carotes", 6.6, -13.4, 0.3],
	],
	"smoke": [[-14.0, -7.4], [-9.8, -11.6], [-4.6, -13.8], [1.2, -14.6], [-15.4, 3.8]],
	"lamps": [[9.6, -9.4, 1.9, 6.0], [9.8, 9.0, 2.1, 7.0]],
	"ammo": [Vector2(3.6, -1.8), Vector2(-5.6, 3.8)],
	"depots": [Vector2(18.6, 5.2), Vector2(-14.6, -13.2), Vector2(17.4, -2.0)],
	"samples": [[15.4, 5.6, 0.5], [-10.4, 6.8, 1.9]],
	"crates": [[4.4, 7.4, 0.2], [-6.4, 7.0, 0.7]], "sandbags": [[-5.6, 19.2, 0.1], [-19.4, -3.6, 1.5]],
	"guards": [
		[Vector2(-2.6, 15.6), Vector2(1.4, 15), Vector2(-2.4, 7)], [Vector2(-1.6, 8.8)], [Vector2(-5.4, 11.2)], [Vector2(7.4, -6.6)],
		[Vector2(10.0, 1.4), Vector2(17.4, -5.4), Vector2(12.4, -4)], [Vector2(-7.6, 0.4), Vector2(-17.8, -0.6), Vector2(-11.4, -7)], [Vector2(-1.6, -11), Vector2(4.4, -11.4)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(1.4, 0.4), Vector2(-1.4, -4.6)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
