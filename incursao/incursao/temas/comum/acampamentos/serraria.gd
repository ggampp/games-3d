extends RefCounted
## Serraria clandestina: a serra debaixo do telheiro de zinco, pilhas de tora e de prancha, e o alojamento dos peões.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(-10.6, -7.8), "fire": Vector2(3.6, 9.4), "palisades": false,
	"objetos": [
		["serraria", 4.8, -10.0, 0.15], ["toras", -4.0, -15.6, 0.1], ["toras", 13.6, -14.4, 0.8], ["toras", -11.8, 1.4, 1.35], ["toras", 13.8, 4.6, 1.5], ["tabuas", 5.0, -3.6, 0.1], ["tabuas", 9.4, -3.8, 0.3], ["tabuas", -5.2, 7.4, 1.1], ["tabuas", 8.6, 6.0, 1.4],
		["barraco_tabua", -10.8, -8.2, 0.7], ["rancho_palha", 11.0, 13.6, -0.6], ["barraco_lona", -10.0, 13.6, 0.5], ["barraco_lona", -16.6, 8.2, 1.2], ["varal", -5.4, 18.6, 0.2], ["carotes", -1.6, -9.0, 0.6], ["pneus", -15.4, -3.8, 0.4], ["gerador", -6.0, -12.0, 0.4],
	],
	"lamps": [[4.8, -10.0, 2.2, 8.0], [-10.8, -8.2, 1.9, 6.0]],
	"ammo": [Vector2(4.2, 1.4), Vector2(-5.6, -3.2)],
	"depots": [Vector2(17.4, 0.0), Vector2(-15.8, -12.0), Vector2(2.4, -15.8)],
	"samples": [[6.4, 11.4, 0.5], [-7.6, -4.4, 1.9]],
	"crates": [[-4.4, 11.6, 0.2]], "sandbags": [[5.8, 19.0, -0.1], [-19.2, 4.0, 1.5]],
	"guards": [
		[Vector2(-2.4, 15), Vector2(3.6, 15.6), Vector2(-2.6, 10)], [Vector2(1.4, 7.6)], [Vector2(5.8, 9.4)], [Vector2(-7.2, -6.6)],
		[Vector2(11, 0.6), Vector2(17, -3.6), Vector2(11.4, -7.4)], [Vector2(-8.6, -0.6), Vector2(-17.4, 1.6), Vector2(-13.4, -4.6)], [Vector2(5.6, -14.6), Vector2(-3, -12.2)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(0.4, 0.6), Vector2(-3.4, -5.0)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
