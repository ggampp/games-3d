extends RefCounted
## Posto de rádio do tráfico: a torre de antena, a guarita alta e o barraco de onde se avisa quem passa no rio e no céu.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(-3.0, -8.8), "fire": Vector2(3.6, 6.6), "palisades": true,
	"objetos": [
		["barraco_tabua", -3.2, -9.2, 0.0], ["mesa_radio", -2.2, -10.6, 0.0], ["antena", 4.4, -9.6, 0.3], ["torre_vigia", 9.6, 4.4, 1.0], ["torre_vigia", -11.0, -11.4, 0.8], ["barraco_lona", -9.6, 9.0, 0.7], ["barraco_lona", 11.6, 11.8, -0.7], ["barraco_lona", -14.6, 4.0, 1.4], ["rancho_palha", 12.6, -12.6, -0.5],
		["gerador", 1.2, -14.0, 0.2], ["carotes", 4.2, -15.0, 0.6], ["fardos", -8.6, -4.4, 0.3], ["varal", -10.6, 15.0, 0.4], ["tabuas", 5.0, 0.6, 0.3], ["toras", 4.6, 15.4, 0.2],
	],
	"lamps": [[-3.2, -9.0, 1.9, 6.0], [12.6, -12.6, 2.1, 6.0]],
	"ammo": [Vector2(6.4, -2.6), Vector2(-5.4, 1.4)],
	"depots": [Vector2(16.2, 5.6), Vector2(-15.8, -5.4), Vector2(17.6, 0.8)],
	"samples": [[8.4, 9.0, 0.5], [-7.4, -13.6, 1.9]],
	"crates": [[-4.4, 5.4, 0.2], [-5.4, 6.2, 0.5], [6.6, 7.4, 0.3]], "sandbags": [[-5.8, 18.4, 0.1], [16.4, -2.2, 1.2], [-1.0, -5.0, 0.0]],
	"guards": [
		[Vector2(-2.6, 15.4), Vector2(1.0, 12), Vector2(-4, 10)], [Vector2(1.4, 5.0)], [Vector2(3.8, 9.2)], [Vector2(-5.6, -6.0)],
		[Vector2(12.4, 0), Vector2(14.6, 8), Vector2(7.4, -7)], [Vector2(-9.8, -0.8), Vector2(-17, -1.6), Vector2(-11.2, 4.4)], [Vector2(-1, -16), Vector2(-7.4, -10.6)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(1.0, -2.6), Vector2(-6.4, -1.4)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
