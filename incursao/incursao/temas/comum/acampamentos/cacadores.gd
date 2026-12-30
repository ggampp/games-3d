extends RefCounted
## Acampamento de caçador: varal de couro, tanque de tartaruga, mesa de armadilha e carne no fumeiro, com os bichos
## vivos à espera do atravessador.

const ACAMPAMENTO := {
	"casa": "no barraco de lona", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(9.6, -9.4), "fire": Vector2(-2.8, 4.8), "palisades": true,
	"objetos": [
		["rancho_palha", -7.4, -8.8, 0.35], ["barraco_lona", 9.6, -9.8, -0.35], ["barraco_lona", 13.2, 9.8, -0.9], ["barraco_lona", 5.6, 15.6, -0.2], ["barraco_lona", -15.6, -3.4, 1.4],
		["peles", 2.6, -12.8, 0.1], ["peles", -8.4, 13.4, 0.5], ["peles", 17.0, 1.2, -1.5], ["tanque_bicho", 8.6, 3.2, 1.3], ["tanque_bicho", 11.8, 4.4, 1.3], ["tanque_bicho", -14.0, 8.4, 0.9], ["mesa_caca", 4.8, 7.6, -0.5], ["mesa_caca", -4.4, -14.8, 0.2],
		["caixotes_bicho", 5.6, -4.4, 0.4], ["caixotes_bicho", -9.0, -2.8, 1.0], ["voadeira", -13.4, -12.4, 0.9], ["varal", -5.0, 18.6, 0.1],
	],
	"gaiolas": [["gaiolas", -10.6, 3.4, 1.2, "saira", 3], ["viveiro", 14.8, -13.6, -0.8, "prego", 3], ["jaula", 1.4, -8.0, -1.57, "onca", 1]],
	"lamps": [[-7.4, -8.8, 2.1, 7.0], [9.6, -9.8, 1.8, 6.0]],
	"ammo": [Vector2(4.4, 1.0), Vector2(-5.4, -1.2)],
	"depots": [Vector2(16.6, 6.4), Vector2(-15.6, 3.6), Vector2(5.8, -16.4)],
	"samples": [[9.0, 11.8, 0.5], [-10.6, -15.4, 1.9]],
	"crates": [[-6.0, 9.0, 0.2], [3.8, 11.0, 0.5]], "sandbags": [[4.6, 20.2, -0.1], [-19.6, 6, 1.4]],
	"guards": [
		[Vector2(-2.6, 15), Vector2(2.2, 17), Vector2(-3, 10)], [Vector2(-0.8, 3.6)], [Vector2(-5.0, 5.8)], [Vector2(6.0, -7.4)],
		[Vector2(11, 0.4), Vector2(14, -3.4), Vector2(11.4, -5.4)], [Vector2(-9.4, 0.4), Vector2(-17.6, 1), Vector2(-11.4, 8)], [Vector2(0, -16.4), Vector2(-9.6, -12.4)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(1.6, 0.4), Vector2(-2.8, -4.2)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
